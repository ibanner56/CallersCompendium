import '../imports/ecd_bars.dart';
import 'bar_timing.dart';
import 'dance.dart';
import 'enums.dart';
import 'phrase_structure.dart';

/// The beats in one bar of a dance of [form] set to [structure] in [meter],
/// stating [beatsPerBar] or none, when its figures are counted in bars by one
/// bar length, or null where they are counted in beats (ADR-006 §5.5): any
/// form but ECD, and a tune whose parts differ in beats per bar, which has no
/// one bar length (it is counted phrase by phrase by [BarTiming.byPhrase],
/// #2303: see [barTimingFor]).
///
/// A bar holds the stated [beatsPerBar] (`Dance.beatsPerBar`, #2970: a 4/4
/// dance counted in 2 holds 2); with none, the beats [meter] states; with
/// neither, the beats per bar of [structure], as a typed bar range counts
/// them ([ecdBeatsPerBar], [ecdMeterForBars]). The maintainer chose the
/// stated count's storage, a dance field that outranks the meter, on
/// 13 December 2026 (#2970); the order is the rule the agent proposed there.
/// It replaces the 19 November 2026 rule that the meter decides.
///
/// The editor, Perform and every export count a dance's bars by [barTimingFor],
/// which reads one bar length by this rule, so a figure reads "4 bars" on
/// screen and on paper alike.
int? danceBeatsPerBar(
  DanceForm form,
  PhraseStructure structure, {
  String meter = '',
  int? beatsPerBar,
}) {
  if (form != DanceForm.ecd) return null;
  final perBar = {for (final c in structure.components) c.beatsPerBar};
  if (perBar.length != 1) return null;
  if (beatsPerBar != null) return beatsPerBar;
  final stated = ecdBeatsPerBar(meter);
  return stated.stated ? stated.beatsPerBar : perBar.single;
}

/// How a dance of [form] set to [structure] in [meter], stating
/// [beatsPerBar] or none, counts its figures in bars, or null where they are
/// counted in beats: [danceBeatsPerBar]'s one bar length where the phrases
/// agree (so a dance in one meter reads as ever), and each phrase's own where
/// they differ (#2303), whatever [meter] or [beatsPerBar] states.
BarTiming? barTimingFor(
  DanceForm form,
  PhraseStructure structure, {
  String meter = '',
  int? beatsPerBar,
}) {
  if (form != DanceForm.ecd) return null;
  if (structure.hasMixedMeter) return BarTiming.byPhrase(structure);
  final perBar = danceBeatsPerBar(
    form,
    structure,
    meter: meter,
    beatsPerBar: beatsPerBar,
  );
  return perBar == null ? null : BarTiming.fixed(perBar);
}

/// [barTimingFor] [dance]: its form, phrase structure, meter and stated beats
/// per bar.
BarTiming? barTimingForDance(Dance dance) => barTimingFor(
  dance.form,
  dance.phraseStructure,
  meter: dance.meter,
  beatsPerBar: dance.beatsPerBar,
);

/// The beats per bar [dance] states ([Dance.beatsPerBar]) when its tune
/// details should say so beside its meter (#2970): when its meter states no
/// beats per bar ([ecdBeatsPerBar]), or a different one, as a 4/4 dance
/// counted in 2 does. Null when it states none, or its meter says the same,
/// or its phrases differ in beats per bar, where they are counted phrase by
/// phrase and the count changes nothing ([barTimingFor]).
int? danceBeatsPerBarToShow(Dance dance) {
  final stated = dance.beatsPerBar;
  if (stated == null || dance.phraseStructure.hasMixedMeter) return null;
  final meter = ecdBeatsPerBar(dance.meter);
  return meter.stated && meter.beatsPerBar == stated ? null : stated;
}

/// [beats] as a count of bars of [beatsPerBar] beats, such as "4" or "1½",
/// or null when it is not a whole number of half bars.
String? barsText(int beats, int beatsPerBar) {
  final doubled = beats * 2;
  if (doubled % beatsPerBar != 0) return null;
  final halfBars = doubled ~/ beatsPerBar;
  final whole = halfBars ~/ 2;
  if (halfBars.isEven) return '$whole';
  return whole == 0 ? '½' : '$whole½';
}

/// The bars that a figure of [beats] starting at [startBeat] spans, as an
/// English dance's notation numbers them: from 1 at the start of the phrase
/// the figure starts in ([PhraseStructure.phraseStartAt]), and counted on
/// past that phrase's end (#2231: a 4-bar figure from bar 7 of an 8-bar phrase
/// is bars 7–10). [first] and [last] are the same for a one-bar figure.
///
/// Null where the range cannot be stated exactly: the figure starts off a bar
/// line, or its count is not a whole number of bars of [timing] (a half bar, or
/// a count with no bars), or it has no beats. Such a figure reads as a count.
({int first, int last})? barRangeAt(
  BarTiming timing,
  PhraseStructure structure,
  int startBeat,
  int beats,
) {
  if (startBeat < 0) {
    throw ArgumentError.value(startBeat, 'startBeat', 'must be >= 0');
  }
  if (beats <= 0) return null;
  final phraseStart = structure.phraseStartAt(startBeat);
  final before = timing.barsTextAt(phraseStart, startBeat - phraseStart);
  if (before == null || before.halfBars.isOdd) return null;
  final span = timing.barsTextAt(startBeat, beats);
  if (span == null || span.halfBars.isOdd) return null;
  final first = before.halfBars ~/ 2 + 1;
  return (first: first, last: first + span.halfBars ~/ 2 - 1);
}
