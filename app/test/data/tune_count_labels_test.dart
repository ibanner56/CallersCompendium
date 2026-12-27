import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/tune_count_labels.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// How the count of a dance with a heading reads (ADR-014 §4), in every
/// language of the app.
void main() {
  TuneCount count(int beats, String structure, {required bool moved}) =>
      TuneCount(
        beats,
        PhraseStructure.parse(structure),
        hasHeading: true,
        moved: moved,
      );

  Future<String> read(
    String language,
    int beats, {
    String structure = '4*8*2',
    DanceForm? form = DanceForm.ecd,
    BarTiming? timing,
    bool moved = false,
  }) async => tuneCountText(
    await AppLocalizations.delegate.load(Locale(language)),
    count(beats, structure, moved: moved),
    form: form,
    timing: timing,
  );

  final inTwo = BarTiming.fixed(2);

  test('whole times through, over and under', () async {
    expect(await read('en', 64), '64 beats, once through the tune');
    expect(await read('en', 128), '128 beats, twice through the tune');
    expect(await read('en', 192), '192 beats, 3 times through the tune');
    expect(
      await read('en', 72),
      '72 beats, 8 beats more than once through the tune',
    );
    expect(
      await read('en', 200),
      '200 beats, 8 beats more than 3 times through the tune',
    );
    expect(
      await read('en', 56),
      '56 beats, 8 beats less than once through the tune',
    );
    expect(
      await read('en', 0),
      '0 beats, 64 beats less than once through the tune',
    );
  });

  test("only an English dance's structure is called its tune", () async {
    for (final form in [DanceForm.contra, DanceForm.square, null]) {
      expect(
        await read('en', 128, structure: '8*8*2', form: form),
        '128 beats, once through the phrase structure',
      );
      expect(
        await read('en', 136, structure: '8*8*2', form: form),
        '136 beats, 8 beats more than once through the phrase structure',
      );
      expect(
        await read('en', 120, structure: '8*8*2', form: form),
        '120 beats, 8 beats less than once through the phrase structure',
      );
    }
  });

  test('in bars where every count comes to whole or half bars', () async {
    expect(
      await read('en', 144, timing: inTwo),
      '72 bars, 8 bars more than twice through the tune',
    );
    expect(
      await read('en', 63, timing: inTwo),
      '31½ bars, ½ bar less than once through the tune',
    );
    // 13 beats are no whole number of bars of 3, so all of it is in beats.
    expect(
      await read('en', 109, structure: '4*8*3', timing: BarTiming.fixed(3)),
      '109 beats, 13 beats more than once through the tune',
    );
  });

  test('one message never mixes bars and beats', () async {
    // 66 beats are 22 bars of 3, but the 2 over 64 are no bars.
    expect(
      await read('en', 66, timing: const BarTiming.fixed(3)),
      '66 beats, 2 beats more than once through the tune',
    );
  });

  test(
    'where the tune changes meter, each count reads in its own bars',
    () async {
      // An A of 4 bars in 3 and a B of 4 bars in 2: 20 beats once through.
      const structure = 'A:1*4*3 + B:1*4*2';
      final timing = BarTiming.byPhrase(PhraseStructure.parse(structure));
      // Over by the first 2 bars of A again, 6 beats.
      expect(
        await read('en', 26, structure: structure, timing: timing),
        '10 bars, 2 bars more than once through the tune',
      );
      // Short of the last 2 bars of B, 4 beats.
      expect(
        await read('en', 16, structure: structure, timing: timing),
        '6 bars, 2 bars less than once through the tune',
      );
      // With a step that a label has moved, the bars counted from the top aren't
      // the steps' own.
      expect(
        await read('en', 16, structure: structure, timing: timing, moved: true),
        '16 beats, 4 beats less than once through the tune',
      );
    },
  );

  test('a moved step changes no bars where they are all as long', () async {
    expect(
      await read('en', 56, timing: inTwo, moved: true),
      '28 bars, 4 bars less than once through the tune',
    );
  });

  test('in every language', () async {
    final read3 = {
      for (final locale in AppLocalizations.supportedLocales)
        locale.languageCode: [
          for (final beats in [64, 144, 56])
            await read(locale.languageCode, beats, timing: inTwo),
        ],
    };
    expect(read3, {
      'en': [
        '32 bars, once through the tune',
        '72 bars, 8 bars more than twice through the tune',
        '28 bars, 4 bars less than once through the tune',
      ],
      'da': [
        '32 takter, én gang gennem melodien',
        '72 takter, 8 takter mere end to gange gennem melodien',
        '28 takter, 4 takter mindre end én gang gennem melodien',
      ],
      'de': [
        '32 Takte, einmal durch die Melodie',
        '72 Takte, 8 Takte mehr als zweimal durch die Melodie',
        '28 Takte, 4 Takte weniger als einmal durch die Melodie',
      ],
      'fr': [
        '32 mesures, soit 1 fois l’air en entier',
        '72 mesures, soit 8 mesures de plus que 2 fois l’air en entier',
        '28 mesures, soit 4 mesures de moins qu’une fois l’air en entier',
      ],
      'ja': ['32小節（チューン1回分）', '72小節（チューン2回分より8小節多い）', '28小節（チューン1回分より4小節少ない）'],
      'nl': [
        '32 maten, één keer door de melodie',
        '72 maten, 8 maten meer dan twee keer door de melodie',
        '28 maten, 4 maten minder dan één keer door de melodie',
      ],
    });
  });
}
