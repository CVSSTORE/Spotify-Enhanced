#!/usr/bin/env bash
# b.sh — CustomAlbums: all files, injection, settings, shadow playback, ModSettings patch, build
set -euo pipefail
cd "$(dirname "$0")"

ALBUMS=tweak/Sources/Shared/CustomAlbums
SHADOW=tweak/Sources/Shared/ShadowPlayback
mkdir -p "$ALBUMS" "$SHADOW"

backup() { [ -f "$1" ] && cp "$1" "$1.bak" && echo "backup: $1.bak" || true; }
write_file() {
    local path="$1"; backup "$path"; cat > "$path"
    [ -s "$path" ] || { echo "ERROR: $path empty"; exit 1; }
    echo "wrote: $path ($(wc -l < "$path") lines)"
}

# ══════════════════════════════════════════════ FILE: CustomAlbums.h
write_file "$ALBUMS/CustomAlbums.h" << 'EOF'
#import <UIKit/UIKit.h>
#define SGKeyCustomAlbums @"spotifyglass.customAlbums.list"
extern NSString *const SGCustomAlbumURI, *const SGCustomAlbumArtistURI, *const SGCustomAlbumArtistName;
extern NSString *const SGCustomAlbumTitle, *const SGCustomAlbumReleaseDate, *const SGCustomAlbumYear;
extern NSString *const SGCustomAlbumCoverPath, *const SGCustomAlbumTracks, *const SGCustomAlbumLocked;
extern NSString *const SGCustomTrackURI, *const SGCustomTrackTitle, *const SGCustomTrackSubtitle;
extern NSString *const SGCustomTrackDuration, *const SGCustomTrackIsEpisode, *const SGCustomTrackLocalPath;
extern NSNotificationName const SGCustomAlbumsDidChangeNotification;
NSArray<NSDictionary *> *SGCustomAlbums(void);
NSArray<NSDictionary *> *SGCustomAlbumsForArtist(NSString *artistURI);
void SGCustomAlbumAdd(NSDictionary *album);
void SGCustomAlbumReplace(NSDictionary *old, NSDictionary *replacement);
void SGCustomAlbumRemove(NSDictionary *album);
void SGCustomAlbumSetLocked(NSDictionary *album, BOOL locked);
NSMutableDictionary *SGCustomAlbumNew(NSString *artistURI, NSString *artistName);
NSString *SGCustomAlbumDateText(NSDictionary *album);
EOF

# ══════════════════════════════════════════════ FILE: CustomAlbums.m
write_file "$ALBUMS/CustomAlbums.m" << 'EOF'
#import "Core/SGCore.h"
#import "CustomAlbums.h"
NSString *const SGCustomAlbumURI=@"uri"; NSString *const SGCustomAlbumArtistURI=@"artistURI";
NSString *const SGCustomAlbumArtistName=@"artistName"; NSString *const SGCustomAlbumTitle=@"title";
NSString *const SGCustomAlbumReleaseDate=@"releaseDate"; NSString *const SGCustomAlbumYear=@"year";
NSString *const SGCustomAlbumCoverPath=@"coverPath"; NSString *const SGCustomAlbumTracks=@"tracks";
NSString *const SGCustomAlbumLocked=@"locked";
NSString *const SGCustomTrackURI=@"uri"; NSString *const SGCustomTrackTitle=@"title";
NSString *const SGCustomTrackSubtitle=@"subtitle"; NSString *const SGCustomTrackDuration=@"duration";
NSString *const SGCustomTrackIsEpisode=@"isEpisode"; NSString *const SGCustomTrackLocalPath=@"localPath";
NSNotificationName const SGCustomAlbumsDidChangeNotification=@"spotifyglass.customAlbums.didChange";
NSArray<NSDictionary *> *SGCustomAlbums(void){ return [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyCustomAlbums]?:@[]; }
static void save(NSArray<NSDictionary *> *l){ [NSUserDefaults.standardUserDefaults setObject:l forKey:SGKeyCustomAlbums]; [NSNotificationCenter.defaultCenter postNotificationName:SGCustomAlbumsDidChangeNotification object:nil]; }
NSArray<NSDictionary *> *SGCustomAlbumsForArtist(NSString *u){ if(!u.length) return @[]; NSMutableArray *o=[NSMutableArray array]; for(NSDictionary *a in SGCustomAlbums()) if([a[SGCustomAlbumArtistURI] isEqualToString:u]) [o addObject:a]; return o; }
void SGCustomAlbumAdd(NSDictionary *a){ save([SGCustomAlbums() arrayByAddingObject:a]); }
void SGCustomAlbumReplace(NSDictionary *o, NSDictionary *r){ NSMutableArray *l=[SGCustomAlbums() mutableCopy]; NSUInteger i=[l indexOfObject:o]; if(i==NSNotFound)[l addObject:r]; else l[i]=r; save(l); }
void SGCustomAlbumRemove(NSDictionary *a){ NSMutableArray *l=[SGCustomAlbums() mutableCopy]; NSUInteger i=[l indexOfObject:a]; if(i==NSNotFound) return; [l removeObjectAtIndex:i]; save(l); }
void SGCustomAlbumSetLocked(NSDictionary *a, BOOL k){ NSMutableDictionary *u=[a mutableCopy]; u[SGCustomAlbumLocked]=@(k); SGCustomAlbumReplace(a,u); }
NSMutableDictionary *SGCustomAlbumNew(NSString *u, NSString *n){ return [@{SGCustomAlbumURI:NSUUID.UUID.UUIDString,SGCustomAlbumArtistURI:u?:@"",SGCustomAlbumArtistName:n?:@"",SGCustomAlbumTitle:@"",SGCustomAlbumReleaseDate:@"",SGCustomAlbumYear:@0,SGCustomAlbumCoverPath:@"",SGCustomAlbumTracks:@[],SGCustomAlbumLocked:@NO} mutableCopy]; }
NSString *SGCustomAlbumDateText(NSDictionary *a){ NSString *d=a[SGCustomAlbumReleaseDate]; if(d.length) return d; NSNumber *y=a[SGCustomAlbumYear]; return y.integerValue>0?y.stringValue:@""; }
EOF

# ══════════════════════════════════════════════ FILE: CustomAlbumSort.h/.m
write_file "$ALBUMS/CustomAlbumSort.h" << 'EOF'
#import <Foundation/Foundation.h>
NSInteger SGCustomAlbumSortKey(NSString *releaseDate);
EOF
write_file "$ALBUMS/CustomAlbumSort.m" << 'EOF'
#import "CustomAlbumSort.h"
NSInteger SGCustomAlbumSortKey(NSString *d){ if(!d.length) return 0; NSArray<NSString*> *p=[d componentsSeparatedByString:@"-"]; NSInteger y=p.count>0?p[0].integerValue:0, m=p.count>1?p[1].integerValue:0, dd=p.count>2?p[2].integerValue:0; return y*10000+m*100+dd; }
EOF

# ══════════════════════════════════════════════ FILE: CustomAlbumDS.h
write_file "$ALBUMS/CustomAlbumDS.h" << 'EOF'
#import <UIKit/UIKit.h>
#import "Settings/SGPage.h"
NSString *SGCustomAlbumArtistNameFromPage(UIView *page);
NSString *SGCustomAlbumArtistURIForName(NSString *name);
void SGCustomAlbumInstallForPage(UIView *page, NSString *uri);
@interface SGCustomAlbumEditorController : SGPage
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;
- (instancetype)initWithAlbum:(NSDictionary *)album;
@end
EOF

# ══════════════════════════════════════════════ FILE: CustomAlbumDS.m (part 1)
write_file "$ALBUMS/CustomAlbumDS.m" << 'EOF'
#import "Core/SGCore.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Redesigned/Artist/Artist.h"
#import "CustomAlbums.h"
#import "CustomAlbumDS.h"
#import "CustomAlbumSort.h"

static char kContextKey;
static NSMutableDictionary<NSString *, NSString *> *gNameToURI;

static NSString *trimmed(NSString *t){ NSString *c=[t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; return c.length?c:nil; }

static NSString *artistURIFromResponder(UIResponder *resp){
    for (UIResponder *r = resp; r; r = r.nextResponder) {
        if (![r isKindOfClass:UIViewController.class]) continue;
        if (![r respondsToSelector:NSSelectorFromString(@"spt_pageURI")]) continue;
        id uri = [(id)r performSelector:NSSelectorFromString(@"spt_pageURI")];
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
EOF
echo "part 1 done (append part 2 next in the same file)"

# NOTE: the heredoc above overwrote CustomAlbumDS.m — append the rest:
cat >> "$ALBUMS/CustomAlbumDS.m" << 'EOF'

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
        UICollectionViewCell *c = [origDS collectionView:list cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:sec]];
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

    objc_setAssociatedObject(list, &kContextKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
EOF
echo "CustomAlbumDS.m done"

# ══════════════════════════════════════════════ FILE: ShadowPlayback.h
write_file "$SHADOW/ShadowPlayback.h" << 'EOF'
#import <UIKit/UIKit.h>
extern NSString *const SGShadowSpotifyURI, *const SGShadowLocalPath, *const SGShadowMatchKey;
extern NSString *const SGShadowLocalTitle, *const SGShadowLocalArtist, *const SGShadowLocalAlbum;
extern NSNotificationName const SGShadowDidChangeNotification;
NSArray<NSDictionary *> *SGShadowMappings(void);
void SGShadowAddMapping(NSDictionary *m);
void SGShadowRemoveMapping(NSDictionary *m);
NSDictionary *SGShadowMappingForKey(NSString *key);
NSString *SGShadowMatchKeyFor(NSString *title, NSString *artist);
BOOL SGShadowActivate(NSDictionary *mapping);
void SGShadowDeactivate(void);
void SGShadowMirrorPause(void);
void SGShadowMirrorResume(void);
void SGShadowMirrorSeek(double seconds);
void SGShadowMirrorTrackChange(NSString *newKey);
NSDictionary *SGShadowCurrentMapping(void);
double SGShadowLocalPosition(void);
double SGShadowLocalDuration(void);
BOOL SGShadowIsPlaying(void);
void SGShadowSnapshotNowPlaying(NSDictionary *info);
EOF

# ══════════════════════════════════════════════ FILE: ShadowPlayback.m
write_file "$SHADOW/ShadowPlayback.m" << 'EOF'
#import "Core/SGCore.h"
#import "ShadowPlayback.h"
#import "ShadowMute.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

NSString *const SGShadowSpotifyURI=@"spotifyURI", *const SGShadowLocalPath=@"localPath", *const SGShadowMatchKey=@"matchKey";
NSString *const SGShadowLocalTitle=@"localTitle", *const SGShadowLocalArtist=@"localArtist", *const SGShadowLocalAlbum=@"localAlbum";
NSNotificationName const SGShadowDidChangeNotification=@"spotifyglass.shadow.didChange";
static NSString *const kMaps=@"spotifyglass.shadow.mappings";
static AVPlayer *_local; static NSTimer *_sync; static NSDictionary *_current, *_lastNP; static double _lastNPAt;

NSString *SGShadowMatchKeyFor(NSString *t, NSString *a){
    NSString *tt=[t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString?:@"";
    NSString *aa=[a stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString?:@"";
    return [NSString stringWithFormat:@"%@|%@", tt, aa];
}
NSArray<NSDictionary *> *SGShadowMappings(void){ return [NSUserDefaults.standardUserDefaults arrayForKey:kMaps]?:@[]; }
static void saveM(NSArray *l){ [NSUserDefaults.standardUserDefaults setObject:l forKey:kMaps]; }
void SGShadowAddMapping(NSDictionary *m){ saveM([SGShadowMappings() arrayByAddingObject:m]); }
void SGShadowRemoveMapping(NSDictionary *m){ NSMutableArray *l=[SGShadowMappings() mutableCopy]; [l removeObject:m]; saveM(l); }
NSDictionary *SGShadowMappingForKey(NSString *k){ if(!k.length) return nil; for(NSDictionary *m in SGShadowMappings()) if([m[SGShadowMatchKey] isEqualToString:k]) return m; return nil; }
void SGShadowSnapshotNowPlaying(NSDictionary *i){ _lastNP=[i copy]; _lastNPAt=CACurrentMediaTime(); }
static double sgPos(void){ if(!_lastNP) return 0; return [_lastNP[MPNowPlayingInfoPropertyElapsedPlaybackTime] doubleValue]+[_lastNP[MPNowPlayingInfoPropertyPlaybackRate] doubleValue]*(CACurrentMediaTime()-_lastNPAt); }
static double sgRate(void){ return [_lastNP[MPNowPlayingInfoPropertyPlaybackRate] doubleValue]; }
static void seekL(void){ if(!_local) return; CMTime t=CMTimeMakeWithSeconds(sgPos(),NSEC_PER_SEC); if(fabs(CMTimeGetSeconds(_local.currentTime)-CMTimeGetSeconds(t))>0.25) [_local seekToTime:t toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero]; }
static void startS(void){ if(_sync) return; _sync=[NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer*t){ seekL(); }]; }
static void stopS(void){ [_sync invalidate]; _sync=nil; }
BOOL SGShadowActivate(NSDictionary *m){
    if(!m) return NO; NSString *p=m[SGShadowLocalPath]; if(!p.length||![[NSFileManager defaultManager] fileExistsAtPath:p]) return NO;
    if(_local){[_local pause];_local=nil;} _current=m;
    _local=[AVPlayer playerWithURL:[NSURL fileURLWithPath:p]];
    SGSetMutedExcept(_local); seekL(); if(sgRate()>0) [_local play]; startS();
    [NSNotificationCenter.defaultCenter postNotificationName:SGShadowDidChangeNotification object:nil]; return YES;
}
void SGShadowDeactivate(void){ [_local pause]; _local=nil; _current=nil; stopS(); SGUnmuteAll(); [NSNotificationCenter.defaultCenter postNotificationName:SGShadowDidChangeNotification object:nil]; }
void SGShadowMirrorPause(void){ [_local pause]; stopS(); }
void SGShadowMirrorResume(void){ seekL(); [_local play]; startS(); }
void SGShadowMirrorSeek(double s){ if(_local) [_local seekToTime:CMTimeMakeWithSeconds(s,NSEC_PER_SEC) toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero]; }
void SGShadowMirrorTrackChange(NSString *k){ if([_current[SGShadowMatchKey]?:@"" isEqualToString:k]) return; NSDictionary *n=SGShadowMappingForKey(k); if(n) SGShadowActivate(n); else SGShadowDeactivate(); }
NSDictionary *SGShadowCurrentMapping(void){ return _current; }
double SGShadowLocalPosition(void){ return _local?CMTimeGetSeconds(_local.currentTime):0; }
double SGShadowLocalDuration(void){ return _local&&_local.currentItem?CMTimeGetSeconds(_local.currentItem.duration):0; }
BOOL SGShadowIsPlaying(void){ return _local && _local.rate>0; }
EOF

# ══════════════════════════════════════════════ FILE: ShadowMute.h/.m
write_file "$SHADOW/ShadowMute.h" << 'EOF'
#import <Foundation/Foundation.h>
void SGInstallMuteHooks(void);
void SGSetMutedExcept(id exceptionObject);
void SGUnmuteAll(void);
EOF
write_file "$SHADOW/ShadowMute.m" << 'EOF'
#import "ShadowMute.h"
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
static NSHashTable *gP; static NSMutableDictionary *gV; static __weak AVPlayer *gEx; static BOOL gM; static IMP gSetV, gPlay;
static void forceM(AVPlayer *p){ if(!p||p==gEx) return; if(!gV[p]) gV[p]=@(p.volume); ((void(*)(id,SEL,float))gSetV)(p,@selector(setVolume:),0); }
void SGInstallMuteHooks(void){ static dispatch_once_t o; dispatch_once(&o,^{
    gP=[NSHashTable weakObjectsHashTable]; gV=[NSMutableDictionary dictionary];
    Method mv=class_getInstanceMethod(AVPlayer.class,@selector(setVolume:)); gSetV=method_getImplementation(mv);
    method_setImplementation(mv, imp_implementationWithBlock(^(AVPlayer *p, float v){ [gP addObject:p]; if(gM) forceM(p); else ((void(*)(id,SEL,float))gSetV)(p,@selector(setVolume:),v); }));
    Method mp=class_getInstanceMethod(AVPlayer.class,@selector(play)); gPlay=method_getImplementation(mp);
    method_setImplementation(mp, imp_implementationWithBlock(^(AVPlayer *p){ [gP addObject:p]; if(gM) forceM(p); ((void(*)(id,SEL))gPlay)(p,@selector(play)); }));
}); }
void SGSetMutedExcept(id e){ gM=YES; gEx=e; for(AVPlayer *p in gP.allObjects) forceM(p); }
void SGUnmuteAll(void){ gM=NO; gEx=nil; for(AVPlayer *p in gV.allKeys) ((void(*)(id,SEL,float))gSetV)(p,@selector(setVolume:),[gV[p] floatValue]); [gV removeAllObjects]; }
EOF

# ══════════════════════════════════════════════ FILE: ShadowNowPlaying.h/.m
write_file "$SHADOW/ShadowNowPlaying.h" << 'EOF'
#import <UIKit/UIKit.h>
void SGInstallNowPlayingHooks(void);
void SGReloadNowPlaying(void);
EOF
write_file "$SHADOW/ShadowNowPlaying.m" << 'EOF'
#import "ShadowNowPlaying.h"
#import "ShadowPlayback.h"
#import "ShadowMute.h"
#import <MediaPlayer/MediaPlayer.h>
#import <objc/runtime.h>
#import <QuartzCore/QuartzCore.h>
static NSString *_lastKey;
static NSDictionary *localInfo(void){
    NSDictionary *m=SGShadowCurrentMapping(); if(!m) return nil;
    NSMutableDictionary *d=[@{MPMediaItemPropertyTitle:m[SGShadowLocalTitle]?:@"",MPMediaItemPropertyArtist:m[SGShadowLocalArtist]?:@"",MPMediaItemPropertyPlaybackDuration:@(SGShadowLocalDuration()),MPNowPlayingInfoPropertyElapsedPlaybackTime:@(SGShadowLocalPosition()),MPNowPlayingInfoPropertyPlaybackRate:@(SGShadowIsPlaying()?1:0)} mutableCopy];
    if(m[SGShadowLocalAlbum]) d[MPMediaItemPropertyAlbumTitle]=m[SGShadowLocalAlbum];
    return d;
}
void SGInstallNowPlayingHooks(void){ static dispatch_once_t o; dispatch_once(&o,^{
    Method orig=class_getInstanceMethod(MPNowPlayingInfoCenter.class,@selector(setNowPlayingInfo:)); IMP oi=method_getImplementation(orig);
    method_setImplementation(orig, imp_implementationWithBlock(^(MPNowPlayingInfoCenter *self, NSDictionary *info){
        NSString *tt=info[MPMediaItemPropertyTitle]?:@"", *aa=info[MPMediaItemPropertyArtist]?:@"";
        double r=[info[MPNowPlayingInfoPropertyPlaybackRate] doubleValue], e=[info[MPNowPlayingInfoPropertyElapsedPlaybackTime] doubleValue];
        SGShadowSnapshotNowPlaying(info);
        NSString *k=SGShadowMatchKeyFor(tt,aa);
        if(![k isEqualToString:_lastKey]){ _lastKey=k; SGShadowMirrorTrackChange(k); }
        else if(SGShadowCurrentMapping()){ if(r==0&&SGShadowIsPlaying()) SGShadowMirrorPause(); else if(r>0&&!SGShadowIsPlaying()) SGShadowMirrorResume(); if(fabs(e-SGShadowLocalPosition())>2.0) SGShadowMirrorSeek(e); }
        NSDictionary *out=info;
        if(SGShadowCurrentMapping()){ NSMutableDictionary *mg=[localInfo() mutableCopy]; if(info[MPNowPlayingInfoPropertyPlaybackRate]) mg[MPNowPlayingInfoPropertyPlaybackRate]=info[MPNowPlayingInfoPropertyPlaybackRate]; if(info[MPNowPlayingInfoPropertyElapsedPlaybackTime]) mg[MPNowPlayingInfoPropertyElapsedPlaybackTime]=info[MPNowPlayingInfoPropertyElapsedPlaybackTime]; out=mg; }
        ((void(*)(id,SEL,NSDictionary*))oi)(self,@selector(setNowPlayingInfo:),out);
    }));
}); }
void SGReloadNowPlaying(void){ if(SGShadowCurrentMapping()) MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo=localInfo(); }
EOF

# ══════════════════════════════════════════════ FILE: CustomAlbumRows.x
write_file "tweak/Sources/Redesigned/Artist/CustomAlbumRows.x" << 'EOF'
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
EOF

# ══════════════════════════════════════════════ FILE: SGCustomAlbumProxy.h/.m
write_file "$ALBUMS/SGCustomAlbumProxy.h" << 'EOF'
#import <UIKit/UIKit.h>
@interface SGCustomAlbumProxy : NSObject
- (instancetype)initWithAlbum:(NSDictionary *)album;
@property (nonatomic, copy, readonly) NSString *title, *artistName, *releaseDate;
@property (nonatomic, readonly) NSInteger year;
@property (nonatomic, readonly) BOOL isCustomAlbum;
- (UIImage *)artworkImage;
- (NSURL *)artworkURL;
@end
EOF
write_file "$ALBUMS/SGCustomAlbumProxy.m" << 'EOF'
#import "SGCustomAlbumProxy.h"
#import "CustomAlbums.h"
@implementation SGCustomAlbumProxy { NSDictionary *_a; }
- (instancetype)initWithAlbum:(NSDictionary *)a{ if((self=[super init])) _a=[a copy]; return self; }
- (NSString *)title{ return _a[SGCustomAlbumTitle]?:@""; }
- (NSString *)artistName{ return _a[SGCustomAlbumArtistName]?:@""; }
- (NSString *)releaseDate{ return SGCustomAlbumDateText(_a); }
- (NSInteger)year{ NSString *d=self.releaseDate; return d.length>=4?[d substringToIndex:4].integerValue:0; }
- (BOOL)isCustomAlbum{ return YES; }
- (UIImage *)artworkImage{ NSString *p=_a[SGCustomAlbumCoverPath]; return p.length?[UIImage imageWithContentsOfFile:p]:nil; }
- (NSURL *)artworkURL{ NSString *p=_a[SGCustomAlbumCoverPath]; return p.length?[NSURL fileURLWithPath:p]:nil; }
@end
EOF

# ══════════════════════════════════════════════ FILE: ModSettings.x patch
if ! grep -q "CustomAlbumsSettings.h" tweak/Sources/App/ModSettings.x 2>/dev/null; then
    backup tweak/Sources/App/ModSettings.x
    python3 - << 'PY'
p = "tweak/Sources/App/ModSettings.x"
s = open(p).read()
s = s.replace('#import "Shared/Podcasts/Podcasts.h"',
              '#import "Shared/Podcasts/Podcasts.h"\n#import "Shared/CustomAlbums/CustomAlbumsSettings.h"', 1)
s = s.replace('podcasts.refreshOn = SGPodcastBlocksDidChangeNotification;',
              'podcasts.refreshOn = SGPodcastBlocksDidChangeNotification;\n    SGModRow *customAlbums = pageRow(@"Custom Albums", @"rectangle.stack.badge.plus", ^UIViewController *{ return SGCustomAlbumsSettingsPage(); });\n    customAlbums.value = ^NSString *{ return SGCustomAlbumsSummary(); };\n    customAlbums.refreshOn = SGCustomAlbumsDidChangeNotification;', 1)
s = s.replace('podcasts,\n        downloads,', 'podcasts,\n        customAlbums,\n        downloads,', 1)
open(p, "w").write(s)
print("patched ModSettings.x")
PY
else
    echo "ModSettings.x already patched"
fi

# ══════════════════════════════════════════════ FILE: CustomAlbumsSettings.m (compact editor)
write_file "$ALBUMS/CustomAlbumsSettings.m" << 'EOF'
#import "Core/SGCore.h"
#import "Settings/SGPage.h"
#import "Settings/SGPageStyle.h"
#import "Settings/SGModPage.h"
#import <PhotosUI/PhotosUI.h>
#import <MediaPlayer/MediaPlayer.h>
#import "CustomAlbums.h"
#import "CustomAlbumsSettings.h"
#import "CustomAlbumDS.h"

static NSDictionary *SGNowPlayingTrack(void){
    NSDictionary *np=MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo; if(!np) return nil;
    NSString *t=np[MPMediaItemPropertyTitle]?:@"", *a=np[MPMediaItemPropertyArtist]?:@""; if(!t.length) return nil;
    return @{SGCustomTrackURI:@"",SGCustomTrackTitle:t,SGCustomTrackSubtitle:a,SGCustomTrackDuration:np[MPMediaItemPropertyPlaybackDuration]?:@0,SGCustomTrackIsEpisode:@NO};
}
static NSString *SGNowPlayingArtistName(void){ return MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo[MPMediaItemPropertyArtist]; }
static NSString *SGNowPlayingArtistURI(void){ return SGCustomAlbumArtistURIForName(SGNowPlayingArtistName()); }

@interface SGCustomAlbumsPageController : SGPage
@end
@implementation SGCustomAlbumsPageController { NSArray *_albums; }
- (instancetype)init { if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){ self.title=@"Custom albums"; _albums=SGCustomAlbums(); } return self; }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:SGCustomAlbumsDidChangeNotification object:nil]; }
- (void)viewWillDisappear:(BOOL)a { [super viewWillDisappear:a]; [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)reload { _albums=SGCustomAlbums(); [self.tableView reloadData]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView*)t { return 2; }
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s { return s==1?MAX((NSInteger)_albums.count,1):1; }
- (UIView*)tableView:(UITableView*)t viewForHeaderInSection:(NSInteger)s { return s==1?SGSectionHeader(t,@"Albums"):nil; }
- (CGFloat)tableView:(UITableView*)t heightForHeaderInSection:(NSInteger)s { return s==1?SGSectionHeaderHeight:SGSectionGap; }
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    UITableViewCell *c=SGDequeueCell(t,@"customAlbum");
    if(p.section==0){ SGFillCell(c,@"New album for the artist playing now…",nil,nil,@"plus.circle"); c.selectionStyle=UITableViewCellSelectionStyleDefault; return c; }
    if(!_albums.count){ SGFillCell(c,@"No albums yet",nil,SGGrey(),nil); return c; }
    NSDictionary *a=_albums[(NSUInteger)p.row];
    NSString *sub=[NSString stringWithFormat:@"%@ · %@ · %lu tracks",a[SGCustomAlbumArtistName],SGCustomAlbumDateText(a),(unsigned long)[a[SGCustomAlbumTracks] count]];
    SGFillCell(c,a[SGCustomAlbumTitle],sub,nil,[a[SGCustomAlbumLocked] boolValue]?@"lock.fill":nil); c.selectionStyle=UITableViewCellSelectionStyleDefault; return c;
}
- (BOOL)tableView:(UITableView*)t canEditRowAtIndexPath:(NSIndexPath*)p { return p.section==1&&_albums.count>0; }
- (void)tableView:(UITableView*)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath*)p { if(s!=UITableViewCellEditingStyleDelete) return; SGCustomAlbumRemove(_albums[(NSUInteger)p.row]); [self reload]; }
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if(p.section==0){
        NSString *u=SGNowPlayingArtistURI(); if(!u.length) return;
        NSMutableDictionary *a=SGCustomAlbumNew(u,SGNowPlayingArtistName());
        NSDictionary *tr=SGNowPlayingTrack(); if(tr) a[SGCustomAlbumTracks]=@[tr];
        [self.navigationController pushViewController:[[SGCustomAlbumEditorController alloc] initWithNewAlbum:a] animated:YES];
    } else if(_albums.count){
        [self.navigationController pushViewController:[[SGCustomAlbumEditorController alloc] initWithAlbum:_albums[(NSUInteger)p.row]] animated:YES];
    }
}
@end

@implementation SGCustomAlbumEditorController { NSMutableDictionary *_album; NSDictionary *_orig; }
- (instancetype)initWithNewAlbum:(NSMutableDictionary*)a { if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){ self.title=@"New album"; _album=[a mutableCopy]; } return self; }
- (instancetype)initWithAlbum:(NSDictionary*)a { if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){ self.title=@"Edit album"; _album=[a mutableCopy]; _orig=a; } return self; }
- (void)viewDidLoad { [super viewDidLoad]; self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Save" style:UIBarButtonItemStyleDone target:self action:@selector(save)]; }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (NSArray*)tracks { return _album[SGCustomAlbumTracks]?:@[]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView*)t { return 4; }
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s { switch(s){ case 0: return 4; case 1: return 1; case 2: return MAX((NSInteger)[self tracks].count,1); default: return 1; } }
- (UIView*)tableView:(UITableView*)t viewForHeaderInSection:(NSInteger)s { if(s==0) return SGSectionHeader(t,@"Details"); if(s==1) return SGSectionHeader(t,@"Add"); if(s==2) return SGSectionHeader(t,@"Tracks"); return SGSectionHeader(t,@"Visibility"); }
- (CGFloat)tableView:(UITableView*)t heightForHeaderInSection:(NSInteger)s { return SGSectionHeaderHeight; }
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    UITableViewCell *c=SGDequeueCell(t,@"customAlbumEdit");
    if(p.section==0){
        switch(p.row){
            case 0: SGFillCell(c,_album[SGCustomAlbumTitle],@"Title",nil,nil); break;
            case 1: SGFillCell(c,_album[SGCustomAlbumArtistName],@"Artist name",nil,nil); break;
            case 2: SGFillCell(c,SGCustomAlbumDateText(_album),@"Release date",nil,nil); break;
            default: { NSString *h=((NSString*)_album[SGCustomAlbumCoverPath]).length?@"Tap to change":@"Tap to choose"; SGFillCell(c,@"Cover art",h,nil,@"photo"); } break;
        }
        c.selectionStyle=UITableViewCellSelectionStyleDefault;
    } else if(p.section==1){ SGFillCell(c,@"Add track playing now",nil,nil,@"plus.circle"); c.selectionStyle=UITableViewCellSelectionStyleDefault; }
    else if(p.section==2){ NSArray *tr=[self tracks]; if(!tr.count){ SGFillCell(c,@"No tracks yet",nil,SGGrey(),nil); return c; } NSDictionary *r=tr[(NSUInteger)p.row]; SGFillCell(c,r[SGCustomTrackTitle],r[SGCustomTrackSubtitle],nil,nil); c.selectionStyle=UITableViewCellSelectionStyleDefault; }
    else { UISwitch *sw=[UISwitch new]; sw.on=[_album[SGCustomAlbumLocked] boolValue]; [sw addTarget:self action:@selector(lockChanged:) forControlEvents:UIControlEventValueChanged]; SGFillCell(c,@"Locked",@"Shows as an album on the artist page",nil,nil); c.accessoryView=sw; }
    return c;
}
- (void)lockChanged:(UISwitch*)sw { _album[SGCustomAlbumLocked]=@(sw.isOn); }
- (BOOL)tableView:(UITableView*)t canEditRowAtIndexPath:(NSIndexPath*)p { return p.section==2&&[self tracks].count>0; }
- (BOOL)tableView:(UITableView*)t canMoveRowAtIndexPath:(NSIndexPath*)p { return p.section==2&&[self tracks].count>1; }
- (UITableViewCellEditingStyle)tableView:(UITableView*)t editingStyleForRowAtIndexPath:(NSIndexPath*)p { return p.section==2?UITableViewCellEditingStyleDelete:UITableViewCellEditingStyleNone; }
- (void)tableView:(UITableView*)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath*)p { if(s!=UITableViewCellEditingStyleDelete) return; NSMutableArray *a=[[self tracks] mutableCopy]; [a removeObjectAtIndex:(NSUInteger)p.row]; _album[SGCustomAlbumTracks]=a; [t reloadData]; }
- (void)tableView:(UITableView*)t moveRowAtIndexPath:(NSIndexPath*)f toIndexPath:(NSIndexPath*)to { NSMutableArray *a=[[self tracks] mutableCopy]; id it=a[(NSUInteger)f.row]; [a removeObjectAtIndex:(NSUInteger)f.row]; [a insertObject:it atIndex:(NSUInteger)to.row]; _album[SGCustomAlbumTracks]=a; }
- (void)textAlert:(NSString*)t initial:(NSString*)i onSave:(void(^)(NSString*))cb { UIAlertController *a=[UIAlertController alertControllerWithTitle:t message:nil preferredStyle:UIAlertControllerStyleAlert]; [a addTextFieldWithConfigurationHandler:^(UITextField*f){ f.text=i; f.clearButtonMode=UITextFieldViewModeWhileEditing; }]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){ NSString *s=[a.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; cb(s); }]]; [self presentViewController:a animated:YES completion:nil]; }
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if(p.section==0){
        if(p.row==0) [self textAlert:@"Album title" initial:_album[SGCustomAlbumTitle] onSave:^(NSString*x){ _album[SGCustomAlbumTitle]=x; [t reloadData]; }];
        else if(p.row==1) [self textAlert:@"Artist name" initial:_album[SGCustomAlbumArtistName] onSave:^(NSString*x){ _album[SGCustomAlbumArtistName]=x; [t reloadData]; }];
        else if(p.row==2) [self textAlert:@"Release date" initial:SGCustomAlbumDateText(_album) onSave:^(NSString*x){ _album[SGCustomAlbumReleaseDate]=x; _album[SGCustomAlbumYear]=@([x substringToIndex:MIN(4,x.length)].integerValue); [t reloadData]; }];
        else { PHPickerConfiguration *cfg=[PHPickerConfiguration new]; cfg.filter=PHPickerFilter.imagesFilter; cfg.selectionLimit=1; PHPickerViewController *pk=[[PHPickerViewController alloc] initWithConfiguration:cfg]; pk.delegate=(id<PHPickerViewControllerDelegate>)self; [self presentViewController:pk animated:YES completion:nil]; }
    } else if(p.section==1){ NSDictionary *tr=SGNowPlayingTrack(); if(tr){ NSMutableArray *a=[[self tracks] mutableCopy]; [a addObject:tr]; _album[SGCustomAlbumTracks]=a; [t reloadData]; } }
}
- (void)picker:(PHPickerViewController*)pk didFinishPicking:(NSArray<PHPickerResult*>*)res {
    [pk dismissViewControllerAnimated:YES completion:nil]; if(!res.count) return;
    NSItemProvider *prov=res[0].itemProvider; if(![prov canLoadObjectOfClass:UIImage.class]) return;
    __weak SGCustomAlbumEditorController *weak=self;
    [prov loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading>o,NSError*e){
        if(![o isKindOfClass:UIImage.class]) return;
        dispatch_async(dispatch_get_main_queue(),^{
            SGCustomAlbumEditorController *s=weak; if(!s) return;
            NSData *d=UIImageJPEGRepresentation((UIImage*)o,0.9); if(!d) return;
            NSString *dir=[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"customAlbumCovers"];
            [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
            NSString *path=[dir stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".jpg"]];
            if([d writeToFile:path atomically:YES]){ s->_album[SGCustomAlbumCoverPath]=path; [s.tableView reloadData]; }
        });
    }];
}
- (void)save { NSString *t=[_album[SGCustomAlbumTitle] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if(!t.length) return; if(![self tracks].count) return; NSMutableDictionary *f=[_album mutableCopy]; f[SGCustomAlbumTitle]=t; if(_orig) SGCustomAlbumReplace(_orig,f); else SGCustomAlbumAdd(f); [self.navigationController popViewControllerAnimated:YES]; }
@end

UIViewController *SGCustomAlbumsPage(void) { return [SGCustomAlbumsPageController new]; }
NSString *SGCustomAlbumsSummary(void) { NSUInteger c=SGCustomAlbums().count; return c?[NSString stringWithFormat:@"%lu albums",(unsigned long)c]:@"Off"; }
UIViewController *SGCustomAlbumsSettingsPage(void) {
    SGModRow *r=SGPageRow(@"Custom albums", ^UIViewController*{ return SGCustomAlbumsPage(); });
    r.value=^NSString*{ return SGCustomAlbumsSummary(); };
    r.refreshOn=SGCustomAlbumsDidChangeNotification;
    return [[SGModPage alloc] initWithTitle:@"Custom Albums" intro:nil sections:@[SGNotedSection(@"Albums",@[SGWithSymbol(r,@"rectangle.stack.badge.plus")],@"Play an artist's song, then build one. Locked makes it show as an album on the artist page.")] footer:nil];
}
EOF

echo "═══ All files written ═══"
make release#!/usr/bin/env bash
# fix-build.sh — repairs the CustomAlbums compile errors and rebuilds.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
ALBUMS="$ROOT/tweak/Sources/Shared/CustomAlbums"
SETTINGS="$ALBUMS/CustomAlbumsSettings.m"
DS="$ALBUMS/CustomAlbumDS.m"

[ -d "$ALBUMS" ] || { echo "error: $ALBUMS not found — run from the repo root"; exit 1; }
[ -f "$SETTINGS" ] || { echo "error: $SETTINGS not found"; exit 1; }
[ -f "$DS" ] || { echo "error: $DS not found"; exit 1; }

cp "$SETTINGS" "$SETTINGS.bak"
cp "$DS" "$DS.bak"
echo "==> backups written: *.bak"

python3 - "$SETTINGS" "$DS" <<'PY'
import re, sys

settings_path, ds_path = sys.argv[1], sys.argv[2]

# ---------- CustomAlbumDS.m ----------
ds = open(ds_path, encoding='utf-8').read()

# 1. Remove the bare duplicate @interface (the one without <PHPickerViewControllerDelegate>),
#    keeping the one with the delegate protocol.
iface_with_delegate = re.search(
    r'@interface\s+SGCustomAlbumEditorController\s*:\s*SGPage\s*<PHPickerViewControllerDelegate>.*?@end',
    ds, re.S)
bare_iface = re.search(
    r'@interface\s+SGCustomAlbumEditorController\s*:\s*SGPage\s*\n.*?@end',
    ds, re.S)
if bare_iface and iface_with_delegate and bare_iface.group(0) != iface_with_delegate.group(0):
    ds = ds.replace(bare_iface.group(0), '')
    print("ds: removed duplicate bare @interface SGCustomAlbumEditorController")

# 2. Collapse duplicate @implementation blocks (keep the first, drop later ones' header lines).
impls = list(re.finditer(r'@implementation\s+SGCustomAlbumEditorController\b.*?@end', ds, re.S))
if len(impls) > 1:
    for m in reversed(impls[1:]):
        ds = ds[:m.start()] + ds[m.end():]
    print(f"ds: removed {len(impls)-1} duplicate @implementation block(s)")

open(ds_path, 'w', encoding='utf-8').write(ds)

# ---------- CustomAlbumsSettings.m ----------
s = open(settings_path, encoding='utf-8').read()

# 3. Forward-declare the editor class if it's used but not declared here.
if 'SGCustomAlbumEditorController' in s and not re.search(
        r'@interface\s+SGCustomAlbumEditorController\b', s):
    marker = re.search(r'#import\s+[^\n]+\n', s)
    decl = (
        "\n@interface SGCustomAlbumEditorController : SGPage\n"
        "- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;\n"
        "- (instancetype)initWithAlbum:(NSDictionary *)album;\n"
        "@end\n\n"
    )
    if marker:
        s = s[:marker.end()] + decl + s[marker.end():]
        print("settings: inserted forward declaration of SGCustomAlbumEditorController")

# 4. Fix `_album[...].length` on id  →  cast to NSString first.
s = re.sub(
    r'_album\[SGCustomAlbumCoverPath\]\.length',
    '((NSString *)_album[SGCustomAlbumCoverPath]).length',
    s)
print("settings: cast SGCustomAlbumCoverPath subscript to NSString")

# 5. Fix dereferencing `weak->_album` inside a block.
#    Replace `if (path) { weak->_album[...] = path; [weak.tableView reloadData]; }`
#    with a strong local assignment first.
pattern = re.compile(
    r'if\s*\(\s*path\s*\)\s*\{\s*weak->_album\[SGCustomAlbumCoverPath\]\s*=\s*path;\s*'
    r'\[weak\.tableView\s+reloadData\];\s*\}', re.S)
replacement = (
    'if (path) {\n'
    '            SGCustomAlbumEditorController *strong = weak;\n'
    '            if (!strong) return;\n'
    '            strong->_album[SGCustomAlbumCoverPath] = path;\n'
    '            [strong.tableView reloadData];\n'
    '        }'
)
s, n = pattern.subn(replacement, s)
if n:
    print(f"settings: fixed {n} weak->_album dereference(s)")

# Generic fallback for any remaining `weak->_...` inside blocks:
s = re.sub(r'\bweak->_', '((SGCustomAlbumEditorController *)weak)->_', s)
if 'weak->_' not in s:
    pass

open(settings_path, 'w', encoding='utf-8').write(s)
PY

echo "==> patches applied; rebuilding"
make release
