#!/bin/bash
# Assemble cross-check outputs for local validation. Only simulator builds
# are installable. Device builds need an Xcode team and provisioning.
set -eu
cd "$(dirname "$0")/.."
sdk=${1:-iphonesimulator}
case "$sdk" in
    iphoneos) platform=iPhoneOS; label="Unsigned device";;
    iphonesimulator) platform=iPhoneSimulator; label="Simulator";;
    *) exit 2;;
esac
d="$PWD/.build/mobile-$sdk"
stage=$(mktemp -d "$d/stage.XXXXXXXX")
app="$stage/Emu Karts.app"
mkdir -p "$app" dist
cp "$d/Apex" "$d/default.metallib" Sources/Apex/Surfaces.rgba Sources/Apex/HireKart.mesh "$app/"
cp -R Sources/Apex/Terrain Sources/Apex/Paddock "$app/"
cp Sources/Apex/Brand/Murals.png "$app/"
cp Mobile/PrivacyInfo.xcprivacy "$app/"
cp Tools/Adelaide-Track-Notice.txt Tools/Port-Elliot-Site-Notice.txt map.osm "$app/"
xcrun actool Mobile/Assets.xcassets --compile "$app" --platform "$sdk" --minimum-deployment-target 17.0 --app-icon AppIcon --target-device iphone --target-device ipad --output-partial-info-plist "$stage/assets.plist" >"$stage/actool.log"
version=$(python3 - "$app" "$stage/assets.plist" "$platform" <<'PY'
import sys,plistlib,pathlib
app=pathlib.Path(sys.argv[1])
with open('Mobile/Info.plist','rb') as f: info=plistlib.load(f)
with open(sys.argv[2],'rb') as f: info.update(plistlib.load(f))
info.update(CFBundleIdentifier='local.apex.kartlab',CFBundleName='Emu Karts',CFBundleExecutable='Apex',
            CFBundleSupportedPlatforms=[sys.argv[3]],MinimumOSVersion='17.0',UIDeviceFamily=[1,2],
            CFBundleInfoDictionaryVersion='6.0',CFBundleDevelopmentRegion='en')
(app/'Info.plist').write_bytes(plistlib.dumps(info))
for item in ['Assets.car','Apex','default.metallib','Surfaces.rgba','HireKart.mesh','Terrain/PortHeight.json','Paddock/BarrierTyre.mesh']:
    assert (app/item).stat().st_size>0,item
print(info['CFBundleShortVersionString'])
PY
)
if [[ $sdk == iphonesimulator ]]; then
    codesign --force --sign - "$app"
    codesign --verify --strict "$app"
fi
zip="$PWD/dist/Emu Karts $version - $label.zip"
ditto -c -k --keepParent "$app" "$zip"
unzip -tq "$zip"
echo "$app"
