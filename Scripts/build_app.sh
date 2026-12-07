#!/usr/bin/env bash
#
# Builds Chronos and assembles a native .app bundle.
#
# Usage:
#   ./Scripts/build_app.sh            # release build -> build/Chronos.app
#   ./Scripts/build_app.sh debug      # debug build
#
set -euo pipefail;

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)";
CONFIG="${1:-release}";
APP_NAME="Chronos";
BUILD_DIR="$ROOT_DIR/build";
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app";
CONTENTS_DIR="$APP_BUNDLE/Contents";
MACOS_DIR="$CONTENTS_DIR/MacOS";
RESOURCES_DIR="$CONTENTS_DIR/Resources";

# SwiftData's `@Model` / `@Query` macros are implemented by `libSwiftDataMacros.dylib`,
# which ships only inside Xcode.app (in the platform's plugin directory). If Xcode is
# present, build with its toolchain so the macro plugin is available.
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
	for candidate in /Applications/Xcode.app /Applications/Xcode-*.app "$HOME"/Applications/Xcode*.app; do
		if [[ -d "$candidate/Contents/Developer" ]]; then
			export DEVELOPER_DIR="$candidate/Contents/Developer";
			break;
		fi;
	done;
fi;

if [[ -n "${DEVELOPER_DIR:-}" ]]; then
	echo "==> using Xcode toolchain at $DEVELOPER_DIR";
	SWIFT_BIN="$DEVELOPER_DIR/usr/bin/swift";
	if [[ ! -x "$SWIFT_BIN" ]]; then
		SWIFT_BIN="swift";
	fi;
else
	echo "warning: no Xcode found — SwiftData macros will fail to expand";
	SWIFT_BIN="swift";
fi;

echo "==> swift build -c $CONFIG";
"$SWIFT_BIN" build --package-path "$ROOT_DIR" -c "$CONFIG";

BINARY_PATH="$("$SWIFT_BIN" build --package-path "$ROOT_DIR" -c "$CONFIG" --show-bin-path)/$APP_NAME";
if [[ ! -f "$BINARY_PATH" ]]; then
	echo "error: binary not found at $BINARY_PATH" >&2;
	exit 1;
fi;

echo "==> assembling $APP_BUNDLE";
rm -rf "$APP_BUNDLE";
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR";
cp "$BINARY_PATH" "$MACOS_DIR/$APP_NAME";
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist";
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo";

if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
	cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns";
fi;

echo "==> ad-hoc signing";
codesign --force --sign - --timestamp=none "$APP_BUNDLE" >/dev/null 2>&1 || \
	echo "warning: ad-hoc codesign failed (the app will still run locally)";

echo "==> done: $APP_BUNDLE";
echo "    launch with: open \"$APP_BUNDLE\"";
