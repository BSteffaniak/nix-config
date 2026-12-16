---
name: video-analyze
description: Extract and view frames from a video to analyze its visual content. Interactive — finds recordings, adapts frame rate to video length, and supports re-extraction at higher detail.
allowed-tools: Bash(ffmpeg:*), Bash(ffprobe:*), Bash(mkdir:*), Bash(ls:*), Bash(find:*), Bash(python3:*), Question(*), Read(*)
---

## User overrides

Follow the [shared user override contract](../_shared/user-overrides.md). This skill's gates describe the default workflow, but a direct, explicit user instruction may change or skip them within the scope the user authorizes. This section takes precedence over conflicting gate or approval language elsewhere in this skill.

## Purpose

Analyze video content by extracting frames and viewing them as images. The skill
locates a video file — either from a user-specified path or by finding the
most recent screen recording — extracts frames at an adaptive frame rate tuned
to the video's duration, and presents them for visual inspection. When more
detail is needed for a specific segment, frames can be re-extracted at a higher
frame rate or for a narrower time range. Designed to work seamlessly within an
existing conversation without unnecessary interruptions.

## Prerequisites

- **ffmpeg** and **ffprobe** must be available on `$PATH`.
- If they are not installed but `nix` is available, use `nix shell` to make them available:
  ```bash
  # Check availability
  command -v ffmpeg || command -v nix
  ```
  If ffmpeg is missing but nix is present, prefix all ffmpeg/ffprobe commands with:
  ```bash
  nix shell nixpkgs#ffmpeg -c <command>
  ```
- The Read tool must support image files (JPEG) for displaying extracted frames.

## Steps

### 1. Locate the video

Parse the user's request to determine the video source. There are three modes:

#### Explicit path

If the user provides a file path, use it directly. Verify it exists:

```bash
ls -la "/path/to/video.mp4"
```

#### Tool/source hint

If the user mentions a recording tool or source (e.g., "latest screen
recording", "latest obs"), map it to search directories:

| Hint                                        | macOS paths                            | Linux paths             |
| ------------------------------------------- | -------------------------------------- | ----------------------- |
| Default / "screen recording" / "screenshot" | `~/Desktop`, `~/Movies`                | `~/Videos`              |
| "quicktime"                                 | `~/Desktop`, `~/Movies`, `~/Documents` | —                       |
| "obs"                                       | `~/Movies`                             | `~/Videos`              |
| Generic / no hint                           | `~/Desktop`, `~/Movies`, `~/Documents` | `~/Videos`, `~/Desktop` |

Search for the most recent video file in the resolved directories. Use `python3`
for cross-platform compatibility (handles spaces in filenames, works on both
macOS and Linux):

```bash
find ~/Desktop ~/Movies -maxdepth 2 \
  \( -name "*.mov" -o -name "*.mp4" -o -name "*.mkv" -o -name "*.webm" -o -name "*.avi" \) \
  -type f -print0 | xargs -0 python3 -c "
import os, sys
files = sys.argv[1:]
entries = [(os.path.getmtime(f), f) for f in files]
entries.sort(reverse=True)
for mtime, path in entries[:5]:
    print(f'{mtime} {path}')
"
```

**Do not use `stat -f` or `find -printf`** — `stat -f '%m'` produces
filesystem metadata (not file mtime) when combined with `find -exec` on macOS,
and `-printf` is a GNU extension unavailable on macOS. The `python3 +
os.path.getmtime()` approach is reliable on all platforms.

#### Disambiguation

- If exactly **one** candidate is found, use it without asking.
- If **multiple** candidates are found, present the top 5 by modification time using the Question tool and let the user pick.
- If **no** candidates are found, ask the user for an explicit path.

#### Time range parsing

If the user specifies a time range (e.g., "first 10 seconds", "from 1:30 to
2:00", "last 30 seconds"), parse it and store for use in Step 4. Use `python3`
for robust parsing:

```bash
python3 -c "
# Parse natural language time ranges into ffmpeg -ss and -t values
# Examples:
#   'first 10 seconds' -> ss=0, t=10
#   'from 1:30 to 2:00' -> ss=90, t=30
#   'last 30 seconds' -> requires video duration, ss=duration-30, t=30
"
```

### 2. Probe video metadata

Get the video's duration, native frame rate, resolution, and codec using
`ffprobe`:

```bash
ffprobe -v quiet -print_format json -show_format -show_streams "/path/to/video.mp4"
```

Extract the key values:

```bash
# Duration in seconds (float)
ffprobe -v quiet -show_entries format=duration -of csv=p=0 "/path/to/video.mp4"

# Native FPS (as a fraction, e.g., "30/1")
ffprobe -v quiet -select_streams v:0 -show_entries stream=r_frame_rate -of csv=p=0 "/path/to/video.mp4"

# Resolution
ffprobe -v quiet -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "/path/to/video.mp4"
```

Report the metadata to the user concisely:

```
Video: recording-2026-03-24.mov
Duration: 45.2s | FPS: 30 | Resolution: 1920x1080 | Codec: h264
```

If the user specified "last N seconds" in their time range, the duration is
needed to compute the start offset — calculate it here.

### 3. Calculate initial frame rate

Choose an extraction frame rate based on the **effective duration** — the time
range being extracted (which may be the full video or a user-specified segment):

| Effective duration     | Extraction FPS           |
| ---------------------- | ------------------------ |
| < 1 second             | Native FPS (every frame) |
| 1–5 seconds            | 10 fps                   |
| 5–30 seconds           | 5 fps                    |
| 30 seconds – 2 minutes | 3 fps                    |
| 2–10 minutes           | 2 fps                    |
| > 10 minutes           | 1 fps                    |

**Constraints:**

- **Long clips**: Allow fractional fps to cover the whole range in 200 frames.
- **Ceiling**: Never exceed the video's native fps.
- **Frame count sanity check**: If the calculated fps would produce more than 200 frames, reduce fps until the frame count is ≤ 200. This prevents overwhelming the context with too many images on the initial pass.

#### Image quality tiers

Frame resolution and compression are adaptive — tied to how many frames are
being extracted. More frames means smaller, more compressed images. Fewer frames
allows higher fidelity. This keeps total context size manageable and avoids
hitting the **2000px API limit** (the model rejects images where any dimension
exceeds 2000px in many-image requests).

**Resolution tiers** (based on expected frame count):

| Frame count | Max dimension (px) | Rationale                                |
| ----------- | ------------------ | ---------------------------------------- |
| 1–10        | 1600               | Few frames — maximize readable detail    |
| 11–30       | 1200               | Moderate count — still very readable     |
| 31–80       | 800                | Many frames — shrink to stay efficient   |
| 81–200      | 600                | Lots of frames — thumbnails for scanning |

**Hard ceiling**: 2000px on any dimension, regardless of frame count. This is an
API constraint that must never be violated.

**JPEG quality tiers** (ffmpeg `-q:v` scale: 2 = best, 31 = worst):

| Pass type                       | `-q:v` value | Typical file size | When used                       |
| ------------------------------- | ------------ | ----------------- | ------------------------------- |
| Initial scan                    | 5            | ~100–300 KB       | Default first extraction        |
| Detail re-extract (time range)  | 3            | ~200–500 KB       | Zooming into a segment          |
| Full detail (user requests max) | 2            | ~300–800 KB       | Explicit "high quality" request |

**Why JPEG instead of PNG?** Screen recording PNGs are typically 2–5 MB each.
At 100+ frames, that's hundreds of megabytes flowing through context. JPEG at
quality 5 is visually indistinguishable for screen content analysis and 10–20x
smaller.

#### Combined calculation

Use `python3` to compute fps, frame count, max dimension, and quality together:

```bash
python3 -c "
import math
from fractions import Fraction
duration = 45.2  # effective duration in seconds
native_fps = 30
pass_type = 'initial'  # 'initial', 'detail', or 'full'

# --- FPS tiers ---
if duration < 1:
    fps = native_fps
elif duration <= 5:
    fps = 10
elif duration <= 30:
    fps = 5
elif duration <= 120:
    fps = 3
elif duration <= 600:
    fps = 2
else:
    fps = 1

# Use a positive duration and a known positive rate (e.g. '30000/1001').
duration = Fraction(str(duration))
native_fps = Fraction(str(native_fps))
if duration <= 0 or native_fps <= 0:
    raise ValueError('Check duration and frame rate before extracting')
fps = min(fps, native_fps, 200 / duration)
frame_count = math.ceil(duration * fps)

# --- Resolution tiers ---
if frame_count <= 10:
    max_dim = 1600
elif frame_count <= 30:
    max_dim = 1200
elif frame_count <= 80:
    max_dim = 800
else:
    max_dim = 600

# Hard ceiling: API rejects >2000px in many-image requests
max_dim = min(max_dim, 2000)

# --- Quality tiers ---
quality = {'initial': 5, 'detail': 3, 'full': 2}[pass_type]

print(f'{fps} {frame_count} {max_dim} {quality}')
"
```

Report the plan:

```
Extracting at 3 fps → ~136 frames
Resolution: scaled to max 600px | Quality: JPEG q=5 (initial scan)
```

### 4. Extract frames

Use a fresh private directory for every extraction. Never reuse a previous
pass based on the path alone. Keep the input, start, duration, rate, size,
quality and output directory together in the report. Set `START` to zero for
the full video, or to the seek offset for a segment. Use the effective duration
and Step 3 values; this example extracts 30 seconds starting at 1:30.

```bash
VIDEO="/path/to/video.mp4"
START=90 DURATION=30 FPS=5 MAX_DIM=600 QUALITY=5
OUT=$(mktemp -d "${TMPDIR:-/tmp}/video-analyze.XXXXXXXX") || exit 1
ffmpeg -nostdin -ss "$START" -i "$VIDEO" -t "$DURATION" \
  -vf "fps=$FPS,scale='min(iw,$MAX_DIM)':'min(ih,$MAX_DIM)':force_original_aspect_ratio=decrease:force_divisible_by=2" \
  -frames:v 200 -q:v "$QUALITY" "$OUT/frame_%04d.jpg"
```

The frame limit guards against rounding. The `min` expressions prevent
upscaling on both axes; `decrease` fits the aspect ratio inside that box and
`force_divisible_by=2` rounds dimensions down to even pixels. Stop on failure
or zero frames. Do not present an incomplete extraction as the full range.

#### Other flags

- `-q:v N` — JPEG quality (2 = best, 31 = worst). Use the quality tier from Step 3.
- `-ss` — Start time in seconds
- `-t` — Duration in seconds
- `frame_%04d.jpg` — Sequential numbered JPEG output

After extraction, count the frames:

```bash
find "$OUT" -name 'frame_*.jpg' -type f | wc -l
```

#### Verify dimensions

**Mandatory safety check** — always verify the first frame's dimensions before
presenting any frames:

```bash
ffprobe -v quiet -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$OUT/frame_0001.jpg"
```

If either dimension exceeds 2000px, the extraction failed to scale correctly. Do
not present the frames. Instead:

1. Set aside the oversized frames
2. Re-extract with an explicitly lower `MAX_DIM` (halve the current value)
3. Re-verify before presenting

This check catches cases where the scale filter was misconfigured, the video has
unusual dimensions, or the ffmpeg version handles the filter differently than
expected.

Report:

```
Extracted 136 frames to /tmp/video-analyze.example/
Covering 0:00 – 0:45.2 at 3 fps | max 600px | JPEG q=5
```

### 5. Present frames

Use the Read tool to display extracted frame images. Frames are already scaled
and compressed during extraction (Step 4) to be within API limits, so they can
be sent through Read safely.

#### Context contamination check

**Before presenting any frames**, check whether the current conversation already
contains frame images from a previous extraction (e.g., from an earlier run of
this skill in the same session). Old frames may have been extracted at full
resolution before the scale filter was applied, and those oversized images
persist in the conversation context — they are re-sent to the API with every
message and will trigger the 2000px rejection error even if the new frames are
correctly sized.

If the conversation already contains frame images from a prior extraction:

- **Warn the user** that old oversized frames in the conversation history may cause API errors
- **Recommend starting a new conversation** for the video analysis, since images cannot be removed from conversation history
- Do not proceed with presenting new frames in the same conversation if old oversized frames are present — the API will reject the entire message regardless of how correct the new frames are

Adapt the presentation strategy to the number of frames:

#### Few frames (≤ 20)

Show all frames at once. Read each JPEG file:

```
Read frame_0001.jpg through frame_0020.jpg
```

#### Moderate frames (21–50)

Show in batches of ~15 frames. After each batch, briefly describe what's visible
and continue to the next batch. No need to ask — just proceed through all
batches.

#### Many frames (> 50)

Show a representative sample to avoid context overload:

1. First ~10 frames (beginning of video)
2. ~10 evenly spaced frames from the middle
3. Last ~10 frames (end of video)

After showing the sample, note which frames were shown and which were skipped:

```
Showed 30 of 136 frames (sampled). Frames cover 0:00–0:45.
To see a specific segment in detail, ask for a time range (e.g., "show me 0:10 to 0:20").
```

#### Presentation format

For each frame or batch, note the approximate timestamp:

```
Frame 15 (~1:32.80):
[Read frame_0015.jpg]
```

Use `python3` to calculate timestamps from frame numbers:

```bash
python3 -c "
from fractions import Fraction
frame_num = 15
start = 90  # actual -ss in seconds; zero for full video
fps = Fraction('5')  # actual filter rate, including fractions
timestamp = start + float((frame_num - 1) / fps)
minutes = int(timestamp // 60)
seconds = timestamp % 60
print(f'{minutes}:{seconds:05.2f}')
"
```

### 6. Analyze and optionally re-extract

After presenting frames, the user can:

#### Ask questions about the video content

Answer based on what's visible in the extracted frames. Reference specific
frames and timestamps when describing visual content.

#### Request higher detail for a time range

If the user wants to see a specific segment more closely:

1. Parse the requested time range
2. Recalculate fps using the duration tiers from Step 3, but applied to the **segment duration** (shorter segments get higher fps)
3. Recalculate resolution and quality using `pass_type = 'detail'` — this gives higher JPEG quality (`-q:v 3`) and the resolution tier is based on the new (smaller) frame count, so images will typically be larger and sharper
4. Repeat Step 4 in a fresh directory. For 0:10–0:15 use `START=10 DURATION=5 FPS=10 MAX_DIM=800 QUALITY=3` if native fps allows.
5. Present using Step 5 and label times relative to the original video.

#### Request full re-extract at higher fps

If the user wants the entire video at higher detail:

1. Warn if this will produce a large number of frames (> 100)
2. Use the Question tool to confirm if > 200 frames would be generated
3. Use `pass_type = 'detail'` for quality, but keep the resolution tier based on the actual frame count (many frames still means smaller images)
4. Repeat Step 4 at the requested rate capped by native fps. Only after confirmation, increase `-frames:v` to the expected count for this pass.
5. Present using the same adaptive strategy from Step 5

#### Full detail mode

If the user explicitly asks for maximum quality on a small number of frames
(e.g., "show me frame 45 at full resolution"):

1. Use `pass_type = 'full'` — JPEG quality 2, max dimension 1600px
2. Only allow this for ≤ 10 frames at a time to stay within API limits
3. If the user requests full detail on many frames, warn that this may hit context limits and suggest narrowing the range

#### This step loops

Continue responding to questions and re-extraction requests until the user moves
on to other work. The skill does not need an explicit "done" signal — it
integrates naturally into the conversation flow.

## Rules

- **Minimize interruptions.** Only use the Question tool when genuinely ambiguous (multiple video candidates, confirmation for large re-extractions). If the user's intent is clear, proceed directly. This skill should integrate into an existing conversation without breaking flow.
- **Never exceed native fps.** Do not extract more frames per second than the video actually has. Cap extraction fps at the native frame rate.
- **Respect the 2000px API limit.** The model rejects images where **either width or height** exceeds 2000px in many-image requests. Always use the Step 4 scale filter in ffmpeg to constrain both dimensions. The resolution tiers in Step 3 are designed to stay well under this ceiling — never bypass them. After extraction, always verify the first frame's dimensions with ffprobe before presenting any frames.
- **Beware context contamination.** Images from previous frame extractions persist in the conversation history and are re-sent to the API with every message. If an earlier extraction in the same conversation produced oversized frames (e.g., before the scale filter was applied), those old images will cause API rejections regardless of how correct the new frames are. When this happens, advise the user to start a fresh conversation. There is no way to remove images from conversation history.
- **Frame count and image size awareness.** Be mindful of both the number of frames and their individual size. More than 200 frames in a single pass degrades context quality. Use the adaptive resolution and quality tiers from Step 3: more frames = smaller, more compressed images. Fewer frames = larger, sharper images. Use sampling and batching in Step 5 to stay within reasonable limits.
- **JPEG by default, enhance only when needed.** Use JPEG output for all extractions. Initial scans use quality 5, detail passes use quality 3, and full detail uses quality 2. Never use PNG unless the user explicitly requests lossless output and is extracting very few frames (≤ 5).
- **Cross-platform commands.** Use `python3` for date math, timestamp calculations, and file discovery (via `os.path.getmtime`). Do not use `stat -f` (broken with `find -exec` on macOS) or `find -printf` (GNU-only). The `python3` + `find -print0` + `xargs -0` pattern is reliable on all platforms.
- **No hardcoded paths.** Derive search directories from the tool/source hint and the OS. Never hardcode user-specific directory paths.
- **Temp directory hygiene.** Always report the temp directory path so the user knows where frames are stored. Do not auto-delete the directory — the user may want to reference the frames later. Never mix outputs from different passes.
- **Time ranges are natural language.** Accept human-friendly time specifications ("first 10 seconds", "from 1:30 to 2:00", "the part where the error appears around 0:45") and convert them to precise ffmpeg flags. When a description is vague ("around 0:45"), add padding (e.g., ±5 seconds).
- **Nix fallback for ffmpeg.** If ffmpeg/ffprobe are not on `$PATH` but `nix` is available, transparently prefix commands with `nix shell nixpkgs#ffmpeg -c`. Check once at the start and apply consistently.
- **Report what you see.** When describing frame content, be specific and reference frame numbers and timestamps. Do not fabricate details that aren't visible in the frames.
