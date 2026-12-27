CustomAlbumDS
 · M
#import "CustomAlbumDS.h"
 
static UIView *findTitle(UIView *view) {
    if ([view.accessibilityIdentifier isEqualToString:@"Encore.AdaptiveTitle"]) return view;
    for (UIView *sub in view.subviews) {
        UIView *found = findTitle(sub);
        if (found) return found;
    }
    return nil;
}
 
static NSString *firstLabelText(UIView *view) {
    if ([view isKindOfClass:UILabel.class] && ((UILabel *)view).text.length) return ((UILabel *)view).text;
    for (UIView *sub in view.subviews) {
        NSString *text = firstLabelText(sub);
        if (text) return text;
    }
    return nil;
}
 
NSString *SGCustomAlbumArtistNameFromPage(UIView *page) {
    UIView *title = findTitle(page);
    return title ? firstLabelText(title) : nil;
}
 
// Not implemented yet: custom albums are not added to the artist page.
void SGCustomAlbumInstallForPage(UIView *page, NSString *artistURI) {
}
