#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: bash scripts/package-macos.sh <output-directory>" >&2
    exit 2
fi
output=$1
mkdir -p "$output"
output=$(cd "$output" && pwd)
cd "$(dirname "$0")/.."

staging=$(mktemp -d)
trap 'rm -rf "$staging"' EXIT
contents="$staging/TableSketch.app/Contents"
mkdir -p "$contents/MacOS"

for arch in arm64 x86_64; do
    swift build --configuration release --arch "$arch" --product TableSketch
    binaries=$(swift build --configuration release --arch "$arch" --show-bin-path)
    cp "$binaries/TableSketch" "$staging/TableSketch-$arch"
done
lipo -create "$staging/TableSketch-arm64" "$staging/TableSketch-x86_64" -output "$contents/MacOS/TableSketch"
lipo -verify_arch arm64 x86_64 "$contents/MacOS/TableSketch"

cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>TableSketch</string>
    <key>CFBundleIdentifier</key><string>io.github.aigamma.tablesketch</string>
    <key>CFBundleName</key><string>TableSketch</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

plutil -lint "$contents/Info.plist"
codesign --force --sign - --timestamp=none "$staging/TableSketch.app"
codesign --verify --strict "$staging/TableSketch.app"
ditto -c -k --keepParent "$staging/TableSketch.app" "$staging/TableSketch-macOS.zip"
mv -f "$staging/TableSketch-macOS.zip" "$output/TableSketch-macOS.zip"
