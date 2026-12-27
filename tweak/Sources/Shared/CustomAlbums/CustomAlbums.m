#import "Core/SGCore.h"
#import "CustomAlbums.h"

NSString *const SGCustomAlbumURI = @"uri";
NSString *const SGCustomAlbumArtistURI = @"artistURI";
NSString *const SGCustomAlbumArtistName = @"artistName";
NSString *const SGCustomAlbumTitle = @"title";
NSString *const SGCustomAlbumReleaseDate = @"releaseDate";
NSString *const SGCustomAlbumYear = @"year";
NSString *const SGCustomAlbumCoverPath = @"coverPath";
NSString *const SGCustomAlbumTracks = @"tracks";
NSString *const SGCustomAlbumLocked = @"locked";

NSString *const SGCustomTrackURI = @"uri";
NSString *const SGCustomTrackTitle = @"title";
NSString *const SGCustomTrackSubtitle = @"subtitle";
NSString *const SGCustomTrackDuration = @"duration";
NSString *const SGCustomTrackIsEpisode = @"isEpisode";
NSString *const SGCustomTrackLocalPath = @"localPath";

NSNotificationName const SGCustomAlbumsDidChangeNotification = @"spotifyglass.customAlbums.didChange";
static NSString *const kArtistNameMapKey = @"spotifyglass.artistNameMap";

NSArray<NSDictionary *> *SGCustomAlbums(void) {
    return [NSUserDefaults.standardUserDefaults arrayForKey:SGKeyCustomAlbums] ?: @[];
}
static void save(NSArray<NSDictionary *> *list) {
    [NSUserDefaults.standardUserDefaults setObject:list forKey:SGKeyCustomAlbums];
    [NSNotificationCenter.defaultCenter postNotificationName:SGCustomAlbumsDidChangeNotification object:nil];
}
NSArray<NSDictionary *> *SGCustomAlbumsForArtist(NSString *artistURI) {
    if (!artistURI.length) return @[];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *a in SGCustomAlbums())
        if ([a[SGCustomAlbumArtistURI] isEqualToString:artistURI]) [out addObject:a];
    return out;
}
void SGCustomAlbumAdd(NSDictionary *album) {
    save([SGCustomAlbums() arrayByAddingObject:album]);
    SGCustomAlbumRememberArtist(album[SGCustomAlbumArtistName], album[SGCustomAlbumArtistURI]);
}
void SGCustomAlbumReplace(NSDictionary *old, NSDictionary *r) {
    NSMutableArray *l = [SGCustomAlbums() mutableCopy];
    NSUInteger i = [l indexOfObject:old];
    if (i == NSNotFound) [l addObject:r]; else l[i] = r;
    save(l);
}
void SGCustomAlbumRemove(NSDictionary *album) {
    NSMutableArray *l = [SGCustomAlbums() mutableCopy];
    NSUInteger i = [l indexOfObject:album];
    if (i == NSNotFound) return;
    [l removeObjectAtIndex:i];
    save(l);
}
void SGCustomAlbumSetLocked(NSDictionary *album, BOOL locked) {
    NSMutableDictionary *u = [album mutableCopy];
    u[SGCustomAlbumLocked] = @(locked);
    SGCustomAlbumReplace(album, u);
}
NSMutableDictionary *SGCustomAlbumNew(NSString *artistURI, NSString *artistName) {
    return [@{
        SGCustomAlbumURI: NSUUID.UUID.UUIDString,
        SGCustomAlbumArtistURI: artistURI ?: @"",
        SGCustomAlbumArtistName: artistName ?: @"",
        SGCustomAlbumTitle: @"",
        SGCustomAlbumReleaseDate: @"",
        SGCustomAlbumYear: @0,
        SGCustomAlbumCoverPath: @"",
        SGCustomAlbumTracks: @[],
        SGCustomAlbumLocked: @NO,
    } mutableCopy];
}
NSString *SGCustomAlbumDateText(NSDictionary *album) {
    NSString *date = album[SGCustomAlbumReleaseDate];
    if (date.length) return date;
    NSNumber *year = album[SGCustomAlbumYear];
    return year.integerValue > 0 ? year.stringValue : @"";
}
NSString *SGCustomAlbumArtistURIForName(NSString *name) {
    if (!name.length) return nil;
    NSDictionary *map = [NSUserDefaults.standardUserDefaults dictionaryForKey:kArtistNameMapKey];
    return map[name.lowercaseString];
}
void SGCustomAlbumRememberArtist(NSString *name, NSString *uri) {
    if (!name.length || !uri.length) return;
    NSMutableDictionary *map = [[NSUserDefaults.standardUserDefaults dictionaryForKey:kArtistNameMapKey] mutableCopy] ?: [NSMutableDictionary dictionary];
    map[name.lowercaseString] = uri;
    [NSUserDefaults.standardUserDefaults setObject:map forKey:kArtistNameMapKey];
}
