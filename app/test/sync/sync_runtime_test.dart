import 'package:compendium_app/src/screens/settings/settings_keys.dart';
import 'package:compendium_app/src/sync/sync_runtime.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../support/test_repositories.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late CompendiumRepositories repos;

  setUp(() => repos = openTestRepositories());

  group('resolveSyncDeviceId (spec §3.3)', () {
    test('mints and persists a well-formed identifier when none is '
        'stored', () async {
      final minted = await resolveSyncDeviceId(repos.settings);

      expect(minted, matches(RegExp(r'^[A-Za-z0-9_-]{24}$')));
      expect(await repos.settings.get(kSyncDeviceIdKey), minted);
    });

    test('announces a mint, and only a '
        'mint', () async {
      final observed = <Object?>[];
      await resolveSyncDeviceId(
        repos.settings,
        beforeMint: () => observed.add('mint'),
      );
      await resolveSyncDeviceId(
        repos.settings,
        beforeMint: () => observed.add('reuse'),
      );

      expect(observed, ['mint']);
    });

    test('returns the stored identifier unchanged while one exists', () async {
      await repos.settings.set(kSyncDeviceIdKey, 'device_1');

      expect(await resolveSyncDeviceId(repos.settings), 'device_1');
      expect(await repos.settings.get(kSyncDeviceIdKey), 'device_1');
    });

    test('mints a different identifier once the stored one is '
        'removed', () async {
      final first = await resolveSyncDeviceId(repos.settings);
      await repos.settings.remove(kSyncDeviceIdKey, permanent: true);

      final second = await resolveSyncDeviceId(repos.settings);

      expect(
        second,
        isNot(first),
        reason:
            'a new attachment must not be linkable to the previous one '
            'through its device ID',
      );
    });

    test('refuses a stored value that is not an identifier rather than '
        'replacing it', () async {
      for (final invalid in <Object>['', 'has space', 42]) {
        await repos.settings.set(kSyncDeviceIdKey, invalid);
        await expectLater(
          resolveSyncDeviceId(repos.settings),
          throwsFormatException,
          reason: '$invalid',
        );
        expect(await repos.settings.get(kSyncDeviceIdKey), invalid);
      }
    });
  });

  group('upgradeBorrowedTwinsAfterSyncApply (ADR-010 §4.6)', () {
    final circle = Figure(
      move: 'circle',
      params: const {'direction': 'left', 'beats': 8},
    );
    final created = DateTime.utc(2026, 1, 1);

    Future<void> writePeerDance() => repos.dances.writeFromSync(
      Dance(
        id: 'e',
        title: 'English',
        form: DanceForm.ecd,
        figures: [circle],
        createdAt: created,
        updatedAt: created,
      ),
    );

    Future<Dance> stored() async => (await repos.dances.getById('e'))!;

    String move(Dance dance) =>
        (dance.figuresSource as DecodedFigures).figures.single.move;

    test('upgrades a dance a pass applied, as a stamped edit', () async {
      // Control: the contra circle has a full twin in English dances.
      expect(
        shippedCounterparts.fullTwin(circle, DanceForm.ecd)?.move,
        'ecd_circle',
      );
      await writePeerDance();
      expect(move(await stored()), 'circle');

      // Through the handler the production coordinator hands the sync
      // worker, which also tells the controller and invalidates first.
      var told = 0;
      await syncAppliedKindsHandler(repos, beforeInvalidation: () => told++)({
        SyncRecordKind.dance,
      });
      expect(told, 1);
      expect(move(await stored()), 'ecd_circle');
      // One tick past the body it rewrote, so a later human edit still wins.
      expect((await stored()).updatedAt, created.add(storedTimestampTick));
    });

    test('logs a dance it cannot write, and still upgrades the rest', () async {
      final sink = _RecordingSink();
      installCaughtErrorLog(sink);
      addTearDown(resetCaughtErrorLogForTesting);
      final level = await repos.difficultyLevels.createCustom(
        label: 'Challenge',
        position: 9,
      );
      await repos.dances.writeFromSync(
        Dance(
          id: 'blocked',
          title: 'Blocked',
          form: DanceForm.ecd,
          figures: [circle],
          difficultyLevelId: level.id,
          createdAt: created,
          updatedAt: created,
        ),
      );
      await writePeerDance();
      // The level is tombstoned under the live dance, so writing it throws.
      await repos.db.customUpdate(
        'UPDATE difficulty_levels SET deleted_at = ? WHERE id = ?',
        variables: [
          Variable<int>(DateTime.utc(2026, 5).millisecondsSinceEpoch ~/ 1000),
          Variable<String>(level.id),
        ],
      );

      final changed = await upgradeBorrowedTwinsAfterSyncApply(repos, {
        SyncRecordKind.dance,
      });
      expect(changed, 1);
      expect(move(await stored()), 'ecd_circle');
      expect(sink.sources, ['sync_runtime.upgradeBorrowedTwinsAfterSyncApply']);
    });

    test('leaves alone a dance whose same-second choice is waiting', () async {
      await writePeerDance();
      await repos.syncLocal.enqueueReview(
        kind: SyncRecordKind.dance,
        recordId: 'e',
        counterpartId: 'theirs',
        reason: syncConflictChoiceReason,
        candidateBlob: '',
        candidateHash: 'theirs',
        queuedAt: created,
      );
      await syncAppliedKindsHandler(repos)({SyncRecordKind.dance});
      expect(move(await stored()), 'circle');
      expect((await stored()).updatedAt, created);

      // Control: once nothing waits, the same call upgrades it.
      await repos.syncLocal.deleteReview(
        kind: SyncRecordKind.dance,
        recordId: 'e',
        counterpartId: 'theirs',
      );
      await syncAppliedKindsHandler(repos)({SyncRecordKind.dance});
      expect(move(await stored()), 'ecd_circle');
    });

    test('does nothing after a pass that applied no dance', () async {
      await writePeerDance();
      final changed = await upgradeBorrowedTwinsAfterSyncApply(repos, {
        SyncRecordKind.tag,
        SyncRecordKind.setting,
      });
      expect(changed, 0);
      expect(move(await stored()), 'circle');
      expect((await stored()).updatedAt, created);
    });
  });
}

class _RecordingSink implements CrashLogSink {
  final List<String> sources = [];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      sources.add(source);
}
