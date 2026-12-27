#import "Core/SGCore.h"
#import "Redesigned/Artist/Artist.h"
#import "Shared/CustomAlbums/CustomAlbums.h"
#import "Shared/CustomAlbums/CustomAlbumDS.h"

%hook _TtC28CreativeWorkPlatform_PageKit24CreativeWorkTemplateView
- (void)layoutSubviews {
    %orig;
    UIView *page = (UIView *)self;
    if (!SGRArtistPageOf(page)) return;
    NSString *name = SGCustomAlbumArtistNameFromPage(page);
    if (!name.length) return;
    NSString *uri = SGCustomAlbumArtistURIForName(name);
    if (!uri.length) return;
    SGCustomAlbumInstallForPage(page, uri);
}
%end

%ctor {
    SGRequireClasses(@[@"_TtC28CreativeWorkPlatform_PageKit24CreativeWorkTemplateView"]);
}
