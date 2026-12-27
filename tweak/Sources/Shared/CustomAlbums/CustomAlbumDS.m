#import "Core/SGCore.h"
#import "Shared/CustomAlbums/CustomAlbums.h"
#import "CustomAlbumSort.h"
#import "CustomAlbumProxy.h"
#import "CustomAlbumDS.h"
#import <objc/message.h>
#import <objc/runtime.h>

// Local lookup — same idea as SGRFindByIdentifier, no Redesigned import (Shared may not import Redesigned).
static UIView *findByIdentifier(UIView *root, NSString *identifier) {
    __block UIView *found = nil;
    SGForEachView(root, ^(UIView *v) {
        if (found) return;
        NSString *ident = v.accessibilityIdentifier;
        if (ident.length &&
            ([ident isEqualToString:identifier] || [ident containsString:identifier])) {
            found = v;
        }
    });
    return found;
}

NSString *SGCustomAlbumArtistNameFromPage(UIView *page) {
    UIView *title = findByIdentifier(page, @"CreativeWorkPlatform.Components.UI.TitleRow");
    if (!title) return nil;
    __block NSString *found = nil;
    SGForEachView(title, ^(UIView *v) {
        if (found) return;
        if (![v isKindOfClass:UILabel.class]) return;
        NSString *t = [(UILabel *)v text];
        t = [t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (t.length) found = t;
    });
    return found;
}

@interface SGCustomAlbumDS : NSObject <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, weak)   id<UICollectionViewDataSource, UICollectionViewDelegate> original;
@property (nonatomic, copy)   NSString *artistURI;
@property (nonatomic, assign) NSInteger albumSection;
@property (nonatomic, strong) NSArray<NSDictionary *> *customAlbums;
@end

@implementation SGCustomAlbumDS

- (NSArray<NSDictionary *> *)customAlbums {
    if (!_customAlbums) {
        NSMutableArray *locked = [NSMutableArray array];
        for (NSDictionary *a in SGCustomAlbumsForArtist(self.artistURI))
            if ([a[SGCustomAlbumLocked] boolValue]) [locked addObject:a];
        _customAlbums = locked;
    }
    return _customAlbums;
}

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)cv {
    if ([self.original respondsToSelector:@selector(numberOfSectionsInCollectionView:)])
        return [self.original numberOfSectionsInCollectionView:cv];
    return 1;
}
- (NSInteger)collectionView:(UICollectionView *)cv numberOfItemsInSection:(NSInteger)section {
    NSInteger n = [self.original collectionView:cv numberOfItemsInSection:section];
    if (section == self.albumSection) return n + (NSInteger)self.customAlbums.count;
    return n;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)cv cellForItemAtIndexPath:(NSIndexPath *)ip {
    NSInteger official = [self.original collectionView:cv numberOfItemsInSection:ip.section];
    if (ip.section == self.albumSection && ip.item >= official) {
        return [self makeCustomCell:cv indexPath:ip album:self.customAlbums[ip.item - official]];
    }
    return [self.original collectionView:cv cellForItemAtIndexPath:ip];
}

- (UICollectionViewCell *)makeCustomCell:(UICollectionView *)cv indexPath:(NSIndexPath *)ip album:(NSDictionary *)album {
    static NSString *const kFallbackID = @"SGCustomAlbumCell";
    UICollectionViewCell *cell = nil;
    for (NSString *rid in @[@"Album", @"albumCell", @"AlbumCardCell", @"ReleaseCell", @"AlbumCell"]) {
        cell = [cv dequeueReusableCellWithReuseIdentifier:rid forIndexPath:ip];
        if (cell) break;
    }
    if (!cell) cell = [cv dequeueReusableCellWithReuseIdentifier:kFallbackID forIndexPath:ip];
    if (!cell) cell = [[UICollectionViewCell alloc] initWithFrame:CGRectZero];

    SGCustomAlbumProxy *proxy = [[SGCustomAlbumProxy alloc] initWithAlbum:album];
    for (NSString *selName in @[@"configureWithModel:", @"configure:", @"setModel:", @"bindWithModel:"]) {
        SEL sel = NSSelectorFromString(selName);
        if ([cell respondsToSelector:sel]) {
            ((void(*)(id,SEL,id))objc_msgSend)(cell, sel, proxy);
            break;
        }
    }
    cell.accessibilityLabel = album[SGCustomAlbumTitle] ?: @"";
    return cell;
}

- (void)collectionView:(UICollectionView *)cv didSelectItemAtIndexPath:(NSIndexPath *)ip {
    NSInteger official = [self.original collectionView:cv numberOfItemsInSection:ip.section];
    if (ip.section == self.albumSection && ip.item >= official) {
        NSDictionary *album = self.customAlbums[ip.item - official];
        [NSNotificationCenter.defaultCenter postNotificationName:@"SGCustomAlbumTapped"
            object:nil userInfo:@{@"album": album}];
        return;
    }
    if ([self.original respondsToSelector:@selector(collectionView:didSelectItemAtIndexPath:)])
        [(id)self.original collectionView:cv didSelectItemAtIndexPath:ip];
}
@end

static NSInteger detectAlbumSection(UICollectionView *cv, id<UICollectionViewDataSource> ds) {
    NSInteger sections = [ds respondsToSelector:@selector(numberOfSectionsInCollectionView:)]
        ? [ds numberOfSectionsInCollectionView:cv] : 1;
    for (NSInteger s = 0; s < sections; s++) {
        NSInteger items = [ds collectionView:cv numberOfItemsInSection:s];
        if (items == 0) continue;
        NSIndexPath *ip = [NSIndexPath indexPathForItem:0 inSection:s];
        UICollectionViewLayoutAttributes *a =
            [cv.collectionViewLayout layoutAttributesForItemAtIndexPath:ip];
        if (!a) continue;
        if (a.size.width > 100 && fabs(a.size.width - a.size.height) < 30) return s;
    }
    return -1;
}

void SGCustomAlbumInstallForPage(UIView *page, NSString *artistURI) {
    if (!artistURI.length) return;
    SGForEachView(page, ^(UIView *v) {
        if (![v isKindOfClass:UICollectionView.class]) return;
        UICollectionView *cv = (UICollectionView *)v;
        if (!cv.dataSource || [cv.dataSource isKindOfClass:SGCustomAlbumDS.class]) return;
        NSInteger sec = detectAlbumSection(cv, cv.dataSource);
        if (sec < 0) return;
        SGCustomAlbumDS *ds = [SGCustomAlbumDS new];
        ds.original = (id<UICollectionViewDataSource, UICollectionViewDelegate>)cv.dataSource;
        ds.artistURI = artistURI;
        ds.albumSection = sec;
        cv.dataSource = ds;
        [cv reloadData];
    });
}
