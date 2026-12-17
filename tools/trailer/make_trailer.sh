#!/bin/sh
# Records every shot of the trailer from the game and cuts them into one MP4. Opens game windows; Git Bash.
# Usage, from the repo root:
#   sh tools/trailer/make_trailer.sh <out.mp4>              record everything (about 10 min), then cut
#   sh tools/trailer/make_trailer.sh <out.mp4> cut          only cut (after editing cut.mjs)
#   sh tools/trailer/make_trailer.sh <out.mp4> cards vs     record these again, then cut
# The recordings (~2 GB) stay in $TRAILER_RAW (default: <temp>/finale_trailer).
set -e
GODOT="${GODOT:-/h/Godot_v4.7.2-stable_win64_console.exe}"
OUT="$1"; shift
RAW=$(cygpath -m "${TRAILER_RAW:-$(cygpath -u "$TEMP")/finale_trailer}")
mkdir -p "$RAW"
SHOTS="$*"; [ -n "$SHOTS" ] || SHOTS="captions cards serve stack burn flow market signature vs town"

if [ "$SHOTS" != "cut" ]; then
	[ ! -e godot/override.cfg ] || { echo "godot/override.cfg already exists: move it away first"; exit 1; }
	trap 'rm -f godot/override.cfg' EXIT INT TERM
	# A real 1920x1080 window (the project opens at 1600x900) and better than default video quality.
	printf '[editor]\n\nmovie_writer/video_quality=0.97\nmovie_writer/mjpeg_quality=0.97\n\n[display]\n\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\nwindow/size/borderless=true\n' > godot/override.cfg
	for s in $SHOTS; do
		echo "recording $s"
		case $s in
			captions) "$GODOT" --path godot --script res://tests/trailer/trailer_cards.gd -- captions "$RAW/captions" > "$RAW/$s.log" 2>&1; continue;;
			cards) SCRIPT=trailer_cards;;
			*) SCRIPT=trailer_shots;;
		esac
		"$GODOT" --path godot --resolution 1920x1080 --fixed-fps 60 --write-movie "$RAW/$s.avi" \
			--script "res://tests/trailer/$SCRIPT.gd" -- "$s" > "$RAW/$s.log" 2>&1
		grep -q 'MARK end' "$RAW/$s.log" || { echo "$s failed, see $RAW/$s.log"; exit 1; }
	done
fi
node tools/trailer/cut.mjs "$RAW" "$RAW/captions" godot/audio/music/Battle_02_Theme.mp3 "$OUT"
