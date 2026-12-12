#import "AppDelegate.h"
#import "HomeViewController.h"
#import "CameraViewController.h"
#import "MediaItemViewController.h"
#import "KidsIconView.h"
#import "KidsStatusView.h"
#import <CoreFoundation/CoreFoundation.h>

static void KidsReturnHome(CFNotificationCenterRef center, void *observer, CFStringRef name,
                           const void *object, CFDictionaryRef info) {
    AppDelegate *delegate = (__bridge AppDelegate *)observer;
    dispatch_async(dispatch_get_main_queue(), ^{
        UINavigationController *navigation = (UINavigationController *)delegate.window.rootViewController;
        if ([navigation isKindOfClass:[UINavigationController class]]) {
            [navigation popToRootViewControllerAnimated:NO];
            CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                                 CFSTR("com.tsiens.kidsios.homeack"), NULL, NULL, true);
        }
    });
}

@interface AppDelegate () <UINavigationControllerDelegate>
@property (nonatomic, strong) KidsStatusView *kidsStatus;
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self,
                                    KidsReturnHome, CFSTR("com.tsiens.kidsios.returnhome"), NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.window.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.window.backgroundColor = KidsColor(0xFFF9EB);
    UINavigationController *navigationController = [[UINavigationController alloc] initWithRootViewController:[[HomeViewController alloc] init]];
    navigationController.navigationBar.barTintColor = [UIColor colorWithWhite:0.08 alpha:1.0];
    navigationController.navigationBar.translucent = NO;
    navigationController.navigationBar.tintColor = [UIColor whiteColor];
    navigationController.navigationBar.titleTextAttributes = @{NSForegroundColorAttributeName: [UIColor whiteColor]};
    navigationController.navigationBarHidden = YES;
    self.window.rootViewController = navigationController;
    [self.window makeKeyAndVisible];
    self.kidsStatus = [[KidsStatusView alloc] initWithFrame:self.window.bounds];
    [self.window addSubview:self.kidsStatus];
    navigationController.delegate = self;
    NSLog(@"KidsIOS display: screen %@; window %@", NSStringFromCGRect([UIScreen mainScreen].bounds),
          NSStringFromCGRect(self.window.bounds));
    return YES;
}

- (void)navigationController:(UINavigationController *)navigationController
       willShowViewController:(UIViewController *)viewController animated:(BOOL)animated {
    BOOL overMedia = [viewController isKindOfClass:[CameraViewController class]] ||
                     [viewController isKindOfClass:[MediaItemViewController class]];
    if ([viewController isKindOfClass:[HomeViewController class]]) {
        self.kidsStatus.hidden = NO;
        [self.kidsStatus setMonitoring:YES];
    } else {
        self.kidsStatus.hidden = YES;
        [self.kidsStatus setMonitoring:NO];
    }
    [self.kidsStatus setOverMedia:overMedia];
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR("com.tsiens.kidsios.enable"), NULL, NULL, true);
    UINavigationController *navigation = [self.window.rootViewController isKindOfClass:[UINavigationController class]]
        ? (UINavigationController *)self.window.rootViewController : nil;
    UIViewController *top = navigation.topViewController;
    BOOL home = top != nil && [top isKindOfClass:[HomeViewController class]];
    self.kidsStatus.hidden = !home;
    [self.kidsStatus setMonitoring:home];
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [self.kidsStatus setMonitoring:NO];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"KidsIOSAppDidEnterBackground" object:nil];
    UINavigationController *navigationController = (UINavigationController *)self.window.rootViewController;
    [navigationController popToRootViewControllerAnimated:NO];
}

@end
