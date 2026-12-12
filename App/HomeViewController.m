#import "HomeViewController.h"
#import "CameraViewController.h"
#import "GalleryViewController.h"
#import "CalculatorViewController.h"
#import "KidsIconView.h"

@interface KidsHomeCard : UIButton
@property (nonatomic, strong) KidsIconView *icon;
@property (nonatomic, strong) UILabel *caption;
@property (nonatomic, strong) UILabel *chevron;
@end

@implementation KidsHomeCard

- (instancetype)initWithTitle:(NSString *)title icon:(KidsIconType)icon color:(UIColor *)color {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.backgroundColor = color;
        self.layer.cornerRadius = 23.0;
        self.layer.borderWidth = 2.0;
        self.layer.borderColor = [UIColor whiteColor].CGColor;
        self.accessibilityLabel = title;
        self.icon = [[KidsIconView alloc] initWithIconType:icon];
        [self addSubview:self.icon];

        self.caption = [[UILabel alloc] init];
        self.caption.text = title;
        self.caption.textColor = KidsColor(0x302743);
        self.caption.font = [UIFont boldSystemFontOfSize:27.0];
        [self addSubview:self.caption];

        self.chevron = [[UILabel alloc] init];
        self.chevron.text = @"›";
        self.chevron.font = [UIFont systemFontOfSize:29.0];
        self.chevron.textColor = KidsColor(0x694BB0);
        self.chevron.textAlignment = NSTextAlignmentCenter;
        self.chevron.backgroundColor = KidsColor(0xFFFDFC);
        self.chevron.layer.cornerRadius = 19.0;
        self.chevron.layer.masksToBounds = YES;
        [self addSubview:self.chevron];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat height = CGRectGetHeight(self.bounds);
    CGFloat mid = height / 2.0;
    CGFloat width = CGRectGetWidth(self.bounds);
    CGFloat side = MIN(height - 8.0, 82.0);
    self.icon.frame = CGRectMake(15.0, mid - side / 2.0, side, side);
    self.caption.frame = CGRectMake(112.0, 0.0, width - 170.0, height);
    self.chevron.frame = CGRectMake(width - 57.0, mid - 19.0, 38.0, 38.0);
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.alpha = highlighted ? 0.72 : 1.0;
}

@end

@interface HomeViewController ()
@property (nonatomic, strong) UIView *sky;
@property (nonatomic, strong) UIImageView *rabbit;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, copy) NSArray<KidsHomeCard *> *cards;
@end

@implementation HomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = KidsColor(0xFFF9EB);
    self.sky = [[UIView alloc] init];
    self.sky.backgroundColor = KidsColor(0xE9DDFA);
    [self.view addSubview:self.sky];
    self.rabbit = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"rabbit"]];
    self.rabbit.contentMode = UIViewContentModeScaleAspectFit;
    [self.view addSubview:self.rabbit];

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.text = @"小小手机";
    self.titleLabel.textColor = KidsColor(0x302743);
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    self.titleLabel.font = [UIFont boldSystemFontOfSize:34.0];
    [self.view addSubview:self.titleLabel];

    KidsHomeCard *camera = [[KidsHomeCard alloc] initWithTitle:@"相机" icon:KidsIconTypePhoto color:KidsColor(0xFFE1D7)];
    KidsHomeCard *gallery = [[KidsHomeCard alloc] initWithTitle:@"相册" icon:KidsIconTypeGallery color:KidsColor(0xDFF2E4)];
    KidsHomeCard *calculator = [[KidsHomeCard alloc] initWithTitle:@"计算器" icon:KidsIconTypeCalculator color:KidsColor(0xE5DEFF)];
    [camera addTarget:self action:@selector(openCamera) forControlEvents:UIControlEventTouchUpInside];
    [gallery addTarget:self action:@selector(openGallery) forControlEvents:UIControlEventTouchUpInside];
    [calculator addTarget:self action:@selector(openCalculator) forControlEvents:UIControlEventTouchUpInside];
    self.cards = @[camera, gallery, calculator];
    for (KidsHomeCard *card in self.cards) [self.view addSubview:card];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGSize size = self.view.bounds.size;
    CGFloat cardWidth = MIN(size.width - 40.0, 410.0);
    CGFloat cardHeight = MIN(91.0, floor(size.height * 0.16));
    CGFloat gap = 15.0;
    CGFloat top = MIN(floor(size.height * 0.386), size.height - 3 * cardHeight - 2 * gap - 26.0);
    CGFloat rabbitHeight = MIN(104.0, top - 116.0);
    CGFloat midX = size.width / 2.0;
    self.sky.frame = CGRectMake(-midX, -size.width * 0.7, size.width * 2.0, size.width * 0.7 + top + 10.0);
    self.sky.layer.cornerRadius = MIN(size.width / 2.0, top);
    self.rabbit.frame = CGRectMake(midX - 60.0, top - rabbitHeight - 72.0, 120.0, rabbitHeight);
    self.titleLabel.frame = CGRectMake(0.0, top - 73.0, size.width, 49.0);
    for (KidsHomeCard *card in self.cards) {
        card.frame = CGRectMake(midX - cardWidth / 2.0, top, cardWidth, cardHeight);
        top += cardHeight + gap;
    }
}

- (void)openCamera {
    [self.navigationController pushViewController:[[CameraViewController alloc] initWithMode:CameraModePhoto] animated:YES];
}

- (void)openGallery {
    [self.navigationController pushViewController:[[GalleryViewController alloc] init] animated:YES];
}

- (void)openCalculator {
    [self.navigationController pushViewController:[[CalculatorViewController alloc] init] animated:YES];
}

@end
