#!/usr/bin/env bash
# fix-build.sh — repairs the CustomAlbums compile errors and rebuilds.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
ALBUMS="$ROOT/tweak/Sources/Shared/CustomAlbums"
SETTINGS="$ALBUMS/CustomAlbumsSettings.m"
DS="$ALBUMS/CustomAlbumDS.m"

[ -d "$ALBUMS" ] || { echo "error: $ALBUMS not found — run from the repo root"; exit 1; }
[ -f "$SETTINGS" ] || { echo "error: $SETTINGS not found"; exit 1; }
[ -f "$DS" ] || { echo "error: $DS not found"; exit 1; }

cp "$SETTINGS" "$SETTINGS.bak"
cp "$DS" "$DS.bak"
echo "==> backups written: *.bak"

python3 - "$SETTINGS" "$DS" <<'PY'
import re, sys

settings_path, ds_path = sys.argv[1], sys.argv[2]

# ---------- CustomAlbumDS.m ----------
ds = open(ds_path, encoding='utf-8').read()

# 1. Remove the bare duplicate @interface (the one without <PHPickerViewControllerDelegate>),
#    keeping the one with the delegate protocol.
iface_with_delegate = re.search(
    r'@interface\s+SGCustomAlbumEditorController\s*:\s*SGPage\s*<PHPickerViewControllerDelegate>.*?@end',
    ds, re.S)
bare_iface = re.search(
    r'@interface\s+SGCustomAlbumEditorController\s*:\s*SGPage\s*\n.*?@end',
    ds, re.S)
if bare_iface and iface_with_delegate and bare_iface.group(0) != iface_with_delegate.group(0):
    ds = ds.replace(bare_iface.group(0), '')
    print("ds: removed duplicate bare @interface SGCustomAlbumEditorController")

# 2. Collapse duplicate @implementation blocks (keep the first, drop later ones' header lines).
impls = list(re.finditer(r'@implementation\s+SGCustomAlbumEditorController\b.*?@end', ds, re.S))
if len(impls) > 1:
    for m in reversed(impls[1:]):
        ds = ds[:m.start()] + ds[m.end():]
    print(f"ds: removed {len(impls)-1} duplicate @implementation block(s)")

open(ds_path, 'w', encoding='utf-8').write(ds)

# ---------- CustomAlbumsSettings.m ----------
s = open(settings_path, encoding='utf-8').read()

# 3. Forward-declare the editor class if it's used but not declared here.
if 'SGCustomAlbumEditorController' in s and not re.search(
        r'@interface\s+SGCustomAlbumEditorController\b', s):
    marker = re.search(r'#import\s+[^\n]+\n', s)
    decl = (
        "\n@interface SGCustomAlbumEditorController : SGPage\n"
        "- (instancetype)initWithNewAlbum:(NSMutableDictionary *)album;\n"
        "- (instancetype)initWithAlbum:(NSDictionary *)album;\n"
        "@end\n\n"
    )
    if marker:
        s = s[:marker.end()] + decl + s[marker.end():]
        print("settings: inserted forward declaration of SGCustomAlbumEditorController")

# 4. Fix `_album[...].length` on id  →  cast to NSString first.
s = re.sub(
    r'_album\[SGCustomAlbumCoverPath\]\.length',
    '((NSString *)_album[SGCustomAlbumCoverPath]).length',
    s)
print("settings: cast SGCustomAlbumCoverPath subscript to NSString")

# 5. Fix dereferencing `weak->_album` inside a block.
#    Replace `if (path) { weak->_album[...] = path; [weak.tableView reloadData]; }`
#    with a strong local assignment first.
pattern = re.compile(
    r'if\s*\(\s*path\s*\)\s*\{\s*weak->_album\[SGCustomAlbumCoverPath\]\s*=\s*path;\s*'
    r'\[weak\.tableView\s+reloadData\];\s*\}', re.S)
replacement = (
    'if (path) {\n'
    '            SGCustomAlbumEditorController *strong = weak;\n'
    '            if (!strong) return;\n'
    '            strong->_album[SGCustomAlbumCoverPath] = path;\n'
    '            [strong.tableView reloadData];\n'
    '        }'
)
s, n = pattern.subn(replacement, s)
if n:
    print(f"settings: fixed {n} weak->_album dereference(s)")

# Generic fallback for any remaining `weak->_...` inside blocks:
s = re.sub(r'\bweak->_', '((SGCustomAlbumEditorController *)weak)->_', s)
if 'weak->_' not in s:
    pass

open(settings_path, 'w', encoding='utf-8').write(s)
PY

echo "==> patches applied; rebuilding"
make release
