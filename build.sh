#!/bin/zsh
set -eu
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
mkdir -p "$CLANG_MODULE_CACHE_PATH"
runSwift() {
    swift "$1" --build-system native --disable-sandbox --cache-path "$PWD/.build/cache" "${@:2}"
}
python3 -B Tools/Validation/research.py --check
python3 Tools/BakeHireKart.py
if [[ ${1:-} == test ]]; then
    runSwift test
    exit
fi
xcrun -sdk macosx metal -fmodules-cache-path="$CLANG_MODULE_CACHE_PATH" -mmacosx-version-min=14.0 Sources/Apex/Shaders/Scene.metal -o .build/Scene.metallib
runSwift build -c release --arch arm64
app="dist/Emu Karts.app"
if [[ ${1:-} == playtest ]]; then
    mkdir -p dist
    target="$app"
    stage=$(mktemp -d .build/mac-test.XXXXXXXX)
    app="$stage/Emu Karts.app"
fi
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources"
cp .build/release/Apex "$app/Contents/MacOS/"
version=$(python3 -B Tools/Validation/apple_version.py)
base=$(python3 -B Tools/Validation/apple_version.py --build KartMac)
cp Tools/Info.plist "$app/Contents/"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$base" "$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string local.apex.kartlab "$app/Contents/Info.plist"
if [[ ${1:-} == playtest ]]; then
    # Increment local tests without changing distribution metadata.
    plist="$app/Contents/Info.plist"
    previous=$(plutil -extract CFBundleVersion raw "$target/Contents/Info.plist" 2>/dev/null || echo 0)
    number=$(( (previous > base ? previous : base) + 1 ))
    plutil -replace CFBundleVersion -string "$number" "$plist"
    plutil -insert EmuInternalCircuitReview -bool YES "$plist"
fi
rm -f "$resources/OnlinePeer.js"
cp Sources/Apex/Shaders/Lighting.h Sources/Apex/Shaders/Scene.metal Sources/Apex/Baked/Surfaces.rgba Sources/Apex/Baked/HireKart.mesh "$resources/"
cp -R Sources/Apex/Brand "$resources/"
cp Tools/PrivacyInfo.xcprivacy "$resources/"
cp Tools/Adelaide-Track-Notice.txt Tools/Port-Elliot-Site-Notice.txt "$resources/"
cp map.osm "$resources/Port-Elliot.osm"
mkdir -p "$resources/Terrain" "$resources/Paddock"
cp Sources/Apex/Paddock/*.mesh "$resources/Paddock/"
cp Sources/Apex/Terrain/* "$resources/Terrain/"
cp .build/Scene.metallib "$resources/Scene.metallib"
swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" Tools/Icon.swift "$resources/Apex.icns"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ ${1:-} == playtest ]]; then
    # Only replace the last working test after all build and signing checks.
    if [[ -e "$target" ]]; then mv "$target" "$stage/previous"; fi
    if ! mv "$app" "$target"; then
        if [[ -d "$stage/previous" ]]; then mv "$stage/previous" "$target"; fi
        exit 1
    fi
    rm -rf "$stage/previous"
    rmdir "$stage"
    app="$target"
    echo "Version $version ($number)"
fi
echo "Built $app"
if [[ ${1:-} == preview ]]; then
    .build/release/Apex --preview
    .build/release/Apex --preview-timing
    cp .build/demo-90.png dist/Timing-HUD.png
    cp .build/demo-91.png dist/Clean-Laps.png
    cp .build/demo-63.png dist/Dashboard.png
    cp .build/demo-77.png dist/Track-Selection.png
    cp .build/demo-79.png dist/Race-Results.png
    cp .build/demo-78.png dist/Garage.png
    cp .build/demo-69.png dist/Circuit-View.png
    cp .build/demo-70.png dist/Drift-Study.png
    cp .build/demo-72.png dist/P1-Cockpit.png
    cp .build/demo-73.png dist/Assists.png
    cp .build/demo-74.png dist/Stratford-Selection.png
    cp .build/demo-75.png dist/Wandsworth-Cockpit.png
    cp .build/demo-76.png dist/Warrington-Upper-Deck.png
    cp .build/demo-71.png dist/Drift-Garage.png
    cp .build/demo-7.png dist/Body-position.png
    cp .build/demo-5.png dist/Braking.png
    cp .build/demo-9.png dist/P1-Hindmarsh.png
    cp .build/demo-10.png dist/P1-Grid.png
    cp .build/demo-12.png dist/P1-Lines.png
    cp .build/demo-13.png dist/P1-Experiment.png
    cp .build/demo-14.png dist/P1-Entry.png
    cp .build/demo-18.png dist/Time-Trial.png
    cp .build/demo-19.png dist/Driver.png
    cp .build/demo-22.png dist/Lean.png
    cp .build/demo-27.png dist/Lean-Timing.png
    cp .build/demo-28.png dist/Lean-Release.png
    cp .build/demo-29.png dist/Corner-Practice.png
    cp .build/demo-31.png dist/Corner-Review.png
    cp .build/demo-32.png dist/Corner-Contact.png
    cp .build/demo-36.png dist/Formula-Lab.png
    cp .build/demo-37.png dist/Formula-Cockpit.png
    cp .build/demo-38.png dist/Formula-Review.png
    cp .build/demo-40.png dist/Xbox.png
    cp .build/demo-41.png dist/Training-Plan.png
    cp .build/demo-42.png dist/Energy.png
    cp .build/demo-39.png dist/Result.png
    cp .build/demo-44.png dist/Options.png
    cp .build/demo-45.png dist/Driving.png
    cp .build/demo-53.png dist/Setup.png
    cp .build/demo-54.png dist/Setup-Test.png
    cp .build/demo-55.png dist/Grip.png
    cp .build/demo-56.png dist/Pooraka-Drive.png
    cp .build/demo-57.png dist/Port-Elliot-Drive.png
    cp .build/demo-58.png dist/Robinson-Park-Drive.png
    cp .build/demo-59.png dist/Bend-RT8.png
    cp .build/demo-60.png dist/Bend-GP.png
    cp .build/demo-61.png dist/Monarto-Grid.png
    cp .build/demo-62.png dist/Monarto-A.png
    cp .build/demo-52.png dist/Keyboard-Braking.png
fi
if [[ ${1:-} == replay ]]; then
    .build/release/Apex --replay
fi
