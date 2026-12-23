#!/bin/bash
# Repack the current game, build, and deploy it to iPhone and iPad.
# Usage: ./deploy-ios.sh [--debug|--release] [--local|--ota|--testflight]
#
# Transport modes:
#   (default)     Install + launch directly on all reachable USB/LAN iPhone/iPad
#                 devices AND publish an Ad-Hoc IPA over Tailscale HTTPS OTA
#                 (whenever Tailscale is connected) so remote/Tailscale devices
#                 such as an iPad can install from the OTA URL.
#   --local       Force direct USB/LAN install via devicectl only (skip OTA).
#   --ota         Build an Ad-Hoc IPA and serve over Tailscale HTTPS (itms-services://).
#   --testflight  Archive and upload to TestFlight (App Store Connect).
#
# Engine flavor:
#   --release     (default) Links Godot's release engine library (~25% faster GDScript).
#   --debug       Links Godot's debug engine library (for script backtraces in device logs).
#
# Optional configuration in godot-proto/.deploy-ios.env (gitignored):
#   APPLE_TEAM_ID=XXXXXXXXXX
#   ASC_KEY_PATH=/path/to/AuthKey_XXXXXXXXXX.p8
#   ASC_KEY_ID=XXXXXXXXXX
#   ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
set -euo pipefail

FLAVOR=release
MODE=auto
for arg in "$@"; do
  case "$arg" in
    --debug) FLAVOR=debug ;;
    --release) FLAVOR=release ;;
    --local|--usb) MODE=local ;;
    --ota|--tailscale) MODE=ota ;;
    --testflight) MODE=testflight ;;
    -h|--help)
      sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      echo "Unknown option: $arg (expected --debug, --release, --local, --ota, or --testflight)" >&2
      exit 2
      ;;
  esac
done

cd "$(dirname "$0")"
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer

# Load optional local overrides (e.g. APPLE_TEAM_ID, ASC_KEY_PATH, ASC_KEY_ID, ASC_ISSUER_ID)
if [ -f .deploy-ios.env ]; then
  set -a
  # shellcheck disable=SC1091
  source .deploy-ios.env
  set +a
fi

BUNDLE_ID=com.justin.driftguy.iosproto
APP_NAME=DriftguyProto
DERIVED=build/ios-derived
OTA_DIR=build/ios-ota
OTA_WWW="$OTA_DIR/www"
OTA_PORT="${OTA_PORT:-8789}"
OTA_PATH="${OTA_PATH:-/ios}"

# Resolve Team ID: explicit env -> paid team from Xcode settings -> fallback.
detect_team_id() {
  if [ -n "${APPLE_TEAM_ID:-}" ]; then
    echo "$APPLE_TEAM_ID"
    return
  fi
  local paid
  paid=$(python3 - <<'PY' 2>/dev/null || true
import plistlib, subprocess
try:
    raw = subprocess.check_output(["defaults", "export", "com.apple.dt.Xcode", "-"])
    data = plistlib.loads(raw)
    teams_by_acct = data.get("IDEProvisioningTeamByIdentifier", {})
    for teams in teams_by_acct.values():
        for t in teams:
            if not t.get("isFreeProvisioningTeam", 1) and t.get("teamID"):
                print(t["teamID"])
                raise SystemExit(0)
except Exception:
    pass
PY
)
  echo "${paid:-3W86J823GB}"
}

TEAM_ID="$(detect_team_id)"

# Optional App Store Connect API key auth flags for headless xcodebuild signing/uploads.
AUTH_ARGS=()
if [ -n "${ASC_KEY_PATH:-}" ] && [ -n "${ASC_KEY_ID:-}" ] && [ -n "${ASC_ISSUER_ID:-}" ]; then
  AUTH_ARGS=(
    -authenticationKeyPath "$ASC_KEY_PATH"
    -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"
  )
fi

find_local_devices() {
  # Prints one "<UDID>\t<Name>" line per reachable physical iOS/iPadOS device.
  xcrun devicectl list devices --hide-default-columns --columns Name State Reality UDID Platform --hide-headers 2>/dev/null | awk '
    /physical/ && /(iOS|iPadOS)/ {
      ok = 0; id = ""
      for (i = 1; i <= NF; i++) {
        if ($i == "connected" || $i == "available") ok = 1
        if ($i ~ /^[0-9A-F]{8}-[0-9A-F]{16}$/ || $i ~ /^[0-9a-fA-F]{40}$/) id = $i
      }
      if (ok && id != "") {
        name = $0
        sub(/[[:space:]]+(connected|available).*/, "", name)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", name)
        if (name == "") name = id
        print id "\t" name
      }
    }'
}

detect_tailscale_host() {
  command -v tailscale >/dev/null 2>&1 || return 0
  tailscale status --json 2>/dev/null | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("Self",{}).get("DNSName","").rstrip("."))' 2>/dev/null || true
}

install_to_local_devices() {
  local app_path="$1"
  local strict="${2:-0}"
  local ok_count=0
  local fail_count=0
  local i udid name
  for ((i = 0; i < ${#LOCAL_UDIDS[@]}; i++)); do
    udid="${LOCAL_UDIDS[$i]}"
    name="${LOCAL_NAMES[$i]}"
    echo "==> Installing on $name ($udid)"
    if ! xcrun devicectl device install app --device "$udid" "$app_path" >/dev/null; then
      echo "Warning: could not install on $name ($udid)." >&2
      fail_count=$((fail_count + 1))
      continue
    fi
    ok_count=$((ok_count + 1))
    echo "==> Launching on $name"
    xcrun devicectl device process launch --terminate-existing --device "$udid" "$BUNDLE_ID" >/dev/null 2>&1 \
      && echo "    Launched on $name." \
      || echo "    Installed on $name, but could not auto-launch (device locked or profile not trusted). Open $APP_NAME on the device."
  done
  if [ "$strict" -eq 1 ] && [ "$ok_count" -eq 0 ]; then
    echo "Local install failed on all devices ($fail_count failed)." >&2
    return 1
  fi
  return 0
}

LOCAL_UDIDS=()
LOCAL_NAMES=()
if [ "$MODE" = "auto" ] || [ "$MODE" = "local" ]; then
  while IFS=$'\t' read -r _udid _name; do
    [ -n "$_udid" ] || continue
    LOCAL_UDIDS+=("$_udid")
    LOCAL_NAMES+=("${_name:-$_udid}")
  done < <(find_local_devices || true)
fi

TS_HOST=""
if [ "$MODE" = "auto" ] || [ "$MODE" = "ota" ]; then
  TS_HOST="$(detect_tailscale_host)"
fi

DO_LOCAL=0
DO_OTA=0
if [ "$MODE" = "local" ]; then
  if [ "${#LOCAL_UDIDS[@]}" -eq 0 ]; then
    echo "No iPhone or iPad found over USB/LAN. Plug it in and unlock it, or run with --ota / --testflight." >&2
    exit 1
  fi
  DO_LOCAL=1
elif [ "$MODE" = "ota" ]; then
  if [ -z "$TS_HOST" ]; then
    echo "Could not determine Tailscale MagicDNS hostname. Is Tailscale installed and connected?" >&2
    exit 1
  fi
  DO_OTA=1
elif [ "$MODE" = "auto" ]; then
  [ "${#LOCAL_UDIDS[@]}" -gt 0 ] && DO_LOCAL=1
  [ -n "$TS_HOST" ] && DO_OTA=1
  if [ "$DO_LOCAL" -eq 0 ] && [ "$DO_OTA" -eq 0 ]; then
    echo "No local iPhone/iPad found over USB/LAN and Tailscale is not connected. Connect a device, start Tailscale, or use --testflight." >&2
    exit 1
  fi
  if [ "$DO_LOCAL" -eq 1 ] && [ "$DO_OTA" -eq 1 ]; then
    echo "==> Deploying to ${#LOCAL_UDIDS[@]} local device(s) AND Tailscale OTA ($TS_HOST)"
  elif [ "$DO_OTA" -eq 1 ]; then
    echo "==> No local iPhone/iPad found; publishing via Tailscale OTA ($TS_HOST)"
  else
    echo "==> Tailscale not connected; deploying locally to ${#LOCAL_UDIDS[@]} device(s) only"
  fi
fi

mkdir -p build
touch build/.gdignore  # keep Godot from scanning Xcode archives/derived data

echo "==> Linking the $FLAVOR engine library"
GODOT_VER="$(godot --version | sed -E 's/^([0-9]+\.[0-9]+(\.[0-9]+)?)\.([a-z0-9]+)\..*/\1.\3/')"
TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/$GODOT_VER/ios.zip"
ENGINE_LIB="build/engine/$GODOT_VER/$FLAVOR/libgodot.a"
if [ ! -f "$ENGINE_LIB" ]; then
  [ -f "$TEMPLATES" ] || { echo "Missing iOS export templates: $TEMPLATES" >&2; exit 1; }
  mkdir -p "$(dirname "$ENGINE_LIB")"
  unzip -p "$TEMPLATES" "libgodot.ios.$FLAVOR.xcframework/ios-arm64/libgodot.a" > "$ENGINE_LIB.tmp"
  mv "$ENGINE_LIB.tmp" "$ENGINE_LIB"
fi
LINKED_LIB=DriftguyProto.xcframework/ios-arm64/libgodot.a
cmp -s "$ENGINE_LIB" "$LINKED_LIB" || cp "$ENGINE_LIB" "$LINKED_LIB"

echo "==> Packing game"
godot --headless --path . --export-pack "iOS" DriftguyProto.pck 2>&1 | grep -E "ERROR|error" || true

# ---------------------------------------------------------------------------
# Mode 1: Local-only USB / LAN install via devicectl (no OTA / TestFlight)
# ---------------------------------------------------------------------------
if [ "$DO_LOCAL" -eq 1 ] && [ "$DO_OTA" -eq 0 ] && [ "$MODE" != "testflight" ]; then
  APP="$DERIVED/Build/Products/Debug-iphoneos/$APP_NAME.app"
  echo "==> Building (team $TEAM_ID)"
  rm -rf "$APP"  # so a failed build cannot fall back to installing an old app
  xcodebuild -project DriftguyProto.xcodeproj -scheme DriftguyProto -configuration Debug \
    -destination "generic/platform=iOS" -derivedDataPath "$DERIVED" \
    -allowProvisioningUpdates ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"} \
    DEVELOPMENT_TEAM="$TEAM_ID" build \
    2>&1 | grep -E "error:|BUILD" || true
  [ -d "$APP" ] || { echo "Build failed." >&2; exit 1; }

  install_to_local_devices "$APP" 1
  echo "Done."
  exit 0
fi

# ---------------------------------------------------------------------------
# Shared archive step for --ota and --testflight
# ---------------------------------------------------------------------------
BUILD_NUMBER="$(date +%Y%m%d%H%M)"
ARCHIVE="$OTA_DIR/$APP_NAME.xcarchive"
mkdir -p "$OTA_DIR"
rm -rf "$ARCHIVE"

echo "==> Archiving build $BUILD_NUMBER (team $TEAM_ID)"
ARCHIVE_LOG="$OTA_DIR/archive.log"
if ! xcodebuild -project DriftguyProto.xcodeproj -scheme DriftguyProto -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "$ARCHIVE" \
  -derivedDataPath "$DERIVED" \
  -allowProvisioningUpdates ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"} \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CODE_SIGN_IDENTITY="Apple Development" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  archive >"$ARCHIVE_LOG" 2>&1; then
  grep -E "error:|ARCHIVE FAILED" "$ARCHIVE_LOG" | tail -n 20 >&2 || tail -n 30 "$ARCHIVE_LOG" >&2
  echo "Archive failed. Full log: $ARCHIVE_LOG" >&2
  exit 1
fi
echo "** ARCHIVE SUCCEEDED **"

print_signing_hint() {
  cat >&2 <<EOF

Hint: Remote export requires your paid Apple Developer account to be authenticated:
  Option 1 (Xcode): Open Xcode -> Settings -> Accounts, sign in with your paid Apple ID,
                    and verify your Team ID (currently using: $TEAM_ID).
  Option 2 (Headless API Key): Create an App Store Connect API Key (Admin/App Manager) at
                    https://appstoreconnect.apple.com/access/integrations/api
                    and add to godot-proto/.deploy-ios.env:
                      APPLE_TEAM_ID=<your-paid-team-id>
                      ASC_KEY_PATH=/path/to/AuthKey_XXXXXXXXXX.p8
                      ASC_KEY_ID=XXXXXXXXXX
                      ASC_ISSUER_ID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
EOF
}

# ---------------------------------------------------------------------------
# Mode 2: TestFlight upload
# ---------------------------------------------------------------------------
if [ "$MODE" = "testflight" ]; then
  EXPORT_PLIST="$OTA_DIR/ExportOptions-testflight.plist"
  cat > "$EXPORT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>app-store-connect</string>
  <key>destination</key>
  <string>upload</string>
  <key>teamID</key>
  <string>$TEAM_ID</string>
  <key>signingStyle</key>
  <string>automatic</string>
  <key>uploadSymbols</key>
  <true/>
</dict>
</plist>
EOF

  echo "==> Uploading build $BUILD_NUMBER to TestFlight"
  EXPORT_LOG="$OTA_DIR/export-testflight.log"
  if ! xcodebuild -exportArchive \
    -archivePath "$ARCHIVE" \
    -exportOptionsPlist "$EXPORT_PLIST" \
    -exportPath "$OTA_DIR/testflight-export" \
    -allowProvisioningUpdates ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"} >"$EXPORT_LOG" 2>&1; then
    grep -E "error:|EXPORT FAILED" "$EXPORT_LOG" | tail -n 20 >&2 || tail -n 30 "$EXPORT_LOG" >&2
    print_signing_hint
    echo "Full log: $EXPORT_LOG" >&2
    exit 1
  fi
  echo "==> Uploaded to TestFlight! Build $BUILD_NUMBER will appear in the TestFlight app once Apple finishes processing (~5-10 min)."
  exit 0
fi

# ---------------------------------------------------------------------------
# Local USB / LAN install from the archive when running default (local + OTA)
# ---------------------------------------------------------------------------
if [ "$DO_LOCAL" -eq 1 ]; then
  ARCHIVE_APP="$ARCHIVE/Products/Applications/$APP_NAME.app"
  if [ -d "$ARCHIVE_APP" ]; then
    install_to_local_devices "$ARCHIVE_APP" 0
  else
    echo "Warning: archived app not found at $ARCHIVE_APP; skipping local install." >&2
  fi
fi

# ---------------------------------------------------------------------------
# Mode 3: Tailscale HTTPS OTA (Ad-Hoc itms-services://)
# ---------------------------------------------------------------------------
[ -n "$TS_HOST" ] || { echo "Could not determine Tailscale MagicDNS hostname. Is Tailscale connected?" >&2; exit 1; }

EXPORT_PLIST="$OTA_DIR/ExportOptions-adhoc.plist"
EXPORT_DIR="$OTA_DIR/adhoc-export"
rm -rf "$EXPORT_DIR"
cat > "$EXPORT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>release-testing</string>
  <key>teamID</key>
  <string>$TEAM_ID</string>
  <key>signingStyle</key>
  <string>automatic</string>
  <key>compileBitcode</key>
  <false/>
</dict>
</plist>
EOF

echo "==> Exporting Ad-Hoc IPA (team $TEAM_ID)"
EXPORT_LOG="$OTA_DIR/export-adhoc.log"
if ! xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$EXPORT_PLIST" \
  -exportPath "$EXPORT_DIR" \
  -allowProvisioningUpdates ${AUTH_ARGS[@]+"${AUTH_ARGS[@]}"} >"$EXPORT_LOG" 2>&1; then
  grep -E "error:|EXPORT FAILED" "$EXPORT_LOG" | tail -n 20 >&2 || tail -n 30 "$EXPORT_LOG" >&2
  print_signing_hint
  echo "Full log: $EXPORT_LOG" >&2
  exit 1
fi

IPA_SRC="$EXPORT_DIR/$APP_NAME.ipa"
[ -f "$IPA_SRC" ] || { echo "Expected IPA not found at $IPA_SRC" >&2; exit 1; }

mkdir -p "$OTA_WWW"
cp "$IPA_SRC" "$OTA_WWW/$APP_NAME.ipa"

TS_EPOCH="$(date +%s)"
BUILT_AT="$(date '+%Y-%m-%d %H:%M:%S')"
GIT_SHA="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
GIT_MSG="$(git log -1 --pretty=%s 2>/dev/null || echo '')"
MARKETING_VER="$(/usr/libexec/PlistBuddy -c 'Print :ApplicationProperties:CFBundleShortVersionString' "$ARCHIVE/Info.plist" 2>/dev/null || echo 0.1.0)"
BASE_URL="https://${TS_HOST}${OTA_PATH}"
IPA_URL="${BASE_URL}/${APP_NAME}.ipa?v=${TS_EPOCH}"
MANIFEST_URL="${BASE_URL}/manifest.plist?v=${TS_EPOCH}"
MANIFEST_URL_ENC="$(python3 -c 'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' "$MANIFEST_URL")"
ITMS_URL="itms-services://?action=download-manifest&url=${MANIFEST_URL_ENC}"

cat > "$OTA_WWW/manifest.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>items</key>
  <array>
    <dict>
      <key>assets</key>
      <array>
        <dict>
          <key>kind</key>
          <string>software-package</string>
          <key>url</key>
          <string>${IPA_URL}</string>
        </dict>
      </array>
      <key>metadata</key>
      <dict>
        <key>bundle-identifier</key>
        <string>${BUNDLE_ID}</string>
        <key>bundle-version</key>
        <string>${MARKETING_VER}</string>
        <key>kind</key>
        <string>software</string>
        <key>title</key>
        <string>${APP_NAME}</string>
      </dict>
    </dict>
  </array>
</dict>
</plist>
EOF

GIT_MSG_ESC="$(python3 -c 'import sys,html; print(html.escape(sys.argv[1]))' "$GIT_MSG")"
cat > "$OTA_WWW/index.html" <<EOF
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta http-equiv="Cache-Control" content="no-store">
  <title>Install ${APP_NAME}</title>
  <style>
    body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; background: #0f1115; color: #f3f5f8; margin: 0; padding: 32px 20px; display: flex; justify-content: center; }
    main { max-width: 420px; width: 100%; background: #181c24; border-radius: 18px; padding: 28px 24px; box-shadow: 0 12px 32px rgba(0,0,0,0.45); }
    h1 { margin: 0 0 8px; font-size: 24px; }
    .meta { color: #9aa4b2; font-size: 14px; line-height: 1.5; margin-bottom: 24px; }
    .btn { display: block; text-align: center; background: #2f81f7; color: #fff; text-decoration: none; font-weight: 600; font-size: 18px; padding: 16px; border-radius: 12px; }
    .btn:active { opacity: 0.85; }
    code { background: #232936; padding: 2px 6px; border-radius: 6px; font-size: 13px; }
  </style>
</head>
<body>
  <main>
    <h1>${APP_NAME}</h1>
    <div class="meta">
      Version ${MARKETING_VER} (${BUILD_NUMBER}) &middot; <code>${FLAVOR}</code><br>
      Commit <code>${GIT_SHA}</code>: ${GIT_MSG_ESC}<br>
      Built ${BUILT_AT}
    </div>
    <a class="btn" href="${ITMS_URL}">Install on iPhone / iPad</a>
  </main>
</body>
</html>
EOF

# Write and ensure the local static OTA HTTP server is running on 127.0.0.1:$OTA_PORT.
SERVER_PY="$OTA_DIR/ota_server.py"
cat > "$SERVER_PY" <<'PY'
import functools
import http.server
import mimetypes
import os
import sys

mimetypes.add_type("application/xml", ".plist")
mimetypes.add_type("application/octet-stream", ".ipa")

class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store, must-revalidate")
        super().end_headers()
    def log_message(self, fmt, *args):
        pass

if __name__ == "__main__":
    port = int(sys.argv[1])
    directory = sys.argv[2]
    handler = functools.partial(NoCacheHandler, directory=directory)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    server.serve_forever()
PY

PID_FILE="$OTA_DIR/server.pid"
NEED_START=1
if [ -f "$PID_FILE" ]; then
  OLD_PID="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null \
    && ps -p "$OLD_PID" -o command= 2>/dev/null | grep -q "ota_server.py" \
    && curl -fsS --max-time 2 "http://127.0.0.1:${OTA_PORT}/index.html" >/dev/null 2>&1; then
    NEED_START=0
  elif [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null \
    && ps -p "$OLD_PID" -o command= 2>/dev/null | grep -q "ota_server.py"; then
    kill "$OLD_PID" 2>/dev/null || true
    sleep 0.2
  fi
fi
if [ "$NEED_START" -eq 1 ]; then
  nohup python3 "$SERVER_PY" "$OTA_PORT" "$PWD/$OTA_WWW" </dev/null >/dev/null 2>&1 &
  echo $! > "$PID_FILE"
  sleep 0.3
  if ! curl -fsS --max-time 2 "http://127.0.0.1:${OTA_PORT}/index.html" >/dev/null 2>&1; then
    echo "Warning: local OTA HTTP server on 127.0.0.1:${OTA_PORT} did not respond." >&2
  fi
fi

echo "==> Publishing via Tailscale Serve"
tailscale serve --bg --yes --set-path "$OTA_PATH" "http://127.0.0.1:${OTA_PORT}" >/dev/null

echo ""
echo "Ready to install over Tailscale!"
echo "Open on your iPhone or iPad (bookmark once): ${BASE_URL}/"
