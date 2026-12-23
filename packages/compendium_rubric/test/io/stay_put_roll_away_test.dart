// Guard tests for a roll away where the guiding dancer stays put, read from
// a Caller's Box record (docs/taxonomy.md, the `roll_away` entry). The
// compiler does not model where the rolled dancer goes, so the figure is
// deferred, and the bridge has to say which roll away it is: in a
// `core.Figure`, `halfSashay: false` means the guide stays put, while a
// record's bare `false` is read as the default a build before taxonomy v41
// stored. The two fixtures under test/io/callersbox/ are Caller's Box
// records verbatim (permission `full`). Composition 97 is written out here
// with its record's own formation, progression and figure lines.
import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

String _record(String name) => File(
  'test/io/callersbox/$name.json',
).readAsStringSync().replaceFirst('\uFEFF', '');

/// Composition 97 (Caller's Box #14641, permission `full`), whose first two
/// figures are each a stay-put roll away inside "In long lines, go forward
/// and back while".
final String _composition97 = jsonEncode({
  'ID': '14641',
  'Name': 'Composition 97',
  'Authors': ['Greg Frock'],
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Becket',
  'FormationDetail': '',
  'Progression': 'Double',
  'Direction': 'CW',
  'Mixer?': '',
  'phrases': [
    {
      'name': 'A1',
      'figures': [
        '(8) In long lines, go forward and back while partner roll away '
            '(W roll L, M stay put)',
        '(8) In long lines, go forward and back while partner roll away '
            '(M roll L, W stay put)',
      ],
    },
    {
      'name': 'A2',
      'figures': ['(8) Women allemande right 1 & 1/2', '(8) N3 neighbor swing'],
    },
    {
      'name': 'B1',
      'figures': [
        '(7) Circle left 3/4 [with N3]',
        '(2) Pass through along (PR)',
        '(7) Shadow allemande left 1',
      ],
    },
    {
      'name': 'B2',
      'figures': ['(8) Partner right shoulder round', '(8) Partner swing'],
    },
  ],
  'CallingNotes': <Object?>[],
});

Future<core.Dance> _imported(String payload) async {
  final adapter = core.CallersBoxAdapter();
  final discovered = await adapter.discover(
    core.ImportRequest(payload: payload),
  );
  return adapter.parse(await adapter.fetch(discovered.single)).dance;
}

/// Every `roll_away` in [figures], at any depth, as the record carries it.
List<Map<String, Object?>> _rollAways(List<Object?> figures) => [
  for (final figure in figures.cast<Map<String, Object?>>()) ...[
    if (figure['move'] == 'roll_away')
      figure['params']! as Map<String, Object?>,
    if ((figure['params']! as Map<String, Object?>)['figures']
        case final List<Object?> children)
      ..._rollAways(children),
  ],
];

/// [json], a decoded `figures_json` value, without the stay-put marker
/// anywhere in it: what a build before taxonomy v41 stored for the same
/// figures.
Object? _withoutMarker(Object? json) => switch (json) {
  final Map<String, Object?> map => {
    for (final entry in map.entries)
      if (entry.key != core.rollAwayStaysPutMarker)
        entry.key: _withoutMarker(entry.value),
  },
  final List<Object?> list => [for (final item in list) _withoutMarker(item)],
  _ => json,
};

void main() {
  test('Pumpkin Spice Madness (#15045) is deferred at "Partner roll away '
      '(M roll R, W stay put)", not danced as a trade', () async {
    final run = (await runCallersBoxPayload(
      _record('pumpkin_spice_madness'),
      label: '15045',
    )).single;

    expect(run.outcome, DanceOutcome.unsupported, reason: '$run');
    expect(run.blockedByDeferral, isTrue, reason: '$run');
    expect(run.inScope, isFalse);
    expect(run.stoppedAt, 1, reason: '$run');
    expect(run.detail, contains('stays put'));
  });

  test('the app cannot check the stored dance yet, and names the roll '
      'away', () async {
    // A stored dance takes the same bridge. Its record marks no figure as
    // the progression, so the app tries its last figure alone, and that
    // reading used to compile with both roll aways danced as trades.
    final dance = await _imported(_record('pumpkin_spice_madness'));
    expect(
      verifyDance(dance),
      const CannotCheckYet(CannotCheckReason.deferred, figure: 1),
    );
  });

  test('the bridge marks a stay-put roll away, so the parser does not read '
      'its false as the old default', () async {
    final dance = await _imported(_record('pumpkin_spice_madness'));
    // The import's own reading, which the bridge starts from.
    expect(
      [
        for (final figure in decodedFigures(dance)!)
          if (figure.move == 'roll_away') figure.params['halfSashay'],
      ],
      [false, false],
    );

    final rolls = _rollAways(
      bridgeCoreDance(dance).record['figures']! as List<Object?>,
    );
    expect(rolls, hasLength(2));
    for (final params in rolls) {
      expect(params['halfSashay'], isFalse);
      expect(params[core.rollAwayStaysPutMarker], isTrue, reason: '$params');
    }
  });

  test('a dance stored through core\'s codec keeps the distinction: a stay '
      'put is still deferred, and a false stored before taxonomy v41 is '
      'still an ordinary roll away', () async {
    // The bridge takes `halfSashay: false` on a figure in memory to mean a
    // stay put. That holds because core's codec drops a `false` that has no
    // marker beside it when it decodes one, which is what a build before
    // v41 stored as the plain default.
    final dance = await _imported(_record('pumpkin_spice_madness'));
    final stored = core.encodeFigures(decodedFigures(dance)!);
    expect(stored, contains(core.rollAwayStaysPutMarker));

    final reread = dance.copyWith(figures: core.decodeFigures(stored));
    expect(
      verifyDance(reread),
      const CannotCheckYet(CannotCheckReason.deferred, figure: 1),
    );

    final before = dance.copyWith(
      figures: core.decodeFigures(
        jsonEncode(_withoutMarker(jsonDecode(stored))),
      ),
    );
    expect(
      [
        for (final figure in decodedFigures(before)!)
          if (figure.move == 'roll_away')
            figure.params.containsKey('halfSashay'),
      ],
      [false, false],
    );
    final rolls = _rollAways(
      bridgeCoreDance(before).record['figures']! as List<Object?>,
    );
    expect(rolls, hasLength(2));
    for (final params in rolls) {
      expect(params.containsKey(core.rollAwayStaysPutMarker), isFalse);
    }
    // Read that way the dance compiles, as it did before the bridge wrote
    // the marker: both roll aways are danced as trades.
    final run = runStoredDance(before);
    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
    expect(run.blockedByDeferral, isFalse);
  });

  test('one inside "In long lines, go forward and back while partner roll '
      'away (W roll L, M stay put)" is marked too', () async {
    final rolls = _rollAways(
      bridgeCoreDance(await _imported(_composition97)).record['figures']!
          as List<Object?>,
    );
    expect(rolls, hasLength(2));
    for (final params in rolls) {
      expect(params[core.rollAwayStaysPutMarker], isTrue, reason: '$params');
    }

    final run = (await runCallersBoxPayload(
      _composition97,
      label: '14641',
    )).single;
    expect(run.outcome, DanceOutcome.unsupported, reason: '$run');
    expect(run.blockedByDeferral, isTrue, reason: '$run');
    expect(run.stoppedAt, 0, reason: '$run');
    expect(run.detail, contains('stays put'));
  });

  test('a roll away two containers deep is marked too', () async {
    // Core allows a container inside a container of another kind. Here the
    // stay-put roll away of Composition 97's first figure is put inside a
    // `sequence` within its `modifier`, and stored through core's codec as
    // the app would store it.
    final dance = await _imported(_composition97);
    final figures = decodedFigures(dance)!;
    final children = (figures.first.params['figures']! as List)
        .cast<core.Figure>();
    expect(figures.first.move, 'modifier');
    expect(
      [for (final child in children) child.move],
      ['long_lines', 'roll_away'],
    );
    final nested = dance.copyWith(
      figures: core.decodeFigures(
        core.encodeFigures([
          figures.first.copyWith(
            params: {
              ...figures.first.params,
              'figures': [
                children.first,
                core.Figure.sequence(
                  figures: [children.last, children.last],
                  beats: 8,
                ),
              ],
            },
          ),
          ...figures.skip(1),
        ]),
      ),
    );

    final outer =
        (bridgeCoreDance(nested).record['figures']! as List<Object?>).first!
            as Map<String, Object?>;
    final inner =
        ((outer['params']! as Map<String, Object?>)['figures']!
                    as List<Object?>)
                .last!
            as Map<String, Object?>;
    expect(inner['move'], 'sequence');
    final rolls = _rollAways([inner]);
    expect(rolls, hasLength(2));
    for (final params in rolls) {
      expect(params['halfSashay'], isFalse);
      expect(params[core.rollAwayStaysPutMarker], isTrue, reason: '$params');
    }

    final run = runStoredDance(nested);
    expect(run.outcome, DanceOutcome.unsupported, reason: '$run');
    expect(run.blockedByDeferral, isTrue, reason: '$run');
    expect(run.stoppedAt, 0, reason: '$run');
    expect(run.detail, contains('stays put'));
  });

  test('a roll away set to a stay put by hand, with no note beside it, is '
      'marked and deferred too', () async {
    // The marker comes from the figure's own flag, not from the wording the
    // import keeps as a note: a figure a caller edits has no such note. Here
    // the ordinary roll away of Dancing to the Stars (#14295) is replaced by
    // one with `halfSashay: false` and nothing else changed.
    final dance = await _imported(_record('dancing_to_the_stars'));
    final figures = decodedFigures(dance)!;
    final at = figures.indexWhere((figure) => figure.move == 'roll_away');
    expect(at, isNonNegative);
    final edited = dance.copyWith(
      figures: [
        for (final (index, figure) in figures.indexed)
          if (index == at)
            core_test.testFigure(
              move: 'roll_away',
              params: {...figure.params, 'halfSashay': false},
            )
          else
            figure,
      ],
    );
    expect(decodedFigures(edited)![at].note, isNull);

    final rolls = _rollAways(
      bridgeCoreDance(edited).record['figures']! as List<Object?>,
    );
    expect(rolls, hasLength(1));
    expect(rolls.single['halfSashay'], isFalse);
    expect(
      rolls.single[core.rollAwayStaysPutMarker],
      isTrue,
      reason: '${rolls.single}',
    );

    final run = runStoredDance(edited);
    expect(run.outcome, DanceOutcome.unsupported, reason: '$run');
    expect(run.blockedByDeferral, isTrue, reason: '$run');
    expect(run.stoppedAt, at, reason: '$run');
    expect(run.detail, contains('stays put'));
    expect(
      verifyDance(edited),
      CannotCheckYet(CannotCheckReason.deferred, figure: at),
    );
  });

  test('an ordinary roll away is not marked and still trades: Dancing to '
      'the Stars (#14295) compiles', () async {
    // "(4) Partner roll away (W roll L, M side-step R)": the two trade
    // places, and the dance ends progressed only if they do.
    final payload = _record('dancing_to_the_stars');
    final rolls = _rollAways(
      bridgeCoreDance(await _imported(payload)).record['figures']!
          as List<Object?>,
    );
    expect(rolls, hasLength(1));
    expect(rolls.single.containsKey(core.rollAwayStaysPutMarker), isFalse);
    expect(rolls.single.containsKey('halfSashay'), isFalse);

    final run = (await runCallersBoxPayload(payload, label: '14295')).single;
    expect(run.outcome, DanceOutcome.compiled, reason: '$run');
  });
}
