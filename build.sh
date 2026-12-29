#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out=${1:-"$PWD/build"}
app="$out/OpenIDEA Launcher.app"
bundle="$app/Contents"
rm -rf "$app" "$out/Launcher.iconset" "$out/launcher-arm64" "$out/launcher-x86_64"
mkdir -p "$bundle/MacOS" "$bundle/Resources" "$out/Launcher.iconset"
cp Info.plist "$bundle/"
swift Icon.swift "$out/Launcher.iconset"
iconutil -c icns "$out/Launcher.iconset" -o "$bundle/Resources/Launcher.icns"
for arch in arm64 x86_64; do
  swiftc -O -target "$arch-apple-macosx13.0" Projects.swift Launcher.swift main.swift -o "$out/launcher-$arch"
done
lipo -create "$out/launcher-arm64" "$out/launcher-x86_64" -output "$bundle/MacOS/OpenIDEALauncher"
rm -rf "$out/Launcher.iconset" "$out/launcher-arm64" "$out/launcher-x86_64"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "$app"
