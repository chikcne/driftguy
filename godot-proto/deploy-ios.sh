#!/bin/bash
# Repack the current game, build, and install + launch it on the connected iPhone.
# Usage: ./deploy-ios.sh [--debug]
#
# Links Godot's release engine library by default. Its GDScript runs about a
# quarter faster than the debug library's, which is the margin that keeps an
# A13 (iPhone 11) at 60 fps in heavy fights. --debug links the debug library
# instead, for script error backtraces in the device log.
set -euo pipefail

FLAVOR=release
for arg in "$@"; do
  case "$arg" in
    --debug) FLAVOR=debug ;;
    --release) FLAVOR=release ;;
    *) echo "Unknown option: $arg (expected --debug)" >&2; exit 2 ;;
  esac
done

cd "$(dirname "$0")"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

BUNDLE_ID=com.justin.driftguy.iosproto
TEAM_ID=3W86J823GB  # free Personal Team; passed explicitly so a Godot re-export cannot reset it
DERIVED=build/ios-derived
APP="$DERIVED/Build/Products/Debug-iphoneos/DriftguyProto.app"

# A usable phone is a physical device whose state column reads exactly
# "connected" or "available" (not "unavailable").
DEVICE=$(xcrun devicectl list devices 2>/dev/null | awk '/physical/ {
  ok = 0; id = ""
  for (i = 1; i <= NF; i++) {
    if ($i == "connected" || $i == "available") ok = 1
    if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$/) id = $i
  }
  if (ok && id != "") { print id; exit }
}')
if [ -z "$DEVICE" ]; then
  echo "No iPhone found. Plug it in and unlock it." >&2
  exit 1
fi

echo "==> Linking the $FLAVOR engine library"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/$(godot --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)\.([a-z0-9]+)\..*/\1.\3/')/ios.zip"
ENGINE_LIB="build/engine/$FLAVOR/libgodot.a"
if [ ! -f "$ENGINE_LIB" ]; then
  [ -f "$TEMPLATES" ] || { echo "Missing iOS export templates: $TEMPLATES" >&2; exit 1; }
  mkdir -p "build/engine/$FLAVOR"
  unzip -p "$TEMPLATES" "libgodot.ios.$FLAVOR.xcframework/ios-arm64/libgodot.a" > "$ENGINE_LIB.tmp"
  mv "$ENGINE_LIB.tmp" "$ENGINE_LIB"
fi
LINKED_LIB=DriftguyProto.xcframework/ios-arm64/libgodot.a
cmp -s "$ENGINE_LIB" "$LINKED_LIB" || cp "$ENGINE_LIB" "$LINKED_LIB"

echo "==> Packing game"
godot --headless --path . --export-pack "iOS" DriftguyProto.pck 2>&1 | grep -E "ERROR|error" || true

echo "==> Building"
rm -rf "$APP"  # so a failed build cannot fall back to installing an old app
xcodebuild -project DriftguyProto.xcodeproj -scheme DriftguyProto -configuration Debug \
  -destination "id=$DEVICE" -derivedDataPath "$DERIVED" -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM_ID" build \
  2>&1 | grep -E "error:|BUILD" || true
[ -d "$APP" ] || { echo "Build failed." >&2; exit 1; }

echo "==> Installing"
xcrun devicectl device install app --device "$DEVICE" "$APP" >/dev/null

echo "==> Launching"
xcrun devicectl device process launch --terminate-existing --device "$DEVICE" "$BUNDLE_ID" >/dev/null 2>&1 \
  && echo "Done." \
  || echo "Installed, but could not auto-launch (phone locked or profile not trusted). Open DriftguyProto on the phone."
