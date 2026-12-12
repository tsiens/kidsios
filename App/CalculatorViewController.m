#import "CalculatorViewController.h"
#import "KidsIconView.h"
#import <AVFoundation/AVFoundation.h>
#import <CoreFoundation/CoreFoundation.h>

@interface CalculatorViewController ()
@property (nonatomic, strong) UILabel *display;
@property (nonatomic, strong) UILabel *expressionLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, copy) NSArray<UIView *> *keys;
@property (nonatomic, copy) NSArray<NSString *> *keyTitles;
@property (nonatomic, strong) AVSpeechSynthesizer *speaker;
@property (nonatomic, strong) AVAudioPlayer *tapPlayer;
@property (nonatomic, assign) double leftValue;
@property (nonatomic, copy) NSString *pendingOperator;
@property (nonatomic, copy) NSString *currentNumber;
@property (nonatomic, copy) NSString *expressionText;
@property (nonatomic, assign) BOOL hasResult;
@property (nonatomic, assign) BOOL awaitingRightNumber;
@end

@implementation CalculatorViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.currentNumber = @"0";
    self.expressionText = @"";
    self.view.backgroundColor = KidsColor(0xFFF9EB);
    self.speaker = [[AVSpeechSynthesizer alloc] init];
    NSURL *tapURL = [[NSBundle mainBundle] URLForResource:@"tap" withExtension:@"wav"];
    if (tapURL) self.tapPlayer = [[AVAudioPlayer alloc] initWithContentsOfURL:tapURL error:nil];

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.text = @"计算器";
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    self.titleLabel.textColor = KidsColor(0x302743);
    self.titleLabel.font = [UIFont boldSystemFontOfSize:22.0];
    [self.view addSubview:self.titleLabel];

    self.display = [[UILabel alloc] init];
    self.display.text = @"0";
    self.display.textAlignment = NSTextAlignmentRight;
    self.display.textColor = KidsColor(0x302743);
    self.display.font = [UIFont boldSystemFontOfSize:44.0];
    self.display.adjustsFontSizeToFitWidth = YES;
    self.display.minimumScaleFactor = 0.45;
    self.display.backgroundColor = KidsColor(0xFFFDFC);
    self.display.layer.cornerRadius = 22.0;
    self.display.clipsToBounds = YES;
    [self.view addSubview:self.display];

    self.expressionLabel = [[UILabel alloc] init];
    self.expressionLabel.text = @"按数字，再按加、减、乘、除";
    self.expressionLabel.textAlignment = NSTextAlignmentCenter;
    self.expressionLabel.textColor = KidsColor(0x685E7B);
    self.expressionLabel.font = [UIFont boldSystemFontOfSize:18.0];
    self.expressionLabel.adjustsFontSizeToFitWidth = YES;
    self.expressionLabel.minimumScaleFactor = 0.65;
    [self.view addSubview:self.expressionLabel];

    NSArray *titles = @[@"7", @"8", @"9", @"÷", @"4", @"5", @"6", @"×",
                        @"1", @"2", @"3", @"−", @"清空", @"0", @"=", @"+"];
    NSArray *assets = @[@"7", @"8", @"9", @"divide", @"4", @"5", @"6", @"multiply",
                        @"1", @"2", @"3", @"minus", @"clear", @"0", @"equals", @"plus"];
    NSMutableArray<UIView *> *keys = [NSMutableArray array];
    for (NSUInteger index = 0; index < titles.count; index++) {
        NSString *title = titles[index];
        UIView *key = [[UIView alloc] init];
        BOOL isOperator = [@[@"÷", @"×", @"−", @"+"] containsObject:title];
        BOOL isAction = [title isEqualToString:@"清空"] || [title isEqualToString:@"="];
        key.backgroundColor = [title isEqualToString:@"="] ? KidsColor(0x7F63C7) :
                              (isOperator ? KidsColor(0xE3D9F7) : (isAction ? KidsColor(0xFAE7D8) : KidsColor(0xDEF2E5)));
        key.layer.cornerRadius = 20.0;
        key.layer.borderWidth = 2.0;
        key.layer.borderColor = [UIColor whiteColor].CGColor;
        key.isAccessibilityElement = YES;
        key.accessibilityLabel = title;
        key.accessibilityTraits = UIAccessibilityTraitButton;
        key.tag = (NSInteger)index;
        UIImageView *art = [[UIImageView alloc] initWithImage:[UIImage imageNamed:[@"key-" stringByAppendingString:assets[index]]]];
        art.contentMode = UIViewContentModeScaleAspectFit;
        art.userInteractionEnabled = NO;
        [key addSubview:art];
        [key addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(keyTapped:)]];
        [self.view addSubview:key];
        [keys addObject:key];
    }
    self.keys = keys;
    self.keyTitles = titles;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR("com.tsiens.kidsios.disarm"), NULL, NULL, true);
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGSize size = self.view.bounds.size;
    self.titleLabel.frame = CGRectMake((size.width - 112.0) / 2.0, 9.0, 112.0, 44.0);
    self.display.frame = CGRectMake(20.0, 75.0, size.width - 40.0, 80.0);
    self.expressionLabel.frame = CGRectMake(20.0, 160.0, size.width - 40.0, 24.0);

    CGFloat margin = 16.0;
    CGFloat gap = 8.0;
    CGFloat keyWidth = floor((size.width - margin * 2.0 - gap * 3.0) / 4.0);
    CGFloat keyHeight = MIN(82.0, floor((size.height - 190.0 - gap * 3.0) / 4.0));
    for (NSUInteger index = 0; index < self.keys.count; index++) {
        UIView *key = self.keys[index];
        key.frame = CGRectMake(margin + (index % 4) * (keyWidth + gap),
                               190.0 + (index / 4) * (keyHeight + gap), keyWidth, keyHeight);
        UIImageView *art = key.subviews.firstObject;
        CGFloat width = index == 12 ? 48.0 : (index == 14 ? 24.0 : 42.0);
        CGFloat height = index == 12 ? 22.0 : (index == 14 ? 32.0 : 42.0);
        art.frame = CGRectMake((keyWidth - width) / 2.0, (keyHeight - height) / 2.0, width, height);
    }
}

- (void)speak:(NSString *)text {
    if (text.length == 0) return;
    [self.speaker stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    AVSpeechUtterance *utterance = [AVSpeechUtterance speechUtteranceWithString:text];
    utterance.voice = [AVSpeechSynthesisVoice voiceWithLanguage:@"zh-CN"];
    utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.78;
    [self.speaker speakUtterance:utterance];
}

- (void)playTap {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback mode:AVAudioSessionModeDefault
                options:AVAudioSessionCategoryOptionDuckOthers error:nil];
    [session setActive:YES error:nil];
    self.tapPlayer.currentTime = 0;
    [self.tapPlayer play];
}

- (NSString *)operatorSpokenName:(NSString *)symbol {
    if ([symbol isEqualToString:@"+"]) return @"加";
    if ([symbol isEqualToString:@"−"]) return @"减";
    if ([symbol isEqualToString:@"×"]) return @"乘";
    if ([symbol isEqualToString:@"÷"]) return @"除";
    return @"";
}

- (NSString *)cleanedResult:(double)value {
    if (isfinite(value) && fabs(value - round(value)) < 0.000001) return [NSString stringWithFormat:@"%.0f", value];
    return [NSString stringWithFormat:@"%.2f", value];
}

- (void)refreshDisplay {
    self.display.text = self.currentNumber;
    self.expressionLabel.text = self.expressionText.length ? self.expressionText : @"按数字，再按加、减、乘、除";
}

- (void)keyTapped:(UITapGestureRecognizer *)tap {
    [self handleKey:self.keyTitles[tap.view.tag]];
}

- (void)handleKey:(NSString *)key {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR("com.tsiens.kidsios.disarm"), NULL, NULL, true);
    [self playTap];
    if ([key isEqualToString:@"清空"]) {
        self.leftValue = 0.0;
        self.currentNumber = @"0";
        self.pendingOperator = nil;
        self.expressionText = @"";
        self.awaitingRightNumber = YES;
        self.hasResult = NO;
        [self refreshDisplay];
        [self speak:@"清空"];
        return;
    }

    if ([@[@"+", @"−", @"×", @"÷"] containsObject:key]) {
        if (self.pendingOperator && !self.awaitingRightNumber && self.currentNumber.length) {
            self.leftValue = [self.currentNumber doubleValue];
        } else if (!self.pendingOperator) {
            self.leftValue = [self.currentNumber doubleValue];
        }
        self.pendingOperator = key;
        self.expressionText = [NSString stringWithFormat:@"%@ %@", self.currentNumber, key];
        self.awaitingRightNumber = YES;
        self.hasResult = NO;
        [self refreshDisplay];
        [self speak:[self operatorSpokenName:key]];
        return;
    }

    if ([key isEqualToString:@"="]) {
        if (!self.pendingOperator) {
            self.expressionText = @"先按加、减、乘或除";
            [self refreshDisplay];
            [self speak:self.expressionText];
            return;
        }
        double right = [self.currentNumber doubleValue];
        if ([self.pendingOperator isEqualToString:@"÷"] && fabs(right) < 0.000001) {
            self.expressionText = @"不能除以零";
            [self refreshDisplay];
            [self speak:self.expressionText];
            return;
        }
        double result = self.leftValue;
        if ([self.pendingOperator isEqualToString:@"+"]) result += right;
        if ([self.pendingOperator isEqualToString:@"−"]) result -= right;
        if ([self.pendingOperator isEqualToString:@"×"]) result *= right;
        if ([self.pendingOperator isEqualToString:@"÷"]) result /= right;
        NSString *fullExpression = [NSString stringWithFormat:@"%@ %@ %@", [self cleanedResult:self.leftValue],
                                    self.pendingOperator, [self cleanedResult:right]];
        self.currentNumber = [self cleanedResult:result];
        self.expressionText = fullExpression;
        self.leftValue = result;
        self.pendingOperator = nil;
        self.awaitingRightNumber = NO;
        self.hasResult = YES;
        [self refreshDisplay];
        [self speak:[NSString stringWithFormat:@"%@ = %@", fullExpression, self.currentNumber]];
        return;
    }

    if (self.awaitingRightNumber || self.hasResult) {
        self.currentNumber = key;
        self.awaitingRightNumber = NO;
    } else if ([self.currentNumber isEqualToString:@"0"]) {
        self.currentNumber = key;
    } else if (self.currentNumber.length < 10) {
        self.currentNumber = [self.currentNumber stringByAppendingString:key];
    }
    if (self.pendingOperator) {
        self.expressionText = [NSString stringWithFormat:@"%@ %@ %@", [self cleanedResult:self.leftValue],
                               self.pendingOperator, self.currentNumber];
    } else {
        self.expressionText = self.currentNumber;
    }
    self.hasResult = NO;
    [self refreshDisplay];
    if ([self.currentNumber isEqualToString:@"9527"] && !self.pendingOperator) {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFSTR("com.tsiens.kidsios.arm"), NULL, NULL, true);
    }
    [self speak:key];
}

@end
