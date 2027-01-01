#!/bin/bash
# Only regenerate derived artwork. Xcode owns project.xcproj and signing.
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
swift -module-cache-path .build/cache Tools/TVAssets.swift
