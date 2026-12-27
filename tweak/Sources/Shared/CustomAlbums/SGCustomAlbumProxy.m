#import "SGCustomAlbumProxy.h"
#import "CustomAlbums.h"
@implementation SGCustomAlbumProxy { NSDictionary *_a; }
- (instancetype)initWithAlbum:(NSDictionary *)a{ if((self=[super init])) _a=[a copy]; return self; }
- (NSString *)title{ return _a[SGCustomAlbumTitle]?:@""; }
- (NSString *)artistName{ return _a[SGCustomAlbumArtistName]?:@""; }
- (NSString *)releaseDate{ return SGCustomAlbumDateText(_a); }
- (NSInteger)year{ NSString *d=self.releaseDate; return d.length>=4?[d substringToIndex:4].integerValue:0; }
- (BOOL)isCustomAlbum{ return YES; }
- (UIImage *)artworkImage{ NSString *p=_a[SGCustomAlbumCoverPath]; return p.length?[UIImage imageWithContentsOfFile:p]:nil; }
- (NSURL *)artworkURL{ NSString *p=_a[SGCustomAlbumCoverPath]; return p.length?[NSURL fileURLWithPath:p]:nil; }
@end
