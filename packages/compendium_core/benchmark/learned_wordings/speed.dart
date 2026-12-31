// How long `LearnedWordings` takes to build and to read lines with, for the
// invented lessons of `corpus.dart`. From `packages/compendium_core/`:
//
//     dart run benchmark/learned_wordings/speed.dart [--sizes 100,500,1000,2000]
//         [--repeat 5] [--only build,add,line,answer,recheck] [--json out.json]
//         [--kinds alike,varied] [--dances 200]
//
// The app ships compiled code, so measure that too:
//
//     dart compile exe benchmark/learned_wordings/speed.dart -o speed
//
// Times are medians, with the fastest and the slowest, after a warm-up.
import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';

import 'corpus.dart';

List<WordingLesson> lessonsOf(Iterable<Item> items) => [
  for (final item in items)
    WordingLesson(
      id: item.id,
      text: item.text,
      figures: item.figures,
      exactOnly: item.exactOnly,
    ),
];

LearnedWordings build(List<WordingLesson> lessons) =>
    LearnedWordings(lessons, taxonomy: taxonomy);

List<Figure> ownReading(String line) => parseFreeTextFigureEntry(
  line,
  taxonomy: taxonomy,
  danceForm: DanceForm.contra,
  dialect: dialect,
);

final results = <Map<String, Object?>>[];

void measure(
  String name,
  int repeat,
  void Function() run, {
  int per = 1,
  int warmUp = 2,
  String unit = 'ms',
}) {
  for (var i = 0; i < warmUp; i++) {
    run();
  }
  final times = <double>[];
  for (var i = 0; i < repeat; i++) {
    final clock = Stopwatch()..start();
    run();
    times.add(clock.elapsedMicroseconds / 1000 / per);
  }
  times.sort();
  String show(double ms) => ms.toStringAsFixed(ms < 1 ? 4 : (ms < 100 ? 2 : 0));
  results.add({
    'name': name,
    'median': times[times.length ~/ 2],
    'min': times.first,
    'max': times.last,
  });
  stdout.writeln(
    '  ${name.padRight(46)} ${show(times[times.length ~/ 2]).padLeft(9)} $unit '
    '  (${show(times.first)} to ${show(times.last)})',
  );
}

void main(List<String> arguments) {
  String option(String name, String usual) {
    final at = arguments.indexOf('--$name');
    return at < 0 ? usual : arguments[at + 1];
  }

  final sizes = [
    ...option('sizes', '100,500,1000,2000').split(',').map(int.parse),
  ];
  final repeat = int.parse(option('repeat', '5'));
  final only = option(
    'only',
    'build,add,line,answer,recheck',
  ).split(',').toSet();
  final danceCount = int.parse(option('dances', '200'));
  for (final kind in option('kinds', 'alike,varied').split(',')) {
    for (final size in sizes) {
      final corpus = Corpus(7);
      final templates = kind == 'alike'
          ? corpus.alike(44)
          : corpus.varied(size ~/ 3 + 1);
      final items = corpus.lessons(templates, size);
      final lessons = lessonsOf(items);
      stdout.writeln('\n$kind, ${lessons.length} lessons');
      final learned = build(lessons);
      final prefix = '$kind $size';
      if (only.contains('build')) {
        measure('$prefix build', repeat, () => build(lessons));
      }

      final answer = corpus.write(corpus.pick(templates));
      final more = [
        ...lessons,
        WordingLesson(
          id: 'answer',
          text: 'frumble ${canonicalizeText(answer.text, dialect)}',
          figures: answer.figures,
        ),
      ];
      final alike = [
        ...lessons,
        WordingLesson(
          id: 'answer',
          text: canonicalizeText(answer.text, dialect),
          figures: answer.figures,
        ),
      ];
      if (only.contains('add')) {
        measure('$prefix add a lesson', repeat, () {
          LearnedWordings(more, taxonomy: taxonomy, previous: learned);
        });
        measure('$prefix add one like others', repeat, () {
          LearnedWordings(alike, taxonomy: taxonomy, previous: learned);
        });
        // As the app reads its lessons again after each change.
        measure('$prefix add one, all read from storage', repeat, () {
          LearnedWordings(
            [...lessonsOf(items), more.last],
            taxonomy: taxonomy,
            previous: learned,
          );
        });
      }

      // Lines by how they come to be read.
      final byKind = <String, List<String>>{
        'exact': [for (var i = 0; i < 60; i++) corpus.pick(items).text],
        'pattern': [],
        'own reader': [],
        'not read': [],
      };
      final seen = {for (final item in items) item.text};
      for (var i = 0; i < 4000; i++) {
        final line = canonicalizeText(corpus.line(templates), dialect);
        if (!seen.add(line)) continue;
        final read = learned.resolve(
          line,
          builtIn: ownReading,
          dialect: dialect,
        );
        final into = switch (read.learned?.kind) {
          LearnedReadingKind.pattern => 'pattern',
          null => leavesLineUnread(read.figures) ? 'not read' : 'own reader',
          _ => null,
        };
        if (into != null && byKind[into]!.length < 60) byKind[into]!.add(line);
        if (byKind.values.every((lines) => lines.length >= 60)) break;
      }
      if (only.contains('line')) {
        for (final MapEntry(key: name, value: lines) in byKind.entries) {
          if (lines.isEmpty) continue;
          final own = {for (final line in lines) line: ownReading(line)};
          measure('$prefix line, $name (${lines.length})', repeat, () {
            for (final line in lines) {
              learned.resolve(line, builtIn: ownReading, dialect: dialect);
            }
          }, per: lines.length);
          measure('$prefix line, $name, learner alone', repeat, () {
            for (final line in lines) {
              learned.resolve(
                line,
                builtIn: (line) => own[line] ??= ownReading(line),
                dialect: dialect,
              );
            }
          }, per: lines.length);
          if (name == 'not read') {
            measure('$prefix line, $name, app reader once', repeat, () {
              lines.forEach(ownReading);
            }, per: lines.length);
          }
        }
      }

      if (only.contains('answer')) {
        // A list of 200 lines that wait: half of them none of the lessons read,
        // the rest a mix. One is answered, which is a lesson more, and the text
        // is read again, twice when the list is left.
        final unread = [
          for (var i = 0; i < 200; i++)
            i.isEven && byKind['not read']!.isNotEmpty
                ? byKind['not read']![i ~/ 2 % byKind['not read']!.length]
                : canonicalizeText(corpus.line(templates), dialect),
        ];
        measure('$prefix 200 lines, read', repeat, warmUp: 1, () {
          for (final line in unread) {
            learned.resolve(line, builtIn: ownReading, dialect: dialect);
          }
        });
        // What the app does for an answer: finds the guess with the lessons it
        // has, builds from one more, and reads the text again.
        measure('$prefix 200 lines, one answer', repeat, warmUp: 1, () {
          learned.candidates(unread.first);
          final next = LearnedWordings(
            more,
            taxonomy: taxonomy,
            previous: learned,
          );
          for (final line in unread) {
            next.resolve(line, builtIn: ownReading, dialect: dialect);
          }
          commonestLines(unread);
        });
        // The same where the app's own readings are kept between answers.
        final kept = {for (final line in unread) line: ownReading(line)};
        for (final line in unread) {
          learned.resolve(
            line,
            builtIn: (line) => kept[line] ??= ownReading(line),
            dialect: dialect,
          );
        }
        measure('$prefix 200 lines, one answer, readings kept', repeat, () {
          learned.candidates(unread.first);
          final next = LearnedWordings(
            more,
            taxonomy: taxonomy,
            previous: learned,
          );
          for (final line in unread) {
            next.resolve(
              line,
              builtIn: (line) => kept[line] ??= ownReading(line),
              dialect: dialect,
            );
          }
          commonestLines(unread);
        });
      }

      if (only.contains('recheck')) {
        // Lines worded as the lessons are, and a library where four in five are
        // in other words, which no lesson is for.
        final others = Corpus(99).varied(400);
        for (final (name, share) in [('', 0), (', most lines unlike', 4)]) {
          final dances = [
            for (var d = 0; d < danceCount; d++)
              [
                for (var i = 0; i < 6; i++)
                  Figure(
                    move: customMove,
                    params: {
                      'text': canonicalizeText(
                        corpus.line(
                          corpus.random.nextInt(5) < share ? others : templates,
                        ),
                        dialect,
                      ),
                      'beats': 8,
                    },
                    customOrigin: CustomOrigin.importGap,
                  ),
              ],
          ];
          for (final with_ in [true, false]) {
            measure(
              '$prefix re-check $danceCount dances${with_ ? '' : ', no lessons'}$name',
              3,
              warmUp: 1,
              () {
                // Anew each time, since it may remember what it has read.
                final reparse = reparseImportGapFiguresIn(
                  DialectsByForm.defaults,
                  lessonsFor: with_ ? (_) => learned : null,
                );
                for (final figures in dances) {
                  reparse(
                    figures,
                    taxonomy: taxonomy,
                    phraseStructure: PhraseStructure.parseOrStandard(''),
                    source: ProvenanceSource.manual,
                  );
                }
              },
            );
          }
        }
      }
    }
  }
  final json = option('json', '');
  if (json.isNotEmpty) File(json).writeAsStringSync(jsonEncode(results));
}
