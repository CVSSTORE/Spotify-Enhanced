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
