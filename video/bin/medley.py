#!/usr/bin/env python3
"""Lay several tunes end to end as one music track for bin/bed.py.

  medley.py OUT.wav LENGTH TUNE [TUNE ...]     each TUNE is FILE:FROM-TO[,FROM-TO ...][~RING]@START

Plays FROM-TO (seconds) of FILE starting at START in the track. More spans play
straight on with a 30 ms crossfade, to repeat a verse: leave and land just
before the same note of the melody, or the join will be heard. ~3 makes the
last span ring three times as long (all but its first 0.25 s is stretched), so
land that span on a final chord that is left to die away. Tunes are
matched in loudness, start and stop with short fades, and their tails may ring
under the next one. LENGTH is the track's length; make it at least 3 s longer
than the raw video, or bed.py starts the track again. The tour's list is in
README.md.
"""
import json, re, subprocess, sys
import numpy as np

SR, TARGET, HALF = 48000, -20.0, 720      # HALF: half a crossfade, in samples


def lufs(x):
    err = subprocess.run(['ffmpeg', '-v', 'info', '-nostats', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
                          '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], input=x.tobytes(), capture_output=True, check=True).stderr.decode(errors='replace')
    return float(json.loads(err[err.rindex('{'):err.rindex('}') + 1])['input_i'])


def splice(x, spans):
    out = x[int(spans[0][0] * SR):int(spans[0][1] * SR)].copy()
    ramp = np.linspace(0, np.pi / 2, 2 * HALF, dtype=np.float32)[:, None]
    for (_, leave), (land, end) in zip(spans, spans[1:]):
        i, j = int(leave * SR), int(land * SR)
        tail, head = x[i - HALF:i + HALF], x[j - HALF:j + HALF]
        k = min(len(tail), len(head))
        cross = tail[:k] * np.cos(ramp[:k]) + head[:k] * np.sin(ramp[:k])
        out = np.concatenate([out[:-HALF], cross, x[j + k - HALF:int(end * SR)]])
    return out


def ring_out(seg, keep, factor):
    """Stretch everything after the first `keep` samples, at the same pitch."""
    lead, reach = SR // 10, SR // 100      # rubberband starts softly: feed it a lead-in and drop that part
    cmd = ['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-',
           '-af', f'rubberband=tempo={1 / factor:.6f}:transients=smooth:window=long', '-f', 'f32le', '-']
    tail = np.frombuffer(subprocess.run(cmd, input=seg[keep - lead:].tobytes(), capture_output=True, check=True).stdout,
                         np.float32).reshape(-1, 2)
    want, at = seg[keep - HALF:keep + HALF], int(lead * factor) - HALF
    at = max(range(at - reach, at + reach), key=lambda k: float((want * tail[k:k + 2 * HALF]).sum()))     # in phase
    ramp = np.linspace(0, 1, 2 * HALF, dtype=np.float32)[:, None]
    cross = want * (1 - ramp) + tail[at:at + 2 * HALF] * ramp
    out = np.concatenate([seg[:keep - HALF], cross, tail[at + 2 * HALF:]])
    return out[:keep + int((len(seg) - keep) * factor)]


def main():
    dst, length = sys.argv[1], float(sys.argv[2])
    out = np.zeros((int(length * SR), 2), np.float32)
    for spec in sys.argv[3:]:
        n = r'\d+(?:\.\d+)?'
        m = re.fullmatch(rf'(.+):({n}-{n}(?:,{n}-{n})*)(?:~({n}))?@({n})', spec) or sys.exit(f'not FILE:FROM-TO[,FROM-TO ...][~RING]@START: {spec}')
        path, ring, at = m[1], float(m[3] or 1), float(m[4])
        spans = [tuple(map(float, p.split('-'))) for p in m[2].split(',')]
        held = spans[-1][1] - spans[-1][0] - 0.25      # what ~RING stretches
        dur = sum(b - a for a, b in spans) + held * (ring - 1)
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'],
                             capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).reshape(-1, 2)
        have, half = len(x) / SR, HALF / SR
        if any(b - a < 0.05 for a, b in spans):
            sys.exit(f'{spec}: every span must run forwards, for at least 0.05s')
        if spans[-1][1] > have + 0.05 or any(b + half > have for _, b in spans[:-1]):
            sys.exit(f'{spec}: runs past the end of the recording ({have:.2f}s)')
        if any(a < half for a, _ in spans[1:]):
            sys.exit(f'{spec}: a repeat must start at least {half}s into the recording')
        if m[3] and (held < 0.5 or not 1 < ring <= 4):
            sys.exit(f'{spec}: ~RING must be over 1 and at most 4, on a last span of at least 0.75s')
        if at + dur > length + 1e-6:
            sys.exit(f'{spec}: runs past the end of the track ({length}s)')
        seg = splice(x, spans)
        if m[3]:
            seg = ring_out(seg, len(seg) - int(held * SR), ring)
        gain = TARGET - lufs(seg)
        seg *= 10 ** (gain / 20)
        t = np.arange(len(seg)) / SR
        seg *= np.clip(np.minimum(t / 0.02, (t[-1] - t) / 0.4), 0, 1)[:, None].astype(np.float32)
        i = int(at * SR)
        seg = seg[:len(out) - i]      # rounding can leave one sample too many
        out[i:i + len(seg)] += seg
        print(f'{at:7.2f}-{at + dur:7.2f}s  {gain:+5.1f} dB  {path}')
    peak = np.abs(out).max()
    if peak > 0.95:
        out *= 0.95 / peak
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'pcm_s24le', dst],
                   input=out.tobytes(), check=True)


if __name__ == '__main__':
    main()
