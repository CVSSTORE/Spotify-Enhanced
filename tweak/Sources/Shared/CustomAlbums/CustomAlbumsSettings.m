#import "Core/SGCore.h"
#import "Settings/SGPage.h"
#import "Settings/SGPageStyle.h"
#import "Settings/SGModPage.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <MediaPlayer/MediaPlayer.h>
#import "CustomAlbums.h"
#import "CustomAlbumsSettings.h"
#import "CustomAlbumDS.h"
#import "Shared/Player/PlayerState.h"

static NSDictionary *SGNowPlayingTrack(void){
    NSDictionary *np=MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo; if(!np) return nil;
    NSString *t=np[MPMediaItemPropertyTitle]?:@"", *a=np[MPMediaItemPropertyArtist]?:@""; if(!t.length) return nil;
    return @{SGCustomTrackURI:@"",SGCustomTrackTitle:t,SGCustomTrackSubtitle:a,SGCustomTrackDuration:np[MPMediaItemPropertyPlaybackDuration]?:@0,SGCustomTrackIsEpisode:@NO};
}
static NSString *SGNowPlayingArtistName(void){ return MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo[MPMediaItemPropertyArtist]; }
static NSString *SGNowPlayingArtistURI(void){ return SGURIString(SGPlayerState().track.artistURI) ?: SGCustomAlbumArtistURIForName(SGNowPlayingArtistName()); }

@interface SGCustomAlbumsPageController : SGPage
@end
@implementation SGCustomAlbumsPageController { NSArray *_albums; }
- (instancetype)init { if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){ self.title=@"Custom albums"; _albums=SGCustomAlbums(); } return self; }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (void)viewWillAppear:(BOOL)a { [super viewWillAppear:a]; [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:SGCustomAlbumsDidChangeNotification object:nil]; }
- (void)viewWillDisappear:(BOOL)a { [super viewWillDisappear:a]; [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)reload { _albums=SGCustomAlbums(); [self.tableView reloadData]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView*)t { return 2; }
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s { return s==1?MAX((NSInteger)_albums.count,1):1; }
- (UIView*)tableView:(UITableView*)t viewForHeaderInSection:(NSInteger)s { return s==1?SGSectionHeader(t,@"Albums"):nil; }
- (CGFloat)tableView:(UITableView*)t heightForHeaderInSection:(NSInteger)s { return s==1?SGSectionHeaderHeight:SGSectionGap; }
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    UITableViewCell *c=SGDequeueCell(t,@"customAlbum");
    if(p.section==0){ SGFillCell(c,@"New album for the artist playing now…",nil,nil,@"plus.circle"); c.selectionStyle=UITableViewCellSelectionStyleDefault; return c; }
    if(!_albums.count){ SGFillCell(c,@"No albums yet",nil,SGGrey(),nil); return c; }
    NSDictionary *a=_albums[(NSUInteger)p.row];
    NSString *sub=[NSString stringWithFormat:@"%@ · %@ · %lu tracks",a[SGCustomAlbumArtistName],SGCustomAlbumDateText(a),(unsigned long)[a[SGCustomAlbumTracks] count]];
    SGFillCell(c,a[SGCustomAlbumTitle],sub,nil,[a[SGCustomAlbumLocked] boolValue]?@"lock.fill":nil); c.selectionStyle=UITableViewCellSelectionStyleDefault; return c;
}
- (BOOL)tableView:(UITableView*)t canEditRowAtIndexPath:(NSIndexPath*)p { return p.section==1&&_albums.count>0; }
- (void)tableView:(UITableView*)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath*)p { if(s!=UITableViewCellEditingStyleDelete) return; SGCustomAlbumRemove(_albums[(NSUInteger)p.row]); [self reload]; }
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if(p.section==0){
        NSString *u=SGNowPlayingArtistURI(); if(!u.length) return;
        NSMutableDictionary *a=SGCustomAlbumNew(u,SGNowPlayingArtistName());
        NSDictionary *tr=SGNowPlayingTrack(); if(tr) a[SGCustomAlbumTracks]=@[tr];
        [self.navigationController pushViewController:[[SGCustomAlbumEditorController alloc] initWithNewAlbum:a] animated:YES];
    } else if(_albums.count){
        [self.navigationController pushViewController:[[SGCustomAlbumEditorController alloc] initWithAlbum:_albums[(NSUInteger)p.row]] animated:YES];
    }
}
@end

@implementation SGCustomAlbumEditorController { NSMutableDictionary *_album; NSDictionary *_orig; NSInteger _pickingRow; }
- (instancetype)initWithNewAlbum:(NSMutableDictionary*)a { if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){ self.title=@"New album"; _album=[a mutableCopy]; } return self; }
- (instancetype)initWithAlbum:(NSDictionary*)a { if((self=[super initWithStyle:UITableViewStyleInsetGrouped])){ self.title=@"Edit album"; _album=[a mutableCopy]; _orig=a; } return self; }
- (void)viewDidLoad { [super viewDidLoad]; self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Save" style:UIBarButtonItemStyleDone target:self action:@selector(save)]; }
- (void)viewDidLayoutSubviews { [super viewDidLayoutSubviews]; SGInsetForBars(self.tableView); }
- (NSArray*)tracks { return _album[SGCustomAlbumTracks]?:@[]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView*)t { return 4; }
- (NSInteger)tableView:(UITableView*)t numberOfRowsInSection:(NSInteger)s { switch(s){ case 0: return 4; case 1: return 1; case 2: return MAX((NSInteger)[self tracks].count,1); default: return 1; } }
- (UIView*)tableView:(UITableView*)t viewForHeaderInSection:(NSInteger)s { if(s==0) return SGSectionHeader(t,@"Details"); if(s==1) return SGSectionHeader(t,@"Add"); if(s==2) return SGSectionHeader(t,@"Tracks"); return SGSectionHeader(t,@"Visibility"); }
- (CGFloat)tableView:(UITableView*)t heightForHeaderInSection:(NSInteger)s { return SGSectionHeaderHeight; }
- (UITableViewCell*)tableView:(UITableView*)t cellForRowAtIndexPath:(NSIndexPath*)p {
    UITableViewCell *c=SGDequeueCell(t,@"customAlbumEdit");
    if(p.section==0){
        switch(p.row){
            case 0: SGFillCell(c,_album[SGCustomAlbumTitle],@"Title",nil,nil); break;
            case 1: SGFillCell(c,_album[SGCustomAlbumArtistName],@"Artist name",nil,nil); break;
            case 2: SGFillCell(c,SGCustomAlbumDateText(_album),@"Release date",nil,nil); break;
            default: { NSString *h=((NSString*)_album[SGCustomAlbumCoverPath]).length?@"Tap to change":@"Tap to choose"; SGFillCell(c,@"Cover art",h,nil,@"photo"); } break;
        }
        c.selectionStyle=UITableViewCellSelectionStyleDefault;
    } else if(p.section==1){ SGFillCell(c,@"Add track playing now",nil,nil,@"plus.circle"); c.selectionStyle=UITableViewCellSelectionStyleDefault; }
    else if(p.section==2){ NSArray *tr=[self tracks]; if(!tr.count){ SGFillCell(c,@"No tracks yet",nil,SGGrey(),nil); return c; } NSDictionary *r=tr[(NSUInteger)p.row]; NSString *local=r[SGCustomTrackLocalPath]; SGFillCell(c,r[SGCustomTrackTitle],local.length?[@"Local: " stringByAppendingString:local.lastPathComponent]:@"No local file (tap to pick)",nil,local.length?@"checkmark.circle.fill":@"plus.circle"); c.selectionStyle=UITableViewCellSelectionStyleDefault; }
    else { UISwitch *sw=[UISwitch new]; sw.on=[_album[SGCustomAlbumLocked] boolValue]; [sw addTarget:self action:@selector(lockChanged:) forControlEvents:UIControlEventValueChanged]; SGFillCell(c,@"Locked",@"Shows as an album on the artist page",nil,nil); c.accessoryView=sw; }
    return c;
}
- (void)lockChanged:(UISwitch*)sw { _album[SGCustomAlbumLocked]=@(sw.isOn); }
- (BOOL)tableView:(UITableView*)t canEditRowAtIndexPath:(NSIndexPath*)p { return p.section==2&&[self tracks].count>0; }
- (BOOL)tableView:(UITableView*)t canMoveRowAtIndexPath:(NSIndexPath*)p { return p.section==2&&[self tracks].count>1; }
- (UITableViewCellEditingStyle)tableView:(UITableView*)t editingStyleForRowAtIndexPath:(NSIndexPath*)p { return p.section==2?UITableViewCellEditingStyleDelete:UITableViewCellEditingStyleNone; }
- (void)tableView:(UITableView*)t commitEditingStyle:(UITableViewCellEditingStyle)s forRowAtIndexPath:(NSIndexPath*)p { if(s!=UITableViewCellEditingStyleDelete) return; NSMutableArray *a=[[self tracks] mutableCopy]; [a removeObjectAtIndex:(NSUInteger)p.row]; _album[SGCustomAlbumTracks]=a; [t reloadData]; }
- (void)tableView:(UITableView*)t moveRowAtIndexPath:(NSIndexPath*)f toIndexPath:(NSIndexPath*)to { NSMutableArray *a=[[self tracks] mutableCopy]; id it=a[(NSUInteger)f.row]; [a removeObjectAtIndex:(NSUInteger)f.row]; [a insertObject:it atIndex:(NSUInteger)to.row]; _album[SGCustomAlbumTracks]=a; }
- (void)textAlert:(NSString*)t initial:(NSString*)i onSave:(void(^)(NSString*))cb { UIAlertController *a=[UIAlertController alertControllerWithTitle:t message:nil preferredStyle:UIAlertControllerStyleAlert]; [a addTextFieldWithConfigurationHandler:^(UITextField*f){ f.text=i; f.clearButtonMode=UITextFieldViewModeWhileEditing; }]; [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]]; [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){ NSString *s=[a.textFields[0].text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; cb(s); }]]; [self presentViewController:a animated:YES completion:nil]; }
- (void)tableView:(UITableView*)t didSelectRowAtIndexPath:(NSIndexPath*)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if(p.section==0){
        if(p.row==0) [self textAlert:@"Album title" initial:_album[SGCustomAlbumTitle] onSave:^(NSString*x){ _album[SGCustomAlbumTitle]=x; [t reloadData]; }];
        else if(p.row==1) [self textAlert:@"Artist name" initial:_album[SGCustomAlbumArtistName] onSave:^(NSString*x){ _album[SGCustomAlbumArtistName]=x; [t reloadData]; }];
        else if(p.row==2) [self textAlert:@"Release date" initial:SGCustomAlbumDateText(_album) onSave:^(NSString*x){ _album[SGCustomAlbumReleaseDate]=x; _album[SGCustomAlbumYear]=@([x substringToIndex:MIN(4,x.length)].integerValue); [t reloadData]; }];
        else { PHPickerConfiguration *cfg=[PHPickerConfiguration new]; cfg.filter=PHPickerFilter.imagesFilter; cfg.selectionLimit=1; PHPickerViewController *pk=[[PHPickerViewController alloc] initWithConfiguration:cfg]; pk.delegate=(id<PHPickerViewControllerDelegate>)self; [self presentViewController:pk animated:YES completion:nil]; }
    } else if(p.section==1){ NSDictionary *tr=SGNowPlayingTrack(); if(tr){ NSMutableArray *a=[[self tracks] mutableCopy]; [a addObject:tr]; _album[SGCustomAlbumTracks]=a; [t reloadData]; } }
    else if(p.section==2&&p.row<(NSInteger)[self tracks].count){
        _pickingRow=p.row;
        UIDocumentPickerViewController *dp=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
        dp.delegate=(id<UIDocumentPickerDelegate>)self;
        [self presentViewController:dp animated:YES completion:nil];
    }
}
- (void)documentPicker:(UIDocumentPickerViewController*)dp didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls {
    NSURL *from=urls.firstObject; NSMutableArray *a=[[self tracks] mutableCopy];
    if(!from||_pickingRow>=(NSInteger)a.count) return;
    // A folder of its own per pick, so the file keeps its name and never replaces another.
    NSString *dir=[[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"customAlbumAudio"] stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    NSString *path=[dir stringByAppendingPathComponent:from.lastPathComponent];
    NSError *error=nil;
    if(![NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:&error]||![NSFileManager.defaultManager copyItemAtURL:from toURL:[NSURL fileURLWithPath:path] error:&error]){
        SGLog(@"custom albums: could not copy the audio file: %@",error); return;
    }
    NSMutableDictionary *track=[a[(NSUInteger)_pickingRow] mutableCopy]; track[SGCustomTrackLocalPath]=path; a[(NSUInteger)_pickingRow]=track;
    _album[SGCustomAlbumTracks]=a; [self.tableView reloadData];
}
- (void)picker:(PHPickerViewController*)pk didFinishPicking:(NSArray<PHPickerResult*>*)res {
    [pk dismissViewControllerAnimated:YES completion:nil]; if(!res.count) return;
    NSItemProvider *prov=res[0].itemProvider; if(![prov canLoadObjectOfClass:UIImage.class]) return;
    __weak SGCustomAlbumEditorController *weak=self;
    [prov loadObjectOfClass:UIImage.class completionHandler:^(id<NSItemProviderReading>o,NSError*e){
        if(![o isKindOfClass:UIImage.class]) return;
        dispatch_async(dispatch_get_main_queue(),^{
            SGCustomAlbumEditorController *s=weak; if(!s) return;
            NSData *d=UIImageJPEGRepresentation((UIImage*)o,0.9); if(!d) return;
            NSString *dir=[NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject stringByAppendingPathComponent:@"customAlbumCovers"];
            [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
            NSString *path=[dir stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingString:@".jpg"]];
            if([d writeToFile:path atomically:YES]){ s->_album[SGCustomAlbumCoverPath]=path; [s.tableView reloadData]; }
        });
    }];
}
- (void)save { NSString *t=[_album[SGCustomAlbumTitle] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; if(!t.length||![self tracks].count){ UIAlertController *w=[UIAlertController alertControllerWithTitle:@"Can't save yet" message:@"Add a title and at least one track." preferredStyle:UIAlertControllerStyleAlert]; [w addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:w animated:YES completion:nil]; return; } NSMutableDictionary *f=[_album mutableCopy]; f[SGCustomAlbumTitle]=t; if(_orig) SGCustomAlbumReplace(_orig,f); else SGCustomAlbumAdd(f); [self.navigationController popViewControllerAnimated:YES]; }
@end

UIViewController *SGCustomAlbumsPage(void) { return [SGCustomAlbumsPageController new]; }
NSString *SGCustomAlbumsSummary(void) { NSUInteger c=SGCustomAlbums().count; return c?[NSString stringWithFormat:@"%lu albums",(unsigned long)c]:@"Off"; }
UIViewController *SGCustomAlbumsSettingsPage(void) {
    SGModRow *r=SGPageRow(@"Custom albums", ^UIViewController*{ return SGCustomAlbumsPage(); });
    r.value=^NSString*{ return SGCustomAlbumsSummary(); };
    r.refreshOn=SGCustomAlbumsDidChangeNotification;
    return [[SGModPage alloc] initWithTitle:@"Custom Albums" intro:nil sections:@[SGNotedSection(@"Albums",@[SGWithSymbol(r,@"rectangle.stack.badge.plus")],@"Play an artist's song, then build one. Locked makes it show as an album on the artist page.")] footer:nil];
}
