#!/usr/bin/env python3
"""Write review.html beside this script: every capture set in one row each,
for checking the sets side by side (same order, no banner, no real contacts).

    python3 tools/store-screenshots/make_review.py

review.html is a local viewing aid and is not committed.
"""
import html
import os

HERE = os.path.dirname(os.path.abspath(__file__))
CAPTURES = os.path.join(HERE, 'captures')

parts = ['<!DOCTYPE html><meta charset="utf-8"><title>Store screenshots review</title>'
         '<style>body{font:14px system-ui;margin:16px;background:#ddd}h2{margin:24px 0 8px}'
         '.row{display:flex;gap:8px;align-items:flex-start;overflow-x:auto}figure{margin:0;text-align:center}'
         'img{height:420px;border:1px solid #888}figcaption{font-size:12px}</style>']
for folder in sorted(os.listdir(CAPTURES)):
    pngs = sorted(f for f in os.listdir(os.path.join(CAPTURES, folder)) if f.endswith('.png'))
    if not pngs:
        continue
    parts.append('<h2>%s</h2><div class="row">' % html.escape(folder))
    for name in pngs:
        src = html.escape('captures/%s/%s' % (folder, name))
        parts.append('<figure><img src="%s"><figcaption>%s</figcaption></figure>' % (src, html.escape(name)))
    parts.append('</div>')
with open(os.path.join(HERE, 'review.html'), 'w') as f:
    f.write('\n'.join(parts) + '\n')
print('wrote', os.path.join(HERE, 'review.html'))
