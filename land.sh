#!/bin/bash
# Land this worktree's committed work on main.
#
# Rebases onto the latest origin/main, checks that the rebased game loads, and
# pushes it to main. If another thread lands first, it starts over on top of
# that thread's work. Never force-pushes. Safe to rerun at any point.
#
# Usage: ./land.sh
set -euo pipefail

MAX_ATTEMPTS=5
CHECK_DIR=""

die() {
  echo "land: $*" >&2
  exit 1
}

remove_check_dir() {
  [ -n "$CHECK_DIR" ] || return 0
  git worktree remove --force "$CHECK_DIR/tree" >/dev/null 2>&1 || true
  rm -rf "$CHECK_DIR"
  CHECK_DIR=""
}
trap remove_check_dir EXIT

require_landable_worktree() {
  local git_dir
  git_dir="$(git rev-parse --git-dir)"
  if [ -d "$git_dir/rebase-merge" ] || [ -d "$git_dir/rebase-apply" ]; then
    die "a rebase is in progress. Resolve it, 'git rebase --continue', then rerun."
  fi
  case "$(git branch --show-current)" in
    main|master|production) die "run this from a feature worktree, not from a shared branch." ;;
  esac
  if [ -n "$(git status --porcelain)" ]; then
    git status --short >&2
    die "commit or remove the changes above first."
  fi
}

native_library_available() {
  local platform=linux
  case "$(uname)" in
    Darwin) platform=macos ;;
    MINGW*|MSYS*|CYGWIN*) platform=windows ;;
  esac
  compgen -G "$1/addons/sim_accel/bin/*.$platform.*" >/dev/null
}

# Godot exits 0 even when scripts fail to parse, so its output is what decides.
# A separate checkout tests exactly what is committed and keeps Godot's
# generated files out of the thread's worktree.
check_game_loads() {
  local project log
  CHECK_DIR="$(mktemp -d)"
  git worktree add --quiet --detach "$CHECK_DIR/tree" HEAD
  project="$CHECK_DIR/tree/godot-proto"
  log="$CHECK_DIR/godot.log"
  if ! command -v godot >/dev/null || ! native_library_available "$project"; then
    echo "land: WARNING: load check skipped (needs godot and a sim_accel library for $(uname))." >&2
    remove_check_dir
    return
  fi
  godot --headless --path "$project" --import >"$log" 2>&1 || die "Godot import failed: $(tail -n 20 "$log")"
  godot --headless --path "$project" --quit >"$log" 2>&1 || die "Godot failed to start: $(tail -n 20 "$log")"
  if grep -qE "SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load" "$log"; then
    grep -E -A1 "SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load" "$log" | head -n 30 >&2
    die "the game does not load on top of current main. Nothing was pushed. Fix, commit, rerun."
  fi
  remove_check_dir
}

update_main_checkout() {
  local checkout
  checkout="$(git worktree list --porcelain | sed -n '1s/^worktree //p')"
  if [ "$(git -C "$checkout" branch --show-current)" != main ] ||
    ! git -C "$checkout" merge --ff-only --quiet origin/main; then
    echo "land: WARNING: landed, but the local main checkout at $checkout was not updated." >&2
  fi
}

cd "$(git rev-parse --show-toplevel)"
require_landable_worktree

for ((attempt = 1; attempt <= MAX_ATTEMPTS; attempt++)); do
  git fetch --quiet origin main
  git rebase --quiet origin/main ||
    die "conflict with work already on main. Resolve it keeping both sides' intent, 'git rebase --continue', then rerun."
  base="$(git rev-parse origin/main)"
  if [ "$(git rev-parse HEAD)" = "$base" ]; then
    update_main_checkout
    echo "land: nothing new to land; main is at $(git rev-parse --short HEAD)."
    exit 0
  fi
  check_game_loads
  if git push --quiet origin HEAD:refs/heads/main; then
    git fetch --quiet origin main
    update_main_checkout
    echo "land: landed on main:"
    git log --oneline "$base..HEAD"
    exit 0
  fi
  git fetch --quiet origin main
  [ "$(git rev-parse origin/main)" != "$base" ] || die "push failed and main has not moved; see the error above."
  echo "land: another thread landed first; retrying ($attempt/$MAX_ATTEMPTS)." >&2
done
die "main kept moving for $MAX_ATTEMPTS attempts. Rerun."
