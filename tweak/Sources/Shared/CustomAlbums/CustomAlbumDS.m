#import "Core/SGCore.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import "CustomAlbums.h"
#import "CustomAlbumDS.h"
#import "CustomAlbumSort.h"

static char kContextKey, kDelegateKey;
static NSMutableDictionary<NSString *, NSString *> *gNameToURI;

static NSString *trimmed(NSString *t){ NSString *c=[t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; return c.length?c:nil; }

static NSString *artistURIFromResponder(UIResponder *resp){
    for (UIResponder *r = resp; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        if (![r respondsToSelector:NSSelectorFromString(@"spt_pageURI")]) continue;
        id uri = ((id(*)(id, SEL))objc_msgSend)(r, NSSelectorFromString(@"spt_pageURI"));
        NSString *s = [uri isKindOfClass:NSURL.class] ? [(NSURL*)uri absoluteString] : ([uri isKindOfClass:NSString.class] ? (NSString*)uri : nil);
        if ([s hasPrefix:@"spotify:artist:"]) return s;
    }
    return nil;
}

NSString *SGCustomAlbumArtistNameFromPage(UIView *page){
    if (!page) return nil;
    __block NSString *found = nil;
    SGForEachView(page, ^(UIView *v){
        if (found || ![v isKindOfClass:UILabel.class]) return;
        if ([v.accessibilityIdentifier isEqualToString:@"Encore.AdaptiveTitle"] || [v.superview.accessibilityIdentifier isEqualToString:@"Encore.AdaptiveTitle"]) {
            NSString *t = trimmed(((UILabel*)v).text); if (t.length > 1) found = t;
        }
    });
    if (!found) {
        SGForEachView(page, ^(UIView *v){
            if (found || ![NSStringFromClass(v.class) containsString:@"ImageHeader"]) return;
            SGForEachView(v, ^(UIView *s){ if (found || ![s isKindOfClass:UILabel.class]) return; NSString *t = trimmed(((UILabel*)s).text); if (t.length > 1) found = t; });
        });
    }
    if (found) { NSString *uri = artistURIFromResponder(page); if (uri.length) { if (!gNameToURI) gNameToURI = [NSMutableDictionary new]; gNameToURI[found] = uri; } }
    return found;
}

NSString *SGCustomAlbumArtistURIForName(NSString *n){
    if (!n.length) return nil;
    if (gNameToURI[n]) return gNameToURI[n];
    for (NSDictionary *a in SGCustomAlbums()) if ([a[SGCustomAlbumArtistName] isEqualToString:n]) { NSString *u = a[SGCustomAlbumArtistURI]; if (u.length) { if (!gNameToURI) gNameToURI=[NSMutableDictionary new]; gNameToURI[n]=u; return u; } }
    return nil;
}

@interface SGCustomAlbumCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *coverView;
@property (nonatomic, strong) UILabel *titleLabel, *yearLabel;
- (void)configureWithAlbum:(NSDictionary *)album;
@end
@implementation SGCustomAlbumCell
- (instancetype)initWithFrame:(CGRect)f{
    if (!(self=[super initWithFrame:f])) return nil;
    self.contentView.backgroundColor=UIColor.clearColor;
    _coverView=[UIImageView new]; _coverView.contentMode=UIViewContentModeScaleAspectFill; _coverView.clipsToBounds=YES; _coverView.layer.cornerRadius=4; _coverView.layer.cornerCurve=kCACornerCurveContinuous; _coverView.backgroundColor=[UIColor colorWithWhite:0.22 alpha:1]; [self.contentView addSubview:_coverView];
    _titleLabel=[UILabel new]; _titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]; _titleLabel.textColor=UIColor.whiteColor; _titleLabel.numberOfLines=1; _titleLabel.lineBreakMode=NSLineBreakByTruncatingTail; [self.contentView addSubview:_titleLabel];
    _yearLabel=[UILabel new]; _yearLabel.font=[UIFont systemFontOfSize:11 weight:UIFontWeightRegular]; _yearLabel.textColor=[UIColor colorWithWhite:0.65 alpha:1]; [self.contentView addSubview:_yearLabel];
    return self;
}
- (void)layoutSubviews{ [super layoutSubviews]; CGFloat w=self.contentView.bounds.size.width; _coverView.frame=CGRectMake(16,8,56,56); _titleLabel.frame=CGRectMake(84,16,w-100,20); _yearLabel.frame=CGRectMake(84,40,w-100,16); }
- (UICollectionViewLayoutAttributes *)preferredLayoutAttributesFittingAttributes:(UICollectionViewLayoutAttributes *)attributes{ UICollectionViewLayoutAttributes *r=[attributes copy]; r.size=CGSizeMake(r.size.width,72); return r; }
- (void)configureWithAlbum:(NSDictionary *)a{ _titleLabel.text=a[SGCustomAlbumTitle]?:@""; _yearLabel.text=SGCustomAlbumDateText(a); NSString *p=a[SGCustomAlbumCoverPath]; _coverView.image=p.length?[UIImage imageWithContentsOfFile:p]:nil; }
@end

@interface SGCustomAlbumDataSourceProxy : NSObject <UICollectionViewDataSource>
@property (nonatomic, weak) id<UICollectionViewDataSource> original;
@property (nonatomic, strong) NSArray *renderMap;   // nil once the section changed under it
@property (nonatomic, strong) NSArray *albums;
@property (nonatomic) NSInteger albumSection, builtCount;
// The index path Spotify knows an item by, or nil for a custom album.
- (NSIndexPath *)originalPath:(NSIndexPath *)ip;
@end
@implementation SGCustomAlbumDataSourceProxy
- (NSIndexPath *)originalPath:(NSIndexPath *)ip{
    if (ip.section != self.albumSection || ip.item >= (NSInteger)self.renderMap.count) return ip;
    id e = self.renderMap[ip.item];
    return [e isKindOfClass:NSNumber.class] ? [NSIndexPath indexPathForItem:[e integerValue] inSection:ip.section] : nil;
}
- (BOOL)respondsToSelector:(SEL)sel{ return [super respondsToSelector:sel] ? YES : [self.original respondsToSelector:sel]; }
- (id)forwardingTargetForSelector:(SEL)sel{ return [self.original respondsToSelector:sel] ? self.original : [super forwardingTargetForSelector:sel]; }
- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv{
    return [self.original respondsToSelector:_cmd] ? [self.original numberOfSectionsInCollectionView:cv] : 1;
}
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s{
    NSInteger n = [self.original collectionView:cv numberOfItemsInSection:s];
    if (s != self.albumSection) return n;
    if (n != self.builtCount && self.renderMap) { self.renderMap = nil; SGLog(@"custom albums: section changed, rebuilding"); }
    return self.renderMap ? (NSInteger)self.renderMap.count : n;
}
- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self originalPath:ip];
    if (op) return [self.original collectionView:cv cellForItemAtIndexPath:op];
    SGCustomAlbumCell *c = [cv dequeueReusableCellWithReuseIdentifier:@"SGCustomAlbumCell" forIndexPath:ip];
    [c configureWithAlbum:self.renderMap[ip.item]];
    return c;
}
@end

@interface SGCustomAlbumDelegateProxy : NSObject <UICollectionViewDelegate>
@property (nonatomic, weak) id<UICollectionViewDelegate> original;
@property (nonatomic, weak) SGCustomAlbumDataSourceProxy *dataProxy;
@end
@implementation SGCustomAlbumDelegateProxy
- (BOOL)respondsToSelector:(SEL)sel{ return [super respondsToSelector:sel] ? YES : [self.original respondsToSelector:sel]; }
- (id)forwardingTargetForSelector:(SEL)sel{ return [self.original respondsToSelector:sel] ? self.original : [super forwardingTargetForSelector:sel]; }
// Spotify's delegate is only ever told about its own items, by its own index paths.
- (void)collectionView:(UICollectionView *)cv willDisplayCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    if (op && [self.original respondsToSelector:_cmd]) [self.original collectionView:cv willDisplayCell:cell forItemAtIndexPath:op];
}
- (void)collectionView:(UICollectionView *)cv didEndDisplayingCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    if (op && ![cell isKindOfClass:SGCustomAlbumCell.class] && [self.original respondsToSelector:_cmd]) [self.original collectionView:cv didEndDisplayingCell:cell forItemAtIndexPath:op];
}
- (BOOL)collectionView:(UICollectionView *)cv shouldHighlightItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    return op && [self.original respondsToSelector:_cmd] ? [self.original collectionView:cv shouldHighlightItemAtIndexPath:op] : YES;
}
- (BOOL)collectionView:(UICollectionView *)cv shouldSelectItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    return op && [self.original respondsToSelector:_cmd] ? [self.original collectionView:cv shouldSelectItemAtIndexPath:op] : YES;
}
- (void)collectionView:(UICollectionView *)cv didHighlightItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    if (op && [self.original respondsToSelector:_cmd]) [self.original collectionView:cv didHighlightItemAtIndexPath:op];
}
- (void)collectionView:(UICollectionView *)cv didUnhighlightItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    if (op && [self.original respondsToSelector:_cmd]) [self.original collectionView:cv didUnhighlightItemAtIndexPath:op];
}
- (UIViewController *)vcForView:(UIView *)v{ for (UIResponder *r=v; r; r=r.nextResponder) if ([r isKindOfClass:UIViewController.class]) return (UIViewController*)r; return nil; }
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip{
    NSIndexPath *op = [self.dataProxy originalPath:ip];
    if (!op) { [self showCustomAlbum:self.dataProxy.renderMap[ip.item] fromVC:[self vcForView:cv]]; return; }
    if ([self.original respondsToSelector:_cmd]) [self.original collectionView:cv didSelectItemAtIndexPath:op];
}
- (void)showCustomAlbum:(NSDictionary *)a fromVC:(UIViewController *)vc{
    if (!vc) return;
    SGCustomAlbumEditorController *ed = [[SGCustomAlbumEditorController alloc] initWithAlbum:a];
    [vc.navigationController pushViewController:ed animated:YES];
}
@end

static void note(NSString *what){
    static NSString *last;
    if ([what isEqualToString:last]) return;
    last = [what copy];
    SGLog(@"custom albums: %@", what);
}

static BOOL isAlbumsHeading(UIView *cell){
    __block BOOL heading = NO, albums = NO;
    NSArray *titles = @[@"albums", @"popular releases", @"releases"];
    SGForEachView(cell, ^(UIView *v){ if ([v.accessibilityIdentifier containsString:@"SectionHeading"]) heading = YES; });
    if (!heading) return NO;
    SGForEachView(cell, ^(UIView *v){
        NSString *t = [v isKindOfClass:UILabel.class] ? ((UILabel*)v).text : v.accessibilityLabel;
        if (t && [titles containsObject:t.lowercaseString]) albums = YES;
    });
    return albums;
}

static NSInteger yearFromOfficialCell(UIView *cell){
    __block NSInteger year = 0;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"\\b(19|20)\\d{2}\\b" options:0 error:nil];
    SGForEachView(cell, ^(UIView *v){
        if (year) return;
        NSString *t = [v isKindOfClass:UILabel.class] ? ((UILabel*)v).text : v.accessibilityLabel;
        if (!t.length) return;
        NSTextCheckingResult *m = [re firstMatchInString:t options:0 range:NSMakeRange(0, t.length)];
        if (m) year = [[t substringWithRange:m.range] integerValue];
    });
    return year;
}

static void restore(UICollectionView *list){
    SGCustomAlbumDataSourceProxy *p = objc_getAssociatedObject(list, &kContextKey);
    SGCustomAlbumDelegateProxy *d = objc_getAssociatedObject(list, &kDelegateKey);
    BOOL ours = p && list.dataSource == p;
    if (ours) list.dataSource = p.original;
    if (d && list.delegate == d) list.delegate = d.original;
    objc_setAssociatedObject(list, &kContextKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(list, &kDelegateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (ours) [list reloadData];
}

void SGCustomAlbumInstallForPage(UIView *page, NSString *uri, NSString *name){
    if (!page) return;
    __block UICollectionView *list = nil;
    // The first wide list found is the page's own: carousels sit inside it.
    SGForEachView(page, ^(UIView *v){ if (!list && [v isKindOfClass:UICollectionView.class] && v.bounds.size.width >= 200) list=(UICollectionView*)v; });
    if (!list) { note(@"no list on the artist page"); return; }

    NSMutableArray *locked = [NSMutableArray array];
    for (NSDictionary *a in SGCustomAlbums()) {
        if (![a[SGCustomAlbumLocked] boolValue]) continue;
        BOOL sameURI = uri.length && [a[SGCustomAlbumArtistURI] isEqualToString:uri];
        BOOL sameName = name.length && [a[SGCustomAlbumArtistName] caseInsensitiveCompare:name] == NSOrderedSame;
        if (sameURI || sameName) [locked addObject:a];
    }

    SGCustomAlbumDataSourceProxy *old = objc_getAssociatedObject(list, &kContextKey);
    if (old) {
        if (list.dataSource == old && old.renderMap && [old.albums isEqualToArray:locked]) return;
        restore(list);   // rebuilt on the next pass, from Spotify's own items
        return;
    }
    if (!locked.count) { note([NSString stringWithFormat:@"no locked album for %@ (%@)", name, uri ?: @"no URI"]); return; }
    id<UICollectionViewDataSource> origDS = list.dataSource;
    if (!origDS) { note(@"list has no data source yet"); return; }

    NSIndexPath *heading = nil;
    for (UICollectionViewCell *c in list.visibleCells) {
        if (isAlbumsHeading(c)) { heading = [list indexPathForCell:c]; break; }
    }
    if (!heading) { note(@"releases heading not on screen (English titles only)"); return; }
    NSInteger sec = heading.section, n = [origDS collectionView:list numberOfItemsInSection:sec];
    NSInteger start = heading.item + 1, end = start;
    NSMutableArray<NSNumber*> *years = [NSMutableArray array];
    for (; end < n; end++) {
        UICollectionViewCell *c = [list cellForItemAtIndexPath:[NSIndexPath indexPathForItem:end inSection:sec]];
        if (!c) { note(@"releases not all on screen yet"); return; }
        NSInteger y = yearFromOfficialCell(c);
        if (!y) break;
        [years addObject:@(y)];
    }
    if (!years.count) { note([NSString stringWithFormat:@"no release rows under the heading (section %ld, item %ld of %ld)", (long)sec, (long)heading.item, (long)n]); return; }

    [locked sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b){
        NSInteger ka = SGCustomAlbumSortKey(SGCustomAlbumDateText(a)), kb = SGCustomAlbumSortKey(SGCustomAlbumDateText(b));
        return ka>kb?NSOrderedAscending:(ka<kb?NSOrderedDescending:NSOrderedSame);
    }];
    // Official rows keep Spotify's order; each custom album goes before the first older one.
    NSMutableArray *map = [NSMutableArray array];
    NSUInteger next = 0;
    for (NSInteger i = 0; i < n; i++) {
        if (i >= start && i <= end) {
            NSInteger y = i < end ? years[i - start].integerValue : NSIntegerMin;
            while (next < locked.count && SGCustomAlbumSortKey(SGCustomAlbumDateText(locked[next]))/10000 > y) [map addObject:locked[next++]];
        }
        [map addObject:@(i)];
    }
    while (next < locked.count) [map addObject:locked[next++]];

    SGCustomAlbumDataSourceProxy *p = [SGCustomAlbumDataSourceProxy new];
    p.original = origDS; p.renderMap = map; p.albumSection = sec; p.builtCount = n;
    // Kept in the order the check above builds them in.
    NSMutableArray *asStored = [NSMutableArray array];
    for (NSDictionary *a in SGCustomAlbums()) if ([locked containsObject:a]) [asStored addObject:a];
    p.albums = asStored;
    SGCustomAlbumDelegateProxy *d = [SGCustomAlbumDelegateProxy new];
    d.original = list.delegate; d.dataProxy = p;
    // The list holds both weakly, so they are kept alive here.
    objc_setAssociatedObject(list, &kContextKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(list, &kDelegateKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [list registerClass:SGCustomAlbumCell.class forCellWithReuseIdentifier:@"SGCustomAlbumCell"];
    list.dataSource = p;
    list.delegate = d;
    [list reloadData];
    note([NSString stringWithFormat:@"added %lu album(s) in section %ld", (unsigned long)locked.count, (long)sec]);
}
