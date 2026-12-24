#!/usr/bin/env python3
"""Word times in the split narration lines, for landing on-screen beats on the
word that names them:  word_times.py PART OF > lines   (e.g. 0 2, for halves)"""
import glob, os, subprocess, sys
import numpy as np
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
from faster_whisper import WhisperModel
k, n = int(sys.argv[1]), int(sys.argv[2])
m = WhisperModel('small.en', device='cpu', compute_type='int8', cpu_threads=2)
for f in sorted(glob.glob(os.path.join(V, 'vo', 'user', 'l_*.wav')))[k::n]:
    pcm = subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    a = np.frombuffer(pcm, np.float32)
    ws = [w for s in m.transcribe(a, language='en', beam_size=1, word_timestamps=True)[0] for w in s.words]
    print(os.path.basename(f)[:-4], f'[{len(a)/16000:.1f}]', ' '.join(f'{w.word.strip()}@{w.start:.1f}' for w in ws), flush=True)
