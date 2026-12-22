#!/usr/bin/env python3
"""Contact sheet of a recorded scene: sheet.py SCENE [N=16] -> work/chk/SCENE.png
(frames evenly spaced, each labelled with its time), for a quick look."""
import os, subprocess, sys, tempfile
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
scene = sys.argv[1]; n = int(sys.argv[2]) if len(sys.argv) > 2 else 16
src = sys.argv[3] if len(sys.argv) > 3 else os.path.join(V, 'work', 'rec', scene + '.mp4')
dur = float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', src],
                           capture_output=True, text=True).stdout)
os.makedirs(os.path.join(V, 'work', 'chk'), exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    frames = []
    for i in range(n):
        t = dur * (i + 0.5) / n
        f = os.path.join(tmp, f'{i:03d}.png')
        subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{t:.2f}', '-i', src, '-frames:v', '1', '-vf', 'scale=720:-1', f], check=True)
        subprocess.run(['convert', f, '-gravity', 'NorthWest', '-fill', 'yellow', '-undercolor', 'black', '-pointsize', '22',
                        '-annotate', '+4+4', f'{t:.1f}s', f], check=True)
        frames.append(f)
    out = os.path.join(V, 'work', 'chk', scene + '.png')
    subprocess.run(['montage', *frames, '-tile', '4x', '-geometry', '+4+4', out], check=True)
print(out, f'{dur:.1f}s')
