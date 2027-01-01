#!/bin/bash
# One local Mac test app, including offline circuits. No export archives.
set -eu
cd "$(dirname "$0")/../.."
exec ./build.sh playtest
