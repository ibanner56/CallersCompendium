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
        line('l_search_online_1'), at(0.0), pt(445, 132, after=0.6), at(1.2), click('Title', i=-1, after=0.3),
        at(2.6), move('Author', i=-1), at(4.1), move('Figure', i=-1), end(),
        line('l_search_online_2'),
        cut(click('Author', i=-1), pt(130, 88, after=0.3), typ('Hubert', delay=30), wait('Backtrack Contra', **{'for': 60}), hold(1.0),
            to(260, 250)),
        at(0.2), click('Backtrack Contra', i=0, after=0.3), cut(wait('Import', **{'for': 30}), hold(0.5)),
        at(2.6), click('Import', i=-1, after=0.2), cut(hold(4.0)), end(),
    ]


@scene()
def l_dance():
    return [
        to(250, 500), wheel(40, 0.03), hold(0.4), wheel(-6, 0.03), hold(0.5), to(700, 450), roll(),
        line('l_dance_1'), at(0.0), click('The Nice Combination', i=0, after=0.3),
        at(4.7), move('A1', i=0), move('B2', i=0, secs=1.0), at(6.5), move(has='beats', i=0), end(),
        line('l_dance_2'), at(1.3), move('Improper', i=-1), at(2.6), move('Single', i=-1),
        at(5.0), move(has="via The Caller's Box"), at(6.6), move('Calling notes'), at(8.0), move('smooth', i=-1), end(),
        line('l_dance_3'), cut(to(900, 600), wheel(8, 0.03), hold(0.5)), at(0.7), click(has='Links (', after=0.3),
        at(2.0), move("The Caller's Box", i=-1), at(3.9), move(has='youtube.com', i=1), end(),
        line('l_dance_4'), cut(click('Links'), to(900, 600), wheel(6, 0.03), hold(0.4)), at(0.6), move('December Contra Dance', i=-1),
        at(3.2), move(has='in the first half'), end(),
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
        at(7.2), click('Credits, formation and music', after=0.4), move('stand still', i=0),
        move('stand still', i=-1, secs=1.2), end(),
        line('l_author_2'), at(0.0), click('stand still', i=0, after=0.3), at(1.4), typ('sw', delay=250),
        at(3.5), click('swing', i=-1, after=0.8), end(),
        line('l_author_3'), at(0.9), click('partners', i=-1, after=0.6), click('neighbors', i=-1, after=0.4),
        at(3.7), click('none', i=-1, after=0.6), click('balance', i=-1, after=0.5),
        at(6.6), cut(click('neighbor balance & swing', i=0), click('stand still', i=0, after=0.3), typ('circle', delay=30),
                     key('Return', after=0.6), move('direction', any=True)),
        at(7.2), move('places', any=True, dy=14), at(8.3), move('single file'),
        at(9.4), cut(click('circle left 3 places', i=0, after=0.6), to(300, 740)),
        at(9.8), move(has='/ 64 beats'), end(),
        line('l_author_4'),
        cut(*[x for _ in range(7) for x in (pt(1405, 369, after=0.35), click('Delete', after=0.35))], to(300, 480)),
        at(0.8), click('Add figure', i=0, after=0.6), click('Add figures from text…', after=0.7),
        at(4.4), *paste(SIMPLICITY, after=0.4), to(620, 560), end(),
        line('l_author_5'), end(),
        line('l_author_6'), at(0.0), click('Add figures', i=-1, after=0.6), at(1.5), move(has='once around the next'),
        at(4.1), field('Calling notes', after=0.1), typ('Good for new dancers.', delay=45),
        at(6.4), move(tip='Undo (Ctrl+Z)'), at(7.2), move(tip='Redo (Ctrl+Shift+Z)'), at(8.0), click('Save', after=1.2), end(),
    ]


@scene()
def l_types():
    return [
        click('New dance'), to(700, 520), roll(),
        line('l_types_1'), at(2.8), click('Contra', i=-1, after=0.6), at(4.0), click('English (ECD)', i=-1, after=0.8),
        at(6.4), move('Duple minor'), end(),
        line('l_types_2'), at(0.6), click('Duple minor', after=0.8),
        at(2.5), cut(key('Escape'), click('Phrase structure', after=0.8), to(560, 700)),
        move('Beats per bar', any=True, dy=16), at(3.3), move('Key', any=True), at(4.5), move('Bars per phrase', any=True, dy=16),
        at(6.0), cut(click('English (ECD)', i=0, after=0.6), click('Square', i=-1, after=0.8),
                     click('Credits, formation and music'), click('stand still', i=0, after=0.3),
                     typ('promenade', delay=30), key('Return', after=0.6), move('everyone', i=-1)),
        at(6.2), click('everyone', i=-1, after=0.1), at(7.1), move('heads', i=-1), at(7.6), move('sides', i=-1),
        at(8.3), move('corners', i=-1), at(8.9), move('partners', i=-1), end(),
    ]


@scene()
def l_find():
    return [
        to(700, 500), roll(),
        line('l_find_1'), at(1.2), pt(130, 98, after=0.2), typ('greenleaf', delay=110), end(),
        line('l_find_2'), cut(key('ctrl+a'), key('BackSpace'), key('Escape', after=0.5)), click('Filters', after=0.5),
        at(1.4), move('Becket (CW)', i=0), at(2.5), to(422, 698), at(3.4), wheel(9, 0.1),
        at(4.6), move('Calling history'), end(),
        line('l_find_3'), at(5.0), cut(wheel(-20, 0.02), click(has='Filters'), move('By phrase')),
        click('By phrase', after=0.6), at(6.6), click('Contains', any=True, i=0, after=0.1), typ('swing', delay=90, after=0.3),
        click('swing', i=1, after=0.6), end(),
        line('l_find_4'), cut(click(has='By phrase · 1', after=0.6), to(300, 90)),
        at(0.9), tip('More actions', i=0, after=0.3), click('Save this search…', after=0.2),
        cut(typ('Starts with a swing', delay=35)), click('Save', after=0.3),
        at(4.4), cut(hold(4.0), pt(303, 97), key('Escape', after=0.5), to(300, 160)), pt(130, 98, after=0.8),
        at(6.8), click('Starts with a swing', i=-1, after=1.0), end(),
    ]


@scene(base='base')
def l_program():
    return [
        to(700, 500), roll(),
        line('l_program_1'), at(1.6), click('Programs', i=0), at(3.6), click('New program', after=0.3), cut(hold(1.2)), typ('Friday Night Contra', delay=30, after=0.1),
        at(5.3), cut(click('Set date'), tip('Switch to input'), key('ctrl+a'), typ('1/15/2027', delay=20), click('OK', after=0.6),
                     click('More details', after=0.6), field('Venue', after=0.3), typ('Grange Hall', delay=30, after=0.3),
                     field('Band', after=0.3), typ('The Fiddleheads', delay=30, after=0.3), move('Event date', i=0)),
        at(6.3), move('Venue', i=0, secs=0.4), at(7.0), move('Band', i=0, secs=0.4),
        at(8.0), cut(click('Set', i=0), click('OK'), click('Set', i=0), pt(803, 351), click('OK', after=0.6), move('19:30')),
        at(8.8), move('22:30'), end(),
        line('l_program_2'), cut(click('More details', after=0.6), tip('Add The Baby Rose', after=0.6), to(1300, 330)),
        at(0.0), tip('Add Airpants', after=0.1),
        at(1.7), dict(op='drag', x=76, y=543, by_x=0, by_y=-62, over=0.5, after=0.1),
        at(3.8), click('Insert break', after=0.2),
        at(5.0), cut(click('Add note or break'), typ('Waltz', delay=60), move('Add', i=-1)), hold(0.4), click('Add', i=-1), end(),
        line('l_program_3'),
        cut(to(1000, 600), wheel(10, 0.03), hold(0.4), tip('Add Heartbeat Contra'), tip('Add Frederick Contra'),
            tip('Add A Crafty Wave'), tip('Add Chorus Jig'), *[dict(op='gone', has='Added "'), hold(0.5)] * 6, to(500, 600), wheel(4, 0.03), hold(0.4)),
        at(0.1), tip('More actions for Frederick Contra', after=0.4), click('Mark as alternate'), end(),
        line('l_program_4'), at(0.0), click('Matrix', after=0.6), at(5.9), move('Airpants'), move('Chorus Jig', secs=0.9),
        at(7.6), move(has='balance the ring'), end(),
        line('l_program_5'), at(0.6), move('Introduced here', dx=-60), at(3.0), move('Shares beats with an adjacent dance', dx=-120),
        at(5.0), to(383, 341), at(6.2), to(383, 389), end(),
        line('l_program_6'), cut(click('Save', after=1.2), to(1000, 500)), at(0.4), pt(1235, 51, after=0.3), at(1.6), move('Export / print PDF'), at(2.6), move('Share set list (text)'),
        at(4.0), move('Save program file…'), at(6.3), move('Add to calendar (.ics)'), end(),
    ]


# A made-up calendar in this repository; the app fetches it over the network.
GIGS = ('https://raw.githubusercontent.com/ibanner56/CallersCompendium/'
        'isaacbanner/laughing-curie-5vprqo/video/assets/gigs.ics')


@scene()
def l_templates():
    return [
        to(700, 500), roll(),
        line('l_templates_1'), at(3.2), click('Settings', i=0), at(4.5), click('Defaults'), end(),
        line('l_templates_2'),
        cut(click(has='rogram defaults', after=0.8), click('Program templates', after=1.0), click('Monthly contra dance', after=1.0), to(400, 420)),
        at(0.7), move('The Nice Combination'), at(1.6), move('Break', i=-1), at(4.0), move('Easy opener'),
        at(5.8), pt(1286, 203, after=0.5), end(),
        line('l_templates_3'),
        cut(key('Escape'), tip('Back'), tip('Back'), click('Programs', i=0), to(420, 640)),
        at(0.2), click('New program', after=0.6), at(2.2), click('Fill', after=0.6),
        at(4.6), tip('Replace with Simplicity Swing'), end(),
        line('l_templates_4'),
        cut(tip('Back'), {**click('Discard'), 'if': 'Discard'}, click('Programs', i=0), pt(350, 28), click('From calendar', after=1),
            field('Calendar address'), *paste(GIGS, after=0.4), to(900, 500)),
        at(1.7), click('Fetch events', after=0.2), cut(wait('new events', **{'for': 60}), hold(0.6)),
        at(3.8), click('Import', i=-1, after=0.3), cut(wait('March Contra Dance', **{'for': 30}), hold(0.8)),
        at(5.0), move('February Contra Dance', i=0), end(),
    ]


@scene()
def l_perform():
    return [
        click('Programs', i=0), click('Saturday Contra Dance', i=0), to(900, 400), roll(),
        line('l_perform_1'), at(1.0), tip(PERFORM_PROGRAM, after=0.5), to(700, 300), end(),
        line('l_perform_2'), at(0.9), key('Right'), at(2.0), key('Right'), at(3.0), pt(76, 769), at(4.4), to(430, 782),
        at(6.4), to(530, 782), end(),
        line('l_perform_3'), at(0.0), tip('Tap tempo', after=0.1), cut(hold(0.6), to(720, 575)), *[dict(op='press', after=0.42)] * 5,
        at(3.7), cut(key('Escape', after=0.6)), at(4.2), tip('Walkthrough done — start the dance', after=0.4), end(),
        line('l_perform_4'), at(4.0), tip('Adjust program', after=0.6), at(6.6), click('Swap this dance', after=0.6),
        at(8.8), move('Same formation'), at(9.8), move('No repeats'), at(10.9), tip('Replace with Simplicity Swing', after=0.6),
        at(13.2), move('1 alternate'), end(),
    ]


@scene()
def l_dialect():
    return [
        to(700, 500), roll(),
        line('l_dialect_1'), at(1.2), click('Settings', i=0), at(2.8), click('Dialect'), end(),
        line('l_dialect_2'),
        cut(click('New dialect'), click('Create', after=1), to(700, 420)),
        at(0.9), move('Role terms'), at(2.7), move('Move substitutions'), at(4.4), move('Discouraged terms'), end(),
        line('l_dialect_3'), cut(tip('Back'), {**click('Discard'), 'if': 'Discard'}, hold(0.5), to(700, 560)),
        at(0.0), move('Larks/Robins'), at(2.0), move('Leads/Follows'),
        at(4.0), cut(click('New dialect'), key('ctrl+a'), typ('Larks and Ravens', delay=20), click('Create', after=1),
                     field('Singular', i=0, after=0.2)),
        at(4.4), typ('lark', delay=90, after=0.1), at(5.5), field('Singular', i=1, after=0.1), typ('raven', delay=90, after=0.1),
        at(7.0), move('Preview', dy=90), end(),
        line('l_dialect_4'),
        cut(click('Save', after=1), click('Larks and Ravens'), click('Collection', i=0), click('Airpants', after=0.8), to(900, 400)),
        at(1.4), move(has='ravens allemande'), at(4.0), pt(130, 98, after=0.1), typ('chain', delay=100),
        at(8.3), cut(key('Escape'), click('Settings', i=0), click('Dialect', after=0.6), to(560, 330)),
        click('English (ECD)', after=0.3), click('Square', after=0.3),
        at(10.5), cut(click('Programs', i=0), click('Saturday Contra Dance', i=0), click('Edit program', after=1), click('More details'),
                      to(300, 600), wheel(12, 0.03), hold(0.5)),
        at(10.9), click('Use app dialect', after=0.5), at(12.4), click('Larks and Ravens', i=-1), end(),
    ]


def turn_on(*sections):
    """Turns experimental features on, off camera, leaving their sections closed."""
    return [click('Settings', i=0), click('Experimental'),
            *[x for n in sections for x in (click(n, i=0, after=0.7), click(type='Switch', i=0, after=0.6), click(n, i=0, after=0.7))]]


@scene()
def l_lab():
    return [
        click('Settings', i=0), to(900, 560), roll(),
        line('l_lab_1'), at(0.7), click('Glossary & custom figures', after=0.4), at(2.7), click(type='Switch', i=0, after=0.3),
        click(type='Switch', i=1, after=0.3), end(),
        line('l_lab_2'), cut(click('Glossary', i=0, after=1.0), to(230, 420)),
        at(0.4), wheel(5, 0.2), at(2.9), click('ECD', after=0.3), at(3.9), click('Square', after=0.3),
        at(5.1), cut(click('Contra'), field('Search figures'), typ('dosido', after=0.7), click('dosido', i=-1, after=0.8), to(900, 60)),
        move(has='Two dancers face each other', i=-1), at(7.2), move('do si do'),
        at(9.0), click('Add notes', after=0.5), typ('Great for beginners.', delay=60), end(),
    ]


@scene()
def l_custom():
    return [
        click('Settings', i=0), click('Glossary & custom figures'), click(type='Switch', i=0), click(type='Switch', i=1),
        click('Glossary', i=0, after=1.0), to(900, 400), roll(),
        line('l_custom_1'), at(0.6), tip('Add your figure', after=0.6), cut(field('Name', after=0.3)), typ('Box the gnat and swing', delay=45), end(),
        line('l_custom_2'),
        cut(field('Definition'), typ('Balance, box the gnat, and swing the same person.', delay=10), to(700, 600), wheel(20, 0.03),
            click('Add first figure'), typ('box the gn', delay=30), key('Return', after=0.8), to(700, 700), wheel(20, 0.03), hold(0.4),
            click('Add figure', i=-1), typ('swing', delay=30), key('Return', after=0.8), wheel(10, 0.03), hold(0.3),
            click('partners', i=-1), click('neighbors', i=-1, after=0.6), click('neighbor swing', after=0.8), to(900, 420)),
        at(0.3), move('neighbor balance & box the gnat'), move('neighbor swing', secs=0.8),
        at(2.3), click('New figure', after=0.5), at(4.0), move('Wording', any=True, i=-1), at(5.0), move('Add parameter'), end(),
        line('l_custom_3'),
        cut(click('Combination'), click('Save', after=1.2), click('Collection', i=0), click('New dance', after=1.2),
            click('Credits, formation and music'), click('stand still', i=0, after=0.3)),
        at(0.5), typ('box', delay=120), at(1.6), click('Box the gnat and swing', i=-1, after=0.8), end(),
    ]


@scene()
def l_exp():
    return [
        to(700, 500), roll(),
        line('l_exp_1'), at(1.6), click('Settings', i=0), at(3.0), click('Experimental', after=0.3),
        at(4.8), click('Repertoire', i=0, after=0.3), at(6.0), click(type='Switch', i=0, after=0.3), end(),
        line('l_exp_2'),
        cut(click('Collection', i=0), tip('More actions', i=0), click('Repertoire', after=1.5), to(700, 60)),
        at(0.8), move('Most called'), at(1.7), move(has='Least called'), at(3.0), wheel(8, 0.05), move('Never called', i=0),
        at(4.7), wheel(14, 0.05), at(5.9), move('Authors you call'), end(),
    ]


@scene()
def l_validate():
    return [
        click('Settings', i=0), click('Experimental'), click('Dance validation', i=0), to(800, 500), roll(),
        line('l_validate_1'), at(0.4), click(type='Switch', i=0, after=0.5),
        at(3.5), cut(click('Collection', i=0), click('The Baby Rose', i=0, after=1.2), to(700, 300)),
        at(4.0), move('A1', i=0), move('B2', i=0, secs=2.2), at(8.4), move(has='Verified'), end(),
        line('l_validate_2'), at(2.6), click('Edit', after=1.0),
        at(5.6), click('circle left 3 places', after=0.4), field('places', after=0.1), key('ctrl+a', after=0.1), typ('4', after=0.2), key('Tab', after=0.2), end(),
        line('l_validate_3'), cut(click(has='circle left 4', i=0, after=1.0), to(700, 560)),
        at(1.9), click(has="didn't fit", after=0.6), at(5.4), move(has="couldn't be danced"), end(),
        line('l_validate_4'), end(),
    ]


@scene()
def l_suggest():
    return [
        *turn_on('Suggestions', 'Event rules'), click('Programs', i=0), click('Sunday Contra Dance', i=0), wait('Edit program'), hold(0.5), click('Edit program', after=1.5),
        to(700, 500), roll(),
        line('l_suggest_1'), at(0.2), tip('Sort by (Title)', after=0.3), click('Suggested', after=1.0),
        at(3.0), move(has='new moves for tonight', i=0), at(4.4), move(has='Lisa Greenleaf'), at(6.8), move(has='Never called at', i=0), end(),
        line('l_suggest_2'), at(0.0), pt(1329, 339, after=0.8), end(),
        line('l_suggest_3'), cut(key('Escape', after=0.6), to(500, 500)),
        at(0.2), click('Rules', after=0.5), at(1.4), click(has='New rule', after=0.6),
        at(3.1), cut(field('Which dances'), click('Becket dances', i=-1, after=0.8), to(700, 420)),
        move('At most'), at(4.9), click('Any two neighboring dances', after=0.4),
        at(6.4), cut(click('Save', after=1.0), key('Escape', after=0.6), tip('Sort by (Suggested)'), click('Title', i=-1),
                     field('Find a dance'), typ('march', after=0.8), tip('Add March for Andrea'),
                     dict(op='gone', has='Added "'), to(300, 650), wheel(6, 0.03), hold(0.5)),
        at(6.8), pt(555, 673, after=0.8), end(),
    ]


@scene()
def l_weekend():
    return [
        *turn_on('Weekends and series'), click('Programs', i=0), tip('More actions', i=0), click('Select programs', after=0.8),
        click('Saturday Contra Dance', i=0), to(700, 450), roll(),
        line('l_weekend_1'), at(0.4), click('Sunday Contra Dance', i=0, after=0.1), at(1.9), tip('Combined view', after=0.6), at(4.2), click('Repeats', after=1.0), end(),
    ]


@scene()
def l_cards():
    return [
        *turn_on('Calling cards'), click('Calling cards', i=0, after=0.8), to(800, 740), roll(),
        line('l_cards_1'), at(0.3), click('Card layout', after=0.2), cut(hold(2.5)), at(2.6), to(1080, 260),
        at(4.4), cut(tip('Back'), click('Collection', i=0), click('Airpants', i=0, after=0.8), pt(**SHARE), move('Copy dance')),
        move('Print calling card'),
        at(5.6), cut(key('Escape'), click('Programs', i=0), click('Saturday Contra Dance', i=0, after=0.8), pt(1235, 51), move('Copy set list')),
        move('Print calling cards'),
        at(6.8), cut(key('Escape'), click('Collection', i=0), tip('More actions', i=0), click('Select dances'), click('Airpants', i=0),
                     click('The Baby Rose', i=0), click('Apples and Caramel', i=0), pt(461, 28), move('Print calling cards', dy=-40)),
        move('Print calling cards'), end(),
    ]


# Device Sync, with the real server. l_sync_a and l_sync_b are two devices, recorded
# one after the other in half-width windows and shown side by side: A leaves its
# phrase in PHRASE and B types it. What A does after its trailing CUT is off camera.
# l_sync_end, not part of the video, deletes the store from A's side. Run it after
# every l_sync_a, before the next one, and check that it says ok.
PHRASE = 'work/phrase.txt'
SYNC_SWITCH = dict(x=626, y=193)


@scene()
def l_sync():
    return [
        to(800, 500), roll(),
        line('l_sync_1'), at(0.9), click('Settings', i=0, after=0.3), at(2.2), click('Device Sync', after=0.6),
        at(5.0), move(has='Keep your library in step', secs=0.8), at(7.4), move(has='Off by default', secs=0.8), end(),
    ]


@scene(size='1360x1480')
def l_sync_a():
    return [
        click('Settings', i=0), click('Device Sync', after=0.8), to(340, 420), roll(),
        line('l_sync_2'), at(0.8), pt(**SYNC_SWITCH, after=0.3),
        cut(click('Connect', after=0.8), to(340, 300)), at(2.0), click('Create a new store', after=0.2),
        cut(wait('Four words'), hold(1.0), to(70, 125)), at(5.0), to(330, 125, secs=1.8), end(),
        CUT, dict(op='save', i=0, file=PHRASE), to(340, 500), wheel(20, 0.03), hold(0.4), click('Not now'),
        click('Continue'), wait('the first sync has finished'), hold(1),
    ]


@scene(base='none', size='1360x1480')
def l_sync_b():
    return [
        to(340, 560), roll(),
        line('l_sync_2b'), at(0.5),
        cut(click('Settings', i=0), click('Device Sync', after=0.8), pt(**SYNC_SWITCH), click('Connect', after=0.8), to(340, 400)),
        at(1.0), click('Connect to an existing store', after=0.2), cut(hold(1.0), pt(340, 95, after=0.6)),
        at(3.1), dict(op='type', file=PHRASE, delay=35), end(),
        line('l_sync_2c'),
        cut(to(340, 500), wheel(25, 0.03), hold(0.4), click('Not now'), click('Continue'), wait('the first sync has finished'),
            click('OK', after=0.8), tip('Back', after=0.6), click('Collection', i=-1, after=1), to(340, 440)),
        at(1.0), wheel(8, 0.25), hold(0.6), end(),
    ]


@scene(base='l_sync_a', size='1360x1480')
def l_sync_end():
    return [
        click('Settings', i=0), click('Device Sync', after=1), roll(), to(340, 500), wheel(25, 0.03), hold(0.5),
        click('Disconnect all devices and delete the store'), click('Delete the store'), wait('Not connected to a store yet'), hold(1),
    ]


@scene()
def l_sync_backup():
    return [
        click('Settings', i=0), to(900, 600), wheel(40, 0.02), hold(0.5), roll(),
        line('l_sync_3'), at(2.0), move('Backup reminder'), at(4.0), move('Export', i=0), at(7.5), move('Restore'), end(),
    ]


@scene()
def l_outro():
    return [
        to(700, 500), roll(),
        line('l_outro_1'), at(2.2), key('ctrl+k', after=0.2), typ('heart', delay=60),
        at(4.4), cut(key('Escape'), click('Settings', i=0), click('Appearance'), click('Theme', i=-1, after=0.8), move('High contrast')),
        click('High contrast', after=0.4),
        at(6.8), cut({**tip('Back'), 'if': 'Soft dark'}, click('General'), click('System default', i=0), to(1290, 180)),
        to(1290, 480, secs=1.5), end(),
        line('l_outro_2'),
        cut(key('Escape'), click('Appearance'), click('Theme', i=-1, after=0.8), click('Soft dark', after=0.6),
            {**tip('Back'), 'if': 'High contrast'}, click('Collection', i=0), click('Airpants', i=0, after=0.8), to(900, 500)),
        at(3.0), wheel(5, 0.3), end(),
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
