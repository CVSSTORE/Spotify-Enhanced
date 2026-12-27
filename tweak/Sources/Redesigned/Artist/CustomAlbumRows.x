#import "Core/SGCore.h"
#import "Redesigned/Artist/Artist.h"
#import "Shared/CustomAlbums/CustomAlbums.h"
#import "Shared/CustomAlbums/CustomAlbumDS.h"
%hook _TtC28CreativeWorkPlatform_PageKit24CreativeWorkTemplateView
- (void)layoutSubviews {
    %orig;
    UIView *page=(UIView*)self;
    if (!SGRArtistPageOf(page)) return;
    NSString *n=SGCustomAlbumArtistNameFromPage(page);
    if (!n.length) return;
    NSString *u=SGCustomAlbumArtistURIForName(n);
    if (!u.length) return;
    SGCustomAlbumInstallForPage(page, u);
}
%end
%ctor { SGRequireClasses(@[@"_TtC28CreativeWorkPlatform_PageKit24CreativeWorkTemplateView"]); }
