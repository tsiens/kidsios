#import "MediaStore.h"
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>

NSString * const KidsMediaLibraryChanged = @"KidsMediaLibraryChanged";

@interface KidsMediaItem ()
@property (nonatomic, strong) PHAsset *asset;
- (instancetype)initWithAsset:(PHAsset *)asset;
- (instancetype)initWithPath:(NSString *)path isVideo:(BOOL)isVideo date:(NSDate *)date;
@end

@implementation KidsMediaItem

- (instancetype)initWithAsset:(PHAsset *)asset {
    self = [super init];
    if (self) {
        _asset = asset;
        _identifier = [asset.localIdentifier copy];
        _isVideo = asset.mediaType == PHAssetMediaTypeVideo;
        _date = asset.creationDate ?: asset.modificationDate ?: [NSDate distantPast];
    }
    return self;
}

- (instancetype)initWithPath:(NSString *)path isVideo:(BOOL)isVideo date:(NSDate *)date {
    self = [super init];
    if (self) {
        _path = [path copy];
        _identifier = [path copy];
        _isVideo = isVideo;
        _date = date;
    }
    return self;
}

- (void)requestImageAtSize:(CGSize)size thumbnail:(BOOL)thumbnail completion:(void (^)(UIImage *))completion {
    if (self.asset) {
        PHImageRequestOptions *options = [[PHImageRequestOptions alloc] init];
        options.deliveryMode = thumbnail ? PHImageRequestOptionsDeliveryModeFastFormat : PHImageRequestOptionsDeliveryModeHighQualityFormat;
        options.resizeMode = PHImageRequestOptionsResizeModeFast;
        options.networkAccessAllowed = !thumbnail;
        [[PHImageManager defaultManager] requestImageForAsset:self.asset targetSize:size
                                                  contentMode:thumbnail ? PHImageContentModeAspectFill : PHImageContentModeAspectFit
                                                      options:options resultHandler:^(UIImage *image, NSDictionary *info) {
            if ([info[PHImageCancelledKey] boolValue]) return;
            dispatch_async(dispatch_get_main_queue(), ^{ completion(image); });
        }];
        return;
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSURL *url = [NSURL fileURLWithPath:self.path];
        CGImageRef result = NULL;
        if (self.isVideo) {
            AVAsset *asset = [AVAsset assetWithURL:url];
            AVAssetImageGenerator *generator = [[AVAssetImageGenerator alloc] initWithAsset:asset];
            generator.appliesPreferredTrackTransform = YES;
            generator.maximumSize = size;
            result = [generator copyCGImageAtTime:kCMTimeZero actualTime:NULL error:NULL];
        } else {
            CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
            if (source) {
                NSDictionary *options = @{
                    (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
                    (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform: @YES,
                    (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize: @(MAX(size.width, size.height))
                };
                result = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
                CFRelease(source);
            }
        }
        UIImage *image = result ? [UIImage imageWithCGImage:result] : nil;
        if (result) CGImageRelease(result);
        dispatch_async(dispatch_get_main_queue(), ^{ completion(image); });
    });
}

- (void)requestPlayerItem:(void (^)(AVPlayerItem *))completion {
    if (!self.asset) {
        completion([AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:self.path]]);
        return;
    }
    PHVideoRequestOptions *options = [[PHVideoRequestOptions alloc] init];
    options.networkAccessAllowed = YES;
    options.deliveryMode = PHVideoRequestOptionsDeliveryModeHighQualityFormat;
    options.version = PHVideoRequestOptionsVersionCurrent;
    [[PHImageManager defaultManager] requestPlayerItemForVideo:self.asset options:options
                                                  resultHandler:^(AVPlayerItem *item, NSDictionary *info) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(item); });
    }];
}

@end

@interface MediaStore ()
@property (nonatomic, copy) NSString *mediaDirectory;
@property (nonatomic, strong) dispatch_queue_t writes;
@end

@implementation MediaStore

+ (instancetype)sharedStore {
    static MediaStore *store;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ store = [[MediaStore alloc] init]; });
    return store;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSString *documents = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        _mediaDirectory = [documents stringByAppendingPathComponent:@"KidsMedia"];
        _writes = dispatch_queue_create("com.tsiens.kidsios.media", DISPATCH_QUEUE_SERIAL);
        [[NSFileManager defaultManager] createDirectoryAtPath:_mediaDirectory withIntermediateDirectories:YES
                                                  attributes:nil error:NULL];
    }
    return self;
}

- (NSArray<KidsMediaItem *> *)localItems {
    NSFileManager *files = [NSFileManager defaultManager];
    NSMutableArray<KidsMediaItem *> *items = [NSMutableArray array];
    for (NSString *name in [files contentsOfDirectoryAtPath:self.mediaDirectory error:NULL]) {
        NSString *extension = name.pathExtension.lowercaseString;
        BOOL video = [extension isEqualToString:@"mov"] || [extension isEqualToString:@"mp4"];
        if (!video && ![extension isEqualToString:@"jpg"] && ![extension isEqualToString:@"jpeg"]) continue;
        NSString *path = [self.mediaDirectory stringByAppendingPathComponent:name];
        NSDictionary *attributes = [files attributesOfItemAtPath:path error:NULL];
        if (![attributes[NSFileType] isEqual:NSFileTypeRegular]) continue;
        NSDate *date = attributes.fileModificationDate ?: [NSDate distantPast];
        [items addObject:[[KidsMediaItem alloc] initWithPath:path isVideo:video date:date]];
    }
    return items;
}

- (NSArray<KidsMediaItem *> *)itemsWithSystemLimit:(NSUInteger)limit {
    NSMutableArray<KidsMediaItem *> *items = [[self localItems] mutableCopy];
    if ([PHPhotoLibrary authorizationStatus] == PHAuthorizationStatusAuthorized) {
        PHFetchOptions *options = [[PHFetchOptions alloc] init];
        options.predicate = [NSPredicate predicateWithFormat:@"mediaType == %d OR mediaType == %d",
                             PHAssetMediaTypeImage, PHAssetMediaTypeVideo];
        options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
        options.fetchLimit = limit;
        PHFetchResult<PHAsset *> *result = [PHAsset fetchAssetsWithOptions:options];
        [result enumerateObjectsUsingBlock:^(PHAsset *asset, NSUInteger index, BOOL *stop) {
            [items addObject:[[KidsMediaItem alloc] initWithAsset:asset]];
        }];
    }
    [items sortUsingComparator:^NSComparisonResult(KidsMediaItem *first, KidsMediaItem *second) {
        NSComparisonResult result = [second.date compare:first.date];
        return result == NSOrderedSame ? [second.identifier compare:first.identifier] : result;
    }];
    return items;
}

- (NSArray<KidsMediaItem *> *)allItems {
    return [self itemsWithSystemLimit:0];
}

- (KidsMediaItem *)latestItem {
    return [self itemsWithSystemLimit:1].firstObject;
}

- (BOOL)libraryAccessDenied {
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatus];
    return status == PHAuthorizationStatusRestricted || status == PHAuthorizationStatusDenied;
}

- (void)afterAuthorization:(void (^)(BOOL))action {
    dispatch_async(dispatch_get_main_queue(), ^{
        PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatus];
        if (status == PHAuthorizationStatusNotDetermined) {
            [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus newStatus) {
                dispatch_async(self.writes, ^{ action(newStatus == PHAuthorizationStatusAuthorized); });
            }];
        } else {
            dispatch_async(self.writes, ^{ action(status == PHAuthorizationStatusAuthorized); });
        }
    });
}

- (BOOL)moveItemToPhotos:(KidsMediaItem *)item {
    NSURL *url = [NSURL fileURLWithPath:item.path];
    NSError *error = nil;
    BOOL success = [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        PHAssetCreationRequest *request = [PHAssetCreationRequest creationRequestForAsset];
        request.creationDate = item.date;
        PHAssetResourceCreationOptions *options = [[PHAssetResourceCreationOptions alloc] init];
        options.shouldMoveFile = YES;
        [request addResourceWithType:item.isVideo ? PHAssetResourceTypeVideo : PHAssetResourceTypePhoto
                             fileURL:url options:options];
    } error:&error];
    if (!success) NSLog(@"KidsIOS Photos import: %@", error);
    return success;
}

- (void)notifyLibraryChanged {
    [[NSNotificationCenter defaultCenter] postNotificationName:KidsMediaLibraryChanged object:self];
}

- (void)prepareLibrary {
    [self afterAuthorization:^(BOOL authorized) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self notifyLibraryChanged]; });
        if (!authorized) return;
        BOOL moved = NO;
        for (KidsMediaItem *item in [self localItems]) {
            if ([self moveItemToPhotos:item]) moved = YES;
        }
        if (moved) dispatch_async(dispatch_get_main_queue(), ^{ [self notifyLibraryChanged]; });
    }];
}

- (void)saveImageData:(NSData *)data completion:(void (^)(KidsSaveResult))completion {
    [self saveImageData:data videoURL:nil completion:completion];
}

- (void)saveVideoAtURL:(NSURL *)sourceURL completion:(void (^)(KidsSaveResult))completion {
    [self saveImageData:nil videoURL:sourceURL completion:completion];
}

- (void)saveImageData:(NSData *)data videoURL:(NSURL *)sourceURL completion:(void (^)(KidsSaveResult))completion {
    dispatch_async(self.writes, ^{
        BOOL video = sourceURL != nil;
        NSString *name = [NSString stringWithFormat:@"%@-%@.%@", video ? @"VID" : @"IMG",
                          [NSUUID UUID].UUIDString, video ? @"mov" : @"jpg"];
        NSString *path = [self.mediaDirectory stringByAppendingPathComponent:name];
        NSFileManager *files = [NSFileManager defaultManager];
        BOOL staged = video ? [files moveItemAtURL:sourceURL toURL:[NSURL fileURLWithPath:path] error:NULL]
                            : (data.length && [data writeToFile:path atomically:YES]);
        if (!staged) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(KidsSaveFailed); });
            return;
        }
        KidsMediaItem *item = [[KidsMediaItem alloc] initWithPath:path isVideo:video date:[NSDate date]];
        [self afterAuthorization:^(BOOL authorized) {
            // A queued migration may have already moved this file while authorization was in flight.
            BOOL saved = authorized && (![files fileExistsAtPath:path] || [self moveItemToPhotos:item]);
            dispatch_async(dispatch_get_main_queue(), ^{
                [self notifyLibraryChanged];
                completion(saved ? KidsSaveInPhotos : KidsSavePending);
            });
        }];
    });
}

- (void)deleteItem:(KidsMediaItem *)item completion:(void (^)(BOOL))completion {
    void (^finish)(BOOL) = ^(BOOL success) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) [self notifyLibraryChanged];
            completion(success);
        });
    };
    if (item.asset) {
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            [PHAssetChangeRequest deleteAssets:@[item.asset]];
        } completionHandler:^(BOOL success, NSError *error) { finish(success); }];
    } else {
        dispatch_async(self.writes, ^{
            finish([[NSFileManager defaultManager] removeItemAtPath:item.path error:NULL]);
        });
    }
}

@end
