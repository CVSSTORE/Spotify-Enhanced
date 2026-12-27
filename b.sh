#!/bin/bash
# Run from the root of your Taurus repo (where tweak/ lives).
set -e

mkdir -p tweak/Sources/Shared/CustomAlbums
mkdir -p tweak/Sources/Shared/ShadowPlayback

########################  CustomAlbums.h  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbums.h <<'EOF'
#import <UIKit/UIKit.h>

#define SGKeyCustomAlbums @"spotifyglass.customAlbums.list"

extern NSString *const SGCustomAlbumURI;
extern NSString *const SGCustomAlbumArtistURI;
extern NSString *const SGCustomAlbumArtistName;
extern NSString *const SGCustomAlbumTitle;
extern NSString *const SGCustomAlbumReleaseDate;
extern NSString *const SGCustomAlbumYear;
extern NSString *const SGCustomAlbumCoverPath;
extern NSString *const SGCustomAlbumTracks;
extern NSString *const SGCustomAlbumLocked;

extern NSString *const SGCustomTrackURI;
extern NSString *const SGCustomTrackTitle;
extern NSString *const SGCustomTrackSubtitle;
extern NSString *const SGCustomTrackDuration;
extern NSString *const SGCustomTrackIsEpisode;
extern NSString *const SGCustomTrackLocalPath;

extern NSNotificationName const SGCustomAlbumsDidChangeNotification;

NSArray<NSDictionary *> *SGCustomAlbums(void);
NSArray<NSDictionary *> *SGCustomAlbumsForArtist(NSString *artistURI);

void SGCustomAlbumAdd(NSDictionary *album);
void SGCustomAlbumReplace(NSDictionary *old, NSDictionary *replacement);
void SGCustomAlbumRemove(NSDictionary *album);
void SGCustomAlbumSetLocked(NSDictionary *album, BOOL locked);

NSMutableDictionary *SGCustomAlbumNew(NSString *artistURI, NSString *artistName);
NSString *SGCustomAlbumDateText(NSDictionary *album);

// name -> artist URI map (used to match artist pages to albums)
NSString *SGCustomAlbumArtistURIForName(NSString *name);
void SGCustomAlbumRememberArtist(NSString *name, NSString *uri);
EOF

########################  CustomAlbums.m  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbums.m <<'EOF'
#import "Core/SGCore.h"
#import "CustomAlbums.h"

NSString *const SGCustomAlbumURI = @"uri";
NSString *const SGCustomAlbumArtistURI = @"artistURI";
NSString *const SGCustomAlbumArtistName = @"artistName";
NSString *const SGCustomAlbumTitle = @"title";
NSString *const SGCustomAlbumReleaseDate = @"releaseDate";
NSString *const SGCustomAlbumYear = @"year";
NSString *const SGCustomAlbumCoverPath = @"coverPath";
NSString *const SGCustomAlbumTracks = @"tracks";
NSString *const SGCustomAlbumLocked = @"locked";

NSString *const SGCustomTrackURI = @"uri";
NSString *const SGCustomTrackTitle = @"title";
NSString *const SGCustomTrackSubtitle = @"subtitle";
NSString *const SGCustomTrackDuration = @"duration";
NSString *const SGCustomTrackIsEpisode = @"isEpisode";
NSString *const SGCustomTrackLocalPath = @"localPath";

NSNotificationName const SGCustomAlbumsDidChangeNotification = @"spotifyglass.customAlbums.didChange";
static NSString *const kArtistNameMapKey = @"spotifyglass.artistNameMap";

NSArray<NSDictionary *> *SGCustomAlbums(void) {
    return [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyCustomAlbums] ?: @[];
}
static void save(NSArray<NSDictionary *> *list) {
    [NSUserDefaults.standardUserDefaults setObject:list forKey:SGKeyCustomAlbums];
    [NSNotificationCenter.defaultCenter postNotificationName:SGCustomAlbumsDidChangeNotification object:nil];
}
NSArray<NSDictionary *> *SGCustomAlbumsForArtist(NSString *artistURI) {
    if (!artistURI.length) return @[];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *a in SGCustomAlbums())
        if ([a[SGCustomAlbumArtistURI] isEqualToString:artistURI]) [out addObject:a];
    return out;
}
void SGCustomAlbumAdd(NSDictionary *album) {
    save([SGCustomAlbums() arrayByAddingObject:album]);
    SGCustomAlbumRememberArtist(album[SGCustomAlbumArtistName], album[SGCustomAlbumArtistURI]);
}
void SGCustomAlbumReplace(NSDictionary *old, NSDictionary *r) {
    NSMutableArray *l = [SGCustomAlbums() mutableCopy];
    NSUInteger i = [l indexOfObject:old];
    if (i == NSNotFound) [l addObject:r]; else l[i] = r;
    save(l);
}
void SGCustomAlbumRemove(NSDictionary *album) {
    NSMutableArray *l = [SGCustomAlbums() mutableCopy];
    NSUInteger i = [l indexOfObject:album];
    if (i == NSNotFound) return;
    [l removeObjectAtIndex:i];
    save(l);
}
void SGCustomAlbumSetLocked(NSDictionary *album, BOOL locked) {
    NSMutableDictionary *u = [album mutableCopy];
    u[SGCustomAlbumLocked] = @(locked);
    SGCustomAlbumReplace(album, u);
}
NSMutableDictionary *SGCustomAlbumNew(NSString *artistURI, NSString *artistName) {
    return [@{
        SGCustomAlbumURI: NSUUID.UUID.UUIDString,
        SGCustomAlbumArtistURI: artistURI ?: @"",
        SGCustomAlbumArtistName: artistName ?: @"",
        SGCustomAlbumTitle: @"",
        SGCustomAlbumReleaseDate: @"",
        SGCustomAlbumYear: @0,
        SGCustomAlbumCoverPath: @"",
        SGCustomAlbumTracks: @[],
        SGCustomAlbumLocked: @NO,
    } mutableCopy];
}
NSString *SGCustomAlbumDateText(NSDictionary *album) {
    NSString *date = album[SGCustomAlbumReleaseDate];
    if (date.length) return date;
    NSNumber *year = album[SGCustomAlbumYear];
    return year.integerValue > 0 ? year.stringValue : @"";
}
NSString *SGCustomAlbumArtistURIForName(NSString *name) {
    if (!name.length) return nil;
    NSDictionary *map = [NSUserDefaults.standardUserDefaults dictionaryForKey:kArtistNameMapKey];
    return map[name.lowercaseString];
}
void SGCustomAlbumRememberArtist(NSString *name, NSString *uri) {
    if (!name.length || !uri.length) return;
    NSMutableDictionary *map = [[NSUserDefaults.standardUserDefaults dictionaryForKey:kArtistNameMapKey] mutableCopy] ?: [NSMutableDictionary dictionary];
    map[name.lowercaseString] = uri;
    [NSUserDefaults.standardUserDefaults setObject:map forKey:kArtistNameMapKey];
}
EOF

########################  CustomAlbumSort.h  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumSort.h <<'EOF'
#import <Foundation/Foundation.h>
NSInteger SGCustomAlbumSortKey(NSString *releaseDate);
NSArray *SGMergeCustomAlbums(NSArray *officialAlbums, NSString *artistURI);
EOF

########################  CustomAlbumSort.m  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumSort.m <<'EOF'
#import "CustomAlbumSort.h"
#import "CustomAlbums.h"
#import "CustomAlbumProxy.h"

NSInteger SGCustomAlbumSortKey(NSString *releaseDate) {
    if (!releaseDate.length) return 0;
    NSArray<NSString *> *p = [releaseDate componentsSeparatedByString:@"-"];
    NSInteger y = p.count > 0 ? p[0].integerValue : 0;
    NSInteger m = p.count > 1 ? p[1].integerValue : 0;
    NSInteger d = p.count > 2 ? p[2].integerValue : 0;
    return y * 10000 + m * 100 + d;
}

static NSInteger officialKey(id a) {
    @try {
        if ([a respondsToSelector:@selector(releaseDate)]) {
            id v = ((id(*)(id,SEL))objc_msgSend)(a, @selector(releaseDate));
            if ([v isKindOfClass:NSString.class]) return SGCustomAlbumSortKey(v);
        }
        if ([a respondsToSelector:@selector(year)]) {
            NSInteger y = ((NSInteger(*)(id,SEL))objc_msgSend)(a, @selector(year));
            return y * 10000;
        }
    } @catch (__unused NSException *e) {}
    return 0;
}

NSArray *SGMergeCustomAlbums(NSArray *official, NSString *artistURI) {
    NSArray<NSDictionary *> *custom = SGCustomAlbumsForArtist(artistURI);
    if (!custom.count) return official;

    NSMutableArray *cWrapped = [NSMutableArray array];
    for (NSDictionary *a in custom)
        if ([a[SGCustomAlbumLocked] boolValue])
            [cWrapped addObject:[[SGCustomAlbumProxy alloc] initWithAlbum:a]];

    NSMutableArray *all = [NSMutableArray arrayWithArray:official ?: @[]];
    [all addObjectsFromArray:cWrapped];

    [all sortUsingComparator:^NSComparisonResult(id a, id b) {
        NSInteger ka = [a isKindOfClass:SGCustomAlbumProxy.class]
            ? SGCustomAlbumSortKey([(SGCustomAlbumProxy *)a releaseDate])
            : officialKey(a);
        NSInteger kb = [b isKindOfClass:SGCustomAlbumProxy.class]
            ? SGCustomAlbumSortKey([(SGCustomAlbumProxy *)b releaseDate])
            : officialKey(b);
        if (ka != kb) return ka < kb ? NSOrderedAscending : NSOrderedDescending;
        BOOL ac = [a isKindOfClass:SGCustomAlbumProxy.class];
        BOOL bc = [b isKindOfClass:SGCustomAlbumProxy.class];
        if (ac != bc) return ac ? NSOrderedDescending : NSOrderedAscending;
        if (ac && bc) return [[(SGCustomAlbumProxy *)a title] compare:[(SGCustomAlbumProxy *)b title]];
        NSUInteger ia = [official indexOfObject:a], ib = [official indexOfObject:b];
        if (ia == NSNotFound || ib == NSNotFound) return NSOrderedSame;
        return ia < ib ? NSOrderedAscending : NSOrderedDescending;
    }];
    return all;
}
EOF

########################  CustomAlbumProxy.h  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumProxy.h <<'EOF'
#import <UIKit/UIKit.h>
@interface SGCustomAlbumProxy : NSObject
- (instancetype)initWithAlbum:(NSDictionary *)album;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *artistName;
@property (nonatomic, copy, readonly) NSString *releaseDate;
@property (nonatomic, readonly) NSInteger year;
@property (nonatomic, readonly) BOOL isCustomAlbum;
- (UIImage *)artworkImage;
- (NSURL *)artworkURL;
@end
EOF

########################  CustomAlbumProxy.m  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumProxy.m <<'EOF'
#import "CustomAlbumProxy.h"
#import "CustomAlbums.h"

@implementation SGCustomAlbumProxy {
    NSDictionary *_album;
}
- (instancetype)initWithAlbum:(NSDictionary *)album {
    if ((self = [super init])) _album = [album copy];
    return self;
}
- (NSString *)title { return _album[SGCustomAlbumTitle] ?: @""; }
- (NSString *)artistName { return _album[SGCustomAlbumArtistName] ?: @""; }
- (NSString *)releaseDate { return SGCustomAlbumDateText(_album); }
- (NSInteger)year {
    NSString *d = self.releaseDate;
    return [d substringToIndex:MIN(4, d.length)].integerValue;
}
- (BOOL)isCustomAlbum { return YES; }
- (UIImage *)artworkImage {
    NSString *p = _album[SGCustomAlbumCoverPath];
    return p.length ? [UIImage imageWithContentsOfFile:p] : nil;
}
- (NSURL *)artworkURL {
    NSString *p = _album[SGCustomAlbumCoverPath];
    return p.length ? [NSURL fileURLWithPath:p] : nil;
}
- (id)forwardingTargetForSelector:(SEL)sel {
    if ([_album respondsToSelector:sel]) return _album;
    return nil;
}
@end
EOF

########################  CustomAlbumDS.h  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumDS.h <<'EOF'
#import <UIKit/UIKit.h>

// Installs the custom-album data-source proxy on the artist page's album collection view.
void SGCustomAlbumInstallForPage(UIView *page, NSString *artistURI);

// Walks the page's header for the artist title. Same pattern as AlbumHeader.x.
NSString *SGCustomAlbumArtistNameFromPage(UIView *page);
EOF

########################  CustomAlbumDS.m  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumDS.m <<'EOF'
#import "Core/SGCore.h"
#import "Shared/CustomAlbums/CustomAlbums.h"
#import "CustomAlbumSort.h"
#import "CustomAlbumProxy.h"
#import "CustomAlbumDS.h"
#import <objc/message.h>
#import <objc/runtime.h>

static char kArtistTitleKey;

static NSString *trimmed(NSString *s) {
    return [s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

NSString *SGCustomAlbumArtistNameFromPage(UIView *page) {
    UIView *title = SGRFindByIdentifier(page, @"CreativeWorkPlatform.Components.UI.TitleRow", &kArtistTitleKey);
    if (!title) return nil;
    __block NSString *found = nil;
    SGForEachView(title, ^(UIView *v) {
        if (found) return;
        if (![v isKindOfClass:UILabel.class]) return;
        NSString *t = trimmed(((UILabel *)v).text);
        if (t.length) found = t;
    });
    return found;
}

@interface SGCustomAlbumDS : NSObject <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, weak)   id<UICollectionViewDataSource> original;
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
        [self.original collectionView:cv didSelectItemAtIndexPath:ip];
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
        ds.original = cv.dataSource;
        ds.artistURI = artistURI;
        ds.albumSection = sec;
        cv.dataSource = ds;
        [cv reloadData];
    });
}
EOF

########################  CustomAlbumRows.x  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumRows.x <<'EOF'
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
EOF

########################  CustomAlbumsSettings.h  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumsSettings.h <<'EOF'
#import <UIKit/UIKit.h>
UIViewController *SGCustomAlbumsPage(void);
UIViewController *SGCustomAlbumsSettingsPage(void);
NSString *SGCustomAlbumsSummary(void);
EOF

########################  CustomAlbumsSettings.m  ########################
cat > tweak/Sources/Shared/CustomAlbums/CustomAlbumsSettings.m <<'EOF'
#import "Core/SGCore.h"
#import "Settings/SGPage.h"
#import "Settings/SGPageStyle.h"
#import "Settings/SGModPage.h"
#import "Shared/Player/PlayerState.h"
#import "Headers/SPTPlayer.h"
#import "CustomAlbums.h"
#import "CustomAlbumsSettings.h"
#import <PhotosUI/PhotosUI.h>
#import <objc/message.h>

static NSString *const kCoversFolder = @"customAlbumCovers";

// Read the now-playing track via SPTPlayer (same lookup as ShadowPlayback).
static id SGFindPlayerForSettings(void) {
    for (NSString *clsName in @[@"SPTPlayerImpl", @"SPTPlayer", @"SPTPlayerV2"]) {
        Class cls = NSClassFromString(clsName);
        if (!cls) continue;
        for (NSString *selName in @[@"sharedPlayer", @"shared", @"player", @"defaultPlayer", @"sharedInstance"]) {
            SEL sel = NSSelectorFromString(selName);
            if ([cls respondsToSelector:sel]) {
                id p = ((id(*)(id, SEL))objc_msgSend)(cls, sel);
                if (p) return p;
            }
        }
    }
    return nil;
}
static SPTPlayerState *SGNowState(void) {
    id p = SGFindPlayerForSettings();
    if (!p || ![p respondsToSelector:@selector(state)]) return nil;
    return ((SPTPlayerState*(*)(id,SEL))objc_msgSend)(p, @selector(state));
}
static NSDictionary *SGNowPlayingTrack(void) {
    SPTPlayerState *s = SGNowState();
    if (!s || !s.track) return nil;
    return @{
        SGCustomTrackURI: [s.track.URI description] ?: @"",
        SGCustomTrackTitle: s.track.trackTitle ?: @"",
        SGCustomTrackSubtitle: s.track.artistName ?: @"",
        SGCustomTrackDuration: @(s.duration),
        SGCustomTrackIsEpisode: @([[s.track.URI description] containsString:@"episode"]),
    };
}
static NSString *SGNowPlayingArtistURI(void) {
    SPTPlayerState *s = SGNowState();
    if (!s || !s.track) return nil;
    return [s.track.artistURI description];
}
static NSString *SGNowPlayingArtistName(void) {
    SPTPlayerState *s = SGNowState();
    return s.track.artistName;
}

#pragma mark - list page

@interface SGCustomAlbumsPageController : SGPage
@end
@implementation SGCustomAlbumsPageController {
    NSArray<NSDictionary *> *_albums;
}
- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"Custom albums";
        _albums = SGCustomAlbums();
    }
    return self;
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload)
        name:SGCustomAlbumsDidChangeNotification object:nil];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)reload { _albums = SGCustomAlbums(); [self.tableView reloadData]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return s == 1 ? MAX((NSInteger)_albums.count, 1) : 1;
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
    return s == 1 ? SGSectionHeader(t, @"Albums") : nil;
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s {
    return s == 1 ? SGSectionHeaderHeight : SGSectionGap;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell = SGDequeueCell(t, @"customAlbum");
    if (p.section == 0) {
        SGFillCell(cell, @"New album for the artist playing now…", nil, nil, @"plus.circle");
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }
    if (!_albums.count) { SGFillCell(cell, @"No albums yet", nil, SGGrey(), nil); return cell; }
    NSDictionary *a = _albums[(NSUInteger)p.row];
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ · %lu tracks",
                     a[SGCustomAlbumArtistName], SGCustomAlbumDateText(a),
                     (unsigned long)[a[SGCustomAlbumTracks] count]];
    SGFillCell(cell, a[SGCustomAlbumTitle], sub, nil,
               [a[SGCustomAlbumLocked] boolValue] ? @"lock.fill" : nil);
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 1 && _albums.count > 0;
}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)p {
    if (s != UITableViewCellEditingStyleDelete) return;
    SGCustomAlbumRemove(_albums[(NSUInteger)p.row]); [self reload];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 0) {
        NSString *uri = SGNowPlayingArtistURI();
        if (!uri) return;
        NSMutableDictionary *album = SGCustomAlbumNew(uri, SGNowPlayingArtistName());
        NSDictionary *track = SGNowPlayingTrack();
        if (track) album[SGCustomAlbumTracks] = @[track];
        [self.navigationController pushViewController:
            [[SGCustomAlbumEditorController alloc] initWithNewAlbum:album] animated:YES];
    } else if (_albums.count) {
        [self.navigationController pushViewController:
            [[SGCustomAlbumEditorController alloc] initWithAlbum:_albums[(NSUInteger)p.row]] animated:YES];
    }
}
@end

#pragma mark - editor

@interface SGCustomAlbumEditorController : SGPage <PHPickerViewControllerDelegate>
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;
- (instancetype)initWithAlbum:(NSDictionary *)album;
@end
@implementation SGCustomAlbumEditorController {
    NSMutableDictionary *_album;
    NSDictionary *_original;
}
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"New album"; _album = [album mutableCopy]; _original = nil;
    }
    return self;
}
- (instancetype)initWithAlbum:(NSDictionary *)album {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"Edit album"; _album = [album mutableCopy]; _original = album;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Save"
        style:UIBarButtonItemStyleDone target:self action:@selector(save)];
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (NSArray<NSDictionary *> *)tracks { return _album[SGCustomAlbumTracks] ?: @[]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 4; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    switch (s) { case 0: return 4; case 1: return 1; case 2: return MAX((NSInteger)[self tracks].count, 1); default: return 1; }
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
    if (s == 0) return SGSectionHeader(t, @"Details");
    if (s == 1) return SGSectionHeader(t, @"Add");
    if (s == 2) return SGSectionHeader(t, @"Tracks");
    return SGSectionHeader(t, @"Visibility");
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s { return SGSectionHeaderHeight; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell = SGDequeueCell(t, @"customAlbumEdit");
    if (p.section == 0) {
        switch (p.row) {
            case 0: SGFillCell(cell, _album[SGCustomAlbumTitle], @"Title", nil, nil); break;
            case 1: SGFillCell(cell, _album[SGCustomAlbumArtistName], @"Artist name", nil, nil); break;
            case 2: SGFillCell(cell, SGCustomAlbumDateText(_album), @"Release date (2024 or 2024-05-01)", nil, nil); break;
            default: SGFillCell(cell, @"Cover art", _album[SGCustomAlbumCoverPath].length ? @"Tap to change" : @"Tap to choose", nil, @"photo"); break;
        }
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (p.section == 1) {
        SGFillCell(cell, @"Add track playing now", nil, nil, @"plus.circle");
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (p.section == 2) {
        NSArray *tracks = [self tracks];
        if (!tracks.count) { SGFillCell(cell, @"No tracks yet", nil, SGGrey(), nil); return cell; }
        NSDictionary *tr = tracks[(NSUInteger)p.row];
        SGFillCell(cell, tr[SGCustomTrackTitle], tr[SGCustomTrackSubtitle], nil, nil);
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else {
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [_album[SGCustomAlbumLocked] boolValue];
        [sw addTarget:self action:@selector(lockChanged:) forControlEvents:UIControlEventValueChanged];
        SGFillCell(cell, @"Locked", @"Shows as an album on the artist page", nil, nil);
        cell.accessoryView = sw;
    }
    return cell;
}
- (void)lockChanged:(UISwitch *)sw { _album[SGCustomAlbumLocked] = @(sw.isOn); }
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 2 && [self tracks].count > 0;
}
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 2 && [self tracks].count > 1;
}
- (UITableViewCellEditingStyle)tableView:(UITableView *)t editingStyleForRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 2 ? UITableViewCellEditingStyleDelete : UITableViewCellEditingStyleNone;
}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)p {
    if (s != UITableViewCellEditingStyleDelete) return;
    NSMutableArray *tracks = [[self tracks] mutableCopy];
    [tracks removeObjectAtIndex:(NSUInteger)p.row];
    _album[SGCustomAlbumTracks] = tracks; [t reloadData];
}
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    NSMutableArray *tracks = [[self tracks] mutableCopy];
    id item = tracks[(NSUInteger)from.row];
    [tracks removeObjectAtIndex:(NSUInteger)from.row];
    [tracks insertObject:item atIndex:(NSUInteger)to.row];
    _album[SGCustomAlbumTracks] = tracks;
}
- (void)textAlertTitle:(NSString *)t initial:(NSString *)i onSave:(void(^)(NSString *))cb {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.text = i; f.clearButtonMode = UITextFieldViewModeWhileEditing; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *s = [a.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        cb(s);
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 0) {
        if (p.row == 0) [self textAlertTitle:@"Album title" initial:_album[SGCustomAlbumTitle] onSave:^(NSString *x){ _album[SGCustomAlbumTitle]=x; [t reloadData]; }];
        else if (p.row == 1) [self textAlertTitle:@"Artist name" initial:_album[SGCustomAlbumArtistName] onSave:^(NSString *x){ _album[SGCustomAlbumArtistName]=x; [t reloadData]; }];
        else if (p.row == 2) [self textAlertTitle:@"Release date" initial:SGCustomAlbumDateText(_album) onSave:^(NSString *x){
            _album[SGCustomAlbumReleaseDate]=x;
            _album[SGCustomAlbumYear]=@([x substringToIndex:MIN(4,x.length)].integerValue);
            [t reloadData];
        }];
        else [self pickCover];
    } else if (p.section == 1) {
        NSDictionary *track = SGNowPlayingTrack();
        if (track) { NSMutableArray *a = [[self tracks] mutableCopy]; [a addObject:track]; _album[SGCustomAlbumTracks]=a; [t reloadData]; }
    } else if (p.section == 2 && [self tracks].count) {
        // Could open an edit-track alert, but titles come from now-playing, so no-op for now.
    }
}
- (void)pickCover {
    PHPickerConfiguration *cfg = [PHPickerConfiguration new];
    cfg.filter = PHPickerFilter.imagesFilter; cfg.selectionLimit = 1;
    PHPickerViewController *pk = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    pk.delegate = self; [self presentViewController:pk animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)pk didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [pk dismissViewControllerAnimated:YES completion:nil];
    if (!results.count) return;
    NSItemProvider *prov = results[0].itemProvider;
    if (![prov canLoadObjectOfClass:UIImage.class]) return;
    __weak typeof(self) weak = self;
    [prov loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading> o, NSError *e) {
        if (![o isKindOfClass:UIImage.class]) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *path = [weak saveCover:(UIImage *)o];
            if (path) { weak->_album[SGCustomAlbumCoverPath]=path; [weak.tableView reloadData]; }
        });
    }];
}
- (NSString *)saveCover:(UIImage *)image {
    NSData *d = UIImageJPEGRepresentation(image, 0.9); if (!d) return nil;
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject
                     stringByAppendingPathComponent:kCoversFolder];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *path = [dir stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".jpg"]];
    return [d writeToFile:path atomically:YES] ? path : nil;
}
- (void)save {
    NSString *title = [_album[SGCustomAlbumTitle] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!title.length) return;
    if (![self tracks].count) return;
    NSMutableDictionary *final = [_album mutableCopy];
    final[SGCustomAlbumTitle] = title;
    if (_original) SGCustomAlbumReplace(_original, final); else SGCustomAlbumAdd(final);
    [self.navigationController popViewControllerAnimated:YES];
}
@end

UIViewController *SGCustomAlbumsPage(void) { return [SGCustomAlbumsPageController new]; }
NSString *SGCustomAlbumsSummary(void) {
    NSUInteger c = SGCustomAlbums().count;
    return c ? [NSString stringWithFormat:@"%lu albums", (unsigned long)c] : @"Off";
}
UIViewController *SGCustomAlbumsSettingsPage(void) {
    SGModRow *albums = SGPageRow(@"Custom albums", ^UIViewController *{ return SGCustomAlbumsPage(); });
    albums.value = ^NSString *{ return SGCustomAlbumsSummary(); };
    albums.refreshOn = SGCustomAlbumsDidChangeNotification;
    NSArray<SGModSection *> *sections = @[
        SGNotedSection(@"Albums", @[SGWithSymbol(albums, @"rectangle.stack.badge.plus")],
            @"Play an artist's song, then open Custom albums to build one. Locked makes it show as an album on the artist page."),
    ];
    return [[SGModPage alloc] initWithTitle:@"Custom Albums" intro:nil sections:sections footer:nil];
}
EOF

########################  ShadowPlayback.h  ########################
cat > tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.h <<'EOF'
#import <UIKit/UIKit.h>

extern NSString *const SGShadowSpotifyURI;
extern NSString *const SGShadowLocalPath;
extern NSString *const SGShadowMatchKey;
extern NSString *const SGShadowLocalTitle;
extern NSString *const SGShadowLocalArtist;
extern NSString *const SGShadowLocalAlbum;

extern NSNotificationName const SGShadowDidChangeNotification;

NSArray<NSDictionary *> *SGShadowMappings(void);
void SGShadowAddMapping(NSDictionary *m);
void SGShadowRemoveMapping(NSDictionary *m);
NSDictionary *SGShadowMappingForKey(NSString *key);
NSDictionary *SGShadowMappingForURI(NSString *uri);
NSString *SGShadowMatchKeyFor(NSString *title, NSString *artist);

BOOL SGShadowActivate(NSDictionary *mapping);
void SGShadowDeactivate(void);
BOOL SGShadowIsActive(void);

NSDictionary *SGShadowCurrentMapping(void);
double SGShadowLocalPosition(void);
double SGShadowLocalDuration(void);
BOOL SGShadowIsPlaying(void);

void SGShadowMirrorPause(void);
void SGShadowMirrorResume(void);
void SGShadowMirrorSeek(double seconds);
void SGShadowMirrorTrackChange(NSString *newKey);

void SGInstallShadowPlayback(void);

void SGSpotifyPlay(NSString *spotifyURI);
void SGSpotifyPause(void);
void SGSpotifyResume(void);
void SGSpotifyNext(void);
EOF

########################  ShadowPlayback.m  ########################
cat > tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.m <<'EOF'
#import "Core/SGCore.h"
#import "ShadowPlayback.h"
#import "ShadowMute.h"
#import "Headers/SPTPlayer.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <objc/message.h>

NSString *const SGShadowSpotifyURI = @"spotifyURI";
NSString *const SGShadowLocalPath  = @"localPath";
NSString *const SGShadowMatchKey   = @"matchKey";
NSString *const SGShadowLocalTitle = @"localTitle";
NSString *const SGShadowLocalArtist = @"localArtist";
NSString *const SGShadowLocalAlbum  = @"localAlbum";

NSNotificationName const SGShadowDidChangeNotification = @"spotifyglass.shadow.didChange";
static NSString *const kMappingsKey = @"spotifyglass.shadow.mappings";

static AVPlayer *_local;
static NSTimer  *_sync;
static NSDictionary *_current;
static id _player;
static id _observer;

NSString *SGShadowMatchKeyFor(NSString *title, NSString *artist) {
    NSString *t = [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString ?: @"";
    NSString *a = [artist stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString ?: @"";
    return [NSString stringWithFormat:@"%@|%@", t, a];
}
NSArray<NSDictionary *> *SGShadowMappings(void) {
    return [NSUserDefaults.standardUserDefaults arrayForKey:kMappingsKey] ?: @[];
}
static void saveMappings(NSArray<NSDictionary *> *l) {
    [NSUserDefaults.standardUserDefaults setObject:l forKey:kMappingsKey];
}
void SGShadowAddMapping(NSDictionary *m) { saveMappings([SGShadowMappings() arrayByAddingObject:m]); }
void SGShadowRemoveMapping(NSDictionary *m) {
    NSMutableArray *l = [SGShadowMappings() mutableCopy]; [l removeObject:m]; saveMappings(l);
}
NSDictionary *SGShadowMappingForKey(NSString *key) {
    if (!key.length) return nil;
    for (NSDictionary *m in SGShadowMappings())
        if ([m[SGShadowMatchKey] isEqualToString:key]) return m;
    return nil;
}
NSDictionary *SGShadowMappingForURI(NSString *uri) {
    if (!uri.length) return nil;
    for (NSDictionary *m in SGShadowMappings())
        if ([m[SGShadowSpotifyURI] isEqualToString:uri]) return m;
    return nil;
}

static id SGFindPlayer(void) {
    if (_player) return _player;
    for (NSString *clsName in @[@"SPTPlayerImpl", @"SPTPlayer", @"SPTPlayerV2"]) {
        Class cls = NSClassFromString(clsName);
        if (!cls) continue;
        for (NSString *selName in @[@"sharedPlayer", @"shared", @"player", @"defaultPlayer", @"sharedInstance"]) {
            SEL sel = NSSelectorFromString(selName);
            if ([cls respondsToSelector:sel]) {
                id p = ((id(*)(id, SEL))objc_msgSend)(cls, sel);
                if (p) { _player = p; return _player; }
            }
        }
    }
    return nil;
}
static SPTPlayerState *SGPlayerState(void) {
    id p = SGFindPlayer();
    if (!p || ![p respondsToSelector:@selector(state)]) return nil;
    return ((SPTPlayerState*(*)(id, SEL))objc_msgSend)(p, @selector(state));
}
static double SGSpotifyPosition(void) {
    SPTPlayerState *s = SGPlayerState();
    return s ? s.position : 0;
}
static double SGSpotifyDuration(void) {
    SPTPlayerState *s = SGPlayerState();
    return s ? s.duration : 0;
}
static BOOL SGSpotifyIsPlaying(void) {
    SPTPlayerState *s = SGPlayerState();
    return s ? s.isPlaying : NO;
}
static NSString *SGSpotifyCurrentTrackKey(void) {
    SPTPlayerState *s = SGPlayerState();
    if (!s || !s.track) return nil;
    return SGShadowMatchKeyFor(s.track.trackTitle, s.track.artistName);
}

static void seekLocal(void) {
    if (!_local) return;
    double pos = SGSpotifyPosition();
    double dur = SGSpotifyDuration();
    if (!isfinite(pos) || pos < 0) return;
    if (dur > 0 && pos > dur) pos = dur;
    double diff = fabs(CMTimeGetSeconds(_local.currentTime) - pos);
    if (diff > 0.25) [_local seekToTime:CMTimeMakeWithSeconds(pos, NSEC_PER_SEC)
                          toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero];
}
static void startSync(void) {
    if (_sync) return;
    _sync = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *t){ seekLocal(); }];
}
static void stopSync(void) { [_sync invalidate]; _sync = nil; }

BOOL SGShadowActivate(NSDictionary *mapping) {
    if (!mapping) return NO;
    NSString *path = mapping[SGShadowLocalPath];
    if (!path.length || ![[NSFileManager defaultManager] fileExistsAtPath:path]) return NO;
    if (_local) { [_local pause]; _local = nil; }
    _current = mapping;
    _local = [AVPlayer playerWithURL:[NSURL fileURLWithPath:path]];
    SGSetMutedExcept(_local);
    seekLocal();
    if (SGSpotifyIsPlaying()) [_local play];
    startSync();
    [NSNotificationCenter.defaultCenter postNotificationName:SGShadowDidChangeNotification object:nil];
    return YES;
}
void SGShadowDeactivate(void) {
    [_local pause]; _local = nil; _current = nil;
    stopSync(); SGUnmuteAll();
    [NSNotificationCenter.defaultCenter postNotificationName:SGShadowDidChangeNotification object:nil];
}
void SGShadowMirrorPause(void)  { [_local pause]; stopSync(); }
void SGShadowMirrorResume(void) { seekLocal(); [_local play]; startSync(); }
void SGShadowMirrorSeek(double s) {
    if (_local) [_local seekToTime:CMTimeMakeWithSeconds(s, NSEC_PER_SEC)
                    toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero];
}
void SGShadowMirrorTrackChange(NSString *newKey) {
    if ([[_current[SGShadowMatchKey] ?: @"" ] isEqualToString:newKey]) return;
    NSDictionary *next = SGShadowMappingForKey(newKey);
    if (next) SGShadowActivate(next);
    else SGShadowDeactivate();
}
NSDictionary *SGShadowCurrentMapping(void) { return _current; }
double SGShadowLocalPosition(void) { return _local ? CMTimeGetSeconds(_local.currentTime) : 0; }
double SGShadowLocalDuration(void) {
    if (!_local || !_local.currentItem) return 0;
    double d = CMTimeGetSeconds(_local.currentItem.duration);
    return isfinite(d) ? d : 0;
}
BOOL SGShadowIsPlaying(void) { return _local && _local.rate > 0; }
BOOL SGShadowIsActive(void) { return _current != nil; }

@interface SGShadowObserver : NSObject
- (void)handleState:(SPTPlayerState *)state;
@end
@implementation SGShadowObserver
- (void)handleState:(SPTPlayerState *)s {
    if (![s isKindOfClass:SPTPlayerState.class]) return;
    NSString *key = s.track ? SGShadowMatchKeyFor(s.track.trackTitle, s.track.artistName) : nil;
    if (key) SGShadowMirrorTrackChange(key);
    if (s.isPaused && _local && _local.rate > 0) SGShadowMirrorPause();
    else if (s.isPlaying && _local && _local.rate == 0) SGShadowMirrorResume();
}
- (void)playerStateDidChange:(SPTPlayerState *)s { [self handleState:s]; }
- (void)didChangeState:(SPTPlayerState *)s     { [self handleState:s]; }
- (void)stateDidChange:(SPTPlayerState *)s     { [self handleState:s]; }
- (void)playerDidChangeState:(SPTPlayerState *)s { [self handleState:s]; }
- (void)playerStateUpdated:(SPTPlayerState *)s { [self handleState:s]; }
@end

void SGInstallShadowPlayback(void) {
    SGInstallMuteHooks();
    id p = SGFindPlayer();
    if (p && [p respondsToSelector:@selector(addPlayerObserver:)]) {
        if (!_observer) _observer = [SGShadowObserver new];
        ((void(*)(id,SEL,id))objc_msgSend)(p, @selector(addPlayerObserver:), _observer);
    }
    // Fallback poll — works even if the observer method name differs.
    [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
        NSString *key = SGSpotifyCurrentTrackKey();
        if (key) SGShadowMirrorTrackChange(key);
    }];
}

void SGSpotifyPlay(NSString *uri) {
    if (!uri.length) return;
    NSURL *url = [NSURL URLWithString:uri];
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}
void SGSpotifyPause(void) {
    id p = SGFindPlayer();
    if (p && [p respondsToSelector:@selector(pause:)])
        ((id(*)(id,SEL,id))objc_msgSend)(p, @selector(pause:), nil);
}
void SGSpotifyResume(void) {
    id p = SGFindPlayer();
    if (p && [p respondsToSelector:@selector(resume:)])
        ((id(*)(id,SEL,id))objc_msgSend)(p, @selector(resume:), nil);
}
void SGSpotifyNext(void) {
    id p = SGFindPlayer();
    if (p && [p respondsToSelector:@selector(skipToNextTrack)])
        ((void(*)(id,SEL))objc_msgSend)(p, @selector(skipToNextTrack));
}
EOF

########################  ShadowMute.h  ########################
cat > tweak/Sources/Shared/ShadowPlayback/ShadowMute.h <<'EOF'
#import <Foundation/Foundation.h>
void SGInstallMuteHooks(void);
void SGSetMutedExcept(id exceptionObject);
void SGUnmuteAll(void);
EOF

########################  ShadowMute.m  ########################
cat > tweak/Sources/Shared/ShadowPlayback/ShadowMute.m <<'EOF'
#import "ShadowMute.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>

static NSHashTable *gPlayers;
static NSMutableDictionary *gOrigVolumes;
static __weak AVPlayer *gException;
static BOOL gMuted = NO;
static IMP gOrigSetVolume, gOrigPlay;

static void forceMute(AVPlayer *p) {
    if (!p || p == gException) return;
    if (!gOrigVolumes[p]) gOrigVolumes[p] = @(p.volume);
    ((void(*)(id,SEL,float))gOrigSetVolume)(p, @selector(setVolume:), 0);
}
void SGInstallMuteHooks(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gPlayers = [NSHashTable weakObjectsHashTable];
        gOrigVolumes = [NSMutableDictionary dictionary];

        Method mv = class_getInstanceMethod(AVPlayer.class, @selector(setVolume:));
        gOrigSetVolume = method_getImplementation(mv);
        method_setImplementation(mv, imp_implementationWithBlock(^(AVPlayer *player, float v) {
            [gPlayers addObject:player];
            if (gMuted) forceMute(player);
            else ((void(*)(id,SEL,float))gOrigSetVolume)(player, @selector(setVolume:), v);
        }));

        Method mp = class_getInstanceMethod(AVPlayer.class, @selector(play));
        gOrigPlay = method_getImplementation(mp);
        method_setImplementation(mp, imp_implementationWithBlock(^(AVPlayer *player) {
            [gPlayers addObject:player];
            if (gMuted) forceMute(player);
            ((void(*)(id,SEL))gOrigPlay)(player, @selector(play));
        }));
    });
}
void SGSetMutedExcept(id exception) {
    gMuted = YES; gException = exception;
    for (AVPlayer *p in gPlayers.allObjects) forceMute(p);
}
void SGUnmuteAll(void) {
    gMuted = NO; gException = nil;
    for (AVPlayer *p in gOrigVolumes.allKeys)
        ((void(*)(id,SEL,float))gOrigSetVolume)(p, @selector(setVolume:), [gOrigVolumes[p] floatValue]);
    [gOrigVolumes removeAllObjects];
}
EOF

########################  ShadowNowPlaying.h  ########################
cat > tweak/Sources/Shared/ShadowPlayback/ShadowNowPlaying.h <<'EOF'
#import <UIKit/UIKit.h>
void SGInstallNowPlayingHooks(void);
void SGReloadNowPlaying(void);
EOF

########################  ShadowNowPlaying.m  ########################
cat > tweak/Sources/Shared/ShadowPlayback/ShadowNowPlaying.m <<'EOF'
#import "ShadowNowPlaying.h"
#import "ShadowPlayback.h"
#import <MediaPlayer/MediaPlayer.h>
#import <objc/runtime.h>
#import <UIKit/UIKit.h>

static NSDictionary *localInfo(void) {
    NSDictionary *m = SGShadowCurrentMapping();
    if (!m) return nil;
    NSMutableDictionary *d = [@{
        MPMediaItemPropertyTitle:        m[SGShadowLocalTitle]  ?: @"",
        MPMediaItemPropertyArtist:       m[SGShadowLocalArtist] ?: @"",
        MPMediaItemPropertyPlaybackDuration: @(SGShadowLocalDuration()),
        MPNowPlayingInfoPropertyElapsedPlaybackTime: @(SGShadowLocalPosition()),
        MPNowPlayingInfoPropertyPlaybackRate: @(SGShadowIsPlaying() ? 1 : 0),
    } mutableCopy];
    if (m[SGShadowLocalAlbum]) d[MPMediaItemPropertyAlbumTitle] = m[SGShadowLocalAlbum];
    return d;
}

void SGInstallNowPlayingHooks(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Method orig = class_getInstanceMethod(MPNowPlayingInfoCenter.class, @selector(setNowPlayingInfo:));
        IMP origIMP = method_getImplementation(orig);
        method_setImplementation(orig, imp_implementationWithBlock(^(MPNowPlayingInfoCenter *self, NSDictionary *info) {
            NSDictionary *local = localInfo();
            if (local) {
                NSMutableDictionary *merged = [local mutableCopy];
                if (info[MPNowPlayingInfoPropertyPlaybackRate])
                    merged[MPNowPlayingInfoPropertyPlaybackRate] = info[MPNowPlayingInfoPropertyPlaybackRate];
                if (info[MPNowPlayingInfoPropertyElapsedPlaybackTime])
                    merged[MPNowPlayingInfoPropertyElapsedPlaybackTime] = info[MPNowPlayingInfoPropertyElapsedPlaybackTime];
                ((void(*)(id,SEL,NSDictionary *))origIMP)(self, @selector(setNowPlayingInfo:), merged);
            } else {
                ((void(*)(id,SEL,NSDictionary *))origIMP)(self, @selector(setNowPlayingInfo:), info);
            }
        }));
    });
}
void SGReloadNowPlaying(void) {
    if (SGShadowCurrentMapping())
        MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo = localInfo();
}
EOF

########################  LocalPlaybackCredit.h  ########################
cat > tweak/Sources/Shared/ShadowPlayback/LocalPlaybackCredit.h <<'EOF'
#import <Foundation/Foundation.h>
void SGInstallLocalPlaybackCredit(void);
EOF

########################  LocalPlaybackCredit.m  ########################
cat > tweak/Sources/Shared/ShadowPlayback/LocalPlaybackCredit.m <<'EOF'
#import "Core/SGCore.h"
#import "ShadowPlayback.h"
#import "LocalPlaybackCredit.h"
#import "Shared/ListeningStats/SGPlayLog.h"

static double _credited;
static NSTimer *_timer;

static void startCredit(void) {
    if (_timer) return;
    _timer = [NSTimer scheduledTimerWithTimeInterval:5.0 repeats:YES block:^(NSTimer *t) {
        if (SGShadowIsPlaying()) _credited += 5.0;
    }];
}
static void commit(void) {
    [_timer invalidate]; _timer = nil;
    NSDictionary *m = SGShadowCurrentMapping();
    if (m && _credited > 0) {
        double dur = SGShadowLocalDuration();
        NSString *uri = m[SGShadowSpotifyURI];
        if (uri && SGPlayCounts(_credited, dur)) {
            SGPlay *play = [SGPlay new];
            play.end    = (int64_t)time(NULL);
            play.ms     = (int64_t)(_credited * 1000);
            play.uri    = uri;
            play.title  = m[SGShadowLocalTitle]  ?: @"";
            play.artist = m[SGShadowLocalArtist] ?: @"";
            play.album  = m[SGShadowLocalAlbum]  ?: @"";
            [SGListeningLog() record:play];
        }
    }
    _credited = 0;
}

void SGInstallLocalPlaybackCredit(void) {
    [NSNotificationCenter.defaultCenter addObserverForName:SGShadowDidChangeNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
            if (SGShadowIsActive() && SGShadowIsPlaying()) startCredit();
            else commit();
        }];
}
EOF

echo "Files written:"
find tweak/Sources/Shared/CustomAlbums tweak/Sources/Shared/ShadowPlayback -type f | sort
echo ""
echo "Now add these lines to tweak/Sources/App/ModSettings.x:"
echo "  1) #import \"Shared/CustomAlbums/CustomAlbumsSettings.h\"   (near the Podcasts import)"
echo "  2) SGModRow *customAlbums = pageRow(@\"Custom Albums\", @\"rectangle.stack.badge.plus\", ^UIViewController *{ return SGCustomAlbumsSettingsPage(); });"
echo "     customAlbums.value = ^NSString *{ return SGCustomAlbumsSummary(); };"
echo "     customAlbums.refreshOn = SGCustomAlbumsDidChangeNotification;"
echo "  3) add 'customAlbums,' to the parts array right after 'podcasts,'"
echo "  4) in the %ctor (or wherever SGInstallShadowPlayback is called), call:"
echo "     SGInstallShadowPlayback(); SGInstallNowPlayingHooks(); SGInstallLocalPlaybackCredit();"