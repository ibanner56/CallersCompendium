#!/usr/bin/env python3
"""Cut the narrator's per-scene recordings into one clean WAV per script line.

  split_takes.py TAKES_DIR [OUT_DIR]        (run with the video/.venv python)

TAKES_DIR holds one file per scene, named after the scene (p_hook.m4a, l_intro.wav,
...; an upload prefix such as "a84106f8-p_hook.m4a" is ignored). Each take is
transcribed with word timings (faster-whisper small.en, offline once downloaded),
and each script line is matched to the latest of its best-scoring stretches of
words before the next line's match, so a flubbed line re-read after "pickup" keeps the
re-read. A line missing from a take keeps its earlier recording, so a scene
can be re-recorded in part. Lines are cut from a denoised copy of the whole take (bin/denoise.py),
with short fades, into OUT_DIR/<line_id>.wav (default vo/user/), and their
lengths go to OUT_DIR/durations.json, and (for the default OUT_DIR only) into
vo/pace.json, which paces the screen recording.
"""
import difflib, glob, json, os, re, subprocess, sys, tempfile

V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(V, 'bin'))
DENOISE = 0.85
MIN_SCORE = 0.6
REUSED_MIN = 0.85   # a line kept from earlier takes is replaced only by a clear read of it
PHRASE_GAP = 0.5    # a pause longer than this ends a spoken line
LEAD = 0.25         # word timings run late: keep this much before the first word
PICKUP = {'pickup'}   # the narrator's restart cue (not "pick": the script uses that word)


def narration():
    import importlib.util
    spec = importlib.util.spec_from_file_location('narr', os.path.join(V, 'script', 'narration.py'))
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
    return {sid: lines for sid, _t, _o, lines in m.PITCH + m.LONG}, getattr(m, 'REUSED', set())


def toks(text):
    text = text.lower().replace("’", "'").replace('-', ' ')
    return re.findall(r"[a-z0-9']+", text)


def transcribe(path, model):
    # decode with ffmpeg ourselves: some PyAV releases reject faster-whisper's own decoder call
    import numpy as np
    pcm = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', '16000', '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    audio = np.frombuffer(pcm, dtype=np.float32)
    segs, _ = model.transcribe(audio, language='en', word_timestamps=True, beam_size=5,
                               vad_filter=False, condition_on_previous_text=False)
    words = []
    for s in segs:
        for w in s.words or []:
            for t in toks(w.word):
                words.append((t, w.start, w.end))
    return words


def best_span(words, line, lo, hi):
    """Latest span within words[lo:hi] that reads like `line`: (score, i, j)."""
    target = toks(line)
    n = len(target)
    best = (0.0, None, None)
    for i in range(lo, hi):
        if words[i][0] != target[0] and difflib.SequenceMatcher(None, [words[i][0]], target[:2]).ratio() == 0:
            continue
        for L in range(max(1, int(n * 0.75)), int(n * 1.3) + 2):
            j = i + L
            if j > hi:
                break
            r = difflib.SequenceMatcher(None, [w[0] for w in words[i:j]], target, autojunk=False).ratio()
            if r >= best[0] - 0.02 and r >= MIN_SCORE:   # prefer later spans on near-ties
                if r > best[0] + 0.02 or best[1] is None or i >= best[1]:
                    best = (max(r, best[0]), i, j)
    return best


def cut(src, dst, a, b):
    d = b - a
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', f'{a:.3f}', '-t', f'{d:.3f}', '-i', src,
                    '-af', f'afade=t=in:st=0:d=0.06,afade=t=out:st={max(0, d - 0.15):.3f}:d=0.15',
                    '-ar', '48000', '-ac', '1', '-c:a', 'pcm_s24le', dst], check=True)


def main():
    takes = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(V, 'vo', 'user')
    os.makedirs(out, exist_ok=True)
    script, reused = narration()
    from faster_whisper import WhisperModel
    model = WhisperModel('small.en', device='cpu', compute_type='int8')
    dur_path = os.path.join(out, 'durations.json')
    durations = json.load(open(dur_path)) if os.path.exists(dur_path) else {}
    problems, kept = [], []
    for path in sorted(glob.glob(os.path.join(takes, '*'))):
        stem = os.path.splitext(os.path.basename(path))[0]
        sid = next((s for s in sorted(script, key=len, reverse=True) if stem == s or stem.endswith('-' + s)), None)
        if not sid:
            print('skip (no scene of that name):', path); continue
        words = transcribe(path, model)
        lines = script[sid]
        spans = [None] * len(lines)
        hi = len(words)
        for k in range(len(lines) - 1, -1, -1):     # backwards: each line's last take before the next line
            score, i, j = best_span(words, lines[k][1], 0, hi)
            if i is None:
                lid = lines[k][0]
                if os.path.exists(os.path.join(out, lid + '.wav')):
                    print(f'{lid}: not in this take, keeping the earlier one')   # a partial re-record
                    kept.append(lid)
                else:
                    problems.append(f'{lid}: not found')
                continue
            spans[k] = (score, i, j); hi = i
        with tempfile.TemporaryDirectory() as tmp:
            clean = os.path.join(tmp, 'clean.wav')
            subprocess.run([sys.executable, '-I', os.path.join(V, 'bin', 'denoise.py'), path, clean, str(DENOISE)], check=True)
            ends = {}
            for k, sp in enumerate(spans):
                if not sp:
                    continue
                score, i, j = sp
                # A read that ends (or starts) in different words from the script
                # still belongs to the line: follow the phrase while the words run
                # on without a pause, but never past "pickup", into the next
                # line's span, or back over the previous line's (extended) clip.
                nxt = spans[k + 1][1] if k + 1 < len(spans) and spans[k + 1] else len(words)
                prv = ends[k - 1] if k > 0 and ends.get(k - 1) is not None else 0
                while j < nxt and words[j][0] not in PICKUP and words[j][1] - words[j - 1][2] < PHRASE_GAP:
                    j += 1
                while i > prv and words[i - 1][0] not in PICKUP and words[i][1] - words[i - 1][2] < PHRASE_GAP:
                    i -= 1
                ends[k] = j
                lid = lines[k][0]
                if lid in reused and score < REUSED_MIN and os.path.exists(os.path.join(out, lid + '.wav')):
                    print(f'{lid}: weak match {score:.2f} for a reused take; keeping the earlier one')
                    continue
                a = words[i][1] - LEAD
                if i > 0: a = max(a, words[i - 1][2] + 0.05)
                b = words[j - 1][2] + 0.25
                if j < len(words): b = min(b, words[j][1] - 0.05)
                cut(clean, os.path.join(out, lid + '.wav'), max(0.0, a), b)
                stale = os.path.join(out, lid + '.unmatched.wav')     # left by match_room.py
                if os.path.exists(stale):
                    os.remove(stale)
                durations[lid] = round(b - max(0.0, a), 2)
                flag = '' if score > 0.85 else '   <- check wording'
                print(f'{lid}: {durations[lid]:.2f}s  match {score:.2f}{flag}')
                if score <= 0.85: problems.append(f'{lid}: match {score:.2f}')
    json.dump(durations, open(dur_path, 'w'), indent=1, sort_keys=True)
    if os.path.abspath(out) != os.path.join(V, 'vo', 'user'):
        report(problems, kept); return          # a trial split: leave the pacing alone
    pace_path = os.path.join(V, 'vo', 'pace.json')
    pace = json.load(open(pace_path)) if os.path.exists(pace_path) else {}
    pace.update(durations)
    json.dump(pace, open(pace_path, 'w'), indent=1, sort_keys=True)
    report(problems, kept)


def report(problems, kept):
    if kept:
        print('kept earlier takes (not in these files):', ', '.join(kept))
    print('problems:', problems or 'none')


if __name__ == '__main__':
    main()
