#!/usr/bin/env python3
"""Make lines recorded in one room sound like lines recorded in another.

  match_room.py --ref REF.wav... --fix LINE.wav...

Measures the long-term spectrum of the active speech in each set, takes the
difference in 1/3-octave bands (about 100 Hz to 12.7 kHz; flat outside), smooths it, limits it to
+/-MAX_DB, and applies it to each --fix file as a linear-phase EQ (so timing
and transients are untouched). It then matches the active-speech level to the
reference's. The curve is refined over a few passes (measure, correct,
re-measure). The untouched file is kept beside it as <name>.unmatched.wav and
running again starts from that copy, so the result never compounds; a line
re-split by split_takes.py drops that stale copy.
"""
import os, subprocess, sys
import numpy as np
from scipy.signal import welch, firwin2, fftconvolve

SR = 48000
MAX_DB = 6.0
NTAPS = 4097
PASSES = 3


def load(p):
    pcm = subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(pcm, np.float32).astype(np.float64)


def save(p, a):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-',
                    '-c:a', 'pcm_s24le', p], input=a.astype(np.float32).tobytes(), check=True)


def active(a, n=int(SR * 0.02)):
    m = len(a) // n
    f = a[:m * n].reshape(m, n)
    db = 20 * np.log10(np.sqrt((f ** 2).mean(1)) + 1e-9)
    keep = db > np.percentile(db, 95) - 20
    return f[keep].reshape(-1), db[keep].mean()


def spectrum(paths):
    ps, lv = [], []
    for p in paths:
        v, l = active(load(p))
        fr, P = welch(v, SR, nperseg=8192)
        ps.append(P / P.sum()); lv.append(l)
    return fr, np.mean(ps, 0), float(np.mean(lv))


def thirds():
    c = 1000 * 2.0 ** (np.arange(-11, 12) / 3)       # ~80 Hz .. ~12.7 kHz
    return c[(c >= 80) & (c <= 14000)]


def band_db(fr, P, centres):
    out = []
    for c in centres:
        m = (fr >= c / 2 ** (1 / 6)) & (fr < c * 2 ** (1 / 6))
        out.append(10 * np.log10(P[m].mean() + 1e-30))
    return np.array(out)


def main():
    args = sys.argv[1:]
    ref = args[args.index('--ref') + 1:args.index('--fix')]
    fix = args[args.index('--fix') + 1:]
    # A glob such as vo/user/p_*.wav also catches the untouched copies; matching
    # those would overwrite the copy every later run starts from.
    fix = [p for p in fix if not p.endswith('.unmatched.wav')]
    ref = [p for p in ref if not p.endswith('.unmatched.wav')]
    src = {p: (p[:-4] + '.unmatched.wav' if os.path.exists(p[:-4] + '.unmatched.wav') else p) for p in fix}
    fr, Pr, lr = spectrum(ref)
    c = thirds()
    target = band_db(fr, Pr, c)
    orig = {p: load(s) for p, s in src.items()}
    # Flat (0 dB) outside the measured range: no guessing above it, and
    # nothing to gain below it (the voice chain high-passes there).
    f = np.concatenate([[0], c, [min(16000, SR / 2 - 1), SR / 2]]) / (SR / 2)
    f[1] = max(f[1], 1e-4)
    curve = np.zeros(len(c))
    for _ in range(PASSES):
        g = 10 ** (np.concatenate([[0], curve, [0, 0]]) / 20)
        h = firwin2(NTAPS, f, g)
        sp = []
        for a in orig.values():
            v, _ = active(fftconvolve(a, h)[NTAPS // 2: NTAPS // 2 + len(a)])
            fr2, P = welch(v, SR, nperseg=8192); sp.append(P / P.sum())
        diff = target - band_db(fr2, np.mean(sp, 0), c)
        diff -= diff[(c >= 300) & (c <= 3000)].mean()       # level is matched separately
        diff = np.convolve(np.pad(diff, 1, mode='edge'), [0.25, 0.5, 0.25], 'valid')   # smooth
        curve = np.clip(curve + 0.8 * diff, -MAX_DB, MAX_DB)
    g = 10 ** (np.concatenate([[0], curve, [0, 0]]) / 20)
    h = firwin2(NTAPS, f, g)
    print('EQ (Hz: dB) ' + '  '.join(f'{x:.0f}:{d:+.1f}' for x, d in zip(c, curve)))
    for p, s in src.items():
        a = orig[p]
        if s == p:
            save(p[:-4] + '.unmatched.wav', a)
        y = fftconvolve(a, h)[NTAPS // 2: NTAPS // 2 + len(a)]
        _, l0 = active(a)
        _, ly = active(y)
        y *= 10 ** ((lr - ly) / 20)
        peak = np.abs(y).max()
        if peak > 0.97:
            y *= 0.97 / peak
        save(p, y)
        print(f'{os.path.basename(p)}: speech level {l0:+.1f} -> {lr:+.1f} dB')


if __name__ == '__main__':
    main()
