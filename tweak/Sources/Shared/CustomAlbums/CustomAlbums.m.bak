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
