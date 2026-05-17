#!/usr/bin/env bash
# Extract embedded subtitle tracks from a video into .srt (and .vtt) files.
# Usage: extract-subs.sh <input> [out_prefix]
#   With no track index it lists tracks, then extracts each text-based track.
set -euo pipefail

INPUT="${1:?usage: extract-subs.sh <input> [out_prefix]}"
PREFIX="${2:-${INPUT%.*}}"

command -v ffmpeg >/dev/null || { echo "ffmpeg not found on PATH" >&2; exit 1; }
command -v ffprobe >/dev/null || { echo "ffprobe not found on PATH" >&2; exit 1; }
[ -f "$INPUT" ] || { echo "input not found: $INPUT" >&2; exit 1; }

# List subtitle streams: index|codec|language
mapfile -t SUBS < <(ffprobe -v error -select_streams s \
  -show_entries stream=index:stream_tags=language \
  -of csv=p=0 "$INPUT" 2>/dev/null || true)

if [ "${#SUBS[@]}" -eq 0 ]; then
  echo "No embedded subtitle tracks found in $INPUT." >&2
  echo "(For burned-in or audio-only sources, subtitles must be transcribed separately.)" >&2
  exit 0
fi

i=0
for row in "${SUBS[@]}"; do
  IDX="${row%%,*}"
  LANG="${row#*,}"; [ "$LANG" = "$row" ] && LANG="und"
  [ -z "$LANG" ] && LANG="und"
  SRT="${PREFIX}.${LANG}.${i}.srt"
  VTT="${PREFIX}.${LANG}.${i}.vtt"
  echo "→ track #${IDX} (${LANG}) → ${SRT}" >&2
  # Map by absolute stream index; convert to SRT and WebVTT.
  ffmpeg -y -i "$INPUT" -map "0:${IDX}" "$SRT" -loglevel error || { echo "  (track not text-based, skipped)" >&2; i=$((i+1)); continue; }
  ffmpeg -y -i "$SRT" "$VTT" -loglevel error || true
  i=$((i + 1))
done

echo "✓ extracted ${i} subtitle track(s)"
