#import "CameraViewController.h"
#import "FrameView.h"
#import "GalleryViewController.h"
#import "KidsIconView.h"
#import "MediaStore.h"
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import "MediaItemViewController.h"

@interface CameraViewController () <AVCaptureFileOutputRecordingDelegate>
@property (nonatomic, assign) CameraMode mode;
@property (nonatomic, strong) AVCaptureSession *session;
@property (nonatomic, strong) dispatch_queue_t sessionQueue;
@property (nonatomic, strong) UILabel *captureLabel;
@property (nonatomic, strong) UILabel *recentLabel;
@property (nonatomic, strong) UILabel *recentVideoBadge;
@property (nonatomic, assign) BOOL cameraVisible;
@property (nonatomic, assign) BOOL capturePending;
@property (nonatomic, assign) BOOL requestingPermissions;
@property (nonatomic, strong) AVCaptureDeviceInput *videoInput;
@property (nonatomic, strong) AVCaptureDeviceInput *audioInput;
@property (nonatomic, strong) AVCaptureStillImageOutput *stillImageOutput;
@property (nonatomic, strong) AVCaptureMovieFileOutput *movieOutput;
@property (nonatomic, strong) FrameView *frameView;
@property (nonatomic, strong) UIButton *captureButton;
@property (nonatomic, strong) UIView *captureRing;
@property (nonatomic, strong) UIView *captureFill;
@property (nonatomic, strong) UIButton *recentButton;
@property (nonatomic, strong) UIImageView *recentImageView;
@property (nonatomic, strong) KidsMediaItem *recentItem;
@property (nonatomic, strong) KidsIconView *recentPlaceholderIcon;
@property (nonatomic, strong) UIButton *flipButton;
@property (nonatomic, strong) UIButton *modeButton;
@property (nonatomic, strong) UILabel *recordingLabel;
@property (nonatomic, strong) UILabel *messageLabel;
@property (nonatomic, strong) NSTimer *recordingTimer;
@property (nonatomic, assign) NSTimeInterval recordingStartTime;
@property (nonatomic, assign) BOOL configured;
@property (nonatomic, assign) BOOL recording;
@property (nonatomic, assign) BOOL usingFrontCamera;
@end

@implementation CameraViewController

- (instancetype)initWithMode:(CameraMode)mode {
    self = [super init];
    if (self) {
        _mode = mode;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    self.session = [[AVCaptureSession alloc] init];
    self.sessionQueue = dispatch_queue_create("com.tsiens.kidsios.camera", DISPATCH_QUEUE_SERIAL);
    self.session.sessionPreset = AVCaptureSessionPresetHigh;
    self.frameView = [[FrameView alloc] initWithSession:self.session];
    [self.view addSubview:self.frameView];

    self.captureLabel = [self caption];
    self.recentLabel = [self caption];
    self.recentLabel.text = @"相册";
    for (UILabel *label in @[self.captureLabel, self.recentLabel]) {
        label.textColor = [UIColor whiteColor];
        label.shadowColor = [UIColor blackColor];
        label.shadowOffset = CGSizeMake(0.0, 1.0);
    }
    [self.view addSubview:self.captureLabel];
    [self.view addSubview:self.recentLabel];

    self.captureButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.captureButton.backgroundColor = [UIColor clearColor];
    [self.captureButton addTarget:self action:@selector(captureButtonPressed) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.captureButton];

    self.captureRing = [[UIView alloc] init];
    self.captureRing.userInteractionEnabled = NO;
    self.captureRing.backgroundColor = [UIColor whiteColor];
    self.captureRing.layer.borderWidth = 4.0;
    self.captureRing.layer.borderColor = KidsColor(0x4D3A6E).CGColor;
    [self.captureButton addSubview:self.captureRing];

    self.captureFill = [[UIView alloc] init];
    self.captureFill.userInteractionEnabled = NO;
    self.captureFill.backgroundColor = [UIColor whiteColor];
    [self.captureButton addSubview:self.captureFill];

    self.recentButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.recentButton.backgroundColor = [UIColor whiteColor];
    self.recentButton.accessibilityLabel = @"相册";
    self.recentButton.layer.cornerRadius = 12.0;
    self.recentButton.layer.borderWidth = 2.0;
    self.recentButton.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
    self.recentButton.clipsToBounds = YES;
    [self.recentButton addTarget:self action:@selector(openGallery) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.recentButton];

    self.recentImageView = [[UIImageView alloc] init];
    self.recentImageView.contentMode = UIViewContentModeScaleAspectFill;
    self.recentImageView.clipsToBounds = YES;
    self.recentImageView.userInteractionEnabled = NO;
    [self.recentButton addSubview:self.recentImageView];

    self.recentPlaceholderIcon = [[KidsIconView alloc] initWithIconType:KidsIconTypeGallery];
    [self.recentButton addSubview:self.recentPlaceholderIcon];
    self.recentVideoBadge = [self caption];
    self.recentVideoBadge.text = @"▶";
    self.recentVideoBadge.font = [UIFont boldSystemFontOfSize:10.0];
    self.recentVideoBadge.textColor = [UIColor whiteColor];
    self.recentVideoBadge.backgroundColor = KidsColor(0x4D3A6E);
    self.recentVideoBadge.layer.cornerRadius = 8.0;
    self.recentVideoBadge.layer.masksToBounds = YES;
    [self.recentButton addSubview:self.recentVideoBadge];

    self.flipButton = KidsIconButton(KidsIconTypeFlip, @"翻转", [UIColor clearColor]);
    [self.flipButton addTarget:self action:@selector(flipCamera) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.flipButton];

    self.modeButton = KidsIconButton(KidsIconTypeVideo, @"去摄像", KidsColor(0xFFF8F1));
    [self.modeButton addTarget:self action:@selector(switchCaptureMode) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.modeButton];

    self.recordingLabel = [[UILabel alloc] init];
    self.recordingLabel.textColor = [UIColor whiteColor];
    self.recordingLabel.textAlignment = NSTextAlignmentCenter;
    self.recordingLabel.font = [UIFont boldSystemFontOfSize:16.0];
    self.recordingLabel.backgroundColor = KidsColor(0xA82349);
    self.recordingLabel.layer.cornerRadius = 19.0;
    self.recordingLabel.layer.masksToBounds = YES;
    self.recordingLabel.hidden = YES;
    [self.view addSubview:self.recordingLabel];
    self.messageLabel = [[UILabel alloc] init];
    self.messageLabel.textColor = [UIColor whiteColor];
    self.messageLabel.textAlignment = NSTextAlignmentCenter;
    self.messageLabel.font = [UIFont boldSystemFontOfSize:14.0];
    self.messageLabel.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.62];
    self.messageLabel.layer.cornerRadius = 9.0;
    self.messageLabel.layer.masksToBounds = YES;
    self.messageLabel.hidden = YES;
    [self.view addSubview:self.messageLabel];

    self.navigationItem.hidesBackButton = YES;
    [self updateModeButton];
    [self updateCaptureButtonAnimated:NO];
    [self updateControls];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(appDidEnterBackground:) name:@"KidsIOSAppDidEnterBackground" object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
    self.cameraVisible = YES;
    [self refreshRecentItem];
    if (self.configured) {
        [self startSession];
    } else if (!self.requestingPermissions) {
        [self requestPermissions];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    self.cameraVisible = NO;
    if (self.capturePending || self.recording) {
        [self stopRecording];
    }
    [self stopSession];
    [self.recordingTimer invalidate];
    self.recordingTimer = nil;
}

- (UILabel *)caption {
    UILabel *label = [[UILabel alloc] init];
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = KidsColor(0x302743);
    label.font = [UIFont boldSystemFontOfSize:14.0];
    label.userInteractionEnabled = NO;
    return label;
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGRect bounds = self.view.bounds;
    CGFloat width = CGRectGetWidth(bounds);
    CGFloat height = CGRectGetHeight(bounds);
    CGFloat midX = CGRectGetMidX(bounds);
    self.frameView.frame = bounds;
    CGFloat captureSize = 78.0;
    CGFloat captureY = height - 130.0;
    self.captureButton.frame = CGRectMake(midX - captureSize / 2.0, captureY, captureSize, captureSize);
    self.captureRing.frame = self.captureButton.bounds;
    self.captureRing.layer.cornerRadius = captureSize / 2.0;
    [self layoutCaptureFill];
    self.captureLabel.frame = CGRectMake(midX - 56.0, captureY + 85.0, 112.0, 29.0);

    self.recentButton.frame = CGRectMake(22.0, captureY + 20.0, 54.0, 54.0);
    self.recentImageView.frame = CGRectInset(self.recentButton.bounds, 3.0, 3.0);
    self.recentImageView.layer.cornerRadius = 9.0;
    self.recentPlaceholderIcon.frame = CGRectInset(self.recentButton.bounds, 7.0, 7.0);
    self.recentVideoBadge.frame = CGRectMake(6.0, 31.0, 17.0, 17.0);
    self.recentLabel.frame = CGRectMake(17.0, captureY + 76.0, 64.0, 24.0);

    self.flipButton.frame = CGRectMake(width - 83.0, captureY + 11.0, 66.0, 85.0);
    KidsLayoutIconButton(self.flipButton, @"翻转");
    UIView *flipIcon = [self.flipButton viewWithTag:101];
    flipIcon.frame = CGRectMake(5.0, 3.0, 56.0, 56.0);
    flipIcon.layer.shadowColor = [UIColor whiteColor].CGColor;
    flipIcon.layer.shadowOpacity = 0.9;
    flipIcon.layer.shadowRadius = 2.0;
    flipIcon.layer.shadowOffset = CGSizeZero;
    UILabel *flipLabel = (UILabel *)[self.flipButton viewWithTag:102];
    flipLabel.frame = CGRectMake(0.0, 60.0, 66.0, 22.0);
    flipLabel.textColor = [UIColor whiteColor];
    flipLabel.shadowColor = [UIColor blackColor];
    flipLabel.shadowOffset = CGSizeMake(0.0, 1.0);
    self.modeButton.frame = CGRectMake(width - 94.0, 9.0, 80.0, 44.0);
    [self layoutTopButton:self.modeButton title:self.mode == CameraModePhoto ? @"去摄像" : @"去拍照"];
    self.recordingLabel.frame = CGRectMake(midX - 39.0, 12.0, 78.0, 38.0);
    self.messageLabel.frame = CGRectMake(midX - 115.0, captureY - 42.0, 230.0, 30.0);
}

- (void)layoutTopButton:(UIButton *)button title:(NSString *)title {
    KidsLayoutIconButton(button, title);
    UIView *art = [button viewWithTag:101];
    UILabel *label = (UILabel *)[button viewWithTag:102];
    art.frame = CGRectMake(8.0, 10.0, 24.0, 24.0);
    label.frame = CGRectMake(33.0, 0.0, CGRectGetWidth(button.bounds) - 39.0, 44.0);
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)appDidEnterBackground:(NSNotification *)notification {
    self.cameraVisible = NO;
    [self stopRecording];
    [self stopSession];
}

- (void)requestPermissions {
    self.requestingPermissions = YES;
    [self updateControls];
    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL granted) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!self.cameraVisible) {
                self.requestingPermissions = NO;
                [self updateControls];
                return;
            }
            if (!granted) {
                self.requestingPermissions = NO;
                self.configured = NO;
                [self showMessage:@"请在设置里允许使用相机"];
                [self updateControls];
                return;
            }
            if (self.mode == CameraModeVideo &&
                [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio] == AVAuthorizationStatusNotDetermined) {
                [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL microphoneGranted) {
                    dispatch_async(dispatch_get_main_queue(), ^{ [self finishPermissionRequest]; });
                }];
            } else {
                [self finishPermissionRequest];
            }
        });
    }];
}

- (void)finishPermissionRequest {
    self.requestingPermissions = NO;
    if (self.cameraVisible) {
        [self configureCameraUsingFront:self.usingFrontCamera];
    }
    [self updateControls];
}

- (AVCaptureDevice *)cameraDeviceWithFrontPosition:(BOOL)front {
    AVCaptureDevicePosition position = front ? AVCaptureDevicePositionFront : AVCaptureDevicePositionBack;
    for (AVCaptureDevice *device in [AVCaptureDevice devicesWithMediaType:AVMediaTypeVideo]) {
        if (device.position == position) {
            return device;
        }
    }
    return [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
}

- (void)configureCameraUsingFront:(BOOL)front {
    [self stopSession];
    AVCaptureDevice *device = [self cameraDeviceWithFrontPosition:front];
    AVCaptureDeviceInput *videoInput = device ? [AVCaptureDeviceInput deviceInputWithDevice:device error:NULL] : nil;
    if (!videoInput) {
        [self showMessage:@"摄像头暂不可用"];
        if (self.configured) [self startSession];
        return;
    }

    AVCaptureDeviceInput *audioInput = nil;
    if (self.mode == CameraModeVideo &&
        [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio] == AVAuthorizationStatusAuthorized) {
        AVCaptureDevice *microphone = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeAudio];
        if (microphone) audioInput = [AVCaptureDeviceInput deviceInputWithDevice:microphone error:NULL];
    }

    [self.session beginConfiguration];
    AVCaptureDeviceInput *previous = self.videoInput;
    if (previous) [self.session removeInput:previous];
    if ([self.session canAddInput:videoInput]) {
        [self.session addInput:videoInput];
        self.videoInput = videoInput;
    } else if (previous && [self.session canAddInput:previous]) {
        [self.session addInput:previous];
    } else {
        self.videoInput = nil;
    }

    if (self.audioInput) [self.session removeInput:self.audioInput];
    self.audioInput = nil;
    if (audioInput && [self.session canAddInput:audioInput]) {
        [self.session addInput:audioInput];
        self.audioInput = audioInput;
    }

    if (self.stillImageOutput) [self.session removeOutput:self.stillImageOutput];
    if (self.movieOutput) [self.session removeOutput:self.movieOutput];
    self.stillImageOutput = nil;
    self.movieOutput = nil;

    AVCaptureOutput *output;
    if (self.mode == CameraModePhoto) {
        AVCaptureStillImageOutput *still = [[AVCaptureStillImageOutput alloc] init];
        still.outputSettings = @{AVVideoCodecKey: AVVideoCodecJPEG};
        output = still;
    } else {
        AVCaptureMovieFileOutput *movie = [[AVCaptureMovieFileOutput alloc] init];
        if ([movie respondsToSelector:NSSelectorFromString(@"setUsesApplicationAudioSession:")]) {
            SEL setter = NSSelectorFromString(@"setUsesApplicationAudioSession:");
            void (*setValue)(id, SEL, BOOL) = (void (*)(id, SEL, BOOL))[movie methodForSelector:setter];
            if (setValue) setValue(movie, setter, YES);
        }
        output = movie;
    }
    BOOL added = self.videoInput && [self.session canAddOutput:output];
    if (added) {
        [self.session addOutput:output];
        if (self.mode == CameraModePhoto) self.stillImageOutput = (AVCaptureStillImageOutput *)output;
        else self.movieOutput = (AVCaptureMovieFileOutput *)output;
    }
    [self.session commitConfiguration];

    AVCaptureConnection *connection = [output connectionWithMediaType:AVMediaTypeVideo];
    if ([connection isVideoOrientationSupported]) connection.videoOrientation = AVCaptureVideoOrientationPortrait;
    self.usingFrontCamera = self.videoInput.device.position == AVCaptureDevicePositionFront;
    self.configured = added && connection != nil;
    if (self.configured) {
        self.messageLabel.hidden = YES;
        [self startSession];
    } else {
        [self showMessage:@"相机暂不可用"];
    }
    [self updateControls];
}

- (void)startSession {
    if (!self.cameraVisible) return;
    AVCaptureSession *session = self.session;
    dispatch_async(self.sessionQueue, ^{ [session startRunning]; });
}

- (void)stopSession {
    AVCaptureSession *session = self.session;
    dispatch_sync(self.sessionQueue, ^{ [session stopRunning]; });
}

- (void)captureButtonPressed {
    AudioServicesPlaySystemSound(1108);
    if (self.mode == CameraModeVideo) {
        if (self.recording) {
            [self stopRecording];
        } else {
            [self startRecording];
        }
    } else {
        [self capturePhoto];
    }
}

- (void)capturePhoto {
    if (!self.configured || self.recording) {
        return;
    }
    AVCaptureConnection *connection = [self.stillImageOutput connectionWithMediaType:AVMediaTypeVideo];
    if (!connection) {
        [self showMessage:@"相机还没准备好"];
        return;
    }
    self.capturePending = YES;
    [self updateControls];
    [self.stillImageOutput captureStillImageAsynchronouslyFromConnection:connection
        completionHandler:^(CMSampleBufferRef imageDataSampleBuffer, NSError *error) {
            NSData *data = nil;
            if (!error && imageDataSampleBuffer) {
                data = [AVCaptureStillImageOutput jpegStillImageNSDataRepresentation:imageDataSampleBuffer];
            }
            [[MediaStore sharedStore] saveImageData:data completion:^(KidsSaveResult result) {
                self.capturePending = NO;
                [self updateControls];
                if (result != KidsSaveFailed) {
                    [self flashCaptureButton];
                    [self refreshRecentItem];
                }
                [self showSaveResult:result];
            }];
        }];
}

- (void)startRecording {
    if (!self.configured || self.capturePending || !self.session.running) return;
    if (!self.audioInput) {
        [self showMessage:@"麦克风不可用，请检查权限"];
        return;
    }
    AudioServicesPlaySystemSound(1113);
    self.capturePending = YES;
    [self updateControls];
    NSString *fileName = [[[NSUUID UUID] UUIDString] stringByAppendingPathExtension:@"mov"];
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:fileName];
    [self.movieOutput startRecordingToOutputFileURL:[NSURL fileURLWithPath:path] recordingDelegate:self];
}

- (void)stopRecording {
    if (self.movieOutput.isRecording) {
        AudioServicesPlaySystemSound(1114);
        self.capturePending = YES;
        self.recording = NO;
        [self.recordingTimer invalidate];
        self.recordingTimer = nil;
        [self updateControls];
        [self updateCaptureButtonAnimated:NO];
        [self.movieOutput stopRecording];
    }
}

- (void)captureOutput:(AVCaptureFileOutput *)captureOutput
didStartRecordingToOutputFileAtURL:(NSURL *)fileURL
      fromConnections:(NSArray *)connections {
    dispatch_async(dispatch_get_main_queue(), ^{
        self.recording = YES;
        self.capturePending = NO;
        self.recordingStartTime = [NSProcessInfo processInfo].systemUptime;
        self.recordingLabel.text = @"00:00";
        [self updateControls];
        [self updateCaptureButtonAnimated:YES];
        if (!self.cameraVisible) {
            [self stopRecording];
            return;
        }

        self.recordingTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                               target:self
                                                             selector:@selector(updateRecordingTime)
                                                             userInfo:nil
                                                              repeats:YES];
    });
}

- (void)captureOutput:(AVCaptureFileOutput *)captureOutput
didFinishRecordingToOutputFileAtURL:(NSURL *)outputFileURL
      fromConnections:(NSArray *)connections
                error:(NSError *)error {
    BOOL finished = !error || [error.userInfo[AVErrorRecordingSuccessfullyFinishedKey] boolValue];
    void (^complete)(KidsSaveResult) = ^(KidsSaveResult result) {
        [[NSFileManager defaultManager] removeItemAtURL:outputFileURL error:NULL];
        self.recording = NO;
        [self.recordingTimer invalidate];
        self.recordingTimer = nil;
        self.capturePending = NO;
        [self updateControls];
        [self updateCaptureButtonAnimated:YES];
        if (result != KidsSaveFailed) [self refreshRecentItem];
        [self showSaveResult:result];
    };
    if (finished) {
        [[MediaStore sharedStore] saveVideoAtURL:outputFileURL completion:complete];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{ complete(KidsSaveFailed); });
    }
}

- (void)updateRecordingTime {
    NSInteger seconds = (NSInteger)([NSProcessInfo processInfo].systemUptime - self.recordingStartTime);
    self.recordingLabel.text = [NSString stringWithFormat:@"%02ld:%02ld", (long)(seconds / 60), (long)(seconds % 60)];
}

- (void)updateCaptureButtonAnimated:(BOOL)animated {
    void (^changes)(void) = ^{
        [self layoutCaptureFill];
    };
    if (animated) {
        [UIView animateWithDuration:0.2 animations:changes];
    } else {
        changes();
    }
}

- (void)layoutCaptureFill {
    CGSize size = self.captureButton.bounds.size;
    CGFloat fillSize = self.recording ? 34.0 : 57.0;
    self.captureFill.backgroundColor = self.mode == CameraModePhoto ? [UIColor whiteColor] : KidsColor(0xC6334F);
    self.captureFill.layer.borderWidth = self.mode == CameraModePhoto ? 2.0 : 0.0;
    self.captureFill.layer.borderColor = KidsColor(0xDED3F1).CGColor;
    self.captureFill.frame = CGRectMake((size.width - fillSize) / 2.0,
                                        (size.height - fillSize) / 2.0,
                                        fillSize,
                                        fillSize);
    self.captureFill.layer.cornerRadius = self.recording ? 6.0 : fillSize / 2.0;
}

- (void)flashCaptureButton {
    self.captureFill.alpha = 0.25;
    [UIView animateWithDuration:0.25 animations:^{
        self.captureFill.alpha = 1.0;
    }];
}

- (void)updateModeButton {
    BOOL photo = self.mode == CameraModePhoto;
    KidsIconView *icon = (KidsIconView *)[self.modeButton viewWithTag:101];
    icon.iconType = photo ? KidsIconTypeVideo : KidsIconTypePhoto;
    self.modeButton.accessibilityLabel = photo ? @"去摄像" : @"去拍照";
    [self.view setNeedsLayout];
}

- (void)updateControls {
    BOOL busy = self.recording || self.capturePending;
    self.captureButton.enabled = self.configured && !self.capturePending && !self.requestingPermissions;
    self.modeButton.enabled = !busy && !self.requestingPermissions;
    self.recentButton.enabled = !busy;
    self.flipButton.enabled = self.configured && !busy && !self.requestingPermissions;
    self.modeButton.alpha = self.modeButton.enabled ? 1.0 : 0.65;
    self.flipButton.alpha = self.flipButton.enabled ? 1.0 : 0.65;
    self.recentButton.alpha = self.recentButton.enabled ? 1.0 : 0.65;
    self.recordingLabel.hidden = !self.recording;
    self.captureLabel.text = self.mode == CameraModePhoto ? @"拍照" : (self.recording ? @"停止录像" : @"开始录像");
    self.captureButton.accessibilityLabel = self.captureLabel.text;
}

- (void)switchCaptureMode {
    [self stopSession];
    self.configured = NO;
    self.mode = self.mode == CameraModePhoto ? CameraModeVideo : CameraModePhoto;
    [self updateModeButton];
    [self updateCaptureButtonAnimated:NO];
    [self requestPermissions];
}

- (void)flipCamera {
    [self configureCameraUsingFront:!self.usingFrontCamera];
}

- (void)refreshRecentItem {
    KidsMediaItem *item = [[MediaStore sharedStore] latestItem];
    self.recentItem = item;
    self.recentImageView.image = nil;
    self.recentImageView.hidden = YES;
    self.recentPlaceholderIcon.hidden = NO;
    self.recentVideoBadge.hidden = !item.isVideo;
    __weak CameraViewController *weakSelf = self;
    [item requestImageAtSize:CGSizeMake(144.0, 144.0) thumbnail:YES completion:^(UIImage *image) {
        CameraViewController *camera = weakSelf;
        if (camera.recentItem != item || !image) return;
        camera.recentImageView.image = image;
        camera.recentImageView.hidden = NO;
        camera.recentPlaceholderIcon.hidden = YES;
    }];
}

- (void)showSaveResult:(KidsSaveResult)result {
    if (!self.cameraVisible) return;
    if (result == KidsSaveFailed) [self showMessage:@"保存失败，请再试一次"];
    if (result == KidsSavePending) [self showMessage:@"已留在 KidsIOS，等待同步到照片"];
}

- (void)showMessage:(NSString *)message {
    self.messageLabel.text = message;
    self.messageLabel.hidden = NO;
}

- (void)openGallery {
    if (self.recording) return;
    KidsMediaItem *latest = [[MediaStore sharedStore] latestItem];
    if (latest) {
        MediaItemViewController *preview = [[MediaItemViewController alloc] initWithItem:latest];
        [self.navigationController pushViewController:preview animated:YES];
    } else {
        [self showMessage:@"还没有照片或视频"];
    }
}

@end
