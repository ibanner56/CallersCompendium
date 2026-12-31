// Checks that `LearnedWordings` reads invented lines as `baseline.dart`, a copy
// of it from before the changes, does: figures, kind, lessons, pieces, what is
// left open, suggestions, learned words and what each lesson teaches.
//
//     dart run benchmark/learned_wordings/compare.dart [--seed 1] [--sets 60]
//         [--changes 6] [--size lessons]
//
// Prints the first differences and exits with 1 when there are any.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:compendium_core/compendium_core.dart';

import 'baseline.dart' as before;
import 'corpus.dart';
import 'speed.dart' show ownReading;

String _figures(List<Figure> figures) => jsonEncode([
  for (final figure in figures)
    [
      figureToJson(figure),
      '${figure.customOrigin}',
      figure.assumedSubject,
      figure.progression,
    ],
]);

String _now(LearnedReading? read) => read == null
    ? 'none'
    : [
        read.kind.name,
        _figures(read.figures),
        read.lessonIds,
        [
          for (final p in read.pieces)
            [
              p.words,
              p.figure,
              p.param,
              '${p.value}',
              p.spelledOut,
              p.isNote,
              p.isName,
            ],
        ],
        read.unstated,
        read.taught,
      ].join(' | ');

String _then(before.LearnedReading? read) => read == null
    ? 'none'
    : [
        read.kind.name,
        _figures(read.figures),
        read.lessonIds,
        [
          for (final p in read.pieces)
            [
              p.words,
              p.figure,
              p.param,
              '${p.value}',
              p.spelledOut,
              p.isNote,
              p.isName,
            ],
        ],
        read.unstated,
        read.taught,
      ].join(' | ');

/// Checks that [OwnReadings] gives a line what the app's own reader does, for
/// dances of any form, meter and phrases.
void _compareReadings(
  Random random,
  void Function(String what, String then, String now) check,
) {
  final readings = OwnReadings(limit: 300);
  const lines = [
    '1-4 partners set and turn single',
    '1-2 lead up a double',
    '3-4 circle left halfway',
    '1-8 hey',
    'circle left 3/4 (8)',
    'circle left 3/4',
    'larks allemande left 1 1/2',
    'follows allemande left 1 1/2',
    'neighbor zork',
    'siding',
  ];
  T pick<T>(List<T> from) => from[random.nextInt(from.length)];
  for (var i = 0; i < 2000; i++) {
    final line = pick(lines);
    final form = shippedTaxonomies.forForm(
      pick([DanceForm.contra, DanceForm.ecd]),
    );
    final meter = pick([null, '4/4', '3/2', '6/8']);
    final structure = pick(['', 'A:2*4*3 + B:1*8*2', '2*8*3 + 2*8*2']);
    final timing = structure.isEmpty
        ? null
        : BarTiming.byPhrase(PhraseStructure.parse(structure));
    final words = pick([null, Dialect.larksRobins, Dialect.leadsFollows]);
    final startBeat = pick([0, 8, 20, 24, 32]);
    check(
      '"$line" as ${form.form} $meter $structure at $startBeat',
      _figures(
        parseFreeTextFigureEntry(
          line,
          taxonomy: form,
          danceForm: form.form,
          dialect: words,
          meter: meter,
          timing: timing,
          startBeat: startBeat,
        ),
      ),
      _figures(
        readings.of(
          line,
          taxonomy: form,
          dialect: words,
          meter: meter,
          timing: timing,
          startBeat: startBeat,
          counterparts: null,
        ),
      ),
    );
  }
}

void main(List<String> arguments) {
  int option(String name, int usual) {
    final at = arguments.indexOf('--$name');
    return at < 0 ? usual : int.parse(arguments[at + 1]);
  }

  final seed = option('seed', 1);
  final sets = option('sets', 60);
  final changes = option('changes', 6);
  final size = option('size', 0);
  final counts = <String, int>{};
  void count(String what, [int n = 1]) =>
      counts[what] = (counts[what] ?? 0) + n;
  var differences = 0;
  void check(String what, String then, String now) {
    count('compared');
    if (then == now) return;
    differences++;
    if (differences <= 5)
      stdout.writeln('DIFFERS $what\n  was $then\n  is  $now');
  }

  for (var set = 0; set < sets; set++) {
    final corpus = Corpus(seed * 100000 + set);
    final random = Random(seed * 7 + set);
    // Few wordings make lessons that agree, disagree and settle one another.
    final templates = switch (set % 3) {
      0 => corpus.alike(1 + random.nextInt(5)),
      1 => corpus.varied(3 + random.nextInt(20)),
      _ => [...corpus.alike(2 + random.nextInt(20)), ...corpus.varied(10)],
    };
    var items = corpus.lessons(
      templates,
      size > 0 ? size : [3, 10, 30, 90][random.nextInt(4)],
      awkward: set % 4 != 3,
    );
    if (set.isOdd) items = [...items]..shuffle(random);
    final keepRemarks = random.nextBool();
    // Often the work runs out before every lesson is compared, or nearly does,
    // so that a change of the lessons makes the difference.
    var steps = 5000000;
    if (random.nextInt(3) == 0) {
      before.LearnedWordings([
        for (final item in items)
          before.WordingLesson(
            id: item.id,
            text: item.text,
            figures: item.figures,
            exactOnly: item.exactOnly,
          ),
      ], taxonomy: taxonomy);
      steps = before.lastBuildSteps * (90 + random.nextInt(40)) ~/ 100;
    }
    final read = <(String, bool), List<Figure>>{};
    List<Figure> own(String line, bool splitCounts) =>
        read[(line, splitCounts)] ??= splitCounts
        ? ownReading(line)
        : parseFreeTextFigureEntry(
            line,
            taxonomy: taxonomy,
            danceForm: DanceForm.contra,
            dialect: dialect,
            splitCounts: false,
          );

    LearnedWordings? now;
    var wordsBefore = '';
    // Lessons come and go one at a time after the first.
    for (var change = 0; change < changes; change++) {
      if (change > 0) {
        items = [...items];
        switch (random.nextInt(6)) {
          case 5:
            // A word of the caller's own, which the lines of others may have.
            final (word, who) = corpus.pick([
              ('nbr', 'neighbors'),
              ('ptr', 'partners'),
              ('shad', 'shadows'),
              ('nbr', 'partners'),
            ]);
            items.add((
              id: 'w$change',
              text: '$word swing ${corpus.invented()}',
              figures: [
                Figure(
                  move: 'swing',
                  params: {...taxonomy.entryParams('swing'), 'who': who},
                ),
              ],
              exactOnly: false,
            ));
          case 0 when items.length > 1:
            items.removeAt(random.nextInt(items.length));
          case 1 when items.isNotEmpty:
            final at = random.nextInt(items.length);
            final old = items[at];
            items[at] = (
              id: old.id,
              text: old.text,
              figures: corpus.write(corpus.pick(templates)).figures,
              exactOnly: old.exactOnly,
            );
          case 2 when items.length > 1:
            items.insert(
              random.nextInt(items.length),
              items.removeAt(random.nextInt(items.length)),
            );
          default:
            final added = corpus.lessons(templates, 1, awkward: true).single;
            items.add((
              id: 'c$change',
              text: added.text,
              figures: added.figures,
              exactOnly: added.exactOnly,
            ));
        }
      }
      final then = before.LearnedWordings(
        [
          for (final item in items)
            before.WordingLesson(
              id: item.id,
              text: item.text,
              figures: item.figures,
              exactOnly: item.exactOnly,
            ),
        ],
        taxonomy: taxonomy,
        keepRemarks: keepRemarks,
        buildSteps: steps,
      );
      if (before.lastBuildSteps >= steps) count('builds whose work ran out');
      final words = then.words.map((w) => '${w.word} ${w.meaning}').join();
      if (change > 0 && words != wordsBefore) count('changes of the words');
      wordsBefore = words;
      now = LearnedWordings(
        [
          for (final item in items)
            WordingLesson(
              id: item.id,
              text: item.text,
              figures: item.figures,
              exactOnly: item.exactOnly,
            ),
        ],
        taxonomy: taxonomy,
        keepRemarks: keepRemarks,
        buildSteps: steps,
        previous: now,
      );
      String where(String what) =>
          'seed $seed set $set change $change $what (${items.length} lessons, '
          'remarks $keepRemarks, steps $steps)';
      check(
        where('words'),
        [
          for (final w in then.words) '${w.word} ${w.meaning} ${w.lessonIds}',
        ].join('; '),
        [
          for (final w in now.words) '${w.word} ${w.meaning} ${w.lessonIds}',
        ].join('; '),
      );
      for (final item in items) {
        check(
          where('teaches ${item.text}'),
          '${then.learnedFrom(item.id)}',
          '${now.learnedFrom(item.id)}',
        );
      }
      for (var i = 0; i < 50; i++) {
        final typed = switch (random.nextInt(12)) {
          0 => corpus.pick(items).text,
          1 =>
            '${corpus.pick(['1-4', '5-8', '1-8'])} ${corpus.line(templates)}',
          _ => corpus.line(templates),
        };
        final line = random.nextBool()
            ? canonicalizeText(typed, dialect)
            : typed;
        final splitCounts = random.nextInt(6) > 0;
        final inParts = random.nextInt(12) > 0;
        final bars = random.nextInt(4) == 0
            ? (String line) => ecdBarBeats(line, meter: '4/4')
            : null;
        List<Figure> builtIn(String line) => own(line, splitCounts);
        final a = then.resolve(
          line,
          builtIn: builtIn,
          barsOf: bars,
          dialect: dialect,
          splitCounts: splitCounts,
          inParts: inParts,
        );
        final b = now.resolve(
          line,
          builtIn: builtIn,
          barsOf: bars,
          dialect: dialect,
          splitCounts: splitCounts,
          inParts: inParts,
        );
        count(
          a.learned?.kind.name ??
              (leavesLineUnread(a.figures) ? 'not read' : 'own reader'),
        );
        if (a.learned?.pieces.any((p) => p.isNote) ?? false) {
          count('with a remark');
        }
        check(
          where('"$line"'),
          '${_figures(a.figures)} by ${_then(a.learned)}',
          '${_figures(b.figures)} by ${_now(b.learned)}',
        );
        if (!now.mayRead(line, dialect: dialect)) {
          count('may not be read');
          check(
            where('mayRead "$line"'),
            '${_figures(own(line, splitCounts))} by none',
            '${_figures(a.figures)} by ${_then(a.learned)}',
          );
        }
        final guesses = then.candidates(line, dialect: dialect);
        if (guesses.isNotEmpty) count('with suggestions');
        if (guesses.length > 1) count('where lessons disagree');
        check(
          where('suggestions for "$line"'),
          guesses.map(_then).join('\n'),
          now.candidates(line, dialect: dialect).map(_now).join('\n'),
        );
        if (i % 10 == 0) {
          check(
            where('reasons of "$line"'),
            '${then.explain(line, a.figures, dialect: dialect)}',
            '${now.explain(line, b.figures, dialect: dialect)}',
          );
        }
      }
    }
  }
  _compareReadings(Random(seed), check);
  stdout.writeln('seed $seed: $differences differ; $counts');
  exit(differences == 0 ? 0 : 1);
}
