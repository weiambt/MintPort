#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh
name=MintPort-macOS-universal
stage="$(mktemp -d "$PWD/.build/dmg.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
ditto --norsrc --noextattr dist/MintPort.app "$stage/MintPort.app"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname MintPort -srcfolder "$stage" -format UDZO -fs HFS+ -ov "dist/$name.dmg"
ditto -c -k --norsrc --noextattr --keepParent dist/MintPort.app "dist/$name.zip"
cd dist
shasum -a 256 "$name.dmg" "$name.zip" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt
