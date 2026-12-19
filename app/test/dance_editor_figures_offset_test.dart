import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/display_defaults.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/widgets/section_header.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);

/// How far down the window the editor's Figures header sits, in logical px.
///
/// These are the figures quoted in `docs/design/ux.md` (the Setup panel
/// bullet). A layout change that moves them fails here, so the doc is updated
/// deliberately rather than drifting. The test environment lays text out in
/// the Ahem test font at a text scale of 1, so the numbers do not depend on
/// the platform's fonts, the locale, the time zone or the date.
Future<double> _figuresHeaderTop(
  WidgetTester tester,
  double width, {
  required bool existing,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
  // An English dance, with nothing entered yet on a new one.
  await repos.settings.set(kDefaultDanceFormKey, 'ecd');
  if (existing) {
    // ignore: unused_result
    await repos.choreographers.upsert(
      Choreographer(id: 'c1', name: 'Pat Shaw'),
    );
    await repos.dances.create(
      Dance(
        id: 'd1',
        title: 'Hole in the Wall',
        form: DanceForm.ecd,
        authorIds: const ['c1'],
        formation: const Formation(FormationShape.dupleMinor, improper: true),
        meter: '3/2',
        musicalKey: 'D minor',
        createdAt: _now,
        updatedAt: _now,
      ),
    );
  }
  final notifier = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(notifier.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => RepositoriesScope(
        repositories: repos,
        child: ActiveDialectScope(notifier: notifier, child: child!),
      ),
      home: DanceEditorScreen(
        key: UniqueKey(),
        danceId: existing ? 'd1' : null,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester.getTopLeft(find.widgetWithText(SectionHeader, 'Figures')).dy;
}

void main() {
  testWidgets('a new dance, 1000 px window (panel open)', (tester) async {
    expect(await _figuresHeaderTop(tester, 1000, existing: false), 716);
  });

  testWidgets('an existing dance, 1000 px window (panel folded)', (
    tester,
  ) async {
    expect(await _figuresHeaderTop(tester, 1000, existing: true), 246);
  });

  testWidgets('a new dance, 390 px phone', (tester) async {
    expect(await _figuresHeaderTop(tester, 390, existing: false), 270);
  });

  testWidgets('an existing dance, 390 px phone', (tester) async {
    expect(await _figuresHeaderTop(tester, 390, existing: true), 270);
  });
}
