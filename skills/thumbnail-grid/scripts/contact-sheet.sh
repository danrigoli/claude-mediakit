#!/usr/bin/env bash
# Build a thumbnail contact sheet (tiled grid of frames) from a video.
# Usage: contact-sheet.sh <input> [output.png] [cols] [rows]
set -euo pipefail

INPUT="${1:?usage: contact-sheet.sh <input> [output.png] [cols] [rows]}"
OUT="${2:-contact-sheet.png}"
COLS="${3:-4}"
ROWS="${4:-3}"

command -v ffmpeg >/dev/null || { echo "ffmpeg not found on PATH" >&2; exit 1; }
command -v ffprobe >/dev/null || { echo "ffprobe not found on PATH" >&2; exit 1; }
[ -f "$INPUT" ] || { echo "input not found: $INPUT" >&2; exit 1; }

TILES=$((COLS * ROWS))
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$INPUT" | head -1)
DUR=${DUR%.*}
[ -z "$DUR" ] || [ "$DUR" -le 0 ] 2>/dev/null && DUR=1

# Sample one frame per (duration / tiles) so frames are spread evenly across the video.
STEP=$(awk -v d="$DUR" -v t="$TILES" 'BEGIN{ s=d/t; if (s<=0) s=1; print s }')
FPS=$(awk -v s="$STEP" 'BEGIN{ printf "%.6f", 1.0/s }')

echo "→ ${COLS}x${ROWS} grid from a ${DUR}s video (1 frame / ${STEP}s)" >&2
ffmpeg -y -i "$INPUT" \
  -vf "fps=${FPS},scale=320:-1,tile=${COLS}x${ROWS}" \
  -frames:v 1 "$OUT" -loglevel error

echo "✓ contact sheet: $OUT"
