import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/program_summary_screen.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);
const _empty = 'No figures, notes or walkthrough';
const _unreadable = "These figures can't be read.";

Dance _dance(
  String id, {
  List<Figure>? figures,
  String notes = '',
  String walkthrough = '',
  FigureSource? source,
}) => Dance(
  id: id,
  title: 'Dance $id',
  figures: figures ?? const [],
  figuresSource: source,
  callingNotes: notes,
  walkthrough: walkthrough,
  status: DanceStatus.active,
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pump(
  WidgetTester tester,
  List<Dance> dances, {
  Set<String> deleted = const {},
  Set<String> synced = const {},
  double textScale = 1,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
  for (final d in dances) {
    if (synced.contains(d.id)) {
      await repos.dances.writeFromSync(d);
    } else {
      await repos.dances.create(d);
    }
  }
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Barn Dance',
      status: ProgramStatus.draft,
      slots: [
        for (var i = 0; i < dances.length; i++)
          ProgramSlot(
            id: 's${dances[i].id}',
            position: i,
            danceId: dances[i].id,
          ),
      ],
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  for (final id in deleted) {
    await repos.dances.softDelete(id, at: _now);
  }
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: dialect, child: child!),
        ),
      ),
      home: const ProgramSummaryScreen(programId: 'p1'),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _flagIn(String danceId, String text) => find.descendant(
  of: find.byKey(ValueKey('summary-slot-s$danceId')),
  matching: find.text(text),
);

void main() {
  final custom = [
    Figure(move: 'custom', params: {'text': 'Usable figure'}),
  ];

  testWidgets('flags only a dance with nothing to call from', (tester) async {
    await _pump(tester, [
      _dance('empty'),
      _dance('blank', notes: ' \n', walkthrough: '  '),
      _dance('notes', notes: 'Teach by ear'),
      _dance('walk', walkthrough: 'Slow circle'),
      _dance('figs', figures: custom),
    ]);
    expect(_flagIn('empty', _empty), findsOneWidget);
    expect(_flagIn('blank', _empty), findsOneWidget);
    expect(_flagIn('notes', _empty), findsNothing);
    expect(_flagIn('walk', _empty), findsNothing);
    expect(_flagIn('figs', _empty), findsNothing);
    expect(find.text(_unreadable), findsNothing);
  });

  testWidgets('unreadable figures are flagged in the error colour', (
    tester,
  ) async {
    await _pump(
      tester,
      [_dance('bad', source: const UnreadableFigures('[{'), notes: 'Cue')],
      synced: {'bad'},
    );
    expect(_flagIn('bad', _unreadable), findsOneWidget);
    expect(_flagIn('bad', _empty), findsNothing);
    final context = tester.element(_flagIn('bad', _unreadable));
    expect(
      tester.widget<Text>(_flagIn('bad', _unreadable)).style!.color,
      Theme.of(context).colorScheme.error,
    );
  });

  testWidgets('a deleted empty dance shows no flag', (tester) async {
    await _pump(tester, [_dance('gone')], deleted: {'gone'});
    expect(find.text(_empty), findsNothing);
  });

  testWidgets('the row semantics include the flag text', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, [_dance('empty')]);
    expect(find.bySemanticsLabel(RegExp(_empty)), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('2x text: the flag is still reachable', (tester) async {
    await _pump(tester, [_dance('empty')], textScale: 2);
    expect(_flagIn('empty', _empty), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
