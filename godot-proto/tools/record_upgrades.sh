#!/usr/bin/env bash
# Records the looping pictures on the upgrade cards into art/upgrades/<id>.ogv.
#
#   tools/record_upgrades.sh [id ...]     every upgrade if none is named
#
# Run it after changing how an upgrade looks or works. It needs a display (a
# window opens; Xvfb or an X11 session will do) and an ffmpeg with libtheora.
set -euo pipefail
cd "$(dirname "$0")/.."

# A full run is about 3.5 GB of frames, so they go on disk beside the import
# cache rather than in /tmp, which is often held in memory.
mkdir -p .godot
frames=$(mktemp -d "$PWD/.godot/upgrade_frames.XXXXXX")
trap 'rm -rf "$frames"' EXIT

extra_args=()
if [ "$(uname)" = Linux ]; then
	extra_args+=(--display-driver x11 --disable-vsync)
fi

godot --path . "${extra_args[@]}" --rendering-method forward_plus --audio-driver Dummy --fixed-fps 24 \
	-s res://tools/record_upgrades.gd -- "$frames" "$@"

mkdir -p art/upgrades
for clip in "$frames"/*/; do
	id=$(basename "$clip")
	ffmpeg -v error -y -framerate 24 -i "$clip%04d.png" -vf scale=480:320:flags=lanczos \
		-c:v libtheora -q:v 7 -g 24 -pix_fmt yuv420p -an "art/upgrades/$id.ogv"
	echo "art/upgrades/$id.ogv"
done
