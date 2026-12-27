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
