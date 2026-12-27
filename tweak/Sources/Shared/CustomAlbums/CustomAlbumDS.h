#import <UIKit/UIKit.h>

// Installs the custom-album data-source proxy on the artist page's album collection view.
void SGCustomAlbumInstallForPage(UIView *page, NSString *artistURI);

// Walks the page's header for the artist title. Same pattern as AlbumHeader.x.
NSString *SGCustomAlbumArtistNameFromPage(UIView *page);
