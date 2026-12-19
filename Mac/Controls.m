// SPDX-License-Identifier: AGPL-3.0-only
#import "Controls.h"
#import "Tuning.h"

NSString *lastBackup(void);
void backupSaves(void (^done)(BOOL));

static UIColor *color(unsigned rgb) {
    return [UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}

static UILabel *label(NSString *title, CGFloat size, BOOL bold) {
    UILabel *text = [UILabel new];
    text.text = title;
    text.textColor = color(bold ? 0xf3f7f6 : 0xbac9c8);
    text.font = [UIFont systemFontOfSize:size weight:bold ? UIFontWeightSemibold : UIFontWeightRegular];
    text.numberOfLines = 0;
    return text;
}

static UIButton *button(NSString *title, BOOL active, void (^action)(void)) {
    UIButtonConfiguration *style = UIButtonConfiguration.filledButtonConfiguration;
    style.title = title;
    style.cornerStyle = UIButtonConfigurationCornerStyleMedium;
    style.baseForegroundColor = color(active ? 0x122318 : 0xffffff);
    style.baseBackgroundColor = color(active ? 0xb7ef86 : 0x33454c);
    style.contentInsets = NSDirectionalEdgeInsetsMake(8,5,8,5);
    return [UIButton buttonWithConfiguration:style primaryAction:[UIAction actionWithHandler:^(UIAction *sender) {
        action();
    }]];
}

static UIStackView *row(NSArray *views, BOOL equal) {
    UIStackView *line = [[UIStackView alloc] initWithArrangedSubviews:views];
    line.spacing = 6;
    line.alignment = UIStackViewAlignmentCenter;
    if (equal) line.distribution = UIStackViewDistributionFillEqually;
    return line;
}

typedef struct { const char *key; NSString *title; BOOL inverted; } Effect;
static const Effect effects[] = {
    {"disableSolarStarEffect", @"Solar Star effects", YES},
    {"distablexplodeFlash", @"Explosion flashes", YES},
    {"disableScreenShake", @"Screen shake", YES},
    {"showBulletDamage", @"Bullet damage numbers", NO},
    {"damagePop", @"Damage popups", NO},
    {"disableMenuAnim", @"Menu animations", YES},
    {"enableBossHealthSlider", @"Boss health bar", NO}
};
static const int quietCount = 5;

@interface BattleControls ()
@property(nonatomic,weak) id<BattleActions> actions;
@property(nonatomic,strong) UIView *card;
@property(nonatomic,strong) UISegmentedControl *tabs;
@property(nonatomic,strong) UIStackView *body;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) NSDictionary *prior;
@property(nonatomic) BOOL copying;
@property(nonatomic,copy) NSString *backupNote;
@end

@implementation BattleControls
- (instancetype)initWithWindow:(UIWindow *)window actions:(id<BattleActions>)actions {
    self = [super initWithFrame:window.bounds];
    if (!self) return nil;
    _actions = actions;
    _prior = [NSUserDefaults.standardUserDefaults dictionaryForKey:@"BeforeBusyWaves"];
    self.hidden = YES;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
    __weak BattleControls *weak = self;
    UIButton *dismiss = [UIButton buttonWithType:UIButtonTypeCustom];
    dismiss.frame = self.bounds;
    dismiss.autoresizingMask = self.autoresizingMask;
    dismiss.accessibilityLabel = @"Close controls";
    [dismiss addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:dismiss];
    _card = [UIView new];
    _card.backgroundColor = color(0x162627);
    _card.layer.cornerRadius = 20;
    _card.layer.borderColor = color(0x425655).CGColor;
    _card.layer.borderWidth = 1;
    [self addSubview:_card];
    UILabel *title = label(@"Fusion controls", 22, YES);
    title.frame = CGRectMake(22,17,220,34);
    [_card addSubview:title];
    UIButton *close = button(@"Done", YES, ^{ [weak toggle]; });
    close.frame = CGRectMake(360,15,72,36);
    close.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    _card.frame = CGRectMake(0,0,454,438);
    [_card addSubview:close];
    _tabs = [[UISegmentedControl alloc] initWithItems:@[@"Battle", @"Performance", @"Effects", @"Saves"]];
    _tabs.selectedSegmentIndex = 0;
    _tabs.selectedSegmentTintColor = color(0x416158);
    [_tabs addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    [_card addSubview:_tabs];
    _scroll = [UIScrollView new];
    _scroll.delaysContentTouches = NO;
    [_card addSubview:_scroll];
    _body = [UIStackView new];
    _body.axis = UILayoutConstraintAxisVertical;
    _body.spacing = 12;
    [_scroll addSubview:_body];
    [window addSubview:self];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect safe = self.safeAreaLayoutGuide.layoutFrame;
    CGFloat width = MIN(454, safe.size.width-20);
    CGFloat height = MIN(438, safe.size.height-20);
    self.card.bounds = CGRectMake(0,0,width,height);
    self.card.center = CGPointMake(CGRectGetMidX(safe),CGRectGetMidY(safe));
    self.tabs.frame = CGRectMake(20,64,width-40,34);
    self.scroll.frame = CGRectMake(20,114,width-40,height-128);
    CGSize size = [self.body systemLayoutSizeFittingSize:CGSizeMake(width-40,0)
                         withHorizontalFittingPriority:UILayoutPriorityRequired
                               verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    self.body.frame = (CGRect){CGPointZero, size};
    self.scroll.contentSize = size;
}

- (void)toggle {
    self.hidden = !self.hidden;
    if (!self.hidden) {
        [self.superview bringSubviewToFront:self];
        [self refresh];
    }
}

- (void)add:(UIView *)view {
    [self.body addArrangedSubview:view];
}

- (void)choices:(NSArray<NSString *> *)names values:(NSArray<NSNumber *> *)values
          value:(float)value handler:(void (^)(float))handler {
    NSMutableArray *buttons = [NSMutableArray array];
    for (NSUInteger i = 0; i < values.count; ++i) {
        float option = values[i].floatValue;
        [buttons addObject:button(names[i], option == value, ^{ handler(option); })];
    }
    [self add:row(buttons,YES)];
}

- (void)refresh {
    if (self.hidden) return;
    for (UIView *view in self.body.arrangedSubviews) [view removeFromSuperview];
    __weak BattleControls *weak = self;
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    switch (self.tabs.selectedSegmentIndex) {
    case 0: {
        float speed = [self.actions gameRate];
        [self add:label(speed > 0 ? @"Game speed" : @"Game paused", 16, YES)];
        [self choices:@[@"¼×",@"½×",@"1×",@"1.5×",@"2×",@"3×",@"4×"]
                values:@[@0.25,@0.5,@1,@1.5,@2,@3,@4] value:speed
               handler:^(float rate) { [weak.actions pickRate:rate]; [weak refresh]; }];
        UIButton *pause = button([self.actions ownsPause] ? @"Resume  ⌥P" : @"Pause  ⌥P", NO,
            ^{ [weak.actions togglePause]; [weak refresh]; });
        pause.enabled = speed > 0 || [self.actions ownsPause];
        [self add:row(@[pause,button(@"Fit window  ⌥W",NO,^{ [weak.actions fitWindow]; })],YES)];
        [self add:button([prefs boolForKey:@"ShowMeter"] ? @"Hide FPS and speed  ⌥H" : @"Show FPS and speed  ⌥H",NO,^{
            [weak.actions toggleMeter]; [weak refresh];
        })];
        [self add:label(@"Keyboard",16,YES)];
        [self add:label(@"⌥ ← / →    Change speed       ⌥ ↓    Reset\n⌥ M    Controls       ⌥ B    Busy waves\n⌥ F    Toggle 60 FPS / High refresh",14,NO)];
        [self add:label(@"The game keeps running here. Pause to plan your next move.",13,NO)];
        break;
    }
    case 1: {
        [self add:button(self.prior ? @"Restore previous settings  ⌥B" : @"Busy waves  ⌥B",YES,^{
            [weak toggleRush];
        })];
        [self add:label(@"Busy waves starts at 60% scale and cuts visual effects. Game speed stays unchanged.",14,NO)];
        [self add:label(@"Frame limit",16,YES)];
        [self choices:@[@"30 FPS",@"60 FPS",@"High refresh"] values:@[@30,@60,@120]
                value:[prefs integerForKey:@"FrameLimit"] ?: ([prefs boolForKey:@"LimitFPS"] ? 60 : 120)
                handler:^(float fps){ [weak.actions chooseFPS:fps]; [weak refresh]; }];
        float scale = renderScale();
        if (isfinite(scale)) {
            [self add:label([NSString stringWithFormat:@"Render scale  ·  %.0f%%",scale*100],16,YES)];
            [self choices:@[@"Auto",@"60%",@"80%",@"100%"] values:@[@0,@60,@80,@100]
                    value:[prefs integerForKey:@"SceneScale"]
                    handler:^(float size){ [weak.actions chooseScale:size]; [weak refresh]; }];
            [self add:label(@"Auto lowers detail when FPS falls and restores it after sustained recovery.",13,NO)];
        }
        break;
    }
    case 2: {
        for (int i=0; i<sizeof(effects)/sizeof(effects[0]); ++i) {
            Effect effect = effects[i];
            bool value = false;
            if (!configFlag(effect.key, &value, false)) continue;
            UISwitch *control = [UISwitch new];
            control.onTintColor = color(0x418158);
            control.on = value != effect.inverted;
            [control addAction:[UIAction actionWithHandler:^(UIAction *action){
                UISwitch *sender = action.sender;
                bool update = sender.on != effect.inverted;
                if (!configFlag(effect.key, &update, true)) sender.on = !sender.on;
            }] forControlEvents:UIControlEventValueChanged];
            [self add:row(@[label(effect.title,15,YES),control],NO)];
        }
        break;
    }
    case 3: {
        [self add:label(@"Local backups", 17, YES)];
        [self add:label(@"Save your current level in the game first. Backups include progress and saved levels already written to disk.", 15, NO)];
        UIButton *save = button(self.copying ? @"Verifying…" : @"Back up saved games", YES, ^{
            if (weak.copying) return;
            weak.copying = YES;
            [weak refresh];
            backupSaves(^(BOOL ok) {
                weak.copying = NO;
                weak.backupNote = ok ? @"Backup verified" : @"Backup failed. Save in game and retry.";
                [weak refresh];
            });
        });
        save.enabled = !self.copying;
        [self add:save];
        if (self.backupNote) [self add:label(self.backupNote, 15, YES)];
        [self add:label(lastBackup(), 14, NO)];
        [self add:button(@"Copy backup folder path", NO, ^{
            NSURL *root = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
            UIPasteboard.generalPasteboard.string = [root URLByAppendingPathComponent:@"Fusion Backups"].path;
            weak.backupNote = @"Path copied. Use ⇧⌘G in Finder.";
            [weak refresh];
        })];
        break;
    }
    }
    self.scroll.contentOffset = CGPointZero;
    [self setNeedsLayout];
}

- (void)restoreSession {
    if (!self.prior) return;
    for (int i=0; i<quietCount; i++) {
        Effect e = effects[i];
        bool value = e.inverted;
        if (self.prior[@(e.key)]) configFlag(e.key,&value,true);
    }
}

- (void)toggleRush {
    BOOL restore = self.prior != nil;
    NSMutableDictionary *before = [NSMutableDictionary dictionary];
    for (int i=0; i<quietCount; i++) {
        Effect e = effects[i];
        NSString *key = @(e.key);
        bool current = false;
        if (!configFlag(e.key,&current,false)) continue;
        if (restore && !self.prior[key]) continue;
        before[key] = @(current);
        bool next = restore ? [self.prior[key] boolValue] : e.inverted;
        configFlag(e.key,&next,true);
    }
    before[@"scale"] = @([NSUserDefaults.standardUserDefaults integerForKey:@"SceneScale"]);
    [self.actions chooseScale:restore ? [self.prior[@"scale"] intValue] : 60];
    self.prior = restore ? nil : before;
    NSUserDefaults *prefs = NSUserDefaults.standardUserDefaults;
    if (restore) [prefs removeObjectForKey:@"BeforeBusyWaves"];
    else [prefs setObject:before forKey:@"BeforeBusyWaves"];
    [self.actions show:restore ? @"Settings restored" : @"Busy waves on"];
    [self refresh];
}
@end
