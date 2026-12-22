import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

final _baseTime = DateTime.utc(2026, 7, 15, 12);

extension on SyncRecordBlob {
  SyncRecordAddress get address => (kind: kind, recordId: id);
}

void main() {
  const engine = SyncMergeEngine();

  test('covers the total baseline table, including both-side absence', () {
    final baselineBlob = _setting('theme_mode', 'baseline');
    final changedLocal = _setting('theme_mode', 'local', seconds: 1);
    final remote = _setting('theme_mode', 'remote', seconds: 2);
    final absentAddress = _dance('absent', 'absent').address;

    final plan = engine.plan(
      local: {
        baselineBlob.address: SyncMergeCandidate.fromBlob(changedLocal),
        absentAddress: null,
        _dance(
          'baseline-absent-local',
          'local',
        ).address: SyncMergeCandidate.fromBlob(
          _dance('baseline-absent-local', 'local'),
        ),
      },
      baseline: {
        baselineBlob.address: SyncBaselineEntry(
          kind: baselineBlob.kind,
          recordId: baselineBlob.id,
          wireHash: SyncMergeCandidate.fromBlob(baselineBlob).wireHash,
        ),
        absentAddress: const SyncBaselineEntry(
          kind: SyncRecordKind.dance,
          recordId: 'absent',
          wireHash: 'baseline-hash',
        ),
        _dance('local-absent', 'baseline').address: const SyncBaselineEntry(
          kind: SyncRecordKind.dance,
          recordId: 'local-absent',
          wireHash: 'baseline-hash',
        ),
      },
      peers: [
        {
          baselineBlob.address: SyncMergeCandidate.fromBlob(remote),
          _dance('local-absent', 'peer').address: SyncMergeCandidate.fromBlob(
            _dance('local-absent', 'peer'),
          ),
        },
        {
          _dance(
            'baseline-absent-remote',
            'peer',
          ).address: SyncMergeCandidate.fromBlob(
            _dance('baseline-absent-remote', 'peer'),
          ),
        },
      ],
    );

    expect(
      plan.decisions.firstWhere((d) => d.address == absentAddress).action,
      SyncMergeAction.dropBaseline,
    );
    expect(
      plan.decisions
          .firstWhere(
            (d) => d.address == _dance('local-absent', 'baseline').address,
          )
          .action,
      SyncMergeAction.download,
    );
    expect(
      plan.decisions
          .firstWhere((d) => d.address == baselineBlob.address)
          .action,
      SyncMergeAction.download,
    );
    expect(
      plan.decisions
          .firstWhere(
            (d) =>
                d.address == _dance('baseline-absent-local', 'local').address,
          )
          .action,
      SyncMergeAction.upload,
    );
    expect(
      plan.decisions
          .firstWhere(
            (d) =>
                d.address == _dance('baseline-absent-remote', 'peer').address,
          )
          .action,
      SyncMergeAction.download,
    );
  });

  test('keeps same UUIDs in different kinds independent', () {
    final setting = _setting('theme_mode', 'setting');
    final dance = _dance('theme_mode', 'dance');
    final plan = engine.plan(
      local: {
        setting.address: SyncMergeCandidate.fromBlob(setting),
        dance.address: SyncMergeCandidate.fromBlob(dance),
      },
      baseline: const {},
      peers: const [{}],
    );

    expect(plan.decisions, hasLength(2));
    expect(plan.decisions.map((decision) => decision.address.kind).toSet(), {
      SyncRecordKind.setting,
      SyncRecordKind.dance,
    });
  });

  group('equal updatedAt with differing bodies (§6.3)', () {
    SyncBaselineEntry agreedOn(SyncRecordBlob blob) => SyncBaselineEntry(
      kind: blob.kind,
      recordId: blob.id,
      wireHash: SyncMergeCandidate.fromBlob(blob).wireHash,
    );

    test('hands the choice to the user and applies neither body', () {
      final local = _setting('theme_mode', 'local');
      final remote = _setting('theme_mode', 'remote');
      final plan = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: {local.address: agreedOn(local)},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote, peerId: 'p')},
        ],
      );

      final decision = plan.decisions.single;
      expect(decision.action, SyncMergeAction.review);
      expect(decision.winner, isNull);
      expect(plan.downloads, isEmpty);
      expect(plan.uploads, isEmpty);
      expect(
        plan.reports,
        isEmpty,
        reason: 'a queued choice replaces the per-pass report',
      );
      expect(decision.conflict!.local!.blob.body['value'], 'local');
      expect(decision.conflict!.candidates.map((c) => c.blob.body['value']), [
        'remote',
      ]);
    });

    test('is a review from both sides, so the choice is offered on either '
        'device', () {
      final left = _setting('theme_mode', 'left');
      final right = _setting('theme_mode', 'right');
      SyncMergeDecision decide(SyncRecordBlob mine, SyncRecordBlob theirs) =>
          engine
              .plan(
                local: {mine.address: SyncMergeCandidate.fromBlob(mine)},
                baseline: const {},
                peers: [
                  {theirs.address: SyncMergeCandidate.fromBlob(theirs)},
                ],
              )
              .decisions
              .single;

      expect(decide(left, right).action, SyncMergeAction.review);
      expect(decide(right, left).action, SyncMergeAction.review);
    });

    test('offers each distinct body once, however many peers hold it', () {
      final local = _setting('theme_mode', 'local');
      final remote = _setting('theme_mode', 'remote');
      final plan = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: const {},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote, peerId: 'a')},
          {remote.address: SyncMergeCandidate.fromBlob(remote, peerId: 'b')},
        ],
      );

      expect(plan.decisions.single.conflict!.candidates, hasLength(1));
    });

    test('a tie between two peers offers both even when this device holds '
        'nothing', () {
      final left = _setting('theme_mode', 'left');
      final right = _setting('theme_mode', 'right');
      final plan = engine.plan(
        local: const {},
        baseline: const {},
        peers: [
          {left.address: SyncMergeCandidate.fromBlob(left)},
          {right.address: SyncMergeCandidate.fromBlob(right)},
        ],
      );

      final decision = plan.decisions.single;
      expect(decision.action, SyncMergeAction.review);
      expect(decision.conflict!.local, isNull);
      expect(
        decision.conflict!.candidates.map((c) => c.blob.body['value']).toSet(),
        {'left', 'right'},
      );
    });

    test('a tie between tombstones stays a report: there is nothing to '
        'choose between', () {
      final local = _setting('theme_mode', 'local', deleted: true);
      final remote = _setting('theme_mode', 'remote', deleted: true);
      final plan = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: const {},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote)},
        ],
      );

      expect(plan.decisions.single.action, SyncMergeAction.report);
      expect(plan.reports.single.code, SyncReportCode.equalUpdatedAt);
    });

    test('converges once either device decides, with the decision stamped '
        'past the tie', () {
      final address = _setting('theme_mode', 'x').address;
      final left = _SimulatedDevice(
        'left',
        SyncMergeCandidate.fromBlob(_setting('theme_mode', 'left')),
      );
      final right = _SimulatedDevice(
        'right',
        SyncMergeCandidate.fromBlob(_setting('theme_mode', 'right')),
      );
      final devices = [left, right];
      _runSimulatedPass(left, devices);
      _runSimulatedPass(right, devices);
      expect(left.local[address]!.blob.body['value'], 'left');
      expect(right.local[address]!.blob.body['value'], 'right');

      // The user keeps the right-hand version on the left device: storage
      // writes it one tick past the tied stamp.
      final decided = SyncMergeCandidate.fromBlob(
        _setting('theme_mode', 'right', seconds: 1),
      );
      left.local[address] = decided;
      left.manifest[address] = decided;

      for (var round = 0; round < 2; round++) {
        for (final device in devices) {
          _runSimulatedPass(device, devices);
        }
      }
      _expectConverged(devices, address, 'right');
    });
  });

  group('an equal-updatedAt tie with nothing the user is shown differing', () {
    SyncRecordBlob record(
      SyncRecordKind kind,
      String id,
      Map<String, Object?> body,
    ) => SyncRecordBlob(
      kind: kind,
      id: id,
      updatedAt: _baseTime,
      deletedAt: null,
      existenceAt: _baseTime,
      body: {'id': id, ...body},
    );

    SyncMergeDecision decide(
      SyncRecordBlob mine,
      SyncRecordBlob theirs, {
      Map<SyncRecordKind, Map<String, String>> aliases = const {},
    }) => engine
        .plan(
          local: {mine.address: SyncMergeCandidate.fromBlob(mine)},
          baseline: const {},
          // Filed under this device's address, as the coordinator files a
          // copy whose id was merged away.
          peers: [
            {mine.address: SyncMergeCandidate.fromBlob(theirs, peerId: 'p')},
          ],
          aliases: aliases,
        )
        .decisions
        .single;

    const mergedAway = {
      SyncRecordKind.choreographer: {'c2': 'c1'},
    };

    group('differing in a field only a newer version syncs (spec §6.7)', () {
      // This build can neither show nor judge the difference, so it neither
      // asks its user nor settles the tie — the settled copy could be the one
      // without the newer field, and every device would keep it. It stands
      // aside and leaves the choice to a device that understands the field.
      SyncMergePlan plan(SyncRecordBlob mine, SyncRecordBlob theirs) =>
          engine.plan(
            local: {mine.address: SyncMergeCandidate.fromBlob(mine)},
            baseline: const {},
            peers: [
              {mine.address: SyncMergeCandidate.fromBlob(theirs, peerId: 'p')},
            ],
          );

      test('stands aside: a report, no winner and no review', () {
        final mine = record(SyncRecordKind.tag, 't1', {
          'name': 'Tag',
          'color': null,
          'addedLater': 'one',
        });
        final theirs = record(SyncRecordKind.tag, 't1', {
          'name': 'Tag',
          'color': null,
          'addedLater': 'two',
        });

        final result = plan(mine, theirs);

        expect(result.decisions.single.action, SyncMergeAction.report);
        expect(result.reports.single.code, SyncReportCode.newerRecordFields);
        expect(result.reports.single.recordId, 't1');
      });

      test('stands aside even where the copies also differ in a field this '
          'build hides', () {
        Map<String, Object?> provenance(String importedAt) => {
          'source': 'contradb',
          'externalId': null,
          'importedAt': importedAt,
          'permission': null,
          'license': null,
          'sourceVersion': null,
        };
        final mine = _danceCandidate(
          'd1',
          'Same',
          provenance: provenance('2026-01-01T00:00:00.000Z'),
        ).blob;
        final theirs = _danceCandidate(
          'd1',
          'Same',
          provenance: {
            ...provenance('2026-02-01T00:00:00.000Z'),
            'handedness': 'left',
          },
        ).blob;

        final result = plan(mine, theirs);

        expect(result.decisions.single.action, SyncMergeAction.report);
        expect(result.reports.single.code, SyncReportCode.newerRecordFields);
      });

      test('a kind with no visible-field list does not ask over it either', () {
        // A field this build does not sync counted as shown for kinds with no
        // list of shown fields; it must not reach a review its user cannot
        // read.
        final mine = record(SyncRecordKind.difficultyLevel, 'l1', {
          'label': 'Easy',
          'position': 0,
          'addedLater': 1,
        });
        final theirs = record(SyncRecordKind.difficultyLevel, 'l1', {
          'label': 'Easy',
          'position': 0,
          'addedLater': 2,
        });

        final result = plan(mine, theirs);

        expect(result.decisions.single.action, SyncMergeAction.report);
        expect(result.reports.single.code, SyncReportCode.newerRecordFields);
      });

      test('still asks when a field this build shows differs too', () {
        final mine = record(SyncRecordKind.tag, 't1', {
          'name': 'Mine',
          'color': null,
          'addedLater': 'one',
        });
        final theirs = record(SyncRecordKind.tag, 't1', {
          'name': 'Theirs',
          'color': null,
          'addedLater': 'two',
        });

        final result = plan(mine, theirs);

        expect(result.decisions.single.conflict, isNotNull);
      });
    });

    test('is not asked, and downloads nothing, when the copies differ only '
        'in their own id', () {
      // Several names, so the outcome cannot hang on how two hashes order:
      // downloading the other copy would only store this one again, and the
      // tie would return on every pass.
      for (final name in [
        'Seth Tepfer',
        'David Smukler',
        'Mary Devlin',
        'Bob Isaacs',
        'Cary Ravitz',
        'Don Flaherty',
        'Rick Mohr',
        'Gene Hubert',
      ]) {
        final mine = record(SyncRecordKind.choreographer, 'c1', {'name': name});
        final theirs = record(SyncRecordKind.choreographer, 'c2', {
          'name': name,
        });

        final decision = decide(mine, theirs, aliases: mergedAway);

        expect(decision.action, SyncMergeAction.upload, reason: name);
        expect(
          decision.winner!.wireHash,
          SyncMergeCandidate.fromBlob(mine).wireHash,
          reason: name,
        );
      }
    });

    test('is not asked when a reference differs only by a merged-away id, '
        'and is asked without the alias', () {
      final mine = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'authorIds': ['c1'],
      });
      final theirs = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'authorIds': ['c2'],
      });

      final decision = decide(mine, theirs, aliases: mergedAway);
      // The same content: this device's copy stands and is published.
      expect(decision.action, SyncMergeAction.upload);
      expect(
        decision.winner!.wireHash,
        SyncMergeCandidate.fromBlob(mine).wireHash,
      );
      expect(decide(mine, theirs).action, SyncMergeAction.review);
    });

    test('is settled the same way on both devices when only a field the '
        'user is not shown differs', () {
      Map<String, Object?> provenance(String importedAt) => {
        'source': 'contradb',
        'externalId': '42',
        'importedAt': importedAt,
        'license': 'CC BY',
      };
      final address = _dance('d1', 'x').address;
      final left = _SimulatedDevice(
        'left',
        SyncMergeCandidate.fromBlob(
          record(SyncRecordKind.dance, 'd1', {
            'title': 'Hey Day',
            'provenance': provenance('2026-01-01T00:00:00.000Z'),
          }),
        ),
      );
      final right = _SimulatedDevice(
        'right',
        SyncMergeCandidate.fromBlob(
          record(SyncRecordKind.dance, 'd1', {
            'title': 'Hey Day',
            'provenance': provenance('2026-02-01T00:00:00.000Z'),
          }),
        ),
      );
      final devices = [left, right];

      for (var round = 0; round < 2; round++) {
        for (final device in devices) {
          final plan = const SyncMergeEngine().plan(
            local: device.local,
            baseline: device.baseline,
            peers: [
              for (final peer in devices)
                if (peer != device) peer.manifest,
            ],
          );
          expect(plan.reviews, isEmpty);
          expect(plan.reports, isEmpty);
          _runSimulatedPass(device, devices);
        }
      }

      expect(
        devices.map((device) => device.manifest[address]!.wireHash).toSet(),
        hasLength(1),
      );
    });

    test('is not asked when a merged-away reference and a field the user '
        'is not shown both differ', () {
      final mine = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'authorIds': ['c1'],
        'provenance': {'source': 'contradb', 'importedAt': '2026-01-01'},
      });
      final theirs = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'authorIds': ['c2'],
        'provenance': {'source': 'contradb', 'importedAt': '2026-02-01'},
      });

      final decision = decide(mine, theirs, aliases: mergedAway);
      // Settled, one way or the other by content hash, with a winner that
      // cites the surviving record.
      expect(
        decision.action,
        anyOf(SyncMergeAction.upload, SyncMergeAction.download),
      );
      expect(decision.winner!.blob.body['authorIds'], ['c1']);
    });

    test('settles on the surviving id even where this device\'s copy still '
        'names the merged-away one', () {
      // This device's copy is filed under c1 but still names c2; another
      // device's copy of the same content is already under c1.
      final mine = record(SyncRecordKind.choreographer, 'c2', {
        'name': 'Seth Tepfer',
      });
      final theirs = record(SyncRecordKind.choreographer, 'c1', {
        'name': 'Seth Tepfer',
      });
      const address = (kind: SyncRecordKind.choreographer, recordId: 'c1');

      final decision = engine
          .plan(
            local: {address: SyncMergeCandidate.fromBlob(mine)},
            baseline: const {},
            peers: [
              {address: SyncMergeCandidate.fromBlob(theirs, peerId: 'p')},
            ],
            aliases: mergedAway,
          )
          .decisions
          .single;

      expect(decision.action, SyncMergeAction.download);
      expect(decision.winner!.blob.id, 'c1');
    });

    test('is not asked when entries differ only in their own ids, or slots '
        'only in how they are numbered', () {
      Map<String, Object?> link(String id) => {
        'id': id,
        'kind': 'video',
        'label': 'Walkthrough',
        'url': 'https://example.test/v',
        'targetDanceId': null,
        'transitive': false,
      };
      expect(
        decide(
          record(SyncRecordKind.dance, 'd1', {
            'title': 'Hey Day',
            'links': [link('l1')],
          }),
          record(SyncRecordKind.dance, 'd1', {
            'title': 'Hey Day',
            'links': [link('l2')],
          }),
        ).action,
        SyncMergeAction.upload,
      );

      Map<String, Object?> slot(String id, int position, String text) => {
        'id': id,
        'position': position,
        'text': text,
        'danceId': null,
        'isAlt': false,
      };
      SyncRecordBlob program(List<Map<String, Object?>> slots) => record(
        SyncRecordKind.program,
        'p1',
        {'title': 'Saturday', 'slots': slots},
      );
      final mine = program([slot('s1', 0, 'A'), slot('s2', 1, 'B')]);

      expect(
        decide(
          mine,
          // Listed in another order, ids and numbers different: the same
          // program as the comparison shows it.
          program([slot('t2', 5, 'B'), slot('t1', 3, 'A')]),
        ).action,
        SyncMergeAction.upload,
      );
      expect(
        decide(mine, program([slot('s1', 1, 'A'), slot('s2', 0, 'B')])).action,
        SyncMergeAction.review,
        reason: 'the order of the slots is shown',
      );
      expect(
        decide(
          record(SyncRecordKind.dance, 'd1', {
            'title': 'Hey Day',
            'links': [link('l1')],
          }),
          record(SyncRecordKind.dance, 'd1', {
            'title': 'Hey Day',
            'links': [
              {...link('l1'), 'url': 'https://example.test/w'},
            ],
          }),
        ).action,
        SyncMergeAction.review,
        reason: "a link's destination is shown",
      );
    });

    test("is not asked when a link's or a slot's dance differs only by a "
        'merged-away dance id', () {
      const deduped = {
        SyncRecordKind.dance: {'d9': 'd2'},
      };
      Map<String, Object?> link(String target) => {
        'id': 'l1',
        'kind': 'link',
        'label': null,
        'url': null,
        'targetDanceId': target,
        'transitive': true,
      };
      final mine = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'links': [link('d2')],
      });
      final theirs = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'links': [link('d9')],
      });
      expect(
        decide(mine, theirs, aliases: deduped).action,
        SyncMergeAction.upload,
      );
      expect(decide(mine, theirs).action, SyncMergeAction.review);

      Map<String, Object?> slot(String dance) => {
        'id': 's1',
        'position': 0,
        'danceId': dance,
        'text': null,
      };
      final myProgram = record(SyncRecordKind.program, 'p1', {
        'title': 'Saturday',
        'slots': [slot('d2')],
      });
      final theirProgram = record(SyncRecordKind.program, 'p1', {
        'title': 'Saturday',
        'slots': [slot('d9')],
      });
      expect(
        decide(myProgram, theirProgram, aliases: deduped).action,
        SyncMergeAction.upload,
      );
      expect(decide(myProgram, theirProgram).action, SyncMergeAction.review);
    });

    test('is still asked when a field the user is shown differs', () {
      final mine = record(SyncRecordKind.choreographer, 'c1', {
        'name': 'Seth Tepfer',
        'notes': 'here',
      });
      final theirs = record(SyncRecordKind.choreographer, 'c2', {
        'name': 'Seth Tepfer',
        'notes': 'there',
      });

      expect(
        decide(mine, theirs, aliases: mergedAway).action,
        SyncMergeAction.review,
      );
    });

    test("is still asked when a dance's import source differs, which its "
        'page shows', () {
      final mine = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'provenance': {'source': 'contradb'},
      });
      final theirs = record(SyncRecordKind.dance, 'd1', {
        'title': 'Hey Day',
        'provenance': {'source': 'callersbox'},
      });

      expect(decide(mine, theirs).action, SyncMergeAction.review);
    });

    test(
      'offers only the versions that look different from this device\'s',
      () {
        final mine = record(SyncRecordKind.choreographer, 'c1', {
          'name': 'Seth Tepfer',
        });
        final lookalike = record(SyncRecordKind.choreographer, 'c2', {
          'name': 'Seth Tepfer',
        });
        final different = record(SyncRecordKind.choreographer, 'c1', {
          'name': 'Seth Tepfer',
          'notes': 'there',
        });
        final decision = engine
            .plan(
              local: {mine.address: SyncMergeCandidate.fromBlob(mine)},
              baseline: const {},
              peers: [
                {mine.address: SyncMergeCandidate.fromBlob(lookalike)},
                {mine.address: SyncMergeCandidate.fromBlob(different)},
              ],
              aliases: mergedAway,
            )
            .decisions
            .single;

        expect(decision.action, SyncMergeAction.review);
        expect(decision.conflict!.candidates.map((c) => c.blob.body['notes']), [
          'there',
        ]);
      },
    );
  });

  group('whole-collection settings (ADR-004, Consequences)', () {
    SyncBaselineEntry agreedOn(SyncRecordBlob blob) => SyncBaselineEntry(
      kind: blob.kind,
      recordId: blob.id,
      wireHash: SyncMergeCandidate.fromBlob(blob).wireHash,
    );

    for (final key in syncWholeCollectionSettingKeys) {
      test('$key: changed on both devices goes to review even when one '
          'edit is newer', () {
        final agreed = _setting(key, 'agreed');
        final local = _setting(key, 'local set', seconds: 1);
        final remote = _setting(key, 'remote set', seconds: 2);
        final plan = engine.plan(
          local: {local.address: SyncMergeCandidate.fromBlob(local)},
          baseline: {agreed.address: agreedOn(agreed)},
          peers: [
            {remote.address: SyncMergeCandidate.fromBlob(remote)},
          ],
        );

        expect(plan.decisions.single.action, SyncMergeAction.review);
        expect(plan.downloads, isEmpty);
      });
    }

    test('a version chosen against on this device is not counted as a '
        'change, so the choice ends the conflict', () {
      final agreed = _setting('custom_dialects', 'agreed');
      final decided = _setting('custom_dialects', 'chosen set', seconds: 3);
      final against = _setting('custom_dialects', 'other set', seconds: 2);
      final againstHash = SyncMergeCandidate.fromBlob(against).wireHash;
      for (final baseline in [
        {agreed.address: agreedOn(agreed)},
        const <SyncRecordAddress, SyncBaselineEntry>{},
      ]) {
        final plan = engine.plan(
          local: {decided.address: SyncMergeCandidate.fromBlob(decided)},
          baseline: baseline,
          peers: [
            {against.address: SyncMergeCandidate.fromBlob(against)},
          ],
          decidedAgainst: {
            decided.address: {againstHash},
          },
        );

        expect(plan.decisions.single.action, SyncMergeAction.upload);
      }
    });

    test('names every copy on offer that the choice does not show', () {
      final agreed = _setting('custom_dialects', 'agreed');
      final local = _setting('custom_dialects', 'local set', seconds: 1);
      final ownCopy = _setting('custom_dialects', 'local set', seconds: 2);
      final older = _setting('custom_dialects', 'remote set', seconds: 2);
      final newer = _setting('custom_dialects', 'remote set', seconds: 3);
      SyncMergeCandidate c(SyncRecordBlob blob) =>
          SyncMergeCandidate.fromBlob(blob);
      final plan = engine.plan(
        local: {local.address: c(local)},
        baseline: {agreed.address: agreedOn(agreed)},
        peers: [
          {older.address: c(older)},
          {newer.address: c(newer)},
          {ownCopy.address: c(ownCopy)},
        ],
      );

      final conflict = plan.decisions.single.conflict!;
      expect(conflict.candidates.map((x) => x.wireHash), [c(newer).wireHash]);
      expect(conflict.copies, {c(older).wireHash, c(ownCopy).wireHash});
    });

    test('a decided-against hash never drops this device\'s own copy, nor '
        'a version it was not chosen against', () {
      final agreed = _setting('custom_dialects', 'agreed');
      final local = _setting('custom_dialects', 'local set', seconds: 1);
      final remote = _setting('custom_dialects', 'remote set', seconds: 2);
      final plan = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: {agreed.address: agreedOn(agreed)},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote)},
        ],
        decidedAgainst: {
          local.address: {
            SyncMergeCandidate.fromBlob(local).wireHash,
            SyncMergeCandidate.fromBlob(agreed).wireHash,
          },
        },
      );

      expect(plan.decisions.single.action, SyncMergeAction.review);
    });

    test('two other devices that each changed the set go to review while '
        'this device still holds the agreed one', () {
      final agreed = _setting('custom_dialects', 'agreed');
      final left = _setting('custom_dialects', 'left set', seconds: 1);
      final right = _setting('custom_dialects', 'right set', seconds: 2);
      final plan = engine.plan(
        local: {agreed.address: SyncMergeCandidate.fromBlob(agreed)},
        baseline: {agreed.address: agreedOn(agreed)},
        peers: [
          {left.address: SyncMergeCandidate.fromBlob(left)},
          {right.address: SyncMergeCandidate.fromBlob(right)},
        ],
      );

      final decision = plan.decisions.single;
      expect(decision.action, SyncMergeAction.review);
      expect(
        decision.conflict!.candidates.map((c) => c.blob.body['value']).toSet(),
        {'left set', 'right set'},
      );
    });

    test('two other devices that each hold a set go to review when this '
        'device holds none', () {
      final left = _setting('custom_dialects', 'left set', seconds: 1);
      final right = _setting('custom_dialects', 'right set', seconds: 2);
      final plan = engine.plan(
        local: const {},
        baseline: const {},
        peers: [
          {left.address: SyncMergeCandidate.fromBlob(left)},
          {right.address: SyncMergeCandidate.fromBlob(right)},
        ],
      );

      expect(plan.decisions.single.action, SyncMergeAction.review);
      expect(plan.decisions.single.conflict!.local, isNull);
    });

    test('first pairing of two devices that each hold a set goes to '
        'review', () {
      final local = _setting('custom_dialects', 'local set', seconds: 5);
      final remote = _setting('custom_dialects', 'remote set', seconds: 9);
      final plan = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: const {},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote)},
        ],
        freshAttach: true,
      );

      expect(plan.decisions.single.action, SyncMergeAction.review);
    });

    test('an edit made on one device only still syncs without asking', () {
      final agreed = _setting('custom_dialects', 'agreed');
      final remote = _setting('custom_dialects', 'remote set', seconds: 2);
      final downloaded = engine.plan(
        local: {agreed.address: SyncMergeCandidate.fromBlob(agreed)},
        baseline: {agreed.address: agreedOn(agreed)},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote)},
        ],
      );
      expect(downloaded.decisions.single.action, SyncMergeAction.download);

      final local = _setting('custom_dialects', 'local set', seconds: 2);
      final uploaded = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: {agreed.address: agreedOn(agreed)},
        peers: [
          {agreed.address: SyncMergeCandidate.fromBlob(agreed)},
        ],
      );
      expect(uploaded.decisions.single.action, SyncMergeAction.upload);
    });

    test('an ordinary preference changed on both devices is still '
        'last-writer-wins', () {
      final agreed = _setting('theme_mode', 'agreed');
      final local = _setting('theme_mode', 'dark', seconds: 1);
      final remote = _setting('theme_mode', 'light', seconds: 2);
      final plan = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: {agreed.address: agreedOn(agreed)},
        peers: [
          {remote.address: SyncMergeCandidate.fromBlob(remote)},
        ],
      );

      expect(plan.decisions.single.action, SyncMergeAction.download);
      expect(plan.decisions.single.winner!.blob.body['value'], 'light');
    });
  });

  test('preserves the peer identity on a remote download winner', () {
    final remote = SyncMergeCandidate.fromBlob(
      _setting('theme_mode', 'remote'),
      peerId: 'peer-a',
    );
    final plan = engine.plan(
      local: const {},
      baseline: const {},
      peers: [
        {remote.address: remote},
      ],
    );

    final decision = plan.decisions.single;
    expect(decision.action, SyncMergeAction.download);
    expect(decision.winner?.peerId, 'peer-a');
  });

  test('guards an unequal tombstone over a baseline-absent setting', () {
    final local = _setting('theme_mode', 'local');
    final tombstone = _setting(
      'theme_mode',
      'remote',
      seconds: 1,
      deleted: true,
    );
    final plan = engine.plan(
      local: {local.address: SyncMergeCandidate.fromBlob(local)},
      baseline: const {},
      peers: [
        {tombstone.address: SyncMergeCandidate.fromBlob(tombstone)},
      ],
    );

    expect(plan.decisions.single.action, SyncMergeAction.report);
    expect(plan.reports.single.code, SyncReportCode.unseenLocalCreation);
  });

  test(
    'equal existenceAt silently chooses the tombstone and fresh attach bypasses guard',
    () {
      final local = _setting('theme_mode', 'local');
      final tombstone = _setting('theme_mode', 'local', deleted: true);
      final steadyState = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: const {},
        peers: [
          {tombstone.address: SyncMergeCandidate.fromBlob(tombstone)},
        ],
      );
      final freshAttach = engine.plan(
        local: {local.address: SyncMergeCandidate.fromBlob(local)},
        baseline: const {},
        peers: [
          {tombstone.address: SyncMergeCandidate.fromBlob(tombstone)},
        ],
        freshAttach: true,
      );

      expect(steadyState.decisions.single.action, SyncMergeAction.download);
      expect(freshAttach.decisions.single.action, SyncMergeAction.download);
      expect(steadyState.reports, isEmpty);
      expect(freshAttach.reports, isEmpty);
    },
  );

  test('fresh attach reuses shipped title normalization across clients', () {
    final pairs = [
      (
        _danceCandidate('z-nfc', 'The Résumé'),
        _danceCandidate('a-nfd', 're\u0301sume\u0301'),
      ),
      (
        _danceCandidate('z-case', 'NICE COMBINATION'),
        _danceCandidate('a-case', 'nice combination'),
      ),
      (
        _danceCandidate('z-space', 'Nice   Combination'),
        _danceCandidate('a-space', 'nice combination'),
      ),
      (
        _danceCandidate('z-punctuation', 'Nice-Combination'),
        _danceCandidate('a-punctuation', 'nice combination'),
      ),
    ];

    for (final pair in pairs) {
      final plan = planFreshAttachDedupe([pair.$1, pair.$2]);

      expect(plan.merges, hasLength(1));
      expect(plan.merges.single.winner.blob.id, startsWith('a-'));
      expect(plan.merges.single.losingIds, contains(startsWith('z-')));
      expect(plan.ambiguities, isEmpty);
    }
  });

  test('fresh attach merges copies that differ only in meter, key or '
      'improper; a newest copy that speaks for them wins, and one that '
      'cannot keeps the survivor\'s', () {
    final survivor = _danceCandidate(
      'a-survivor',
      'Shared',
      updatedSeconds: 1,
      extra: const {'meter': '3/2', 'musicalKey': 'G'},
      formationExtra: const {'improper': true},
    );

    // The newest copy holds none of the fields added after v0.10.0-beta:
    // byte for byte what that build publishes, so its silence says nothing.
    final plan = planFreshAttachDedupe([
      survivor,
      _danceCandidate('m-newest', 'Shared', updatedSeconds: 2),
    ]);
    expect(plan.ambiguities, isEmpty);
    expect(plan.merges.single.winner.blob.id, 'a-survivor');
    final kept = plan.merges.single.winner.blob.body;
    expect(kept['meter'], '3/2');
    expect(kept['musicalKey'], 'G');
    expect((kept['formation']! as Map)['improper'], isTrue);

    // A newest copy that holds one of them was written by a build that
    // knows them all, so what it leaves out it cleared.
    final cleared = planFreshAttachDedupe([
      survivor,
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {
          'alternateTitles': ['Other'],
        },
      ),
    ]).merges.single.winner.blob.body;
    expect(cleared.keys, isNot(contains('meter')));
    expect(cleared.keys, isNot(contains('musicalKey')));
    expect((cleared['formation']! as Map).keys, isNot(contains('improper')));

    final reversed = planFreshAttachDedupe([
      _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {'meter': '6/8'},
        formationExtra: const {'improper': true},
      ),
    ]).merges.single.winner.blob.body;
    expect(reversed['meter'], '6/8');
    expect((reversed['formation']! as Map)['improper'], isTrue);
  });

  test('fresh attach keeps every copy\'s other titles, and the latest '
      'copy\'s Barnes reference', () {
    // Only an English dance holds a Barnes reference.
    const ecd = {'form': 'ecd'};
    final plain = planFreshAttachDedupe([
      _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1),
      _danceCandidate('m-newest', 'Shared', updatedSeconds: 2),
    ]).merges.single.winner.blob.body;
    expect(plain.keys, isNot(contains('alternateTitles')));
    expect(plain.keys, isNot(contains('barnesReference')));

    final body = planFreshAttachDedupe([
      _danceCandidate(
        'a-survivor',
        'Shared',
        updatedSeconds: 1,
        extra: const {
          ...ecd,
          'alternateTitles': ['Monymusk'],
          'barnesReference': 'BIII p. 92',
        },
      ),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {
          ...ecd,
          'alternateTitles': ['Other', 'Monymusk'],
        },
      ),
    ]).merges.single.winner.blob.body;
    expect(body['alternateTitles'], ['Monymusk', 'Other']);
    expect(
      body.keys,
      isNot(contains('barnesReference')),
      reason: 'the newest copy has none, so the merged dance has none',
    );

    final newer = planFreshAttachDedupe([
      _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1, extra: ecd),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {...ecd, 'barnesReference': 'NiB'},
      ),
    ]).merges.single.winner.blob.body;
    expect(newer['barnesReference'], 'NiB');

    // The union keeps the bound every dance holds, so the merged body
    // decodes to itself on every device.
    final full = planFreshAttachDedupe([
      _danceCandidate(
        'a-survivor',
        'Shared',
        updatedSeconds: 1,
        extra: {
          'alternateTitles': [for (var i = 0; i < 15; i++) 'A$i'],
        },
      ),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: {
          'alternateTitles': [for (var i = 0; i < 15; i++) 'B$i'],
        },
      ),
    ]).merges.single.winner.blob.body;
    expect(full['alternateTitles'], hasLength(kMaxAlternateTitles));
  });

  test('a merge the person chose across forms keeps the English survivor\'s '
      'Barnes reference, which a newer contra copy cannot hold', () {
    final merged = mergeDanceCandidates([
      _danceCandidate(
        'a-survivor',
        'Shared',
        updatedSeconds: 1,
        extra: const {'form': 'ecd', 'barnesReference': 'BIII p. 92'},
      ),
      _danceCandidate('m-newest', 'Shared', updatedSeconds: 2),
    ]).winner.blob.body;
    expect(merged['form'], 'ecd');
    expect(merged['barnesReference'], 'BIII p. 92');
  });

  test('a merge the person chose across forms keeps the English survivor\'s '
      'improper mark, which a newer contra copy cannot hold', () {
    // The contra copy is from this build (it holds a meter), so it speaks for
    // the fields added after v0.10.0-beta; but only an English dance holds an
    // improper mark (`formHasImproperFlag`), so it says nothing about that.
    final merged = mergeDanceCandidates([
      _danceCandidate(
        'a-survivor',
        'Shared',
        updatedSeconds: 1,
        extra: const {'form': 'ecd'},
        formationExtra: const {'improper': true},
      ),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {'meter': '6/8'},
      ),
    ]).winner.blob.body;
    expect(merged['form'], 'ecd');
    expect(merged['meter'], '6/8');
    expect((merged['formation']! as Map)['improper'], isTrue);
  });

  test('fresh attach takes the latest copy\'s square fields, and a copy '
      'that leaves one out has the default', () {
    final body = planFreshAttachDedupe([
      _danceCandidate(
        'a-survivor',
        'Shared',
        updatedSeconds: 1,
        extra: const {
          'squareKind': 'break',
          'newPartner': 'corner',
          'singing': true,
          'freeForm': true,
        },
      ),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {'repeatOrder': 'other', 'repeatOrderText': 'Heads once'},
      ),
    ]).merges.single.winner.blob.body;
    expect(body['repeatOrder'], 'other');
    expect(body['repeatOrderText'], 'Heads once');
    for (final key in ['squareKind', 'newPartner', 'singing', 'freeForm']) {
      expect(
        body.keys,
        isNot(contains(key)),
        reason: 'the newest copy leaves $key at its default',
      );
    }
  });

  test('fresh attach unions interpreters as it does authors, leaves the '
      'list out when nobody is credited, and takes the latest copy\'s '
      'interpretation date', () {
    final plain = planFreshAttachDedupe([
      _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1),
      _danceCandidate('m-newest', 'Shared', updatedSeconds: 2),
    ]).merges.single.winner.blob.body;
    expect(plain.keys, isNot(contains('interpreterIds')));
    expect(plain.keys, isNot(contains('interpretedOn')));

    final body = planFreshAttachDedupe([
      _danceCandidate(
        'a-survivor',
        'Shared',
        updatedSeconds: 1,
        extra: const {
          'interpreterIds': ['p1'],
          'interpretedOn': '1985',
        },
      ),
      _danceCandidate(
        'm-newest',
        'Shared',
        updatedSeconds: 2,
        extra: const {
          'interpreterIds': ['p2', 'p1'],
        },
      ),
    ]).merges.single.winner.blob.body;
    expect(body['interpreterIds'], ['p1', 'p2']);
    expect(
      body.keys,
      isNot(contains('interpretedOn')),
      reason: 'the newest copy has no date, so the merged dance has none',
    );
  });

  group('a newest copy that holds no field added after v0.10.0-beta '
      '(pre-release audit finding MIG-05)', () {
    // Every field this build writes only when set, which no build up to
    // v0.10.0-beta writes at all (sync-spec §6.7). `alternateTitles` and
    // `interpreterIds` are evidence only: they are unioned, never taken
    // from one copy.
    const scalars = <String, Object?>{
      'meter': '3/2',
      'musicalKey': 'G',
      'interpretedOn': '1985',
      'barnesReference': 'BIII p. 92',
      'squareKind': 'break',
      'repeatOrder': 'other',
      'repeatOrderText': 'Heads once',
      'newPartner': 'other',
      'newPartnerText': 'Your opposite',
      'singing': true,
      'freeForm': true,
    };
    const ecd = {'form': 'ecd'};

    test('keeps each field from the most recent copy that has it', () {
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, ...scalars},
          formationExtra: const {'improper': true},
        ),
        _danceCandidate(
          'm-middle',
          'Shared',
          updatedSeconds: 2,
          extra: const {...ecd, 'meter': '6/8', 'singing': true},
        ),
        _danceCandidate('z-newest', 'Shared', updatedSeconds: 3, extra: ecd),
      ]).winner.blob.body;
      expect(body['meter'], '6/8', reason: 'the middle copy is more recent');
      for (final MapEntry(:key, :value) in scalars.entries) {
        if (key == 'meter') continue;
        expect(body[key], value, reason: key);
      }
      expect((body['formation']! as Map)['improper'], isTrue);
    });

    test('takes a Barnes reference only from a copy of the merged form', () {
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'barnesReference': 'BIII p. 92'},
        ),
        _danceCandidate(
          'm-middle',
          'Shared',
          updatedSeconds: 2,
          extra: const {'barnesReference': 'from a contra copy'},
        ),
        _danceCandidate('z-newest', 'Shared', updatedSeconds: 3, extra: ecd),
      ]).winner.blob.body;
      expect(body['barnesReference'], 'BIII p. 92');
    });

    test('skips a copy of another form when looking for a Barnes '
        'reference', () {
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'barnesReference': 'A'},
        ),
        _danceCandidate(
          'b-ecd',
          'Shared',
          updatedSeconds: 2,
          extra: const {...ecd, 'barnesReference': 'B'},
        ),
        _danceCandidate(
          'c-contra',
          'Shared',
          updatedSeconds: 3,
          extra: const {'barnesReference': 'C'},
        ),
        _danceCandidate('d-newest', 'Shared', updatedSeconds: 4, extra: ecd),
      ]).winner.blob.body;
      expect(body['barnesReference'], 'B');
    });

    test('any one such field in the newest copy makes it speak for all of '
        'them, so what it leaves out is cleared', () {
      final evidence = <String, Map<String, Object?>>{
        for (final MapEntry(:key, :value) in scalars.entries)
          key: {...ecd, key: value},
        'alternateTitles': const {
          ...ecd,
          'alternateTitles': ['Other'],
        },
        'interpreterIds': const {
          ...ecd,
          'interpreterIds': ['p1'],
        },
        'formation.improper': ecd,
      };
      for (final MapEntry(key: held, value: extra) in evidence.entries) {
        final body = mergeDanceCandidates([
          _danceCandidate(
            'a-survivor',
            'Shared',
            updatedSeconds: 1,
            extra: const {...ecd, ...scalars},
            formationExtra: held == 'formation.improper'
                ? const {}
                : const {'improper': true},
          ),
          _danceCandidate(
            'z-newest',
            'Shared',
            updatedSeconds: 2,
            extra: extra,
            formationExtra: held == 'formation.improper'
                ? const {'improper': true}
                : const {},
          ),
        ]).winner.blob.body;
        for (final key in scalars.keys) {
          if (key == held) continue;
          expect(
            body.keys,
            isNot(contains(key)),
            reason: 'the newest copy holds $held, so it cleared $key',
          );
        }
        if (held != 'formation.improper') {
          expect(
            (body['formation']! as Map).keys,
            isNot(contains('improper')),
            reason: 'the newest copy holds $held, so it cleared improper',
          );
        }
      }
    });
  });

  group('a tempo (#2969), which no build up to v0.11.2-beta sets', () {
    const ecd = {'form': 'ecd'};

    test('comes from the most recent copy of the merged form that holds one, '
        'even when the newest copy holds the other newer fields', () {
      // The newest copy holds a meter, so it speaks for the v0.11 fields, but
      // a build that wrote a meter may know nothing of a tempo.
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'tempo': 112},
        ),
        _danceCandidate(
          'b-middle',
          'Shared',
          updatedSeconds: 2,
          extra: const {...ecd, 'tempo': 120},
        ),
        _danceCandidate(
          'z-newest',
          'Shared',
          updatedSeconds: 3,
          extra: const {...ecd, 'meter': '3/2'},
        ),
      ]).winner.blob.body;
      expect(body['tempo'], 120);
      expect(body['meter'], '3/2');
    });

    test('skips a copy of another form', () {
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'tempo': 112},
        ),
        _danceCandidate(
          'z-contra',
          'Shared',
          updatedSeconds: 2,
          extra: const {'tempo': 132},
        ),
      ]).winner.blob.body;
      expect(body['tempo'], 112);
    });

    test('is left out when no copy of the merged form holds one', () {
      final body = mergeDanceCandidates([
        _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1, extra: ecd),
        _danceCandidate(
          'm-contra',
          'Shared',
          updatedSeconds: 2,
          extra: const {'tempo': 132},
        ),
      ]).winner.blob.body;
      expect(body.keys, isNot(contains('tempo')));
      final plain = mergeDanceCandidates([
        _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1, extra: ecd),
        _danceCandidate('z-newest', 'Shared', updatedSeconds: 2, extra: ecd),
      ]).winner.blob.body;
      expect(plain.keys, isNot(contains('tempo')));
    });
  });

  group('a stated beats per bar (#2970), which no build up to v0.11.2-beta '
      'sets', () {
    const ecd = {'form': 'ecd'};

    test('comes from the most recent copy of the merged form that holds one, '
        'even when the newest copy holds the other newer fields', () {
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'beatsPerBar': 3},
        ),
        _danceCandidate(
          'b-middle',
          'Shared',
          updatedSeconds: 2,
          extra: const {...ecd, 'beatsPerBar': 2},
        ),
        _danceCandidate(
          'z-newest',
          'Shared',
          updatedSeconds: 3,
          extra: const {...ecd, 'meter': '4/4'},
        ),
      ]).winner.blob.body;
      expect(body['beatsPerBar'], 2);
      expect(body['meter'], '4/4');
    });

    test('skips a copy of another form, and is left out when no copy of '
        'the merged form holds one', () {
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'beatsPerBar': 2},
        ),
        _danceCandidate(
          'z-contra',
          'Shared',
          updatedSeconds: 2,
          extra: const {'beatsPerBar': 3},
        ),
      ]).winner.blob.body;
      expect(body['beatsPerBar'], 2);
      final none = mergeDanceCandidates([
        _danceCandidate('a-survivor', 'Shared', updatedSeconds: 1, extra: ecd),
        _danceCandidate(
          'm-contra',
          'Shared',
          updatedSeconds: 2,
          extra: const {'beatsPerBar': 3},
        ),
      ]).winner.blob.body;
      expect(none.keys, isNot(contains('beatsPerBar')));
    });

    test('comes only from a copy with the merged phrase structure, so a '
        'review Merge of copies whose structures differ keeps them paired', () {
      // The review queue's Merge groups copies whose choreography differs,
      // so their structures can differ; the merged body keeps the survivor's.
      final body = mergeDanceCandidates([
        _danceCandidate(
          'a-survivor',
          'Shared',
          updatedSeconds: 1,
          extra: const {...ecd, 'meter': '4/4', 'phraseStructure': '4*8*4'},
        ),
        _danceCandidate(
          'z-newer',
          'Shared',
          updatedSeconds: 2,
          extra: const {...ecd, 'meter': '4/4', 'beatsPerBar': 2},
        ),
      ]).winner.blob.body;
      expect(body['phraseStructure'], '4*8*4');
      expect(body.keys, isNot(contains('beatsPerBar')));
    });
  });

  group('an English formation\'s fields (ADR-009)', () {
    const second = {
      'shape': 'longways',
      'setSize': 3,
      'improperCouples': [2],
    };
    SyncMergeCandidate copy(
      String id,
      int seconds, {
      String shape = 'threeCoupleLongways',
      String form = 'ecd',
      Map<String, Object?> formation = const {'improper': true},
    }) => _danceCandidate(
      id,
      'Shared',
      updatedSeconds: seconds,
      extra: {
        'form': form,
        'formation': {'shape': shape, ...formation},
      },
    );
    Object? merged(List<SyncMergeCandidate> copies) =>
        mergeDanceCandidates(copies).winner.blob.body['formation'];

    test('come from the most recent copy of the merged formation', () {
      expect(
        merged([
          copy('a-survivor', 1),
          copy(
            'm-middle',
            2,
            formation: const {'improper': true, 'fields': second},
          ),
          copy('z-newest', 3),
        ]),
        {'shape': 'threeCoupleLongways', 'improper': true, 'fields': second},
      );
    });

    test('are the most recent of two', () {
      const third = {
        'shape': 'longways',
        'setSize': 3,
        'improperCouples': [3],
      };
      Map<String, Object?> holding(Object fields) => {
        'improper': true,
        'fields': fields,
      };
      expect(
        merged([
          copy('a-survivor', 1, formation: holding(second)),
          copy('z-newest', 2, formation: holding(third)),
        ]),
        containsPair('fields', third),
      );
      // Fields that no longer agree with their own copy supply nothing.
      expect(
        merged([
          copy('a-survivor', 1, formation: holding(second)),
          copy('z-newest', 2, formation: holding({'shape': 'circle'})),
        ]),
        containsPair('fields', second),
      );
    });

    test('are never taken from another formation', () {
      const held = {'improper': true, 'fields': second};
      for (final (label, newest) in [
        ('shape', copy('z', 2, shape: 'fourCoupleLongways', formation: held)),
        (
          'detail',
          copy('z', 2, formation: const {...held, 'detail': 'another'}),
        ),
        ('form', copy('z', 2, form: 'contra', formation: held)),
        // The merged dance is improper; this copy, and its fields, are not.
        (
          'improper',
          copy(
            'z',
            2,
            formation: const {
              'fields': {'shape': 'longways', 'setSize': 3},
            },
          ),
        ),
      ]) {
        expect(
          merged([copy('a-survivor', 1), newest]),
          isNot(contains('fields')),
          reason: label,
        );
      }
    });
  });

  test(
    'fresh attach excludes tombstones and preserves deterministic merge rules',
    () {
      final older = _danceCandidate(
        'z-older',
        'The Shared Dance',
        walkthrough: 'older',
        rating: 2,
        authors: ['author-a'],
        tags: ['tag-a'],
        updatedSeconds: 1,
      );
      final survivor = _danceCandidate(
        'a-survivor',
        'shared dance',
        walkthrough: 'survivor',
        rating: 1,
        authors: ['author-b'],
        tags: ['tag-b'],
        updatedSeconds: 1,
      );
      final newest = _danceCandidate(
        'm-newest',
        'SHARED DANCE',
        walkthrough: 'newest',
        rating: 5,
        authors: ['author-c'],
        tags: ['tag-c'],
        updatedSeconds: 2,
      );
      final tombstone = _danceCandidate(
        'b-tombstone',
        'shared dance',
        deleted: true,
        updatedSeconds: 3,
      );

      final plan = planFreshAttachDedupe([older, survivor, newest, tombstone]);

      expect(plan.ambiguities, isEmpty);
      expect(plan.merges, hasLength(1));
      final merge = plan.merges.single;
      expect(merge.winner.blob.id, 'a-survivor');
      expect(merge.losingIds, ['m-newest', 'z-older']);
      expect(merge.winner.blob.body['walkthrough'], 'newest');
      expect(merge.winner.blob.body['rating'], 5);
      expect(merge.winner.blob.body['authorIds'], [
        'author-b',
        'author-c',
        'author-a',
      ]);
      expect(merge.winner.blob.body['tagIds'], ['tag-b', 'tag-c', 'tag-a']);
      expect(plan.aliases, {'m-newest': 'a-survivor', 'z-older': 'a-survivor'});
    },
  );

  test(
    'fresh attach collection unions outrank an equal-time survivor peer',
    () {
      final survivor = _danceCandidate(
        'a-survivor',
        'Shared dance',
        tags: ['tag-a'],
      );
      final duplicate = _danceCandidate(
        'z-duplicate',
        'The shared dance',
        tags: ['tag-z'],
      );

      final merged = mergeDanceCandidates([survivor, duplicate]).winner;

      expect(merged.blob.body['tagIds'], ['tag-a', 'tag-z']);
      expect(merged.updatedAt, _baseTime.add(storedTimestampTick));

      final peerPlan = engine.plan(
        local: {survivor.address: survivor},
        baseline: const {},
        peers: [
          {merged.address: merged},
        ],
      );

      expect(peerPlan.decisions.single.action, SyncMergeAction.download);
      expect(peerPlan.decisions.single.winner!.wireHash, merged.wireHash);

      final mergedPeerPlan = engine.plan(
        local: {merged.address: merged},
        baseline: const {},
        peers: [
          {survivor.address: survivor},
        ],
      );
      expect(mergedPeerPlan.decisions.single.action, SyncMergeAction.upload);
      expect(mergedPeerPlan.decisions.single.winner!.wireHash, merged.wireHash);
    },
  );

  test(
    'fresh attach queues ambiguity instead of merging different choreography',
    () {
      final left = _danceCandidate(
        'a-left',
        'Shared dance',
        figures: const [
          {
            'move': 'balance',
            'params': {'side': 'left'},
          },
        ],
      );
      final right = _danceCandidate(
        'b-right',
        'The SHARED DANCE',
        figures: const [
          {
            'move': 'balance',
            'params': {'side': 'right'},
          },
        ],
      );

      final plan = planFreshAttachDedupe([left, right]);

      expect(plan.merges, isEmpty);
      expect(plan.aliases, isEmpty);
      expect(plan.ambiguities, hasLength(1));
      expect(plan.ambiguities.single.firstId, 'a-left');
      expect(plan.ambiguities.single.secondId, 'b-right');
      expect(plan.ambiguities.single.candidate.blob.id, 'b-right');
    },
  );

  test(
    'fresh attach queues ambiguity only between surviving choreography groups',
    () {
      final survivor = _danceCandidate(
        'a-survivor',
        'Shared dance',
        figures: const [
          {
            'move': 'balance',
            'params': {'hand': 'left'},
          },
        ],
      );
      final equalChoreography = _danceCandidate(
        'c-duplicate',
        'The SHARED DANCE',
        figures: const [
          {
            'move': 'balance',
            'params': {'hand': 'left'},
          },
        ],
      );
      final differentChoreography = _danceCandidate(
        'b-different',
        'shared dance',
        figures: const [
          {
            'move': 'balance',
            'params': {'hand': 'right'},
          },
        ],
      );

      final plan = planFreshAttachDedupe([
        survivor,
        equalChoreography,
        differentChoreography,
      ]);

      expect(plan.merges.single.losingIds, ['c-duplicate']);
      expect(
        plan.ambiguities.map(
          (ambiguity) => (ambiguity.firstId, ambiguity.secondId),
        ),
        [('a-survivor', 'b-different')],
      );
    },
  );

  test('fresh attach deduplicates citations by published source', () {
    final older = _danceCandidate(
      'a-older',
      'Shared dance',
      sourceCitations: const [
        {'sourceId': 'source-1', 'page': '1'},
      ],
    );
    final newer = _danceCandidate(
      'z-newer',
      'The shared dance',
      sourceCitations: const [
        {'sourceId': 'source-1', 'page': '2'},
      ],
      updatedSeconds: 1,
    );

    final plan = planFreshAttachDedupe([older, newer]);

    expect(plan.merges.single.winner.blob.body['sourceCitations'], [
      {'sourceId': 'source-1', 'page': '2'},
    ]);
  });

  test(
    'fresh attach keeps survivor provenance when the duplicate is newer',
    () {
      final older = _danceCandidate(
        'a-older',
        'Shared dance',
        provenance: const {'source': 'older'},
      );
      final newer = _danceCandidate(
        'z-newer',
        'The shared dance',
        updatedSeconds: 1,
        provenance: const {'source': 'newer'},
      );

      final plan = planFreshAttachDedupe([older, newer]);

      expect(plan.merges.single.winner.blob.body['provenance'], {
        'source': 'older',
      });
    },
  );

  test('keeps an unresolved baseline entry retryable', () {
    final address = _setting('theme_mode', 'local').address;
    final plan = engine.plan(
      local: {address: null},
      baseline: {
        address: const SyncBaselineEntry(
          kind: SyncRecordKind.setting,
          recordId: 'theme_mode',
          wireHash: 'baseline-hash',
        ),
      },
      peers: const [{}],
      unresolved: {address},
    );

    expect(plan.decisions, isEmpty);
  });

  test(
    'skips an unresolved address even when another peer has an older blob',
    () {
      final local = _setting('theme_mode', 'local', seconds: 2);
      final older = _setting('theme_mode', 'older');
      final address = local.address;
      final plan = engine.plan(
        local: {address: SyncMergeCandidate.fromBlob(local)},
        baseline: {
          address: SyncBaselineEntry(
            kind: address.kind,
            recordId: address.recordId,
            wireHash: SyncMergeCandidate.fromBlob(local).wireHash,
          ),
        },
        peers: [
          {address: SyncMergeCandidate.fromBlob(older)},
        ],
        unresolved: {address},
      );

      expect(plan.decisions, isEmpty);
      expect(plan.reports, isEmpty);
    },
  );

  test('takes the newest content across three peers', () {
    final local = _setting('theme_mode', 'local', seconds: 1);
    final older = _setting('theme_mode', 'older');
    final newest = _setting('theme_mode', 'newest', seconds: 3);
    final plan = engine.plan(
      local: {local.address: SyncMergeCandidate.fromBlob(local)},
      baseline: const {},
      peers: [
        {older.address: SyncMergeCandidate.fromBlob(older)},
        {newest.address: SyncMergeCandidate.fromBlob(newest)},
        {local.address: SyncMergeCandidate.fromBlob(local)},
      ],
    );

    expect(plan.decisions.single.action, SyncMergeAction.download);
    expect(plan.decisions.single.winner!.blob.body['value'], 'newest');
  });

  test('distinguishes all four both-present baseline rows', () {
    final baseline = _settingAt(
      'theme_mode',
      'baseline',
      updatedSeconds: 5,
      existenceSeconds: 0,
    );
    final baselineCandidate = SyncMergeCandidate.fromBlob(baseline);
    final baselineEntry = SyncBaselineEntry(
      kind: baseline.kind,
      recordId: baseline.id,
      wireHash: baselineCandidate.wireHash,
    );

    SyncMergePlan planFor(SyncRecordBlob local, SyncRecordBlob remote) =>
        engine.plan(
          local: {local.address: SyncMergeCandidate.fromBlob(local)},
          baseline: {local.address: baselineEntry},
          peers: [
            {remote.address: SyncMergeCandidate.fromBlob(remote)},
          ],
        );

    final sameSame = planFor(baseline, baseline);
    expect(sameSame.decisions.single.action, SyncMergeAction.none);

    final changedSame = planFor(
      _settingAt(
        'theme_mode',
        'local change',
        updatedSeconds: 1,
        existenceSeconds: 0,
      ),
      baseline,
    );
    expect(changedSame.decisions.single.action, SyncMergeAction.upload);
    expect(
      changedSame.decisions.single.winner!.blob.body['value'],
      'local change',
    );

    final sameChanged = planFor(
      baseline,
      _settingAt(
        'theme_mode',
        'remote change',
        updatedSeconds: 6,
        existenceSeconds: 0,
      ),
    );
    expect(sameChanged.decisions.single.action, SyncMergeAction.download);
    expect(
      sameChanged.decisions.single.winner!.blob.body['value'],
      'remote change',
    );

    final changedChanged = planFor(
      _settingAt(
        'theme_mode',
        'local conflict',
        updatedSeconds: 7,
        existenceSeconds: 0,
      ),
      _settingAt(
        'theme_mode',
        'remote conflict',
        updatedSeconds: 8,
        existenceSeconds: 0,
      ),
    );
    expect(changedChanged.decisions.single.action, SyncMergeAction.download);
    expect(
      changedChanged.decisions.single.winner!.blob.body['value'],
      'remote conflict',
    );
  });

  test(
    'converges three device manifests and baselines across interleaved passes',
    () {
      final address = (kind: SyncRecordKind.setting, recordId: 'theme_mode');
      final devices = [
        _SimulatedDevice(
          'device-a',
          SyncMergeCandidate.fromBlob(
            _settingAt(
              'theme_mode',
              'a-initial',
              updatedSeconds: 0,
              existenceSeconds: 0,
            ),
          ),
        ),
        _SimulatedDevice(
          'device-b',
          SyncMergeCandidate.fromBlob(
            _settingAt(
              'theme_mode',
              'b-initial',
              updatedSeconds: 1,
              existenceSeconds: 0,
            ),
          ),
        ),
        _SimulatedDevice(
          'device-c',
          SyncMergeCandidate.fromBlob(
            _settingAt(
              'theme_mode',
              'c-initial',
              updatedSeconds: 2,
              existenceSeconds: 0,
            ),
          ),
        ),
      ];

      for (final device in devices) {
        _runSimulatedPass(device, devices);
      }
      _expectConverged(devices, address, 'c-initial');

      devices[0].local[address] = SyncMergeCandidate.fromBlob(
        _settingAt(
          'theme_mode',
          'a-interleaved',
          updatedSeconds: 3,
          existenceSeconds: 0,
        ),
      );
      _runSimulatedPass(devices[0], devices);
      _runSimulatedPass(devices[1], devices);
      _runSimulatedPass(devices[2], devices);
      _runSimulatedPass(devices[0], devices);
      _expectConverged(devices, address, 'a-interleaved');

      devices[2].local[address] = SyncMergeCandidate.fromBlob(
        _settingAt(
          'theme_mode',
          'c-interleaved',
          updatedSeconds: 4,
          existenceSeconds: 0,
        ),
      );
      _runSimulatedPass(devices[2], devices);
      _runSimulatedPass(devices[0], devices);
      _runSimulatedPass(devices[1], devices);
      _runSimulatedPass(devices[2], devices);
      _expectConverged(devices, address, 'c-interleaved');
    },
  );

  test('resolves body content among candidates in the winning state', () {
    final local = _settingAt(
      'theme_mode',
      'local',
      updatedSeconds: 0,
      existenceSeconds: 0,
    );
    final newestBody = _settingAt(
      'theme_mode',
      'newest body',
      updatedSeconds: 3,
      existenceSeconds: 4,
      deleted: true,
    );
    final newestExistence = _settingAt(
      'theme_mode',
      'stale body',
      updatedSeconds: 2,
      existenceSeconds: 5,
      deleted: true,
    );
    final middle = _settingAt(
      'theme_mode',
      'middle body',
      updatedSeconds: 1,
      existenceSeconds: 2,
    );

    final plan = engine.plan(
      local: {local.address: SyncMergeCandidate.fromBlob(local)},
      baseline: {
        local.address: SyncBaselineEntry(
          kind: local.address.kind,
          recordId: local.address.recordId,
          wireHash: SyncMergeCandidate.fromBlob(local).wireHash,
        ),
      },
      peers: [
        {newestBody.address: SyncMergeCandidate.fromBlob(newestBody)},
        {newestExistence.address: SyncMergeCandidate.fromBlob(newestExistence)},
        {middle.address: SyncMergeCandidate.fromBlob(middle)},
      ],
    );

    final winner = plan.decisions.single.winner!;
    expect(plan.decisions.single.action, SyncMergeAction.download);
    expect(winner.blob.body['value'], 'newest body');
    expect(winner.updatedAt, newestBody.updatedAt);
    expect(winner.existenceAt, newestExistence.existenceAt);
    expect(winner.isDeleted, isTrue);
  });
}

final class _SimulatedDevice {
  _SimulatedDevice(this.id, SyncMergeCandidate initial)
    : local = {initial.address: initial},
      manifest = {initial.address: initial};

  final String id;
  final Map<SyncRecordAddress, SyncMergeCandidate?> local;
  final Map<SyncRecordAddress, SyncMergeCandidate?> manifest;
  final Map<SyncRecordAddress, SyncBaselineEntry> baseline = {};
}

void _runSimulatedPass(
  _SimulatedDevice device,
  List<_SimulatedDevice> devices,
) {
  final peers = [
    for (final peer in devices)
      if (peer.id != device.id) peer.manifest,
  ];
  final plan = const SyncMergeEngine().plan(
    local: device.local,
    baseline: device.baseline,
    peers: peers,
  );
  for (final decision in plan.decisions) {
    switch (decision.action) {
      case SyncMergeAction.download:
        if (decision.winner != null) {
          device.local[decision.address] = decision.winner;
        }
      case SyncMergeAction.dropBaseline:
        device.local.remove(decision.address);
      case SyncMergeAction.none:
      case SyncMergeAction.upload:
      case SyncMergeAction.report:
      case SyncMergeAction.review:
        break;
    }
  }

  device.manifest
    ..clear()
    ..addAll(device.local);
  for (final decision in plan.decisions) {
    if (decision.action == SyncMergeAction.dropBaseline) {
      device.baseline.remove(decision.address);
    }
  }
  for (final entry in device.local.entries) {
    final candidate = entry.value;
    if (candidate == null) continue;
    if (!peers.any((peer) => peer[entry.key]?.wireHash == candidate.wireHash)) {
      continue;
    }
    device.baseline[entry.key] = SyncBaselineEntry(
      kind: candidate.blob.kind,
      recordId: candidate.blob.id,
      wireHash: candidate.wireHash,
      bodyHash: candidate.bodyHash,
    );
  }
}

void _expectConverged(
  List<_SimulatedDevice> devices,
  SyncRecordAddress address,
  String value,
) {
  expect(
    devices.map((device) => device.local[address]!.blob.body['value']),
    everyElement(value),
  );
  expect(
    devices.map((device) => device.manifest[address]!.wireHash).toSet(),
    hasLength(1),
  );
  expect(
    devices.map((device) => device.baseline[address]!.wireHash).toSet(),
    hasLength(1),
  );
}

SyncRecordBlob _setting(
  String id,
  String value, {
  int seconds = 0,
  bool deleted = false,
}) {
  final stamp = _baseTime.add(Duration(seconds: seconds));
  return SyncRecordBlob(
    kind: SyncRecordKind.setting,
    id: id,
    updatedAt: stamp,
    deletedAt: deleted ? stamp : null,
    existenceAt: stamp,
    body: {'value': value},
  );
}

SyncRecordBlob _settingAt(
  String id,
  String value, {
  required int updatedSeconds,
  required int existenceSeconds,
  bool deleted = false,
}) {
  final updatedAt = _baseTime.add(Duration(seconds: updatedSeconds));
  final existenceAt = _baseTime.add(Duration(seconds: existenceSeconds));
  return SyncRecordBlob(
    kind: SyncRecordKind.setting,
    id: id,
    updatedAt: updatedAt,
    deletedAt: deleted ? existenceAt : null,
    existenceAt: existenceAt,
    body: {'value': value},
  );
}

SyncRecordBlob _dance(String id, String title) => SyncRecordBlob(
  kind: SyncRecordKind.dance,
  id: id,
  updatedAt: _baseTime,
  deletedAt: null,
  existenceAt: _baseTime,
  body: {'id': id, 'title': title},
);

SyncMergeCandidate _danceCandidate(
  String id,
  String title, {
  List<Object?> figures = const [],
  String walkthrough = '',
  int? rating,
  List<String> authors = const [],
  List<String> tags = const [],
  List<Object?> sourceCitations = const [],
  Object? provenance,
  int updatedSeconds = 0,
  bool deleted = false,
  Map<String, Object?> extra = const {},
  Map<String, Object?> formationExtra = const {},
}) {
  final updatedAt = _baseTime.add(Duration(seconds: updatedSeconds));
  return SyncMergeCandidate(
    blob: SyncRecordBlob(
      kind: SyncRecordKind.dance,
      id: id,
      updatedAt: updatedAt,
      deletedAt: deleted ? updatedAt : null,
      existenceAt: updatedAt,
      body: {
        'id': id,
        'title': title,
        'form': 'contra',
        'formation': {'shape': 'duple_improper', ...formationExtra},
        'progression': 'single',
        'phraseStructure': '',
        'figures': figures,
        'hook': '',
        'callingNotes': '',
        'walkthrough': walkthrough,
        'status': 'active',
        'difficultyLevelId': null,
        'mixedLevel': false,
        'mixer': false,
        'rating': rating,
        'tunes': const [],
        'authorIds': authors,
        'customFields': const [],
        'tagIds': tags,
        'links': const [],
        'sourceCitations': sourceCitations,
        'provenance': provenance,
        'composedOn': null,
        'revisedOn': null,
        'createdAt': _baseTime.toIso8601String(),
        ...extra,
      },
    ),
  );
}
