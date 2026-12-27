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
    self.contentView.backgroundColor=[UIColor colorWithWhite:0.14 alpha:1];
    _coverView=[UIImageView new]; _coverView.contentMode=UIViewContentModeScaleAspectFill; _coverView.clipsToBounds=YES; _coverView.layer.cornerRadius=4; _coverView.layer.cornerCurve=kCACornerCurveContinuous; _coverView.backgroundColor=[UIColor colorWithWhite:0.22 alpha:1]; [self.contentView addSubview:_coverView];
    _titleLabel=[UILabel new]; _titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]; _titleLabel.textColor=UIColor.whiteColor; _titleLabel.numberOfLines=2; _titleLabel.lineBreakMode=NSLineBreakByTruncatingTail; [self.contentView addSubview:_titleLabel];
    _yearLabel=[UILabel new]; _yearLabel.font=[UIFont systemFontOfSize:11 weight:UIFontWeightRegular]; _yearLabel.textColor=[UIColor colorWithWhite:0.65 alpha:1]; [self.contentView addSubview:_yearLabel];
    return self;
}
- (void)layoutSubviews{ [super layoutSubviews]; CGFloat w=self.contentView.bounds.size.width; _coverView.frame=CGRectMake(0,0,w,w); _titleLabel.frame=CGRectMake(0,w+6,w,34); _yearLabel.frame=CGRectMake(0,w+40,w,14); }
- (void)configureWithAlbum:(NSDictionary *)a{ _titleLabel.text=a[SGCustomAlbumTitle]?:@""; _yearLabel.text=SGCustomAlbumDateText(a); NSString *p=a[SGCustomAlbumCoverPath]; _coverView.image=p.length?[UIImage imageWithContentsOfFile:p]:nil; }
@end

@interface SGCustomAlbumDataSourceProxy : NSObject <UICollectionViewDataSource>
@property (nonatomic, weak) id<UICollectionViewDataSource> original;
@property (nonatomic, weak) UICollectionView *list;
@property (nonatomic, strong) NSArray *renderMap;
@property (nonatomic) NSInteger albumSection;
@end
@implementation SGCustomAlbumDataSourceProxy
- (BOOL)respondsToSelector:(SEL)sel{ return [super respondsToSelector:sel] ? YES : [self.original respondsToSelector:sel]; }
- (id)forwardingTargetForSelector:(SEL)sel{
    if (sel == @selector(collectionView:numberOfItemsInSection:) || sel == @selector(collectionView:cellForItemAtIndexPath:)) return nil;
    return [self.original respondsToSelector:sel] ? self.original : [super forwardingTargetForSelector:sel];
}
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)s{
    return s == self.albumSection ? self.renderMap.count : [self.original collectionView:cv numberOfItemsInSection:s];
}
- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip{
    if (ip.section == self.albumSection && ip.item < (NSInteger)self.renderMap.count) {
        id e = self.renderMap[ip.item];
        if ([e isKindOfClass:NSNumber.class]) {
            NSIndexPath *op = [NSIndexPath indexPathForItem:[(NSNumber*)e integerValue] inSection:ip.section];
            return [self.original collectionView:cv cellForItemAtIndexPath:op];
        }
        SGCustomAlbumCell *c = [cv dequeueReusableCellWithReuseIdentifier:@"SGCustomAlbumCell" forIndexPath:ip];
        [c configureWithAlbum:(NSDictionary*)e];
        return c;
    }
    return [self.original collectionView:cv cellForItemAtIndexPath:ip];
}
@end

@interface SGCustomAlbumDelegateProxy : NSObject <UICollectionViewDelegate>
@property (nonatomic, weak) id<UICollectionViewDelegate> original;
@property (nonatomic, weak) UICollectionView *list;
@property (nonatomic, weak) SGCustomAlbumDataSourceProxy *dataProxy;
@end
@implementation SGCustomAlbumDelegateProxy
- (BOOL)respondsToSelector:(SEL)sel{ return [super respondsToSelector:sel] ? YES : [self.original respondsToSelector:sel]; }
- (id)forwardingTargetForSelector:(SEL)sel{
    if (sel == @selector(collectionView:didSelectItemAtIndexPath:)) return nil;
    return [self.original respondsToSelector:sel] ? self.original : [super forwardingTargetForSelector:sel];
}
- (UIViewController *)vcForView:(UIView *)v{ for (UIResponder *r=v; r; r=r.nextResponder) if ([r isKindOfClass:UIViewController.class]) return (UIViewController*)r; return nil; }
- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip{
    if (ip.section == self.dataProxy.albumSection && ip.item < (NSInteger)self.dataProxy.renderMap.count) {
        id e = self.dataProxy.renderMap[ip.item];
        if ([e isKindOfClass:NSDictionary.class]) { [self showCustomAlbum:(NSDictionary*)e fromVC:[self vcForView:cv]]; return; }
        if ([e isKindOfClass:NSNumber.class]) {
            NSIndexPath *op = [NSIndexPath indexPathForItem:[(NSNumber*)e integerValue] inSection:ip.section];
            if ([self.original respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]) [self.original collectionView:cv didSelectItemAtIndexPath:op];
            return;
        }
    }
    if ([self.original respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)]) [self.original collectionView:cv didSelectItemAtIndexPath:ip];
}
- (void)showCustomAlbum:(NSDictionary *)a fromVC:(UIViewController *)vc{
    if (!vc) return;
    SGCustomAlbumEditorController *ed = [[SGCustomAlbumEditorController alloc] initWithAlbum:a];
    [vc.navigationController pushViewController:ed animated:YES];
}
@end

static NSInteger findAlbumSection(UICollectionView *list){
    for (NSInteger s = 0; s < list.numberOfSections; s++) {
        for (NSInteger i = 0; i < MIN([list numberOfItemsInSection:s], 3); i++) {
            UICollectionViewCell *cell = [list cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:s]];
            if (!cell) continue;
            __block BOOL isAlbums = NO;
            SGForEachView(cell, ^(UIView *v){
                if (isAlbums) return;
                NSString *idn = v.accessibilityIdentifier;
                if ([idn containsString:@"SectionHeading"] || [idn isEqualToString:@"Components.UI.SectionHeadingHome"]) {
                    NSString *l = v.accessibilityLabel;
                    if ([l isEqualToString:@"Albums"] || [l isEqualToString:@"Popular releases"] || [l isEqualToString:@"Releases"]) isAlbums = YES;
                }
            });
            if (isAlbums) return s;
        }
    }
    return -1;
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

void SGCustomAlbumInstallForPage(UIView *page, NSString *uri){
    if (!page || !uri.length) return;
    __block UICollectionView *list = nil;
    SGForEachView(page, ^(UIView *v){ if (!list && [v isKindOfClass:UICollectionView.class] && v.bounds.size.width >= 200) list=(UICollectionView*)v; });
    if (!list || objc_getAssociatedObject(list, &kContextKey)) return;

    id<UICollectionViewDataSource> origDS = list.dataSource;
    if (!origDS) return;
    NSInteger sec = findAlbumSection(list);
    if (sec < 0) return;
    NSInteger n = [origDS collectionView:list numberOfItemsInSection:sec];
    if (n <= 0) return;

    NSMutableArray *locked = [NSMutableArray array];
    for (NSDictionary *a in SGCustomAlbumsForArtist(uri)) if ([a[SGCustomAlbumLocked] boolValue]) [locked addObject:a];
    if (!locked.count) return;

    NSMutableArray<NSNumber*> *years = [NSMutableArray array];
    for (NSInteger i = 0; i < n; i++) {
        // Only cells already on screen: asking the data source for one outside its own layout pass can crash.
        UICollectionViewCell *c = [list cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:sec]];
        [years addObject:@(c ? yearFromOfficialCell(c) : 0)];
    }

    NSMutableArray *entries = [NSMutableArray array];
    for (NSInteger i = 0; i < n; i++) [entries addObject:@{@"t":@"o",@"i":@(i),@"y":years[i]}];
    for (NSDictionary *a in locked) [entries addObject:@{@"t":@"c",@"a":a,@"y":@(SGCustomAlbumSortKey(SGCustomAlbumDateText(a))/10000)}];
    [entries sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b){
        NSInteger ya=[a[@"y"] integerValue], yb=[b[@"y"] integerValue];
        return ya>yb?NSOrderedAscending:(ya<yb?NSOrderedDescending:NSOrderedSame);
    }];

    NSMutableArray *map = [NSMutableArray array];
    for (NSDictionary *e in entries) [map addObject:([e[@"t"] isEqualToString:@"o"]) ? e[@"i"] : e[@"a"]];

    SGCustomAlbumDataSourceProxy *p = [SGCustomAlbumDataSourceProxy new];
    p.original = origDS; p.list = list; p.renderMap = map; p.albumSection = sec;
    list.dataSource = p;
    [list registerClass:SGCustomAlbumCell.class forCellWithReuseIdentifier:@"SGCustomAlbumCell"];

    SGCustomAlbumDelegateProxy *d = [SGCustomAlbumDelegateProxy new];
    d.original = list.delegate; d.list = list; d.dataProxy = p;
    list.delegate = d;
    // The list holds its delegate weakly, so the proxy has to be kept alive here.
    objc_setAssociatedObject(list, &kDelegateKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    objc_setAssociatedObject(list, &kContextKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [list reloadData];
}
