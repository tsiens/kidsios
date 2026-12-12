#import "KidsStatusView.h"
#import "KidsIconView.h"

const CGFloat KidsStatusHeight = 28.0;

@interface KidsStatusView ()
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) NSDateFormatter *timeFormatter;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) UIView *battery;
@property (nonatomic, strong) UIView *batteryTip;
@property (nonatomic, copy) NSArray<UIView *> *batteryCells;
@end

@implementation KidsStatusView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.userInteractionEnabled = NO;

    self.timeLabel = [[UILabel alloc] init];
    self.timeLabel.textAlignment = NSTextAlignmentCenter;
    self.timeLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    [self addSubview:self.timeLabel];
    self.timeFormatter = [[NSDateFormatter alloc] init];
    self.timeFormatter.locale = [[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"];
    self.timeFormatter.dateFormat = @"HH:mm";

    self.battery = [[UIView alloc] init];
    self.battery.layer.cornerRadius = 4.0;
    self.battery.layer.borderWidth = 1.0;
    self.battery.isAccessibilityElement = YES;
    self.battery.accessibilityLabel = @"电量";
    [self addSubview:self.battery];
    self.batteryTip = [[UIView alloc] init];
    self.batteryTip.layer.cornerRadius = 1.0;
    [self addSubview:self.batteryTip];
    NSMutableArray<UIView *> *cells = [NSMutableArray array];
    for (NSInteger i = 0; i < 5; i++) {
        UIView *cell = [[UIView alloc] initWithFrame:CGRectMake(3.0 + i * 7.0, 3.0, 5.0, 9.0)];
        cell.layer.cornerRadius = 1.5;
        [self.battery addSubview:cell];
        [cells addObject:cell];
    }
    self.batteryCells = cells;
    [self setOverMedia:NO];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(batteryChanged:)
                                                 name:UIDeviceBatteryLevelDidChangeNotification object:nil];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds);
    self.timeLabel.frame = CGRectMake(14.0, 7.0, 68.0, 22.0);
    self.battery.frame = CGRectMake(width - 59.0, 11.0, 39.0, 15.0);
    self.batteryTip.frame = CGRectMake(width - 19.0, 16.0, 2.0, 5.0);
}

- (void)setOverMedia:(BOOL)overMedia {
    UIColor *ink = overMedia ? [UIColor whiteColor] : KidsColor(0x514362);
    UIColor *outline = [ink colorWithAlphaComponent:overMedia ? 0.65 : 0.42];
    self.timeLabel.textColor = ink;
    self.timeLabel.layer.shadowColor = [UIColor blackColor].CGColor;
    self.timeLabel.layer.shadowOpacity = overMedia ? 0.85 : 0.0;
    self.timeLabel.layer.shadowRadius = 2.0;
    self.timeLabel.layer.shadowOffset = CGSizeMake(0.0, 1.0);
    self.battery.layer.borderColor = outline.CGColor;
    self.batteryTip.backgroundColor = outline;
    self.battery.backgroundColor = overMedia ? [UIColor colorWithWhite:0.0 alpha:0.32] : [UIColor clearColor];
}

- (void)setMonitoring:(BOOL)monitoring {
    [self.timer invalidate];
    self.timer = nil;
    [UIDevice currentDevice].batteryMonitoringEnabled = monitoring;
    if (monitoring) {
        [self refreshTime];
        [self batteryChanged:nil];
        self.timer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(refreshTime) userInfo:nil repeats:YES];
    }
}

- (void)refreshTime {
    self.timeFormatter.timeZone = [NSTimeZone localTimeZone];
    self.timeLabel.text = [self.timeFormatter stringFromDate:[NSDate date]];
}

- (void)batteryChanged:(NSNotification *)notification {
    float level = [UIDevice currentDevice].batteryLevel;
    NSInteger filled = (NSInteger)ceilf(MAX(0.0f, MIN(1.0f, level)) * 5.0f);
    UIColor *fill = KidsColor(filled >= 3 ? 0x5DAA72 : (filled == 2 ? 0xF1BB51 : 0xE66A75));
    for (NSInteger i = 0; i < 5; i++) {
        self.batteryCells[i].backgroundColor = i < filled ? fill : KidsColor(0xE4D8EF);
    }
    self.battery.accessibilityValue = level < 0.0f ? @"不可用" : [NSString stringWithFormat:@"%ld 格", (long)filled];
}

@end
