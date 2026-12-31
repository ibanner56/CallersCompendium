import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

void main() {
  final hey = testFigure(move: 'hey', params: const {'pass1': 'role2s'});
  final swing = testFigure(move: 'swing', params: const {'who': 'partners'});

  /// What [lines] become, each entry as its line and what the others add.
  List<List<String>> entries(
    List<String> lines, {
    Map<String, List<Figure>> figures = const {},
    Map<String, DanceForm> forms = const {},
  }) => [
    for (final entry in lessonEntries([
      for (final (i, line) in lines.indexed)
        TaughtLesson(
          lesson: WordingLesson(
            id: '$i',
            text: line,
            figures: figures[line] ?? [hey],
          ),
          form: forms[line] ?? DanceForm.contra,
          taughtAt: DateTime.utc(2026, 1, 1 + i),
        ),
    ]))
      [
        entry.lesson.lesson.text,
        for (final addition in entry.additions) addition.words,
      ],
  ];

  test('a line with a few words more joins the one it adds to', () {
    expect(
      entries([
        'robins half hey right, with a ricochet',
        'Robins half hey right',
        'robins slow half hey right',
        'robins half hey right (8)',
        'larks half hey right',
      ]),
      [
        ['Robins half hey right', 'with a ricochet', 'slow', '(8)'],
        ['larks half hey right'],
      ],
    );
  });

  test('not with more than six, or in two places', () {
    expect(entries(['zork', 'zork a b c d e f']), [
      ['zork', 'a b c d e f'],
    ]);
    expect(entries(['zork', 'zork a b c d e f g']), hasLength(2));
    expect(entries(['zork blip', 'a zork blip b']), hasLength(2));
  });

  test('nor one that means other moves, or is of another form', () {
    expect(
      entries(
        ['zork', 'zork twice'],
        figures: {
          'zork twice': [hey, swing],
        },
      ),
      hasLength(2),
    );
    expect(
      entries(['zork', 'zork twice'], forms: {'zork twice': DanceForm.ecd}),
      hasLength(2),
    );
  });

  test('one that adds to an addition only has an entry of its own', () {
    expect(entries(['zork blip', 'a zork blip', 'a zork blip b']), [
      ['zork blip', 'a'],
      ['a zork blip b'],
    ]);
    // It joins the closest of two.
    expect(entries(['zork', 'blip zork wobble', 'blip zork wobble x']), [
      ['zork'],
      ['blip zork wobble', 'x'],
    ]);
  });

  test('a thousand lines take no time to speak of', () {
    final lines = [
      for (var i = 0; i < 1000; i++) 'zork$i ${'blip ' * (i % 24)}',
    ];
    expect(entries(lines), hasLength(1000));
  });
}
