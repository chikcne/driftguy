#!/usr/bin/env python3
"""
Tailscale Dev Sync server for Driftguy.

Receives live tuning parameters (dev_tuning.json) and Smoke Creator overrides
(smoke_mixtures_overrides.json) from mobile/desktop builds over Tailscale HTTPS and
writes them directly into godot-proto/data/ so they can be inspected with
`git diff` and committed.

Usage:
  python3 godot-proto/tools/dev_sync_server.py [--port 8791] [--host 127.0.0.1]
"""

import argparse
import datetime
import http.server
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import urlparse


SCRIPT_DIR = Path(__file__).resolve().parent
GODOT_DIR = SCRIPT_DIR.parent
REPO_DIR = GODOT_DIR.parent
DATA_DIR = GODOT_DIR / "data"
TUNING_FILE = DATA_DIR / "dev_tuning.json"
SMOKE_FILE = DATA_DIR / "smoke_mixtures_overrides.json" # SmokeMixtures.OVERRIDES_RES_PATH
MAX_BODY_BYTES = 2 * 1024 * 1024


def atomic_write_json(path: Path, obj: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(obj, indent="\t", sort_keys=True) + "\n"
    fd, tmp_name = tempfile.mkstemp(prefix=".tmp_", suffix=".json", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp_name, path)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def read_json_or_none(path: Path):
    if not path.is_file():
        return None
    try:
        with path.open("r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return None


def git_info() -> dict:
    def run_git(*args: str) -> str:
        try:
            out = subprocess.check_output(
                ["git", *args],
                cwd=str(REPO_DIR),
                stderr=subprocess.DEVNULL,
                timeout=3,
            )
            return out.decode("utf-8", errors="replace").strip()
        except Exception:
            return ""

    return {
        "repo": REPO_DIR.name,
        "branch": run_git("rev-parse", "--abbrev-ref", "HEAD") or "unknown",
        "head": run_git("rev-parse", "--short", "HEAD") or "unknown",
        "diff_stat": run_git("diff", "--stat", "--", "godot-proto/data"),
        "status": run_git("status", "--short", "--", "godot-proto/data"),
    }


def normalize_route(raw_path: str) -> str:
    path = urlparse(raw_path).path.rstrip("/")
    if path.startswith("/dev-sync"):
        path = path[len("/dev-sync"):]
    return path or "/"


class DevSyncHandler(http.server.BaseHTTPRequestHandler):
    def _send_json(self, status: int, payload: dict) -> None:
        raw = (json.dumps(payload, indent=2) + "\n").encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def _send_html(self, status: int, body: str) -> None:
        raw = body.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def log_message(self, fmt: str, *args) -> None:
        ts = datetime.datetime.now().strftime("%H:%M:%S")
        sys.stderr.write(f"[dev-sync {ts}] {fmt % args}\n")
        sys.stderr.flush()

    def do_GET(self) -> None:
        route = normalize_route(self.path)
        if route == "/health":
            tuning = read_json_or_none(TUNING_FILE) or {}
            mixes = read_json_or_none(SMOKE_FILE) or {}
            info = git_info()
            self._send_json(200, {
                "ok": True,
                "service": "driftguy-dev-sync",
                "repo": info["repo"],
                "branch": info["branch"],
                "head": info["head"],
                "tuning_count": len(tuning.get("values", {})) if isinstance(tuning, dict) else 0,
                "mixes_count": len(mixes.get("mixes", [])) if isinstance(mixes, dict) else 0,
                "git_status": info["status"],
            })
            return

        if route == "/state":
            tuning = read_json_or_none(TUNING_FILE)
            mixes = read_json_or_none(SMOKE_FILE)
            info = git_info()
            self._send_json(200, {
                "ok": True,
                "branch": info["branch"],
                "head": info["head"],
                "tuning": tuning if tuning is not None else {"version": 1, "values": {}},
                "smoke_mixes": mixes if mixes is not None else {"version": 1, "mixes": []},
            })
            return

        if route == "/":
            info = git_info()
            tuning = read_json_or_none(TUNING_FILE) or {}
            mixes = read_json_or_none(SMOKE_FILE) or {}
            t_count = len(tuning.get("values", {})) if isinstance(tuning, dict) else 0
            m_count = len(mixes.get("mixes", [])) if isinstance(mixes, dict) else 0
            status_html = info["status"] or "(clean)"
            self._send_html(200, f"""<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Driftguy Dev Sync</title>
<style>body{{font-family:-apple-system,sans-serif;background:#1a1210;color:#faefe0;padding:24px;max-width:520px;margin:0 auto}}
code,pre{{background:#2c1f1c;padding:4px 8px;border-radius:6px;color:#78e8f5}}</style></head>
<body><h2>Driftguy Dev Sync</h2>
<p>Repo: <code>{info['repo']}</code> · Branch: <code>{info['branch']}</code> · HEAD: <code>{info['head']}</code></p>
<p>Tuning params: <b>{t_count}</b> · Smoke mix overrides: <b>{m_count}</b></p>
<p>Endpoints: <code>GET /health</code> · <code>GET /state</code> · <code>POST /sync</code></p>
<h3>git status godot-proto/data</h3><pre>{status_html}</pre></body></html>""")
            return

        self._send_json(404, {"ok": False, "error": f"Unknown route: {route}"})

    def do_POST(self) -> None:
        route = normalize_route(self.path)
        if route != "/sync":
            self._send_json(404, {"ok": False, "error": f"Unknown route: {route}"})
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self._send_json(400, {"ok": False, "error": "Invalid Content-Length"})
            return
        if length <= 0 or length > MAX_BODY_BYTES:
            self._send_json(400, {"ok": False, "error": f"Payload size out of bounds ({length} bytes)"})
            return

        raw = self.rfile.read(length)
        try:
            body = json.loads(raw.decode("utf-8"))
        except Exception as exc:
            self._send_json(400, {"ok": False, "error": f"Invalid JSON: {exc}"})
            return
        if not isinstance(body, dict):
            self._send_json(400, {"ok": False, "error": "Expected top-level JSON object"})
            return

        written = []
        tuning_count = 0
        mixes_count = 0

        tuning = body.get("tuning")
        if tuning is not None:
            if not isinstance(tuning, dict) or not isinstance(tuning.get("values"), dict):
                self._send_json(400, {"ok": False, "error": "'tuning' must be an object with a 'values' dict"})
                return
            clean_values = {}
            for k, v in tuning["values"].items():
                if isinstance(k, str) and isinstance(v, (int, float)) and not isinstance(v, bool):
                    clean_values[k] = round(float(v), 4)
            atomic_write_json(TUNING_FILE, {"version": 1, "values": clean_values})
            tuning_count = len(clean_values)
            written.append("godot-proto/data/dev_tuning.json")

        smoke_mixes = body.get("smoke_mixes")
        if smoke_mixes is not None:
            if not isinstance(smoke_mixes, dict) or not isinstance(smoke_mixes.get("mixes"), list):
                self._send_json(400, {"ok": False, "error": "'smoke_mixes' must be an object with a 'mixes' list"})
                return
            mixes_list = [m for m in smoke_mixes["mixes"] if isinstance(m, dict)]
            mixes_count = len(mixes_list)
            if mixes_count > 0 or SMOKE_FILE.exists():
                atomic_write_json(SMOKE_FILE, {"version": 1, "mixes": mixes_list})
                written.append(f"godot-proto/data/{SMOKE_FILE.name}")

        if not written:
            self._send_json(400, {"ok": False, "error": "No tuning or smoke_mixes payload provided"})
            return

        device = str(body.get("device", "unknown"))
        saved_at = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        info = git_info()
        self.log_message(
            "Synced from %s -> %s (tuning=%d, mixes=%d)",
            device, ", ".join(written), tuning_count, mixes_count,
        )
        self._send_json(200, {
            "ok": True,
            "written": written,
            "tuning_count": tuning_count,
            "mixes_count": mixes_count,
            "saved_at": saved_at,
            "branch": info["branch"],
            "head": info["head"],
            "git_status": info["status"],
            "git_diff_stat": info["diff_stat"],
        })


def main() -> None:
    parser = argparse.ArgumentParser(description="Driftguy Tailscale Dev Sync server")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8791)
    args = parser.parse_args()
    server = http.server.ThreadingHTTPServer((args.host, args.port), DevSyncHandler)
    sys.stderr.write(f"[dev-sync] Listening on http://{args.host}:{args.port} (repo: {REPO_DIR})\n")
    sys.stderr.flush()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
