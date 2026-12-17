#!/usr/bin/env python3
"""Drive an Android emulator by on-screen text, for the store screenshot run.

    python3 tools/store-screenshots/android_ui.py dump
    python3 tools/store-screenshots/android_ui.py tap "<text or content-desc substring>" [index]

`dump` prints each labelled node's bounds and its text | content-desc.
`tap` taps the centre of the index-th node (default 0) whose label contains
the substring, case-insensitively, and exits 1 if there is none.

Taps only: `adb shell input keyevent` takes Android out of touch mode, and the
app then draws a keyboard-focus ring round the whole window, which ends up in
the capture. Hide the soft keyboard with the navigation bar's chevron instead.
Runs plain `adb`, which refuses to act when more than one device is attached:
run one emulator at a time, or set ANDROID_SERIAL. adb is found under
$ANDROID_HOME, or the Android Studio default on macOS.
"""
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ADB = os.path.join(os.environ.get('ANDROID_HOME', os.path.expanduser('~/Library/Android/sdk')),
                   'platform-tools', 'adb')


def dump():
    subprocess.run([ADB, 'shell', 'uiautomator', 'dump', '/sdcard/ui.xml'], capture_output=True, check=True)
    xml = subprocess.run([ADB, 'exec-out', 'cat', '/sdcard/ui.xml'], capture_output=True, check=True).stdout
    subprocess.run([ADB, 'shell', 'rm', '-f', '/sdcard/ui.xml'], capture_output=True)
    return ET.fromstring(xml)


def nodes(root):
    for n in root.iter('node'):
        label = (n.get('text') or '') + ' | ' + (n.get('content-desc') or '')
        if label.strip(' |'):
            yield label.replace('\n', ' / '), list(map(int, re.findall(r'\d+', n.get('bounds'))))


def main(argv):
    if len(argv) < 2 or argv[1] not in ('dump', 'tap') or (argv[1] == 'tap' and len(argv) < 3):
        print(__doc__)
        return 2
    root = dump()
    if argv[1] == 'dump':
        for label, b in nodes(root):
            print(b, label[:110])
        return 0
    query = argv[2].lower()
    index = int(argv[3]) if len(argv) > 3 else 0
    matches = [(label, b) for label, b in nodes(root) if query in label.lower()]
    if len(matches) <= index:
        print('NOT FOUND', query)
        return 1
    label, b = matches[index]
    x, y = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2
    subprocess.run([ADB, 'shell', 'input', 'tap', str(x), str(y)], check=True)
    print('tapped', label[:80], x, y)
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
