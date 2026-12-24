#!/usr/bin/env python3
"""Cut the recorded scenes and the narrator's lines into one video.

  assemble.py CUT [OUT] [--length SECONDS]   (CUT: pitch or tour; default OUT: out/CUT_raw.mp4)

--length stretches the closing card so the whole video runs that long (for
example, to let the music's last chord ring out over the end card); it never
shortens anything.

For each scene in the cut list:
  * a card scene (title / end) shows work/cards/<card>.png for as long as its
    lines take;
  * a recorded scene uses work/rec/<scene>.mp4 and its .cues: footage between
    each cut_in and cut_out cue is dropped (jump cuts over waits and repeat
    navigation), and each narration line (vo/user/<line>.wav) is placed at its
    `line` cue, moved through the cuts.

Footage always plays at its real speed: nothing is sped up. If a line would
start before the previous one has finished, it waits and a warning is printed:
that means vo/pace.json (which paced the recording) disagreed with the takes,
so re-record that scene. If the last line outlasts the footage, the last frame
is held.

Two more kinds of scene: `join` plays recordings one after the other as a single
scene (a line can run across the join), and `pair` shows two devices side by
side, taking turns.

Without recorded lines (a rehearsal), silence of each line's estimated length
from vo/pace.json stands in.

The output has the narration only, normalised loosely; bin/bed.py adds the
music and the final loudness.
"""
import importlib.util, json, os, subprocess, sys, tempfile

V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, FPS = 1920, 1080, 30
GAP = 0.45            # least silence between two lines
CARD_LEAD, CARD_TAIL = 0.8, 1.2
SCENE_TAIL = 0.5      # footage kept after a scene's last line ends (if it has it)

CUTS = {
    'pitch': [('card', 'title', ['p_hook_1', 'p_hook_2']),
              ('rec', 'p_collect'), ('rec', 'p_program'), ('rec', 'p_perform'),
              ('rec', 'p_dialect'), ('rec', 'p_more'),
              ('card', 'end', ['p_cta_1'])],
    'tour': [('card', 'title', ['l_intro_1']),
             ('rec', 'l_intro'), ('rec', 'l_tour'), ('rec', 'l_import'), ('rec', 'l_published'), ('rec', 'l_search_online'),
             ('rec', 'l_dance'), ('join', ['l_share', 'l_share_b']), ('rec', 'l_author'), ('rec', 'l_types'), ('rec', 'l_find'),
             ('rec', 'l_program'), ('rec', 'l_templates'), ('rec', 'l_perform'), ('rec', 'l_dialect'), ('rec', 'l_lab'),
             ('rec', 'l_custom'), ('rec', 'l_exp'), ('rec', 'l_validate'), ('rec', 'l_suggest'), ('rec', 'l_weekend'),
             ('rec', 'l_cards'), ('rec', 'l_sync'), ('pair', ['l_sync_a', 'l_sync_b']), ('rec', 'l_sync_backup'),
             ('rec', 'l_outro'), ('card', 'end', ['l_outro_3'])],
}


def run(cmd):
    subprocess.run(cmd, check=True)


def probe_dur(path):
    return float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', path],
                                capture_output=True, text=True, check=True).stdout)


def pace():
    p = os.path.join(V, 'vo', 'pace.json')
    return json.load(open(p)) if os.path.exists(p) else {}


def line_audio(lid, tmp):
    """(path, seconds) of a narration line, or a silent stand-in."""
    p = os.path.join(V, 'vo', 'user', lid + '.wav')
    if os.path.exists(p):
        return p, probe_dur(p)
    d = pace().get(lid, 4.0)
    s = os.path.join(tmp, lid + '.silent.wav')
    run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=mono', '-t', f'{d:.3f}', s])
    return s, d


def cues(scene):
    if os.path.exists(os.path.join(V, 'work', 'rec', scene + '.error')):
        print(f'warning: {scene} did not finish recording; this is a partial take')
    marks = []
    for ln in open(os.path.join(V, 'work', 'rec', scene + '.cues')):
        parts = ln.split()
        marks.append((float(parts[-1]), ' '.join(parts[1:-1])))
    return sorted(marks)


def keep_spans(marks, dur):
    """Spans of the recording (seconds from its start) that survive the cuts."""
    t0 = next(t for t, m in marks if m == 'ffstart')
    spans, start, open_cut = [], 0.0, None
    for t, m in marks:
        if m == 'cut_in' and open_cut is None:
            open_cut = t - t0
        elif m == 'cut_out' and open_cut is not None:
            spans.append((start, open_cut)); start = t - t0; open_cut = None
    stop = next((t - t0 for t, m in marks if m == 'stop'), dur)
    if open_cut is not None:        # whatever follows a last, unclosed cut is off camera
        stop = open_cut
    spans.append((start, min(stop, dur)))
    return t0, [(a, b) for a, b in spans if b - a > 0.05]


def to_output(t, spans):
    """Recording time -> output time through the kept spans."""
    acc = 0.0
    for a, b in spans:
        if t < a:
            return acc
        if t <= b:
            return acc + t - a
        acc += b - a
    return acc


def mix_lines(placed, total, out):
    """placed: [(path, start)]; writes a mono 48 kHz track of length total."""
    if not placed:
        run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=mono', '-t', f'{total:.3f}', out]); return
    cmd = ['ffmpeg', '-v', 'error', '-y']
    for p, _ in placed:
        cmd += ['-i', p]
    f = []
    for i, (_, s) in enumerate(placed):
        f.append(f'[{i}:a]aresample=48000,aformat=channel_layouts=mono,adelay={int(s * 1000)}:all=1[a{i}]')
    f.append(''.join(f'[a{i}]' for i in range(len(placed))) +
             f'amix=inputs={len(placed)}:normalize=0:duration=longest,apad,atrim=0:{total:.3f}[out]')
    run(cmd + ['-filter_complex', ';'.join(f), '-map', '[out]', '-c:a', 'pcm_s24le', out])


def card_scene(card, lines, tmp, out, extra=0.0):
    placed, t = [], CARD_LEAD
    for lid in lines:
        p, d = line_audio(lid, tmp)
        placed.append((p, t)); t += d + GAP
    total = t - GAP + CARD_TAIL + max(0.0, extra)
    a = os.path.join(tmp, card + '.wav'); mix_lines(placed, total, a)
    img = os.path.join(V, 'work', 'cards', card + '.png')
    fade = f'fade=t=in:st=0:d=0.5,fade=t=out:st={total - 0.5:.3f}:d=0.5' if card == 'end' else f'fade=t=in:st=0:d=0.4'
    run(['ffmpeg', '-v', 'error', '-y', '-loop', '1', '-framerate', str(FPS), '-i', img, '-i', a,
         '-t', f'{total:.3f}', '-vf', f'scale={W}:{H},format=yuv420p,{fade}', '-c:v', 'libx264', '-preset', 'medium',
         '-crf', '18', '-r', str(FPS), '-c:a', 'aac', '-b:a', '256k', '-ar', '48000', out])
    return total, [(lid, round(s, 2)) for lid, (_, s) in zip(lines, placed)]


def footage(scene):
    return os.path.join(V, 'work', 'rec', scene + '.mp4'), cues(scene)


def flat(scene, tmp, size):
    """A recording with its cuts removed, scaled to fit [size]: (path, seconds, [(line, start)])."""
    src, marks = footage(scene)
    t0, spans = keep_spans(marks, probe_dur(src))
    out = os.path.join(tmp, scene + '.flat.mp4')
    sel = '+'.join(f'between(t,{x:.3f},{y:.3f})' for x, y in spans)
    w, h = size
    run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-an', '-vf',
         f"select='{sel}',setpts=N/FRAME_RATE/TB,scale={w}:{h}:flags=lanczos:force_original_aspect_ratio=decrease:"
         'force_divisible_by=2,setsar=1,format=yuv420p', '-r', str(FPS), '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '10', out])
    lines = [(m.split()[1], to_output(t - t0, spans)) for t, m in marks if m.startswith('line ')]
    return out, probe_dur(out), lines


def as_marks(lines, total):
    return [(0.0, 'ffstart')] + [(t, 'line ' + lid) for lid, t in lines] + [(total, 'stop')]


def joined(scenes, tmp):
    """Recordings one after the other as a single scene, so a line can run across the join."""
    parts = [flat(s, tmp, (W, H)) for s in scenes]
    lines, at = [], 0.0
    for _, d, ls in parts:
        lines += [(lid, at + t) for lid, t in ls]; at += d
    out = os.path.join(tmp, '+'.join(scenes) + '.mp4')
    run(['ffmpeg', '-v', 'error', '-y'] + [a for p, _, _ in parts for a in ('-i', p)] +
        ['-filter_complex', ''.join(f'[{i}:v]' for i in range(len(parts))) + f'concat=n={len(parts)}:v=1[v]',
         '-map', '[v]', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '10', out])
    return out, as_marks(lines, at)


PANE, PANE_GAP, PANE_BG = (912, 1000), 24, '0x26323d'    # two devices side by side, on a plain backdrop


def paired(scenes, tmp):
    """Two devices side by side, taking turns: the first plays while the second waits on its
    first frame, then the first holds its last frame while the second plays."""
    (a, da, la), (b, db, lb) = [flat(s, tmp, PANE) for s in scenes]
    out = os.path.join(tmp, '+'.join(scenes) + '.mp4')
    total = da + db
    xa, xb = f'{W // 2 - PANE_GAP // 2}-w', f'{W // 2 + PANE_GAP // 2}'
    run(['ffmpeg', '-v', 'error', '-y', '-i', a, '-i', b, '-filter_complex',
         f'color=c={PANE_BG}:s={W}x{H}:r={FPS}:d={total:.3f}[bg];'
         f'[0:v]tpad=stop_mode=clone:stop_duration={db:.3f}[a];[1:v]tpad=start_mode=clone:start_duration={da:.3f}[b];'
         f'[bg][a]overlay=x={xa}:y=(H-h)/2[l];[l][b]overlay=x={xb}:y=(H-h)/2,format=yuv420p[v]',
         '-map', '[v]', '-t', f'{total:.3f}', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '10', out])
    return out, as_marks(la + [(lid, da + t) for lid, t in lb], total)


def rec_scene(scene, src, marks, tmp, out):
    dur = probe_dur(src)
    t0, spans = keep_spans(marks, dur)
    kept = sum(b - a for a, b in spans)
    placed, last_end = [], 0.0
    for t, m in marks:
        if not m.startswith('line '):
            continue
        lid = m.split()[1]
        p, d = line_audio(lid, tmp)
        at = to_output(t - t0, spans)
        s = max(at, last_end + GAP if placed else 0.0)
        if s - at > 0.1:
            print(f'warning: {lid} starts {s - at:.1f}s after its cue (paced on a different take?)')
        placed.append((p, s)); last_end = s + d
    total = max(kept, last_end + SCENE_TAIL)
    hold = total - kept
    a = os.path.join(tmp, scene + '.wav'); mix_lines(placed, total, a)
    sel = '+'.join(f'between(t,{x:.3f},{y:.3f})' for x, y in spans)
    vf = (f"select='{sel}',setpts=N/FRAME_RATE/TB,scale={W}:{H}:flags=lanczos,format=yuv420p"
          + (f',tpad=stop_mode=clone:stop_duration={hold:.3f}' if hold > 0.02 else ''))
    run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-i', a, '-filter_complex', f'[0:v]{vf}[v]',
         '-map', '[v]', '-map', '1:a', '-t', f'{total:.3f}', '-r', str(FPS), '-c:v', 'libx264', '-preset', 'medium',
         '-crf', '18', '-c:a', 'aac', '-b:a', '256k', '-ar', '48000', out])
    starts = [(m.split()[1], round(s, 2)) for (t, m), (_, s) in zip([x for x in marks if x[1].startswith('line ')], placed)]
    return total, starts, kept, hold


def main():
    args = sys.argv[1:]
    want = None
    if '--length' in args:
        i = args.index('--length'); want = float(args[i + 1]); del args[i:i + 2]
    cut = args[0] if args else 'pitch'
    out = args[1] if len(args) > 1 else os.path.join(V, 'out', cut + '_raw.mp4')
    os.makedirs(os.path.dirname(out), exist_ok=True)
    report, at = [], 0.0
    with tempfile.TemporaryDirectory() as tmp:
        parts = []
        items = CUTS[cut]
        for n, item in enumerate(items):
            part = os.path.join(tmp, f'{len(parts):02d}.mp4')
            if item[0] == 'card':
                extra = 0.0
                if want and n == len(items) - 1:
                    probe = os.path.join(tmp, 'probe.mp4')
                    t_card, _ = card_scene(item[1], item[2], tmp, probe)
                    extra = want - (at + t_card)
                    if extra < 0:
                        print(f'note: the video runs {-extra:.1f}s past --length {want}')
                total, starts = card_scene(item[1], item[2], tmp, part, extra)
                report.append(f'{at:6.1f}s  card {item[1]:<10} {total:5.1f}s')
            else:
                kind, name = item[0], item[1] if item[0] == 'rec' else '+'.join(item[1])
                src, marks = {'rec': footage, 'join': lambda x: joined(x, tmp), 'pair': lambda x: paired(x, tmp)}[kind](item[1])
                total, starts, kept, hold = rec_scene(name, src, marks, tmp, part)
                report.append(f'{at:6.1f}s  {name:<15} {total:5.1f}s  (footage {kept:.1f}s, held last frame {hold:.1f}s)')
            for lid, s in starts:
                report.append(f'           {at + s:6.1f}s  {lid}')
            parts.append(part); at += total
        lst = os.path.join(tmp, 'list.txt')
        open(lst, 'w').write(''.join(f"file '{p}'\n" for p in parts))
        run(['ffmpeg', '-v', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', '-movflags', '+faststart', out])
    print('\n'.join(report))
    print(f'{out}: {probe_dur(out):.1f}s')


if __name__ == '__main__':
    main()
