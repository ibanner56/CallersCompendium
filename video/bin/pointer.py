#!/usr/bin/env python3
"""A long-running pointer for the recording harness: reads commands on stdin
and answers "ok" on stdout, so the app never forks a process per mouse step.
  move X Y      warp the pointer (screen pixels)
  down / up     press / release the left button
  click         press and release the left button
  wheel N       N notches (positive scrolls down)
  where         answer "X Y"
Uses the XTest extension, as a real device would appear to the app."""
import sys, time
from Xlib import X, display
from Xlib.ext import xtest
d = display.Display()
root = d.screen().root
def out(s):
    sys.stdout.write(s + '\n'); sys.stdout.flush()
for line in sys.stdin:
    p = line.split()
    if not p:
        continue
    c = p[0]
    if c == 'move':
        xtest.fake_input(d, X.MotionNotify, x=int(p[1]), y=int(p[2]))
    elif c in ('down', 'click'):
        xtest.fake_input(d, X.ButtonPress, 1)
        if c == 'click':
            d.sync(); time.sleep(0.04); xtest.fake_input(d, X.ButtonRelease, 1)
    elif c == 'up':
        xtest.fake_input(d, X.ButtonRelease, 1)
    elif c == 'wheel':
        b = 5 if int(p[1]) > 0 else 4
        for _ in range(abs(int(p[1]))):
            xtest.fake_input(d, X.ButtonPress, b); xtest.fake_input(d, X.ButtonRelease, b)
    elif c == 'where':
        q = root.query_pointer(); d.sync(); out(f'{q.root_x} {q.root_y}'); continue
    d.sync()
    out('ok')
