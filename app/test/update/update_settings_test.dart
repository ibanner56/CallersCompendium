import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/screens/settings/updates_section.dart';
import 'package:compendium_app/src/update/artifact_downloader.dart';
import 'package:compendium_app/src/update/artifact_handoff.dart';
import 'package:compendium_app/src/update/artifact_verifier.dart';
import 'package:compendium_app/src/update/semver.dart';
import 'package:compendium_app/src/update/update_config.dart';
import 'package:compendium_app/src/update/update_controller.dart';
import 'package:compendium_app/src/update/update_manifest.dart';
import 'package:compendium_app/src/update/update_scope.dart';
import 'package:compendium_app/src/update/update_service.dart';
import 'package:compendium_app/src/widgets/text_action_tile.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/l10n_harness.dart';
import '../support/pump_until.dart';
import '../support/test_repositories.dart';

/// Builds a controller with a fetcher that records the requested channel and
/// returns null (an unreachable manifest), so checks are fast and fail.
UpdateController _controller(
  CompendiumRepositories repos,
  List<UpdateChannel> fetched,
) {
  return UpdateController(
    repos.settings,
    service: UpdateService(
      fetcher: (channel, {http.Client? client}) async {
        fetched.add(channel);
        return null;
      },
    ),
    currentVersion: SemVer.tryParse('0.1.0'),
    platform: UpdatePlatform.linux,
    arch: UpdateArch.x64,
  );
}

Future<void> _pump(
  WidgetTester tester,
  UpdateController controller, {
  Locale? locale,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await controller.load();
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(
        body: UpdateScope(
          controller: controller,
          child: const UpdatesSection(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

SwitchListTile _switch(WidgetTester tester, String key) =>
    tester.widget<SwitchListTile>(find.byKey(ValueKey(key)));

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('shows a cached end-of-support notice even after the banner '
      'was hidden', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set(kUpdateRetirementNoticeKey, {
      'build': '0.1.0',
      'endOfLife': '2099-01-31',
    });
    final controller = _controller(repos, <UpdateChannel>[]);
    addTearDown(controller.dispose);

    await _pump(tester, controller);
    expect(find.byKey(const ValueKey('updates-retirement')), findsOneWidget);
    expect(find.textContaining('(0.1.0) ends on'), findsOneWidget);

    controller.hideRetirementBanner();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('updates-retirement')), findsOneWidget);
  });

  testWidgets('shows no end-of-support tile without a notice', (tester) async {
    final repos = openTestRepositories();
    final controller = _controller(repos, <UpdateChannel>[]);
    addTearDown(controller.dispose);

    await _pump(tester, controller);
    expect(find.byKey(const ValueKey('updates-retirement')), findsNothing);
  });

  testWidgets('auto-check and beta are OFF by default', (tester) async {
    final repos = openTestRepositories();
    final fetched = <UpdateChannel>[];
    final controller = _controller(repos, fetched);
    addTearDown(controller.dispose);

    await _pump(tester, controller);

    expect(_switch(tester, 'updates-auto-toggle').value, isFalse);
    expect(_switch(tester, 'updates-beta-toggle').value, isFalse);
  });

  testWidgets('status lines show the controller\'s running release identity', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final controller = _controller(repos, <UpdateChannel>[]);
    addTearDown(controller.dispose);

    await _pump(tester, controller);
    expect(find.text("You're on version 0.1.0."), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('updates-check-now')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        "Couldn't check for updates right now. "
        "You're on version 0.1.0.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('manual check works with beta off and fetches stable', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final fetched = <UpdateChannel>[];
    final controller = _controller(repos, fetched);
    addTearDown(controller.dispose);

    await _pump(tester, controller);
    await tester.tap(find.byKey(const ValueKey('updates-check-now')));
    await tester.pumpAndSettle();

    expect(fetched, [UpdateChannel.stable]);
    // The helper's fetcher returns null (unreachable), which a manual check
    // reports rather than passing off as "up to date" (FAIL-3).
    expect(controller.status, UpdateCheckStatus.couldNotCheck);
  });

  testWidgets('beta opt-in persists and switches the fetched channel', (
    tester,
  ) async {
    final repos = openTestRepositories();
    final fetched = <UpdateChannel>[];
    final controller = _controller(repos, fetched);
    addTearDown(controller.dispose);

    await _pump(tester, controller);

    // Turn beta on.
    await tester.tap(find.byKey(const ValueKey('updates-beta-toggle')));
    await tester.pumpAndSettle();
    expect(controller.betaChannel, isTrue);
    expect(_switch(tester, 'updates-beta-toggle').value, isTrue);
    expect(await repos.settings.get('update_beta_channel'), isTrue);

    // Now a manual check fetches the beta channel.
    await tester.tap(find.byKey(const ValueKey('updates-check-now')));
    await tester.pumpAndSettle();
    expect(fetched.last, UpdateChannel.beta);

    // Turn beta back off → checks return to stable.
    await tester.tap(find.byKey(const ValueKey('updates-beta-toggle')));
    await tester.pumpAndSettle();
    expect(await repos.settings.get('update_beta_channel'), isFalse);
    await tester.tap(find.byKey(const ValueKey('updates-check-now')));
    await tester.pumpAndSettle();
    expect(fetched.last, UpdateChannel.stable);
  });

  testWidgets('auto-check opt-in persists', (tester) async {
    final repos = openTestRepositories();
    final fetched = <UpdateChannel>[];
    final controller = _controller(repos, fetched);
    addTearDown(controller.dispose);

    await _pump(tester, controller);
    await tester.tap(find.byKey(const ValueKey('updates-auto-toggle')));
    await tester.pumpAndSettle();

    expect(controller.autoCheck, isTrue);
    expect(await repos.settings.get('update_auto_check'), isTrue);
  });

  testWidgets('a fresh controller loads persisted prefs', (tester) async {
    final repos = openTestRepositories();
    await repos.settings.set('update_beta_channel', true);
    await repos.settings.set('update_auto_check', true);

    final controller = _controller(repos, <UpdateChannel>[]);
    addTearDown(controller.dispose);
    await _pump(tester, controller);

    expect(_switch(tester, 'updates-beta-toggle').value, isTrue);
    expect(_switch(tester, 'updates-auto-toggle').value, isTrue);
    expect(controller.channel, UpdateChannel.beta);
  });

  testWidgets('maybeAutoCheck only checks when auto-check is on', (
    tester,
  ) async {
    // Auto off → no fetch.
    final reposOff = openTestRepositories();
    final fetchedOff = <UpdateChannel>[];
    final off = _controller(reposOff, fetchedOff);
    addTearDown(off.dispose);
    await off.load();
    await off.maybeAutoCheck();
    expect(fetchedOff, isEmpty);

    // Auto on → one fetch on the persisted channel.
    final reposOn = openTestRepositories();
    await reposOn.settings.set('update_auto_check', true);
    final fetchedOn = <UpdateChannel>[];
    final on = _controller(reposOn, fetchedOn);
    addTearDown(on.dispose);
    await on.load();
    await on.maybeAutoCheck();
    expect(fetchedOn, [UpdateChannel.stable]);
  });

  group('assisted download affordance (ADR-002 "Stage 1.5")', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('settings_dl_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    UpdateController build(
      CompendiumRepositories repos, {
      required UpdatePlatform platform,
      String platformWire = 'linux',
      String arch = 'x64',
      ArtifactDownloader? downloader,
      ArtifactVerifier? verifier,
      ArtifactHandoff? handoff,
    }) {
      final body =
          '''
{
  "manifestSchemaVersion": 1,
  "channel": "stable",
  "version": "0.2.0",
  "releaseNotesUrl": "https://github.com/ibanner56/CallersCompendium/releases/tag/v0.2.0",
  "pubDate": "2026-08-01T00:00:00Z",
  "artifacts": [
    {"platform": "$platformWire", "arch": "$arch", "url": "https://example.com/a.dmg", "sha256": "abcd", "size": 4}
  ]
}
''';
      return UpdateController(
        repos.settings,
        service: UpdateService(
          fetcher: (channel, {http.Client? client}) async => utf8.encode(body),
          signatureFetcher: (channel, {http.Client? client}) async => "sig",
          signatureVerifier: (bytes, sig) async => true,
        ),
        currentVersion: SemVer.tryParse('0.1.0'),
        platform: platform,
        arch: platform == UpdatePlatform.android
            ? UpdateArch.universal
            : UpdateArch.x64,
        downloader:
            downloader ??
            (
              artifact, {
              required destination,
              client,
              onProgress,
              cancelToken,
            }) async => DownloadOutcome.success(destination),
        verifier: verifier ?? (file, expected) async => true,
        handoff: handoff ?? (file, platform) async => HandoffResult.launched,
        macosDestinationPicker: (artifact) async =>
            File('${tempDir.path}/macos-update.dmg'),
        temporaryDirectoryProvider: () async => tempDir,
      );
    }

    testWidgets('desktop offers a download tile once an update is found', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final controller = build(repos, platform: UpdatePlatform.linux);
      addTearDown(controller.dispose);

      await _pump(tester, controller);
      // No update found yet → no download tile.
      expect(find.byKey(const ValueKey('updates-download')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('updates-check-now')));
      await tester.pumpAndSettle();

      expect(controller.canAssistDownload, isTrue);
      expect(find.byKey(const ValueKey('updates-download')), findsOneWidget);
    });

    testWidgets('a running download has a Cancel row that keeps room for its '
        'text', (tester) async {
      final repos = openTestRepositories();
      final finish = Completer<DownloadOutcome>();
      final controller = build(
        repos,
        platform: UpdatePlatform.linux,
        downloader:
            (
              artifact, {
              required destination,
              client,
              onProgress,
              cancelToken,
            }) => finish.future,
      );
      addTearDown(controller.dispose);

      await _pump(tester, controller);
      await tester.tap(find.byKey(const ValueKey('updates-check-now')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('updates-download')));
      await tester.pump();

      final cancel = find.byKey(const ValueKey('updates-download-cancel'));
      await pumpUntilFound(tester, cancel);
      expect(
        find.ancestor(of: cancel, matching: find.byType(TextActionTile)),
        findsOneWidget,
      );
      finish.complete(DownloadOutcome.success(File('unused')));
      await tester.pumpAndSettle();
    });

    testWidgets('mobile never offers the download tile (link only)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final controller = build(
        repos,
        platform: UpdatePlatform.android,
        platformWire: 'android',
        arch: 'universal',
      );
      addTearDown(controller.dispose);

      await _pump(tester, controller);
      await tester.tap(find.byKey(const ValueKey('updates-check-now')));
      await tester.pumpAndSettle();

      expect(controller.foundUpdate, isNotNull);
      expect(controller.canAssistDownload, isFalse);
      expect(find.byKey(const ValueKey('updates-download')), findsNothing);
    });

    testWidgets('macOS settings asks before opening the verified disk image', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final controller = build(
        repos,
        platform: UpdatePlatform.macos,
        platformWire: 'macos',
        arch: 'universal',
      );
      addTearDown(controller.dispose);

      await _pump(tester, controller);
      await tester.tap(find.byKey(const ValueKey('updates-check-now')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('updates-download')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.byKey(const ValueKey('update-macos-ready-dialog')),
        findsOneWidget,
      );
    });

    testWidgets('a verify failure surfaces a clear error in Settings', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final controller = build(
        repos,
        platform: UpdatePlatform.linux,
        verifier: (file, expected) async => false,
      );
      addTearDown(controller.dispose);

      await _pump(tester, controller);
      await tester.tap(find.byKey(const ValueKey('updates-check-now')));
      await tester.pumpAndSettle();

      await tester.runAsync(controller.startAssistedDownload);
      await tester.pumpAndSettle();

      expect(controller.downloadStatus, AssistedDownloadStatus.failed);
      expect(
        find.byKey(const ValueKey('updates-download-error')),
        findsOneWidget,
      );
    });

    testWidgets('the failure text follows the app language (#1396)', (
      tester,
    ) async {
      final repos = openTestRepositories();
      final controller = build(
        repos,
        platform: UpdatePlatform.linux,
        verifier: (file, expected) async => false,
      );
      addTearDown(controller.dispose);
      final ja = await AppLocalizations.delegate.load(const Locale('ja'));
      final en = await AppLocalizations.delegate.load(const Locale('en'));

      await _pump(tester, controller, locale: const Locale('ja'));
      await tester.tap(find.byKey(const ValueKey('updates-check-now')));
      await tester.pumpAndSettle();
      await tester.runAsync(controller.startAssistedDownload);
      await tester.pumpAndSettle();

      final shown = tester.widget<Text>(
        find.byKey(const ValueKey('updates-download-error')),
      );
      expect(shown.data, ja.updateDownloadFailureChecksumMismatch);
      expect(shown.data, isNot(en.updateDownloadFailureChecksumMismatch));
    });
  });
}
