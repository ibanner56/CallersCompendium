import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// #2231: an English dance's figure can read as the bars it spans ("5–8"),
/// numbered within the phrase it starts in.
void main() {
  // Two parts, each played twice: 8 bars of 4 beats a phrase.
  final structure = PhraseStructure.parse('A:2*8*4 + B:2*8*4');
  const timing = BarTiming.fixed(4);

  ({int first, int last})? range(int start, int beats) =>
      barRangeAt(timing, structure, start, beats);

  test('numbers bars from 1 at the start of each phrase', () {
    expect(range(0, 16), (first: 1, last: 4));
    expect(range(16, 16), (first: 5, last: 8));
    // A2 starts again at bar 1.
    expect(range(32, 8), (first: 1, last: 2));
    expect(range(40, 24), (first: 3, last: 8));
  });

  test('a one-bar figure is one bar', () {
    expect(range(12, 4), (first: 4, last: 4));
  });

  test(
    'a figure past its phrase\'s end keeps counting (maintainer, #2231)',
    () {
      // Bar 7 of A1, four bars long: into A2.
      expect(range(24, 16), (first: 7, last: 10));
    },
  );

  test('a repeat of the whole structure numbers its phrases as the first', () {
    expect(range(128, 16), (first: 1, last: 4));
  });

  test('reads no range where it cannot be stated exactly', () {
    // Half a bar.
    expect(range(0, 6), isNull);
    // Off a bar line.
    expect(range(2, 8), isNull);
    // No beats.
    expect(range(0, 0), isNull);
  });

  test('counts each phrase by its own bars in a mixed-meter tune (#2303)', () {
    // A1 and A2 are 4 bars of 3 beats (beats 0-24), B is 8 bars of 2.
    final mixed = PhraseStructure.parse('A:2*4*3 + B:1*8*2');
    final byPhrase = BarTiming.byPhrase(mixed);
    expect(barRangeAt(byPhrase, mixed, 3, 9), (first: 2, last: 4));
    expect(barRangeAt(byPhrase, mixed, 28, 8), (first: 3, last: 6));
    // From bar 4 of A2 into B: one bar of 3, then two of 2.
    expect(barRangeAt(byPhrase, mixed, 21, 7), (first: 4, last: 6));
  });

  test('rejects a negative start', () {
    expect(() => range(-1, 4), throwsArgumentError);
  });
}
