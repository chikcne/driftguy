#!/bin/bash
# Start the Driftguy Dev Sync HTTP server locally and publish it over Tailscale HTTPS
# at https://<your-machine>.ts.net/dev-sync so iPhone builds can push/pull tuning JSON
# straight into godot-proto/data/ for git commits.
#
# Usage:
#   ./godot-proto/tools/start-dev-sync.sh          # start/restart + publish via tailscale serve
#   ./godot-proto/tools/start-dev-sync.sh --stop   # stop the background server
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GODOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
STATE_DIR="$GODOT_DIR/build/dev-sync"
PID_FILE="$STATE_DIR/server.pid"
LOG_FILE="$STATE_DIR/server.log"
PORT="${DEV_SYNC_PORT:-8791}"
MOUNT_PATH="${DEV_SYNC_PATH:-/dev-sync}"

mkdir -p "$STATE_DIR"
touch "$GODOT_DIR/build/.gdignore"

stop_existing() {
  if [ -f "$PID_FILE" ]; then
    local old_pid
    old_pid="$(cat "$PID_FILE" 2>/dev/null || true)"
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
      kill "$old_pid" 2>/dev/null || true
      sleep 0.2
    fi
    rm -f "$PID_FILE"
  fi
}

if [ "${1:-}" = "--stop" ]; then
  stop_existing
  echo "Stopped dev-sync server."
  exit 0
fi

stop_existing
nohup python3 "$SCRIPT_DIR/dev_sync_server.py" --host 127.0.0.1 --port "$PORT" </dev/null >>"$LOG_FILE" 2>&1 &
echo $! > "$PID_FILE"
sleep 0.4

if ! curl -fsS "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
  echo "Dev-sync server failed to start. Log:" >&2
  tail -n 20 "$LOG_FILE" >&2 || true
  exit 1
fi

if command -v tailscale >/dev/null 2>&1; then
  TS_HOST="$(tailscale status --json 2>/dev/null | python3 -c 'import sys,json; d=json.load(sys.stdin); print(d.get("Self",{}).get("DNSName","").rstrip("."))' 2>/dev/null || true)"
  if [ -n "$TS_HOST" ]; then
    tailscale serve --bg --yes --set-path "$MOUNT_PATH" "http://127.0.0.1:${PORT}" >/dev/null
    echo "Dev Sync ready over Tailscale:"
    echo "  https://${TS_HOST}${MOUNT_PATH}"
    echo "Log: $LOG_FILE"
    exit 0
  fi
fi

echo "Dev Sync running locally (Tailscale not detected):"
echo "  http://127.0.0.1:${PORT}"
echo "Log: $LOG_FILE"
