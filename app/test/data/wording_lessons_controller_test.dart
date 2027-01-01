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

  test(
    'offers those not used since, or not for a year, longest first',
    () async {
      final (repos, _, controller) = await _open();
      final now = DateTime.now().toUtc();
      DateTime ago(int days) => now.subtract(Duration(days: days));
      final ids = <String, String>{};
      for (final (text, taught, used) in [
        ('zork', 900, null),
        ('zonk', 800, 10),
        ('zurk', 700, 400),
        ('zank', 1, null),
        // The clock was years ahead, and a day.
        ('zink', 600, -3000),
        ('zunk', 500, -1),
      ]) {
        final lesson = await repos.wordingLessons.teach(
          text: text,
          figures: [_swing],
          form: DanceForm.contra,
          at: ago(taught),
        );
        ids[text] = lesson.id;
        if (used != null) {
          await repos.wordingLessons.markUsed([lesson.id], at: ago(used));
        }
      }
      await controller.load();
      List<String> offered() => [
        for (final (:entry, isFigureInUse: _) in controller.longUnused(
          now: now,
          singleLines: false,
        ))
          entry.lesson.lesson.text,
      ];
      expect(offered(), ['zork', 'zink', 'zurk', 'zank']);
      expect(
        {
          for (final (:entry, isFigureInUse: _) in controller.longUnused(
            now: now,
            singleLines: true,
          ))
            if (controller.lastUsedOfEntry(entry, now: now) != null)
              entry.lesson.lesson.text,
        },
        {'zurk'},
      );
      var told = 0;
      controller.addListener(() => told++);
      await controller.markUsed([ids['zork']!, 'gone']);
      expect(offered(), ['zink', 'zurk', 'zank']);
      expect(told, 0);
      expect((await repos.wordingLessons.lastUsed()).keys, hasLength(5));
    },
  );

  test(
    'offers an entry only when none of its lines was used, or its unused lines '
    'by themselves',
    () async {
      final (_, _, controller) = await _open();
      await teach(controller, 'zork the wibble');
      await teach(controller, 'zork the wibble twice');
      await teach(controller, 'zork the wibble slowly');
      await teach(controller, 'zonk');
      expect(controller.held, 2);
      List<(String, int, bool)> offered({required bool singleLines}) => [
        for (final (:entry, :isFigureInUse) in controller.longUnused(
          singleLines: singleLines,
        ))
          (entry.lesson.lesson.text, entry.lessons.length, isFigureInUse),
      ];
      const whole = [('zork the wibble', 3, false), ('zonk', 1, false)];
      expect(offered(singleLines: false), whole);
      expect(offered(singleLines: true), whole);
      await controller.markUsed([controller.taught[1].id]);
      expect(offered(singleLines: false), [('zonk', 1, false)]);
      // Without the first, the other two would be an entry each.
      expect(offered(singleLines: true), [
        ('zork the wibble slowly', 1, true),
        ('zonk', 1, false),
      ]);
      await controller.delete(controller.taught[2]);
      expect(offered(singleLines: true), [
        ('zork the wibble', 1, true),
        ('zonk', 1, false),
      ]);
    },
  );

  test('a lesson taught meanwhile isn\'t used by its own line', () async {
    final (repos, _, controller) = await _open();
    LearnedReading read(String line) => controller
        .wordingsFor(DanceForm.contra)
        .resolve(line, builtIn: parseFreeTextFigureEntry)
        .learned!;
    final uses = controller.uses();
    await teach(controller, 'zork the wibble');
    uses.add(read('zork the wibble'));
    await uses.save();
    expect(await repos.wordingLessons.lastUsed(), isEmpty);
    // It is by the same line in another dance.
    await (controller.uses()..add(read('zork the wibble'))).save();
    expect(await repos.wordingLessons.lastUsed(), hasLength(1));
  });

  test('is nearly full at nine tenths of the limit', () async {
    final (repos, _, controller) = await _open();
    for (var i = 0; i < wordingLessonMaxCount * 9 ~/ 10 - 1; i++) {
      await repos.settings.set('$wordingLessonKeyPrefix$i', {'v': 99});
    }
    await controller.load();
    expect(controller.isNearlyFull, isFalse);
    await teach(controller, 'zork');
    expect(controller.isNearlyFull, isTrue);
    expect(controller.isNearlyFullOfLines, isFalse);
    // Those it can't read are lines too.
    expect(controller.heldLines, wordingLessonMaxCount * 9 ~/ 10);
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

  List<String> lines(WordingLessonsController controller) => [
    for (final taught in controller.inForce) taught.lesson.text,
  ];

  test('deletes a lesson, and puts it back where it was', () async {
    final (repos, lessons, controller) = await _open();
    await teach(controller, 'zork');
    await teach(controller, 'zonk');
    final zork = controller.taught.first;
    await controller.markUsed([zork.id]);
    final used = controller.lastUsedOfAll([zork]);
    expect(used, hasLength(1));
    for (final readFails in [false, true]) {
      if (readFails) lessons.failsAfter = 1;
      await controller.delete(zork);
      expect(lines(controller), ['zonk']);
      expect(await repos.wordingLessons.list(), hasLength(1));
      if (readFails) lessons.failsAfter = 0;
      await controller.restoreAll([zork], lastUsed: used);
      expect(await repos.wordingLessons.lastUsed(), used);
      expect(lines(controller), ['zork', 'zonk']);
      expect(await repos.wordingLessons.list(), hasLength(2));
    }
  });

  test('has the lesson that holds, of two for the same line', () async {
    final (repos, lessons, controller) = await _open();
    Future<void> save(String id, String text, int day, DanceForm form) =>
        repos.wordingLessons.save(
          TaughtLesson(
            lesson: WordingLesson(id: id, text: text, figures: [_swing]),
            form: form,
            taughtAt: DateTime.utc(2026, 1, day),
          ),
        );
    // As another device can have added one.
    final (first, second, third) = (
      '00000000-0000-4000-8000-000000000001',
      '00000000-0000-4000-8000-000000000002',
      '00000000-0000-4000-8000-000000000003',
    );
    await save(first, 'zork', 1, DanceForm.contra);
    await save(second, 'Zork!', 2, DanceForm.contra);
    await save(third, 'zork', 3, DanceForm.ecd);
    await controller.load();
    expect(controller.taught, hasLength(3));
    expect(lines(controller), ['Zork!', 'zork']);
    expect(controller.lessonFor('ZORK', DanceForm.contra)?.id, second);
    expect(controller.lessonFor('zork', DanceForm.ecd)?.id, third);
    expect(controller.lessonFor('zonk', DanceForm.ecd), isNull);
    await teach(controller, 'zonk');
    expect(lines(controller), ['Zork!', 'zork', 'zonk']);
    // The one that it replaced doesn't come back in its place.
    for (final readFails in [false, true]) {
      await save(first, 'zork', 1, DanceForm.contra);
      await save(second, 'Zork!', 2, DanceForm.contra);
      await controller.load();
      if (readFails) lessons.failsAfter = 1;
      await controller.delete(controller.inForce.first);
      expect(lines(controller), ['zork', 'zonk'], reason: '$readFails');
      expect(controller.lessonFor('zork', DanceForm.contra), isNull);
    }
  });

  test('counts those that it can\'t read', () async {
    final (repos, _, controller) = await _open();
    await teach(controller, 'zork');
    expect(controller.unreadable, 0);
    await repos.settings.set('${wordingLessonKeyPrefix}newer', {'v': 99});
    await controller.load();
    expect(controller.unreadable, 1);
    expect(controller.taught, hasLength(1));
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

  test('keeps what a newer read brought before its own ended', () async {
    final (repos, lessons, controller) = await _open();
    await teach(controller, 'zork');
    final own = Completer<void>();
    lessons.reads.addAll([Completer<void>()..complete(), own]);
    final taught = teach(controller, 'zonk');
    while (lessons.reads.isNotEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    await repos.wordingLessons.teach(
      text: 'synced',
      figures: [_swing],
      form: DanceForm.contra,
    );
    await controller.load();
    own.complete();
    await taught;
    expect(lines(controller), unorderedEquals(['zork', 'zonk', 'synced']));
  });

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
