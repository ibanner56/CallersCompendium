import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/main.dart';
import 'package:compendium_app/src/data/app_database.dart' show AppData;
import 'package:compendium_app/src/data/archive_intake_service.dart';
import 'package:compendium_app/src/data/incoming_file_channel.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/contradb_program_import_screen.dart';
import 'package:compendium_app/src/screens/dance_detail_screen.dart';
import 'package:compendium_app/src/screens/import_review_screen.dart';
import 'package:compendium_app/src/screens/settings/settings_keys.dart';
import 'package:compendium_app/src/sync/sync_coordinator.dart';
import 'package:compendium_app/src/sync/sync_http_client.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'support/noop_sync_transport.dart';
import 'support/sync_test_network.dart';
import 'support/dance_links.dart';
import 'support/full_app_harness.dart';

/// A fake [IncomingFileChannel] that delivers a caller-chosen cold-start file
/// path and/or shared URL — no real platform channel is touched.
class _FakeIncomingFileChannel extends IncomingFileChannel {
  _FakeIncomingFileChannel({
    this.initialPath,
    this.initialSharedUrl,
    this.initialFileOwned = false,
    this.initialFileFuture,
  });

  final String? initialPath;
  final String? initialSharedUrl;
  final bool initialFileOwned;
  final Future<IncomingFile?>? initialFileFuture;
  final StreamController<IncomingFile> _controller =
      StreamController<IncomingFile>.broadcast();
  final StreamController<String> _urlController =
      StreamController<String>.broadcast();

  @override
  void start() {}

  @override
  Stream<IncomingFile> get files => _controller.stream;

  @override
  Stream<String> get urls => _urlController.stream;

  @override
  Future<IncomingFile?> initialFile() async {
    final initialFileFuture = this.initialFileFuture;
    if (initialFileFuture != null) return initialFileFuture;
    return initialPath == null
        ? null
        : IncomingFile(path: initialPath!, appOwned: initialFileOwned);
  }

  @override
  Future<String?> initialUrl() async => initialSharedUrl;

  @override
  void dispose() {
    unawaited(_controller.close());
    unawaited(_urlController.close());
  }
}

/// A [CrashLogSink] that records the sources it was called with, so a test
/// can assert a specific caught error reached the diagnostic log (issue #963).
class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) {
    sources.add(source);
  }
}

String _validBundleJson() => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15),
    dances: [
      Dance(
        id: 'd1',
        title: 'Simplicity Swing',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    ],
    programs: [
      Program(
        id: 'p1',
        title: 'Shared Spring Fling',
        slots: [ProgramSlot(id: 's1', position: 0, danceId: 'd1')],
        createdAt: DateTime.utc(2026, 4, 1),
        updatedAt: DateTime.utc(2026, 4, 1),
      ),
    ],
  ),
);

/// An in-memory byte reader so intake runs without real file I/O — a real disk
/// read would be started inside the test's faked-time zone and never complete.
ArchiveByteReader _readerFor(String contents) =>
    (_) async => Uint8List.fromList(utf8.encode(contents));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  // Booting the full app keeps the User Guide's doc FutureBuilder alive; the
  // root bundle caches parsed results as SynchronousFutures which otherwise
  // stall pumpAndSettle. Clearing the cache before each test lets it settle
  // (mirrors startup_sequence_test).
  setUp(rootBundle.clear);

  testWidgets(
    'issue #432: a shared bundle opened at launch routes to the import review '
    'screen and commits nothing until the user confirms',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialPath: '/shared/bundle.json',
          ),
          incomingFileReader: _readerFor(_validBundleJson()),
        ),
      );
      // Bootstrap builds the ready app, which schedules the cold-start intake;
      // the in-memory validation + review-screen navigation settle within these
      // pumps.
      await tester.pumpAndSettle();

      // The untrusted bundle lands on the review/consent screen — never the old
      // auto-open ProgramSummaryScreen — and NOTHING is written yet.
      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('import-review-list')), findsOneWidget);
      expect(await appData.repositories.programs.listAll(), isEmpty);
      expect(await appData.repositories.dances.listAll(), isEmpty);
    },
  );

  testWidgets('shared bundle commit waits for an in-flight sync pass', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final appData = openTestAppData();
    final firstPassStarted = Completer<void>();
    final firstPassGate = Completer<void>();
    var factoryCalls = 0;

    Future<SyncCoordinator?> factory(
      CompendiumRepositories repositories,
    ) async {
      factoryCalls++;
      final isFirstCoordinator = factoryCalls == 1;
      return SyncCoordinator(
        syncId: 'configured',
        deviceId: 'device-a',
        store: CompendiumSyncCoordinatorStore(repositories),
        transport: NoopSyncCoordinatorTransport(),
        passOperation: ({SyncStoreResult? initialStore}) async {
          if (isFirstCoordinator) {
            if (!firstPassStarted.isCompleted) {
              firstPassStarted.complete();
            }
            await firstPassGate.future;
          }
          return const SyncPassResult(SyncPassStatus.completed);
        },
      );
    }

    await appData.repositories.settings.set(kSyncEnabledKey, true);
    await tester.pumpWidget(
      CompendiumApp(
        appData: appData,
        windowService: NoopWindowService(appData.repositories.settings),
        incomingFileChannel: _FakeIncomingFileChannel(
          initialPath: '/shared/bundle.json',
        ),
        incomingFileReader: _readerFor(_validBundleJson()),
        syncCoordinatorFactory: factory,
        syncNetworkClassifier: const UnmeteredSyncNetwork(),
      ),
    );
    await tester.pumpAndSettle();
    await firstPassStarted.future;
    await tester.pumpAndSettle();

    expect(find.byType(ImportReviewScreen), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('import-commit-button')));
    await tester.pump();

    expect(
      await appData.repositories.dances.listAll(),
      isEmpty,
      reason: 'shared import must not write while sync is still in flight',
    );
    expect(
      await appData.repositories.programs.listAll(),
      isEmpty,
      reason: 'shared import must not write while sync is still in flight',
    );

    firstPassGate.complete();
    await tester.pumpAndSettle();

    expect(
      (await appData.repositories.dances.listAll()).map((dance) => dance.title),
      contains('Simplicity Swing'),
    );
    expect(
      (await appData.repositories.programs.listAll()).map(
        (program) => program.title,
      ),
      contains('Shared Spring Fling'),
    );
    expect(factoryCalls, greaterThanOrEqualTo(2));
  });

  testWidgets('a malformed shared file is rejected with a snackbar', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final appData = openTestAppData();

    await tester.pumpWidget(
      CompendiumApp(
        appData: appData,
        windowService: NoopWindowService(appData.repositories.settings),
        incomingFileChannel: _FakeIncomingFileChannel(
          initialPath: '/shared/bundle.json',
        ),
        incomingFileReader: _readerFor('this is not a compendium archive'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('shared-import-error')), findsOneWidget);
    expect(find.byType(ImportReviewScreen), findsNothing);
    expect(await appData.repositories.programs.listAll(), isEmpty);
  });

  testWidgets(
    'a file native refused as too large shows the tooLarge snackbar without '
    'reading or deleting anything',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final readPaths = <String>[];
      final deletedPaths = <String>[];

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialFileFuture: Future.value(
              const IncomingFile.rejected(IncomingFileRejection.tooLarge),
            ),
          ),
          incomingFileReader: (path) async {
            readPaths.add(path);
            return Uint8List(0);
          },
          incomingFileDeleter: (path) async => deletedPaths.add(path),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('shared-import-error')), findsOneWidget);
      expect(
        find.text(AppLocalizationsEn().archiveIntakeRejectedTooLarge),
        findsOneWidget,
      );
      expect(readPaths, isEmpty);
      expect(deletedPaths, isEmpty);
      expect(find.byType(ImportReviewScreen), findsNothing);
    },
  );

  testWidgets(
    'desktop opens while a review is showing wait, and only the latest '
    'opens after that review closes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const platformChannel = MethodChannel(IncomingFileChannel.channelName);
      messenger.setMockMethodCallHandler(platformChannel, (_) async => null);
      addTearDown(
        () => messenger.setMockMethodCallHandler(platformChannel, null),
      );
      final appData = openTestAppData();
      final tempDir = Directory.systemTemp.createTempSync('desktop-coalesce-');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      File share(String name) =>
          File('${tempDir.path}/$name')..writeAsStringSync(_validBundleJson());
      final first = share('first.ccshare');
      final second = share('second.ccshare');
      final third = share('third.ccshare');
      final readPaths = <String>[];
      final channel = IncomingFileChannel();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: channel,
          incomingFileReader: (path) async {
            readPaths.add(path);
            return Uint8List.fromList(utf8.encode(_validBundleJson()));
          },
        ),
      );
      await tester.pumpAndSettle();

      Future<void> open(File file) async {
        await tester.runAsync(() async {
          channel.openDesktopPath(file.path);
          await channel.desktopOpensSettled;
        });
        await tester.pumpAndSettle();
      }

      await open(first);
      await open(second);
      await open(third);
      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(readPaths, [first.path]);

      Navigator.of(tester.element(find.byType(ImportReviewScreen))).pop();
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(readPaths, [first.path, third.path]);
    },
  );

  testWidgets(
    'a desktop open the app will not read shows the unreadable snackbar '
    'without reading anything',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final readPaths = <String>[];

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialFileFuture: Future.value(
              const IncomingFile.rejected(IncomingFileRejection.unreadable),
            ),
          ),
          incomingFileReader: (path) async {
            readPaths.add(path);
            return Uint8List(0);
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(AppLocalizationsEn().archiveIntakeRejectedUnreadable),
        findsOneWidget,
      );
      expect(readPaths, isEmpty);
      expect(find.byType(ImportReviewScreen), findsNothing);
    },
  );

  testWidgets('a rejected shared file removes its staging copy', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final appData = openTestAppData();
    final tempDir = Directory.systemTemp.createTempSync(
      'incoming-share-guard-',
    );
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final stagedFile = File('${tempDir.path}/bundle.json');
    stagedFile.writeAsStringSync('this is not a compendium archive');

    await tester.pumpWidget(
      CompendiumApp(
        appData: appData,
        windowService: NoopWindowService(appData.repositories.settings),
        incomingFileChannel: _FakeIncomingFileChannel(
          initialPath: stagedFile.path,
          initialFileOwned: true,
        ),
        incomingFileReader: _readerFor('this is not a compendium archive'),
        incomingFileDeleter: (path) async {
          File(path).deleteSync();
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('shared-import-error')), findsOneWidget);
    expect(stagedFile.existsSync(), isFalse);
  });

  testWidgets(
    'an accepted shared file stays staged until its review route is dismissed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final tempDir = Directory.systemTemp.createTempSync(
        'incoming-share-dismiss-',
      );
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final stagedFile = File('${tempDir.path}/bundle.json');
      stagedFile.writeAsStringSync(_validBundleJson());

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialPath: stagedFile.path,
            initialFileOwned: true,
          ),
          incomingFileReader: _readerFor(_validBundleJson()),
          incomingFileDeleter: (path) async {
            File(path).deleteSync();
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(stagedFile.existsSync(), isTrue);

      // Leaving mid-review asks first; the file is cleaned once it is dismissed.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(stagedFile.existsSync(), isTrue);
      await tester.tap(find.byKey(const ValueKey('discard-confirm')));
      await tester.pumpAndSettle();

      expect(stagedFile.existsSync(), isFalse);
    },
  );

  testWidgets(
    'an owned shared file is cleaned when disposed with its review route open',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final tempDir = Directory.systemTemp.createTempSync(
        'incoming-share-route-dispose-',
      );
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final stagedFile = File('${tempDir.path}/bundle.json');
      stagedFile.writeAsStringSync(_validBundleJson());

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialPath: stagedFile.path,
            initialFileOwned: true,
          ),
          incomingFileReader: _readerFor(_validBundleJson()),
          incomingFileDeleter: (path) async {
            File(path).deleteSync();
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(stagedFile.existsSync(), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(stagedFile.existsSync(), isFalse);
    },
  );

  // PLAT-3: a second launch on Windows or Linux forwards a double-clicked
  // file over the unauthenticated single-instance channel. It must land on
  // import review like any other shared file, commit nothing, and leave the
  // user's file where it was.
  testWidgets(
    'a desktop open delivered while running opens import review, commits '
    'nothing and keeps the file',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final tempDir = Directory.systemTemp.createTempSync('desktop-open-');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final shared = File('${tempDir.path}/Spring Fling.ccshare')
        ..writeAsStringSync(_validBundleJson());
      // Windows and Linux have no native side; answer the cold-start pull with
      // no file, as there, so the app counts itself ready.
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const platformChannel = MethodChannel(IncomingFileChannel.channelName);
      messenger.setMockMethodCallHandler(platformChannel, (_) async => null);
      addTearDown(
        () => messenger.setMockMethodCallHandler(platformChannel, null),
      );
      final channel = IncomingFileChannel();
      var deletionCalled = false;

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: channel,
          incomingFileReader: _readerFor(_validBundleJson()),
          incomingFileDeleter: (path) async => deletionCalled = true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ImportReviewScreen), findsNothing);

      // The path check stats the real file, so run it outside fake time.
      await tester.runAsync(() async {
        channel.openDesktopPath(shared.path);
        await channel.desktopOpensSettled;
      });
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(await appData.repositories.programs.listAll(), isEmpty);
      expect(await appData.repositories.dances.listAll(), isEmpty);
      expect(deletionCalled, isFalse);
      expect(shared.existsSync(), isTrue);
    },
  );

  testWidgets('an unowned shared path is never deleted by intake cleanup', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final appData = openTestAppData();
    final tempDir = Directory.systemTemp.createTempSync(
      'incoming-share-unowned-',
    );
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final stagedFile = File('${tempDir.path}/bundle.json');
    stagedFile.writeAsStringSync('this is not a compendium archive');
    var deletionCalled = false;

    await tester.pumpWidget(
      CompendiumApp(
        appData: appData,
        windowService: NoopWindowService(appData.repositories.settings),
        incomingFileChannel: _FakeIncomingFileChannel(
          initialPath: stagedFile.path,
        ),
        incomingFileReader: _readerFor('this is not a compendium archive'),
        incomingFileDeleter: (path) async {
          deletionCalled = true;
          File(path).deleteSync();
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('shared-import-error')), findsOneWidget);
    expect(deletionCalled, isFalse);
    expect(stagedFile.existsSync(), isTrue);
  });

  testWidgets(
    'an owned shared file is cleaned when the widget is disposed during validation',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final tempDir = Directory.systemTemp.createTempSync(
        'incoming-share-dispose-',
      );
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final stagedFile = File('${tempDir.path}/bundle.json');
      stagedFile.writeAsStringSync('this is not a compendium archive');
      final readStarted = Completer<void>();
      final pendingRead = Completer<Uint8List>();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialPath: stagedFile.path,
            initialFileOwned: true,
          ),
          incomingFileReader: (_) {
            if (!readStarted.isCompleted) readStarted.complete();
            return pendingRead.future;
          },
          incomingFileDeleter: (path) async {
            File(path).deleteSync();
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(readStarted.isCompleted, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      pendingRead.complete(
        Uint8List.fromList(utf8.encode('this is not a compendium archive')),
      );
      await tester.pump();

      expect(stagedFile.existsSync(), isFalse);
    },
  );

  testWidgets(
    'an owned cold-start file is cleaned when initial delivery finishes after disposal',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();
      final tempDir = Directory.systemTemp.createTempSync(
        'incoming-share-initial-dispose-',
      );
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final stagedFile = File('${tempDir.path}/bundle.json');
      stagedFile.writeAsStringSync('this is not a compendium archive');
      final initialFile = Completer<IncomingFile?>();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialFileFuture: initialFile.future,
          ),
          incomingFileReader: _readerFor('this is not a compendium archive'),
          incomingFileDeleter: (path) async {
            File(path).deleteSync();
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      initialFile.complete(IncomingFile(path: stagedFile.path, appOwned: true));
      await tester.pump();

      expect(stagedFile.existsSync(), isFalse);
    },
  );

  testWidgets(
    'issue #343: a shared ContraDB program URL opens the import screen '
    'pre-filled and auto-fetching',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialSharedUrl: 'https://contradb.com/programs/33',
          ),
          // Seam-backed so the screen's auto-fetch touches no network.
          incomingUrlFetcher: (_) async => _sharedProgramHtml,
        ),
      );
      await tester.pumpAndSettle();

      // Routed to the ContraDB program import screen, pre-filled + auto-fetched.
      expect(find.byType(ContraDbProgramImportScreen), findsOneWidget);
      expect(find.text('https://contradb.com/programs/33'), findsOneWidget);
      expect(find.text('Courageous Soul'), findsWidgets);
    },
  );

  testWidgets(
    'issue #343: a Firefox-style "title\\nurl" share still opens the import '
    'screen pre-filled with the extracted URL',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialSharedUrl:
                'A Lovely Contra Program\nhttps://contradb.com/programs/33',
          ),
          incomingUrlFetcher: (_) async => _sharedProgramHtml,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ContraDbProgramImportScreen), findsOneWidget);
      // The extracted, canonical URL (not the raw "title\nurl") is pre-filled.
      expect(find.text('https://contradb.com/programs/33'), findsOneWidget);
    },
  );

  testWidgets(
    'a shared single-dance URL opens the persistent preview without importing',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final sharedUrl in const [
        'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=10600',
        'https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=10600&format=JSON',
        'https://contradb.com/dances/1',
      ]) {
        final appData = openTestAppData();
        await tester.pumpWidget(
          CompendiumApp(
            appData: appData,
            windowService: NoopWindowService(appData.repositories.settings),
            incomingFileChannel: _FakeIncomingFileChannel(
              initialSharedUrl: sharedUrl,
            ),
            incomingUrlFetcher: (url) async => url.contains('ibiblio.org')
                ? _callersBoxDanceJson
                : _contraDbDanceHtml,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byType(DanceDetailScreen),
          findsOneWidget,
          reason: sharedUrl,
        );
        expect(await appData.repositories.dances.listAll(), isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'issue #343: a malicious / non-ContraDB shared URL is rejected with a '
    'snackbar and never opens the import screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialSharedUrl: 'http://evil.com/programs/1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('shared-url-import-error')),
        findsOneWidget,
      );
      expect(find.byType(ContraDbProgramImportScreen), findsNothing);
      expect(await appData.repositories.programs.listAll(), isEmpty);
    },
  );

  testWidgets(
    'an unsupported shared dance link has a neutral rejection message',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialSharedUrl: 'https://contradb.com/dances/not-a-numeric-id',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('shared-url-import-error')),
        findsOneWidget,
      );
      expect(
        find.text("That link isn't supported for import."),
        findsOneWidget,
      );
      expect(find.byType(ContraDbProgramImportScreen), findsNothing);
      expect(find.byType(DanceDetailScreen), findsNothing);
    },
  );

  testWidgets(
    'issue #963: a rejected shared URL is also written to the diagnostic log',
    (tester) async {
      // This is the exact failure path reported in #963: a caught error that
      // reached a snackbar but never the diagnostic log, so a beta user
      // trying to export logs for a failed share found nothing captured.
      final sink = _RecordingSink();
      installCaughtErrorLog(sink);
      addTearDown(resetCaughtErrorLogForTesting);

      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appData = openTestAppData();

      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: _FakeIncomingFileChannel(
            initialSharedUrl: 'http://evil.com/programs/1',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The snackbar still shows (proving this test exercises the same path
      // as the sibling test above) *and* the log now also has the record —
      // proving this assertion is about the logging, not the snackbar.
      expect(
        find.byKey(const ValueKey('shared-url-import-error')),
        findsOneWidget,
      );
      expect(sink.sources, ['main._handleIncomingUrl']);
    },
  );

  group('issue #2335: a dance link from a camera app', () {
    // Every test here records the URL fetcher: opening a link must not touch
    // the network.
    late List<String> fetched;
    setUp(() => fetched = []);
    setUp(readDanceLinksInPlace);

    Future<(AppData, _FakeIncomingFileChannel)> pumpWithLink(
      WidgetTester tester, {
      String? coldLink,
    }) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final appData = openTestAppData();
      final channel = _FakeIncomingFileChannel(initialSharedUrl: coldLink);
      await tester.pumpWidget(
        CompendiumApp(
          appData: appData,
          windowService: NoopWindowService(appData.repositories.settings),
          incomingFileChannel: channel,
          incomingUrlFetcher: (url) async {
            fetched.add(url);
            throw StateError('no network while opening a dance link');
          },
        ),
      );
      await tester.pumpAndSettle();
      return (appData, channel);
    }

    testWidgets('opens the import review at launch, writes nothing until '
        'commit, and Undo removes the dance', (tester) async {
      final (appData, _) = await pumpWithLink(
        tester,
        coldLink: goodDanceLink(),
      );

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('import-review-list')), findsOneWidget);
      expect(find.text(danceLinkTitle), findsWidgets);
      expect(await appData.repositories.dances.listAll(), isEmpty);

      await tester.tap(find.byKey(const ValueKey('import-commit-button')));
      await tester.pumpAndSettle();
      expect(
        (await appData.repositories.dances.listAll()).map((d) => d.title),
        [danceLinkTitle],
      );

      await tester.tap(find.byKey(const ValueKey('import-undo-button')));
      await tester.pumpAndSettle();
      expect(await appData.repositories.dances.listAll(), isEmpty);
      expect(fetched, isEmpty);
    });

    testWidgets('a link opened while the app is running opens the review', (
      tester,
    ) async {
      final (appData, channel) = await pumpWithLink(tester);

      channel._urlController.add(goodDanceLink());
      await tester.pumpAndSettle();

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(find.text(danceLinkTitle), findsWidgets);
      expect(await appData.repositories.dances.listAll(), isEmpty);
      expect(fetched, isEmpty);
    });

    testWidgets('an archive from a newer schema opens in review with the '
        'newer-version warning', (tester) async {
      await pumpWithLink(tester, coldLink: newerSchemaDanceLink());

      expect(find.byType(ImportReviewScreen), findsOneWidget);
      expect(
        find.text(AppLocalizationsEn().importIssueArchiveNewerSchema),
        findsOneWidget,
      );
      expect(fetched, isEmpty);
    });

    final l10n = AppLocalizationsEn();
    final refused = <String, (String Function(), String)>{
      'a link over the length cap': (
        overLengthDanceLink,
        l10n.danceLinkRefusedDamaged,
      ),
      'a link with an unknown version': (
        unknownVersionDanceLink,
        l10n.danceLinkRefusedNewerVersion,
      ),
      'a truncated payload': (truncatedDanceLink, l10n.danceLinkRefusedDamaged),
      'a payload that inflates past the cap': (
        inflateBombDanceLink,
        l10n.danceLinkRefusedDamaged,
      ),
    };
    for (final MapEntry(key: name, value: (link, message)) in refused.entries) {
      testWidgets('$name is refused with a message and writes nothing', (
        tester,
      ) async {
        final (appData, _) = await pumpWithLink(tester, coldLink: link());

        expect(find.byKey(const ValueKey('dance-link-error')), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        expect(find.byType(ImportReviewScreen), findsNothing);
        expect(await appData.repositories.dances.listAll(), isEmpty);
        expect(fetched, isEmpty);
      });
    }

    testWidgets('a link to an archive with nothing in it is refused in '
        "a code's words", (tester) async {
      await pumpWithLink(tester, coldLink: emptyArchiveDanceLink());

      expect(find.byKey(const ValueKey('shared-import-error')), findsOneWidget);
      expect(find.text(l10n.danceLinkRefusedNoContent), findsOneWidget);
      expect(find.byType(ImportReviewScreen), findsNothing);
    });

    testWidgets('a link that carries no dance is refused in a code\'s words', (
      tester,
    ) async {
      await pumpWithLink(tester, coldLink: notADanceLink());

      expect(find.byKey(const ValueKey('shared-import-error')), findsOneWidget);
      expect(find.text(l10n.danceLinkRefusedNotADance), findsOneWidget);
      expect(find.byType(ImportReviewScreen), findsNothing);
    });
  });
}

/// A minimal, real-shaped ContraDB program page for the shared-URL auto-fetch:
/// one linked dance, enough for the preview to populate.
const String _sharedProgramHtml = '''
<html><body>
<div class="programs-show-content"><div class="container"><h1>Barn Dance</h1></div></div>
<div id="activity-1" class="activity-breakdown">
  <h2 class="activity-breakdown-dance-title"><a href="/dances/185">Courageous Soul</a></h2>
</div>
</body></html>
''';

const String _callersBoxDanceJson = '''
{
  "ID": "10600",
  "Name": "Money Musk",
  "Authors": ["Traditional"],
  "InterpretedBy": [],
  "Permission": "full",
  "FormationBase": "Triple Minor - Proper",
  "FormationDetail": "",
  "Progression": "Single",
  "PhraseStructure": "",
  "CallingNotes": [],
  "OtherNames": [],
  "Music": [],
  "Tunes": [],
  "Appearances": [],
  "phrases": [{"name": "A1", "figures": ["Actives balance and swing"]}]
}
''';

const String _contraDbDanceHtml = '''
<!DOCTYPE html><html><head><title>x</title></head>
<body class="dances-show-body">
<h1 class="dance-show-title">The Rendezvous</h1>
<p class="dance-show-choreographer">by: <strong><a href="/choreographers/4">Adina Gordon</a></strong></p>
<p class="dance-show-formation">formation: improper </p>
<table class="table table-bordered table-condensed contra-table-nonfluid">
  <tr class="a1b1 dance-show-long-figure">
    <td>A1</td><td class=dance-show-beats>16</td>
    <td><div class="show-figure">neighbors balance &amp; swing</div></td>
  </tr>
</table>
</body></html>
''';
