#import "GalleryViewController.h"
#import "MediaStore.h"
#import "MediaItemViewController.h"
#import "KidsIconView.h"

@interface KidsMediaCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UILabel *videoLabel;
@property (nonatomic, strong) KidsMediaItem *item;
@end

@implementation KidsMediaCell

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor whiteColor];
        self.layer.cornerRadius = 14.0;
        self.layer.masksToBounds = YES;
        self.imageView = [[UIImageView alloc] init];
        self.imageView.contentMode = UIViewContentModeScaleAspectFill;
        self.imageView.clipsToBounds = YES;
        self.imageView.layer.cornerRadius = 11.0;
        [self.contentView addSubview:self.imageView];

        self.videoLabel = [[UILabel alloc] init];
        self.videoLabel.text = @"▶";
        self.videoLabel.textColor = [UIColor whiteColor];
        self.videoLabel.font = [UIFont boldSystemFontOfSize:11.0];
        self.videoLabel.backgroundColor = KidsColor(0x4D3A6E);
        self.videoLabel.textAlignment = NSTextAlignmentCenter;
        self.videoLabel.layer.cornerRadius = 10.0;
        self.videoLabel.layer.masksToBounds = YES;
        [self.contentView addSubview:self.videoLabel];
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.imageView.frame = CGRectInset(self.contentView.bounds, 3.0, 3.0);
    self.videoLabel.frame = CGRectMake(8.0, CGRectGetHeight(self.contentView.bounds) - 28.0, 20.0, 20.0);
}

- (void)prepareForReuse {
    [super prepareForReuse];
    self.item = nil;
    self.imageView.image = nil;
}

@end

@interface KidsGalleryHeading : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end

@implementation KidsGalleryHeading

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.label = [[UILabel alloc] initWithFrame:CGRectInset(self.bounds, 16.0, 0.0)];
        self.label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.label.font = [UIFont boldSystemFontOfSize:17.0];
        self.label.textColor = KidsColor(0x302743);
        [self addSubview:self.label];
    }
    return self;
}

@end

@interface GalleryViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) NSNumber *returnMode;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, copy) NSArray<NSArray<KidsMediaItem *> *> *groups;
@property (nonatomic, copy) NSArray<NSString *> *days;
@property (nonatomic, strong) UILabel *heading;
@property (nonatomic, strong) UIButton *returnButton;
@property (nonatomic, strong) UIView *rule;
@property (nonatomic, strong) KidsIconView *emptyIcon;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIButton *takePhotoButton;
@end

@implementation GalleryViewController

- (instancetype)initWithReturnMode:(CameraMode)mode {
    self = [super init];
    if (self) _returnMode = @(mode);
    return self;
}

- (NSString *)returnTitle {
    return self.returnMode.integerValue == CameraModePhoto ? @"回拍照" : @"回录像";
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = KidsColor(0xFAF4FE);
    self.heading = [[UILabel alloc] init];
    self.heading.text = @"相册";
    self.heading.textAlignment = NSTextAlignmentCenter;
    self.heading.textColor = KidsColor(0x302743);
    self.heading.font = [UIFont boldSystemFontOfSize:22.0];
    [self.view addSubview:self.heading];

    if (self.returnMode) {
        BOOL photo = self.returnMode.integerValue == CameraModePhoto;
        self.returnButton = KidsIconButton(photo ? KidsIconTypePhoto : KidsIconTypeVideo, [self returnTitle],
                                           KidsColor(photo ? 0xFBECE6 : 0xF1EAFB));
        [self.returnButton addTarget:self action:@selector(returnToCapture) forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:self.returnButton];
    }
    self.rule = [[UIView alloc] init];
    self.rule.backgroundColor = KidsColor(0xE7DAF2);
    [self.view addSubview:self.rule];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 8.0;
    layout.minimumLineSpacing = 8.0;
    layout.sectionInset = UIEdgeInsetsMake(6.0, 16.0, 18.0, 16.0);
    layout.headerReferenceSize = CGSizeMake(1.0, 33.0);
    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.collectionView.backgroundColor = self.view.backgroundColor;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[KidsMediaCell class] forCellWithReuseIdentifier:@"Media"];
    [self.collectionView registerClass:[KidsGalleryHeading class]
            forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"Day"];
    [self.view addSubview:self.collectionView];

    self.emptyIcon = [[KidsIconView alloc] initWithIconType:KidsIconTypeGallery];
    self.emptyIcon.backgroundColor = KidsColor(0xEEE0FC);
    self.emptyIcon.layer.cornerRadius = 78.0;
    self.emptyIcon.layer.masksToBounds = YES;
    [self.view addSubview:self.emptyIcon];
    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.text = @"还没有照片或视频";
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.textColor = KidsColor(0x302743);
    self.emptyLabel.font = [UIFont boldSystemFontOfSize:19.0];
    [self.view addSubview:self.emptyLabel];
    self.takePhotoButton = KidsIconButton(KidsIconTypePhoto, @"去拍照", KidsColor(0xDFEFDB));
    [self.takePhotoButton addTarget:self action:@selector(takePhoto) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.takePhotoButton];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(libraryChanged:)
                                                 name:KidsMediaLibraryChanged object:nil];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.navigationController.navigationBarHidden = YES;
    [self reloadLibrary];
    [[MediaStore sharedStore] prepareLibrary];
}

- (void)libraryChanged:(NSNotification *)notification {
    if (self.navigationController.topViewController == self) [self reloadLibrary];
}

- (void)reloadLibrary {
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateFormat = @"yyyy年M月d日";
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *today = [NSDate date];
    NSDateComponents *oneDay = [[NSDateComponents alloc] init];
    oneDay.day = -1;
    NSDate *yesterday = [calendar dateByAddingComponents:oneDay toDate:today options:0];
    NSString *todayKey = [formatter stringFromDate:today];
    NSString *yesterdayKey = [formatter stringFromDate:yesterday];

    NSMutableArray *groups = [NSMutableArray array];
    NSMutableArray *days = [NSMutableArray array];
    MediaStore *store = [MediaStore sharedStore];
    for (KidsMediaItem *item in [store allItems]) {
        NSString *date = [formatter stringFromDate:item.date];
        NSString *day = [date isEqualToString:todayKey] ? @"今天" : ([date isEqualToString:yesterdayKey] ? @"昨天" : date);
        if (![day isEqualToString:days.lastObject]) {
            [days addObject:day];
            [groups addObject:[NSMutableArray array]];
        }
        [groups.lastObject addObject:item];
    }
    self.groups = groups;
    self.days = days;
    BOOL empty = groups.count == 0;
    self.collectionView.hidden = empty;
    self.emptyLabel.hidden = !empty;
    self.emptyIcon.hidden = !empty;
    self.takePhotoButton.hidden = !empty || self.returnMode != nil;
    self.emptyLabel.text = [store libraryAccessDenied] ? @"请在设置中允许访问照片" : @"还没有照片或视频";
    [self.collectionView reloadData];
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    CGSize size = self.view.bounds.size;
    CGFloat midX = size.width / 2.0;
    CGFloat headerY = 9.0;
    self.heading.frame = CGRectMake(midX - 48.0, headerY, 96.0, 44.0);
    if (self.returnButton) {
        self.returnButton.frame = CGRectMake(size.width - 94.0, headerY, 80.0, 44.0);
        [self layoutHeaderButton:self.returnButton title:[self returnTitle]];
    }
    self.rule.frame = CGRectMake(16.0, headerY + 53.0, size.width - 32.0, 1.0);
    CGFloat gridY = headerY + 62.0;
    CGRect grid = CGRectMake(0.0, gridY, size.width, size.height - gridY);
    if (!CGRectEqualToRect(self.collectionView.frame, grid)) {
        self.collectionView.frame = grid;
        [self.collectionView.collectionViewLayout invalidateLayout];
    }
    self.emptyIcon.frame = CGRectMake(midX - 78.0, size.height * 0.27, 156.0, 156.0);
    CGFloat labelY = CGRectGetMaxY(self.emptyIcon.frame) + 6.0;
    self.emptyLabel.frame = CGRectMake(0.0, labelY, size.width, 44.0);
    self.takePhotoButton.frame = CGRectMake(midX - 77.0, labelY + 53.0, 154.0, 56.0);
    KidsLayoutIconButton(self.takePhotoButton, @"去拍照");
}

- (void)layoutHeaderButton:(UIButton *)button title:(NSString *)title {
    KidsLayoutIconButton(button, title);
    [button viewWithTag:101].frame = CGRectMake(8.0, 10.0, 24.0, 24.0);
    [button viewWithTag:102].frame = CGRectMake(33.0, 0.0, CGRectGetWidth(button.bounds) - 39.0, 44.0);
}

- (void)returnToCapture {
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)takePhoto {
    [self.navigationController pushViewController:[[CameraViewController alloc] initWithMode:CameraModePhoto] animated:YES];
}

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return self.groups.count;
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.groups[section].count;
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
    KidsGalleryHeading *header = [collectionView dequeueReusableSupplementaryViewOfKind:kind
                                                                   withReuseIdentifier:@"Day" forIndexPath:indexPath];
    header.label.text = self.days[indexPath.section];
    return header;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    KidsMediaCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"Media" forIndexPath:indexPath];
    KidsMediaItem *item = self.groups[indexPath.section][indexPath.item];
    cell.imageView.image = nil;
    cell.item = item;
    __weak KidsMediaCell *weakCell = cell;
    CGFloat side = CGRectGetWidth(cell.bounds) * [UIScreen mainScreen].scale;
    [item requestImageAtSize:CGSizeMake(side, side) thumbnail:YES completion:^(UIImage *image) {
        KidsMediaCell *visible = weakCell;
        if (visible.item == item) visible.imageView.image = image;
    }];
    cell.videoLabel.hidden = !item.isVideo;
    cell.accessibilityLabel = item.isVideo ? @"视频" : @"照片";
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat side = floor((CGRectGetWidth(collectionView.bounds) - 48.0) / 3.0);
    return CGSizeMake(side, side);
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    MediaItemViewController *controller = [[MediaItemViewController alloc] initWithItem:self.groups[indexPath.section][indexPath.item]];
    [self.navigationController pushViewController:controller animated:YES];
}

@end
