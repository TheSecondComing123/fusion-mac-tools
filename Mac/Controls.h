// SPDX-License-Identifier: AGPL-3.0-only
#import <UIKit/UIKit.h>

@protocol BattleActions <NSObject>
- (float)gameRate;
- (void)pickRate:(float)rate;
- (void)togglePause;
- (BOOL)ownsPause;
- (void)fitWindow;
- (void)chooseFPS:(int)fps;
- (void)chooseScale:(int)scale;
- (void)toggleMeter;
- (void)show:(NSString *)message;
@end

@interface BattleControls : UIView
- (instancetype)initWithWindow:(UIWindow *)window actions:(id<BattleActions>)actions;
- (void)toggle;
- (void)refresh;
- (void)toggleRush;
- (void)restoreSession;
@end
