#import "CustomAlbumProxy.h"
#import "CustomAlbums.h"

@implementation SGCustomAlbumProxy {
    NSDictionary *_album;
}
- (instancetype)initWithAlbum:(NSDictionary *)album {
    if ((self = [super init])) _album = [album copy];
    return self;
}
- (NSString *)title { return _album[SGCustomAlbumTitle] ?: @""; }
- (NSString *)artistName { return _album[SGCustomAlbumArtistName] ?: @""; }
- (NSString *)releaseDate { return SGCustomAlbumDateText(_album); }
- (NSInteger)year {
    NSString *d = self.releaseDate;
    return [d substringToIndex:MIN(4, d.length)].integerValue;
}
- (BOOL)isCustomAlbum { return YES; }
- (UIImage *)artworkImage {
    NSString *p = _album[SGCustomAlbumCoverPath];
    return p.length ? [UIImage imageWithContentsOfFile:p] : nil;
}
- (NSURL *)artworkURL {
    NSString *p = _album[SGCustomAlbumCoverPath];
    return p.length ? [NSURL fileURLWithPath:p] : nil;
}
- (id)forwardingTargetForSelector:(SEL)sel {
    if ([_album respondsToSelector:sel]) return _album;
    return nil;
}
@end
