#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
spec=.build/mobile.yml
cat Mobile/project.yml >"$spec"
for file in $(cat Mobile/shared.txt); do
    echo "      - path: Sources/Apex/$file.swift" >>"$spec"
done
xcodegen generate --spec "$spec" --project . --project-root .
# Use the same complete source and resource manifest. Separate projects let
# both static libraries keep the RacingCore module name.
swift -module-cache-path .build/cache Tools/TVAssets.swift
sed -e 's/KartMobile/KartTV/g' -e 's/iOS/tvOS/g' \
    -e 's/TARGETED_DEVICE_FAMILY: "1,2"/TARGETED_DEVICE_FAMILY: "3"/' \
    -e 's@Mobile/Info.plist@Mobile/TVInfo.plist@' \
    -e 's/APPICON_NAME: AppIcon/APPICON_NAME: Console/' "$spec" >.build/tv.yml
echo '      - path: .build/TVAssets.xcassets' >>.build/tv.yml
xcodegen generate --spec .build/tv.yml --project . --project-root .
