#!/usr/bin/env python3
"""Lay several tunes end to end as one music track for bin/bed.py.

  medley.py OUT.wav LENGTH TUNE [TUNE ...]     each TUNE is FILE:FROM-TO@START

Plays FROM-TO (seconds) of FILE starting at START in the track. Tunes are
matched in loudness, start and stop with short fades, and their tails may ring
under the next one. LENGTH is the track's length; make it at least 3 s longer
than the raw video, or bed.py starts the track again. The tour's list is in
README.md.
"""
import json, re, subprocess, sys
import numpy as np

SR, TARGET = 48000, -20.0


def lufs(x):
    err = subprocess.run(['ffmpeg', '-v', 'info', '-nostats', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                          '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], input=x.tobytes(), capture_output=True, check=True).stderr.decode(errors='replace')
    return float(json.loads(err[err.rindex('{'):err.rindex('}') + 1])['input_i'])


def main():
    dst, length = sys.argv[1], float(sys.argv[2])
    out = np.zeros((int(length * SR), 2), np.float32)
    for spec in sys.argv[3:]:
        m = re.fullmatch(r'(.+):([\d.]+)-([\d.]+)@([\d.]+)', spec) or sys.exit(f'not FILE:FROM-TO@START: {spec}')
        path, a, b, at = m[1], *map(float, m.groups()[1:])
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'],
                             capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).reshape(-1, 2)
        if not (a < b <= len(x) / SR + 0.05 and at + b - a <= length):
            sys.exit(f'{spec}: outside the recording ({len(x) / SR:.2f}s) or the track ({length}s)')
        seg = x[int(a * SR):int(b * SR)].copy()
        gain = TARGET - lufs(seg)
        seg *= 10 ** (gain / 20)
        t = np.arange(len(seg)) / SR
        seg *= np.clip(np.minimum(t / 0.02, (t[-1] - t) / 0.4), 0, 1)[:, None].astype(np.float32)
        i = int(at * SR)
        seg = seg[:len(out) - i]      # rounding can leave one sample too many
        out[i:i + len(seg)] += seg
        print(f'{at:7.2f}-{at + b - a:7.2f}s  {gain:+5.1f} dB  {path}')
    peak = np.abs(out).max()
    if peak > 0.95:
        out *= 0.95 / peak
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'pcm_s24le', dst],
                   input=out.tobytes(), check=True)


if __name__ == '__main__':
    main()
