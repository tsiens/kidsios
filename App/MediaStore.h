#import <UIKit/UIKit.h>

@class AVPlayerItem;

@interface KidsMediaItem : NSObject

@property (nonatomic, copy, readonly) NSString *path;
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, assign, readonly) BOOL isVideo;
@property (nonatomic, strong, readonly) NSDate *date;

- (void)requestImageAtSize:(CGSize)size thumbnail:(BOOL)thumbnail completion:(void (^)(UIImage *image))completion;
- (void)requestPlayerItem:(void (^)(AVPlayerItem *item))completion;

@end

typedef NS_ENUM(NSInteger, KidsSaveResult) { KidsSaveFailed, KidsSavePending, KidsSaveInPhotos };
extern NSString * const KidsMediaLibraryChanged;

@interface MediaStore : NSObject

+ (instancetype)sharedStore;

- (NSArray<KidsMediaItem *> *)allItems;
- (KidsMediaItem *)latestItem;
- (void)prepareLibrary;
- (BOOL)libraryAccessDenied;
- (void)saveImageData:(NSData *)data completion:(void (^)(KidsSaveResult result))completion;
- (void)saveVideoAtURL:(NSURL *)sourceURL completion:(void (^)(KidsSaveResult result))completion;
- (void)deleteItem:(KidsMediaItem *)item completion:(void (^)(BOOL success))completion;

@end
