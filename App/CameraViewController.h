#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, CameraMode) {
    CameraModePhoto,
    CameraModeVideo
};

@interface CameraViewController : UIViewController

- (instancetype)initWithMode:(CameraMode)mode;

@end
