// Shake the phone to share a text outline of the screen: classes, identifiers, labels and frames.
#import "Core/SGCore.h"

static void dump(UIView *view, NSUInteger depth, NSMutableString *out) {
    NSString *label = [view isKindOfClass:UILabel.class] ? ((UILabel *)view).text : view.accessibilityLabel;
    [out appendFormat:@"%*s%@ %@", (int)depth, "", NSStringFromClass(view.class), NSStringFromCGRect(view.frame)];
    if (view.accessibilityIdentifier.length) [out appendFormat:@" id=%@", view.accessibilityIdentifier];
    if (label.length) [out appendFormat:@" \"%@\"", label];
    if ([view isKindOfClass:UICollectionView.class]) {
        UICollectionView *list = (UICollectionView *)view;
        [out appendFormat:@" dataSource=%@ layout=%@", NSStringFromClass([(NSObject *)list.dataSource class]), NSStringFromClass(list.collectionViewLayout.class)];
        for (NSInteger s = 0; s < list.numberOfSections; s++) [out appendFormat:@" s%ld=%ld", (long)s, (long)[list numberOfItemsInSection:s]];
    }
    if ([view isKindOfClass:UICollectionViewCell.class]) {
        UIView *list = view.superview;
        while (list && ![list isKindOfClass:UICollectionView.class]) list = list.superview;
        NSIndexPath *path = [(UICollectionView *)list indexPathForCell:(UICollectionViewCell *)view];
        if (path) [out appendFormat:@" at %ld.%ld", (long)path.section, (long)path.item];
    }
    [out appendString:@"\n"];
    for (UIView *sub in view.subviews) dump(sub, depth + 1, out);
}

%hook UIWindow
- (void)motionEnded:(UIEventSubtype)motion withEvent:(UIEvent *)event {
    %orig;
    UIWindow *window = (UIWindow *)self;
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (motion != UIEventSubtypeMotionShake || !window.isKeyWindow || !top || [top isKindOfClass:UIActivityViewController.class]) return;
    NSMutableString *out = [NSMutableString string];
    dump(window, 0, out);
    NSURL *file = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:@"screen.txt"]];
    if (![out writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:NULL]) return;
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
    share.popoverPresentationController.sourceView = window;
    [top presentViewController:share animated:YES completion:nil];
}
%end

%ctor {
    %init;
}
