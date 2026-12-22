#!/usr/bin/env python3
"""Writes teleprompter/teleprompter.html (the published voice-over page) from
script/narration.py. Each line's target time comes from vo/pace.json when a
recorded duration exists, else from the reader's measured pace (words / WPS).
Pitch lines listed in narration.REUSED keep their earlier takes and are left out."""
import importlib.util, json, os
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WPS = 2.65  # measured from the maintainer's first pitch takes

def narration():
    spec = importlib.util.spec_from_file_location('narr', os.path.join(V, 'script', 'narration.py'))
    m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); return m

def main():
    n = narration()
    pace_path = os.path.join(V, 'vo', 'pace.json')
    pace = json.load(open(pace_path)) if os.path.exists(pace_path) else {}
    scenes = []
    reused = getattr(n, 'REUSED', set())
    for group, rows in (('Short pitch', n.PITCH), ('Guided tour', n.LONG)):
        for sid, title, on, lines in rows:
            todo = [(l, t) for l, t in lines if l not in reused]
            if not todo:
                continue          # every line of this scene is already recorded
            if len(todo) < len(lines):
                kept = len(lines) - len(todo)
                on = (f'Record only the {"line" if len(todo) == 1 else "lines"} below; '
                      + ('your earlier take of the other line is kept. ' if kept == 1
                         else f'your earlier takes of the other {kept} lines are kept. ') + on)
            scenes.append({'id': sid, 'group': group, 'title': title, 'onscreen': on,
                           'lines': [{'id': l, 'text': t, 'secs': round(pace.get(l, len(t.split()) / WPS), 2)} for l, t in todo]})
    tpl = open(os.path.join(V, 'teleprompter', 'template.html')).read()
    out = os.path.join(V, 'teleprompter', 'teleprompter.html')
    open(out, 'w').write(tpl.replace('/*DATA*/null', json.dumps({'scenes': scenes}, ensure_ascii=False)))
    print(out, len(scenes), 'scenes', sum(len(s['lines']) for s in scenes), 'lines')

if __name__ == '__main__':
    main()
