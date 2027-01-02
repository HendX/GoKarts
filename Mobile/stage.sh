#!/bin/bash
# Assemble cross-check outputs for local validation. Only simulator builds
# are installable. Device builds need an Xcode team and provisioning.
set -eu
cd "$(dirname "$0")/.."
sdk=${1:-iphonesimulator}
plist=Mobile/Configuration/Info.plist
assets=(Mobile/Resources/Assets.xcassets)
icon=(--app-icon AppIcon --target-device iphone --target-device ipad)
case "$sdk" in
    iphoneos) platform=iPhoneOS; label="Unsigned device";;
    iphonesimulator) platform=iPhoneSimulator; label="Simulator";;
    appletvos|appletvsimulator)
        platform=AppleTVOS; label="TV unsigned device"
        if [[ $sdk == appletvsimulator ]]; then platform=AppleTVSimulator; label="TV simulator"; fi
        plist=Mobile/Configuration/TVInfo.plist
        swift -module-cache-path .build/cache Tools/TVAssets.swift
        assets+=(Mobile/Resources/TVAssets.xcassets)
        icon=(--app-icon Console --target-device tv);;
    *) exit 2;;
esac
case ${2:-} in
    "") ;;
    --indoor-preview) label="Indoor Preview - $label";;
    *) echo "Unknown staging option" >&2; exit 2;;
esac
d="$PWD/.build/mobile-$sdk"
stage=$(mktemp -d "$d/stage.XXXXXXXX")
app="$stage/Emu Karts.app"
mkdir -p "$app" dist
cp "$d/Apex" "$d/default.metallib" Sources/Apex/Baked/Surfaces.rgba Sources/Apex/Baked/HireKart.mesh "$app/"
cp -R Sources/Apex/Terrain Sources/Apex/Paddock "$app/"
cp Sources/Apex/Brand/Murals.png "$app/"
cp Mobile/Resources/PrivacyInfo.xcprivacy "$app/"
cp Tools/Adelaide-Track-Notice.txt Tools/Port-Elliot-Site-Notice.txt map.osm "$app/"
xcrun actool "${assets[@]}" --compile "$app" --platform "$sdk" --minimum-deployment-target 17.0 "${icon[@]}" --output-partial-info-plist "$stage/assets.plist" >"$stage/actool.log"
version=$(python3 -B - "$app" "$stage/assets.plist" "$platform" "$plist" "${2:-}" <<'PY'
import sys,plistlib,pathlib
sys.path.insert(0, 'Tools/Validation')
from apple_version import read_project, versions
version, builds = versions(read_project())
tv = sys.argv[3].startswith('AppleTV')
app=pathlib.Path(sys.argv[1])
with open(sys.argv[4],'rb') as f: info=plistlib.load(f)
with open(sys.argv[2],'rb') as f: info.update(plistlib.load(f))
info.update(CFBundleShortVersionString=version, CFBundleVersion=builds['KartTV' if tv else 'KartMobile'],
            CFBundleIdentifier='local.apex.kartlab',CFBundleName='Emu Karts',CFBundleExecutable='Apex',
            CFBundleSupportedPlatforms=[sys.argv[3]],MinimumOSVersion='17.0',UIDeviceFamily=[3] if tv else [1,2],
            CFBundleInfoDictionaryVersion='6.0',CFBundleDevelopmentRegion='en')
if sys.argv[5]=='--indoor-preview':
    info.update(CFBundleIdentifier='local.apex.kartlab.indoorpreview',CFBundleDisplayName='Emu Karts Indoor Preview',
                CFBundleName='Indoor Preview',EmuInternalCircuitReview=True)
else:
    assert 'EmuInternalCircuitReview' not in info
(app/'Info.plist').write_bytes(plistlib.dumps(info))
for item in ['Assets.car','Apex','default.metallib','Surfaces.rgba','Murals.png','HireKart.mesh','Terrain/PortHeight.json','Paddock/BarrierTyre.mesh']:
    assert (app/item).stat().st_size>0,item
print(info['CFBundleShortVersionString'])
PY
)
if [[ $sdk == *simulator ]]; then
    codesign --force --sign - "$app"
    codesign --verify --strict "$app"
fi
zip="$PWD/dist/Emu Karts $version - $label.zip"
ditto -c -k --keepParent "$app" "$zip"
unzip -tq "$zip"
echo "$app"
