#!/bin/bash
# Build against the same testable game objects as the other developer hosts.
set -eu
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
swift test -c release --build-system native --cache-path "$PWD/.build/cache" --filter TrackDocumentTests
exec bash Tools/Validation/run.sh TrackStudio "${1:-Tracks/dock-12.json}"
