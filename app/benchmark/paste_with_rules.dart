// How long pasting lines and saying what they mean takes in the app itself, with
// many lessons (ADR-015). Everything here is invented. Not a test of anything:
//
//   flutter test benchmark/paste_with_rules.dart \
//     --dart-define=lessons=1000 --dart-define=kind=varied
//
// The times are of a debug build, without a frame of a real screen.
import 'dart:convert';

import 'package:compendium_app/src/data/wording_lessons_scope.dart';
import 'package:compendium_app/src/screens/explain_line_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../packages/compendium_core/benchmark/learned_wordings/corpus.dart';
import '../test/support/lessons_editor.dart';

const _count = int.fromEnvironment('lessons', defaultValue: 1000);
const _kind = String.fromEnvironment('kind', defaultValue: 'varied');
const _seed = int.fromEnvironment('seed', defaultValue: 7);

/// Whether what is said in the list can't be kept, and holds for the text only.
const _unkept = bool.fromEnvironment('unkept');
const _lines = int.fromEnvironment('lines', defaultValue: 200);

void main() {
  testWidgets('paste $_lines lines with $_count $_kind lessons', (
    tester,
  ) async {
    final corpus = Corpus(_seed);
    final templates = _kind == 'alike'
        ? corpus.alike(44)
        : corpus.varied(_count ~/ 3 + 1);
    final lessons = corpus.lessons(templates, _count);
    final text = [
      for (var i = 0; i < _lines; i++)
        // One line in five is of a wording that no lesson has.
        i % 5 == 0
            ? '${corpus.invented()} ${corpus.invented()} ${corpus.invented()}'
            : corpus.line(templates),
    ].join('\n');

    final repos = await pumpLessonsEditor(
      tester,
      keepError: _unkept ? StateError('not kept') : null,
    );
    final at = DateTime.utc(2026);
    for (final (i, lesson) in lessons.indexed) {
      await repos.wordingLessons.save(
        TaughtLesson(
          lesson: WordingLesson(
            id: lesson.id,
            text: lesson.text,
            figures: lesson.figures,
          ),
          form: DanceForm.contra,
          taughtAt: at.add(Duration(seconds: i)),
        ),
      );
    }
    final element = tester.element(
      find.byKey(const ValueKey('figure-add'), skipOffstage: false),
    );
    await WordingLessonsScope.maybeReadOf(element)!.load();
    await tester.pumpAndSettle();

    Future<int> timed(Future<void> Function() run) async {
      final watch = Stopwatch()..start();
      await run();
      return watch.elapsedMilliseconds;
    }

    Future<void> tap(String key) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    await tester.ensureVisible(find.byKey(const ValueKey('figure-add')));
    await tap('figure-add');
    await tap('figure-add-from-text');
    final paste = await timed(() async {
      await tester.enterText(
        find.byKey(const ValueKey('figure-text-sheet-field')),
        text,
      );
      await tester.pumpAndSettle();
    });
    await tester.ensureVisible(
      find.byKey(const ValueKey('figure-text-sheet-add')),
    );
    final add = await timed(() => tap('figure-text-sheet-add'));
    final review = await timed(() => tap('unread-lines-review'));
    final answers = <int>[];
    for (var i = 0; i < 5; i++) {
      final line = find
          .byWidgetPredicate(
            (widget) => switch (widget.key) {
              ValueKey<String>(:final value) => value.startsWith(
                'unread-line-contra-',
              ),
              _ => false,
            },
          )
          .first;
      await tester.tap(line);
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator).last)
          .pop<ExplainedLine>((
            figures: [corpus.write(corpus.alike(5)[i]).figures.first],
            exactOnly: false,
          ));
      answers.add(await timed(tester.pumpAndSettle));
    }
    final done = await timed(() => tap('unread-lines-done'));
    final saved = await saveLessonsDance(tester, repos);
    // To compare two versions by: what the dance was stored with.
    debugPrint(
      'SAVED ${saved.length} ${saved.where((f) => f.isCustom).length} as text '
      '${sha256.convert(utf8.encode(jsonEncode([for (final f in saved) figureToJson(f)])))}',
    );
    debugPrint(
      'RESULT $_kind $_count: paste $paste, add $add, open the list $review, '
      'answers $answers, done $done ms',
    );
  }, timeout: const Timeout(Duration(minutes: 5)));
}
