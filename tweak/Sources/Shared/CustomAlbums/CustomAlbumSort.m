#import <objc/message.h>
#import "CustomAlbumSort.h"
#import "CustomAlbums.h"
#import "CustomAlbumProxy.h"

NSInteger SGCustomAlbumSortKey(NSString *releaseDate) {
    if (!releaseDate.length) return 0;
    NSArray<NSString *> *p = [releaseDate componentsSeparatedByString:@"-"];
    NSInteger y = p.count > 0 ? p[0].integerValue : 0;
    NSInteger m = p.count > 1 ? p[1].integerValue : 0;
    NSInteger d = p.count > 2 ? p[2].integerValue : 0;
    return y * 10000 + m * 100 + d;
}

static NSInteger officialKey(id a) {
    @try {
        if ([a respondsToSelector:@selector(releaseDate)]) {
            id v = ((id(*)(id,SEL))objc_msgSend)(a, @selector(releaseDate));
            if ([v isKindOfClass:NSString.class]) return SGCustomAlbumSortKey(v);
        }
        if ([a respondsToSelector:@selector(year)]) {
            NSInteger y = ((NSInteger(*)(id,SEL))objc_msgSend)(a, @selector(year));
            return y * 10000;
        }
    } @catch (__unused NSException *e) {}
    return 0;
}

NSArray *SGMergeCustomAlbums(NSArray *official, NSString *artistURI) {
    NSArray<NSDictionary *> *custom = SGCustomAlbumsForArtist(artistURI);
    if (!custom.count) return official;

    NSMutableArray *cWrapped = [NSMutableArray array];
    for (NSDictionary *a in custom)
        if ([a[SGCustomAlbumLocked] boolValue])
            [cWrapped addObject:[[SGCustomAlbumProxy alloc] initWithAlbum:a]];

    NSMutableArray *all = [NSMutableArray arrayWithArray:official ?: @[]];
    [all addObjectsFromArray:cWrapped];

    [all sortUsingComparator:^NSComparisonResult(id a, id b) {
        NSInteger ka = [a isKindOfClass:SGCustomAlbumProxy.class]
            ? SGCustomAlbumSortKey([(SGCustomAlbumProxy *)a releaseDate])
            : officialKey(a);
        NSInteger kb = [b isKindOfClass:SGCustomAlbumProxy.class]
            ? SGCustomAlbumSortKey([(SGCustomAlbumProxy *)b releaseDate])
            : officialKey(b);
        if (ka != kb) return ka < kb ? NSOrderedAscending : NSOrderedDescending;
        BOOL ac = [a isKindOfClass:SGCustomAlbumProxy.class];
        BOOL bc = [b isKindOfClass:SGCustomAlbumProxy.class];
        if (ac != bc) return ac ? NSOrderedDescending : NSOrderedAscending;
        if (ac && bc) return [[(SGCustomAlbumProxy *)a title] compare:[(SGCustomAlbumProxy *)b title]];
        NSUInteger ia = [official indexOfObject:a], ib = [official indexOfObject:b];
        if (ia == NSNotFound || ib == NSNotFound) return NSOrderedSame;
        return ia < ib ? NSOrderedAscending : NSOrderedDescending;
    }];
    return all;
}
