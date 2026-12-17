# Store screenshots

The App Store and Google Play screenshot sets for 1.0, the library they were
taken from, and the helpers used to take and check them. Keeping them here lets
a later release recapture the same shots from the same data.

| Folder | Store slot | Pixels |
| --- | --- | --- |
| `captures/apple-iphone-6.9/` | App Store, iPhone 6.9" | 1320×2868 |
| `captures/apple-ipad-13/` | App Store, iPad 13" | 2064×2752 (Perform 2752×2064) |
| `captures/play-phone/` | Play, phone | 1080×1920 |
| `captures/play-tablet-7/` | Play, 7" tablet | 1200×1920 (Perform 1920×1200) |
| `captures/play-tablet-10/` | Play, 10" tablet | 1600×2560 (Perform 2560×1600) |

Every file is an RGB PNG with no alpha channel.

## The shot list

Each set has the same seven shots in the same order. Each platform mixes light
and dark mode; Perform has its own dark stage look in either.

1. `01-collection-search` (light): the collection searched for "petronella".
2. `02-dance-detail` (dark): a dance's figures.
3. `03-program-matrix` (dark): Friday Night Contra's figure matrix.
4. `04-perform` on phones, `04-perform-landscape` on tablets (Perform):
   slot 1 of the program.
5. `05-dialect-editor` (light): a copy of the Larks/Robins dialect, opened
   with "Duplicate to customize".
6. `06-import-review` (dark): re-importing a published collection, every
   matched dance set to Skip, nothing imported.
7. `07-dance-code` (light): a dance's QR code.

## The library

`demo-library-backup.json` is an app backup (backup version 1, core schema 8)
of 368 dances and one program:

| Source | Dances | Licence in its provenance record |
| --- | --- | --- |
| Published collection `easy-contras` | 115 | none: choreography only |
| Published collection `midwest-folklore` | 107 | none: choreography only |
| Published collection `foda-2` | 53 | CC0-1.0 |
| Published collection `foda-1` | 50 | CC0-1.0 |
| Published collection `son-of-shadrack` | 42 | none: choreography only |
| First-run sample, The Baby Rose | 1 | (contradb seed) |

The choreography-only dances carry no calling notes, walkthroughs or links;
only the CC0 dances and the sample do. The program, "Friday Night Contra", holds eleven of
these dances with a break after the sixth. The backup holds no contact
details. A restore does not mark the collections as installed, so the import
screen offers them again.

Restore it in the app with Settings > General > Restore from a backup >
Choose file > Replace all data.

## How the 1.0 set was taken

The maintainer chose the run's inputs: the library above, its program, and a
mix of light and dark shots on each platform. The rest of this section records
what the capturing session did.

- **Build.** The v1.0.0-beta tag with `debugShowCheckedModeBanner: false` set
  on the app's `MaterialApp`: a debug build for the iOS Simulator, and a
  profile APK for the Android emulators, since no release keystore was
  available. Neither made a visible difference to these shots.
- **Status bars.** `xcrun simctl status_bar <device> override --time 9:41`
  with full battery and Wi-Fi; on Android, system UI demo mode (clock 09:41,
  full battery, Wi-Fi only, notifications hidden). The iPad's status bar shows
  the date, which the override cannot set.
- **iPad.** Settings > Multitasking & Gestures set to Full Screen Apps, so no
  window grabber appears; put back to Windowed Apps afterwards.
- **Tablets.** Portrait with `adb shell cmd window user-rotation lock 1`,
  landscape for Perform with `lock 0`; `cmd window user-rotation free`
  afterwards.
- **Dark mode.** `xcrun simctl ui <device> appearance dark` on iOS and
  `adb shell cmd uimode night yes` on Android. Record the emulator's night mode
  first (`adb shell cmd uimode night`) and set it back afterwards.
- **Capture.** `xcrun simctl io <device> screenshot <file>` and
  `adb exec-out screencap -p > <file>`.
- **Driving Android.** `android_ui.py` taps by on-screen text. Do not send key
  events: they leave touch mode and the app draws a focus ring round the whole
  window. Hide the keyboard with the navigation bar's chevron.
- **Check and flatten.** `python3 png_rgb.py info captures/*/*.png`, then
  `python3 png_rgb.py flatten captures/*/*.png`. Both stores' sizes are in the
  table above.
- **Review.** `python3 make_review.py` writes `review.html` (not committed),
  every set side by side.

Delete any dialect copy and discard the import review after the shot, and put
each device's settings back as they were found.
