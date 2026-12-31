// Prints what Re-check and an import make of invented dances with invented
// lessons, for comparing the output of two versions:
//
//     dart run benchmark/learned_wordings/recheck_compare.dart [--seed 1] > out
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:compendium_core/compendium_core.dart';

import 'corpus.dart';
import 'speed.dart' show lessonsOf;

void main(List<String> arguments) {
  final at = arguments.indexOf('--seed');
  final seed = at < 0 ? 1 : int.parse(arguments[at + 1]);
  final random = Random(seed);
  var upgraded = 0;
  for (var set = 0; set < 12; set++) {
    final corpus = Corpus(seed * 1000 + set);
    final templates = [...corpus.alike(6), ...corpus.varied(20)];
    final items = corpus.lessons(templates, 80, awkward: true);
    final byForm = {
      for (final form in [DanceForm.contra, DanceForm.ecd])
        form: LearnedWordings(
          lessonsOf(items),
          taxonomy: shippedTaxonomies.forForm(form),
          keepRemarks: set.isOdd,
        ),
    };
    final reparse = reparseImportGapFiguresIn(
      DialectsByForm.defaults,
      lessonsFor: (form) => byForm[form]!,
      justImported: set % 3 == 0,
    );
    // Lines that come again, in dances of other forms, meters and phrases.
    final lines = [
      for (var i = 0; i < 60; i++)
        '${random.nextInt(5) == 0 ? '1-${corpus.pick([2, 4, 8])} ' : ''}'
            '${corpus.line(templates)}',
    ];
    for (var dance = 0; dance < 40; dance++) {
      final form = random.nextInt(3) == 0 ? DanceForm.ecd : DanceForm.contra;
      final outcome = reparse(
        [
          for (var i = 0; i < 6; i++)
            Figure(
              move: customMove,
              params: {
                'text': random.nextBool()
                    ? corpus.pick(lines)
                    : canonicalizeText(corpus.pick(lines), dialect),
                'beats': corpus.pick([0, 4, 8, 8, 16]),
              },
              customOrigin: CustomOrigin.importGap,
            ),
        ],
        taxonomy: shippedTaxonomies.forForm(form),
        meter: corpus.pick([null, '4/4', '3/2', '6/8']),
        phraseStructure: PhraseStructure.parseOrStandard(
          corpus.pick(['', 'A:2*4*3 + B:1*8*2', '2*8*3 + 2*8*2']),
        ),
        source: ProvenanceSource.manual,
      );
      upgraded += outcome.upgradedCount;
      stdout.writeln(
        '$set $dance ${outcome.upgradedCount} '
        '${jsonEncode([for (final f in outcome.figures) figureToJson(f)])}',
      );
    }
  }
  stderr.writeln('seed $seed: $upgraded lines read');
}
