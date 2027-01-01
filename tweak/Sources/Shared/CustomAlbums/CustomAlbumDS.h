#import <UIKit/UIKit.h>
#import "Settings/SGPage.h"
NSString *SGCustomAlbumArtistNameFromPage(UIView *page);
NSString *SGCustomAlbumArtistURIForName(NSString *name);
// uri may be nil: albums are then matched by artist name.
void SGCustomAlbumInstallForPage(UIView *page, NSString *uri, NSString *name);
@interface SGCustomAlbumEditorController : SGPage
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;
- (instancetype)initWithAlbum:(NSDictionary *)album;
@end
