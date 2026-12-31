// How often a line asks the app's own reader, and for how many different texts:
//
//     dart run benchmark/learned_wordings/calls.dart
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';

import 'baseline.dart' as before;
import 'corpus.dart';
import 'speed.dart' show ownReading;

void main() {
  for (final kind in ['alike', 'varied']) {
    for (final size in [100, 1000, 2000]) {
      final corpus = Corpus(7);
      final templates = kind == 'alike'
          ? corpus.alike(44)
          : corpus.varied(size ~/ 3 + 1);
      final items = corpus.lessons(templates, size);
      final learned = before.LearnedWordings([
        for (final item in items)
          before.WordingLesson(
            id: item.id,
            text: item.text,
            figures: item.figures,
          ),
      ], taxonomy: taxonomy);
      final texts = {for (final item in items) item.text};
      final lines = [
        for (var i = 0; i < 200; i++)
          canonicalizeText(corpus.line(templates), dialect),
      ];
      var calls = 0;
      var ofLessons = 0;
      var different = 0;
      final everywhere = <String>{};
      for (final line in lines) {
        final asked = <String>{};
        learned.resolve(
          line,
          dialect: dialect,
          builtIn: (text) {
            calls++;
            if (asked.add(text)) {
              different++;
              if (text != line && texts.contains(text)) ofLessons++;
            }
            everywhere.add(text);
            return ownReading(text);
          },
        );
      }
      stdout.writeln(
        '$kind $size: for 200 lines, $calls readings; '
        '$different if each line remembers its own '
        '($ofLessons of them lessons\' lines); '
        '${everywhere.length} different texts in all; '
        'steps used building: ${before.lastBuildSteps}',
      );
    }
  }
}
