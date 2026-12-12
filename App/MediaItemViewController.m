#import "MediaItemViewController.h"
#import "KidsIconView.h"
#import <AVFoundation/AVFoundation.h>

@interface MediaItemViewController ()
@property (nonatomic, strong) KidsMediaItem *item;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) AVPlayerLayer *playerLayer;
@property (nonatomic, strong) UIButton *backButton;
@property (nonatomic, strong) UIButton *trashButton;
@property (nonatomic, strong) UIButton *mediaFrame;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIView *timeline;
@property (nonatomic, strong) UISlider *progress;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *durationLabel;
@property (nonatomic, strong) NSTimer *playbackTimer;
@property (nonatomic, strong) UILabel *loadMessage;
@property (nonatomic, assign) BOOL deletePending;
@end

@implementation MediaItemViewController

- (instancetype)initWithItem:(KidsMediaItem *)item {
    self = [super init];
    if (self) {
        _item = item;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    self.backButton = KidsIconButton(KidsIconTypeBack, @"返回", [UIColor whiteColor]);
    self.backButton.accessibilityLabel = @"返回相册";
    [self.backButton addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];

    self.trashButton = KidsIconButton(KidsIconTypeTrash, @"删除", KidsColor(0xFFE4E6));
    [self.trashButton addTarget:self action:@selector(deleteCurrentItem) forControlEvents:UIControlEventTouchUpInside];
    self.mediaFrame = [UIButton buttonWithType:UIButtonTypeCustom];
    self.mediaFrame.accessibilityLabel = @"暂停视频";
    [self.mediaFrame addTarget:self action:@selector(tapMedia) forControlEvents:UIControlEventTouchUpInside];
    self.mediaFrame.clipsToBounds = YES;
    [self.view addSubview:self.mediaFrame];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(panMedia:)];
    pan.maximumNumberOfTouches = 1;
    [self.mediaFrame addGestureRecognizer:pan];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapMedia)];
    [tap requireGestureRecognizerToFail:pan];
    [self.mediaFrame addGestureRecognizer:tap];

    self.playerLayer = [AVPlayerLayer layer];
    self.playerLayer.videoGravity = AVLayerVideoGravityResizeAspect;
    [self.mediaFrame.layer addSublayer:self.playerLayer];
    self.imageView = [[UIImageView alloc] init];
    self.imageView.contentMode = UIViewContentModeScaleAspectFit;
    [self.mediaFrame addSubview:self.imageView];
    self.loadMessage = [[UILabel alloc] init];
    self.loadMessage.textAlignment = NSTextAlignmentCenter;
    self.loadMessage.textColor = [UIColor whiteColor];
    self.loadMessage.font = [UIFont systemFontOfSize:14.0];
    [self.mediaFrame addSubview:self.loadMessage];
    [self buildPlaybackControls];

    [self.view addSubview:self.trashButton];
    [self.view addSubview:self.backButton];
    [self displayItem:self.item];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
    self.player.muted = NO;
    [self startPlaybackUpdates];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.playbackTimer invalidate];
    self.playbackTimer = nil;
    [self pausePlayback];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGSize size = self.view.bounds.size;
    CGFloat buttonsY = 9.0;
    self.backButton.frame = CGRectMake(12.0, buttonsY, 49.0, 49.0);
    self.trashButton.frame = CGRectMake(size.width - 62.0, buttonsY, 49.0, 49.0);
    KidsLayoutIconButton(self.backButton, @"返回");
    KidsLayoutIconButton(self.trashButton, @"删除");
    self.mediaFrame.frame = self.view.bounds;
    self.imageView.frame = self.mediaFrame.bounds;
    self.playerLayer.frame = self.mediaFrame.bounds;
    self.loadMessage.frame = CGRectMake(0.0, size.height / 2.0 - 18.0, size.width, 36.0);
    self.playButton.frame = CGRectMake(CGRectGetMidX(self.mediaFrame.bounds) - 28.0,
                                       CGRectGetMidY(self.mediaFrame.bounds) - 28.0, 56.0, 56.0);
    self.timeline.frame = CGRectMake(12.0, size.height - 58.0, size.width - 24.0, 44.0);
    self.progress.frame = CGRectMake(53.0, 0.0, size.width - 130.0, 44.0);
    self.elapsedLabel.frame = CGRectMake(10.0, 0.0, 40.0, 44.0);
    self.durationLabel.frame = CGRectMake(size.width - 74.0, 0.0, 40.0, 44.0);
}

- (void)buildPlaybackControls {
    self.playButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.playButton.backgroundColor = KidsColor(0x4D3A6E);
    self.playButton.layer.cornerRadius = 28.0;
    [self.playButton setImage:[UIImage imageNamed:@"play"] forState:UIControlStateNormal];
    self.playButton.accessibilityLabel = @"播放视频";
    [self.playButton addTarget:self action:@selector(togglePlayback) forControlEvents:UIControlEventTouchUpInside];
    [self.mediaFrame addSubview:self.playButton];

    self.timeline = [[UIView alloc] init];
    self.timeline.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.68];
    self.timeline.layer.cornerRadius = 15.0;
    [self.view addSubview:self.timeline];
    self.progress = [[UISlider alloc] init];
    self.progress.minimumTrackTintColor = KidsColor(0xD6C6EA);
    self.progress.maximumTrackTintColor = [UIColor colorWithWhite:1.0 alpha:0.35];
    self.progress.accessibilityLabel = @"视频进度";
    self.progress.continuous = NO;
    self.progress.enabled = NO;
    [self.progress addTarget:self action:@selector(seekPlayback:) forControlEvents:UIControlEventValueChanged];
    [self.timeline addSubview:self.progress];
    self.elapsedLabel = [[UILabel alloc] init];
    self.durationLabel = [[UILabel alloc] init];
    for (UILabel *label in @[self.elapsedLabel, self.durationLabel]) {
        label.text = @"00:00";
        label.font = [UIFont systemFontOfSize:12.0];
        label.textColor = [UIColor whiteColor];
        [self.timeline addSubview:label];
    }
    self.durationLabel.textAlignment = NSTextAlignmentRight;
}

- (void)displayItem:(KidsMediaItem *)item {
    [self displayItem:item completion:NULL];
}

- (void)displayItem:(KidsMediaItem *)item completion:(void (^)(BOOL ready))completion {
    [self.playbackTimer invalidate];
    self.playbackTimer = nil;
    [self.player pause];
    if (self.player.currentItem) {
        [[NSNotificationCenter defaultCenter] removeObserver:self name:AVPlayerItemDidPlayToEndTimeNotification
                                                      object:self.player.currentItem];
    }

    self.item = item;
    self.player = nil;
    self.playerLayer.player = nil;
    self.imageView.image = nil;
    self.loadMessage.text = nil;
    self.playerLayer.hidden = !item.isVideo;
    self.imageView.hidden = item.isVideo;
    self.timeline.hidden = !item.isVideo;
    self.progress.value = 0.0;
    [self pausePlayback];
    self.backButton.hidden = NO;
    [self refreshPlaybackProgress];

    __weak MediaItemViewController *weakSelf = self;
    void (^finish)(BOOL) = ^(BOOL ready) {
        if (completion) completion(ready);
    };
    if (item.isVideo) {
        [item requestPlayerItem:^(AVPlayerItem *playerItem) {
            MediaItemViewController *preview = weakSelf;
            if (!preview || preview.item != item) return;
            if (!playerItem) {
                preview.loadMessage.text = @"无法读取这段视频";
                finish(NO);
                return;
            }
            preview.player = [AVPlayer playerWithPlayerItem:playerItem];
            preview.player.muted = NO;
            preview.playerLayer.player = preview.player;
            [[NSNotificationCenter defaultCenter] addObserver:preview selector:@selector(playbackEnded:)
                                                         name:AVPlayerItemDidPlayToEndTimeNotification object:playerItem];
            [preview pausePlayback];
            if (preview.view.window && preview.navigationController.topViewController == preview) [preview startPlaybackUpdates];
            finish(YES);
        }];
    } else {
        CGRect screen = [UIScreen mainScreen].bounds;
        CGFloat scale = [UIScreen mainScreen].scale;
        [item requestImageAtSize:CGSizeMake(screen.size.width * scale, screen.size.height * scale) thumbnail:NO completion:^(UIImage *image) {
            MediaItemViewController *preview = weakSelf;
            if (!preview || preview.item != item) return;
            preview.imageView.image = image;
            preview.loadMessage.text = image ? nil : @"无法读取这张照片";
            finish(image != nil);
        }];
    }
}

- (void)transitionToItem:(KidsMediaItem *)item {
    [self displayItem:item];
}

- (void)startPlaybackUpdates {
    if (!self.player || self.playbackTimer) return;
    [self refreshPlaybackProgress];
    self.playbackTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self
                                                       selector:@selector(refreshPlaybackProgress) userInfo:nil repeats:YES];
}

- (NSString *)clockText:(NSTimeInterval)seconds {
    NSInteger elapsed = isfinite(seconds) && seconds > 0.0 ? (NSInteger)seconds : 0;
    return [NSString stringWithFormat:@"%02ld:%02ld", (long)(elapsed / 60), (long)(elapsed % 60)];
}

- (void)refreshPlaybackProgress {
    NSTimeInterval duration = self.player ? CMTimeGetSeconds(self.player.currentItem.duration) : 0.0;
    NSTimeInterval elapsed = self.player ? CMTimeGetSeconds(self.player.currentTime) : 0.0;
    self.progress.enabled = isfinite(duration) && duration > 0.0;
    if (self.progress.enabled) {
        self.progress.maximumValue = duration;
        if (!self.progress.tracking && isfinite(elapsed)) self.progress.value = elapsed;
    }
    self.elapsedLabel.text = [self clockText:elapsed];
    self.durationLabel.text = [self clockText:duration];
}

- (void)seekPlayback:(UISlider *)slider {
    [self.player seekToTime:CMTimeMakeWithSeconds(slider.value, 600)];
}

- (void)pausePlayback {
    [self.player pause];
    self.playButton.hidden = self.player == nil;
    self.mediaFrame.isAccessibilityElement = NO;
}

- (void)tapMedia {
    if (self.player && self.playButton.hidden) [self pausePlayback];
}

- (void)togglePlayback {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback error:nil];
    [session setActive:YES error:nil];
    NSTimeInterval duration = CMTimeGetSeconds(self.player.currentItem.duration);
    if (isfinite(duration) && CMTimeGetSeconds(self.player.currentTime) >= duration - 0.1) {
        [self.player seekToTime:kCMTimeZero];
    }
    [self.player play];
    self.playButton.hidden = YES;
    self.mediaFrame.isAccessibilityElement = YES;
}

- (void)playbackEnded:(NSNotification *)notification {
    if (notification.object == self.player.currentItem) [self pausePlayback];
}

- (void)close {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)deleteCurrentItem {
    if (!self.deletePending) [self confirmDelete];
}

- (NSUInteger)indexInItems:(NSArray<KidsMediaItem *> *)items {
    return [items indexOfObjectPassingTest:^BOOL(KidsMediaItem *item, NSUInteger index, BOOL *stop) {
        return [item.identifier isEqualToString:self.item.identifier];
    }];
}

- (void)panMedia:(UIPanGestureRecognizer *)pan {
    CGPoint movement = [pan translationInView:self.mediaFrame];
    if (pan.state == UIGestureRecognizerStateChanged) {
        self.mediaFrame.transform = CGAffineTransformMakeTranslation(MAX(-24.0, MIN(24.0, movement.x * 0.18)), 0.0);
        return;
    }
    if (pan.state != UIGestureRecognizerStateEnded) return;
    self.mediaFrame.transform = CGAffineTransformIdentity;
    if (fabs(movement.x) < 26.0 || fabs(movement.x) <= fabs(movement.y)) return;
    NSArray<KidsMediaItem *> *items = [[MediaStore sharedStore] allItems];
    NSUInteger index = [self indexInItems:items];
    if (index == NSNotFound) return;
    NSInteger next = (NSInteger)index + (movement.x < 0.0 ? 1 : -1);
    if (next >= 0 && (NSUInteger)next < items.count) {
        [self transitionToItem:items[(NSUInteger)next]];
    }
}

- (void)confirmDelete {
    if (self.deletePending) return;
    MediaStore *store = [MediaStore sharedStore];
    NSUInteger index = [self indexInItems:[store allItems]];
    self.deletePending = YES;
    [store deleteItem:self.item completion:^(BOOL success) {
        self.deletePending = NO;
        if (self.navigationController.topViewController != self) return;
        if (!success) {
            if (self.item.path) {
                UIAlertView *alert = [[UIAlertView alloc] initWithTitle:@"删除失败" message:nil delegate:nil
                                                    cancelButtonTitle:@"返回" otherButtonTitles:nil];
                [alert show];
            }
            return;
        }
        NSArray<KidsMediaItem *> *remaining = [store allItems];
        if (remaining.count == 0) {
            [self close];
        } else {
            [self transitionToItem:remaining[MIN(index == NSNotFound ? 0 : index, remaining.count - 1)]];
        }
    }];
}

@end
