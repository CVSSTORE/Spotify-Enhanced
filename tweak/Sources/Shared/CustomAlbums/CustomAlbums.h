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
