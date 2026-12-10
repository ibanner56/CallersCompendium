# Dance Organiser test fixture generator

A developer tool, run by hand. It writes the synthetic Microsoft Access
databases the Dance Organiser import's tests read (#2806):

- `app/test/fixtures/dance_organiser/synthetic_danceorg.mdb`: a `Dances` table
  shaped like Dance Organiser's `DanceOrg.mdb`, with six invented dances that
  cover the import's mapping (an American contra with RTF instructions, a
  square, a Playford dance with a Barnes reference, two dances whose style
  names no form, and one whose instructions the figure parser cannot read),
  and an `Events` table with three invented events (#2807): a past one whose
  programme holds notes, dances in and not in the file and an `O` item, a
  future one, and one with no venue, an unread time and an unread fee.
- `app/test/fixtures/dance_organiser/synthetic_not_danceorg.mdb`: an Access
  database with no `Dances` table, which the import refuses.

The generated files are committed; the app's build never runs this tool.

## Synthetic data only

Every value is invented: titles, people, collections and `example.com` links.
**Never** generate a fixture from, copy values out of, or test against a real
Dance Organiser database. The one in Dance Organiser's installer holds its
author's notes about named people, and a caller's own file holds their private
data. The column shapes follow the survey recorded on #2806 (table shapes only).

## Running it

Needs a JDK (17 or later) and Maven. From this folder:

```sh
mvn -q compile exec:java
```

It writes both files into `../../app/test/fixtures/dance_organiser/`; pass
another folder as `-Dexec.args=<folder>` to write them elsewhere. Commit the
regenerated files with the change that needed them, and re-run the app's
Dance Organiser tests (`app/test/data/dance_organiser_import_test.dart`).

## Licence

The tool uses [Jackcess](https://github.com/jahlborn/jackcess) 4.0.8, licensed
under the Apache License, Version 2.0; its text is in
[`LICENSE-jackcess.txt`](LICENSE-jackcess.txt). Jackcess is a dependency of
this tool only, not of the app, so its notice is not in the app's notices.
