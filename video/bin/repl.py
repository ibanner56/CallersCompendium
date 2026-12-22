#!/usr/bin/env python3
"""Send one command to a running `run_scene.sh repl` and print the screen texts.
  repl.py '{"op":"click","text":"Import dances"}'   (see app/integration_test/repl.dart)
Writes work/repl/shot.png (half size) for a look at the screen."""
import json, os, subprocess, sys, time
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(V, 'work', 'repl')
c = json.loads(sys.argv[1]); c['id'] = time.time()
out = os.path.join(D, 'out.json')
tmp = os.path.join(D, 'cmd.tmp'); json.dump(c, open(tmp, 'w')); os.rename(tmp, os.path.join(D, 'cmd.json'))
for _ in range(1200):
    time.sleep(0.25)
    try:
        r = json.load(open(out))
    except Exception:
        continue
    if r.get('id') == c['id']:
        break
else:
    sys.exit('no answer')
if r.get('error'): print('ERROR:', r['error'])
for k in ('rect', 'count'):
    if k in r: print(k, r[k])
if c.get('quiet'): sys.exit()
print(r.get('texts', ''))
png = os.path.join(V, 'work', 'rec', 'repl.repl.png')
if os.path.exists(png) and c.get('shot') is not False:
    subprocess.run(['convert', png, '-resize', '50%', os.path.join(D, 'shot.png')])
