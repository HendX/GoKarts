#!/bin/bash
# Authoring step on macOS. Reuse a release build with testable Apex objects.
set -eu
cd "$(dirname "$0")/../../.."
out=${1:-.build/Windows-Check/Scene}
scratch=${EMU_SCENE_BUILD:-.build/scene-author}
cache="$PWD/.build/cache"
export CLANG_MODULE_CACHE_PATH="$cache"
mkdir -p "$out" "$cache" .build/scene-tools
if [[ -z ${EMU_SCENE_BUILD:-} ]]; then
    swift build --build-system native -c release --product Apex -Xswiftc -enable-testing --scratch-path "$scratch" --cache-path "$cache" --disable-sandbox
fi
bin="$scratch/release"
printf 'module Optics { umbrella header "%s/Sources/Optics/include/Optics.h" export * }\n' "$PWD" > .build/scene-tools/module.modulemap
swiftc -O -DAUTHOR_PACK Tools/Windows/Routes.swift -Xfrontend -disable-sandbox -Xcc -fmodule-map-file=.build/scene-tools/module.modulemap -lc++ \
    -I "$bin/Modules" -module-cache-path "$cache" -parse-as-library Tools/Validation/ParityReview.swift Tools/Windows/Scene/{Export,Interface,Wardrobe,PaintCatalogue}.swift \
    @"$bin/Apex.product/Objects.LinkFileList" -o .build/scene-tools/export
.build/scene-tools/export "$out/track.ek3" garage
.build/scene-tools/export "$out/track.ek3"
python3 Tools/Windows/Scene/shaders.py "$out"
if [[ ${EMU_SKIP_WORLDS:-0} != 1 ]]; then
    .build/scene-tools/export "$out/track.ek3" worlds
fi
