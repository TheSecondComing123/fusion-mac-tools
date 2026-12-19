// SPDX-License-Identifier: AGPL-3.0-only
#import <UIKit/UIKit.h>
#import <mach-o/ldsyms.h>

@protocol GameRuntime
+ (instancetype)getInstance;
- (void)setDataBundleId:(const char *)bundleId;
- (void)setExecuteHeader:(const struct mach_header_64 *)header;
- (void)runUIApplicationMainWithArgc:(int)argc argv:(char **)argv;
@end

void installSpeedPanel(NSBundle *framework);
int main(int argc, char **argv) {
    @autoreleasepool {
        NSBundle *host = NSBundle.mainBundle;
        NSString *root = [host pathForResource:@"Game" ofType:@"bundle"];
        NSBundle *game = root ? [NSBundle bundleWithPath:root] : nil;
        NSString *path = [host.privateFrameworksPath stringByAppendingPathComponent:@"UnityFramework.framework"];
        if (!game.bundleIdentifier || ![NSBundle bundleWithIdentifier:game.bundleIdentifier]) {
            NSLog(@"Missing local game data in %@", host.resourcePath);
            return 1;
        }
        NSBundle *bundle = [NSBundle bundleWithPath:path];
        NSError *error = nil;
        if (![bundle loadAndReturnError:&error]) {
            NSLog(@"Cannot load Unity from %@: %@",path,error);
            return 1;
        }
        Class<GameRuntime> runtime = (Class<GameRuntime>)NSClassFromString(@"UnityFramework");
        id<GameRuntime> unity = [runtime getInstance];
        if (!unity) return 2;
        [unity setDataBundleId:game.bundleIdentifier.UTF8String];
        [unity setExecuteHeader:&_mh_execute_header];
        installSpeedPanel(bundle);
        [unity runUIApplicationMainWithArgc:argc argv:argv];
        return 0;
    }
}
