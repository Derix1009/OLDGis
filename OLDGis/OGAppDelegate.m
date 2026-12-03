#import "OGAppDelegate.h"
#import "OGRootViewController.h"

@implementation OGAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    self.window.rootViewController = [[OGRootViewController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}

@end
