#!/usr/bin/env python3
"""Cut the narrator's per-scene recordings into one clean WAV per script line.

  split_takes.py TAKES_DIR [OUT_DIR]        (run with the video/.venv python)

TAKES_DIR holds one file per scene, named after the scene (p_hook.m4a, l_intro.wav,
...; an upload prefix such as "a84106f8-p_hook.m4a" is ignored). A take that ran
on through several scenes is named after them in reading order, as in
l_tour_import.m4a or l_published_search-online_dance.m4a. Each take is
transcribed with word timings (faster-whisper small.en, offline once downloaded),
and each script line is matched to the latest of its best-scoring stretches of
words before the next line's match, so a flubbed line re-read after "pickup" keeps the
re-read. A line missing from a take keeps its earlier recording, so a scene
can be re-recorded in part. Lines are cut from a denoised copy of the whole take (bin/denoise.py),
levelled to the same speech loudness as every other take, at the edges of the
speech itself, with taps in the pauses (a key pressed for the next line)
silenced and short fades, into OUT_DIR/<line_id>.wav (default vo/user/), and their
lengths go to OUT_DIR/durations.json, and (for the default OUT_DIR only) into
vo/pace.json, which paces the screen recording.
"""
import difflib, functools, glob, hashlib, json, os, re, subprocess, sys, tempfile

V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(V, 'bin'))
DENOISE = 0.85
MIN_SCORE = 0.6
REREAD_SLACK = 0.15 # how much worse a later read may match and still replace an earlier one
REUSED_MIN = 0.85   # a line kept from earlier takes is replaced only by a clear read of it
PHRASE_GAP = 0.5    # a pause longer than this ends a spoken line
LEAD = 0.12         # kept before the speech starts, where nothing else is in the way
TAIL = 0.18         # kept after it ends
SPEECH_DB = -24.0   # level every take's speech is brought to (mean of its active frames)
HOP = 240           # 5 ms envelope frames at 48 kHz
TAP_MS = 35         # a burst this short, alone in a pause, is a tap and not speech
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
    cache = os.path.join(V, 'work', 'transcripts', hashlib.sha1(pcm).hexdigest() + '.json')
    if os.path.exists(cache):
        return [tuple(w) for w in json.load(open(cache))]
    audio = np.frombuffer(pcm, dtype=np.float32)
    segs, _ = model().transcribe(audio, language='en', word_timestamps=True, beam_size=5,
                               vad_filter=False, condition_on_previous_text=False)
    words = []
    for s in segs:
        for w in s.words or []:
            for t in toks(w.word):
                words.append((t, float(w.start), float(w.end)))
    os.makedirs(os.path.dirname(cache), exist_ok=True)
    json.dump(words, open(cache, 'w'))
    return words


def scenes_of(stem, script):
    """The scenes a file name stands for, in order, or [] if it names none."""
    one = next((s for s in sorted(script, key=len, reverse=True) if stem == s or stem.endswith('-' + s)), None)
    if one:
        return [one]
    m = re.search(r'(?:^|-)([a-z])_(.+)$', stem)
    if not m:
        return []
    kind, rest, found = m[1], m[2].replace('-', '_'), []
    while rest:
        sid = next((s for s in sorted(script, key=len, reverse=True)
                    if s.startswith(kind + '_') and (rest + '_').startswith(s[2:] + '_')), None)
        if not sid:
            return []
        found.append(sid); rest = rest[len(sid) - 2:].lstrip('_')
    return found


def load48(path):
    import numpy as np
    pcm = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1', '-ar', '48000', '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(pcm, dtype=np.float32).copy()


class Take:
    """A denoised take, levelled, with a map of where its sound is."""

    def __init__(self, path):
        import numpy as np
        self.a = load48(path)
        n = len(self.a) // HOP
        db = 20 * np.log10(np.sqrt((self.a[:n * HOP].reshape(n, HOP) ** 2).mean(1)) + 1e-9)
        top = np.percentile(db, 99)
        speech = 10 * np.log10((10 ** (db[db > top - 25] / 10)).mean())
        self.a *= 10 ** ((SPEECH_DB - speech) / 20)
        self.gain = SPEECH_DB - speech
        # Bursts of sound, as [first, last] frames. Frames 15 ms apart are one burst.
        self.bursts = []
        for i in np.where(db > speech - 27)[0]:
            if self.bursts and i - self.bursts[-1][1] <= 3: self.bursts[-1][1] = int(i)
            else: self.bursts.append([int(i), int(i)])

    @staticmethod
    def secs(b):
        return b[0] * HOP / 48000, (b[1] + 1) * HOP / 48000

    def is_tap(self, k):
        """A very short burst with no longer sound within 0.12 s of it (closer
        ones are the ends and starts of words: a final t, a hard g), or one of a
        cluster of short bursts (a key going down and up) alone in a pause."""
        def near(k, gap):               # the bursts linked to burst k by gaps under `gap`
            i = j = k
            while i > 0 and self.secs(self.bursts[i])[0] - self.secs(self.bursts[i - 1])[1] < gap: i -= 1
            while j + 1 < len(self.bursts) and self.secs(self.bursts[j + 1])[0] - self.secs(self.bursts[j])[1] < gap: j += 1
            return [self.secs(b) for b in self.bursts[i:j + 1]]
        if all((y - x) * 1000 <= TAP_MS for x, y in near(k, 0.12)):
            return True
        c = near(k, 0.2)
        return c[-1][1] - c[0][0] <= 0.3 and all(y - x <= 0.1 for x, y in c)

    def edges(self, a, b, a_end, b_start, lo, hi):
        """The first word's start a and the last word's end b, moved to where the
        speech really starts and ends, inside lo..hi: recognised word times can be
        a few tenths out either way. a_end and b_start are those words' other ends."""
        real = [self.secs(x) for k, x in enumerate(self.bursts) if not self.is_tap(k)]
        first = [x for x, y in real if y > a - 0.2 and x >= max(lo, a - 0.6) and x < a_end]
        last = [y for x, y in real if x < b + 0.2 and y <= min(hi, b + 0.6) and y > b_start]
        # Nothing sounds during the word as timed: the line starts at the next sound
        # after it (or ends at the last one before it).
        first = first or [x for x, y in real if a <= x < b][:1]
        last = last or [y for x, y in real if a < y <= b][-1:]
        return (min(first) if first else a), (max(last) if last else b)

    def taps(self, a, b, words):
        """Taps inside a..b that fall in a pause between words."""
        out = []
        for k, x in enumerate(self.bursts):
            s, e = self.secs(x)
            if s > a and e < b and self.is_tap(k) and not any(ws < e and we > s for _, ws, we in words):
                out.append((s, e))
        return out

    def write(self, dst, a, b, taps):
        import numpy as np
        x = self.a.copy() if taps else self.a
        ramp = 240
        for s, e in taps:
            i, j = max(0, int((s - 0.02) * 48000)), min(len(x), int((e + 0.03) * 48000))
            g = np.zeros(j - i, np.float32)
            g[:ramp] = np.linspace(1, 0, ramp); g[-ramp:] = np.linspace(0, 1, ramp)
            x[i:j] *= g
        y = x[int(a * 48000):int(b * 48000)].copy()
        i, o = int(0.04 * 48000), int(0.12 * 48000)
        y[:i] *= np.linspace(0, 1, i); y[-o:] *= np.linspace(1, 0, o)
        subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', '48000', '-ac', '1', '-i', '-',
                        '-c:a', 'pcm_s24le', dst], input=y.tobytes(), check=True)


def best_span(words, line, lo, hi):
    """The span within words[lo:hi] that reads most like `line`: (score, i, j).
    A whole later read replaces an earlier one even if it matches a little less
    well, since the narrator re-reads a line to replace it."""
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
            if r < MIN_SCORE:
                continue
            if best[1] is None or r > best[0] or (i >= best[2] and r >= best[0] - REREAD_SLACK):
                best = (r, i, j)
    return best


def main():
    takes = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(V, 'vo', 'user')
    os.makedirs(out, exist_ok=True)
    script, reused = narration()

    @functools.lru_cache
    def model():                    # loaded only for a take not transcribed before
        from faster_whisper import WhisperModel
        return WhisperModel('small.en', device='cpu', compute_type='int8')

    dur_path = os.path.join(out, 'durations.json')
    durations = json.load(open(dur_path)) if os.path.exists(dur_path) else {}
    problems, kept = [], []
    for path in sorted(glob.glob(os.path.join(takes, '*'))):
        stem = os.path.splitext(os.path.basename(path))[0]
        sids = scenes_of(stem, script)
        if not sids:
            problems.append(f'{os.path.basename(path)}: no scene of that name'); continue
        words = transcribe(path, model)
        lines = [ln for sid in sids for ln in script[sid]]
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
            take = Take(clean)
            print(f'{os.path.basename(path)}: {" + ".join(sids)}, level {take.gain:+.1f} dB')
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
                lo = words[i - 1][2] + 0.02 if i > 0 else 0.0
                hi = words[j][1] - 0.02 if j < len(words) else len(take.a) / 48000
                a, b = take.edges(words[i][1], words[j - 1][2], words[i][2], words[j - 1][1], lo, hi)
                # The margin around the speech must not reach a tap or other words.
                marks = [take.secs(x) for x in take.bursts]
                lo = max([lo] + [y + 0.03 for x, y in marks if y < a - 0.001])
                hi = min([hi] + [x - 0.03 for x, y in marks if x > b + 0.001])
                a, b = min(a, max(lo, a - LEAD)), max(b, min(hi, b + TAIL))
                taps = take.taps(a, b, words[i:j])
                take.write(os.path.join(out, lid + '.wav'), a, b, taps)
                stale = os.path.join(out, lid + '.unmatched.wav')     # left by match_room.py
                if os.path.exists(stale):
                    os.remove(stale)
                durations[lid] = round(b - a, 2)
                flag = '' if score > 0.85 else '   <- check wording'
                print(f'{lid}: {durations[lid]:.2f}s ({a:.2f}-{b:.2f})  match {score:.2f}, {len(taps)} taps silenced{flag}')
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
