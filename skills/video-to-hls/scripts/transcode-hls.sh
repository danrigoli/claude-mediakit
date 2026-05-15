#!/usr/bin/env bash
# Transcode a video into an adaptive-bitrate HLS ladder + a faststart MP4.
# Usage: transcode-hls.sh <input> [out_dir] [heights_csv]
#   heights_csv defaults to "1080,720,480,360"; rungs above the source are skipped.
set -euo pipefail

INPUT="${1:?usage: transcode-hls.sh <input> [out_dir] [heights_csv]}"
OUT="${2:-out}"
HEIGHTS="${3:-1080,720,480,360}"

command -v ffmpeg >/dev/null || { echo "ffmpeg not found on PATH" >&2; exit 1; }
command -v ffprobe >/dev/null || { echo "ffprobe not found on PATH" >&2; exit 1; }
[ -f "$INPUT" ] || { echo "input not found: $INPUT" >&2; exit 1; }

SRC_H=$(ffprobe -v error -select_streams v:0 -show_entries stream=height -of csv=p=0 "$INPUT" | head -1)
mkdir -p "$OUT"

# Sensible video bitrate (kbps) per height.
bitrate_for() {
  case "$1" in
    2160) echo 12000 ;; 1440) echo 8000 ;; 1080) echo 5000 ;;
    720) echo 2800 ;; 480) echo 1400 ;; 360) echo 800 ;; *) echo 800 ;;
  esac
}
audio_for() { [ "$1" -ge 720 ] && echo 128 || echo 96; }

MASTER="$OUT/master.m3u8"
{ echo "#EXTM3U"; echo "#EXT-X-VERSION:3"; } > "$MASTER"

IFS=',' read -ra RUNGS <<< "$HEIGHTS"
made=0
for H in "${RUNGS[@]}"; do
  H=$(echo "$H" | tr -d '[:space:]')
  [ -z "$H" ] && continue
  if [ -n "$SRC_H" ] && [ "$H" -gt "$SRC_H" ]; then
    echo "skip ${H}p (source is ${SRC_H}p)" >&2
    continue
  fi
  VB=$(bitrate_for "$H"); AB=$(audio_for "$H")
  mkdir -p "$OUT/${H}p"
  echo "→ ${H}p (${VB}k)" >&2
  ffmpeg -y -i "$INPUT" -vf "scale=-2:${H}" \
    -c:v libx264 -profile:v main -pix_fmt yuv420p -preset veryfast \
    -b:v "${VB}k" -maxrate "$((VB * 107 / 100))k" -bufsize "$((VB * 2))k" \
    -g 48 -keyint_min 48 -sc_threshold 0 \
    -c:a aac -b:a "${AB}k" -ac 2 \
    -hls_time 6 -hls_playlist_type vod \
    -hls_segment_filename "$OUT/${H}p/seg_%03d.ts" \
    "$OUT/${H}p/stream.m3u8" -loglevel error
  W=$(ffprobe -v error -select_streams v:0 -show_entries stream=width -of csv=p=0 "$OUT/${H}p/stream.m3u8" 2>/dev/null || echo "")
  printf '#EXT-X-STREAM-INF:BANDWIDTH=%d,RESOLUTION=%s\n%s\n' \
    "$(((VB + AB) * 1000))" "${W:+${W}x}${H}" "${H}p/stream.m3u8" >> "$MASTER"
  made=$((made + 1))
done

[ "$made" -gt 0 ] || { echo "no renditions produced" >&2; exit 1; }

# Faststart MP4 for easy single-file sharing.
ffmpeg -y -i "$INPUT" -c:v libx264 -pix_fmt yuv420p -preset veryfast -crf 20 \
  -c:a aac -b:a 192k -movflags +faststart "$OUT/video.mp4" -loglevel error

echo "✓ HLS: $MASTER  (+ $OUT/video.mp4)"
