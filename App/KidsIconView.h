#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, KidsIconType) {
    KidsIconTypePhoto,
    KidsIconTypeVideo,
    KidsIconTypeGallery,
    KidsIconTypeFlip,
    KidsIconTypeTrash,
    KidsIconTypeBack,
    KidsIconTypeCalculator
};

@interface KidsIconView : UIImageView

@property (nonatomic, assign) KidsIconType iconType;

- (instancetype)initWithIconType:(KidsIconType)iconType;

@end

UIColor *KidsColor(NSUInteger rgb);
UIButton *KidsIconButton(KidsIconType icon, NSString *title, UIColor *background);
void KidsLayoutIconButton(UIButton *button, NSString *title);
