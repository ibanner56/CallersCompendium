import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

Figure _read(String line, {DanceForm form = DanceForm.contra}) =>
    parseFreeTextFigureEntry(
      line,
      taxonomy: shippedTaxonomies.forForm(form),
      dialect: Dialect.canonical,
    ).single;

TaughtLesson _lesson({
  String text = 'robins half hey right',
  List<Figure>? figures,
  DanceForm form = DanceForm.contra,
  bool exactOnly = false,
}) => TaughtLesson(
  lesson: WordingLesson(
    id: 'a',
    text: text,
    figures: figures ?? [_read('half hey')],
    exactOnly: exactOnly,
  ),
  form: form,
  taughtAt: DateTime.utc(2026, 12, 30, 9, 15),
);

/// [value] as the settings table gives it back.
Object? _stored(Object? value) => jsonDecode(jsonEncode(value));

void main() {
  test('the stored value holds the line, its figures, the form and when', () {
    final figure = _read('half hey');
    expect(_lesson().settingsKey, 'wording_lesson:a');
    expect(_lesson().toJson(), {
      'v': 1,
      'text': 'robins half hey right',
      'figures': [figureToJson(figure)],
      'form': 'contra',
      'taughtAt': '2026-12-30T09:15:00.000Z',
    });
    expect(_lesson(exactOnly: true).toJson()['exactOnly'], isTrue);
  });

  test('is read back as it was written', () {
    for (final lesson in [
      _lesson(),
      _lesson(exactOnly: true),
      _lesson(
        text: 'b&s nbr, then hey',
        figures: [
          _read('neighbor balance and swing'),
          _read('half hey').copyWith(note: 'watch for Jo'),
        ],
      ),
      _lesson(
        text: 'siding to R shldr',
        figures: [_read('partner siding', form: DanceForm.ecd)],
        form: DanceForm.ecd,
      ),
    ]) {
      final read = TaughtLesson.decode('a', _stored(lesson.toJson()));
      expect(read.problem, isNull, reason: lesson.lesson.text);
      final back = read.value!;
      expect(back.id, 'a');
      expect(back.lesson.text, lesson.lesson.text);
      expect(back.lesson.figures, lesson.lesson.figures);
      expect(back.lesson.exactOnly, lesson.lesson.exactOnly);
      expect(back.form, lesson.form);
      expect(back.taughtAt, lesson.taughtAt);
      expect(back.isUsable, isTrue, reason: lesson.lesson.text);
      expect(back.toJson(), lesson.toJson());
    }
  });

  test('a time is kept in UTC, so every device orders the lessons alike', () {
    final local = DateTime.fromMillisecondsSinceEpoch(1800000000000);
    final taught = TaughtLesson(
      lesson: _lesson().lesson,
      form: DanceForm.contra,
      taughtAt: local,
    );
    expect(taught.toJson()['taughtAt'], '2027-01-15T08:00:00.000Z');
  });

  test('a value that this build could not keep whole is not read', () {
    final good = _lesson().toJson();
    final figure = figureToJson(_read('half hey'));
    final meanwhile = {
      'move': meanwhileMove,
      'params': {
        'beats': 8,
        'figures': [figure, figure],
      },
    };
    // Containers of alternating kinds, [levels] deep under the first.
    Map<String, Object?> nested(int levels) => {
      'move': levels.isEven ? meanwhileMove : sequenceMove,
      'params': {
        'beats': 8,
        'figures': [figure, levels == 0 ? figure : nested(levels - 1)],
      },
    };
    expect(
      TaughtLesson.decode(
        'a',
        _stored({
          ...good,
          'figures': [nested(kMaxContainerDepth - 1)],
        }),
      ).isOk,
      isTrue,
    );
    Map<String, Object?> withFigure(Map<String, Object?> change) => {
      ...good,
      'figures': [
        {...figure, ...change},
      ],
    };
    for (final (value, problem) in <(Object?, String)>[
      (null, 'not an object'),
      ('x', 'not an object'),
      (<String, Object?>{}, 'v: missing'),
      ({...good, 'v': 2}, 'v: newer than this build'),
      ({...good, 'v': '1'}, 'v: missing or invalid'),
      ({...good, 'extra': 1}, 'an unknown key'),
      ({...good, 'text': 3}, 'text'),
      ({...good, 'text': '  '}, 'text'),
      ({...good, 'text': 'x' * (maxFreeTextEntryLength + 1)}, 'text'),
      ({...good, 'figures': figure}, 'figures: missing'),
      ({...good, 'figures': <Object?>[]}, 'figures: missing'),
      (
        {
          ...good,
          'figures': List.filled(maxShorthandTargetFigures + 1, figure),
        },
        'figures: missing',
      ),
      (withFigure({'addedLater': 1}), 'figures: one with an unknown key'),
      (withFigure({'schemaVersion': figureSchemaVersion + 1}), 'figures: one'),
      (withFigure({'move': 3}), 'figures: one'),
      (withFigure({'note': 3}), 'figures: one'),
      (
        withFigure({
          'move': meanwhileMove,
          'params': {
            'beats': 8,
            'figures': [figure],
          },
        }),
        'figures: one',
      ),
      (
        {
          ...good,
          'figures': [figure, 'x'],
        },
        'figures: one that cannot be read',
      ),
      // Containers that don't nest so, which would be left out too.
      for (final inside in [
        {
          'move': meanwhileMove,
          'params': {
            'beats': 8,
            'figures': [figure, figure, meanwhile],
          },
        },
        nested(kMaxContainerDepth),
      ])
        (
          {
            ...good,
            'figures': [inside],
          },
          'figures: one that cannot be read',
        ),
      // What a container has of its own, at either depth. One inside another
      // would only be left out of it.
      for (final change in [
        {'note': 3},
        {'progression': 'x'},
        {'schemaVersion': 'x'},
      ]) ...[
        (
          {
            ...good,
            'figures': [
              {...meanwhile, ...change},
            ],
          },
          'figures: one that cannot be read',
        ),
        (
          {
            ...good,
            'figures': [
              {
                'move': sequenceMove,
                'params': {
                  'beats': 16,
                  'figures': [
                    figure,
                    figure,
                    {...meanwhile, ...change},
                  ],
                },
              },
            ],
          },
          'figures: one that cannot be read',
        ),
      ],
      ({...good, 'form': 'polka'}, 'form'),
      ({...good}..remove('form'), 'form'),
      ({...good, 'taughtAt': 'yesterday'}, 'taughtAt'),
      ({...good, 'taughtAt': '2026-12-30T09:15:00.000'}, 'taughtAt'),
      ({...good}..remove('taughtAt'), 'taughtAt'),
      ({...good, 'exactOnly': 'yes'}, 'exactOnly'),
    ]) {
      final read = TaughtLesson.decode('a', _stored(value));
      expect(read.isOk, isFalse, reason: '$value');
      expect(read.problem, startsWith(problem), reason: '$value');
    }
    for (final id in ['', '  ']) {
      expect(TaughtLesson.decode(id, good).problem, 'no id');
    }
  });

  test('a figure that this build doesn\'t know is kept, not used', () {
    final newer = {
      ..._lesson().toJson(),
      'figures': [
        {
          'schemaVersion': 1,
          'move': 'figure_of_2031',
          'params': {'whom': 'partners'},
        },
      ],
    };
    final read = TaughtLesson.decode('a', _stored(newer)).value!;
    expect(read.isUsable, isFalse);
    expect(read.toJson(), newer);
  });

  test('one that can\'t be read says whether a newer build may have written '
      'it', () {
    final good = _lesson().toJson();
    final figure = figureToJson(_read('half hey'));
    for (final (change, mayBeNewer) in <(Map<String, Object?>, bool)>[
      ({'v': 2}, true),
      ({'extra': 1}, true),
      ({'form': 'polka'}, true),
      (
        {
          'figures': [
            {...figure, 'addedLater': 1},
          ],
        },
        true,
      ),
      ({'v': 0}, false),
      ({'v': null}, false),
      ({'form': 3}, false),
      ({'text': ''}, false),
      (
        {
          'figures': [
            {...figure, 'note': 3},
          ],
        },
        false,
      ),
    ]) {
      final read = TaughtLesson.decode('a', _stored({...good, ...change}));
      expect(read.isOk, isFalse, reason: '$change');
      expect(read.mayBeNewer, mayBeNewer, reason: '$change');
    }
    expect(TaughtLesson.decode('a', _stored(good)).mayBeNewer, isFalse);
  });

  test('is usable when the learner can use it', () {
    // Marks and a progression are no part of what a lesson teaches.
    final marked = _read('half hey')
        .withStepMarks(uncounted: true, phraseLabel: 'Tag')
        .copyWith(progression: true);
    expect(_lesson(figures: [marked]).isUsable, isTrue);
    for (final text in ['(8)', '!!!', 'the']) {
      expect(_lesson(text: text).isUsable, isFalse, reason: text);
      expect(
        LearnedWordings([
          _lesson(text: text).lesson,
        ], taxonomy: shippedTaxonomies.forForm(DanceForm.contra)).isEmpty,
        isTrue,
        reason: text,
      );
    }
  });

  test('a use of one of the caller\'s own figures is not usable', () {
    final use = userFigureUseFigure(
      id: 'mine',
      args: const {},
      text: 'grand spin',
      beats: 8,
    );
    expect(_lesson(figures: [use]).isUsable, isFalse);
  });

  group('read as the store will keep it', () {
    test('a line of only invisible characters is no line', () {
      final value = _lesson(text: '\u200B').toJson();
      expect(TaughtLesson.decode('a', value).isOk, isTrue);
      expect(TaughtLesson.decodeAsStored('a', value).isOk, isFalse);
    });

    test('a value whose keys become one when stored is answered', () {
      // The store keeps such a value as it is, so it is read as it is.
      final figure = {
        ...figureToJson(_read('half hey')),
        'caf\u00E9': 1,
        'cafe\u0301': 2,
      };
      final read = TaughtLesson.decodeAsStored('a', {
        ..._lesson().toJson(),
        'figures': [figure],
      });
      expect(read.problem, 'figures: one with an unknown key');
    });

    test('anything at all is answered, never thrown', () {
      for (final value in <Object?>[
        null,
        3,
        'x',
        DateTime(2026),
        {1: 2},
        {
          ..._lesson().toJson(),
          'figures': [Object()],
        },
      ]) {
        expect(
          TaughtLesson.decodeAsStored('a', value).isOk,
          isFalse,
          reason: '$value',
        );
      }
    });
  });
}
