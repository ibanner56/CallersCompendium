#!/usr/bin/env python3
"""The guided tour's recorded scenes, as step lists for the app's `play`
(app/integration_test/repl.dart documents the steps).

  tour_scenes.py SCENE          the scene's steps, as JSON
  tour_scenes.py --list         every scene
  tour_scenes.py --base SCENE   its starting library (work/state/NAME)
  tour_scenes.py --size SCENE   its window size
  tour_scenes.py --open SCENE   a file it is opened with, if any

Each narration line gets a few on-screen beats in real time. `at(s)` waits
until `s` seconds into the line, so a beat lands on the word that names it
(script/word_times.py); a click arrives about 0.8 s after its step starts.
Menu navigation and network waits sit between cut() and resume().
"""
import json
import sys

SCENES, BASE, SIZE = {}, {}, {}


def scene(base='tourbase', size='2880x1620'):
    def add(f):
        SCENES[f.__name__], BASE[f.__name__], SIZE[f.__name__] = f, base, size
        return f
    return add


def click(text=None, **k): return dict(op='click', **({'text': text} if text else {}), **k)
def tip(t, **k): return dict(op='click', tip=t, **k)
def field(t, **k): return dict(op='click', text=t, any=True, **k)
def move(text=None, **k): return dict(op='move', **({'text': text} if text else {}), **k)
def pt(x, y, **k): return dict(op='click', x=x, y=y, **k)
def to(x, y, **k): return dict(op='move', x=x, y=y, **k)
def line(i, gap=0.6): return dict(op='line', id=i, gap=gap)
def end(tight=False): return dict(op='end', tight=tight)
def at(s): return dict(op='at', s=s)
def hold(s): return dict(op='hold', s=s)
def typ(s, **k): return dict(op='type', s=s, **k)
def key(s, **k): return dict(op='key', s=s, **k)
def wheel(n, each=0.12): return dict(op='wheel', n=n, each=each)
def wait(text=None, **k): return dict(op='wait', **({'has': text} if text else {}), **k)
def roll(lead=0.3): return dict(op='roll', lead=lead)
def paste(s, **k): return [dict(op='clip', s=s), key('ctrl+v', **k)]
CUT, RESUME = dict(op='cut'), dict(op='resume')
def cut(*steps): return [CUT, *steps, RESUME]


SHARE = dict(x=1347, y=28)      # the open dance's Share button (no tooltip of its own)
PERFORM_PROGRAM = 'Perform this program'


@scene()
def l_intro():
    return [
        to(900, 500), roll(),
        line('l_intro_2'), at(2.5), click('Airpants', after=0.5), at(4.9),
        cut(click('Programs', i=0), click('Saturday Contra Dance', i=0), to(1000, 300)),
        at(6.9), tip(PERFORM_PROGRAM, after=0.5), end(),
        line('l_intro_3'),
        cut(tip('Exit Perform mode'), click('Exit'), click('Collection', i=0),
            field('Search dances', after=0.8), to(250, 330)),
        at(4.0),
        cut(key('Escape'), click('Settings'), click('Defaults'), click(has='rogram defaults', after=0.8), click('Program templates', after=1),
            to(500, 200)),
        at(5.9),
        cut({**tip('Back'), 'if': 'Program templates'}, click('Experimental', after=0.8), to(620, 205)),
        to(620, 480, secs=2.0), end(),
        line('l_intro_4'), cut(click('Collection', i=0, after=0.8), to(300, 400)),
        at(0.8), wheel(12, 0.4), end(),
    ]


@scene(base='none')
def l_tour():
    return [
        to(700, 560), roll(),
        line('l_tour_1'), at(2.0), move('Collection', i=0), at(4.4), click('Programs', i=0),
        at(6.0), click('Settings', i=0), end(),
        line('l_tour_2'), at(0.5), key('ctrl+k', after=0.4), typ('rose', delay=110),
        at(3.0), cut(key('Escape')), click('Guide'), move(x=700, y=450), at(5.4), wheel(8, 0.25), end(),
        line('l_tour_3'), cut(click('Collection', i=0, after=0.8), to(300, 330)),
        at(2.9), click('The Baby Rose'), end(),
    ]


TITLES = "Fiddleheads\nPetronella\nThe Baby Rose\nHull's Victory\nHeartbeet Contra"


@scene()
def l_import():
    return [
        to(600, 300), roll(),
        line('l_import_1'), at(2.6), tip('Import dances'), at(4.4), click("The Caller's Box"), end(),
        line('l_import_2'), at(0.3), move("The Caller's Box", i=-1), at(1.5), move('ContraDB', i=-1),
        at(3.0), move(has='CSV'), at(4.2), move(has='text or Markdown'),
        at(5.6), move(has='JSON'), at(8.2), move(has='.USR'), end(),
        line('l_import_3'), at(2.7), click('a list of titles', after=0.5),
        field('Dance titles, one per line', after=0.1), at(4.6), *paste(TITLES, after=0.5), end(),
        line('l_import_4'), at(0.0), click('Review import', after=0.8),
        cut(wait('to import', **{'for': 120}), hold(0.4)), to(900, 300), end(),
        line('l_import_5'), end(),
        line('l_import_6'), wheel(6, 0.25), end(),
        line('l_import_7'), click('Import', after=0.3), cut(wait('Done', **{'for': 60}), click('Done')),
        end(),
    ]


@scene(base='none')
def l_published():
    return [
        to(700, 500), roll(),
        line('l_published_1'), at(1.1), click('Browse published collections', after=0.4),
        cut(wait('Michael Fuerst', **{'for': 60}), hold(0.8), to(500, 300)),
        at(3.6), move(has='Free and Open Dancing for All', i=0), end(),
    ]


@scene()
def l_search_online():
    return [
        to(700, 500), roll(),
        line('l_search_online_1'), at(0.3), pt(445, 132, after=1.0), end(),
        line('l_search_online_2'), end(),
    ]


@scene()
def l_dance():
    return [
        to(250, 500), wheel(14, 0.03), hold(0.5), roll(),
        line('l_dance_1'), at(0.0), click('The Nice Combination', i=0, after=0.6),
        at(4.7), move('A1', i=0), move('B2', i=0, secs=1.0), at(6.5), move(has='beats', i=0), end(),
        line('l_dance_2'), at(1.3), move('Improper', i=-1), at(2.6), move('Single', i=-1),
        at(5.0), move(has="via The Caller's Box"), at(6.6), move('Calling notes'), at(8.0), move('smooth', i=-1), end(),
        line('l_dance_3'), wheel(8, 0.1), end(),
        line('l_dance_4'), wheel(6, 0.1), end(),
        line('l_dance_5'), at(0.3), move('Edit'), at(1.9), to(1388, 28), at(2.9), to(**SHARE),
        at(4.7), click('Perform', after=0.5), end(),
    ]


@scene()
def l_share():
    return [
        click('Airpants', i=0), to(1000, 400), roll(0.2),
        line('l_share_1'), at(1.6), pt(**SHARE), at(2.7), move('Save dance file…'), at(4.2),
    ]


@scene(base='none')
def l_share_b():
    return [to(900, 420), hold(1.0), roll(0.2), hold(3.2), move('Import'), hold(3.0)]


SIMPLICITY = """circle left 3 places (6)
partner swing (10)
long lines forward and back
robins chain to neighbor
star left 4 places
once around the next neighbor by the right"""


@scene(base='none')
def l_author():
    return [
        to(600, 500), roll(),
        line('l_author_1'), at(4.0), click('New dance', after=0.9), typ('Simplicity Swing', delay=70),
        at(7.4), click('Credits, formation and music', after=0.4), move('stand still', i=0),
        move('stand still', i=7, secs=1.2), end(),
        line('l_author_2'), at(0.0), click('stand still', i=0, after=0.3), at(1.4), typ('sw', delay=250),
        at(3.5), click('swing', i=-1, after=0.8), end(),
        line('l_author_3'), at(1.0), click('partners', i=-1, after=0.6), click('neighbors', i=-1, after=0.4),
        at(3.9), click('none', i=-1, after=0.6), click('balance', i=-1, after=0.5),
        at(9.4), move(has='/ 64 beats'), end(),
        line('l_author_4'), end(),
        line('l_author_5'), end(),
        line('l_author_6'), end(),
    ]


@scene()
def l_types():
    return [
        click('New dance'), typ('My new dance', delay=20), to(700, 520), roll(),
        line('l_types_1'), at(3.0), click('Contra', i=-1, after=0.6), at(4.2), click('English (ECD)', i=-1, after=0.8), end(),
        line('l_types_2'), end(),
    ]


@scene()
def l_find():
    return [
        to(700, 500), roll(),
        line('l_find_1'), at(1.4), field('Search dances', after=0.2), typ('greenleaf', delay=120), end(),
        line('l_find_2'), cut(key('ctrl+a'), key('BackSpace'), hold(0.5)), click('Filters', after=0.8), end(),
        line('l_find_3'), at(5.0), cut(click(has='Filters')), click('By phrase', after=0.8), end(),
        line('l_find_4'), end(),
    ]


@scene(base='base')
def l_program():
    return [
        to(700, 500), roll(),
        line('l_program_1'), at(2.0), click('Programs', i=0), at(3.8), click('New program', after=0.6), end(),
        line('l_program_2'), end(),
        line('l_program_3'), end(),
        line('l_program_4'), end(),
        line('l_program_5'), end(),
        line('l_program_6'), end(),
    ]


@scene()
def l_templates():
    return [
        to(700, 500), roll(),
        line('l_templates_1'), at(3.7), click('Settings', i=0), at(4.9), click('Defaults'), end(),
        line('l_templates_2'),
        cut(click(has='rogram defaults', after=0.8), click('Program templates', after=1.0), click('Monthly contra dance', after=1.0), to(400, 420)),
        at(0.7), move('The Nice Combination'), at(1.6), move('Break', i=-1), at(4.0), move('Easy opener'),
        at(5.8), pt(1286, 203, after=0.5), end(),
        line('l_templates_3'),
        cut(key('Escape'), tip('Back'), tip('Back'), click('Programs', i=0), to(420, 640)),
        at(0.2), click('New program', after=0.6), at(2.2), click('Fill', after=0.6),
        at(4.6), tip('Replace with Simplicity Swing'), end(),
    ]


OPEN = {'l_share_b': 'work/Airpants.ccshare'}


def flat(x):
    return [y for s in x for y in (flat(s) if isinstance(s, list) else [s])]


def main():
    a = sys.argv[1:]
    if a[0] == '--list': print('\n'.join(SCENES))
    elif a[0] == '--base': print(BASE[a[1]])
    elif a[0] == '--size': print(SIZE[a[1]])
    elif a[0] == '--open': print(OPEN.get(a[1], ''))
    else: print(json.dumps(flat(SCENES[a[0]]()), indent=0, ensure_ascii=False))


if __name__ == '__main__':
    main()
