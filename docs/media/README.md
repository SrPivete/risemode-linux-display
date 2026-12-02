# Demo media

Real-hardware photos and GIFs of the display in operation. These files are used by the README and by the GitHub wiki.

Keep the media honest: real panel, real terminal output, no renders pretending to be the physical device.

## Recommended files

| File | Used in | Target |
|------|---------|--------|
| `demo.gif` | README hero | 720-960 px wide, 6-10 s loop, 12-15 fps, under 8 MB |
| `panel-42.jpg` | README gallery / wiki | 1600 px long edge, under 500 KB |
| `panel-80.jpg` | Threshold blink | 1600 px long edge, under 500 KB |
| `install.png` | Optional terminal shot | 1200 px wide, under 300 KB |

A longer `demo.mp4` can live outside the repo or in a release asset; link it from the wiki instead of embedding a huge GIF.

## Shot list

1. **Hero loop**: panel in a dark room, camera stabilized, showing the real CPU temperature. Capture 6-10 s with the number changing at least once.
2. **Command proof**: terminal beside the panel running `--temp 42 --once`, then the panel showing `42`. This proves the software is driving it.
3. **Threshold blink**: `--threshold 40` or `--heartbeat` for 6-10 s, showing the temp/0 alternation at 1 Hz.
4. **Diagnostics** (optional): `--probe` output, `systemctl status rise-mode-lcd`, or the installer finishing.

Avoid hands, reflections and background clutter. Lock exposure and white balance; the 7-segment display is the subject.

## Convert a clip to GIF

```bash
# simple, good enough
ffmpeg -i demo.mp4 -vf "fps=15,scale=720:-1:flags=lanczos" -loop 0 demo.gif

# better quality/size ratio
gifski --fps 15 --width 720 -o demo.gif demo.mp4
```

Trim dead time before converting. If the GIF exceeds ~8 MB, reduce width/fps or publish an MP4 and link it.

## README usage

Place the hero GIF right after the intro, before "About":

```html
<p align="center">
  <img src="docs/media/demo.gif" alt="Rise Mode Aura Ice display showing the CPU temperature" width="720">
</p>
```

For a still gallery, use a small table:

```markdown
| Panel at 42 C | Threshold blink |
|---------------|-----------------|
| ![42 C](docs/media/panel-42.jpg) | ![Blink](docs/media/panel-80.jpg) |
```

## Wiki usage

GitHub wikis cannot use relative links to the main repository. Use the raw URL:

```markdown
![Display showing 42 C](https://raw.githubusercontent.com/SrPivete/risemode-linux-display/main/docs/media/panel-42.jpg)
```

A dedicated `Gallery` wiki page can hold the hero GIF, stills and a link to a longer video. Keep the README to one hero GIF plus two stills; the wiki can carry the full set.
