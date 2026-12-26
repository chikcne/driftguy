#!/bin/bash
# Builds the Haptics GDExtension into ../../addons/haptics/bin:
#   - iOS arm64 static xcframeworks (extension + godot-cpp), linked by Godot's iOS export
#   - macOS arm64 no-op framework so the editor and headless tools load the extension
#   - On a Linux host, only the no-op Linux x86_64 library
# First run clones godot-cpp and creates a scons venv under ../../build.
set -euo pipefail
cd "$(dirname "$0")"
[ "$(uname)" != Darwin ] || export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
GODOT_CPP_REF=4.5
VENV=../../build/native-venv
[ -d ../godot-cpp ] || git clone --depth 1 -b "$GODOT_CPP_REF" https://github.com/godotengine/godot-cpp ../godot-cpp
[ -x "$VENV/bin/scons" ] || { python3 -m venv "$VENV" && "$VENV/bin/pip" -q install scons; }
SCONS="$VENV/bin/scons"
JOBS=$(getconf _NPROCESSORS_ONLN)
BIN=../../addons/haptics/bin

if [ "$(uname)" = Linux ]; then
  "$SCONS" -j"$JOBS" platform=linux arch=x86_64 target=template_debug
  strip --strip-unneeded "$BIN/libhaptics.linux.template_debug.x86_64.so"
  echo "Built Linux x86_64 extension into $(cd "$BIN" && pwd)"
  exit 0
fi

case "$(uname)" in
  MINGW*|MSYS*|CYGWIN*)
    "$SCONS" -j"$JOBS" platform=windows arch=x86_64 target=template_debug use_mingw=yes
    rm -f "$BIN"/liblib*.a
    strip --strip-unneeded "$BIN/libhaptics.windows.template_debug.x86_64.dll"
    echo "Built Windows x86_64 extension into $(cd "$BIN" && pwd)"
    exit 0
    ;;
esac

"$SCONS" -j"$JOBS" platform=ios arch=arm64 ios_simulator=no target=template_release
"$SCONS" -j"$JOBS" platform=macos arch=arm64 target=template_debug

rm -rf "$BIN/libhaptics.ios.template_release.xcframework" "$BIN/libgodot-cpp.ios.template_release.xcframework"
xcodebuild -create-xcframework -library "$BIN/libhaptics.ios.template_release.a" \
  -output "$BIN/libhaptics.ios.template_release.xcframework" >/dev/null
xcodebuild -create-xcframework -library ../godot-cpp/bin/libgodot-cpp.ios.template_release.arm64.a \
  -output "$BIN/libgodot-cpp.ios.template_release.xcframework" >/dev/null
rm -f "$BIN/libhaptics.ios.template_release.a"
echo "Built Haptics extension into $(cd "$BIN" && pwd)"
