#!/usr/bin/env python3
"""Fill vo/pace.json with estimated line lengths (words / 2.65 per second, the
narrator's measured pace) for any line that has no recorded length yet, so
scenes can be rehearsed before the takes arrive. Recorded lengths, written by
split_takes.py, are never overwritten."""
import importlib.util, json, os
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WPS = 2.65
spec = importlib.util.spec_from_file_location('narr', os.path.join(V, 'script', 'narration.py'))
n = importlib.util.module_from_spec(spec); spec.loader.exec_module(n)
path = os.path.join(V, 'vo', 'pace.json')
os.makedirs(os.path.dirname(path), exist_ok=True)
pace = json.load(open(path)) if os.path.exists(path) else {}
added = 0
for _sid, _t, _o, lines in n.PITCH + n.LONG:
    for lid, text in lines:
        if lid not in pace:
            pace[lid] = round(len(text.split()) / WPS + 0.3, 2); added += 1
json.dump(pace, open(path, 'w'), indent=1, sort_keys=True)
print(f'{path}: {added} estimated, {len(pace) - added} kept')
