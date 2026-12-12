#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>

@interface SpringBoard : UIApplication
- (BOOL)isLocked;
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
- (id)_accessibilityFrontMostApplication;
- (void)requestDeviceUnlock;
@end
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (void)lockUIFromSource:(int)source withOptions:(id)options;
@property(readonly, nonatomic) UIViewController *lockScreenViewController;
@end
@interface SBBacklightController : NSObject
+ (instancetype)sharedInstance;
- (void)startFadeOutAnimationFromLockSource:(int)source;
@end
@interface SBDashBoardView : UIView
@property(nonatomic, retain) UIScrollView *scrollView;
@end
@interface NSObject (KidsHomeApplication)
- (NSString *)bundleIdentifier;
@end

static BOOL kidsEnabled = NO;
static NSTimeInterval escapeDeadline = 0;
static NSUInteger pendingHome = 0;
static BOOL startupLaunchPending = YES;
static NSTimeInterval ignoreWakeUntil = 0;
static __weak UIScrollView *lockScrollView = nil;
static BOOL lockScrollChanged = NO;
static BOOL lockScrollWasEnabled = NO;

static void updateLockScroll(UIScrollView *scroll) {
    if (lockScrollView != scroll) {
        if (lockScrollChanged && lockScrollView) lockScrollView.scrollEnabled = lockScrollWasEnabled;
        lockScrollView = scroll;
        lockScrollChanged = NO;
    }
    if (!scroll || ![scroll respondsToSelector:@selector(isScrollEnabled)] ||
        ![scroll respondsToSelector:@selector(setScrollEnabled:)]) return;
    if (kidsEnabled) {
        if (!lockScrollChanged) {
            lockScrollWasEnabled = scroll.scrollEnabled;
            lockScrollChanged = YES;
            NSLog(@"KidsHome: restricting lock screen scroll view %@", NSStringFromClass([scroll class]));
        }
        scroll.scrollEnabled = NO;
    } else if (lockScrollChanged) {
        scroll.scrollEnabled = lockScrollWasEnabled;
        lockScrollChanged = NO;
    }
}

static void post(CFStringRef name) {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), name, NULL, NULL, true);
}

static void received(CFNotificationCenterRef center, void *observer, CFStringRef name,
                     const void *object, CFDictionaryRef info) {
    NSString *notificationName = [(__bridge NSString *)name copy];
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([notificationName isEqualToString:@"com.tsiens.kidsios.enable"]) {
            kidsEnabled = YES;
            startupLaunchPending = NO;
            updateLockScroll(lockScrollView);
        }
        else if ([notificationName isEqualToString:@"com.tsiens.kidsios.arm"]) escapeDeadline = [NSProcessInfo processInfo].systemUptime + 3.0;
        else if ([notificationName isEqualToString:@"com.tsiens.kidsios.disarm"]) escapeDeadline = 0;
        else if ([notificationName isEqualToString:@"com.tsiens.kidsios.homeack"]) pendingHome++;
    });
}

static BOOL intercept(void) {
    SpringBoard *board = (SpringBoard *)[UIApplication sharedApplication];
    return kidsEnabled && [board respondsToSelector:@selector(isLocked)] && ![board isLocked];
}

static BOOL restrictLockedGestures(void) {
    SpringBoard *board = (SpringBoard *)[UIApplication sharedApplication];
    return kidsEnabled && [board respondsToSelector:@selector(isLocked)] && [board isLocked];
}

static void launchAfterUnlock(void) {
    if (!startupLaunchPending) return;
    SpringBoard *board = (SpringBoard *)[UIApplication sharedApplication];
    if (![board respondsToSelector:@selector(isLocked)] || [board isLocked]) return;
    startupLaunchPending = NO;
    if ([board respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)]) {
        [board launchApplicationWithIdentifier:@"com.tsiens.kidsios" suspended:NO];
    }
}

%hook SBHomeHardwareButtonActions
- (void)performSinglePressUpActions {
    if (!intercept()) {
        SpringBoard *board = (SpringBoard *)[UIApplication sharedApplication];
        BOOL wakeKids = kidsEnabled && [board respondsToSelector:@selector(isLocked)] && [board isLocked] &&
                        [NSProcessInfo processInfo].systemUptime > ignoreWakeUntil;
        %orig;
        if (wakeKids && [board respondsToSelector:@selector(requestDeviceUnlock)]) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [board requestDeviceUnlock];
            });
        }
        return;
    }
    if (escapeDeadline > 0 && [NSProcessInfo processInfo].systemUptime <= escapeDeadline) {
        kidsEnabled = NO;
        updateLockScroll(lockScrollView);
        escapeDeadline = 0;
        %orig;
        return;
    }
    escapeDeadline = 0;
    SpringBoard *board = (SpringBoard *)[UIApplication sharedApplication];
    id front = [board respondsToSelector:@selector(_accessibilityFrontMostApplication)] ? [board _accessibilityFrontMostApplication] : nil;
    NSString *identifier = [front respondsToSelector:@selector(bundleIdentifier)] ? [front bundleIdentifier] : nil;
    if (![identifier isEqualToString:@"com.tsiens.kidsios"]) {
        if (![board respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)] ||
            ![board launchApplicationWithIdentifier:@"com.tsiens.kidsios" suspended:NO]) {
            kidsEnabled = NO;
            updateLockScroll(lockScrollView);
            %orig;
        }
        return;
    }
    NSUInteger request = ++pendingHome;
    post(CFSTR("com.tsiens.kidsios.returnhome"));
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (pendingHome == request) {
            kidsEnabled = NO;
            updateLockScroll(lockScrollView);
        }
    });
}
- (void)performDoublePressDownActions { if (!intercept()) %orig; }
- (void)performTriplePressUpActions { if (!intercept()) %orig; }
- (void)performLongPressActions {
    if (!intercept()) { %orig; return; }
    Class cls = NSClassFromString(@"SBLockScreenManager");
    SBLockScreenManager *manager = [cls respondsToSelector:@selector(sharedInstance)] ? [cls sharedInstance] : nil;
    if ([manager respondsToSelector:@selector(lockUIFromSource:withOptions:)]) {
        ignoreWakeUntil = [NSProcessInfo processInfo].systemUptime + 1.0;
        [manager lockUIFromSource:1 withOptions:nil];
        UIViewController *controller = [manager respondsToSelector:@selector(lockScreenViewController)] ? manager.lockScreenViewController : nil;
        UIView *lockView = controller.isViewLoaded ? controller.view : nil;
        NSLog(@"KidsHome: lock controller %@, view %@", NSStringFromClass([controller class]), NSStringFromClass([lockView class]));
        if ([lockView isKindOfClass:NSClassFromString(@"SBDashBoardView")]) {
            updateLockScroll(((SBDashBoardView *)lockView).scrollView);
        }
        Class backlightClass = NSClassFromString(@"SBBacklightController");
        SBBacklightController *backlight = [backlightClass respondsToSelector:@selector(sharedInstance)] ? [backlightClass sharedInstance] : nil;
        if ([backlight respondsToSelector:@selector(startFadeOutAnimationFromLockSource:)]) {
            [backlight startFadeOutAnimationFromLockSource:1];
        }
    } else { %orig; }
}
%end

%hook SBNotificationCenterController
- (BOOL)gestureRecognizerShouldBegin:(id)recognizer {
    if (kidsEnabled) return NO;
    return %orig;
}
%end

%hook SBControlCenterController
- (BOOL)gestureRecognizerShouldBegin:(id)recognizer {
    if (restrictLockedGestures()) return NO;
    return %orig;
}
- (BOOL)allowShowTransitionSystemGesture {
    if (restrictLockedGestures()) return NO;
    return %orig;
}
%end

%hook SBDashBoardView
- (void)_layoutScrollView {
    %orig;
    if ([self respondsToSelector:@selector(scrollView)]) {
        updateLockScroll(self.scrollView);
    }
}
- (void)layoutSubviews {
    %orig;
    if ([self respondsToSelector:@selector(scrollView)]) {
        updateLockScroll(self.scrollView);
    }
}
%end

%hook SBDashBoardPasscodeViewController
- (void)passcodeLockViewEmergencyCallButtonPressed:(id)view {
    if (!kidsEnabled) %orig;
}
%end

%hook SBLockScreenManager
- (BOOL)_finishUIUnlockFromSource:(int)source withOptions:(id)options {
    BOOL unlocked = %orig;
    if (unlocked) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ launchAfterUnlock(); });
    }
    return unlocked;
}
%end

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ launchAfterUnlock(); });
}
%end

%ctor {
    CFNotificationCenterRef center = CFNotificationCenterGetDarwinNotifyCenter();
    for (NSString *name in @[@"com.tsiens.kidsios.enable", @"com.tsiens.kidsios.arm",
                             @"com.tsiens.kidsios.disarm", @"com.tsiens.kidsios.homeack"]) {
        CFNotificationCenterAddObserver(center, NULL, received, (__bridge CFStringRef)name, NULL,
                                        CFNotificationSuspensionBehaviorDeliverImmediately);
    }
}
