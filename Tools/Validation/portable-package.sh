#!/bin/bash
# Build the existing headless regression executable with SwiftPM. Supply
# --swift-sdk <installed-id> for a cross-build. Never run target code here.
set -eu
cd "$(dirname "$0")/../.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
root="$PWD/.build/portable-package"
src="$root/Sources/RacingCore"
mkdir -p "$src" "$CLANG_MODULE_CACHE_PATH"
# Stage only current inputs, including deletions, without touching source files.
rsync -a --delete --include='*.swift' --exclude='*' Sources/RacingCore/ "$src/"
cp Sources/Apex/{ControllerInput,IndexedMesh}.swift "$src/"
cp Tools/Windows/{Routes,Journeys,Spatial,Weekend,Overlay,Xbox,VenueProof,Playable,Smoke}.swift "$src/"
python3 Tools/Windows/shared.py "$src"
cat > "$root/Package.swift" <<'MANIFEST'
// swift-tools-version: 5.10
import PackageDescription
let package = Package(name:"Apex", platforms:[.macOS(.v14)],
    products:[.executable(name:"RaceCheck",targets:["RacingCore"])],
    targets:[.executableTarget(name:"RacingCore",swiftSettings:[.define("PORTABLE_VECTORS"), .define("BAKED_SCENE")])])
MANIFEST
swift build --build-system native --package-path "$root" --disable-sandbox --cache-path "$PWD/.build/cache" -c release --product RaceCheck "$@"
