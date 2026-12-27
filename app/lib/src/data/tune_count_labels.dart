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
/// In bars where [timing] is given and can read [count] ([countTiming]), and the
/// count and once through the structure both come to a whole number of half bars
/// from the top, as the phrase warning reads them; else in beats, so one message
/// never mixes the two. What is left out of the count is said after it
/// ([withLeftOut]).
String tuneCountText(
  AppLocalizations l10n,
  TuneCount count, {
  required DanceForm? form,
  BarTiming? timing,
}) {
  final TuneCount(:beats, :expected, :times, :beatsOver) = count;
  final counting = countTiming(timing, moved: count.moved);
  final totalBars = counting?.barsTextAt(0, beats)?.halfBars;
  final onceBars = counting?.barsTextAt(0, expected)?.halfBars;
  final inBars = totalBars != null && onceBars != null;
  String text(int count) => inBars
      ? l10n.danceFigureBars(halfBarsText(count), count, count ~/ 2)
      : l10n.danceFigureBeats(count);
  // What is over the last whole time through, or missing from the first.
  int rest(int count, int once) =>
      times == 0 ? once - count : count - times * once;

  final total = text(inBars ? totalBars : beats);
  final difference = text(
    inBars ? rest(totalBars, onceBars) : rest(beats, expected),
  );
  final structure = form == DanceForm.ecd ? 'tune' : 'other';
  return withLeftOut(
    l10n,
    times == 0
        ? l10n.danceCountUnderOnce(structure, total, difference)
        : beatsOver == 0
        ? l10n.danceCountTimesThrough(structure, total, times)
        : l10n.danceCountOverTimesThrough(structure, total, difference, times),
    count.leftOut,
    bars: inBars ? counting : null,
  );
}

/// [total], a dance's count in words, followed by how much is left out of it
/// (ADR-014 §5): "64 bars, twice through the tune; 8 not counted". [total]
/// alone where nothing is, or nothing with a count.
///
/// The number is in the unit [total] is in: bars where that is counted in
/// [bars], each stretch's from where it starts ([TuneWalk.leftOut]), else beats.
/// Where the bars don't come out in halves, it says that it is in beats.
String withLeftOut(
  AppLocalizations l10n,
  String total,
  List<({int start, int beats})> leftOut, {
  BarTiming? bars,
}) {
  final beats = leftOut.fold(0, (sum, stretch) => sum + stretch.beats);
  if (beats == 0) return total;
  if (bars == null) return l10n.danceCountLeftOut(total, '$beats');
  final halfBars = [
    for (final (:start, beats: length) in leftOut)
      bars.barsTextAt(start, length)?.halfBars,
  ];
  return l10n.danceCountLeftOut(
    total,
    halfBars.contains(null)
        ? l10n.danceFigureBeats(beats)
        : halfBarsText(halfBars.nonNulls.fold(0, (sum, count) => sum + count)),
  );
}

/// [halfBars] as a count of bars is written: `4`, `½`, `32½`.
String halfBarsText(int halfBars) {
  final whole = halfBars ~/ 2;
  if (halfBars.isEven) return '$whole';
  return whole == 0 ? '½' : '$whole½';
}

/// [timing], where a dance's count of beats can be read in bars by it: from the
/// top of the tune, one phrase after another. Null, so in beats, where an
/// author's label has [moved] a step ([TuneCount.moved]) and the phrases differ
/// in beats per bar.
BarTiming? countTiming(BarTiming? timing, {required bool moved}) =>
    moved && timing != null && !timing.isFixed ? null : timing;
