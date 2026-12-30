#!/bin/bash
# Local release rehearsal. No credentials, uploads or changes to store records.
set -euo pipefail
cd "$(dirname "$0")/../.."
version=$(plutil -extract CFBundleShortVersionString raw Tools/Info.plist)
python3 -B Tools/Validation/research.py --check
python3 -B Tools/Validation/registry.py
python3 -B -m unittest discover -s Tools/Validation -p test_research.py
zsh build.sh
ditto -c -k --sequesterRsrc --keepParent 'dist/Emu Karts.app' "dist/Emu Karts $version.zip"
for sdk in iphoneos iphonesimulator; do
    bash Mobile/cross-check.sh "$sdk"
    bash Mobile/stage.sh "$sdk"
done
swift test -c release
python3 Tools/Validation/release.py
bash Tools/Validation/run.sh RunoffReview
bash Tools/Validation/run.sh MenuReview .build/consumer --shipping --consumer small tv
