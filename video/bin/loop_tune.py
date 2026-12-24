#!/usr/bin/env python3
"""Repeat a tune without an audible join, for a video longer than the tune.

  loop_tune.py IN OUT.wav A-B [A-B ...]

Plays the given spans (seconds) of IN back to back with a 30 ms crossfade. Pick
the joins in the lull just before a strain comes round again, so each repeat
sounds like the player going round once more. Spans for the tour are in README.md.
"""
import subprocess, sys
import numpy as np

SR, FADE = 48000, 0.03


def main():
    src, dst, spans = sys.argv[1], sys.argv[2], [tuple(map(float, s.split('-'))) for s in sys.argv[3:]]
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', src, '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).reshape(-1, 2)
    n = int(FADE * SR)
    up = np.sqrt(np.linspace(0, 1, n))[:, None]
    out = np.zeros((0, 2), np.float32)
    for a, b in spans:
        if not 0 <= a < b <= len(x) / SR:
            sys.exit(f'span {a}-{b} is outside the tune (0-{len(x) / SR:.2f})')
        # Each span runs FADE past its end, under the start of the next.
        seg = x[int(a * SR):int(b * SR) + n].copy()
        if len(out):
            seg[:n] = seg[:n] * up + out[-n:] * up[::-1]
            out = out[:-n]
            print(f'join at {len(out) / SR:.2f}s')
        out = np.concatenate([out, seg])
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'pcm_s24le', dst],
                   input=out.astype(np.float32).tobytes(), check=True)
    print(f'{dst}: {len(out) / SR:.2f}s')


if __name__ == '__main__':
    main()
