#!/bin/bash
# Builds the Haptics GDExtension into ../../addons/haptics/bin:
#   - iOS arm64 static xcframeworks (extension + godot-cpp), linked by Godot's iOS export
#   - macOS arm64 no-op framework so the editor and headless tools load the extension
# First run clones godot-cpp and creates a scons venv under ../../build.
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
GODOT_CPP_REF=4.5
VENV=../../build/native-venv
[ -d ../godot-cpp ] || git clone --depth 1 -b "$GODOT_CPP_REF" https://github.com/godotengine/godot-cpp ../godot-cpp
[ -x "$VENV/bin/scons" ] || { python3 -m venv "$VENV" && "$VENV/bin/pip" -q install scons; }
SCONS="$VENV/bin/scons"
JOBS=$(sysctl -n hw.ncpu)
BIN=../../addons/haptics/bin

"$SCONS" -j"$JOBS" platform=ios arch=arm64 ios_simulator=no target=template_release
"$SCONS" -j"$JOBS" platform=macos arch=arm64 target=template_debug

rm -rf "$BIN/libhaptics.ios.template_release.xcframework" "$BIN/libgodot-cpp.ios.template_release.xcframework"
xcodebuild -create-xcframework -library "$BIN/libhaptics.ios.template_release.a" \
  -output "$BIN/libhaptics.ios.template_release.xcframework" >/dev/null
xcodebuild -create-xcframework -library ../godot-cpp/bin/libgodot-cpp.ios.template_release.arm64.a \
  -output "$BIN/libgodot-cpp.ios.template_release.xcframework" >/dev/null
rm -f "$BIN/libhaptics.ios.template_release.a"
echo "Built Haptics extension into $(cd "$BIN" && pwd)"
