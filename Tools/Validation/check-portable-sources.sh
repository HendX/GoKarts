#!/bin/bash
# Check the VM/SwiftPM source handoff independently of Swift and the GPU.
set -eu
cd "$(dirname "$0")/../.."
source Tools/Windows/shared.sh
mkdir -p .build
work=$(mktemp -d .build/portable-test.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
dest="$work/Shared"
mkdir "$dest"
touch "$dest/Removed.swift" "$dest/keep.txt"
stage_check_sources "$dest"
[[ ! -e "$dest/Removed.swift" && -e "$dest/keep.txt" ]]
for file in "${check_sources[@]}"; do
    cmp "$file" "$dest/${file##*/}"
done
echo "Verified ${#check_sources[@]} intact portable Swift inputs and obsolete input removal"
# A duplicate must fail before changing the previous package.
check_sources+=("${check_sources[0]}")
if stage_check_sources "$dest" 2>"$work/error"; then
    echo "Duplicate accepted" >&2
    exit 1
fi
grep -q 'Duplicate Swift input' "$work/error"
cmp "${check_sources[0]}" "$dest/${check_sources[0]##*/}"
