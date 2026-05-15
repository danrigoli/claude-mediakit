---
name: Video to HLS
description: This skill should be used when the user asks to "transcode a video", "convert to HLS", "make a video streamable", "create an adaptive bitrate stream", "generate an m3u8", or wants a video prepared for web playback or sharing. Produces an HLS bitrate ladder plus a faststart MP4 using ffmpeg.
version: 0.1.0
---

# Video to HLS

Convert a source video into adaptive-bitrate **HLS** (an `.m3u8` master playlist with
several quality renditions and `.ts` segments) plus a faststart **MP4** for single-file
sharing. HLS lets players switch quality based on bandwidth and start playback before the
whole file downloads.

## When to use

Use this skill whenever a video needs to be streamed on the web, embedded in a player, or
shared in a way that adapts to connection speed — not just re-encoded to a single file.

## Workflow

1. Confirm `ffmpeg` and `ffprobe` are on PATH (`ffmpeg -version`). If missing, point the
   user to https://ffmpeg.org/download.html.
2. Probe the source so the ladder never upscales:
   ```bash
   ffprobe -v error -select_streams v:0 -show_entries stream=width,height,duration -of json INPUT
   ```
3. Run the bundled script, which builds the ladder, writes `master.m3u8`, and emits a
   faststart MP4:
   ```bash
   "${CLAUDE_PLUGIN_ROOT}/skills/video-to-hls/scripts/transcode-hls.sh" INPUT out
   # custom rungs:
   "${CLAUDE_PLUGIN_ROOT}/skills/video-to-hls/scripts/transcode-hls.sh" INPUT out "720,480"
   ```
4. Report the output: the `master.m3u8` path, the rendition heights produced, and the MP4.
   To play locally, suggest any static server (e.g. `npx serve out`) with an hls.js page, or
   open the MP4 directly.

## Key details

- Always set `-pix_fmt yuv420p` for H.264 web compatibility (many sources decode to a pixel
  format libx264 rejects otherwise).
- Use a fixed GOP (`-g 48 -keyint_min 48 -sc_threshold 0`) so segment boundaries line up
  across renditions — required for clean adaptive switching.
- Default ladder: 1080/720/480/360p; rungs above the source resolution are skipped.
- Default segment length is 6s (`-hls_time 6`), a good general-purpose VOD value.

## Related tooling

For a richer CLI/library and a drag-and-drop web player, the standalone
[`hls-forge`](https://github.com/danrigoli/hls-forge) project does the same job with progress
bars and a typed API: `npx hls-forge transcode INPUT -o out`. Prefer the bundled script for
quick, dependency-free runs inside a session.

## Resources

- **`scripts/transcode-hls.sh`** — builds the HLS ladder + master playlist + faststart MP4.
