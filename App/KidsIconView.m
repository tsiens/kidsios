#import "KidsIconView.h"

@implementation KidsIconView

- (instancetype)initWithIconType:(KidsIconType)iconType {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.contentMode = UIViewContentModeScaleAspectFit;
        self.userInteractionEnabled = NO;
        self.iconType = iconType;
    }
    return self;
}

- (void)setIconType:(KidsIconType)iconType {
    _iconType = iconType;
    NSArray *names = @[@"photo", @"video", @"album", @"flip", @"trash", @"back", @"calculator"];
    self.image = [UIImage imageNamed:names[iconType]];
}

@end

UIColor *KidsColor(NSUInteger rgb) {
    return [UIColor colorWithRed:((rgb >> 16) & 255) / 255.0
                           green:((rgb >> 8) & 255) / 255.0
                            blue:(rgb & 255) / 255.0
                           alpha:1.0];
}

UIButton *KidsIconButton(KidsIconType icon, NSString *title, UIColor *background) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.backgroundColor = background;
    button.layer.cornerRadius = 15.0;
    button.accessibilityLabel = title;
    KidsIconView *art = [[KidsIconView alloc] initWithIconType:icon];
    art.tag = 101;
    [button addSubview:art];
    return button;
}

void KidsLayoutIconButton(UIButton *button, NSString *title) {
    CGFloat width = CGRectGetWidth(button.bounds);
    CGFloat height = CGRectGetHeight(button.bounds);
    UIView *art = [button viewWithTag:101];
    art.frame = CGRectMake((width - 30.0) / 2.0, 3.0, 30.0, 30.0);
    UILabel *label = (UILabel *)[button viewWithTag:102];
    if (!label) {
        label = [[UILabel alloc] init];
        label.tag = 102;
        label.font = [UIFont boldSystemFontOfSize:11.0];
        label.textColor = KidsColor(0x302743);
        label.textAlignment = NSTextAlignmentCenter;
        label.userInteractionEnabled = NO;
        [button addSubview:label];
    }
    label.text = title;
    label.frame = CGRectMake(0.0, 32.0, width, height - 33.0);
}
