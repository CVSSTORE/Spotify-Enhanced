#import <UIKit/UIKit.h>
@interface SGCustomAlbumProxy : NSObject
- (instancetype)initWithAlbum:(NSDictionary *)album;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *artistName;
@property (nonatomic, copy, readonly) NSString *releaseDate;
@property (nonatomic, readonly) NSInteger year;
@property (nonatomic, readonly) BOOL isCustomAlbum;
- (UIImage *)artworkImage;
- (NSURL *)artworkURL;
@end
