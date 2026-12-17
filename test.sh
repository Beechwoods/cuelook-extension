#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/cache
xcrun swiftc -swift-version 5 -module-cache-path "$PWD/build/cache" -target "$(uname -m)-apple-macosx13.0" \
  Sources/{Music,Document,Markdown}.swift Tests/{main,MarkdownTests}.swift -o build/tests
build/tests "$@"
