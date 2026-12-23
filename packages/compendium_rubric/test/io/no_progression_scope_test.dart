// Guard tests for a record whose progression is `None`. The maintainer
// ruled on 2026-12-22 that such a dance is dropped, not checked ("just drop
// a dance that doesn't progress"), and that the harness leaves it out of
// its scope (docs/status.md, "What the scope leaves in"). The rest of what
// these tests pin is the agent's call (docs/implementation.md §15): the
// outcome of its own that is not a deferral, and where the check sits among
// the stops before a record is parsed. The maintainer chose on 2026-12-23
// that the app gives such a dance a sentence of its own; the reason of its
// own that lets the app do so is the agent's.
// The fixture is the Caller's Box record verbatim (permission `full`).
import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart' as core;
import 'package:compendium_core/testing.dart' as core_test;
import 'package:compendium_rubric/compendium_rubric.dart';
import 'package:test/test.dart';

/// Push Me, Pull You (Caller's Box #14292), whose `Progression` is `None`
/// and whose calling notes say "Doesn't progress."
String get _pushMePullYou => File(
  'test/io/callersbox/push_me_pull_you.json',
).readAsStringSync().replaceFirst('\uFEFF', '');

/// [payload] with [changes] laid over the record's own fields.
String _with(String payload, Map<String, Object?> changes) =>
    jsonEncode({...jsonDecode(payload) as Map<String, Object?>, ...changes});

/// [payload] with the line that opens its B1, "On right diagonal, right and
/// left through with partner", written on a slight diagonal instead.
String _onASlightDiagonal(String payload) {
  final record = jsonDecode(payload) as Map<String, Object?>;
  const line = '(8) On right diagonal, right and left through with partner';
  var replaced = 0;
  final phrases = [
    for (final phrase in record['phrases']! as List<Object?>)
      {
        ...phrase! as Map<String, Object?>,
        'figures': [
          for (final figure
              in (phrase as Map<String, Object?>)['figures']! as List<Object?>)
            if (figure == line && replaced++ == 0)
              '(8) On slight right diagonal, right and left through with '
                  'partner'
            else
              figure,
        ],
      },
  ];
  if (replaced != 1) throw StateError('the fixture has no such line');
  return jsonEncode({...record, 'phrases': phrases});
}

/// [dance] as the app stores one imported from the Caller's Box.
core.Dance _storedFromCallersBox(core.Dance dance) => dance.copyWith(
  provenance: core.Provenance(
    source: core.ProvenanceSource.callersbox,
    importedAt: DateTime.utc(2020),
  ),
);

Future<core.StructuredDraft> _draft(String payload) async {
  final adapter = core.CallersBoxAdapter();
  final discovered = await adapter.discover(
    core.ImportRequest(payload: payload),
  );
  return adapter.parse(await adapter.fetch(discovered.single));
}

void main() {
  test('a record that says its dance does not progress is dropped: out of '
      'scope, not attempted, not deferred', () async {
    final draft = await _draft(_pushMePullYou);
    // The premise: the import structured every figure and read the
    // progression as none, so nothing but the progression sets it apart.
    expect(draft.dance.progression, core.Progression.none);
    expect(
      core.ParseQuality.ofFigures(decodedFigures(draft.dance)!).customFigures,
      0,
    );

    final run = (await runCallersBoxPayload(
      _pushMePullYou,
      label: '14292',
    )).single;
    expect(run.outcome, DanceOutcome.noProgression, reason: '$run');
    expect(run.inScope, isFalse);
    expect(run.blockedByDeferral, isFalse);
    expect(run.attempted, isFalse);
    expect(run.detail, contains('does not progress'));

    final report = CorpusReport([run]);
    expect(report.inScope, 0);
    expect(report.deferred, 0);
    expect(report.attempted, 0);
    expect(report.count(DanceOutcome.noProgression), 1);
    expect(report.notProgressing, 1);
    expect(report.count(DanceOutcome.unsupported), 0);
  });

  test('the report counts the dances that do not progress, and nothing else '
      'that is out of scope', () {
    // One run of every kind that is out of scope, and two that are in it.
    DanceRun run(DanceOutcome outcome, {bool deferred = false}) => DanceRun(
      title: outcome.name,
      outcome: outcome,
      sourceId: null,
      label: 'x',
      blockedByDeferral: deferred,
    );
    final report = CorpusReport([
      run(DanceOutcome.noProgression),
      run(DanceOutcome.noProgression),
      run(DanceOutcome.empty),
      run(DanceOutcome.unstructured),
      run(DanceOutcome.adapterFailed),
      run(DanceOutcome.unsupported, deferred: true),
      run(DanceOutcome.figureRefused, deferred: true),
      run(DanceOutcome.unsupported),
      run(DanceOutcome.compiled),
    ]);
    expect(report.notProgressing, 2);
    expect(report.deferred, 2);
    expect(report.inScope, 2);
    expect(report.inScopeRate, 0.5);
    expect(report.total, 9);
  });

  test('the same figures with a progression are not dropped', () async {
    final run = (await runCallersBoxPayload(
      _with(_pushMePullYou, {'Progression': 'Single'}),
      label: '14292 as Single',
    )).single;
    // How the compiler then fares with this record is its own business, and
    // not asserted: only that the dance was not dropped.
    expect(run.outcome, isNot(DanceOutcome.noProgression), reason: '$run');
    expect(run.outcome, isNot(DanceOutcome.unstructured), reason: '$run');
    expect(run.outcome, isNot(DanceOutcome.empty), reason: '$run');
  });

  test('a progression this compiler does not read is still in scope', () async {
    // "Single. Swap sides" imports as `other`: unread, not dropped.
    final run = (await runCallersBoxPayload(
      _with(_pushMePullYou, {'Progression': 'Single. Swap sides'}),
      label: '14292 as other',
    )).single;
    expect(run.outcome, DanceOutcome.unsupported, reason: '$run');
    expect(run.detail, contains('unrecognized progression'));
    expect(run.inScope, isTrue);
  });

  test('a record with no figures, one left as free text, or a promenade the '
      'import could not place keeps its own category whatever its '
      'progression', () async {
    final withheld = (await runCallersBoxPayload(
      _with(_pushMePullYou, {'phrases': <Object?>[]}),
      label: '14292 without figures',
    )).single;
    expect(withheld.outcome, DanceOutcome.empty, reason: '$withheld');

    final record = jsonDecode(_pushMePullYou) as Map<String, Object?>;
    final phrases = [
      for (final phrase in record['phrases']! as List<Object?>)
        {...phrase! as Map<String, Object?>},
    ];
    phrases.first['figures'] = [
      '(8) Something nobody could structure, for sure',
      ...(phrases.first['figures']! as List<Object?>).skip(1),
    ];
    final freeText = (await runCallersBoxPayload(
      _with(_pushMePullYou, {'phrases': phrases}),
      label: '14292 with free text',
    )).single;
    expect(freeText.outcome, DanceOutcome.unstructured, reason: '$freeText');
    expect(freeText.detail, contains('stayed free text'));

    // The shape of Moon and Stars Circle (Caller's Box #4675): no free text,
    // but a promenade imported with no `where`.
    final draft = await _draft(_pushMePullYou);
    final figures = [...decodedFigures(draft.dance)!];
    figures[4] = core_test.testFigure(
      move: 'promenade',
      params: const {'who': 'partners'},
    );
    final unplaced = runCoreDance(
      core.StructuredDraft(
        dance: draft.dance.copyWith(figures: figures),
        raw: draft.raw,
      ),
    );
    expect(unplaced.outcome, DanceOutcome.unstructured, reason: '$unplaced');
    expect(unplaced.detail, contains('(promenade) imported with no where'));
  });

  test('a record that is also on a slight diagonal is still deferred there, '
      'in the harness and in the app', () async {
    // The slight-diagonal deferral stops a Caller's Box record before it is
    // parsed, so it stopped this one before its progression was ever read.
    // It still does: the dance stays a deferral, and the app still names the
    // figure.
    final payload = _onASlightDiagonal(_pushMePullYou);
    final dance = (await _draft(payload)).dance;
    expect(dance.progression, core.Progression.none);
    final slight = decodedFigures(
      dance,
    )!.indexWhere((figure) => figure.move == 'right_left_through');
    expect(slight, isNonNegative);

    final run = (await runCallersBoxPayload(payload, label: '14292')).single;
    expect(run.outcome, DanceOutcome.unsupported, reason: '$run');
    expect(run.blockedByDeferral, isTrue, reason: '$run');
    expect(run.detail, contains('a slight diagonal is deferred'));

    expect(
      verifyDance(_storedFromCallersBox(dance)),
      CannotCheckYet(CannotCheckReason.deferred, figure: slight),
    );
    // A dance that did not come from the Caller's Box has no such stop, and
    // reads as any other stored dance that says it does not progress.
    expect(
      verifyDance(dance),
      const CannotCheckYet(CannotCheckReason.noProgression),
    );
  });

  test('the failure report does not diagnose it as a failure', () async {
    expect(diagnosedOutcomes, isNot(contains(DanceOutcome.noProgression)));
    final (run, diagnosis) = (await diagnoseCallersBoxPayload(
      _pushMePullYou,
    )).single;
    expect(run.outcome, DanceOutcome.noProgression, reason: '$run');
    expect(diagnosis, isNull);
  });

  test('the app is told that a stored dance without a progression does not '
      'progress, with a reason of its own', () async {
    final dance = (await _draft(_pushMePullYou)).dance;
    for (final stored in [dance, _storedFromCallersBox(dance)]) {
      expect(runStoredDance(stored).outcome, DanceOutcome.noProgression);
      expect(
        verifyDance(stored),
        const CannotCheckYet(CannotCheckReason.noProgression),
      );
    }
  });
}
