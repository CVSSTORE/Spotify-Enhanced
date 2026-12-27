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
