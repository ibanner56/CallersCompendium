// Prints where the time of one phase goes, by function: the share of samples
// that a function is on the stack in (inclusive) and is on top in (exclusive).
//
//     dart run --observe=0 --no-pause-isolates-on-exit
//         benchmark/learned_wordings/profile.dart
//         <alike|varied> <lessons> <build|line|recheck>
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart';

import 'corpus.dart';
import 'speed.dart' show build, lessonsOf, ownReading;

Future<void> main(List<String> arguments) async {
  final [kind, count, phase] = arguments;
  final size = int.parse(count);
  final corpus = Corpus(7);
  final templates = kind == 'alike'
      ? corpus.alike(44)
      : corpus.varied(size ~/ 3 + 1);
  final lessons = lessonsOf(corpus.lessons(templates, size));
  final learned = build(lessons);
  final lines = [
    for (var i = 0; i < 200; i++)
      canonicalizeText(corpus.line(templates), dialect),
  ];
  final reparse = reparseImportGapFiguresIn(
    DialectsByForm.defaults,
    lessonsFor: (_) => learned,
  );
  void run() {
    if (phase == 'build') {
      build(lessons);
    } else if (phase == 'recheck') {
      for (final line in lines) {
        reparse(
          [
            Figure(
              move: customMove,
              params: {'text': line, 'beats': 8},
              customOrigin: CustomOrigin.importGap,
            ),
          ],
          taxonomy: taxonomy,
          phraseStructure: PhraseStructure.parseOrStandard(''),
          source: ProvenanceSource.manual,
        );
      }
    } else {
      for (final line in lines) {
        learned.resolve(line, builtIn: ownReading, dialect: dialect);
      }
    }
  }

  final warm = Stopwatch()..start();
  while (warm.elapsed < const Duration(seconds: 3)) {
    run();
  }
  final from = Timeline.now;
  final clock = Stopwatch()..start();
  while (clock.elapsed < const Duration(seconds: 5)) {
    run();
  }
  final extent = Timeline.now - from;

  final server = (await Service.getInfo()).serverUri!;
  final id = Service.getIsolateId(Isolate.current)!;
  final request = await HttpClient().getUrl(
    server.replace(
      path: '${server.path}getCpuSamples',
      queryParameters: {
        'isolateId': id,
        'timeOriginMicros': '$from',
        'timeExtentMicros': '$extent',
      },
    ),
  );
  final body = await (await request.close()).transform(utf8.decoder).join();
  final result = (jsonDecode(body) as Map)['result'] as Map;
  final functions = [
    for (final f in result['functions'] as List)
      () {
        final function = (f as Map)['function'] as Map;
        final owner = function['owner'];
        return '${owner is Map && owner['type'] != '@Library' ? '${owner['name']}.' : ''}'
            '${function['name']}';
      }(),
  ];
  final inclusive = <String, int>{};
  final exclusive = <String, int>{};
  final samples = result['samples'] as List;
  for (final sample in samples) {
    final stack = [
      for (final i in (sample as Map)['stack'] as List) functions[i as int],
    ];
    if (stack.isEmpty) continue;
    exclusive.update(stack.first, (n) => n + 1, ifAbsent: () => 1);
    for (final name in stack.toSet()) {
      inclusive.update(name, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  void show(String title, Map<String, int> counts, int most) {
    stdout.writeln('\n$title');
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final MapEntry(:key, :value) in sorted.take(most)) {
      stdout.writeln(
        '  ${(value * 100 / samples.length).toStringAsFixed(1).padLeft(5)}%  $key',
      );
    }
  }

  stdout.writeln('$kind $size $phase: ${samples.length} samples');
  show('Inclusive', inclusive, 55);
  show('Exclusive', exclusive, 25);
  exit(0);
}
