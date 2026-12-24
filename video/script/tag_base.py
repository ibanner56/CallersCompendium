#!/usr/bin/env python3
"""Give the tour's demo library (work/state/tourbase) ratings and tags, so the
Filters panel has them to show, and planned minutes on Saturday's slots, so
Perform mode offers "Walkthrough done". Filming data only: never run on a real library."""
import glob, os, sqlite3, time
V = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
db = glob.glob(os.path.join(V, 'work', 'state', 'tourbase', 'data', '*', 'compendium.sqlite'))[0]
TAGS = {'easy opener': ['Simplicity Swing', 'The Baby Rose', 'Airpants', 'Heartbeat Contra'],
        'smooth': ['The Nice Combination', 'Poetry in Motion', 'Frederick Contra', 'Last Hey'],
        'last dance': ['March for Andrea', 'Sleepless at Pinewoods'],
        'chestnut': ['Chorus Jig', 'Money Musk', "Rory O'More"]}
RATING = {'Simplicity Swing': 5, 'The Baby Rose': 4, 'Airpants': 4, 'The Nice Combination': 5,
          'Heartbeat Contra': 4, 'Chorus Jig': 5, 'Poetry in Motion': 4, 'The Carousel': 3}
c = sqlite3.connect(db); now = int(time.time())
ids = {t: i for i, t in c.execute('select id, title from dances')}
for n, (tag, dances) in enumerate(TAGS.items()):
    tid = f'tour-tag-{n}'
    c.execute('insert or ignore into tags(id, name, updated_at, existence_at) values (?,?,?,?)', (tid, tag, now, now))
    c.executemany('insert or ignore into dance_tags values (?,?)', [(ids[d], tid) for d in dances])
for d, r in RATING.items():
    c.execute('update dances set rating=? where id=?', (r, ids[d]))
c.execute("""update program_slots set walkthrough_minutes=4, dance_minutes=8 where dance_id is not null
             and program_id in (select id from programs where title='Saturday Contra Dance')""")
c.commit(); print('tagged', c.execute('select count(*) from dance_tags').fetchone()[0], 'rated', len(RATING))
