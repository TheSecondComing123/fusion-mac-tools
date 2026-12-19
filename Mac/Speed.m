// SPDX-License-Identifier: AGPL-3.0-only
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import "Tuning.h"
#import "Pacing.h"
#import "Controls.h"

// Unity's exported IL2CPP API. Resolve managed properties by name on the player thread.
static void *(*invoke)(const void *, void *, void **, void **);
static void *(*unbox)(void *);
static const void *readRate, *writeRate, *scaledTime, *realTime;

static const void *setFPS, *frameCount;

static bool connectClock(NSBundle *framework) {
    void *lib = dlopen(framework.executablePath.fileSystemRepresentation, RTLD_NOW | RTLD_NOLOAD);
    if (!lib) return false;
    void *(*domain)(void) = dlsym(lib, "il2cpp_domain_get");
    void *(*current)(void) = dlsym(lib, "il2cpp_thread_current");
    const void **(*assemblies)(void *, size_t *) = dlsym(lib, "il2cpp_domain_get_assemblies");
    const void *(*image)(const void *) = dlsym(lib, "il2cpp_assembly_get_image");
    void *(*findClass)(const void *, const char *, const char *) = dlsym(lib, "il2cpp_class_from_name");
    const void *(*method)(void *, const char *, int) = dlsym(lib, "il2cpp_class_get_method_from_name");
    invoke = dlsym(lib, "il2cpp_runtime_invoke");
    unbox = dlsym(lib, "il2cpp_object_unbox");

    if (!domain || !current || !assemblies || !image || !findClass || !method ||
        !invoke || !unbox || !current() || !domain()) {
        dlclose(lib);
        return false;
    }
    size_t count = 0;
    const void **list = assemblies(domain(), &count);
    connectTuning(lib, list, count);
    dlclose(lib); // NSBundle holds the original load.
    for (size_t i = 0; i < count; i++) {
        const void *module = image(list[i]);
        void *app = findClass(module, "UnityEngine", "Application");
        if (app && !setFPS) setFPS = method(app, "set_targetFrameRate", 1);
        if (readRate && writeRate) continue;
        void *time = findClass(module, "UnityEngine", "Time");
        if (!time) continue;
        readRate = method(time, "get_timeScale", 0);
        writeRate = method(time, "set_timeScale", 1);
        scaledTime = method(time, "get_time", 0);
        realTime = method(time, "get_unscaledTime", 0);
        frameCount = method(time, "get_frameCount", 0);
    }
    return readRate && writeRate;
}

static float readFloat(const void *property) {
    if (!property) return NAN;
    void *error = NULL;
    void *result = invoke(property, NULL, NULL, &error);
    return error || !result ? NAN : *(float *)unbox(result);
}

static bool setRate(float requested) {
    void *error = NULL;
    void *args[] = { &requested };
    invoke(writeRate, NULL, args, &error);
    return !error && readFloat(readRate) == requested;
}

static int frames(void) {
    if (!frameCount) return -1;
    void *error = NULL;
    void *value = invoke(frameCount, NULL, NULL, &error);
    return error || !value ? -1 : *(int *)unbox(value);
}

@interface SpeedPanel : UIView <BattleActions> {
    Pacing pacing;
}
@property(nonatomic,strong) BattleControls *controls;
@property(nonatomic) float resumeRate;
@property(nonatomic) int scale;
@property(nonatomic) BOOL automatic;
@property(nonatomic) BOOL measuring;
@property(nonatomic) float applied;
@property(nonatomic) float original;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,strong) UILabel *notice;
@property(nonatomic,strong) UILabel *meter;
@property(nonatomic) int lastFrame;
@property(nonatomic) double lastSample;
@property(nonatomic) int target;
@end

@implementation SpeedPanel
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event { return NO; }
- (BOOL)canBecomeFirstResponder { return YES; }

- (NSArray<UIKeyCommand *> *)keyCommands {
    NSMutableArray *items = [NSMutableArray array];
    for (NSString *key in @[UIKeyInputLeftArrow, UIKeyInputRightArrow, UIKeyInputDownArrow, @"f", @"h", @"w", @"m", @"b", @"p"]) {
        UIKeyCommand *command = [UIKeyCommand keyCommandWithInput:key modifierFlags:UIKeyModifierAlternate
                                                         action:@selector(change:)];
        command.wantsPriorityOverSystemBehavior = YES;
        [items addObject:command];
    }
    return items;
}

- (void)show:(NSString *)message {
    self.notice.text = message;
    self.notice.hidden = NO;
    NSUInteger stamp = ++_generation;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1.5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (self.generation == stamp) self.notice.hidden = YES;
    });
}

- (void)applyRefresh {
    int limit = (int)self.window.windowScene.screen.maximumFramesPerSecond;
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    int selected = (int)[prefs integerForKey:@"FrameLimit"] ?: ([prefs boolForKey:@"LimitFPS"] ? 60 : 120);
    int requested = MIN(selected, limit);
    if (!setFPS || requested < 1) { [self show:@"FPS unavailable"]; return; }
    void *error = NULL;
    void *args[] = { &requested };
    invoke(setFPS, NULL, args, &error);
    if (error) { [self show:@"FPS unavailable"]; return; }
    self.target = requested;
    self.lastSample = 0;
    NSLog(@"Fusion display max=%d target=%d counter=%d", limit, requested, frames());
}

- (void)updateMeter {
    BOOL measure = self.measuring;
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
        (self.meter.hidden && !measure && !self.automatic)) {
        self.lastSample = 0;
        return;
    }
    double now = CACurrentMediaTime();
    int count = frames();
    if (self.lastSample && count >= 0 && count >= self.lastFrame) {
        double fps = (count - self.lastFrame) / (now - self.lastSample);
        float speed = readFloat(readRate);
        if (!self.meter.hidden)
            self.meter.text = [NSString stringWithFormat:@"%.0f FPS   %g×", fps, speed];
        if (self.automatic && speed > 0 && self.controls.hidden) {
            int next = adaptiveScale(&pacing, self.scale, fps, self.target);
            if (next != self.scale) {
                if (measure) NSLog(@"Adaptive scale %d -> %d at %.1f FPS", self.scale, next, fps);
                if (changeScale(next / 100.f)) self.scale = next;
                else self.automatic = NO;
            }
        }
        if (measure) NSLog(@"Fusion display target=%d measured=%.1f", self.target, fps);
    } else {
        self.meter.text = [NSString stringWithFormat:@"Target %d   %g×", self.target, readFloat(readRate)];
    }
    self.lastSample = now;
    self.lastFrame = count;
}

- (void)fitWindow {
    UIWindowScene *scene = self.window.windowScene;
    CGRect screen = scene.screen.bounds;
    CGFloat width = floor(MIN(screen.size.width * 0.84, screen.size.height * 0.8 * 16 / 9));
    // Catalyst includes the title bar in the requested frame.
    CGFloat height = round(width * 9 / 16) + self.window.safeAreaInsets.top;
    CGRect frame = CGRectMake(CGRectGetMidX(screen) - width / 2, CGRectGetMidY(screen) - height / 2,
                              width, height);
    UIWindowSceneGeometryPreferencesMac *prefs = [[UIWindowSceneGeometryPreferencesMac alloc] initWithSystemFrame:frame];
    [scene requestGeometryUpdateWithPreferences:prefs errorHandler:^(NSError *error) {
        NSLog(@"Fusion window: %@", error.localizedDescription);
        [self show:@"Resize unavailable"];
    }];
}

- (float)gameRate { return readFloat(readRate); }
- (BOOL)ownsPause { return self.resumeRate > 0 && self.gameRate == 0; }

- (void)togglePause {
    float rate = self.gameRate;
    if (rate > 0 && setRate(0)) {
        self.resumeRate = rate;
        [self show:@"Paused  ·  ⌥P"];
    } else if (self.ownsPause && setRate(self.resumeRate)) {
        self.resumeRate = 0;
        [self show:@"Resumed"];
    } else {
        [self show:@"Use game menu"];
    }
}

- (void)chooseFPS:(int)fps {
    [NSUserDefaults.standardUserDefaults setInteger:fps forKey:@"FrameLimit"];
    [self applyRefresh];
    pacing = (Pacing){0};
    if (self.target) [self show:[NSString stringWithFormat:@"Target  %d FPS", self.target]];
}

- (void)chooseScale:(int)scale {
    int requested = scale ?: 100;
    if (!changeScale(requested / 100.f)) {
        self.automatic = NO;
        [self show:@"Scale unavailable"];
        return;
    }
    self.scale = requested;
    self.automatic = scale == 0;
    pacing = (Pacing){0};
    [NSUserDefaults.standardUserDefaults setInteger:scale forKey:@"SceneScale"];
    if (self.measuring) NSLog(@"Render scale %.2f auto=%d",renderScale(),self.automatic);
}

- (void)toggleMeter {
    self.meter.hidden = !self.meter.hidden;
    [NSUserDefaults.standardUserDefaults setBool:!self.meter.hidden forKey:@"ShowMeter"];
    self.lastSample = 0;
    [self updateMeter];
}

- (void)change:(UIKeyCommand *)command {
    NSString *key = command.input;
    if ([key isEqual:@"m"]) { [self.controls toggle]; return; }
    if ([key isEqual:@"b"]) { [self.controls toggleRush]; return; }
    if ([key isEqual:@"w"]) { [self fitWindow]; return; }
    if ([key isEqual:@"p"]) { [self togglePause]; [self.controls refresh]; return; }
    if ([key isEqual:@"h"]) { [self toggleMeter]; [self.controls refresh]; return; }
    if ([key isEqual:@"f"]) {
        [self chooseFPS:self.target > 60 ? 60 : 120];
        [self.controls refresh];
        return;
    }
    float before = readFloat(readRate);
    if (!(before > 0)) {
        [self show:before == 0 ? @"Paused" : @"Clock unavailable"];
        return;
    }
    self.resumeRate = 0;
    if (before != self.applied) self.applied = 0;
    if (!self.applied) self.original = before;
    float next = before;
    const float speeds[] = {0.25f, 0.5f, 1, 1.5f, 2, 3, 4};
    BOOL reset = [command.input isEqualToString:UIKeyInputDownArrow];
    BOOL faster = [command.input isEqualToString:UIKeyInputRightArrow];
    if (reset) next = self.applied ? self.original : 1;
    else for (int i = 0; i < 7; i++) {
        if (faster && speeds[i] > before) { next = speeds[i]; break; }
        if (!faster && speeds[i] < before) next = speeds[i];
    }
    [self applyRate:next reset:reset];
    [self.controls refresh];
}

- (void)pickRate:(float)next {
    float before = self.gameRate;
    if (!(before > 0)) { [self show:@"Resume first"]; return; }
    if (before != self.applied || !self.applied) self.original = before;
    [self applyRate:next reset:NO];
}

- (void)applyRate:(float)next reset:(BOOL)reset {
    if (!setRate(next)) { [self show:@"Speed unavailable"]; return; }
    self.applied = reset ? 0 : next;
    [self show:[NSString stringWithFormat:@"Speed  %g×", next]];
    if (self.measuring) {
        float start = readFloat(realTime), game = readFloat(scaledTime);
        NSUInteger stamp = self.generation;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            if (stamp != self.generation) return;
            float elapsed = readFloat(realTime) - start;
            NSLog(@"Fusion clock requested=%g actual=%g ratio=%.3f", next, readFloat(readRate),
                  (readFloat(scaledTime) - game) / elapsed);
        });
    }
}

- (void)resign:(NSNotification *)note {
    self.generation++;
    if (self.ownsPause && self.applied) self.resumeRate = self.original;
    else if (self.applied && readFloat(readRate) == self.applied) setRate(self.original);
    self.applied = 0;
    self.notice.hidden = YES;
}

- (void)activate:(NSNotification *)note {
    [self becomeFirstResponder];
}
@end

void installSpeedPanel(NSBundle *framework) {
    __block int attempts = 0;
    [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
        if (++attempts > 40) {
            NSLog(@"Fusion Mac: no active Unity clock");
            [timer invalidate];
            return;
        }
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class] ||
                scene.activationState != UISceneActivationStateForegroundActive) continue;
            UIWindow *window = ((UIWindowScene *)scene).keyWindow;
            if (!window || !connectClock(framework)) continue;
            [timer invalidate];
            SpeedPanel *panel = [[SpeedPanel alloc] initWithFrame:CGRectMake(0,0,170,36)];
            panel.center = CGPointMake(CGRectGetMidX(window.bounds), CGRectGetHeight(window.bounds) - 60);
            panel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin |
                                     UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin;
            panel.notice = [[UILabel alloc] initWithFrame:panel.bounds];
            panel.notice.textAlignment = NSTextAlignmentCenter;
            panel.notice.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.86];
            panel.notice.textColor = UIColor.whiteColor;
            panel.notice.layer.cornerRadius = 10;
            panel.notice.clipsToBounds = YES;
            panel.notice.hidden = YES;
            [panel addSubview:panel.notice];
            [window addSubview:panel];
            panel.meter = [[UILabel alloc] initWithFrame:CGRectMake((window.bounds.size.width-142)/2, MAX(56, window.safeAreaInsets.top + 10), 142, 26)];
            panel.meter.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
            panel.meter.font = [UIFont monospacedDigitSystemFontOfSize:13 weight:UIFontWeightSemibold];
            panel.meter.textAlignment = NSTextAlignmentCenter;
            panel.meter.backgroundColor = panel.notice.backgroundColor;
            panel.meter.textColor = UIColor.whiteColor;
            panel.meter.layer.cornerRadius = 7;
            panel.meter.clipsToBounds = YES;
            panel.meter.hidden = ![NSUserDefaults.standardUserDefaults boolForKey:@"ShowMeter"];
            [window addSubview:panel.meter];
            panel.measuring = [NSProcessInfo.processInfo.arguments containsObject:@"--measure"];
            UIButton *menu = [UIButton buttonWithType:UIButtonTypeSystem];
            menu.frame = CGRectMake(CGRectGetMidX(window.bounds)+76, panel.meter.frame.origin.y-2, 40, 30);
            menu.autoresizingMask = panel.meter.autoresizingMask;
            menu.backgroundColor = panel.notice.backgroundColor;
            menu.tintColor = UIColor.whiteColor;
            menu.layer.cornerRadius = 8;
            menu.accessibilityLabel = @"Fusion controls";
            [menu setImage:[UIImage systemImageNamed:@"slider.horizontal.3"] forState:UIControlStateNormal];
            [window addSubview:menu];
            panel.controls = [[BattleControls alloc] initWithWindow:window actions:panel];
            [menu addTarget:panel.controls action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                [panel applyRefresh];
                [panel.controls restoreSession];
                if (isfinite(renderScale()))
                    [panel chooseScale:(int)[NSUserDefaults.standardUserDefaults integerForKey:@"SceneScale"]];
                [NSTimer scheduledTimerWithTimeInterval:1 repeats:YES block:^(NSTimer *t) {
                    [panel updateMeter];
                }];
            });
            NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
            [nc addObserver:panel selector:@selector(resign:) name:UIApplicationWillResignActiveNotification object:nil];
            [nc addObserver:panel selector:@selector(activate:) name:UIApplicationDidBecomeActiveNotification object:nil];
            NSLog(@"Fusion Mac: speed panel active=%d rate=%g", [panel becomeFirstResponder], readFloat(readRate));
            return;
        }
    }];
}
