#!/bin/bash
# Fallback SDK link check without a signing identity or simulator service.
# Does not compile asset catalogs or prepare a distribution archive.
set -eu
cd "$(dirname "$0")/.."
sdk=${1:-iphoneos}
os=ios
case $sdk in
    iphoneos) suffix=;;
    iphonesimulator) suffix=-simulator;;
    appletvos) os=tvos; suffix=;;
    appletvsimulator) os=tvos; suffix=-simulator;;
    *) exit 2;;
esac
d="$PWD/.build/mobile-$sdk"
mkdir -p "$d"
root=$(xcrun --sdk "$sdk" --show-sdk-path)
export SDKROOT="$root"
target=arm64-apple-${os}17.0$suffix
flags=(-Xfrontend -disable-sandbox -sdk "$root" -target "$target" -module-cache-path "$PWD/.build/cache" -package-name Apex -whole-module-optimization)
"$(xcrun -sdk macosx -f metal)" -target "air64-apple-${os}17.0$suffix" -fmodules-cache-path="$PWD/.build/cache" Sources/Apex/Scene.metal -o "$d/default.metallib"
xcrun clang++ -std=c++17 -O2 -isysroot "$root" -target "$target" -I Sources/Optics/include -c Sources/Optics/Optics.cpp -o "$d/Optics.o"
swiftc "${flags[@]}" -O -module-name RacingCore -emit-module -emit-module-path "$d/RacingCore.swiftmodule" -emit-object Sources/RacingCore/*.swift -o "$d/RacingCore.o"
files=()
for file in $(cat Mobile/shared.txt); do files+=("Sources/Apex/$file.swift"); done
swiftc "${flags[@]}" -O -module-name Apex -I "$d" -I Sources/Optics/include "${files[@]}" Mobile/*.swift "$d/RacingCore.o" "$d/Optics.o" -lc++ -o "$d/Apex"
xcrun vtool -show-build "$d/Apex"
