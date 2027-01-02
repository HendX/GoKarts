#!/bin/bash
# Run after swift test -c release. Keep the authoring binary separate from
# the internal review host and omit all existing venue data and references.
set -eu
cd "$(dirname "$0")/../.."
out="${1:?Choose a fresh directory for the local Mac kit}"
mkdir "$out"
mkdir -p "$out/Tracks/Examples"
cp Tracks/{dock-12.json,track.schema.json,authoring.json,AUTHORING.md} "$out/Tracks/"
cp Tracks/Examples/*.json "$out/Tracks/Examples/"
cp Tracks/SDK.md "$out/README.md"
cp Tools/Validation/verify_authoring_sdk.sh "$out/verify.sh"
# Recompile the presentation module with a relocatable Bundle.module.
# SwiftPM embeds a checkout-specific fallback in its generated accessor.
work=$(mktemp -d .build/kit.XXXXXXXX)
# A simultaneous playtest rebuild replaces the testable RacingCore module.
# Pin one consistent set of objects for the entire two-stage build.
release=${EMU_TEST_OBJECTS:-.build/release}
cp -R "$release"/{Modules,RacingCore.build,Optics.build} "$work/"
flags=(-O -parse-as-library -module-cache-path .build/cache -I "$work" -I "$work/Modules"
       -Xcc -fmodule-map-file="$work/Optics.build/module.modulemap")
swiftc "${flags[@]}" -whole-module-optimization -enable-testing -package-name racing -module-name Apex \
    -Xfrontend -entry-point-function-name -Xfrontend Apex_main -emit-module -emit-module-path "$work/Apex.swiftmodule" \
    -emit-object Sources/Apex/*.swift Tools/Validation/AuthoringResources.swift -o "$work/Apex.o"
swiftc "${flags[@]}" -D AUTHORING_KIT Tools/Validation/{TrackStudio,TrackKit,FilletEditor,VenueManifest}.swift \
    "$work/Apex.o" "$work"/{RacingCore,Optics}.build/*.o -lc++ -Xlinker -dead_strip -o "$out/TrackStudio"
assets=.build/release/Apex_Apex.bundle
mkdir -p "$out/Resources.bundle/Brand"
cp "$assets"/{Surfaces.rgba,HireKart.mesh} "$out/Resources.bundle/"
cp "$assets/Brand/Murals.png" "$out/Resources.bundle/Brand/"
cp -R "$assets/Paddock" "$out/Resources.bundle/"
strip -S "$out/TrackStudio"
if strings "$out/TrackStudio" | grep -Fq "$PWD/"; then echo "Embedded build path" >&2; exit 1; fi
codesign --force --sign - "$out/TrackStudio"
codesign --verify --strict "$out/TrackStudio"
"$out/TrackStudio" --version >"$out/version.json"
