#!/usr/bin/env python3
"""Transcribe split lines and show them beside the script: check_lines.py LINE_ID..."""
import importlib.util, os, subprocess, sys
import numpy as np
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
spec = importlib.util.spec_from_file_location('narr', os.path.join(V, 'script', 'narration.py'))
n = importlib.util.module_from_spec(spec); spec.loader.exec_module(n)
text = {l: t for *_x, lines in n.PITCH + n.LONG for l, t in lines}
from faster_whisper import WhisperModel
m = WhisperModel('small.en', device='cpu', compute_type='int8')
for lid in sys.argv[1:]:
    pcm = subprocess.run(['ffmpeg', '-v', 'error', '-i', os.path.join(V, 'vo', 'user', lid + '.wav'), '-ac', '1', '-ar', '16000',
                          '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    heard = ' '.join(s.text.strip() for s in m.transcribe(np.frombuffer(pcm, np.float32), language='en', beam_size=5)[0])
    print(f'{lid}\n  script: {text[lid]}\n  heard:  {heard}')
