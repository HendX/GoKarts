#!/bin/bash
# Assemble a local preview from a matching Mac asset bundle and the
# release binary. Leave the consumer application and its roster intact.
set -eu
cd "$(dirname "$0")/../.."
python3 -B Tools/Validation/research.py --check
stage=$(mktemp -d .build/indoor-preview.XXXXXXXX)
app="$stage/Emu Karts - Indoor Preview.app"
ditto 'dist/Emu Karts.app' "$app"
cp .build/release/Apex "$app/Contents/MacOS/Apex"
cp Tools/Info.plist "$app/Contents/Info.plist"
plutil -insert EmuInternalCircuitReview -bool YES "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto -c -k --sequesterRsrc --keepParent "$app" "$stage/preview.zip"
unzip -tq "$stage/preview.zip"
mv "$stage/preview.zip" 'dist/Emu Karts - Indoor Preview.zip'
echo "$app"
