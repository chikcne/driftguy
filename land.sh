#!/bin/bash
# Land this worktree's committed work on main.
#
# Rebases onto the latest origin/main, checks that the rebased game loads, and
# pushes it to main. The check is skipped when the game's files are the same as
# on main or as already checked: a change to documents alone lands at once.
# Landings on one machine take turns. If another thread still lands first, it
# starts over on top of that thread's work. Never force-pushes. Safe to rerun
# at any point.
#
# Usage: ./land.sh
set -euo pipefail

MAX_ATTEMPTS=5
GODOT_ATTEMPTS=3
SECONDS_FOR_MEMORY_TO_FREE=10
KILLED_BY_SIGKILL=137
KILLED_BY_SIGTERM=143
CHECK_ROOT="${XDG_CACHE_HOME:-$HOME/.cache}/driftguy"
CHECK_DIR=""
CHECKED_GAME=""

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

wait_for_turn() {
  command -v flock >/dev/null || return 0
  exec 9>"$(git rev-parse --git-common-dir)/land.lock"
  flock --nonblock 9 && return
  echo "land: waiting for another landing on this machine to finish." >&2
  flock 9
}

game_files_of() {
  git ls-tree -r "$1" -- godot-proto | grep -v '\.md$' | git hash-object --stdin
}

run_godot() {
  local log="$1" attempt code
  shift
  for ((attempt = 1; attempt <= GODOT_ATTEMPTS; attempt++)); do
    code=0
    godot "$@" >"$log" 2>&1 9>&- || code=$?
    case "$code" in
      "$KILLED_BY_SIGTERM"|"$KILLED_BY_SIGKILL") ;;
      *) return "$code" ;;
    esac
    echo "land: Godot was killed from outside, likely for memory ($attempt/$GODOT_ATTEMPTS)." >&2
    sleep "$SECONDS_FOR_MEMORY_TO_FREE"
  done
  return "$code"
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
  local project log game
  game="$(game_files_of HEAD)"
  if [ "$game" = "$(game_files_of origin/main)" ]; then
    echo "land: load check skipped: no game file differs from main."
    return
  fi
  [ "$game" != "$CHECKED_GAME" ] || return 0
  mkdir -p "$CHECK_ROOT"
  CHECK_DIR="$(mktemp -d "$CHECK_ROOT/land.XXXXXX")"
  git worktree add --quiet --detach "$CHECK_DIR/tree" HEAD
  project="$CHECK_DIR/tree/godot-proto"
  log="$CHECK_DIR/godot.log"
  if ! command -v godot >/dev/null || ! native_library_available "$project"; then
    echo "land: WARNING: load check skipped (needs godot and a sim_accel library for $(uname))." >&2
    remove_check_dir
    return
  fi
  run_godot "$log" --headless --path "$project" --import || die "Godot import failed: $(tail -n 20 "$log")"
  run_godot "$log" --headless --path "$project" --quit || die "Godot failed to start: $(tail -n 20 "$log")"
  if grep -qE "SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load" "$log"; then
    grep -E -A1 "SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load" "$log" | head -n 30 >&2
    die "the game does not load on top of current main. Nothing was pushed. Fix, commit, rerun."
  fi
  CHECKED_GAME="$game"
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
wait_for_turn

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
