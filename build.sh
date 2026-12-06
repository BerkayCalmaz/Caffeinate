#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"

app_bundle=build/Caffeinate.app
rm -rf build
mkdir -p "$app_bundle/Contents/MacOS" "$app_bundle/Contents/Resources"

for architecture in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$architecture-apple-macos14.0" \
    Sources/Shared/*.swift Sources/App/*.swift \
    -o "build/Caffeinate-$architecture"
done
lipo -create build/Caffeinate-arm64 build/Caffeinate-x86_64 -output "$app_bundle/Contents/MacOS/Caffeinate"
rm build/Caffeinate-arm64 build/Caffeinate-x86_64

swiftc -O -swift-version 5 \
  Sources/Shared/*.swift Tools/RenderArtwork.swift \
  -o build/render-artwork

build/render-artwork icon build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o "$app_bundle/Contents/Resources/AppIcon.icns"

cp Info.plist "$app_bundle/Contents/Info.plist"
codesign --force --sign - "$app_bundle"
echo "Built $PWD/$app_bundle"
