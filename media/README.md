# The explainer film

`testator-zero.mp4` — a 75-second explainer for the Testament Network.
1920×1080, H.264 + AAC, ~13 MB. Narrated (macOS Samantha), scored with an
original ambient drone. Built for YouTube and the repo home page.

Every on-screen metric and every quotation is **real** — the statistics
and the avatar's own words are pulled from the founder's live corpus
(testator #0), not invented for the film.

## Assets
- `testator-zero.mp4` — the film.
- `teaser.gif` — a 4-second autoplay loop for the README (1.9 MB).
- `poster.png` — 1280×720 thumbnail (use as the YouTube thumbnail).

## Reproduce / edit (`src/`)
No proprietary tools — Chrome renders the scenes, macOS `say` narrates,
a static `ffmpeg` assembles.

```sh
# 1. render the 9 scenes (edit copy in scene.html)
for s in $(seq 1 9); do
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    --headless=new --disable-gpu --hide-scrollbars --screenshot=s$s.png \
    --window-size=1920,1080 --virtual-time-budget=4000 \
    "file://$PWD/scene.html?s=$s"
done
# 2. narrate (text in narration.txt) with: say -v Samantha -r 162 -o voN.aiff "..."
# 3. assemble (needs numpy + a static ffmpeg via: pip install imageio-ffmpeg)
python3 build.py        # -> testator-zero.mp4
```

`build.py` holds the timeline (scene durations, 0.7 s crossfades, Ken-Burns
zoom) and the narration/score mix. The music is synthesized inline by
ffmpeg (open-fifth drone, tremolo, reverb, low-pass) — see the music block
in the session history or regenerate from `build.py`'s companion command.

## Narration voice
The voiceover is macOS text-to-speech (Samantha). For a polished release,
re-record the lines in `narration.txt` with a human voice or a premium
neural voice and drop the clips in as `vo1.aiff … vo9.aiff`.
