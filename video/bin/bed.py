#!/usr/bin/env python3
"""Lay a ducked music bed under a narrated video.

  bed.py IN.mp4 OUT.mp4 MUSIC [MUSIC...] [--gap-lufs -27] [--duck 10] [--xfade 3]
         [--lift 4] [--polish 1] [--align-end 1]

The voice track is loudness-normalised to -16 LUFS first. The music tracks are
chained with crossfades (looping the list if it is too short) and normalised to
--gap-lufs, the level heard in pauses. Under speech the music drops by --duck dB:
it starts dipping LEAD seconds before each line and comes back up over RELEASE
seconds after it. Pauses shorter than HOLD seconds stay ducked, so the bed does
not pump between sentences. Before the first line and after the last one the bed
is lifted by --lift dB, so the title and end cards get a musical open and close.

--polish: gentle clean-up of the music before it goes under a voice: rumble
high-pass, a small cut in the boxy low mids, a ~3 dB dip around 3 kHz to leave
room for speech, light 2:1 compression to even out plucks, and a short
synthetic stereo room (a mono recording gets width and air).
--voice-room DB: the same room on the voice, DB below the dry voice, plus slight warmth.
--deess DB: split-band de-esser on the voice, at most DB of reduction on s sounds.
--end-at T: end the tune just before the onset nearest T, fading over --end-fade.
--align-end (one music file only): start the tune part-way in, on a strong
onset, so its real ending lands on the end card instead of a fade-out.

The mix is then gain-matched to -16 LUFS integrated with a -1.5 dBTP limiter.
"""
import json, os, subprocess, sys, tempfile
import numpy as np

SR = 48000
FR = 0.02                    # envelope frame, seconds
LEAD, ATTACK, RELEASE, HOLD = 0.25, 0.25, 0.9, 1.4

def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, **kw)
    if r.returncode:
        sys.stderr.write(r.stderr.decode(errors='replace')[-3000:]); sys.exit(r.returncode)
    return r.stdout

def dur(p):
    return float(json.loads(run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'json', p]))['format']['duration'])

def pcm(path, ch, af=None):
    cmd = ['ffmpeg', '-v', 'error', '-i', path, '-vn']
    if af: cmd += ['-af', af]
    cmd += ['-ac', str(ch), '-ar', str(SR), '-f', 'f32le', '-']
    return np.frombuffer(run(cmd), dtype=np.float32).reshape(-1, ch).copy()

def lufs(path, af=None):
    """Integrated loudness, measured (so normalising is a plain gain, no pumping)."""
    f = (af + ',' if af else '') + 'loudnorm=print_format=json'
    err = subprocess.run(['ffmpeg', '-v', 'info', '-nostats', '-i', path, '-vn', '-af', f, '-f', 'null', '-'],
                         capture_output=True).stderr.decode(errors='replace')
    return float(json.loads(err[err.rindex('{'):err.rindex('}') + 1])['input_i'])

def chain(music, length, xfade, tmp):
    """Concatenate (and loop) music files with crossfades to cover length."""
    lens = [dur(m) for m in music]
    seq, total = [], 0.0
    while total < length + 2:
        for m, l in zip(music, lens):
            seq.append(m); total += l - (xfade if seq[1:] else 0)
            if total >= length + 2: break
    if len(seq) == 1:
        return seq[0]
    cmd = ['ffmpeg', '-v', 'error', '-y']
    for m in seq: cmd += ['-i', m]
    # Each input is level-matched first so the crossfade does not jump.
    gain = {m: -23 - lufs(m) for m in set(seq)}
    f = [f'[{i}:a]aresample={SR},aformat=channel_layouts=stereo,volume={gain[m]:.2f}dB[n{i}]' for i, m in enumerate(seq)]
    prev = 'n0'
    for i in range(1, len(seq)):
        out = f'x{i}'
        f.append(f'[{prev}][n{i}]acrossfade=d={xfade}:c1=tri:c2=tri[{out}]')
        prev = out
    out = os.path.join(tmp, 'chain.wav')
    run(cmd + ['-filter_complex', ';'.join(f), '-map', f'[{prev}]', '-c:a', 'pcm_f32le', out])
    return out

POLISH = ('highpass=f=70,equalizer=f=250:t=q:w=1:g=-2.5,equalizer=f=3000:t=q:w=1.2:g=-3,'
          'acompressor=threshold=-28dB:ratio=2:attack=15:release=250')

def room(m, wet_db=-13.0, rt60=1.3, seed=7):
    """Stereo room from a seeded noise impulse; returns dry + wet (wet set wet_db below dry)."""
    from scipy.signal import fftconvolve, butter, sosfilt
    rng = np.random.default_rng(seed)
    n = int(SR * rt60)
    t = np.arange(n) / SR
    pre = int(SR * 0.018)
    out = []
    for ch in range(2):
        noise = rng.standard_normal(n)
        lo = sosfilt(butter(2, 2500, 'low', fs=SR, output='sos'), noise)      # dark, decays like a wooden room
        ir = (0.6 * lo + 0.4 * noise) * np.exp(-6.91 * t / rt60)
        ir = np.concatenate([np.zeros(pre + ch * int(SR * 0.004)), ir])
        out.append(fftconvolve(m.mean(1), ir)[:len(m)])
    wet = np.stack(out, 1)
    k = np.sqrt((m ** 2).mean() / max((wet ** 2).mean(), 1e-12)) * 10 ** (wet_db / 20)
    return (m + k * wet).astype(np.float32)

def deess(v, max_db, thr_db=-28.0, ratio=4.0):
    """Split-band de-esser: turns down only the 4.5-11 kHz band, only while it dominates
    (an s/sh/t), by up to max_db. Zero-phase split, so the untouched band adds back cleanly."""
    from scipy.signal import butter, sosfiltfilt
    x = v.mean(1).astype(np.float64)
    hb = sosfiltfilt(butter(4, [4500, 11000], 'band', fs=SR, output='sos'), x)
    h = int(SR * 0.005); n = len(x) // h
    db = lambda y: 20 * np.log10(np.sqrt((np.pad(y, (0, (n + 1) * h - len(y)))[: (n + 1) * h].reshape(n + 1, h) ** 2).mean(1)) + 1e-9)
    hi, full = db(hb), db(x)
    dom = np.clip((hi - full + 12) / 6, 0, 1)                 # 0 when the band is 12 dB under the whole, 1 at 6 dB
    red = np.minimum(max_db, np.maximum(0, hi - thr_db) * (1 - 1 / ratio)) * dom
    g = np.empty_like(red); cur = 0.0
    ka, kr = 1 - np.exp(-0.005 / 0.002), 1 - np.exp(-0.005 / 0.05)
    for i, r in enumerate(red):
        cur += (r - cur) * (ka if r > cur else kr); g[i] = cur
    gain = 10 ** (-np.interp(np.arange(len(x)), (np.arange(n + 1) + 0.5) * h, g) / 20)
    out = (x - hb) + hb * gain
    return np.repeat(out[:, None], 2, 1).astype(np.float32), float((hi > thr_db).mean())

def onsets(x):
    hop = 512
    fr = len(x) // hop
    e = np.log(np.sqrt((x[:fr * hop].reshape(fr, hop) ** 2).mean(1)) + 1e-6)
    return np.maximum(0, np.diff(e, prepend=e[0])), hop / SR

def end_aligned(path, length, tmp):
    """Decode the tune from an onset chosen so its ending lands at the video's end."""
    total = dur(path)
    want = total - length
    if want <= 0:
        return None, 0.0
    mono = pcm(path, 1)[:, 0]
    o, step = onsets(mono)
    lo, hi = int(max(0, want - 0.8) / step), int(min(total, want + 0.8) / step)
    start = (lo + int(np.argmax(o[lo:hi]))) * step - 0.03
    return start, total - start

def envelope(voice, n_out, duck_db, lift_db=0.0):
    hop = int(SR * FR)
    frames = len(voice) // hop
    rms = np.sqrt(np.mean(voice[:frames * hop, 0].reshape(frames, hop) ** 2, axis=1) + 1e-12)
    speech = 20 * np.log10(rms) > -42
    # bridge short pauses so the bed stays down between sentences of one line
    hold = int(HOLD / FR); i = 0
    idx = np.flatnonzero(speech)
    for a, b in zip(idx[:-1], idx[1:]):
        if 1 < b - a <= hold: speech[a:b] = True
    # duck a little ahead of each line
    lead = int(LEAD / FR)
    starts = np.flatnonzero(np.diff(speech.astype(int)) == 1) + 1
    for s in starts: speech[max(0, s - lead):s] = True
    target = np.where(speech, -duck_db, 0.0)
    on = np.flatnonzero(speech)
    if len(on) and lift_db:
        target[:max(0, on[0] - lead)] = lift_db
        target[on[-1] + int(RELEASE / FR):] = lift_db
    g = np.empty_like(target); cur = 0.0
    ka, kr = 1 - np.exp(-FR / (ATTACK / 3)), 1 - np.exp(-FR / (RELEASE / 3))
    for i, t in enumerate(target):
        cur += (t - cur) * (ka if t < cur else kr); g[i] = cur
    gain = 10 ** (g / 20)
    t_f = (np.arange(len(gain)) + 0.5) * FR
    return np.interp(np.arange(n_out) / SR, t_f, gain, left=gain[0], right=gain[-1]).astype(np.float32), speech

def main():
    args = sys.argv[1:]
    opt = {'--gap-lufs': -27.0, '--duck': 10.0, '--xfade': 3.0, '--fade-in': 1.5, '--fade-out': 3.0,
           '--lift': 0.0, '--polish': 0.0, '--align-end': 0.0, '--end-at': 0.0, '--end-fade': 1.2,
           '--voice-room': 0.0, '--voice-rt60': 1.3, '--voice-warm': 1.0, '--music-room': 1.0, '--deess': 0.0, '--deess-thr': -28.0, '--deess-ratio': 4.0}
    pos = []
    while args:
        a = args.pop(0)
        if a in opt: opt[a] = float(args.pop(0))
        else: pos.append(a)
    src, dst, music = pos[0], pos[1], pos[2:]
    length = dur(src)
    note = ''
    with tempfile.TemporaryDirectory() as tmp:
        voice = pcm(src, 2, 'loudnorm=I=-16:TP=-1.5:LRA=11')
        n = len(voice)
        pol = POLISH if opt['--polish'] else None
        start = None
        if opt['--align-end'] and len(music) == 1:
            start, span = end_aligned(music[0], length, tmp)
        if start is not None:
            bed = os.path.join(tmp, 'bed.wav')
            run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{start:.3f}', '-i', music[0], '-ac', '2', '-ar', str(SR)]
                + (['-af', pol] if pol else []) + ['-c:a', 'pcm_f32le', bed])
            note = f', tune from {start:.2f}s so its ending lands {length - span:+.2f}s from the end'
            fade_out = 0.6 if span > length else 0.0
        else:
            bed = chain(music, length, opt['--xfade'], tmp)
            if pol:
                pb = os.path.join(tmp, 'bed_p.wav')
                run(['ffmpeg', '-v', 'error', '-y', '-i', bed, '-ac', '2', '-ar', str(SR), '-af', pol, '-c:a', 'pcm_f32le', pb])
                bed = pb
            fade_out = opt['--fade-out']
        m = pcm(bed, 2)
        if opt['--end-at']:
            # finish the tune on the onset nearest --end-at (snapped within 0.15 s), fading the
            # dry signal over the last bar so the room tail still rings out after it
            o, step = onsets(m.mean(1))
            lo, hi = int((opt['--end-at'] - 0.15) / step), int((opt['--end-at'] + 0.15) / step)
            stop = (lo + int(np.argmax(o[lo:hi]))) * step - 0.05
            tt = np.arange(len(m)) / SR
            m *= np.clip((stop - tt) / opt['--end-fade'], 0, 1)[:, None] ** 1.5
            fade_out = 0.0
            note += f', tune ends at {stop:.2f}s'
        if opt['--polish'] and opt['--music-room']:
            m = room(m)
        m *= 10 ** ((opt['--gap-lufs'] - lufs_pcm(m, tmp)) / 20)
        if len(m) < n: m = np.pad(m, ((0, n - len(m)), (0, 0)))
        m = m[:n]
        gain, speech = envelope(voice, n, opt['--duck'], opt['--lift'])
        if opt['--deess']:
            voice, frac = deess(voice, opt['--deess'], opt['--deess-thr'], opt['--deess-ratio'])
            voice *= 10 ** ((-16.0 - lufs_pcm(voice, tmp)) / 20)
            note += f', de-essed up to {opt["--deess"]} dB'
        if opt['--voice-room']:
            # put the voice in the same room as the music (same impulse, set --voice-room dB
            # below the dry voice), with a touch of warmth: +1.5 dB low shelf, -1 dB air shelf
            wv = os.path.join(tmp, 'v.f32'); voice.tofile(wv)
            if opt['--voice-warm']:
                voice = pcm_raw(wv, 'bass=g=1.5:f=150,treble=g=-1:f=7000')
            voice = room(voice, wet_db=opt['--voice-room'], rt60=opt['--voice-rt60'])
            voice *= 10 ** ((-16.0 - lufs_pcm(voice, tmp)) / 20)
            note += f', voice room {opt["--voice-room"]} dB'
        t = np.arange(n) / SR
        fade = np.clip(t / opt['--fade-in'], 0, 1)
        if fade_out:
            fade = fade * np.clip((length - t) / fade_out, 0, 1)
        mix = voice + m * (gain * fade)[:, None]
        mix *= 10 ** ((-16.0 - lufs_pcm(mix, tmp)) / 20)
        wav = os.path.join(tmp, 'mix.f32')
        mix.astype(np.float32).tofile(wav)
        run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', wav,
             '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-af', 'alimiter=limit=0.84:attack=2:release=60:level=false',
             '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', dst])
    print(f'{dst}: {length:.1f}s, speech {speech.mean()*100:.0f}% of frames, bed {opt["--gap-lufs"]} LUFS in gaps, '
          f'-{opt["--duck"]} dB under voice, +{opt["--lift"]} dB on title/end{note}')

def pcm_raw(path, af):
    out = run(['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', path, '-af', af,
               '-ac', '2', '-ar', str(SR), '-f', 'f32le', '-'])
    return np.frombuffer(out, dtype=np.float32).reshape(-1, 2).copy()

def lufs_pcm(x, tmp):
    p = os.path.join(tmp, 'meas.f32')
    x.astype(np.float32).tofile(p)
    err = subprocess.run(['ffmpeg', '-v', 'info', '-nostats', '-f', 'f32le', '-ar', str(SR), '-ac', str(x.shape[1]), '-i', p,
                          '-af', 'loudnorm=print_format=json', '-f', 'null', '-'], capture_output=True).stderr.decode(errors='replace')
    return float(json.loads(err[err.rindex('{'):err.rindex('}') + 1])['input_i'])

if __name__ == '__main__':
    main()
