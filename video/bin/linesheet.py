#!/usr/bin/env python3
"""Contact sheet of a scene as it will be cut, each frame labelled with the
line and words being spoken then:  linesheet.py SCENE [EVERY=1.3]
-> work/chk/SCENE.png   (words from work/words.txt, see script/word_times.py)"""
import importlib.util, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location('asm', os.path.join(V, 'bin', 'assemble.py'))
asm = importlib.util.module_from_spec(spec); spec.loader.exec_module(asm)
scene = sys.argv[1]; every = float(sys.argv[2]) if len(sys.argv) > 2 else 1.3
words = {}
for ln in open(os.path.join(V, 'work', 'words.txt')):
    lid, dur, *ws = ln.split()
    words[lid] = (float(dur[1:-1]), [(w.rsplit('@', 1)[0], float(w.rsplit('@', 1)[1])) for w in ws])
src = os.path.join(V, 'work', 'rec', scene + '.mp4')
marks = asm.cues(scene); t0, spans = asm.keep_spans(marks, asm.probe_dur(src))
total = sum(b - a for a, b in spans)
lines = [(asm.to_output(t - t0, spans), m.split()[1]) for t, m in marks if m.startswith('line ')]
def source(o):
    for a, b in spans:
        if o <= b - a: return a + o
        o -= b - a
    return spans[-1][1] - 0.05
def label(o):
    cur = [x for x in lines if x[0] <= o]
    if not cur: return 'lead-in'
    s, lid = cur[-1]; into = o - s; dur, ws = words.get(lid, (0, []))
    said = ' '.join(w for w, t in ws if into - every < t <= into) if into < dur else '(pause)'
    return f'{lid[2:]} {into:.1f}: {said}'
times, o = [], 0.1
while o < total: times.append(o); o += every
with tempfile.TemporaryDirectory() as tmp:
    def grab(k):
        f = os.path.join(tmp, f'{k:03d}.png')
        subprocess.run(['ffmpeg', '-v', 'error', '-threads', '1', '-ss', f'{source(times[k]):.2f}', '-i', src, '-frames:v', '1',
                        '-vf', 'scale=620:-1', f], check=True)
        subprocess.run(['convert', f, '-background', 'black', '-fill', 'yellow', '-pointsize', '17', '-gravity', 'NorthWest',
                        '-splice', '0x24', '-annotate', '+4+2', label(times[k]).replace('%', '%%'), f], check=True)
        return f
    with ThreadPoolExecutor(4) as ex: frames = list(ex.map(grab, range(len(times))))
    out = os.path.join(V, 'work', 'chk', scene + '.png')
    subprocess.run(['montage', *frames, '-tile', '4x', '-geometry', '+4+4', out], check=True)
over = [f'{b[1]} starts {b[0]:.1f}, line before ends {a[0] + words.get(a[1], (0,))[0]:.1f}' for a, b in zip(lines, lines[1:])
        if a[0] + words.get(a[1], (0,))[0] > b[0] + 0.05]
gaps = [f'{a[1]}: {b[0] - a[0] - words[a[1]][0]:.1f}s' for a, b in zip(lines, lines[1:]) if a[1] in words and b[0] - a[0] - words[a[1]][0] > 1.2]
print(f'{scene}: {total:.1f}s, {len(frames)} frames', '| OVERLAP ' + '; '.join(over) if over else '', '| long pauses after ' + ', '.join(gaps) if gaps else '')
