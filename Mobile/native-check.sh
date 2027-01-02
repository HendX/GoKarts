#!/bin/bash
# Exercise the real Xcode build phases without signing or launching a simulator.
set -eu
cd "$(dirname "$0")/.."
sdk=${1:-iphonesimulator}
case "$sdk" in
    macosx) scheme=KartMac; destination='platform=macOS,arch=arm64';;
    iphoneos) scheme=KartMobile; destination='generic/platform=iOS';;
    iphonesimulator) scheme=KartMobile; destination='generic/platform=iOS Simulator';;
    appletvos) scheme=KartTV; destination='generic/platform=tvOS';;
    appletvsimulator) scheme=KartTV; destination='generic/platform=tvOS Simulator';;
    *) echo "Unknown Apple SDK: $sdk" >&2; exit 2;;
esac
derived="$PWD/.build/native-$sdk"
mkdir -p "$derived/MetalCache"
flags=()
# The default Xcode metal launcher may not see an installed mobile asset.
# Register the SDK-resolved toolchain for this process only. Its mount and
# version change on updates, so never save either in the project.
metal=$(xcrun --sdk macosx --find metal)
"$metal" --version >/dev/null
tc=${metal%/usr/bin/metal}
if [[ "$tc" != */XcodeDefault.xctoolchain ]]; then
    export EXTERNAL_TOOLCHAINS_DIR="$(dirname "$tc")"
    flags+=(-toolchain "$(plutil -extract Identifier raw "$tc/ToolchainInfo.plist")")
fi
if [[ ${EMU_RESTRICTED_HOST:-0} == 1 ]]; then
    # For trusted local Swift macros when nested sandbox creation is denied.
    flags+=('OTHER_SWIFT_FLAGS=$(inherited) -Xfrontend -disable-sandbox')
fi
xcodebuild -project KartMobile.xcodeproj -scheme "$scheme" -configuration Release \
    -destination "$destination" -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO \
    ARCHS=arm64 "MTL_COMPILER_FLAGS=\$(inherited) -fmodules-cache-path=\"$derived/MetalCache\"" \
    ${flags[@]+"${flags[@]}"} build

product="$derived/Build/Products/Release-$sdk/Emu Karts.app"
if [[ "$sdk" == macosx ]]; then
    product="$derived/Build/Products/Release/Emu Karts.app/Contents/Resources"
fi
for asset in default.metallib HireKart.mesh Surfaces.rgba; do
    [[ -s "$product/$asset" ]] || { echo "Missing $sdk resource: $asset" >&2; exit 1; }
done
echo "$scheme $sdk arm64 unsigned build and renderer resources verified"
