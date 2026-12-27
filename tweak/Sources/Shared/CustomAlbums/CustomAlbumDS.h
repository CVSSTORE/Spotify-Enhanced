#import <UIKit/UIKit.h>
#import "Settings/SGPage.h"
NSString *SGCustomAlbumArtistNameFromPage(UIView *page);
NSString *SGCustomAlbumArtistURIForName(NSString *name);
void SGCustomAlbumInstallForPage(UIView *page, NSString *uri);
@interface SGCustomAlbumEditorController : SGPage
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;
- (instancetype)initWithAlbum:(NSDictionary *)album;
@end
