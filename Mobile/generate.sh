#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
spec=.build/mobile.yml
cat Mobile/project.yml >"$spec"
for file in $(cat Mobile/shared.txt); do
    echo "      - path: Sources/Apex/$file.swift" >>"$spec"
done
xcodegen generate --spec "$spec" --project . --project-root .
