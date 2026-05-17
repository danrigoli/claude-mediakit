---
name: Thumbnail Grid
description: This skill should be used when the user asks to "make a thumbnail grid", "create a contact sheet", "generate video thumbnails", "make a storyboard of frames", "preview frames from a video", or wants a single image summarizing a video's content. Produces a tiled grid of evenly-spaced frames with ffmpeg.
version: 0.1.0
---

# Thumbnail Grid

Produce a **contact sheet** — a single image tiling evenly-spaced frames sampled across a
video — useful for previewing content, building storyboards, or generating poster grids.

## When to use

Use this skill when a user wants a visual overview of a video as one image: thumbnails, a
contact sheet, a storyboard, or frame previews.

## Workflow

1. Confirm `ffmpeg`/`ffprobe` are available (`ffmpeg -version`).
2. Decide a grid size (default 4×3 = 12 frames). More tiles → denser overview.
3. Run the bundled script; it reads the duration and samples one frame per
   `duration / (cols×rows)` so frames are spread across the whole video:
   ```bash
   "${CLAUDE_PLUGIN_ROOT}/skills/thumbnail-grid/scripts/contact-sheet.sh" INPUT sheet.png 4 3
   ```
4. Report the output path. Offer to adjust grid density or per-tile size if the result is
   too sparse/dense.

## Key details

- The script computes `fps=1/step` from the probed duration so the sampling adapts to any
  video length (a 30s clip and a 2h film both fill the grid).
- Per-tile width defaults to 320px (`scale=320:-1`, aspect preserved). For high-res posters,
  increase it.
- `tile=COLSxROWS` assembles the frames; `-frames:v 1` emits exactly one combined image.

## Resources

- **`scripts/contact-sheet.sh`** — builds an evenly-sampled tiled thumbnail grid (PNG).
