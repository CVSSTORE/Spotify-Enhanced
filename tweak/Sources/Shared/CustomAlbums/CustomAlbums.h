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
