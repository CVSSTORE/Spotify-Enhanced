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
BOOL SGShadowIsActive(void){ return _current!=nil; }
