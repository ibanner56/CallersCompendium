// The short pitch's screen recordings, one per narrated scene (the open and
// the call to action are title cards, made by the assembler).
//
// Pacing rule (from the maintainer's review of the last cut): every action
// happens in real time, at a pace a viewer can follow, with a short hold after
// each result. The assembler never speeds footage up. To keep the pitch near
// its old length, each line gets one or two visual beats that fit inside it,
// and the navigation between beats (and any network wait) is a jump cut
// (cut_in / cut_out cues) rather than fast-forwarded.
//
// Every scene starts from a copy of work/state/base: 18 real dances found by
// the app's own online title search (no invented dances), and the program
// "Saturday Contra Dance" (13 dances, a break after slot 6, an alternate).
import 'package:flutter_test/flutter_test.dart';

import 'director.dart';

Finder tip(String s) => find.byTooltip(s).hitTestable();
Finder txt(String s) => find.text(s).hitTestable();

/// A field found by its hint text (hints do not take hits themselves).
Finder hint(String s) => find.text(s);

final Map<String, Future<void> Function(Director d)> pitchScenes = {
  'p_collect': pCollect,
  'p_program': pProgram,
  'p_perform': pPerform,
  'p_dialect': pDialect,
  'p_more': pMore,
};

/// Three titles held back from the base library for the on-camera lookup.
const kPastedTitles = "Fiddleheads\nPetronella\nHull's Victory";

Future<void> pCollect(Director d) async {
  await d.roll();
  d.line('p_collect_1');
  // The library: let the viewer see real dances go by.
  await d.glideTo(txt('Airpants'), secs: 0.8);
  await d.hold(0.4);
  await d.wheel(5, each: 0.35);
  await d.hold(0.6);
  await d.endLine();

  // Getting to the title-list import is menu navigation: cut it.
  d.cutIn();
  await d.wheel(-6, each: 0.05);
  await d.click(tip('Import dances'), after: 0.6);
  await d.click(txt("The Caller's Box"), after: 0.6);
  await d.click(txt('a list of titles'), after: 0.6);
  await d.click(hint('Dance titles, one per line'), after: 0.3);
  d.cutOut();
  await d.hold(0.3);
  d.line('p_collect_2');
  await d.setClipboard(kPastedTitles);
  await d.key('ctrl+v', after: 0.7);
  await d.click(txt('Review import'), after: 0.2);
  // The online lookup takes a network round trip per title: cut the wait.
  d.cutIn();
  await d.waitFor(find.textContaining('to import'), timeout: 90);
  await d.hold(0.3);
  d.cutOut();
  await d.hold(1.1);
  await d.click(txt('Import'), after: 0.2);
  d.cutIn();
  await d.waitFor(txt('Done'), timeout: 60);
  await d.click(txt('Done'), after: 0.6);
  d.cutOut();
  await d.glideTo(txt('21 dances'), secs: 0.5);
  await d.hold(0.7);
  await d.endLine(gapOnly: true);

  d.line('p_collect_3');
  // Title, author, or the figures themselves: the Search in menu says it.
  await d.click(txt('All fields'), after: 0.9);
  await d.click(txt('Figure'), after: 0.3);
  await d.click(hint('Search dances'), after: 0.1);
  await d.type('hey', delayMs: 90, after: 0.8);
  await d.click(tip('More actions'), after: 0.5);
  await d.click(txt('Save this search…'), after: 0.4);
  d.cutIn();
  await d.type('Dances with a hey', delayMs: 30, after: 0.2);
  final save = txt('Save');
  await d.glideTo(save, secs: 0.3);
  d.cutOut();
  await d.hold(0.2);
  await d.click(save, after: 1.0, secs: 0.2);
  await d.endLine();
}

Future<void> pProgram(Director d) async {
  await d.click(txt('Programs'), after: 0.5);
  await d.click(txt('Saturday Contra Dance'), after: 0.8);
  await d.click(txt('Edit program'), after: 1.2);
  await d.glideTo(txt('Chorus Jig'), secs: 0.3);
  await d.roll();
  d.line('p_program_1');
  // Walk the set list: the order, the break, the alternate.
  await d.hold(0.4);
  await d.wheel(4, each: 0.3);
  await d.hold(0.9); // the break
  await d.wheel(6, each: 0.25);
  await d.glideTo(find.text('United We Dance').hitTestable().first, secs: 0.6);
  await d.hold(0.8); // the alternate
  await d.endLine();

  d.line('p_program_2');
  await d.click(txt('Matrix'), after: 0.9);
  // The flagged pairs: The Baby Rose / The Carousel, then the partner swings
  // that run on after the break.
  await d.glideToPoint(_cell(d, 'The Baby Rose', 'partner'), secs: 0.7);
  await d.hold(1.4);
  await d.glideToPoint(_cell(d, 'Poetry in', 'partner'), secs: 0.7);
  await d.hold(1.2);
  await d.endLine();
}

/// The matrix cell in [row]'s row under the first column heading containing
/// [col].
Offset _cell(Director d, String row, String col) {
  final r = d.t.getRect(find.textContaining(row).hitTestable().first);
  final c = d.t.getRect(find.textContaining(col).hitTestable().first);
  return Offset(c.center.dx, r.center.dy);
}

Future<void> pPerform(Director d) async {
  await d.click(txt('Programs'), after: 0.5);
  await d.click(txt('Saturday Contra Dance'), after: 0.8);
  await d.roll();
  d.line('p_perform_1');
  await d.click(tip('Perform this program'), after: 1.7);
  await d.click(tip('Next slot'), after: 1.4);
  await d.endLine();

  d.line('p_perform_2');
  await d.click(tip('Adjust program'), after: 0.6);
  await d.click(txt('Swap this dance'), after: 1.2);
  await d.click(tip('Replace with Simplicity Swing'), after: 0.6);
  await d.click(txt('Done'), after: 1.4);
  await d.endLine();
}

Future<void> pDialect(Director d) async {
  await d.click(txt('Airpants'), after: 1.0);
  await d.glideToPoint(const Offset(1100, 700), secs: 0.3);
  await d.roll();
  d.line('p_dialect_1');
  await d.glideTo(
    find.textContaining('robins allemande').hitTestable(),
    secs: 0.7,
  );
  await d.hold(0.7);
  d.cutIn();
  await d.click(txt('Settings'), after: 0.6);
  await d.click(txt('Dialect'), after: 0.8);
  await d.glideTo(txt('Larks/Robins'), secs: 0.3);
  d.cutOut();
  await d.hold(0.4);
  await d.click(txt('Leads/Follows'), after: 0.5);
  await d.glideTo(txt('New dialect'), secs: 0.6);
  await d.hold(0.5);
  d.cutIn();
  await d.click(txt('Collection'), after: 0.8);
  if (find
      .textContaining('follows allemande')
      .hitTestable()
      .evaluate()
      .isEmpty) {
    await d.click(txt('Airpants'), after: 0.8);
  }
  await d.glideTo(
    find.textContaining('follows allemande').hitTestable(),
    secs: 0.3,
  );
  d.cutOut();
  await d.hold(1.4);
  await d.endLine();
}

Future<void> pMore(Director d) async {
  await d.click(txt('Programs'), after: 0.5);
  await d.click(txt('Saturday Contra Dance'), after: 0.8);
  await d.roll();
  d.line('p_more_1');
  await d.click(tip('Export'), after: 0.6);
  await d.glideTo(txt('Share set list (text)'), secs: 0.5);
  await d.hold(0.5);
  await d.glideTo(txt('Add to calendar (.ics)'), secs: 0.7);
  await d.hold(0.8);
  d.cutIn();
  await d.key('Escape', after: 0.4);
  await d.click(txt('Settings'), after: 0.6);
  await d.click(txt('Device Sync'), after: 0.8);
  await d.glideTo(txt('Turn on Device Sync'), secs: 0.3);
  d.cutOut();
  await d.hold(0.6);
  await d.click(txt('Turn on Device Sync'), after: 1.4);
  await d.endLine();

  d.line('p_more_2');
  d.cutIn();
  await d.click(txt('Appearance'), after: 0.6);
  await d.click(find.text('Theme').hitTestable().last, after: 1.0);
  await d.glideTo(txt('High contrast'), secs: 0.3);
  d.cutOut();
  await d.hold(0.4);
  await d.click(txt('High contrast'), after: 1.2);
  d.cutIn();
  await d.click(tip('Back'), after: 0.6);
  await d.click(txt('Collection'), after: 0.6);
  await d.click(txt('Airpants'), after: 1.0);
  d.cutOut();
  await d.hold(0.3);
  await d.endLine();
}
