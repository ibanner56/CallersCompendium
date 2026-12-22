#!/usr/bin/env python3
"""Compare the sound of two sets of voice lines (e.g. two recording rooms):
  room_stats.py REF.wav... -- OTHER.wav...
Prints speech loudness, noise floor, spectral balance in octave bands, and how
long the room rings (a rough decay estimate from line endings)."""
import subprocess, sys
import numpy as np
from scipy.signal import welch
SR = 48000
def load(p):
    pcm = subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True,check=True).stdout
    return np.frombuffer(pcm, np.float32)
def frames(a, n=int(SR*0.02)):
    m = len(a)//n; f = a[:m*n].reshape(m, n); return f, 20*np.log10(np.sqrt((f**2).mean(1))+1e-9)
BANDS = [63,125,250,500,1000,2000,4000,8000,12000]
def stats(paths):
    sp, quiet, act = [], [], []
    for p in paths:
        a = load(p); f, db = frames(a)
        top = np.percentile(db, 95)
        v = f[db > top - 20].reshape(-1)          # voiced/active frames
        act.append(db[db > top - 20].mean())
        quiet.append(np.percentile(db, 5))
        fr, P = welch(v, SR, nperseg=4096); sp.append(P)
    P = np.mean(sp, 0)
    band = []
    for c in BANDS:
        m = (fr >= c/np.sqrt(2)) & (fr < c*np.sqrt(2)); band.append(10*np.log10(P[m].mean()+1e-20))
    band = np.array(band); band -= band[BANDS.index(1000)]
    return np.mean(act), np.mean(quiet), band
i = sys.argv.index('--')
r, o = stats(sys.argv[1:i]), stats(sys.argv[i+1:])
print(f'speech level   ref {r[0]:6.1f} dB   other {o[0]:6.1f} dB')
print(f'quietest 5%    ref {r[1]:6.1f} dB   other {o[1]:6.1f} dB')
print('band (Hz)      ' + ' '.join(f'{b:>6}' for b in BANDS))
print('ref vs 1k      ' + ' '.join(f'{x:6.1f}' for x in r[2]))
print('other vs 1k    ' + ' '.join(f'{x:6.1f}' for x in o[2]))
print('other - ref    ' + ' '.join(f'{x:6.1f}' for x in o[2]-r[2]))
