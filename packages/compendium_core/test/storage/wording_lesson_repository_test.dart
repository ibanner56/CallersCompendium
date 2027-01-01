import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import 'test_database.dart';

/// Settings whose [remove] fails.
class _FailsToRemove extends SettingsRepository {
  _FailsToRemove(super.db);

  @override
  Future<void> remove(
    String key, {
    DateTime? at,
    bool permanent = false,
  }) async => throw StateError('no');
}

/// Settings that count how often the lessons are looked up.
class _CountsReads extends SettingsRepository {
  _CountsReads(super.db);

  int reads = 0;

  @override
  Future<List<String>> keysWithPrefix(String prefix) {
    if (prefix == wordingLessonKeyPrefix) reads++;
    return super.keysWithPrefix(prefix);
  }
}

void main() {
  late CompendiumDatabase db;
  late SettingsRepository settings;
  late WordingLessonRepository repo;

  setUp(() {
    db = openTestDatabase();
    settings = SettingsRepository(db);
    repo = WordingLessonRepository(settings);
  });

  tearDown(() => db.close());

  Figure read(String line) =>
      parseFreeTextFigureEntry(line, dialect: Dialect.canonical).single;

  DateTime at(int minute) => DateTime.utc(2026, 12, 30, 9, minute);

  Future<TaughtLesson> teach(
    String text, {
    List<Figure>? figures,
    DanceForm form = DanceForm.contra,
    bool exactOnly = false,
    int minute = 0,
  }) => repo.teach(
    text: text,
    figures: figures ?? [read('neighbor swing')],
    form: form,
    exactOnly: exactOnly,
    at: at(minute),
  );

  Future<List<String>> lines() async => [
    for (final stored in await repo.list())
      stored.taught?.lesson.text ?? '<unreadable>',
  ];

  Future<void> putRaw(String id, Object? value) =>
      settings.set('$wordingLessonKeyPrefix$id', value);

  test('many are deleted with one reading of them all', () async {
    final counting = _CountsReads(db);
    final many = WordingLessonRepository(counting);
    final ids = [
      for (final text in ['nbr sw', 'nbr hey', 'nbr do', 'nbr bal'])
        (await many.teach(
          text: text,
          figures: [read('neighbor swing')],
          form: DanceForm.contra,
        )).id,
    ];
    counting.reads = 0;
    await many.deleteAll(ids.skip(1));
    expect(counting.reads, 1);
    expect(await lines(), ['nbr sw']);
  });

  group('when a lesson was last used', () {
    DateTime day(int day, [int hour = 12]) => DateTime.utc(2027, 1, day, hour);
    Future<DateTime?> updatedAt(String id) async =>
        (await db.select(db.settings).get())
            .where((r) => r.key == 'wording_lesson_used:$id')
            .singleOrNull
            ?.updatedAt
            ?.toUtc();

    test('is a date alone, written once a week at most', () async {
      final a = await teach('nbr sw');
      expect(await repo.lastUsed(), isEmpty);
      await repo.markUsed([a.id, a.id], at: day(1, 23));
      expect(await settings.get('wording_lesson_used:${a.id}'), '2027-01-01');
      expect(await repo.lastUsed(), {a.id: DateTime.utc(2027)});
      await repo.markUsed([a.id], at: day(7));
      expect(await updatedAt(a.id), day(1, 23));
      await repo.markUsed([a.id], at: day(8, 0));
      expect(await repo.lastUsed(), {a.id: DateTime.utc(2027, 1, 8)});
      expect(await updatedAt(a.id), day(8, 0));
      // The lesson's own record isn't touched, so a correction on another device
      // still wins over it.
      expect((await repo.list()).single.taught?.taughtAt, a.taughtAt);
    });

    test('is kept of lessons that are there, and goes with them', () async {
      final a = await teach('nbr sw');
      final b = await teach('nbr hey');
      await repo.markUsed([a.id, b.id, 'gone'], at: day(1));
      expect((await repo.lastUsed()).keys, unorderedEquals([a.id, b.id]));
      await repo.deleteAll([a.id, b.id], at: day(2));
      expect(await repo.list(), isEmpty);
      expect(await repo.lastUsed(), isEmpty);
      await repo.saveAll([a, b], lastUsed: {a.id: day(1)}, at: day(3));
      expect(await repo.list(), hasLength(2));
      expect(await repo.lastUsed(), {a.id: DateTime.utc(2027)});
    });

    test('is written over a day that is yet to come', () async {
      final a = await teach('nbr sw');
      await repo.markUsed([a.id], at: DateTime.utc(2036));
      await repo.markUsed([a.id], at: day(1));
      expect(await repo.lastUsed(), {a.id: DateTime.utc(2027)});
    });

    test('is nothing where the value is no date', () async {
      final a = await teach('nbr sw');
      await settings.set('wording_lesson_used:${a.id}', 'soon');
      expect(await repo.lastUsed(), isEmpty);
      await repo.markUsed([a.id], at: day(1));
      expect(await repo.lastUsed(), hasLength(1));
    });
  });

  test(
    'each lesson is its own settings value, as the codec writes it',
    () async {
      final a = await teach('nbr sw', exactOnly: true);
      final b = await teach(
        'robins half hey right',
        figures: [read('half hey')],
      );
      expect(a.id, isNot(b.id));
      expect(await settings.keysWithPrefix('wording_lesson:'), hasLength(2));
      expect(await settings.get('wording_lesson:${a.id}'), a.toJson());
      expect(await settings.get('wording_lesson:${b.id}'), b.toJson());
      expect(a.lesson.exactOnly, isTrue);
      expect(b.lesson.exactOnly, isFalse);
    },
  );

  test('are listed in the order they were taught, and alike on every '
      'device', () async {
    await teach('third', minute: 3);
    await teach('first', minute: 1);
    await teach('second', minute: 2);
    expect(await lines(), ['first', 'second', 'third']);

    // Two taught at the same moment on two devices, whichever arrived first.
    for (final id in ['b', 'a']) {
      await repo.save(
        TaughtLesson(
          lesson: WordingLesson(
            id: id,
            text: 'tied $id',
            figures: [read('half hey')],
          ),
          form: DanceForm.contra,
          taughtAt: at(4),
        ),
      );
    }
    expect(await lines(), ['first', 'second', 'third', 'tied a', 'tied b']);
  });

  test('what was taught reads the line, and lines like it', () async {
    final taxonomy = shippedTaxonomies.forForm(DanceForm.contra);
    Figure hey(String who, String length, String shoulder) => testFigure(
      move: 'hey',
      params: {
        ...taxonomy.entryParams('hey'),
        'pass1': who,
        'length': length,
        'shoulder': shoulder,
        'beats': length == 'full' ? 16 : 8,
      },
    );
    await teach(
      'robins half hey right',
      figures: [hey('role2s', 'half', 'right')],
    );
    final learned = LearnedWordings(
      await repo.lessonsFor(DanceForm.contra),
      taxonomy: taxonomy,
    );
    for (final (line, kind, figure) in [
      (
        'robins half hey right',
        LearnedReadingKind.exact,
        hey('role2s', 'half', 'right'),
      ),
      (
        'larks full hey left',
        LearnedReadingKind.pattern,
        hey('role1s', 'full', 'left'),
      ),
    ]) {
      final read = learned.resolve(
        line,
        builtIn: (text) => parseFreeTextFigureEntry(text),
      );
      expect(read.learned?.kind, kind, reason: line);
      expect(read.figures, [figure], reason: line);
    }
  });

  test('a lesson is for the lines of its own form', () async {
    await teach('nbr sw', minute: 1);
    await teach('nbr sw', form: DanceForm.square, minute: 2);
    await teach('nbr sw', form: DanceForm.ecd, minute: 3);
    expect(await lines(), hasLength(3));
    for (final form in DanceForm.values) {
      expect(await repo.lessonsFor(form), hasLength(1), reason: form.name);
    }
  });

  group('teaching a line again', () {
    test('replaces what it meant, under the same id, as the newest', () async {
      final first = await teach('nbr sw', minute: 1);
      await teach('other', minute: 2);
      final again = await teach(
        '  Nbr   SW ',
        figures: [read('half hey')],
        exactOnly: true,
        minute: 3,
      );
      expect(again.id, first.id);
      expect(await lines(), ['other', 'Nbr   SW']);
      final kept = (await repo.list()).last.taught!;
      expect(kept.lesson.figures, [read('half hey')]);
      expect(kept.lesson.exactOnly, isTrue);
      expect(kept.taughtAt, at(3));
    });

    test('is the same line however it is written, as the learner has '
        'it', () async {
      for (final (first, second) in [
        ('nbr sw', 'nbr sw.'),
        ('nbr-sw', 'the nbr sw!'),
        ('nbr & sw', 'nbr and sw'),
        ('nbr sw (16)', '(16) nbr sw'),
      ]) {
        final before = await teach(first, minute: 1);
        // Though another device's clock was ahead of this one's.
        final again = await teach(second, figures: [read('half hey')]);
        expect(again.id, before.id, reason: second);
        expect(await lines(), [second]);
        final learned = LearnedWordings(
          await repo.lessonsFor(DanceForm.contra),
          taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
        );
        expect(
          learned
              .resolve(first, builtIn: (text) => parseFreeTextFigureEntry(text))
              .figures,
          [read('half hey')],
        );
        await repo.delete(again.id);
      }
      // Another count is another line, as is another place for the division
      // between two figures.
      await teach('nbr sw');
      await teach('nbr sw (8)');
      final two = [read('circle left'), read('neighbor swing')];
      await teach('cl 1, nbr sw', figures: two);
      await teach('cl, 1 nbr sw', figures: two);
      expect(await lines(), hasLength(4));
    });

    test('is the same line however its letters are composed', () async {
      final first = await teach('caf\u00E9 hey');
      expect((await teach('cafe\u0301 hey', minute: 1)).id, first.id);
      expect(await lines(), ['caf\u00E9 hey']);
    });

    test('removes the other lesson for it that another device added', () async {
      final mine = await teach('nbr sw', minute: 1);
      final theirs = TaughtLesson(
        lesson: WordingLesson(
          id: 'theirs',
          text: 'NBR SW',
          figures: [read('half hey')],
        ),
        form: DanceForm.contra,
        taughtAt: at(2),
      );
      await repo.save(theirs);
      expect(await lines(), hasLength(2));

      final again = await teach('nbr sw', minute: 3);
      expect(again.id, 'theirs', reason: 'the one that held');
      expect(await lines(), ['nbr sw']);
      // A tombstone, so the other device learns of it, of the same time.
      final rows = await db.select(db.settings).get();
      expect(
        rows.singleWhere((r) => r.key == mine.settingsKey).deletedAt?.toUtc(),
        at(3),
      );
    });
  });

  test(
    'a figure is kept without what says where it stood in its dance',
    () async {
      final taught = await teach(
        'nbr sw',
        figures: [
          read('neighbor swing')
              .withStepMarks(uncounted: true, phraseLabel: 'Tag')
              .copyWith(progression: true, note: 'smooth'),
        ],
      );
      final kept = taught.lesson.figures.single;
      expect(kept.hasStepMarks, isFalse);
      expect(kept.progression, isFalse);
      expect(kept.note, 'smooth');
    },
  );

  group('refuses, writing nothing,', () {
    test('a line or a figure that can\'t be taught', () async {
      await teach('nbr sw');
      final before = await settings.all();
      for (final (text, figures) in [
        ('  ', [read('half hey')]),
        ('(8)', [read('half hey')]),
        ('!!!', [read('half hey')]),
        ('\u200B', [read('half hey')]),
        ('x' * (maxFreeTextEntryLength + 1), [read('half hey')]),
        ('nbr sw', <Figure>[]),
        // One of the caller's own figures can change or be deleted.
        (
          'nbr sw',
          [
            userFigureUseFigure(
              id: 'mine',
              args: const {},
              text: 'spin',
              beats: 8,
            ),
          ],
        ),
      ]) {
        await expectLater(
          teach(text, figures: figures),
          throwsArgumentError,
          reason: text.length > 40 ? 'too long' : '"$text"',
        );
      }
      expect(await settings.all(), before);
    });

    test('no line that joins an entry, however full it is', () async {
      await db.transaction(() async {
        for (var i = 0; i < wordingLessonMaxCount - 1; i++) {
          await putRaw('u$i', {'v': 2});
        }
      });
      await teach('nbr sw');
      await teach('nbr sw with a twirl');
      await teach('fast nbr sw');
      expect(
        (await lines()).where((line) => line != '<unreadable>'),
        hasLength(3),
      );
      await expectLater(
        teach('one more'),
        throwsA(isA<WordingLessonLimitReached>()),
      );
    });

    test('nor one that overlaps others and parts two of them', () async {
      await db.transaction(() async {
        for (var i = 0; i < wordingLessonMaxCount - 1; i++) {
          await putRaw('u$i', {'v': 2});
        }
      });
      await teach('nbr sw twirl');
      await teach('fast nbr sw twirl');
      await teach('nbr sw');
      expect(
        (await lines()).where((line) => line != '<unreadable>'),
        hasLength(3),
      );
    });

    test('one that joins an entry when there are as many lines as a device '
        'holds, but not a correction nor a line that has one', () async {
      final throwsOfLines = throwsA(
        isA<WordingLessonLimitReached>().having(
          (e) => e.ofLines,
          'lines',
          true,
        ),
      );
      // Two to an entry, so there is room for more of those.
      await db.transaction(() async {
        for (var i = 0; i < wordingLessonMaxLines; i++) {
          final taught = TaughtLesson(
            lesson: WordingLesson(
              id: 'l$i',
              text: i.isEven ? 'zork${i ~/ 2}' : 'zork${i ~/ 2} twice',
              figures: [read('half hey')],
            ),
            form: DanceForm.contra,
            taughtAt: DateTime.utc(2026),
          );
          // One it can't read counts too.
          if (i < wordingLessonMaxLines - 2) await repo.save(taught);
        }
      });
      await putRaw('newer', {'v': 2});
      await teach('zork0 slowly', figures: [read('half hey')]);
      await expectLater(
        teach('zork1 slowly', figures: [read('half hey')]),
        throwsOfLines,
      );
      await teach('zork0', figures: [read('nbr sw')]);
      await repo.teach(
        text: 'read wrongly',
        figures: [read('half hey')],
        form: DanceForm.contra,
        isCorrection: true,
      );
      expect(
        await settings.keysWithPrefix(wordingLessonKeyPrefix),
        hasLength(wordingLessonMaxLines + 1),
      );
    });

    test('one lesson more than the most a device holds, but not one for a '
        'line that has one, nor a correction', () async {
      await db.transaction(() async {
        for (var i = 0; i < wordingLessonMaxCount - 1; i++) {
          // One it can't read counts too: it is a value it keeps.
          await putRaw('u$i', {'v': 2});
        }
      });
      await teach('nbr sw');
      await expectLater(
        teach('one more'),
        throwsA(isA<WordingLessonLimitReached>()),
      );
      await teach('nbr sw', figures: [read('half hey')]);
      expect(
        await settings.keysWithPrefix(wordingLessonKeyPrefix),
        hasLength(wordingLessonMaxCount),
      );
      await repo.teach(
        text: 'read wrongly',
        figures: [read('half hey')],
        form: DanceForm.contra,
        isCorrection: true,
      );
      expect(await lines(), contains('read wrongly'));
      await expectLater(
        teach('one more'),
        throwsA(isA<WordingLessonLimitReached>()),
      );
    });
  });

  test('teaching a line again is one change', () async {
    // The write that fails is the second, the removal of the other lesson.
    final repo = WordingLessonRepository(_FailsToRemove(db));
    for (final (id, minute) in [('a', 1), ('b', 2)]) {
      await repo.save(
        TaughtLesson(
          lesson: WordingLesson(
            id: id,
            text: 'nbr sw',
            figures: [read('neighbor swing')],
          ),
          form: DanceForm.contra,
          taughtAt: at(minute),
        ),
      );
    }
    final before = await settings.all();
    await expectLater(
      repo.teach(
        text: 'nbr sw',
        figures: [read('half hey')],
        form: DanceForm.contra,
      ),
      throwsStateError,
    );
    expect(await settings.all(), before);
  });

  test('deleting a lesson doesn\'t bring back the one it replaced', () async {
    Future<void> put(String id, String text, int minute) => repo.save(
      TaughtLesson(
        lesson: WordingLesson(id: id, text: text, figures: [read('half hey')]),
        form: DanceForm.contra,
        taughtAt: at(minute),
      ),
    );
    Future<List<String>> ids() async => [
      for (final stored in await repo.list()) stored.id,
    ];

    // Two devices each added one, and a line of its own between them.
    await put('old', 'nbr sw', 1);
    await put('other', 'nbr hey', 2);
    await put('new', 'NBR sw.', 3);
    await repo.delete('new', at: at(9));
    expect(await ids(), ['other']);
    final rows = await db.select(db.settings).get();
    expect(
      rows.singleWhere((r) => r.key == 'wording_lesson:old').deletedAt?.toUtc(),
      at(9),
    );

    // Nor one that only a lesson between them had replaced: the first and the
    // last are divided at different places.
    final one = [read('neighbor allemande left')];
    final two = [...one, read('half hey')];
    Future<void> putChain() async {
      for (final (id, text, figures, minute) in [
        ('a', 'alle left 1, 1/2 hey', two, 4),
        ('b', 'alle left 1 1/2 hey', one, 5),
        ('c', 'alle left 1 1/2, hey', two, 6),
      ]) {
        await repo.save(
          TaughtLesson(
            lesson: WordingLesson(id: id, text: text, figures: figures),
            form: DanceForm.contra,
            taughtAt: at(minute),
          ),
        );
      }
    }

    await putChain();
    await repo.delete('c');
    expect(await ids(), ['other']);
    await putChain();
    // Teaching the line again replaces the same ones.
    await teach('alle left 1 1/2, hey', figures: two, minute: 7);
    expect(await ids(), ['other', 'c']);
    await repo.delete('c');

    // The one replaced goes by itself.
    await put('old', 'nbr sw', 1);
    await put('new', 'NBR sw.', 3);
    await repo.delete('old');
    expect(await ids(), ['other', 'new']);
  });

  test('a deleted lesson is a tombstone, and an Undo brings it back', () async {
    final taught = await teach('nbr sw');
    await repo.delete(taught.id);
    expect(await lines(), isEmpty);
    expect(await repo.lessonsFor(DanceForm.contra), isEmpty);
    final row = (await db.select(db.settings).get()).single;
    expect(row.deletedAt, isNotNull);

    await repo.save(taught);
    expect(await lines(), ['nbr sw']);
  });

  test('one that can\'t be read is listed last, and left as it is', () async {
    await putRaw('0', {'v': 2, 'text': 'nbr sw'});
    await teach('nbr sw');
    final stored = await repo.list();
    // Though its id would put it first.
    expect(stored.last.id, '0');
    expect(stored.last.problem, contains('newer'));
    expect(await repo.lessonsFor(DanceForm.contra), hasLength(1));
    expect(await settings.get('wording_lesson:0'), {'v': 2, 'text': 'nbr sw'});
  });

  test('save refuses what the format cannot read, writing nothing', () async {
    await expectLater(
      () async => repo.save(
        TaughtLesson(
          lesson: WordingLesson(id: 'a', text: ' ', figures: const []),
          form: DanceForm.contra,
          taughtAt: at(1),
        ),
      ),
      throwsArgumentError,
    );
    expect(await settings.all(), isEmpty);
  });
}
