// Links from a control to the setting behind it (#3128): the matrix's
// hidden-columns line, the dance page's Manage dialects…, and Recently
// deleted's Change how long. Sync now's action is in sync_now_action_test.dart.
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart' show testFigure;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/data/program_matrix_column_config_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/soft_delete_retention.dart';
import 'package:compendium_app/src/screens/combined_programs_screen.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/screens/recently_deleted_screen.dart';
import 'package:compendium_app/src/screens/settings/matrix_column_editor_screen.dart';
import 'package:compendium_app/src/screens/settings/settings_links.dart';
import 'package:compendium_app/src/screens/settings/settings_search.dart';
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/sync/sync_controller.dart';
import 'package:compendium_app/src/sync/sync_scope.dart';
import 'package:compendium_app/src/utils/perform_route_observer.dart';
import 'package:compendium_app/src/widgets/command_palette.dart'
    show performRouteName;
import 'package:compendium_app/src/widgets/program_matrix_table.dart';
import 'package:compendium_app/src/widgets/setting_link_line.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);
const _phone = Size(390, 700);
const _wide = Size(1400, 700);

Dance _dance(String id, String title, {DanceForm form = DanceForm.contra}) =>
    Dance(
      id: id,
      title: title,
      form: form,
      figures: [
        testFigure(move: 'balance', params: {'beats': 16}),
        testFigure(move: 'do_si_do', params: {'beats': 16}),
      ],
      createdAt: _now,
      updatedAt: _now,
    );

Program _program(String id, String title) => Program(
  id: id,
  title: title,
  createdAt: _now,
  updatedAt: _now,
  slots: [ProgramSlot(id: '$id-0', position: 0, danceId: 'jig')],
);

Future<CompendiumRepositories> _seed() async {
  final repos = openTestRepositories();
  await repos.dances.create(_dance('jig', 'Chorus Jig'));
  await repos.programs.create(_program('p1', 'Friday'));
  await repos.programs.create(_program('p2', 'Saturday'));
  return repos;
}

Future<void> _pump(
  WidgetTester tester,
  CompendiumRepositories repos,
  Widget home, {
  Size size = _phone,
  double textScale = 1,
  Locale locale = const Locale('en'),
  SyncController? sync,
  List<NavigatorObserver> observers = const [],
}) async {
  // The view, not the surface: the line's height follows the window's.
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  final columns = ValueNotifier(MatrixColumnConfig.empty);
  addTearDown(columns.dispose);
  final libraries = DialectLibraries(repos.settings);
  await libraries.load();
  addTearDown(libraries.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      navigatorObservers: observers,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) {
        final scoped = RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(
            notifier: dialect,
            child: DialectLibraryScope(
              libraries: libraries,
              child: ProgramMatrixColumnConfigScope(
                notifier: columns,
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: textScale,
                  maxScaleFactor: textScale,
                  child: child!,
                ),
              ),
            ),
          ),
        );
        return sync == null
            ? scoped
            : SyncScope(controller: sync, child: scoped);
      },
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

/// Presses Back until Settings is gone, and says how many it took.
Future<int> _backOutOfSettings(WidgetTester tester) async {
  var backs = 0;
  while (find
      .byType(SettingsScreen, skipOffstage: false)
      .evaluate()
      .isNotEmpty) {
    expect(++backs, lessThan(4), reason: 'Settings never closed');
    await tester.pageBack();
    await tester.pumpAndSettle();
  }
  return backs;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('every link names exactly one Settings row', () {
    for (final link in SettingsLink.values) {
      expect(
        settingsSearchIndex.where((entry) => entry.id == link.entryId),
        hasLength(1),
        reason: link.name,
      );
    }
  });

  group('hidden matrix columns', () {
    Widget editor() => ProgramEditorScreen(programId: 'p1', onSaved: (_) {});
    final line = _key('matrix-hidden-columns-line');

    Future<void> openMatrix(WidgetTester tester) async {
      await tester.tap(_key('program-matrix-tab'));
      await tester.pumpAndSettle();
    }

    testWidgets('the line counts what is hidden and shows only then', (
      tester,
    ) async {
      await _pump(tester, await _seed(), editor(), size: _wide);
      await openMatrix(tester);
      expect(line, findsNothing);

      await tester.tap(find.byTooltip('Hide balance column'));
      await tester.pumpAndSettle();
      expect(find.text('1 column hidden in this view only.'), findsOneWidget);

      await tester.tap(
        find.byTooltip(RegExp('^Hide (?!balance).* column')).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('2 columns hidden in this view only.'), findsOneWidget);

      await tester.tap(_key('program-matrix-reset-hidden-columns'));
      await tester.pumpAndSettle();
      expect(line, findsNothing);
    });

    testWidgets('its button opens the columns editor, and one Back returns to '
        'the matrix with the column still hidden', (tester) async {
      await _pump(tester, await _seed(), editor(), size: _wide);
      await openMatrix(tester);
      await tester.tap(find.byTooltip('Hide balance column'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Change columns for all programs'));
      await tester.pumpAndSettle();
      expect(find.byType(MatrixColumnEditorScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(MatrixColumnEditorScreen), findsNothing);
      expect(line.hitTestable(), findsOneWidget);
      expect(find.byTooltip('Hide balance column'), findsNothing);
    });

    testWidgets('Combined view has it too', (tester) async {
      await _pump(
        tester,
        await _seed(),
        const CombinedProgramsScreen(programIds: {'p1', 'p2'}),
        size: _wide,
      );
      expect(line, findsNothing);
      await tester.tap(find.byTooltip('Hide balance column'));
      await tester.pumpAndSettle();
      expect(line, findsOneWidget);
      await tester.tap(_key('matrix-change-columns'));
      await tester.pumpAndSettle();
      expect(find.byType(MatrixColumnEditorScreen), findsOneWidget);
    });
  });

  group('Manage dialects…', () {
    for (final size in [_phone, _wide]) {
      testWidgets("opens the dance type's own dialects (${size.width} dp)", (
        tester,
      ) async {
        final repos = await _seed();
        await repos.dances.create(
          _dance('ecd', 'Childgrove', form: DanceForm.ecd),
        );
        await _pump(
          tester,
          repos,
          const DanceDetailScreen(danceId: 'ecd'),
          size: size,
        );
        await tester.tap(_key('dance-actions-overflow'));
        await tester.pumpAndSettle();
        expect(
          find.text('Dialect for every English (ECD) dance'),
          findsOneWidget,
        );
        await tester.tap(_key('manage-dialects'));
        await tester.pumpAndSettle();

        expect(
          find.byType(SettingsScreen, skipOffstage: false),
          findsOneWidget,
        );
        expect(_key('dialect-library-ecd'), findsOneWidget);
        expect(_key('dialect-library-contra'), findsNothing);

        expect(await _backOutOfSettings(tester), size == _phone ? 2 : 1);
        expect(find.byType(DanceDetailScreen), findsOneWidget);
      });
    }

    testWidgets('the heading is a header to a screen reader, not a disabled '
        'item', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        await _seed(),
        const DanceDetailScreen(danceId: 'jig'),
      );
      await tester.tap(_key('dance-actions-overflow'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text('Dialect for every Contra dance')),
        matchesSemantics(
          label: 'Dialect for every Contra dance',
          isHeader: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('is left out over a performance', (tester) async {
      await _pump(
        tester,
        await _seed(),
        const Scaffold(),
        observers: [PerformRouteObserver()],
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: performRouteName),
          builder: (_) => const DanceDetailScreen(danceId: 'jig'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(_key('dance-actions-overflow'));
      await tester.pumpAndSettle();
      expect(_key('dialect-menu-heading'), findsOneWidget);
      expect(_key('manage-dialects'), findsNothing);
    });
  });

  group('Recently deleted', () {
    Future<CompendiumRepositories> seedDeleted() async {
      final repos = await _seed();
      await repos.dances.softDelete('jig', at: _now);
      return repos;
    }

    for (final size in [_phone, _wide]) {
      testWidgets('Change how long opens the setting, and the line follows '
          'what was chosen (${size.width} dp)', (tester) async {
        final repos = await seedDeleted();
        await _pump(tester, repos, RecentlyDeletedScreen.dances(), size: size);
        expect(find.text('Kept for 30 days'), findsOneWidget);

        await tester.tap(find.text('Change how long'));
        await tester.pumpAndSettle();
        expect(
          find.text('Keep recently deleted items for').hitTestable(),
          findsOneWidget,
        );
        await repos.settings.set(kSoftDeleteRetentionKey, 90);

        expect(await _backOutOfSettings(tester), size == _phone ? 2 : 1);
        expect(find.text('Kept for 90 days'), findsOneWidget);
      });
    }

    testWidgets('programs have the line, and Never says so', (tester) async {
      final repos = await _seed();
      await repos.programs.softDelete('p1', at: _now);
      await repos.settings.set(
        kSoftDeleteRetentionKey,
        kSoftDeleteRetentionNever,
      );
      await _pump(tester, repos, RecentlyDeletedScreen.programs());
      expect(find.text('Kept until you remove them'), findsOneWidget);
      expect(_key('recently-deleted-change-retention'), findsOneWidget);
    });

    testWidgets('it says "on all your devices" only while Device Sync is '
        'connected', (tester) async {
      final repos = await seedDeleted();
      await repos.settings.set('sync_id', 'alpha-bravo-charlie-delta');
      final sync = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => null,
        reconfigure: ({bool startPass = true}) async {},
      );
      addTearDown(sync.dispose);
      await sync.load();
      await _pump(tester, repos, RecentlyDeletedScreen.dances(), sync: sync);
      expect(find.text('Kept for 30 days'), findsOneWidget);

      await sync.setEnabled(true);
      await tester.pumpAndSettle();
      expect(find.text('Kept for 30 days on all your devices'), findsOneWidget);
    });
  });

  // The matrix keeps most of its room under the line at the largest text,
  // upright and on its side; German and Dutch are the longest. The compact
  // matrix has no hide icons: a narrow phone meets the line when a column was
  // hidden before the window narrowed or turned.
  for (final (name, home) in [
    (
      'the builder',
      () => ProgramEditorScreen(programId: 'p1', onSaved: (_) {}) as Widget,
    ),
    (
      'Combined view',
      () => const CombinedProgramsScreen(programIds: {'p1', 'p2'}),
    ),
  ]) {
    for (final locale in ['en', 'de', 'nl']) {
      for (final size in const [Size(360, 740), Size(740, 360)]) {
        testWidgets('$name keeps the matrix its room in $locale at 3.12x, '
            '${size.width}x${size.height}', (tester) async {
          await loadBundledFonts(tester);
          await _pump(
            tester,
            await _seed(),
            home(),
            size: const Size(1400, 1000),
            textScale: 3.12,
            locale: Locale(locale),
          );
          final tab = _key('program-matrix-tab');
          if (tab.evaluate().isNotEmpty) await tester.tap(tab);
          await tester.pumpAndSettle();
          final table = find.byType(ProgramMatrixTable);
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          // The builder's own bar overflows here already; the line must add
          // nothing to that.
          final already = '${tester.takeException()}';
          final before = tester.getSize(table).height;
          tester.view.physicalSize = const Size(1400, 1000);
          await tester.pumpAndSettle();

          await tester.tap(
            find.descendant(
              of: table,
              matching: find.byWidgetPredicate(
                (w) => w is IconButton && (w.tooltip ?? '').contains('balance'),
              ),
            ),
          );
          await tester.pumpAndSettle();
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect('${tester.takeException()}', already);
          expect(_key('matrix-hidden-columns-line'), findsOneWidget);
          expect(
            tester.getSize(table).height,
            greaterThanOrEqualTo(before * 0.59),
          );
        });
      }
    }
  }

  for (final size in const [Size(360, 740), Size(740, 360)]) {
    // English only: the page's own rows don't fit every language here yet.
    testWidgets('Recently deleted fits at 3.12x, '
        '${size.width}x${size.height}', (tester) async {
      await loadBundledFonts(tester);
      final repos = await _seed();
      await repos.dances.softDelete('jig', at: _now);
      await _pump(
        tester,
        repos,
        RecentlyDeletedScreen.dances(),
        size: size,
        textScale: 3.12,
      );
      expect(find.byType(SettingLinkLine), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
