#import "Core/SGCore.h"
#import "Redesigned/Artist/Artist.h"
#import "Shared/CustomAlbums/CustomAlbumDS.h"

static char kQueuedKey;

// Runs after the current layout pass, once however many cells asked: the list can't be reloaded inside it.
static void installSoon(UIView *page) {
    if (!page || objc_getAssociatedObject(page, &kQueuedKey)) return;
    objc_setAssociatedObject(page, &kQueuedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakPage = page;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *p = weakPage;
        if (!p) return;
        objc_setAssociatedObject(p, &kQueuedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSString *name = SGCustomAlbumArtistNameFromPage(p);
        if (!name.length) return;
        SGCustomAlbumInstallForPage(p, SGCustomAlbumArtistURIForName(name), name);
    });
}

%hook _TtC32CreativeWorkPlatform_TemplateKit12TemplateView
- (void)layoutSubviews {
    %orig;
    installSoon(SGRArtistPageOf((UIView *)self));
}
%end

// Rows arriving or scrolling in don't always lay the page out again.
%hook _TtC12Element_List18CollectionViewCell
- (void)layoutSubviews {
    %orig;
    installSoon(SGRArtistPageOf((UIView *)self));
}
%end

%ctor {
    %init;
    SGRequireClasses(@[@"_TtC32CreativeWorkPlatform_TemplateKit12TemplateView", @"_TtC12Element_List18CollectionViewCell"]);
}
