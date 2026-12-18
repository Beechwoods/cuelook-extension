#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
identity=${CODESIGN_IDENTITY:--}
signing=(--sign "$identity" --options runtime)
if [[ "$identity" == "Developer ID Application:"* ]]; then
  signing+=(--timestamp)
fi
app=build/CueLook.app
plugin="$app/Contents/PlugIns/CueLookPreview.appex"
cache="$PWD/build/cache"
mkdir -p "$cache" "$app/Contents/MacOS" "$app/Contents/Resources/Samples" \
  "$plugin/Contents/MacOS" build/CueLook.iconset
plutil -lint Resources/App.plist Resources/Extension.plist Resources/ReadOnly.entitlements
cp Resources/App.plist "$app/Contents/Info.plist"
cp Resources/Extension.plist "$plugin/Contents/Info.plist"
cp Samples/* "$app/Contents/Resources/Samples/"
xcrun swift -module-cache-path "$cache" Scripts/Icon.swift build/CueLook.iconset
iconutil -c icns build/CueLook.iconset -o "$app/Contents/Resources/CueLook.icns"

common=(-parse-as-library -swift-version 5 -O -whole-module-optimization -module-cache-path "$cache"
  Sources/Document.swift Sources/Music.swift Sources/Markdown.swift Sources/Preview.swift)
for cpu in arm64 x86_64; do
  echo "Compiling for $cpu"
  xcrun swiftc "${common[@]}" -target "$cpu-apple-macosx13.0" -module-name CueLookPreview \
    -application-extension -Xlinker -e -Xlinker _NSExtensionMain -framework Quartz \
    Sources/Extension.swift -o "build/CueLookPreview-$cpu"
  xcrun swiftc "${common[@]}" -target "$cpu-apple-macosx13.0" -module-name CueLook \
    Sources/App.swift -o "build/CueLook-$cpu"
done
bundle() {
  local destination=$1 binary=$2
  local executable="$destination/Contents/MacOS/$binary"
  xcrun lipo -create "build/$binary-arm64" "build/$binary-x86_64" -output "$executable"
  xcrun lipo "$executable" -verify_arch arm64
  xcrun lipo "$executable" -verify_arch x86_64
  codesign --force "${signing[@]}" \
    --entitlements Resources/ReadOnly.entitlements "$destination"
  codesign --verify --all-architectures --strict "$destination"
  file "$executable"
}
bundle "$plugin" CueLookPreview
bundle "$app" CueLook
codesign --verify --all-architectures --strict --deep "$app"
ditto -c -k --keepParent --norsrc "$app" build/CueLook-universal.zip
echo "Built $app and build/CueLook-universal.zip"
