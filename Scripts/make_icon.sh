#!/usr/bin/env bash
#
# Renders the Chronos app icon and builds Resources/AppIcon.icns.
#
# Usage: ./Scripts/make_icon.sh
#
set -euo pipefail;

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)";
BUILD_DIR="$ROOT_DIR/build/icon";
ICONSET="$BUILD_DIR/Chronos.iconset";
OUTPUT="$ROOT_DIR/Resources/AppIcon.icns";

if [[ -n "${DEVELOPER_DIR:-}" ]] && [[ -d "${DEVELOPER_DIR}/Contents/Developer" ]]; then
	:
elif [[ -d "/Applications/Xcode.app/Contents/Developer" ]]; then
	export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer";
else
	for candidate in /Applications/Xcode-*.app; do
		if [[ -d "$candidate/Contents/Developer" ]]; then
			export DEVELOPER_DIR="$candidate/Contents/Developer";
			break;
		fi;
	done;
fi;

SWIFTC="${DEVELOPER_DIR:-}/usr/bin/swiftc";
if [[ ! -x "$SWIFTC" ]]; then
	SWIFTC="swiftc";
fi;

echo "==> rendering icon";
rm -rf "$BUILD_DIR";
mkdir -p "$ICONSET";

"$SWIFTC" -swift-version 5 -O "$ROOT_DIR/Scripts/make_icon.swift" -o "$BUILD_DIR/make_icon" 2>&1 | grep -v "^$" || true;
"$BUILD_DIR/make_icon" "$ICONSET/icon_512x512@2x.png";

echo "==> building iconset";
sips -z 512 512 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_512x512.png" >/dev/null;
sips -z 256 256 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_256x256@2x.png" >/dev/null;
sips -z 256 256 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_256x256.png" >/dev/null;
sips -z 128 128 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_128x128@2x.png" >/dev/null;
sips -z 128 128 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_128x128.png" >/dev/null;
sips -z 64 64 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_32x32@2x.png" >/dev/null;
sips -z 32 32 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_32x32.png" >/dev/null;
sips -z 32 32 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_16x16@2x.png" >/dev/null;
sips -z 16 16 "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_16x16.png" >/dev/null;

echo "==> creating icns";
iconutil -c icns "$ICONSET" -o "$OUTPUT";

# A preview PNG next to the icns, handy for docs and the repository.
sips -z 256 256 "$ICONSET/icon_512x512@2x.png" --out "$ROOT_DIR/Resources/AppIcon.png" >/dev/null;

echo "==> done: $OUTPUT";
