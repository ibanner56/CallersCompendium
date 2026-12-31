// A sync conflict on a line the user explained (ADR-015): both versions'
// figures are shown in words, since the line alone can be the same on both.
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/screens/sync_conflict_details.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

const _key = '${wordingLessonKeyPrefix}one';

Map<String, Object?> _lesson({
  String text = 'role2s half hey right',
  Map<String, Object?> hey = const {'pass1': 'role1s', 'shoulder': 'left'},
  DanceForm form = DanceForm.contra,
  bool exactOnly = false,
}) => {
  'value': TaughtLesson(
    lesson: WordingLesson(
      id: 'one',
      text: text,
      figures: [testFigure(move: 'hey', params: hey)],
      exactOnly: exactOnly,
    ),
    form: form,
    taughtAt: DateTime.utc(2026, 12, 30),
  ).toJson(),
};

Future<void> _pump(
  WidgetTester tester,
  Map<String, Object?> local,
  Map<String, Object?> theirs,
) async {
  final at = DateTime.utc(2026, 12, 30);
  await tester.binding.setSurfaceSize(const Size(800, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final group = SyncConflictGroup(
    kind: SyncRecordKind.setting,
    recordId: _key,
    localBody: local,
    candidates: syncConflictGroupFor(
      SyncConflictReconsideration(
        kind: SyncRecordKind.setting,
        recordId: _key,
        before: null,
        offered: [
          SyncRecordBlob(
            kind: SyncRecordKind.setting,
            id: _key,
            updatedAt: at,
            deletedAt: null,
            existenceAt: at,
            body: theirs,
          ),
        ],
        writtenWireHash: 'written',
        writtenAt: at,
      ),
    ).candidates,
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: ActiveDialectScope(
        notifier: ValueNotifier(Dialect.larksRobins),
        child: Scaffold(
          body: SingleChildScrollView(
            child: SyncConflictComparison(
              group: group,
              lookups: const SyncConflictLookups(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says which figures each version means', (tester) async {
    await _pump(
      tester,
      _lesson(),
      _lesson(hey: const {'pass1': 'role2s', 'shoulder': 'right'}),
    );
    expect(find.textContaining('larks'), findsOneWidget);
    expect(find.textContaining('robins'), findsOneWidget);
    // It is of no dance, so its figure is in no phrase.
    expect(find.textContaining('A1'), findsNothing);
    expect(find.text('Figure text'), findsNothing);
  });

  testWidgets('says what was typed, in the user\'s words', (tester) async {
    await _pump(
      tester,
      _lesson(),
      _lesson(text: 'role2s hey right', exactOnly: true),
    );
    expect(find.text('Figure text'), findsOneWidget);
    expect(find.textContaining('robins half hey right'), findsOneWidget);
    expect(find.textContaining('robins hey right'), findsOneWidget);
    expect(find.text('Match this exact line only'), findsOneWidget);
    expect(find.textContaining('On'), findsWidgets);
    expect(find.text('Figures'), findsNothing);
  });

  testWidgets('says that nothing shown differs', (tester) async {
    await _pump(tester, _lesson(), _lesson(form: DanceForm.square));
    expect(find.text('Match this exact line only'), findsNothing);
    expect(find.textContaining('hey'), findsNothing);
    expect(
      find.text(
        'These versions differ only in details this view doesn\'t show.',
      ),
      findsOneWidget,
    );
  });
}
