#!/usr/bin/env bash
# Applies all the build fixes and the new workflow. Safe to run again.
# Run from anywhere: bash apply-fixes.sh [project folder]
set -euo pipefail
cd "${1:-.}"
[ -f tweak/Makefile ] || { echo "Run this in the project root (the folder with tweak/)."; exit 1; }
command -v git >/dev/null || { echo "git is required (on Windows use Git Bash)."; exit 1; }
tmp="$(mktemp)"; trap 'rm -f "$tmp"' EXIT
failed=0
opts="--ignore-space-change --ignore-whitespace --whitespace=nowarn"

step() {
  cat > "$tmp"
  if git apply $opts --reverse --check "$tmp" 2>/dev/null; then echo "[ok]      $1 (already applied)"
  elif git apply $opts --check "$tmp" 2>/dev/null; then git apply $opts "$tmp"; echo "[changed] $1"
  else echo "[FAILED]  $1 (file differs from what this fix expects; left untouched)"; failed=1; fi
}

step 'tweak/Sources/Shared/CustomAlbums/CustomAlbumDS.m' <<'PATCH_0'
--- a/tweak/Sources/Shared/CustomAlbums/CustomAlbumDS.m
+++ b/tweak/Sources/Shared/CustomAlbums/CustomAlbumDS.m
@@ -1,11 +1,11 @@
 #import "Core/SGCore.h"
-#import "Redesigned/Kit/SGRKit.h"
-#import "Redesigned/Artist/Artist.h"
+#import <objc/message.h>
+#import <objc/runtime.h>
 #import "CustomAlbums.h"
 #import "CustomAlbumDS.h"
 #import "CustomAlbumSort.h"
 
-static char kContextKey;
+static char kContextKey, kDelegateKey;
 static NSMutableDictionary<NSString *, NSString *> *gNameToURI;
 
 static NSString *trimmed(NSString *t){ NSString *c=[t stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]; return c.length?c:nil; }
@@ -14,7 +14,7 @@
     for (UIResponder *r = resp; r; r = r.nextResponder) {
         if (![r isKindOfClass:UIViewController.class]) continue;
         if (![r respondsToSelector:NSSelectorFromString(@"spt_pageURI")]) continue;
-        id uri = [(id)r performSelector:NSSelectorFromString(@"spt_pageURI")];
+        id uri = ((id(*)(id, SEL))objc_msgSend)(r, NSSelectorFromString(@"spt_pageURI"));
         NSString *s = [uri isKindOfClass:NSURL.class] ? [(NSURL*)uri absoluteString] : ([uri isKindOfClass:NSString.class] ? (NSString*)uri : nil);
         if ([s hasPrefix:@"spotify:artist:"]) return s;
     }
@@ -178,7 +178,8 @@
 
     NSMutableArray<NSNumber*> *years = [NSMutableArray array];
     for (NSInteger i = 0; i < n; i++) {
-        UICollectionViewCell *c = [origDS collectionView:list cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:sec]];
+        // Only cells already on screen: asking the data source for one outside its own layout pass can crash.
+        UICollectionViewCell *c = [list cellForItemAtIndexPath:[NSIndexPath indexPathForItem:i inSection:sec]];
         [years addObject:@(c ? yearFromOfficialCell(c) : 0)];
     }
 
@@ -201,6 +202,9 @@
     SGCustomAlbumDelegateProxy *d = [SGCustomAlbumDelegateProxy new];
     d.original = list.delegate; d.list = list; d.dataProxy = p;
     list.delegate = d;
+    // The list holds its delegate weakly, so the proxy has to be kept alive here.
+    objc_setAssociatedObject(list, &kDelegateKey, d, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
 
     objc_setAssociatedObject(list, &kContextKey, p, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
+    [list reloadData];
 }
PATCH_0

step 'tweak/Sources/Shared/CustomAlbums/CustomAlbumsSettings.m' <<'PATCH_1'
--- a/tweak/Sources/Shared/CustomAlbums/CustomAlbumsSettings.m
+++ b/tweak/Sources/Shared/CustomAlbums/CustomAlbumsSettings.m
@@ -7,6 +7,7 @@
 #import "CustomAlbums.h"
 #import "CustomAlbumsSettings.h"
 #import "CustomAlbumDS.h"
+#import "Shared/Player/PlayerState.h"
 
 static NSDictionary *SGNowPlayingTrack(void){
     NSDictionary *np=MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo; if(!np) return nil;
@@ -14,7 +15,7 @@
     return @{SGCustomTrackURI:@"",SGCustomTrackTitle:t,SGCustomTrackSubtitle:a,SGCustomTrackDuration:np[MPMediaItemPropertyPlaybackDuration]?:@0,SGCustomTrackIsEpisode:@NO};
 }
 static NSString *SGNowPlayingArtistName(void){ return MPNowPlayingInfoCenter.defaultCenter.nowPlayingInfo[MPMediaItemPropertyArtist]; }
-static NSString *SGNowPlayingArtistURI(void){ return SGCustomAlbumArtistURIForName(SGNowPlayingArtistName()); }
+static NSString *SGNowPlayingArtistURI(void){ return SGURIString(SGPlayerState().track.artistURI) ?: SGCustomAlbumArtistURIForName(SGNowPlayingArtistName()); }
 
 @interface SGCustomAlbumsPageController : SGPage
 @end
PATCH_1

step 'tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.h' <<'PATCH_2'
diff --git a/tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.h b/tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.h
deleted file mode 100644
--- a/tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.h
+++ /dev/null
@@ -1,9 +0,0 @@
-#import <UIKit/UIKit.h>
-@interface SGCustomAlbumProxy : NSObject
-- (instancetype)initWithAlbum:(NSDictionary *)album;
-@property (nonatomic, copy, readonly) NSString *title, *artistName, *releaseDate;
-@property (nonatomic, readonly) NSInteger year;
-@property (nonatomic, readonly) BOOL isCustomAlbum;
-- (UIImage *)artworkImage;
-- (NSURL *)artworkURL;
-@end
PATCH_2

step 'tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.m' <<'PATCH_3'
diff --git a/tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.m b/tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.m
deleted file mode 100644
--- a/tweak/Sources/Shared/CustomAlbums/SGCustomAlbumProxy.m
+++ /dev/null
@@ -1,12 +0,0 @@
-#import "SGCustomAlbumProxy.h"
-#import "CustomAlbums.h"
-@implementation SGCustomAlbumProxy { NSDictionary *_a; }
-- (instancetype)initWithAlbum:(NSDictionary *)a{ if((self=[super init])) _a=[a copy]; return self; }
-- (NSString *)title{ return _a[SGCustomAlbumTitle]?:@""; }
-- (NSString *)artistName{ return _a[SGCustomAlbumArtistName]?:@""; }
-- (NSString *)releaseDate{ return SGCustomAlbumDateText(_a); }
-- (NSInteger)year{ NSString *d=self.releaseDate; return d.length>=4?[d substringToIndex:4].integerValue:0; }
-- (BOOL)isCustomAlbum{ return YES; }
-- (UIImage *)artworkImage{ NSString *p=_a[SGCustomAlbumCoverPath]; return p.length?[UIImage imageWithContentsOfFile:p]:nil; }
-- (NSURL *)artworkURL{ NSString *p=_a[SGCustomAlbumCoverPath]; return p.length?[NSURL fileURLWithPath:p]:nil; }
-@end
PATCH_3

step 'tweak/Sources/App/ModSettings.x' <<'PATCH_4'
--- a/tweak/Sources/App/ModSettings.x
+++ b/tweak/Sources/App/ModSettings.x
@@ -19,6 +19,7 @@
 #import "Shared/ListeningStats/ListeningStats.h"
 #import "Shared/Podcasts/Podcasts.h"
 #import "Shared/CustomAlbums/CustomAlbumsSettings.h"
+#import "Shared/CustomAlbums/CustomAlbums.h"
 #import "App/About/About.h"
 #import "Pages.h"
 #import "Shared/AutoMix/AutoMix.h"
PATCH_4

step 'tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.h' <<'PATCH_5'
--- a/tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.h
+++ b/tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.h
@@ -17,4 +17,5 @@
 double SGShadowLocalPosition(void);
 double SGShadowLocalDuration(void);
 BOOL SGShadowIsPlaying(void);
+BOOL SGShadowIsActive(void);
 void SGShadowSnapshotNowPlaying(NSDictionary *info);
PATCH_5

step 'tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.m' <<'PATCH_6'
--- a/tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.m
+++ b/tweak/Sources/Shared/ShadowPlayback/ShadowPlayback.m
@@ -42,3 +42,4 @@
 double SGShadowLocalPosition(void){ return _local?CMTimeGetSeconds(_local.currentTime):0; }
 double SGShadowLocalDuration(void){ return _local&&_local.currentItem?CMTimeGetSeconds(_local.currentItem.duration):0; }
 BOOL SGShadowIsPlaying(void){ return _local && _local.rate>0; }
+BOOL SGShadowIsActive(void){ return _current!=nil; }
PATCH_6

step '.github/workflows/build-ipa.yml' <<'PATCH_7'
--- a/.github/workflows/build-ipa.yml
+++ b/.github/workflows/build-ipa.yml
@@ -1,10 +1,10 @@
-name: Build IPA from your own Spotify IPA
+name: Build Spotify Enhanced IPA
 
 on:
   workflow_dispatch:
     inputs:
       ipa_url:
-        description: "Direct link to a decrypted Spotify IPA (leave as is for the archive.org 9.1.78 build, or paste a link to your own version)"
+        description: "Direct link to a decrypted Spotify IPA"
         required: false
         default: "https://archive.org/download/com.spotify.client_9.1.78_und3fined_202609/com.spotify.client_9.1.78_und3fined.ipa"
         type: string
@@ -14,12 +14,23 @@
         type: choice
         options: [artifacts, filebin, both]
 
+permissions:
+  contents: read
+
+concurrency:
+  group: build-ipa-${{ github.ref }}
+  cancel-in-progress: true
+
 env:
   THEOS: ${{ github.workspace }}/theos
+  HOMEBREW_NO_AUTO_UPDATE: 1
+  HOMEBREW_NO_INSTALL_CLEANUP: 1
+  DEFAULT_IPA_URL: "https://archive.org/download/com.spotify.client_9.1.78_und3fined_202609/com.spotify.client_9.1.78_und3fined.ipa"
 
 jobs:
   build:
     runs-on: macos-latest
+    timeout-minutes: 30
     steps:
       - uses: actions/checkout@v5
       - uses: levibostian/action-hide-sensitive-inputs@v1
@@ -27,48 +38,66 @@
         with:
           xcode-version: latest-stable
 
-      - uses: actions/checkout@v5
+      - name: Work out cache keys
+        id: keys
+        env:
+          IPA_URL: ${{ inputs.ipa_url }}
+        run: |
+          set -euo pipefail
+          url="${IPA_URL:-$DEFAULT_IPA_URL}"
+          echo "ipa=$(printf '%s' "$url" | shasum -a 256 | cut -c1-16)" >> "$GITHUB_OUTPUT"
+          echo "theos=$(git ls-remote https://github.com/theos/theos HEAD | cut -f1)" >> "$GITHUB_OUTPUT"
+
+      - name: Cache Theos
+        id: theos
+        uses: actions/cache@v5
         with:
-          repository: theos/theos
           path: theos
-          submodules: recursive
+          key: theos-${{ runner.os }}-${{ steps.keys.outputs.theos }}
+
+      - name: Cache IPA
+        id: ipa
+        uses: actions/cache@v5
+        with:
+          path: ipa/spotify.ipa
+          key: ipa-${{ steps.keys.outputs.ipa }}
+
+      - name: Cache flag table
+        uses: actions/cache@v5
+        with:
+          path: tweak/Sources/Shared/Flags/SGFlagList.m
+          key: flags-${{ steps.keys.outputs.ipa }}-${{ hashFiles('scripts/extract-flags.py') }}
+
+      - name: Fetch Theos
+        if: steps.theos.outputs.cache-hit != 'true'
+        run: git clone --depth 1 --recurse-submodules --shallow-submodules https://github.com/theos/theos "$THEOS"
 
       - name: Install tools
         run: |
+          set -euo pipefail
           brew install make dpkg ldid
           python3 -m pip install --break-system-packages git+https://github.com/asdfzxcvbn/pyzule-rw.git
 
       - name: Download IPA
+        if: steps.ipa.outputs.cache-hit != 'true'
+        env:
+          IPA_URL: ${{ inputs.ipa_url }}
         run: |
-          set -e
+          set -euo pipefail
           mkdir -p ipa
-          URL="${{ inputs.ipa_url }}"
-          if [ -z "$URL" ]; then
-            URL="https://archive.org/download/com.spotify.client_9.1.78_und3fined_202609/com.spotify.client_9.1.78_und3fined.ipa"
-          fi
-          curl -fsSL --retry 3 "$URL" -o ipa/spotify.ipa
+          curl -fsSL --retry 3 "${IPA_URL:-$DEFAULT_IPA_URL}" -o ipa/spotify.ipa
           case "$(file --mime-type -b ipa/spotify.ipa)" in
             application/zip|application/x-ios-app) ;;
-            *) echo "::error::Not an IPA"; exit 1 ;;
+            *) echo "::error::Not an IPA"; rm ipa/spotify.ipa; exit 1 ;;
           esac
 
-      - name: Build (verbose)
-        run: |
-          set -x
-          make release
-        shell: bash
-
-      - name: Rename output to "Spotify Enhanced.ipa"
+      - name: Build
         run: |
           set -euo pipefail
+          make release IPA=ipa/spotify.ipa
           built=$(find out -maxdepth 1 -type f -name '*.ipa' | head -1)
-          if [ -z "$built" ]; then
-            echo "::error::No IPA produced in out/"
-            ls -la out/ || true
-            exit 1
-          fi
+          [ -n "$built" ] || { echo "::error::No IPA produced in out/"; exit 1; }
           mv "$built" "out/Spotify Enhanced.ipa"
-          ls -la "out/Spotify Enhanced.ipa"
 
       - uses: actions/upload-artifact@v5
         if: inputs.upload_method != 'filebin'
@@ -76,17 +105,13 @@
           name: Spotify Enhanced
           path: "out/Spotify Enhanced.ipa"
           if-no-files-found: error
+          compression-level: 0
 
       - name: Upload to filebin.net
         if: inputs.upload_method != 'artifacts'
         run: |
           set -euo pipefail
-          BIN="spotifyglass-${{ github.run_id }}"
-          FILE="out/Spotify Enhanced.ipa"
-          URL_NAME="Spotify%20Enhanced.ipa"
-          echo "### filebin.net download" >> "$GITHUB_STEP_SUMMARY"
+          url="https://filebin.net/spotifyglass-${{ github.run_id }}/Spotify%20Enhanced.ipa"
           curl -fsS -X POST -H "Content-Type: application/octet-stream" \
-            --data-binary "@${FILE}" \
-            "https://filebin.net/${BIN}/${URL_NAME}" >/dev/null
-          echo "- https://filebin.net/${BIN}/${URL_NAME}" >> "$GITHUB_STEP_SUMMARY"
-          echo "- _filebin deletes bins after a few days of inactivity, download promptly._" >> "$GITHUB_STEP_SUMMARY"
+            --data-binary "@out/Spotify Enhanced.ipa" "$url" >/dev/null
+          echo "### Download: $url" >> "$GITHUB_STEP_SUMMARY"
PATCH_7

if [ -f scripts/check-layers.sh ]; then
  if bash scripts/check-layers.sh tweak/Sources; then echo "Layer check passed."; else failed=1; fi
fi
[ "$failed" = 0 ] && echo "Done. Commit and push, then run the workflow." || { echo "Some steps failed, see above."; exit 1; }
