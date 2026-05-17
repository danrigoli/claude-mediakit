#!/usr/bin/env bash
# Make a high-quality, size-optimized GIF preview from a video clip.
# Usage: make-gif.sh <input> [output.gif] [start] [duration] [width] [fps]
#   start/duration in seconds (default: from 0, 4s); width px (default 480); fps (default 12)
set -euo pipefail

INPUT="${1:?usage: make-gif.sh <input> [output.gif] [start] [duration] [width] [fps]}"
OUT="${2:-preview.gif}"
START="${3:-0}"
DUR="${4:-4}"
WIDTH="${5:-480}"
FPS="${6:-12}"

command -v ffmpeg >/dev/null || { echo "ffmpeg not found on PATH" >&2; exit 1; }
[ -f "$INPUT" ] || { echo "input not found: $INPUT" >&2; exit 1; }

PALETTE="$(mktemp --suffix=.png)"
trap 'rm -f "$PALETTE"' EXIT

FILTERS="fps=${FPS},scale=${WIDTH}:-1:flags=lanczos"

echo "→ ${DUR}s @ ${FPS}fps, ${WIDTH}px wide, from ${START}s" >&2
# Two-pass palette method yields far better color than a naive single pass.
ffmpeg -y -ss "$START" -t "$DUR" -i "$INPUT" -vf "${FILTERS},palettegen=stats_mode=diff" "$PALETTE" -loglevel error
ffmpeg -y -ss "$START" -t "$DUR" -i "$INPUT" -i "$PALETTE" \
  -lavfi "${FILTERS} [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
  "$OUT" -loglevel error

SIZE=$(du -h "$OUT" | cut -f1)
echo "✓ gif: $OUT (${SIZE})"
