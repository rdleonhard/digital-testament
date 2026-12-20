#!/usr/bin/env python3
import subprocess, imageio_ffmpeg, os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
FF = imageio_ffmpeg.get_ffmpeg_exe()

# ambient score: open-fifth drone (D2 A2 D3 A3) + faint shimmer, slow
# tremolo, reverb, low-pass, long fades. Regenerated if missing.
if not os.path.exists("music.wav"):
    subprocess.run([FF, "-y",
        "-f", "lavfi", "-i", "sine=frequency=73.42:duration=79",
        "-f", "lavfi", "-i", "sine=frequency=110.00:duration=79",
        "-f", "lavfi", "-i", "sine=frequency=146.83:duration=79",
        "-f", "lavfi", "-i", "sine=frequency=220.00:duration=79",
        "-f", "lavfi", "-i", "sine=frequency=587.33:duration=79",
        "-filter_complex",
        "[0]volume=0.9[a];[1]volume=0.7[b];[2]volume=0.55[c];[3]volume=0.3[d];"
        "[4]volume=0.07[e];[a][b][c][d][e]amix=inputs=5:normalize=0,"
        "tremolo=f=0.1:d=0.3,aecho=0.8:0.88:900:0.28,lowpass=f=1100,"
        "afade=t=in:st=0:d=4,afade=t=out:st=72:d=7,volume=0.42",
        "-ar", "44100", "music.wav"], capture_output=True)

D = [7.0, 5.6, 11.2, 9.6, 11.2, 7.8, 9.4, 11.2, 6.4]   # scene durations
T = 0.7                                                  # crossfade length
N = len(D)
FPS = 30

# inputs: 9 stills, 9 narration clips, 1 music
inp = []
for s in range(1, N + 1):
    inp += ["-loop", "1", "-t", str(D[s - 1]), "-i", f"s{s}.png"]
for s in range(1, N + 1):
    inp += ["-i", f"vo{s}.aiff"]
inp += ["-i", "music.wav"]
VO0 = N            # first narration input index
MUS = 2 * N        # music input index

fc = []
# per-scene gentle zoom (alternating direction), supersampled lightly to smooth
for i in range(N):
    frames = int(D[i] * FPS)
    if i % 2 == 0:
        z = "z='min(1.0+0.00035*on,1.055)'"
    else:
        z = "z='if(lte(on,1),1.055,max(1.055-0.00035*on,1.0))'"
    fc.append(
        f"[{i}:v]scale=2048:1152,zoompan={z}:x='iw/2-(iw/zoom/2)':"
        f"y='ih/2-(ih/zoom/2)':d={frames}:fps={FPS}:s=1920x1080,"
        f"setsar=1,format=yuv420p[v{i}]")

# chain xfades
prev = "v0"
acc = D[0]
for i in range(1, N):
    off = acc - T
    out = f"x{i}" if i < N - 1 else "vout"
    fc.append(f"[{prev}][v{i}]xfade=transition=fade:duration={T}:"
              f"offset={off:.3f}[{out}]")
    prev = out
    acc = acc + D[i] - T
total = acc

# narration placed at each scene's start (+0.4s settle)
starts = []
s0 = 0.0
cum = 0.0
for i in range(N):
    start = cum - i * T
    starts.append(max(0.0, start))
    cum += D[i]
alabels = []
for i in range(N):
    delay = int((starts[i] + 0.4) * 1000)
    fc.append(f"[{VO0+i}:a]adelay={delay}|{delay},volume=1.6[a{i}]")
    alabels.append(f"[a{i}]")
fc.append(f"[{MUS}:a]volume=1.0[mus]")
amix_in = "".join(alabels) + "[mus]"
fc.append(f"{amix_in}amix=inputs={N+1}:normalize=0:dropout_transition=0,"
          f"alimiter=limit=0.95,aresample=44100[aout]")

cmd = [FF, "-y"] + inp + [
    "-filter_complex", ";".join(fc),
    "-map", "[vout]", "-map", "[aout]",
    "-t", f"{total:.2f}",
    "-c:v", "libx264", "-preset", "veryfast", "-crf", "20",
    "-pix_fmt", "yuv420p", "-movflags", "+faststart",
    "-c:a", "aac", "-b:a", "192k",
    "testator-zero.mp4"]
print("timeline total: %.1fs · scenes %d" % (total, N))
r = subprocess.run(cmd, capture_output=True, text=True)
print("exit", r.returncode)
if r.returncode != 0:
    print(r.stderr[-1500:])
