#import "Core/SGCore.h"
#import "Settings/SGPage.h"
#import "Settings/SGPageStyle.h"
#import "Settings/SGModPage.h"
#import "Shared/Player/PlayerState.h"
#import "Headers/SPTPlayer.h"
#import "CustomAlbums.h"
#import "CustomAlbumsSettings.h"
#import <PhotosUI/PhotosUI.h>
#import <objc/message.h>

static NSString *const kCoversFolder = @"customAlbumCovers";

// Read the now-playing track via SPTPlayer.
static id SGFindPlayerForSettings(void) {
    for (NSString *clsName in @[@"SPTPlayerImpl", @"SPTPlayer", @"SPTPlayerV2"]) {
        Class cls = NSClassFromString(clsName);
        if (!cls) continue;
        for (NSString *selName in @[@"sharedPlayer", @"shared", @"player", @"defaultPlayer", @"sharedInstance"]) {
            SEL sel = NSSelectorFromString(selName);
            if ([cls respondsToSelector:sel]) {
                id p = ((id(*)(id, SEL))objc_msgSend)(cls, sel);
                if (p) return p;
            }
        }
    }
    return nil;
}
static SPTPlayerState *SGNowState(void) {
    id p = SGFindPlayerForSettings();
    if (!p || ![p respondsToSelector:@selector(state)]) return nil;
    return ((SPTPlayerState*(*)(id,SEL))objc_msgSend)(p, @selector(state));
}
static NSDictionary *SGNowPlayingTrack(void) {
    SPTPlayerState *s = SGNowState();
    if (!s || !s.track) return nil;
    return @{
        SGCustomTrackURI: [s.track.URI description] ?: @"",
        SGCustomTrackTitle: s.track.trackTitle ?: @"",
        SGCustomTrackSubtitle: s.track.artistName ?: @"",
        SGCustomTrackDuration: @(s.duration),
        SGCustomTrackIsEpisode: @([[s.track.URI description] containsString:@"episode"]),
    };
}
static NSString *SGNowPlayingArtistURI(void) {
    SPTPlayerState *s = SGNowState();
    if (!s || !s.track) return nil;
    return [s.track.artistURI description];
}
static NSString *SGNowPlayingArtistName(void) {
    SPTPlayerState *s = SGNowState();
    return s.track.artistName;
}

#pragma mark - forward declaration

// Declared here so the list controller can push it before its full @interface appears below.
@interface SGCustomAlbumEditorController : SGPage
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;
- (instancetype)initWithAlbum:(NSDictionary *)album;
@end

#pragma mark - list page

@interface SGCustomAlbumsPageController : SGPage
@end
@implementation SGCustomAlbumsPageController {
    NSArray<NSDictionary *> *_albums;
}
- (instancetype)init {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"Custom albums";
        _albums = SGCustomAlbums();
    }
    return self;
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload)
        name:SGCustomAlbumsDidChangeNotification object:nil];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}
- (void)reload { _albums = SGCustomAlbums(); [self.tableView reloadData]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return s == 1 ? MAX((NSInteger)_albums.count, 1) : 1;
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
    return s == 1 ? SGSectionHeader(t, @"Albums") : nil;
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s {
    return s == 1 ? SGSectionHeaderHeight : SGSectionGap;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell = SGDequeueCell(t, @"customAlbum");
    if (p.section == 0) {
        SGFillCell(cell, @"New album for the artist playing now…", nil, nil, @"plus.circle");
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }
    if (!_albums.count) { SGFillCell(cell, @"No albums yet", nil, SGGrey(), nil); return cell; }
    NSDictionary *a = _albums[(NSUInteger)p.row];
    NSString *sub = [NSString stringWithFormat:@"%@ · %@ · %lu tracks",
                     a[SGCustomAlbumArtistName], SGCustomAlbumDateText(a),
                     (unsigned long)[a[SGCustomAlbumTracks] count]];
    SGFillCell(cell, a[SGCustomAlbumTitle], sub, nil,
               [a[SGCustomAlbumLocked] boolValue] ? @"lock.fill" : nil);
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 1 && _albums.count > 0;
}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)p {
    if (s != UITableViewCellEditingStyleDelete) return;
    SGCustomAlbumRemove(_albums[(NSUInteger)p.row]); [self reload];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 0) {
        NSString *uri = SGNowPlayingArtistURI();
        if (!uri) return;
        NSMutableDictionary *album = SGCustomAlbumNew(uri, SGNowPlayingArtistName());
        NSDictionary *track = SGNowPlayingTrack();
        if (track) album[SGCustomAlbumTracks] = @[track];
        [self.navigationController pushViewController:
            [[SGCustomAlbumEditorController alloc] initWithNewAlbum:album] animated:YES];
    } else if (_albums.count) {
        [self.navigationController pushViewController:
            [[SGCustomAlbumEditorController alloc] initWithAlbum:_albums[(NSUInteger)p.row]] animated:YES];
    }
}
@end

#pragma mark - editor

@interface SGCustomAlbumEditorController : SGPage <PHPickerViewControllerDelegate>
@end
@implementation SGCustomAlbumEditorController {
    NSMutableDictionary *_album;
    NSDictionary *_original;
}
- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"New album"; _album = [album mutableCopy]; _original = nil;
    }
    return self;
}
- (instancetype)initWithAlbum:(NSDictionary *)album {
    if ((self = [super initWithStyle:UITableViewStyleInsetGrouped])) {
        self.title = @"Edit album"; _album = [album mutableCopy]; _original = album;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Save"
        style:UIBarButtonItemStyleDone target:self action:@selector(save)];
}
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (NSArray<NSDictionary *> *)tracks { return _album[SGCustomAlbumTracks] ?: @[]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 4; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    switch (s) { case 0: return 4; case 1: return 1; case 2: return MAX((NSInteger)[self tracks].count, 1); default: return 1; }
}
- (UIView *)tableView:(UITableView *)t viewForHeaderInSection:(NSInteger)s {
    if (s == 0) return SGSectionHeader(t, @"Details");
    if (s == 1) return SGSectionHeader(t, @"Add");
    if (s == 2) return SGSectionHeader(t, @"Tracks");
    return SGSectionHeader(t, @"Visibility");
}
- (CGFloat)tableView:(UITableView *)t heightForHeaderInSection:(NSInteger)s { return SGSectionHeaderHeight; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    UITableViewCell *cell = SGDequeueCell(t, @"customAlbumEdit");
    if (p.section == 0) {
        switch (p.row) {
            case 0: SGFillCell(cell, _album[SGCustomAlbumTitle], @"Title", nil, nil); break;
            case 1: SGFillCell(cell, _album[SGCustomAlbumArtistName], @"Artist name", nil, nil); break;
            case 2: SGFillCell(cell, SGCustomAlbumDateText(_album), @"Release date (2024 or 2024-05-01)", nil, nil); break;
            default: {
                NSString *coverPath = _album[SGCustomAlbumCoverPath];
                BOOL hasCover = [coverPath isKindOfClass:NSString.class] && coverPath.length > 0;
                SGFillCell(cell, @"Cover art", hasCover ? @"Tap to change" : @"Tap to choose", nil, @"photo");
            } break;
        }
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (p.section == 1) {
        SGFillCell(cell, @"Add track playing now", nil, nil, @"plus.circle");
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (p.section == 2) {
        NSArray *tracks = [self tracks];
        if (!tracks.count) { SGFillCell(cell, @"No tracks yet", nil, SGGrey(), nil); return cell; }
        NSDictionary *tr = tracks[(NSUInteger)p.row];
        SGFillCell(cell, tr[SGCustomTrackTitle], tr[SGCustomTrackSubtitle], nil, nil);
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else {
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [_album[SGCustomAlbumLocked] boolValue];
        [sw addTarget:self action:@selector(lockChanged:) forControlEvents:UIControlEventValueChanged];
        SGFillCell(cell, @"Locked", @"Shows as an album on the artist page", nil, nil);
        cell.accessoryView = sw;
    }
    return cell;
}
- (void)lockChanged:(UISwitch *)sw { _album[SGCustomAlbumLocked] = @(sw.isOn); }
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 2 && [self tracks].count > 0;
}
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 2 && [self tracks].count > 1;
}
- (UITableViewCellEditingStyle)tableView:(UITableView *)t editingStyleForRowAtIndexPath:(NSIndexPath *)p {
    return p.section == 2 ? UITableViewCellEditingStyleDelete : UITableViewCellEditingStyleNone;
}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath *)p {
    if (s != UITableViewCellEditingStyleDelete) return;
    NSMutableArray *tracks = [[self tracks] mutableCopy];
    [tracks removeObjectAtIndex:(NSUInteger)p.row];
    _album[SGCustomAlbumTracks] = tracks; [t reloadData];
}
- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    NSMutableArray *tracks = [[self tracks] mutableCopy];
    id item = tracks[(NSUInteger)from.row];
    [tracks removeObjectAtIndex:(NSUInteger)from.row];
    [tracks insertObject:item atIndex:(NSUInteger)to.row];
    _album[SGCustomAlbumTracks] = tracks;
}
- (void)textAlertTitle:(NSString *)t initial:(NSString *)i onSave:(void(^)(NSString *))cb {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:t message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *f) { f.text = i; f.clearButtonMode = UITextFieldViewModeWhileEditing; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *s = [a.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        cb(s);
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if (p.section == 0) {
        if (p.row == 0) [self textAlertTitle:@"Album title" initial:_album[SGCustomAlbumTitle] onSave:^(NSString *x){ _album[SGCustomAlbumTitle]=x; [t reloadData]; }];
        else if (p.row == 1) [self textAlertTitle:@"Artist name" initial:_album[SGCustomAlbumArtistName] onSave:^(NSString *x){ _album[SGCustomAlbumArtistName]=x; [t reloadData]; }];
        else if (p.row == 2) [self textAlertTitle:@"Release date" initial:SGCustomAlbumDateText(_album) onSave:^(NSString *x){
            _album[SGCustomAlbumReleaseDate]=x;
            _album[SGCustomAlbumYear]=@([x substringToIndex:MIN(4,x.length)].integerValue);
            [t reloadData];
        }];
        else [self pickCover];
    } else if (p.section == 1) {
        NSDictionary *track = SGNowPlayingTrack();
        if (track) { NSMutableArray *a = [[self tracks] mutableCopy]; [a addObject:track]; _album[SGCustomAlbumTracks]=a; [t reloadData]; }
    }
}
- (void)pickCover {
    PHPickerConfiguration *cfg = [PHPickerConfiguration new];
    cfg.filter = PHPickerFilter.imagesFilter; cfg.selectionLimit = 1;
    PHPickerViewController *pk = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    pk.delegate = self; [self presentViewController:pk animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)pk didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [pk dismissViewControllerAnimated:YES completion:nil];
    if (!results.count) return;
    NSItemProvider *prov = results[0].itemProvider;
    if (![prov canLoadObjectOfClass:UIImage.class]) return;
    __weak typeof(self) weakSelf = self;
    [prov loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading> o, NSError *e) {
        if (![o isKindOfClass:UIImage.class]) return;
        UIImage *image = (UIImage *)o;
        dispatch_async(dispatch_get_main_queue(), ^{
            SGCustomAlbumEditorController *strongSelf = weakSelf;
            if (!strongSelf) return;
            NSString *path = [strongSelf saveCover:image];
            if (path) {
                strongSelf->_album[SGCustomAlbumCoverPath] = path;
                [strongSelf.tableView reloadData];
            }
        });
    }];
}
- (NSString *)saveCover:(UIImage *)image {
    NSData *d = UIImageJPEGRepresentation(image, 0.9); if (!d) return nil;
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject
                     stringByAppendingPathComponent:kCoversFolder];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *path = [dir stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".jpg"]];
    return [d writeToFile:path atomically:YES] ? path : nil;
}
- (void)save {
    NSString *title = [_album[SGCustomAlbumTitle] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!title.length) return;
    if (![self tracks].count) return;
    NSMutableDictionary *final = [_album mutableCopy];
    final[SGCustomAlbumTitle] = title;
    if (_original) SGCustomAlbumReplace(_original, final); else SGCustomAlbumAdd(final);
    [self.navigationController popViewControllerAnimated:YES];
}
@end

UIViewController *SGCustomAlbumsPage(void) { return [SGCustomAlbumsPageController new]; }
NSString *SGCustomAlbumsSummary(void) {
    NSUInteger c = SGCustomAlbums().count;
    return c ? [NSString stringWithFormat:@"%lu albums", (unsigned long)c] : @"Off";
}
UIViewController *SGCustomAlbumsSettingsPage(void) {
    SGModRow *albums = SGPageRow(@"Custom albums", ^UIViewController *{ return SGCustomAlbumsPage(); });
    albums.value = ^NSString *{ return SGCustomAlbumsSummary(); };
    albums.refreshOn = SGCustomAlbumsDidChangeNotification;
    NSArray<SGModSection *> *sections = @[
        SGNotedSection(@"Albums", @[SGWithSymbol(albums, @"rectangle.stack.badge.plus")],
            @"Play an artist's song, then open Custom albums to build one. Locked makes it show as an album on the artist page."),
    ];
    return [[SGModPage alloc] initWithTitle:@"Custom Albums" intro:nil sections:sections footer:nil];
}
