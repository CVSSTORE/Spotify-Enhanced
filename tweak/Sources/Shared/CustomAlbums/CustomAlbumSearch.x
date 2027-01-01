// Search results for custom albums: a card under whichever field is being typed in, when the text names an
// artist or title of a locked album. It depends on nothing of Spotify's own results list.
#import "Core/SGCore.h"
#import "CustomAlbums.h"
#import "CustomAlbumSort.h"

static NSArray<NSDictionary *> *matching(NSString *query) {
    NSString *q = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (q.length < 3) return @[];
    NSMutableArray *found = [NSMutableArray array];
    for (NSDictionary *a in SGCustomAlbums()) {
        if (![a[SGCustomAlbumLocked] boolValue]) continue;
        if ([a[SGCustomAlbumArtistName] localizedCaseInsensitiveContainsString:q] || [a[SGCustomAlbumTitle] localizedCaseInsensitiveContainsString:q]) [found addObject:a];
    }
    [found sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        NSInteger ka = SGCustomAlbumSortKey(a[SGCustomAlbumReleaseDate]), kb = SGCustomAlbumSortKey(b[SGCustomAlbumReleaseDate]);
        return ka > kb ? NSOrderedAscending : (ka < kb ? NSOrderedDescending : NSOrderedSame);
    }];
    return found;
}

// The settings' own fields are not a search.
static BOOL isOurs(UIView *view) {
    for (UIResponder *r = view; r; r = r.nextResponder) {
        if ([r isKindOfClass:UIViewController.class] && [NSStringFromClass(r.class) hasPrefix:@"SG"]) return YES;
        if ([r isKindOfClass:UIAlertController.class]) return YES;
    }
    return NO;
}

@interface SGCustomSearchCard : UIStackView
@property (nonatomic, weak) UITextField *field;
@property (nonatomic, strong) NSArray<NSDictionary *> *albums;
@property (nonatomic, strong) NSTimer *timer;
- (void)refresh;
@end

static __weak SGCustomSearchCard *sCard;
static NSString *sDismissed;

@implementation SGCustomSearchCard
- (void)close {
    [self.timer invalidate];
    [self removeFromSuperview];
}
// Gone once the field is left, covered or changed to something that matches nothing.
- (void)refresh {
    UITextField *field = self.field;
    UIWindow *window = field.window;
    CGRect frame = [field convertRect:field.bounds toView:window];
    UIView *hit = [window hitTest:CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame)) withEvent:nil];
    NSArray *albums = window && [hit isDescendantOfView:field] ? matching(field.text) : @[];
    if (!albums.count || [field.text isEqualToString:sDismissed]) { [self close]; return; }
    CGFloat top = CGRectGetMaxY(frame) + 8;
    if (![albums isEqualToArray:self.albums]) {
        self.albums = albums;
        for (UIView *row in self.arrangedSubviews.copy) [row removeFromSuperview];
        [self addRow:@"Your albums    ✕" tag:-1];
        for (NSUInteger i = 0; i < MIN(albums.count, 4); i++) {
            NSDictionary *a = albums[i];
            [self addRow:[NSString stringWithFormat:@"%@ · %@ · %@", a[SGCustomAlbumTitle], a[SGCustomAlbumArtistName], a[SGCustomAlbumReleaseDate] ?: @""] tag:(NSInteger)i];
        }
    }
    CGFloat height = self.arrangedSubviews.count * 44;
    self.frame = CGRectMake(12, top, window.bounds.size.width - 24, height);
    if (self.superview != window) [window addSubview:self];
    [window bringSubviewToFront:self];
}
- (void)addRow:(NSString *)title tag:(NSInteger)tag {
    UIButton *row = [UIButton buttonWithType:UIButtonTypeSystem];
    [row setTitle:title forState:UIControlStateNormal];
    [row setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    row.backgroundColor = [UIColor colorWithWhite:0.15 alpha:0.98];
    row.tag = tag;
    [row addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
    [row.heightAnchor constraintEqualToConstant:44].active = YES;
    [self addArrangedSubview:row];
}
- (void)tapped:(UIButton *)row {
    if (row.tag < 0) { sDismissed = [self.field.text copy]; [self close]; return; }
    if (row.tag >= (NSInteger)self.albums.count) return;
    NSDictionary *album = self.albums[(NSUInteger)row.tag];
    NSMutableArray *titles = [NSMutableArray array];
    for (NSDictionary *track in album[SGCustomAlbumTracks]) [titles addObject:track[SGCustomTrackTitle] ?: @"Untitled"];
    UIViewController *top = self.window.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    [self.field resignFirstResponder];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:album[SGCustomAlbumTitle] message:[titles componentsJoinedByString:@"\n"] preferredStyle:UIAlertControllerStyleAlert];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Close" style:UIAlertActionStyleCancel handler:nil]];
    [top presentViewController:sheet animated:YES completion:nil];
}
@end

static void typed(UITextField *field) {
    if (!field.window || isOurs(field) || !matching(field.text).count) { [sCard refresh]; return; }
    SGCustomSearchCard *card = sCard;
    if (card.field != field) {
        [card close];
        card = [SGCustomSearchCard new];
        card.axis = UILayoutConstraintAxisVertical;
        card.layer.cornerRadius = 10;
        card.clipsToBounds = YES;
        card.field = field;
        __weak SGCustomSearchCard *weakCard = card;
        card.timer = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) { [weakCard refresh]; }];
        sCard = card;
    }
    [card refresh];
}

%ctor {
    [NSNotificationCenter.defaultCenter addObserverForName:UITextFieldTextDidChangeNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *note) { typed(note.object); }];
}
