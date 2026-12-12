#import "FrameView.h"

@interface FrameView ()
@property (nonatomic, strong) AVCaptureVideoPreviewLayer *previewLayer;
@end

@implementation FrameView

+ (Class)layerClass {
    return [AVCaptureVideoPreviewLayer class];
}

- (instancetype)initWithSession:(AVCaptureSession *)session {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.backgroundColor = [UIColor blackColor];
        AVCaptureVideoPreviewLayer *layer = (AVCaptureVideoPreviewLayer *)self.layer;
        layer.session = session;
        layer.videoGravity = AVLayerVideoGravityResizeAspectFill;
        self.previewLayer = layer;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if ([self.previewLayer.connection isVideoOrientationSupported]) {
        self.previewLayer.connection.videoOrientation = AVCaptureVideoOrientationPortrait;
    }
}

@end
