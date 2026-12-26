#!/bin/bash
# Builds the SimAccel GDExtension into ../../addons/sim_accel/bin:
#   - macOS arm64 framework (linked with -O3 for full speed in editor & CLI)
#   - iOS arm64 static xcframework (linked by Godot's iOS export / Xcode)
#   - On a Linux host, only the Linux x86_64 library (editor & headless)
# Usage: ./build.sh [--macos-only]
set -euo pipefail
cd "$(dirname "$0")"
[ "$(uname)" != Darwin ] || export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
GODOT_CPP_REF=4.5
VENV=../../build/native-venv
[ -d ../godot-cpp ] || git clone --depth 1 -b "$GODOT_CPP_REF" https://github.com/godotengine/godot-cpp ../godot-cpp
[ -x "$VENV/bin/scons" ] || { python3 -m venv "$VENV" && "$VENV/bin/pip" -q install scons; }
SCONS="$VENV/bin/scons"
JOBS=$(getconf _NPROCESSORS_ONLN)
BIN=../../addons/sim_accel/bin
mkdir -p "$BIN"

if [ "$(uname)" = Linux ]; then
  "$SCONS" -j"$JOBS" platform=linux arch=x86_64 target=template_debug
  strip --strip-unneeded "$BIN/libsim_accel.linux.template_debug.x86_64.so"
  echo "Built Linux x86_64 extension into $(cd "$BIN" && pwd)"
  exit 0
fi

case "$(uname)" in
  MINGW*|MSYS*|CYGWIN*)
    "$SCONS" -j"$JOBS" platform=windows arch=x86_64 target=template_debug use_mingw=yes
    rm -f "$BIN"/liblib*.a
    strip --strip-unneeded "$BIN/libsim_accel.windows.template_debug.x86_64.dll"
    echo "Built Windows x86_64 extension into $(cd "$BIN" && pwd)"
    exit 0
    ;;
esac

MACOS_ONLY=0
for arg in "$@"; do
  if [ "$arg" = "--macos-only" ]; then
    MACOS_ONLY=1
  fi
done

"$SCONS" -j"$JOBS" platform=macos arch=arm64 target=template_debug

if [ "$MACOS_ONLY" = "0" ]; then
  "$SCONS" -j"$JOBS" platform=ios arch=arm64 ios_simulator=no target=template_release
  rm -rf "$BIN/libsim_accel.ios.template_release.xcframework"
  xcodebuild -create-xcframework -library "$BIN/libsim_accel.ios.template_release.a" \
    -output "$BIN/libsim_accel.ios.template_release.xcframework" >/dev/null
  rm -f "$BIN/libsim_accel.ios.template_release.a"
fi
echo "Built SimAccel extension into $(cd "$BIN" && pwd)"
