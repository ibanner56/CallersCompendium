import 'dart:async';

import 'package:compendium_app/src/data/wording_lessons_controller.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_repositories.dart';

/// Its reads wait for [reads], one completer each, while that has some.
class _HeldLessons extends WordingLessonRepository {
  _HeldLessons(super.settings);

  final List<Completer<void>> reads = [];

  /// How many reads there are until one fails. [teach] has one of its own.
  int? failsAfter;

  @override
  Future<List<StoredWordingLesson>> list() async {
    final left = failsAfter;
    failsAfter = left == null || left == 0 ? null : left - 1;
    if (left == 0) throw StateError('unreadable');
    final held = reads.isEmpty ? null : reads.removeAt(0);
    final stored = await super.list();
    await held?.future;
    return stored;
  }
}

final _swing = Figure(move: 'swing', params: const {'who': 'partners'});

Future<(CompendiumRepositories, _HeldLessons, WordingLessonsController)>
_open() async {
  final repos = openTestRepositories();
  final lessons = _HeldLessons(repos.settings);
  final controller = WordingLessonsController(lessons);
  addTearDown(controller.dispose);
  return (repos, lessons, controller);
}

void main() {
  Future<void> teach(
    WordingLessonsController controller,
    String text, [
    DanceForm form = DanceForm.contra,
  ]) => controller.teach(text: text, figures: [_swing], form: form);

  test('has the lessons of each form apart', () async {
    final (_, _, controller) = await _open();
    expect(controller.wordingsFor(DanceForm.contra).isEmpty, isTrue);
    await teach(controller, 'zork');
    expect(controller.taught.map((l) => l.lesson.text), ['zork']);
    expect(controller.wordingsFor(DanceForm.contra).isEmpty, isFalse);
    expect(controller.wordingsFor(DanceForm.ecd).isEmpty, isTrue);
    await teach(controller, 'zonk', DanceForm.ecd);
    expect(controller.wordingsFor(DanceForm.ecd).isEmpty, isFalse);
    expect(controller.lessonsFor(DanceForm.ecd).map((l) => l.text), ['zonk']);
  });

  test('says so when they change, and only then', () async {
    final (repos, _, controller) = await _open();
    var told = 0;
    controller.addListener(() => told++);
    await teach(controller, 'zork');
    expect(told, 1);
    final wordings = controller.wordingsFor(DanceForm.contra);
    expect(controller.wordingsFor(DanceForm.contra), same(wordings));
    // As a sync or a restore writes them.
    await repos.wordingLessons.teach(
      text: 'zonk',
      figures: [_swing],
      form: DanceForm.contra,
    );
    expect(controller.taught, hasLength(1));
    await controller.load();
    expect(told, 2);
    expect(controller.taught, hasLength(2));
    expect(controller.wordingsFor(DanceForm.contra), isNot(same(wordings)));
  });

  test('keeps what it has when a read fails', () async {
    final (_, lessons, controller) = await _open();
    await teach(controller, 'zork');
    lessons.failsAfter = 0;
    await expectLater(controller.load(), throwsStateError);
    expect(controller.taught.map((l) => l.lesson.text), ['zork']);
    expect(controller.wordingsFor(DanceForm.contra).isEmpty, isFalse);
  });

  test('has a lesson that is kept though the read after it fails', () async {
    final (repos, lessons, controller) = await _open();
    await teach(controller, 'zork');
    lessons.failsAfter = 1;
    await teach(controller, 'zonk');
    expect(controller.taught.map((l) => l.lesson.text), ['zork', 'zonk']);
    expect(await repos.wordingLessons.list(), hasLength(2));
    // The same line taught again is one lesson.
    lessons.failsAfter = 1;
    await teach(controller, 'zork');
    expect(controller.taught.map((l) => l.lesson.text), ['zonk', 'zork']);
  });

  test('keeps nothing of a line that can\'t be taught', () async {
    final (repos, _, controller) = await _open();
    await expectLater(
      controller.teach(text: ' ', figures: [_swing], form: DanceForm.contra),
      throwsA(isA<Object>()),
    );
    expect(controller.taught, isEmpty);
    expect(await repos.wordingLessons.list(), isEmpty);
  });

  test('has the newer lessons when an older read ends last', () async {
    final (_, lessons, controller) = await _open();
    final older = Completer<void>();
    lessons.reads.add(older);
    final slow = controller.load();
    await teach(controller, 'zork');
    expect(controller.taught, hasLength(1));
    older.complete();
    await slow;
    expect(controller.taught, hasLength(1));
  });

  test(
    'has a lesson once it is kept, though a newer read is not done',
    () async {
      final (_, lessons, controller) = await _open();
      await teach(controller, 'zork');
      // Its own read after teaching, which a sync's overtakes.
      final own = Completer<void>();
      final newer = Completer<void>();
      // The first is the read that [teach] of the repository does.
      lessons.reads.addAll([Completer<void>()..complete(), own, newer]);
      final taught = teach(controller, 'zonk');
      while (lessons.reads.length > 1) {
        await Future<void>.delayed(Duration.zero);
      }
      final reload = controller.load();
      own.complete();
      await taught;
      expect(controller.taught.map((l) => l.lesson.text), ['zork', 'zonk']);
      newer.complete();
      await reload;
      expect(controller.taught.map((l) => l.lesson.text), ['zork', 'zonk']);
    },
  );

  test('may be let go while it reads', () async {
    final repos = openTestRepositories();
    final lessons = _HeldLessons(repos.settings);
    final controller = WordingLessonsController(lessons);
    final read = Completer<void>();
    lessons.reads.add(read);
    final load = controller.load();
    controller.dispose();
    read.complete();
    await load;
    expect(controller.taught, isEmpty);
  });
}
