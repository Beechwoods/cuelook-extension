#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/cache
xcrun swiftc -parse-as-library -swift-version 5 -module-cache-path "$PWD/build/cache" \
  -target "$(uname -m)-apple-macosx13.0" Sources/{Music,Document,Markdown,Preview,Extension}.swift \
  Tests/Render.swift -o build/render-test
build/render-test
