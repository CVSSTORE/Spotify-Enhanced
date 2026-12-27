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
