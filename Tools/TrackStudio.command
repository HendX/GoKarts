#!/bin/bash
# Build against the same testable game objects as the other developer hosts.
set -eu
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
# CI can reuse a freshly tested release when nested SwiftPM builds are unavailable.
if [[ "${1:-}" == --reuse-build ]]; then
    shift
else
    swift test -c release --build-system native --cache-path "$PWD/.build/cache" --filter TrackDocumentTests >&2
fi
exec bash Tools/Validation/run.sh TrackStudio "$@"
