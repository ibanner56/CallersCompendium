# Intro-video tooling

Everything used to make the Caller's Compendium intro videos: the narration
script and teleprompter, the in-app screen recordings, and the audio and video
assembly. It lives only on the intro-video branch, kept here so it survives a
change of machine. It is not for `main`, and no media is committed: takes,
recordings, music and renders stay in the git-ignored `work/`, `vo/`, `out/`
and `music/` folders.

## Pipeline

```sh
./setup.sh                      # once: Python venv (numpy, scipy, noisereduce, faster-whisper, python-xlib)
# Also needed (preinstalled in the cloud image): flutter, Xvfb, xdotool, ffmpeg, ImageMagick,
# and node with Playwright's Chromium (for cards/render.js). setup.sh adds xclip.
music/fetch.sh                  # once: the CC0 background music

# 1. Script and teleprompter
#    script/narration.py holds every line; REUSED lists lines with finished takes (now the whole pitch).
python3 bin/make_teleprompter.py          # -> teleprompter/teleprompter.html (the published voice-over page)

# 2. The narrator's takes: one file per scene (l_intro.m4a ...), in any folder; a take that ran
#    through several scenes is named after them in order (l_tour_import.m4a)
.venv/bin/python -I bin/split_takes.py TAKES_DIR   # denoise, level, find each line, silence taps, cut to vo/user/<line>.wav, update vo/pace.json
.venv/bin/python -I bin/check_lines.py p_more_1 ... # transcript of a cut line beside the script
.venv/bin/python -I bin/room_stats.py REF.wav... -- OTHER.wav...   # compare two recording rooms
.venv/bin/python -I bin/match_room.py --ref REF.wav... --fix NEW.wav...   # EQ + level-match NEW to REF

.venv/bin/python -I script/word_times.py 0 1 > work/words.txt   # when each word is spoken, for timing on-screen beats

# 3. Screen recordings (real app, virtual display, real pointer), paced by vo/pace.json
bin/build_app.sh                # once, and after changing app/integration_test/
bin/run_scene.sh repl base      # live session for building work/state/base or exploring (bin/repl.py)
bin/record_pitch.sh             # every pitch scene, each from a fresh copy of work/state/base
bin/record_tour.sh [SCENE...]   # tour scenes (steps in script/tour_scenes.py); JOBS=2 to rehearse two at a time
bin/sheet.py p_collect          # contact sheet in work/chk/
bin/linesheet.py l_tour         # the same through the cuts, each frame with the words spoken then (needs work/words.txt)

# 4. Cut, then music and voice treatment
node cards/render.js work/cards
.venv/bin/python bin/assemble.py pitch --length 114
.venv/bin/python -I bin/bed.py out/pitch_raw.mp4 out/pitch.mp4 music/st-louis-waltz.mp3 \
    --polish 1 --lift 4 --end-at 111.35 --end-fade 0.4 \
    --voice-room -22 --voice-rt60 0.35 --voice-warm 0 --deess 12 --deess-thr -37 --deess-ratio 8

# The tour uses four tunes, changing at chapter breaks; the voice treatment is the same
.venv/bin/python bin/assemble.py tour --length 679.6
.venv/bin/python -I bin/medley.py work/tour-music.wav 690 music/st-louis-waltz.mp3:0-183.76,269.7-272.45~2@0 \
    music/amy-waltz.mp3:0-12.274,4.052-52@185.2 music/frog-in-the-well.mp3:4.5-45.807,8.906-45.807,8.906-74.8@246.2 \
    music/adoro-te-devote.m4a:0.15-36.144,2.261-141.6@390.2 music/st-louis-waltz.mp3:172.5-195.762,183.205-272.45@565.5
.venv/bin/python -I bin/bed.py out/tour_raw.mp4 out/tour.mp4 work/tour-music.wav \
    --polish 1 --lift 4 --fade-out 1.5 \
    --voice-room -22 --voice-rt60 0.35 --voice-warm 0 --deess 12 --deess-thr -37 --deess-ratio 8
```

Tunes change around the start of a chapter: 3:06 (Write a dance), 4:06 (English
and square dances), 6:30 (Perform mode) and 9:26 (Suggestions). A verse repeats
where one is needed to fill the stretch. At 3:04 the waltz jumps to its own
closing chord, held longer (`~2`), and Amy Waltz starts 1.4 s later, while it is
still fading (the maintainer set this timing by ear). The last tune plays to its
real ending, about 2 s before the video's. If the tour's length changes, move
the later starts to match and keep the track (690) at least 3 s longer than
`tour_raw.mp4`.

The sync scenes use the real sync server: `l_sync_a` creates a store, `l_sync_b`
joins it, and `l_sync_end` deletes it. Run `l_sync_end` after every `l_sync_a`
(before recording it again, which would lose the phrase) and check that it says
`ok`: until then the store is live, and its phrase is on screen in the video.

`bin/estimate_pace.py` fills `vo/pace.json` with estimated line lengths, so the
scenes can be rehearsed before the takes exist.

## The base library

`work/state/base` is an app-data folder built by hand in a `repl` session:
18 real dances found by the app's own online title search (no invented
dances), and the program "Saturday Contra Dance" on 9 January 2027 (13 dances,
a break after slot 6, United We Dance as an alternate, matrix collisions after
The Baby Rose and in the partner-swing run after the break). Fiddleheads,
Petronella and Hull's Victory are held back for the on-camera title import.

`work/state/tourbase` is `base` plus, built the same way: "December Contra
Dance" (12 December 2026, Town Hall, performed) and "Sunday Contra Dance"
(10 January 2027, Town Hall), the saved searches "Easy openers" and "Becket
dances", the program template "Monthly contra dance" (its first slot filled
from "Easy openers"), and the tags, ratings and planned minutes that
`script/tag_base.py` writes. `assets/gigs.ics` is a made-up calendar for the
"From calendar" import, which needs an https address.

The scene `l_share_b` opens `work/Airpants.ccshare` as another caller would:
make it once in a `repl` session on `tourbase` with Airpants, Share, "Save
dance file…".

## Decisions behind the settings

- **Pacing:** nothing is ever sped up (the maintainer found sped-up footage
  hard to follow). Each line gets one or two visual beats in real time; menu
  navigation and network waits are jump cuts (`cut_in` / `cut_out` cues).
- **Music:** "St. Louis Waltz", Lucas Gonze, CC0 (archive.org/details/StLouisWaltz),
  starting at 0 under the title card, ending by letting a home (D major) chord
  ring and fading before the next phrase. The approved first cut ended at
  98.8 s; the longer 1.0 pitch ends on the equivalent chord before 111.35 s.
  The tour also uses Amy Waltz, Frog in the Well and Adoro Te Devote, with the
  waltz to open and close (music/fetch.sh has the details). The maintainer chose
  these four, turned down Home Sweet Home and Homestyle Mandolin as the wrong
  vibe, wants tunes to change at chapter breaks, not in the middle of a topic,
  and asked for the first waltz to ring on under the start of Amy Waltz. Check
  a licence at the performer's own page: a mirror listed Lucas Gonze's
  non-commercial "Hollow Poplar" as CC BY.
- **Voice:** a faint small room (wet -22 dB, rt60 0.35, no warmth EQ) and a
  strong split-band de-esser, both chosen by the maintainer by ear. The 1.0
  pickups were recorded in a different room and are matched to the first
  batch with `match_room.py`.
- **Recorded app:** the Linux desktop build in profile mode, 2880x1620 at 2x
  scale under Xvfb, driven through `app/integration_test/` (Director,
  scenes, repl) with `shouldPropagateDevicePointerEvents` so the real X pointer
  and keyboard reach the app.
