import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/sync_writer_lifecycle_scope.dart';
import 'package:compendium_app/src/data/chosen_import_file.dart';
import 'package:compendium_app/src/data/backup_io.dart';
import 'package:compendium_app/src/data/backup_reminder.dart';
import 'package:compendium_app/src/data/backup_document.dart'
    show
        BackupDocument,
        defaultBackupCodecRunner,
        encodeBackup,
        runBackupCodecInline,
        runBackupCodecOnIsolate;
import 'package:compendium_app/src/data/backup_service.dart';
import 'package:compendium_app/src/data/custom_themes_controller.dart';
import 'package:compendium_app/src/data/custom_themes_scope.dart';
import 'package:compendium_app/src/data/date_format_scope.dart';
import 'package:compendium_app/src/data/regional_formats.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/soft_delete_retention.dart'
    show kSoftDeleteRetentionDefaultDays, kSoftDeleteRetentionKey;
import 'package:compendium_app/src/export/csv_export.dart';
import 'package:compendium_app/src/export/share_file.dart' show JsonSaveResult;
import 'package:compendium_app/src/screens/settings_screen.dart';
import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_app/src/sync/sync_http_client.dart';
import 'package:compendium_app/src/sync/sync_controller.dart';
import 'package:compendium_app/src/sync/sync_network.dart';
import 'package:compendium_app/src/sync/sync_scope.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/widgets/text_action_tile.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:share_plus/share_plus.dart' show ShareResult, ShareResultStatus;

import 'export/rfc4180_test_reader.dart';
import 'support/finders.dart';
import 'support/saved_searches.dart';
import 'support/test_repositories.dart';
import 'support/l10n_harness.dart';
import 'support/noop_sync_transport.dart';
import 'support/pump_until.dart';
import 'support/screen_size.dart';
import 'support/text_scale.dart';
import 'support/real_fonts.dart';

/// Parks the write after the first [passes] inserts until released, so a
/// restore can be frozen mid-`_load` (an in-memory DB otherwise finishes in one
/// microtask and the progress frame would never render).
class _InsertGate extends drift.QueryInterceptor {
  Completer<void>? _gate;
  int _passes = 0;

  void arm(Completer<void> gate, {required int passes}) {
    _gate = gate;
    _passes = passes;
  }

  Future<void> _maybeBlock() async {
    final gate = _gate;
    if (gate == null || gate.isCompleted) return;
    if (_passes > 0) {
      _passes--;
      return;
    }
    _gate = null;
    await gate.future;
  }

  @override
  Future<int> runInsert(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _maybeBlock();
    return executor.runInsert(statement, args);
  }
}

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

/// Pumps the General settings section backed by [repos], with the backup
/// save/pick seams and (optionally) an onRestored spy wired in.
Future<void> _pumpGeneral(
  WidgetTester tester,
  CompendiumRepositories repos, {
  BackupSaver? saver,
  BackupPicker? picker,
  Future<void> Function()? onRestored,
  Future<void> Function()? beforeRestore,
  Future<void> Function()? afterRestore,
  Size surface = const Size(1200, 2200),
  double textScale = 1,
  DateFormatSetting dateFormat = DateFormatSetting.system,
  SyncController? sync,
  CsvExportDelivery csvExportDelivery = const CsvExportDelivery(),
  ThemeData? theme,
}) async {
  await setScreenSize(tester, surface);
  final dateFormatNotifier = ValueNotifier<DateFormatSetting>(dateFormat);
  addTearDown(dateFormatNotifier.dispose);

  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  final themeSelection = ValueNotifier<AppThemeSelection>(
    AppThemeSelection.system,
  );
  final customThemes = CustomThemesController(repos.settings);
  await customThemes.load();
  addTearDown(dialect.dispose);
  addTearDown(themeSelection.dispose);
  addTearDown(customThemes.dispose);

  // The scopes sit above the Navigator (as in the real app) so a narrow
  // surface, where a section opens as a pushed route, still reaches them.
  Widget wrap(Widget inner) {
    Widget tree = RepositoriesScope(
      repositories: repos,
      child: AppThemeScope(
        notifier: themeSelection,
        child: CustomThemesScope(
          controller: customThemes,
          child: ActiveDialectScope(
            notifier: dialect,
            child: DateFormatScope(notifier: dateFormatNotifier, child: inner),
          ),
        ),
      ),
    );
    if (onRestored != null || beforeRestore != null || afterRestore != null) {
      tree = SyncWriterLifecycleScope(
        onRestored: onRestored ?? () async {},
        runWrite: <T>(operation) async {
          try {
            await beforeRestore?.call();
            return await operation();
          } finally {
            await afterRestore?.call();
          }
        },
        child: tree,
      );
    }
    if (sync != null) tree = SyncScope(controller: sync, child: tree);
    return tree;
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) =>
          wrap(textScaleBuilder(textScale)?.call(context, child) ?? child!),
      home: SettingsScreen(
        backupSaver: saver,
        backupPicker: picker,
        csvExportDelivery: csvExportDelivery,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('settings-nav-general')));
  await tester.pumpAndSettle();
}

class _TempPathProvider extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  _TempPathProvider(this.temp);

  final String temp;

  @override
  Future<String?> getTemporaryPath() async => temp;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  TestWidgetsFlutterBinding.ensureInitialized();
  // testWidgets' fake async never delivers a worker isolate's reply, so the
  // service's codec runs inline here (production runs it on an isolate).
  setUp(() => defaultBackupCodecRunner = runBackupCodecInline);
  tearDown(() => defaultBackupCodecRunner = runBackupCodecOnIsolate);

  testWidgets(
    'export uses the save seam, wraps a checksum container, and stamps the '
    'last-backup time',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance('d1', 'A Dance'));

      String? capturedJson;
      String? capturedName;
      await _pumpGeneral(
        tester,
        repos,
        saver: (json, name) async {
          capturedJson = json;
          capturedName = name;
          return true;
        },
      );

      final button = find.byKey(const ValueKey('backup-export-button'));
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();

      // The delivered bytes are the integrity container (issue #536): a
      // SHA-256 checksum wrapping the document payload, saved as `.json`.
      expect(capturedJson, isNotNull);
      final envelope = jsonDecode(capturedJson!) as Map<String, Object?>;
      expect(envelope['backupContainer'], 1);
      final checksum = envelope['checksum'] as Map<String, Object?>;
      expect(checksum['algorithm'], 'sha256');
      expect(checksum['value'] as String, isNotEmpty);
      expect(envelope['payload'], isA<String>());
      expect(capturedName, endsWith('.json'));
      // A last-backup timestamp is now persisted.
      expect(
        lastBackupAtFromStored(await repos.settings.get(kLastBackupAtKey)),
        isNotNull,
      );
      expect(find.text('Backup exported.'), findsOneWidget);
    },
  );

  testWidgets('Last backup reads in the Regional date format', (tester) async {
    final repos = openTestRepositories();
    final at = DateTime.utc(2026, 7, 15, 12);
    await repos.settings.set(kLastBackupAtKey, at.toIso8601String());
    await _pumpGeneral(
      tester,
      repos,
      dateFormat: const DateFormatSetting(DateFormatPref.dmy),
    );
    final lastBackup = find.text(
      AppLocalizationsEn().backupLastBackupDate(
        DateFormat('dd/MM/yyyy').format(at.toLocal()),
      ),
    );
    await tester.scrollUntilVisible(
      lastBackup,
      200,
      scrollable: verticalScrollable(),
    );
    expect(lastBackup, findsOneWidget);
  });

  testWidgets(
    'dismissing the phone share sheet shows no success and stamps nothing',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance('d1', 'A Dance'));
      final temp = Directory.systemTemp.createTempSync('backup_dismissed');
      final originalPaths = PathProviderPlatform.instance;
      final originalShare = shareFilesViaSheet;
      final originalDesktop = isDesktopPlatform;
      PathProviderPlatform.instance = _TempPathProvider(temp.path);
      var shared = 0;
      shareFilesViaSheet = (_) async {
        shared++;
        return ShareResult('', ShareResultStatus.dismissed);
      };
      isDesktopPlatform = () => false;
      addTearDown(() {
        PathProviderPlatform.instance = originalPaths;
        shareFilesViaSheet = originalShare;
        isDesktopPlatform = originalDesktop;
        temp.deleteSync(recursive: true);
      });

      await _pumpGeneral(tester, repos, saver: saveBackupToFile);
      await tester.tap(find.byKey(const ValueKey('backup-export-button')));
      // The real saver does temp-file I/O, which fake async can't advance.
      // The share sheet is its last step; what follows a dismissal runs on
      // fake time, so settling finishes it.
      await pumpUntil(
        tester,
        () => shared == 1,
        description: 'the share sheet to be offered',
      );
      await tester.pumpAndSettle();

      expect(find.text('Backup exported.'), findsNothing);
      expect(
        find.text(
          "Couldn't export a backup. Your data is unchanged. Try again.",
        ),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('export-progress')), findsNothing);
      expect(await repos.settings.get(kLastBackupAtKey), isNull);
    },
  );

  testWidgets(
    'cancelling the save/share dialog is a no-op (no snackbar, no stamp)',
    (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance('d1', 'A Dance'));

      var saverCalled = false;
      await _pumpGeneral(
        tester,
        repos,
        saver: (json, name) async {
          saverCalled = true;
          return false;
        },
      );

      final button = find.byKey(const ValueKey('backup-export-button'));
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(saverCalled, isTrue);
      expect(find.text('Backup exported.'), findsNothing);
      expect(
        find.text(
          "Couldn't export a backup. Your data is unchanged. Try again.",
        ),
        findsNothing,
      );
      expect(await repos.settings.get(kLastBackupAtKey), isNull);
    },
  );

  testWidgets('a restore that deletes event rules whose saved search it '
      'removed says how many', (tester) async {
    final source = openTestRepositories();
    await source.dances.create(_dance('d1', 'Restored Dance'));
    final backupJson = await BackupService(source).exportToJson();

    final repos = openTestRepositories();
    await storeSavedSearches(repos.settings, ['search-1']);
    for (final nickname in ['First', 'Second']) {
      await repos.eventRules.create(
        savedSearchId: 'search-1',
        quantifier: EventRuleQuantifier.none,
        scope: EventRuleScope.wholeProgram,
        nickname: nickname,
      );
    }
    await _pumpGeneral(tester, repos);
    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('restore-paste-field')),
      backupJson,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pumpAndSettle();

    expect(await repos.eventRules.listAll(), isEmpty);
    expect(
      find.text(
        'Backup restored. 2 event rules were deleted, because the backup '
        "doesn't have their saved searches.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('restore via pasted container replaces content and refreshes', (
    tester,
  ) async {
    // Build a backup representing a "d1" dataset from a separate source.
    final source = openTestRepositories();
    await source.dances.create(_dance('d1', 'Restored Dance'));
    final backupJson = await BackupService(source).exportToJson();

    // The live repos starts with different, stale data.
    final repos = openTestRepositories();
    await repos.dances.create(_dance('stale', 'Old Dance'));
    await repos.settings.set(kSoftDeleteRetentionKey, 90);

    var refreshed = false;
    await _pumpGeneral(tester, repos, onRestored: () async => refreshed = true);
    expect(
      tester
          .widget<AppDropdownField<int>>(
            find.byKey(const ValueKey('general-soft-delete-retention')),
          )
          .initialValue,
      90,
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('restore-backup-dialog')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('restore-paste-field')),
      backupJson,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pumpAndSettle();

    final dances = await repos.dances.listAll();
    expect(dances.map((d) => d.id), ['d1']);
    expect(refreshed, isTrue, reason: 'onRestored should refresh the live app');
    expect(await repos.settings.get(kSoftDeleteRetentionKey), isNull);
    expect(
      tester
          .widget<AppDropdownField<int>>(
            find.byKey(const ValueKey('general-soft-delete-retention')),
          )
          .initialValue,
      kSoftDeleteRetentionDefaultDays,
    );
    expect(find.text('Backup restored.'), findsOneWidget);
  });

  testWidgets(
    'restore waits for the active sync pass before replacing content',
    (tester) async {
      final source = openTestRepositories();
      await source.dances.create(_dance('restored', 'Restored Dance'));
      final backupJson = await BackupService(source).exportToJson();

      final repos = openTestRepositories();
      await repos.dances.create(_dance('live', 'Live Dance'));

      final passGate = Completer<void>();
      final passStarted = Completer<void>();
      final lifecycle = <String>[];
      final coordinator = SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device-a',
        store: CompendiumSyncCoordinatorStore(repos),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({SyncStoreResult? initialStore}) async {
          if (!passStarted.isCompleted) passStarted.complete();
          await passGate.future;
          final oldPass = _dance('old-pass', 'Old Pass Dance');
          await repos.dances.create(oldPass);
          await repos.syncLocal.replaceBaseline(
            epoch: 'old-pass-epoch',
            entries: [
              SyncBaselineEntry(
                kind: SyncRecordKind.dance,
                recordId: oldPass.id,
                wireHash: 'old-pass-wire-hash',
              ),
            ],
          );
          return const SyncPassResult(SyncPassStatus.completed);
        },
      );
      addTearDown(coordinator.dispose);

      final inFlight = coordinator.syncNow();
      await passStarted.future;

      var refreshed = false;
      await _pumpGeneral(
        tester,
        repos,
        onRestored: () async {
          lifecycle.add('refresh');
          refreshed = true;
        },
        beforeRestore: () async {
          lifecycle.add('before');
          await coordinator.dispose();
          lifecycle.add('pass-complete');
        },
        afterRestore: () async {
          expect(
            await repos.dances.getById('restored'),
            isNotNull,
            reason: 'the restore must commit before the post-hook runs',
          );
          lifecycle.add('after');
        },
      );

      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        backupJson,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-confirm')));
      await tester.pump();

      // The pre-hook is waiting in coordinator.dispose(), so the restore
      // transaction must not have started while the active pass is gated.
      expect(lifecycle, ['before']);
      expect(await repos.dances.getById('live'), isNotNull);
      expect(await repos.dances.getById('restored'), isNull);
      expect(await repos.dances.getById('old-pass'), isNull);

      passGate.complete();
      expect((await inFlight).status, SyncPassStatus.completed);
      await tester.pumpAndSettle();

      expect(lifecycle, ['before', 'pass-complete', 'after', 'refresh']);
      expect(refreshed, isTrue);
      expect(await repos.dances.getById('live'), isNull);
      expect(await repos.dances.getById('old-pass'), isNull);
      expect(await repos.dances.getById('restored'), isNotNull);
      expect(await repos.syncLocal.snapshotBaseline(), isEmpty);
    },
  );

  testWidgets(
    'a second restore activation cannot overlap a restore waiting for sync',
    (tester) async {
      final source = openTestRepositories();
      await source.dances.create(_dance('restored', 'Restored Dance'));
      final backupJson = await BackupService(source).exportToJson();
      final repos = openTestRepositories();
      final preHookGate = Completer<void>();
      var beforeCalls = 0;

      await _pumpGeneral(
        tester,
        repos,
        picker: () async => backupJson,
        beforeRestore: () async {
          beforeCalls++;
          await preHookGate.future;
        },
      );

      final button = find.byKey(const ValueKey('backup-restore-button'));
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('restore-confirm')));
      // pump, not pumpAndSettle: the restore progress dialog is already up
      // while the pre-hook waits, and its indeterminate bar never settles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(beforeCalls, 1);

      // The first restore is blocked in its pre-hook. A second tap must not
      // open another dialog or invoke the lifecycle a second time.
      await tester.tap(button);
      await tester.pump();
      expect(find.byKey(const ValueKey('restore-backup-dialog')), findsNothing);
      expect(beforeCalls, 1);

      preHookGate.complete();
      await tester.pumpAndSettle();
      expect(beforeCalls, 1);
      expect((await repos.dances.listAll()).map((dance) => dance.id), [
        'restored',
      ]);
    },
  );

  testWidgets(
    'a tampered container fails the integrity check and leaves data untouched '
    '(#536)',
    (tester) async {
      final source = openTestRepositories();
      await source.dances.create(_dance('d1', 'Restored Dance'));
      final backupJson = await BackupService(source).exportToJson();

      // Alter the payload without recomputing the checksum: exactly the
      // corruption/tamper the SHA-256 guard exists to catch.
      final envelope = jsonDecode(backupJson) as Map<String, Object?>;
      envelope['payload'] = (envelope['payload'] as String).replaceFirst(
        'Restored Dance',
        'Tampered Dance',
      );
      final tampered = jsonEncode(envelope);

      final repos = openTestRepositories();
      await repos.dances.create(_dance('stale', 'Old Dance'));

      var refreshed = false;
      final lifecycle = <String>[];
      await _pumpGeneral(
        tester,
        repos,
        onRestored: () async => refreshed = true,
        beforeRestore: () async => lifecycle.add('before'),
        afterRestore: () async => lifecycle.add('after'),
      );

      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        tampered,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-confirm')));
      await tester.pumpAndSettle();

      // Refused with the integrity message; live data intact; no refresh.
      expect(find.textContaining('safety check'), findsOneWidget);
      expect(find.text('Backup restored.'), findsNothing);
      expect(refreshed, isFalse);
      expect(lifecycle, ['before', 'after']);
      final dances = await repos.dances.listAll();
      expect(dances.map((d) => d.id), ['stale']);
    },
  );

  testWidgets(
    'a legacy bare-document backup (no container) still restores (#536 '
    'back-compat)',
    (tester) async {
      // The container's payload is exactly the pre-#536 bare document JSON;
      // restoring that directly proves old plain `.json` backups still work.
      final source = openTestRepositories();
      await source.dances.create(_dance('d1', 'Restored Dance'));
      final container = await BackupService(source).exportToJson();
      final bareJson =
          (jsonDecode(container) as Map<String, Object?>)['payload'] as String;

      final repos = openTestRepositories();
      await repos.dances.create(_dance('stale', 'Old Dance'));

      await _pumpGeneral(tester, repos, onRestored: () async {});

      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        bareJson,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-confirm')));
      await tester.pumpAndSettle();

      final dances = await repos.dances.listAll();
      expect(dances.map((d) => d.id), ['d1']);
      expect(find.text('Backup restored.'), findsOneWidget);
    },
  );

  testWidgets('restoring an incomplete backup is refused with a clear message '
      'and leaves live data untouched (#430)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('stale', 'Old Dance'));

    var refreshed = false;
    final lifecycle = <String>[];
    await _pumpGeneral(
      tester,
      repos,
      onRestored: () async => refreshed = true,
      beforeRestore: () async => lifecycle.add('before'),
      afterRestore: () async => lifecycle.add('after'),
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();

    // A structurally-valid bare backup whose only dance carries an enum value
    // this build can't read: it decodes to an empty (incomplete) core. A
    // replace must be refused rather than reported as a clean "Backup restored."
    // and must not wipe live data. (Bare document exercises the back-compat
    // path; no container/checksum is required for legacy files.)
    const incompleteJson =
        '{"backupVersion":1,"createdAt":"2026-07-15T00:00:00.000Z",'
        '"core":{"dances":[{"id":"newer","title":"Newer",'
        '"status":"from_the_future",'
        '"createdAt":"2026-01-01T00:00:00.000Z",'
        '"updatedAt":"2026-01-01T00:00:00.000Z"}]},"app":{}}';
    await tester.enterText(
      find.byKey(const ValueKey('restore-paste-field')),
      incompleteJson,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pumpAndSettle();

    // Refused, not a clean success; live data intact; no refresh triggered.
    expect(find.text('Backup restored.'), findsNothing);
    expect(find.textContaining("can't read"), findsOneWidget);
    expect(refreshed, isFalse);
    expect(lifecycle, ['before', 'after']);
    final dances = await repos.dances.listAll();
    expect(dances.map((d) => d.id), ['stale']);
  });

  for (final (label, json, expected) in [
    (
      'a newer-schema backup',
      '{"backupVersion":999,"createdAt":"2026-07-15T00:00:00.000Z",'
          '"core":{},"app":{}}',
      "can't read",
    ),
    (
      'a backup with no app section',
      '{"backupVersion":1,"createdAt":"2026-07-15T00:00:00.000Z","core":{}}',
      "doesn't include your app settings",
    ),
  ]) {
    testWidgets('restoring $label is refused with its own message and leaves '
        'live data untouched', (tester) async {
      final repos = openTestRepositories();
      await repos.dances.create(_dance('stale', 'Old Dance'));
      var refreshed = false;
      await _pumpGeneral(
        tester,
        repos,
        onRestored: () async => refreshed = true,
      );

      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        json,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('Backup restored.'), findsNothing);
      expect(find.textContaining(expected), findsOneWidget);
      expect(refreshed, isFalse);
      expect((await repos.dances.listAll()).map((d) => d.id), ['stale']);
    });
  }

  testWidgets('restore dialog can be cancelled without touching data', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('stale', 'Old Dance'));
    final lifecycle = <String>[];

    await _pumpGeneral(
      tester,
      repos,
      onRestored: () async {},
      beforeRestore: () async => lifecycle.add('before'),
      afterRestore: () async => lifecycle.add('after'),
    );
    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-cancel')));
    await tester.pumpAndSettle();

    expect(lifecycle, isEmpty);
    final dances = await repos.dances.listAll();
    expect(dances.map((d) => d.id), ['stale']);
  });

  testWidgets('choosing an oversized backup file surfaces a friendly error', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('stale', 'Old Dance'));

    await _pumpGeneral(
      tester,
      repos,
      picker: () async => throw const BackupFileTooLargeException(
        sizeBytes: 60 * 1024 * 1024,
        maxBytes: 50 * 1024 * 1024,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    // The size-cap refusal is shown as a friendly, translated message (not
    // the exception's text, not a crash), and live data is untouched (the file
    // was never read).
    expect(
      find.text(AppLocalizationsEn().backupFileTooLarge('60.0', '50.0')),
      findsOneWidget,
    );
    final dances = await repos.dances.listAll();
    expect(dances.map((d) => d.id), ['stale']);
  });

  testWidgets('restore shows determinate progress while the service runs', (
    tester,
  ) async {
    final source = openTestRepositories();
    await source.dances.create(_dance('restored', 'Restored Dance'));
    final backupJson = await BackupService(source).exportToJson();

    final gate = _InsertGate();
    final repos = CompendiumRepositories(
      openWidgetTestDatabase(
        executor: NativeDatabase.memory().interceptWith(gate),
      ),
      contraTaxonomy,
    );
    await _pumpGeneral(tester, repos, picker: () async => backupJson);

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    // Park the restore after its first record is written.
    final release = Completer<void>();
    gate.arm(release, passes: 1);
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final bar = find.descendant(
      of: find.byKey(const ValueKey('restore-progress')),
      matching: find.byType(LinearProgressIndicator),
    );
    expect(bar, findsOneWidget);
    final value = tester.widget<LinearProgressIndicator>(bar).value;
    expect(value, isNotNull, reason: 'determinate once the total is known');
    expect(value, greaterThan(0));
    expect(value, lessThan(1));
    // Pinned through the key, not its English text: the message with
    // sentinel numbers, turned into a pattern for the live counts.
    final progressPattern = RegExp.escape(
      AppLocalizationsEn().backupRestoreProgress(1111111, 2222222),
    ).replaceAll('1111111', r'\d+').replaceAll('2222222', r'\d+');
    expect(find.textContaining(RegExp('^$progressPattern\$')), findsOneWidget);

    // The progress dialog cannot be dismissed (back button / barrier).
    await tester.tapAt(const Offset(2, 2));
    await tester.pump();
    expect(find.byKey(const ValueKey('restore-progress')), findsOneWidget);

    release.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('restore-progress')), findsNothing);
    expect(find.text(AppLocalizationsEn().backupRestored), findsOneWidget);
    expect((await repos.dances.listAll()).map((d) => d.id), ['restored']);
  });

  testWidgets('export shows a progress state until the saver returns', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'A Dance'));
    final saverGate = Completer<bool>();
    await _pumpGeneral(tester, repos, saver: (json, name) => saverGate.future);

    await tester.tap(find.byKey(const ValueKey('backup-export-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final progress = find.byKey(const ValueKey('export-progress'));
    expect(progress, findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(
            find.descendant(
              of: progress,
              matching: find.byType(LinearProgressIndicator),
            ),
          )
          .value,
      isNull,
      reason: 'export has no done/total, so the bar is indeterminate',
    );
    expect(
      find.text(AppLocalizationsEn().backupExportInProgress),
      findsOneWidget,
    );

    saverGate.complete(true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('export-progress')), findsNothing);
    expect(find.text(AppLocalizationsEn().backupExported), findsOneWidget);
  });

  testWidgets('a cancelled export closes the progress state with no snackbar', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(tester, repos, saver: (json, name) async => false);

    await tester.tap(find.byKey(const ValueKey('backup-export-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('export-progress')), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('an export over the size cap shows the translated refusal', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      saver: (json, name) async => throw const BackupExportTooLargeException(
        sizeBytes: 60 * 1024 * 1024,
        maxBytes: 50 * 1024 * 1024,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('backup-export-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('export-progress')), findsNothing);
    expect(
      find.text(AppLocalizationsEn().backupExportTooLarge('60.0', '50.0')),
      findsOneWidget,
    );
  });

  testWidgets('an export with no room to replace the old backup says so, '
      'with the sizes', (tester) async {
    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      saver: (json, name) async => throw const BackupDiskFullException(
        requiredBytes: 31 * 1024 * 1024,
        availableBytes: 12 * 1024 * 1024,
      ),
    );

    await tester.tap(find.byKey(const ValueKey('backup-export-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('export-progress')), findsNothing);
    expect(
      find.text(AppLocalizationsEn().backupExportDiskFull('31.0', '12.0')),
      findsOneWidget,
    );
    expect(find.text(AppLocalizationsEn().backupExportFailed), findsNothing);
  });

  testWidgets('choosing a large file shows a summary, not the pasted file', (
    tester,
  ) async {
    // ~5 MB of valid backup: 50 dances with 100 kB of calling notes each.
    final big = encodeBackup(
      BackupDocument(
        createdAt: DateTime.utc(2026, 7, 15),
        core: CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [
            for (var i = 0; i < 50; i++)
              Dance(
                id: 'd$i',
                title: 'Dance $i',
                callingNotes: 'x' * 100000,
                createdAt: DateTime.utc(2026, 1, 1),
                updatedAt: DateTime.utc(2026, 1, 1),
              ),
          ],
        ),
      ),
    );
    expect(big.length, greaterThan(5 * 1000 * 1000));

    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      picker: () async => big,
      // The file's date follows the Regional date setting, as every date the
      // app stamps does.
      dateFormat: const DateFormatSetting(DateFormatPref.ymd),
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('restore-paste-field')),
    );
    expect(field.controller!.text, isEmpty);
    expect(field.enabled, isFalse, reason: 'a held file disables pasting');
    expect(find.byKey(const ValueKey('restore-file-summary')), findsOneWidget);
    expect(
      find.text(
        AppLocalizationsEn().backupFileSummary(
          DateFormat('yyyy-MM-dd').format(DateTime.utc(2026, 7, 15).toLocal()),
          50,
          0,
          chosenImportFileSize(AppLocalizationsEn(), big.length),
        ),
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('restore-confirm')))
          .onPressed,
      isNotNull,
    );

    // The row that keeps room for its text at large text sizes.
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('restore-file-clear')),
        matching: find.byType(TextActionTile),
      ),
      findsOneWidget,
    );

    // Clear forgets the file and re-enables pasting.
    await tester.tap(find.byKey(const ValueKey('restore-file-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('restore-file-summary')), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('restore-paste-field')))
          .enabled,
      isTrue,
    );
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('restore-confirm')))
          .onPressed,
      isNull,
    );
  });

  // #3122 F17: the maintainer reversed the earlier design, where Replace
  // stayed on for a file the dialog already called unreadable and left the
  // restore to refuse it. Replace is now off for such a file, and the summary
  // says it is refused and why; the restore's own refusal stays behind it.
  FilledButton replaceButton(WidgetTester tester) => tester
      .widget<FilledButton>(find.byKey(const ValueKey('restore-confirm')));

  testWidgets('an unreadable file is refused in its summary and Replace is '
      'off', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('keep', 'Keep Me'));
    await _pumpGeneral(tester, repos, picker: () async => 'not a backup');

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('restore-file-summary')), findsOneWidget);
    expect(
      find.text(
        AppLocalizationsEn().backupFileUnreadable(
          chosenImportFileSize(AppLocalizationsEn(), 'not a backup'.length),
        ),
      ),
      findsOneWidget,
    );
    // Fix-B item 4: a tiny file read "(0.0 MB)"; it now reads in kilobytes,
    // never as nothing.
    final summary = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('restore-file-summary')),
        matching: find.textContaining("isn't a backup"),
      ),
    );
    expect(summary.data, contains('(1 KB)'));
    expect(summary.data, isNot(contains('0.0')));
    expect(replaceButton(tester).onPressed, isNull);
    // Clear still lets the caller choose again or paste instead.
    await tester.tap(find.byKey(const ValueKey('restore-file-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('restore-file-summary')), findsNothing);
    expect((await repos.dances.listAll()).map((d) => d.id), ['keep']);
  });

  testWidgets('a file that fails its integrity check says so and Replace is '
      'off', (tester) async {
    final source = openTestRepositories();
    await source.dances.create(_dance('d1', 'Restored Dance'));
    final envelope =
        jsonDecode(await BackupService(source).exportToJson())
            as Map<String, Object?>;
    envelope['payload'] = (envelope['payload'] as String).replaceFirst(
      'Restored Dance',
      'Tampered Dance',
    );
    final tampered = jsonEncode(envelope);

    final repos = openTestRepositories();
    await _pumpGeneral(tester, repos, picker: () async => tampered);
    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        AppLocalizationsEn().backupFileIntegrityFailed(
          chosenImportFileSize(
            AppLocalizationsEn(),
            utf8.encode(tampered).length,
          ),
        ),
      ),
      findsOneWidget,
    );
    expect(replaceButton(tester).onPressed, isNull);
  });

  testWidgets('Replace is off while the chosen file is still being read', (
    tester,
  ) async {
    final source = openTestRepositories();
    await source.dances.create(_dance('d1', 'Restored Dance'));
    final backup = await BackupService(source).exportToJson();
    final gate = Completer<void>();
    defaultBackupCodecRunner = <T>(T Function() work) async {
      await gate.future;
      return work();
    };

    final repos = openTestRepositories();
    await _pumpGeneral(tester, repos, picker: () async => backup);
    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    expect(
      find.text(AppLocalizationsEn().backupRestorePreparing),
      findsOneWidget,
    );
    expect(replaceButton(tester).onPressed, isNull);

    gate.complete();
    await tester.pumpAndSettle();
    expect(
      find.text(AppLocalizationsEn().backupRestorePreparing),
      findsNothing,
    );
    expect(replaceButton(tester).onPressed, isNotNull);
  });

  testWidgets('a picker that throws FormatException shows a message', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      picker: () async => throw const FormatException('bad utf-8'),
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    expect(find.text(l10n.backupRestoreInvalidFile), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a picker that throws another Object shows a generic message', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      picker: () async => throw StateError('picker'),
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
    await tester.pumpAndSettle();

    expect(find.text(l10n.backupChooseFileFailed), findsOneWidget);
  });

  testWidgets('a saver that throws an Error shows backupExportFailed', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      saver: (_, _) async => throw StateError('disk'),
    );
    final l10n = AppLocalizations.of(
      tester.element(find.byType(SettingsScreen)),
    );

    await tester.tap(find.byKey(const ValueKey('backup-export-button')));
    await tester.pumpAndSettle();

    expect(find.text(l10n.backupExportFailed), findsOneWidget);
  });

  testWidgets('a double tap on Export calls the saver once', (tester) async {
    final repos = openTestRepositories();
    final gate = Completer<bool>();
    var calls = 0;
    await _pumpGeneral(
      tester,
      repos,
      saver: (_, _) {
        calls++;
        return gate.future;
      },
    );

    final button = find.byKey(const ValueKey('backup-export-button'));
    await tester.tap(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    gate.complete(true);
    await tester.pumpAndSettle();

    expect(calls, 1);

    // The flag is cleared afterwards: a later export runs again.
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets(
    'a settings-apply failure after the core commit shows a retryable message '
    '(not a false success), and Retry applies settings once the store recovers '
    '(#608)',
    (tester) async {
      // A valid backup from a separate source.
      final source = openTestRepositories();
      await source.dances.create(_dance('d1', 'Restored Dance'));
      final backupJson = await BackupService(source).exportToJson();

      // Live repos whose settings store fails its writes: the core restore
      // commits, but the SEPARATE settings apply throws.
      final target = openTestRepositoriesWithFailingSettings();
      await target.repos.dances.create(_dance('stale', 'Old Dance'));
      target.settings.failWrites = false;
      await target.repos.settings.set(kSoftDeleteRetentionKey, 90);
      target.settings.failWrites = true;

      var refreshCount = 0;
      final lifecycle = <String>[];
      await _pumpGeneral(
        tester,
        target.repos,
        onRestored: () async => refreshCount++,
        beforeRestore: () async => lifecycle.add('before'),
        afterRestore: () async => lifecycle.add('after'),
      );
      expect(
        tester
            .widget<AppDropdownField<int>>(
              find.byKey(const ValueKey('general-soft-delete-retention')),
            )
            .initialValue,
        90,
      );

      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        backupJson,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('restore-confirm')));
      await tester.pumpAndSettle();

      // Core committed and refreshed; the retryable settings message + action
      // show; crucially NO false success is reported.
      expect((await target.repos.dances.listAll()).map((d) => d.id), ['d1']);
      expect(refreshCount, 1);
      expect(lifecycle, ['before', 'after']);
      expect(
        find.textContaining('applying your saved settings failed'),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Backup restored.'), findsNothing);
      expect(find.text('Settings applied.'), findsNothing);
      expect(await target.repos.settings.get(kSoftDeleteRetentionKey), isNull);
      expect(
        tester
            .widget<AppDropdownField<int>>(
              find.byKey(const ValueKey('general-soft-delete-retention')),
            )
            .initialValue,
        kSoftDeleteRetentionDefaultDays,
      );

      // The store recovers; tapping Retry re-applies ONLY settings and now
      // reports the success (and refreshes again).
      target.settings.failWrites = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Settings applied.'), findsOneWidget);
      expect(refreshCount, 2);
      // The retry drops the sync baseline (SYNC-1, sync-spec §6.11), so it
      // is serialized with Device Sync as the restore is: one more pass of
      // the writer lifecycle, around the settings apply only.
      expect(lifecycle, [
        'before',
        'after',
        'before',
        'after',
      ], reason: 'the settings retry runs inside the sync-writer lifecycle');
      expect(await target.repos.settings.get(kSoftDeleteRetentionKey), isNull);
      expect(
        tester
            .widget<AppDropdownField<int>>(
              find.byKey(const ValueKey('general-soft-delete-retention')),
            )
            .initialValue,
        kSoftDeleteRetentionDefaultDays,
      );
    },
  );

  testWidgets('a successful settings retry still reports the problems the '
      'restore skipped, which retrying cannot fix', (tester) async {
    // A backup with one glossary entry over a bound: the restore refuses and
    // reports it every time, so a retry that applies the settings must not
    // claim the restore is now complete.
    final backupJson = jsonEncode({
      'backupVersion': 2,
      'createdAt': '2026-10-15T00:00:00.000Z',
      'core': {'dances': <Object?>[]},
      'app': {
        'settings': {kSoftDeleteRetentionKey: 30},
        'glossary': {
          'entries': [
            {
              'id': 'long',
              'kind': 'compound',
              'name': 'x' * (maxUserGlossaryNameLength + 1),
              'definition': 'd',
              'description': 'x',
              'createdAt': '2026-10-14T09:00:00.000Z',
            },
          ],
          'figureNotes': <Object?>[],
        },
      },
    });
    final target = openTestRepositoriesWithFailingSettings();
    target.settings.failWrites = true;
    await _pumpGeneral(tester, target.repos);

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('restore-paste-field')),
      backupJson,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);

    target.settings.failWrites = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(await target.repos.settings.get(kSoftDeleteRetentionKey), 30);
    expect(
      find.text('Backup restored with 1 problem(s) skipped.'),
      findsOneWidget,
    );
    expect(find.text('Settings applied.'), findsNothing);
  });

  testWidgets('event rules a restore deleted before its settings failed are '
      'still counted in the message after the retry', (tester) async {
    // No rules section, and a setting re-applied after the rules and their
    // saved search are removed: that write fails, so the rules are already
    // gone when the restore reports the settings failure.
    final backupJson = jsonEncode({
      'backupVersion': 2,
      'createdAt': '2026-10-15T00:00:00.000Z',
      'core': {'dances': <Object?>[]},
      'app': {
        'settings': {kSoftDeleteRetentionKey: 30},
      },
    });
    final target = openTestRepositoriesWithFailingSettings();
    target.settings.failWrites = false;
    await storeSavedSearches(target.repos.settings, ['search-1']);
    for (final nickname in ['First', 'Second']) {
      await target.repos.eventRules.create(
        savedSearchId: 'search-1',
        quantifier: EventRuleQuantifier.none,
        scope: EventRuleScope.wholeProgram,
        nickname: nickname,
      );
    }
    target.settings.failWrites = true;
    await _pumpGeneral(tester, target.repos);

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('restore-paste-field')),
      backupJson,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    expect(await target.repos.eventRules.listAll(), isEmpty);

    // A retry that fails again still carries the count.
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);

    target.settings.failWrites = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Settings applied. 2 event rules were deleted, because the backup '
        "doesn't have their saved searches.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('a failed restore pre-hook still runs the post-hook recovery', (
    tester,
  ) async {
    final source = openTestRepositories();
    await source.dances.create(_dance('d1', 'Restored Dance'));
    final backupJson = await BackupService(source).exportToJson();

    final repos = openTestRepositories();
    await repos.dances.create(_dance('stale', 'Old Dance'));
    final lifecycle = <String>[];
    var refreshed = false;

    await _pumpGeneral(
      tester,
      repos,
      onRestored: () async => refreshed = true,
      beforeRestore: () async {
        lifecycle.add('before');
        throw const FormatException('injected restore pre-hook failure');
      },
      afterRestore: () async => lifecycle.add('after'),
    );

    await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('restore-paste-field')),
      backupJson,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('restore-confirm')));
    await tester.pumpAndSettle();

    expect(lifecycle, ['before', 'after']);
    expect(refreshed, isFalse);
    expect(
      find.text("Couldn't restore the backup. Try again."),
      findsOneWidget,
    );
    expect((await repos.dances.listAll()).map((dance) => dance.id), ['stale']);
  });

  testWidgets('the reminder cadence row survives 360 dp wide at 1.3x text', (
    tester,
  ) async {
    final repos = openTestRepositories();
    await _pumpGeneral(
      tester,
      repos,
      surface: const Size(360, 2600),
      textScale: 1.3,
    );
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('backup-reminder-cadence')),
      200,
      scrollable: verticalScrollable(),
    );
    await tester.pumpAndSettle();
    // A dropdown inside a ListTile's trailing slot cannot wrap.
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.byKey(const ValueKey('backup-reminder-cadence')),
      ),
      findsNothing,
    );
    final box = tester.getRect(
      find.byKey(const ValueKey('backup-reminder-cadence')),
    );
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing the reminder cadence persists it', (tester) async {
    final repos = openTestRepositories();
    await _pumpGeneral(tester, repos, onRestored: () async {});

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('backup-reminder-cadence')),
      200,
      scrollable: verticalScrollable(),
    );
    // scrollUntilVisible stops once any of the control shows; it can be left
    // on the viewport's edge, where its centre does not take a tap.
    await tester.ensureVisible(
      find.byKey(const ValueKey('backup-reminder-cadence')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('backup-reminder-cadence')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weekly').last);
    await tester.pumpAndSettle();

    expect(
      backupReminderCadenceFromStored(
        await repos.settings.get(kBackupReminderCadenceKey),
      ),
      BackupReminderCadence.weekly,
    );
  });

  group('restore dialog Device Sync note (SYNC-1)', () {
    Future<SyncController> controller(
      CompendiumRepositories repos, {
      required bool paired,
    }) async {
      if (paired) {
        await repos.settings.set(kSyncIdKey, 'correct horse battery staple');
      }
      final sync = SyncController(
        settings: repos.settings,
        syncLocal: repos.syncLocal,
        coordinator: () => null,
        reconfigure: ({bool startPass = true}) async {},
        classifier: _UnmeteredNetwork(),
      );
      addTearDown(sync.dispose);
      await sync.load();
      return sync;
    }

    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('restore-backup-dialog')),
        findsOneWidget,
      );
    }

    testWidgets('says what comes back when this device is paired', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final sync = await controller(repos, paired: true);
      await _pumpGeneral(tester, repos, sync: sync);
      await openDialog(tester);
      final note = find.byKey(const ValueKey('restore-sync-note'));
      expect(note, findsOneWidget);
      expect(
        tester.widget<Text>(note).data,
        lookupAppLocalizations(const Locale('en')).backupRestoreDialogSyncNote,
      );
    });

    testWidgets('is absent when this device is not paired', (tester) async {
      final repos = openTestRepositories();
      final sync = await controller(repos, paired: false);
      await _pumpGeneral(tester, repos, sync: sync);
      await openDialog(tester);
      expect(find.byKey(const ValueKey('restore-sync-note')), findsNothing);
    });

    testWidgets('is absent when Device Sync is not wired', (tester) async {
      final repos = openTestRepositories();
      await _pumpGeneral(tester, repos);
      await openDialog(tester);
      expect(find.byKey(const ValueKey('restore-sync-note')), findsNothing);
    });
  });

  group('restore dialog guards typed input', () {
    Future<void> openRestore(
      WidgetTester tester, {
      BackupPicker? picker,
      ThemeData? theme,
    }) async {
      await _pumpGeneral(
        tester,
        openTestRepositories(),
        picker: picker,
        theme: theme,
      );
      await tester.tap(find.byKey(const ValueKey('backup-restore-button')));
      await tester.pumpAndSettle();
    }

    const dialog = ValueKey('restore-backup-dialog');

    testWidgets('pasted text survives tap outside, Esc and Back', (
      tester,
    ) async {
      await openRestore(tester);
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        '{"pasted": true}',
      );
      await tester.pump();

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byKey(dialog), findsOneWidget);
      expect(find.text('{"pasted": true}'), findsOneWidget);
    });

    // The title scrolls too: fixed, it left nothing to scroll at these sizes,
    // in the app's own theme and fonts.
    for (final (what, size, scale, keyboard) in [
      ('text at 200% and the keyboard', const Size(360, 640), 2.0, 260.0),
      ('text at 312%', const Size(360, 640), 3.12, 0.0),
      ('the keyboard open', const Size(320, 480), 1.0, 220.0),
    ]) {
      testWidgets('Choose file can be reached with $what', (tester) async {
        await loadBundledFonts(tester);
        var picked = 0;
        await openRestore(
          tester,
          theme: AppTheme.light,
          picker: () async {
            picked++;
            return null;
          },
        );
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size
          ..viewInsets = FakeViewPadding(bottom: keyboard);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.binding.setSurfaceSize(null);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final choose = find.byKey(const ValueKey('restore-choose-file'));
        await tester.ensureVisible(choose);
        await tester.pumpAndSettle();
        // A tap that something else covers, or that is scrolled out, misses.
        await tester.tap(choose);
        await tester.pumpAndSettle();
        expect(picked, 1);
      });
    }

    testWidgets('the title looks and is announced as a dialog title', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openRestore(tester, theme: AppTheme.light);
      final title = find.descendant(
        of: find.byKey(dialog),
        matching: find.text('Restore from a backup'),
      );
      final shown = tester
          .renderObject<RenderParagraph>(
            find.descendant(of: title, matching: find.byType(RichText)),
          )
          .text
          .style!;
      final expected = AppTheme.light.textTheme.headlineSmall!;
      expect(shown.fontSize, expected.fontSize);
      expect(shown.letterSpacing, expected.letterSpacing);
      expect(shown.leadingDistribution, expected.leadingDistribution);
      expect(
        tester.getSemantics(title).flagsCollection.namesRoute,
        defaultTargetPlatform == TargetPlatform.macOS,
      );
      semantics.dispose();
    }, variant: TargetPlatformVariant.all());

    testWidgets('a chosen file scrolls on a small phone, not overflows', (
      tester,
    ) async {
      await openRestore(tester, picker: () async => 'not a backup');
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 480);
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(null);
      await tester.pumpAndSettle();
      final choose = find.byKey(const ValueKey('restore-choose-file'));
      await tester.ensureVisible(choose);
      await tester.pumpAndSettle();
      await tester.tap(choose);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('restore-file-clear')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final paste = find.byKey(const ValueKey('restore-paste-field'));
      await tester.ensureVisible(paste);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(paste).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const ValueKey('restore-confirm'))).top,
        ),
      );
    });

    testWidgets('a chosen file survives a tap outside', (tester) async {
      await openRestore(tester, picker: () async => '{}');
      await tester.tap(find.byKey(const ValueKey('restore-choose-file')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('restore-file-summary')),
        findsOneWidget,
      );

      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(dialog), findsOneWidget);

      // Clearing the file makes it clean again.
      await tester.tap(find.byKey(const ValueKey('restore-file-clear')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(dialog), findsNothing);
    });

    testWidgets('an empty dialog still closes on a tap outside', (
      tester,
    ) async {
      await openRestore(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(find.byKey(dialog), findsNothing);
    });

    testWidgets('Cancel still closes a dialog holding text', (tester) async {
      await openRestore(tester);
      await tester.enterText(
        find.byKey(const ValueKey('restore-paste-field')),
        'abc',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('restore-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(dialog), findsNothing);
    });
  });
  testWidgets('Export dances as a spreadsheet exports every live dance as CSV '
      '(#2332)', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));
    await repos.dances.create(_dance('d2', 'Bravo'));
    await repos.dances.create(_dance('d3', 'Deleted one'));
    await repos.dances.softDelete('d3', at: DateTime.utc(2026, 2, 1));

    String? csv;
    String? fileName;
    await _pumpGeneral(
      tester,
      repos,
      csvExportDelivery: CsvExportDelivery(
        choicePicker: (context, {notice}) async => CsvExportChoice.save,
        saveInvoker: (content, name) async {
          csv = content;
          fileName = name;
          return JsonSaveResult(path: '/tmp/$name', fileName: name);
        },
      ),
    );

    final button = find.byKey(const ValueKey('export-dances-csv-button'));
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('backup-export-button')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(csv, isNotNull);
    expect(csv, startsWith('\uFEFF'));
    expect(csvRecords(csv!).map((r) => r['Title']), ['Alpha', 'Bravo']);
    expect(fileName, endsWith('.csv'));
    expect(find.textContaining(fileName!), findsOneWidget);
  });

  // Pre-release audit finding E1-08: a second tap while the first export is
  // still building must not start a second export (two choice dialogs).
  testWidgets('a second tap on Export dances as a spreadsheet while one is '
      'running starts no second export', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Alpha'));

    var asked = 0;
    await _pumpGeneral(
      tester,
      repos,
      csvExportDelivery: CsvExportDelivery(
        choicePicker: (context, {notice}) async {
          asked++;
          return null;
        },
      ),
    );

    final button = find.byKey(const ValueKey('export-dances-csv-button'));
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find
          .ancestor(
            of: find.byKey(const ValueKey('backup-export-button')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(asked, 1, reason: 'one export, one choice dialog');

    // Once it has finished, the button exports again.
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(asked, 2);
  });
}

final class _UnmeteredNetwork implements SyncNetworkClassifier {
  @override
  Future<SyncNetworkKind> current() async => SyncNetworkKind.unmetered;
}
