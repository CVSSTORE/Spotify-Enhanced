#import "Core/SGCore.h"
#import "ShadowPlayback.h"
#import "LocalPlaybackCredit.h"
#import "Shared/ListeningStats/SGPlayLog.h"
#import "Shared/ListeningStats/ListeningStats.h"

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
