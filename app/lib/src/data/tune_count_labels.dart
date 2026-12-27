import 'package:compendium_core/compendium_core.dart';

import '../../l10n/app_localizations.dart';

/// [count] as plain information, for a dance of [form] with a heading (ADR-014
/// §4): "64 bars, twice through the tune", or with what is left over, "72 bars,
/// 8 bars more than twice through the tune".
///
/// Only an English dance's phrase structure is one time through its tune.
/// Another's may hold a tune played twice, so it is named for what it is: "128
/// beats, once through the phrase structure".
///
/// In bars where [timing] is given and can read [count] ([countTiming]), and
/// every count in the message is a whole number of half bars from where it
/// starts, as the phrase warning reads them; else in beats, so one message never
/// mixes the two.
String tuneCountText(
  AppLocalizations l10n,
  TuneCount count, {
  required DanceForm? form,
  BarTiming? timing,
}) {
  final TuneCount(:beats, :expected, :times, :beatsOver) = count;
  // What is over starts after the last whole time through, and what is missing
  // where the count stops.
  final difference = times == 0
      ? (start: beats, beats: expected - beats)
      : (start: times * expected, beats: beatsOver);

  final inBars = countTiming(timing, moved: count.moved);
  String? bars(int start, int beats) {
    final bars = inBars?.barsTextAt(start, beats);
    return bars == null
        ? null
        : l10n.danceFigureBars(bars.text, bars.halfBars, bars.halfBars ~/ 2);
  }

  var total = bars(0, beats);
  var rest = bars(difference.start, difference.beats);
  if (total == null || rest == null) {
    total = l10n.danceFigureBeats(beats);
    rest = l10n.danceFigureBeats(difference.beats);
  }
  final structure = form == DanceForm.ecd ? 'tune' : 'other';
  if (times == 0) return l10n.danceCountUnderOnce(structure, total, rest);
  if (beatsOver == 0) {
    return l10n.danceCountTimesThrough(structure, total, times);
  }
  return l10n.danceCountOverTimesThrough(structure, total, rest, times);
}

/// [timing], where a dance's count of beats can be read in bars by it: from the
/// top of the tune, one phrase after another. Null, so in beats, where an
/// author's label has [moved] a step ([TuneCount.moved]) and the phrases differ
/// in beats per bar.
BarTiming? countTiming(BarTiming? timing, {required bool moved}) =>
    moved && timing != null && !timing.isFixed ? null : timing;
