#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="dist/MintPort.app"
mkdir -p .build/AppIcon.iconset "$app/Contents/Helpers" "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Resources/Info.plist
cp Resources/Info.plist "$app/Contents/"
swift scripts/Icon.swift
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp -R Skills/mintport-register "$app/Contents/Resources/"
for arch in arm64 x86_64; do
    swiftc -O -whole-module-optimization -warnings-as-errors -target "$arch-apple-macos14.0" Sources/Project.swift CLI/main.swift -o ".build/cli-$arch"
    swiftc -O -whole-module-optimization -warnings-as-errors -target "$arch-apple-macos14.0" Sources/*.swift -o ".build/MintPort-$arch"
done
cli="$app/Contents/Helpers/mintport"
lipo -create .build/cli-arm64 .build/cli-x86_64 -output "$cli"
lipo "$cli" -verify_arch arm64 x86_64
codesign --force --sign - --timestamp=none "$cli"
binary="$app/Contents/MacOS/MintPort"
lipo -create .build/MintPort-arm64 .build/MintPort-x86_64 -output "$binary"
lipo "$binary" -verify_arch arm64 x86_64
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
echo "$app"
