#!/usr/bin/env python3
"""Remove steady room noise (HVAC rumble, hiss) from a whole voice take.

  denoise.py IN OUT [STRENGTH]      STRENGTH 0..1, default 0.85

Two 80 Hz high-pass passes take out rumble, then spectral gating (noisereduce,
stationary mode) learns the noise from the take's own quietest frames (those
below the 15th-percentile level + 3 dB) and removes that much of it. Working on
the whole take before it is cut into lines means the noise stops being heard
switching on and off between lines. Writes 48 kHz mono 24-bit WAV.
"""
import subprocess, sys
import numpy as np

SR = 48000


def load(path):
    out = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', str(SR),
                          '-af', 'highpass=f=80,highpass=f=80', '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype=np.float32).copy()


def main():
    src, dst = sys.argv[1], sys.argv[2]
    prop = float(sys.argv[3]) if len(sys.argv) > 3 else 0.85
    import noisereduce as nr
    a = load(src)
    hop = int(SR * 0.05)
    n = len(a) // hop
    frames = a[:n * hop].reshape(n, hop)
    db = 20 * np.log10(np.sqrt((frames ** 2).mean(1)) + 1e-9)
    quiet = frames[db <= np.percentile(db, 15) + 3].reshape(-1)
    if len(quiet) < SR // 2:          # too little silence to learn from: use the quietest half second
        quiet = frames[np.argsort(db)[:max(10, SR // 2 // hop)]].reshape(-1)
    out = nr.reduce_noise(y=a, sr=SR, y_noise=quiet, stationary=True, prop_decrease=prop,
                          n_fft=2048, freq_mask_smooth_hz=300, time_mask_smooth_ms=60)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-',
                    '-c:a', 'pcm_s24le', dst], input=out.astype(np.float32).tobytes(), check=True)


if __name__ == '__main__':
    main()
