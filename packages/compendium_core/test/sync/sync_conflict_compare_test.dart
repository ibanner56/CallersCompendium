import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

void main() {
  test('a synced dialect is labelled by its name as written', () {
    // The maintainer's ruling of 2026-11-27: a user's dialect is not
    // overwritten (ADR-006 §9.1, point 7), so its name is not masked.
    final entries = syncCollectionEntries('custom_dialects_ecd', [
      {'name': 'Gents & Ladies'},
      {'name': 'Mine'},
    ])!;
    expect(entries.map((e) => e.label), ['Gents & Ladies', 'Mine']);
  });

  group('compareSyncCollection', () {
    test('dialects match by name and split into only-here, only-there, '
        'changed and same', () {
      final diff = compareSyncCollection(
        'custom_dialects',
        [
          {
            'name': 'Larks/Robins',
            'moves': {'swing': 'swing'},
          },
          {'name': 'Mine only', 'moves': <String, String>{}},
          {'name': 'Shared', 'moves': <String, String>{}},
        ],
        [
          {
            'name': 'Larks/Robins',
            'moves': {'swing': 'twirl'},
          },
          {'name': 'Theirs only', 'moves': <String, String>{}},
          {'name': 'Shared', 'moves': <String, String>{}},
        ],
      )!;

      expect(diff.onlyLocal.map((e) => e.label), ['Mine only']);
      expect(diff.onlyOther.map((e) => e.label), ['Theirs only']);
      expect(diff.changed.map((c) => c.local.label), ['Larks/Robins']);
      expect(diff.same, 1);
      expect(diff.isEmpty, isFalse);
    });

    test('themes match by id, so a rename is a change, not a swap', () {
      final diff = compareSyncCollection(
        'custom_themes',
        [
          {'id': 't1', 'name': 'Old name', 'roles': <String, Object?>{}},
        ],
        [
          {'id': 't1', 'name': 'New name', 'roles': <String, Object?>{}},
        ],
      )!;

      expect(diff.onlyLocal, isEmpty);
      expect(diff.onlyOther, isEmpty);
      expect(diff.changed.single.local.label, 'Old name');
      expect(diff.changed.single.other.label, 'New name');
    });

    test('shorthands match by normalized token and are labelled by the '
        'token as typed', () {
      final diff = compareSyncCollection(
        'shorthand_mappings',
        [
          {'token': 'BS', 'figures': <Object?>[]},
        ],
        [
          {'token': ' bs ', 'figures': <Object?>[]},
          {
            'token': 'nbs',
            'figures': <Object?>[
              {'move': 'swing'},
            ],
          },
        ],
      )!;

      expect(diff.same, 0, reason: 'the stored token text differs');
      expect(diff.changed.single.local.label, 'BS');
      expect(diff.onlyOther.single.label, 'nbs');
    });

    test('snippets match by figure signature and have no label of their '
        'own', () {
      final diff = compareSyncCollection(
        'walkthrough_snippets',
        {
          'version': 2,
          'snippets': {'swing(who=partner)': 'Swing your partner'},
        },
        {
          'version': 2,
          'snippets': {
            'swing(who=partner)': 'Partner swing',
            'circle(where=left)': 'Circle left',
          },
        },
      )!;

      expect(diff.changed.single.local.value, 'Swing your partner');
      expect(diff.changed.single.other.value, 'Partner swing');
      expect(diff.onlyOther.single.key, 'circle(where=left)');
      expect(diff.onlyOther.single.label, isNull);
    });

    test('a version this device never had reads as entirely only on the '
        'other device', () {
      final diff = compareSyncCollection('custom_dialects', null, [
        {'name': 'A'},
        {'name': 'B'},
      ])!;

      expect(diff.onlyOther.map((e) => e.key), ['A', 'B']);
      expect(diff.onlyLocal, isEmpty);
    });

    test('returns null for a key that is not a collection, or a value not '
        'shaped like one', () {
      expect(compareSyncCollection('theme_mode', 'dark', 'light'), isNull);
      expect(
        compareSyncCollection('custom_dialects', 'x', <Object?>[]),
        isNull,
      );
    });
  });

  group('syncDifferingFields', () {
    test('lists the fields that differ, in order, ignoring identity and '
        'timestamps', () {
      expect(
        syncDifferingFields(
          {
            'id': 'a',
            'title': 'Same',
            'figures': [1],
            'notes': 'x',
            'updatedAt': '2026-10-01',
          },
          {
            'id': 'a',
            'title': 'Same',
            'figures': [2],
            'tags': ['t'],
            'updatedAt': '2026-10-02',
          },
        ),
        ['figures', 'notes', 'tags'],
      );
    });

    test('a field one version lacks compares as empty', () {
      expect(syncDifferingFields({'notes': null}, {}), isEmpty);
      expect(syncDifferingFields(null, {'notes': 'x'}), ['notes']);
    });
  });

  group('syncUserVisibleBody', () {
    // Spec §6.7: comparing what a user is shown draws only on the part this
    // build syncs. A kind with no list of shown fields shows every synced
    // field, so a part kept for a newer version must not count as one; nor
    // may one nested in a field a list shows whole.
    for (final (kind, body) in [
      (SyncRecordKind.publishedSource, {'title': 'Source', 'year': 1990}),
      (SyncRecordKind.difficultyLevel, {'label': 'Easy', 'position': 0}),
      (SyncRecordKind.customFieldDef, {'key': 'level', 'label': 'Level'}),
    ]) {
      test('a kept part of a ${kind.name} is not shown', () {
        final withKept = {...body, 'addedLater': 'x'};

        expect(
          syncUserVisibleBody(kind, withKept),
          syncUserVisibleBody(kind, body),
        );
        expect(
          syncUserVisibleContentHash(kind, withKept),
          syncUserVisibleContentHash(kind, body),
        );
        expect(
          syncDifferingFields(
            syncUserVisibleBody(kind, withKept),
            syncUserVisibleBody(kind, {...body, 'addedLater': 'y'}),
          ),
          isEmpty,
        );
      });
    }

    test('a part kept inside a field shown whole is not shown either', () {
      // `formation`, `customFields` and `sourceCitations` are listed whole,
      // with no sub-paths, so a kept key nested in them is not told apart by
      // the list of shown fields.
      Map<String, Object?> dance({String? kept}) => {
        'title': 'Hey Day',
        'formation': {'shape': 'improper', 'zz': ?kept},
        'customFields': [
          {'fieldId': 'cf', 'value': 1, 'zz': ?kept},
        ],
        'sourceCitations': [
          {'sourceId': 's1', 'page': '4', 'zz': ?kept},
        ],
      };

      final shown = syncUserVisibleBody(SyncRecordKind.dance, dance());
      expect(shown.keys, containsAll(['formation', 'customFields']));
      expect(
        syncUserVisibleBody(SyncRecordKind.dance, dance(kept: 'x')),
        shown,
      );
      expect(
        syncDifferingFields(
          shown,
          syncUserVisibleBody(SyncRecordKind.dance, dance(kept: 'y')),
        ),
        isEmpty,
      );
      expect(
        syncUserVisibleContentHash(SyncRecordKind.dance, dance(kept: 'x')),
        syncUserVisibleContentHash(SyncRecordKind.dance, dance()),
      );
    });

    test('a field this build syncs still counts', () {
      expect(
        syncUserVisibleBody(SyncRecordKind.publishedSource, {
          'id': 's1',
          'title': 'Source',
          'addedLater': 'x',
        }),
        {'title': 'Source'},
      );
    });

    test('a setting kept whole shows nothing, and a synced one shows its value '
        'but not a kept part of it', () {
      expect(
        syncUserVisibleBody(SyncRecordKind.setting, {
          'value': 1,
        }, settingsKey: 'a_setting_added_later'),
        isEmpty,
      );
      expect(
        syncUserVisibleBody(SyncRecordKind.setting, {
          'value': ['a'],
          'addedLater': 'x',
        }, settingsKey: 'custom_dialects'),
        {
          'value': ['a'],
        },
      );
    });
  });

  group('combineSyncCollection', () {
    test("keeps snippets from both in the library's own shape", () {
      final combined = combineSyncCollection(
        'walkthrough_snippets',
        {
          'version': 2,
          'snippets': {'a': 'Mine', 'shared': 'Mine too'},
        },
        {
          'version': 2,
          'snippets': {'b': 'Theirs', 'shared': 'Theirs too'},
        },
        takeOtherFor: {'shared'},
      )!;

      expect(combined.value, {
        'version': 2,
        'snippets': {'a': 'Mine', 'shared': 'Theirs too', 'b': 'Theirs'},
      });
      expect(combined.count, 3);
      expect(combined.overLimit, isFalse);
    });

    test('snippets saved under an older signature scheme match, and combine, '
        'under the current one', () {
      final mine = {
        'version': 2,
        'snippets': {'circle(where=left)': 'Circle left, mine'},
      };
      final theirs = {
        'version': 1,
        'snippets': {
          'circle(dir=left)': 'Circle left, theirs',
          'swing(who=partner)': 'Swing your partner',
        },
      };

      final diff = compareSyncCollection('walkthrough_snippets', mine, theirs)!;
      expect(diff.changed.single.local.key, 'circle(where=left)');
      expect(diff.onlyOther.single.key, 'swing(who=partner)');

      final combined = combineSyncCollection(
        'walkthrough_snippets',
        mine,
        theirs,
        takeOtherFor: {'circle(where=left)'},
      )!;
      expect(combined.value, {
        'version': kFigureSnippetSignatureVersion,
        'snippets': {
          'circle(where=left)': 'Circle left, theirs',
          'swing(who=partner)': 'Swing your partner',
        },
      });
      // Read back as the library loads it, every snippet is still reachable.
      final library = WalkthroughSnippetLibrary.fromJson(
        combined.value! as Map<String, Object?>,
      );
      expect(library.snippets.keys, {
        'circle(where=left)',
        'swing(who=partner)',
      });
    });

    test('keeps the alternatives both libraries retained for a signature', () {
      final combined = combineSyncCollection(
        'walkthrough_snippets',
        {
          'version': 2,
          'snippets': {'swing(who=partner)': 'A'},
          'conflicts': {
            'swing(who=partner)': ['A', 'B'],
          },
        },
        {
          'version': 2,
          'snippets': {'swing(who=partner)': 'A'},
          'conflicts': {
            'swing(who=partner)': ['A', 'C'],
          },
        },
      )!;

      expect((combined.value! as Map)['conflicts'], {
        'swing(who=partner)': ['A', 'B', 'C'],
      });
    });

    test("reports a combination over the library's limit", () {
      final combined = combineSyncCollection(
        'shorthand_mappings',
        [
          for (var i = 0; i < maxShorthandMappings; i++)
            {'token': 'mine$i', 'figures': <Object?>[]},
        ],
        [
          {'token': 'theirs', 'figures': <Object?>[]},
        ],
      )!;

      expect(combined.count, maxShorthandMappings + 1);
      expect(combined.overLimit, isTrue);
    });

    Map<String, Object?> snippetsWith(Map<String, List<String>> conflicts) => {
      'version': kFigureSnippetSignatureVersion,
      'snippets': {'swing(who=partner)': 'Swing'},
      'conflicts': conflicts,
    };

    test('reports a combination that would keep only some of the versions of '
        'one snippet', () {
      const signature = 'swing(who=partner)';
      final mine = [
        for (var i = 0; i < kMaxSnippetConflictValues; i++) 'version $i',
      ];

      // Exactly at the limit, with every version shared, nothing is lost.
      final full = combineSyncCollection(
        'walkthrough_snippets',
        snippetsWith({signature: mine}),
        snippetsWith({signature: mine.reversed.toList()}),
      )!;
      expect(full.losesSnippetVersions, isFalse);
      expect(full.overLimit, isFalse);
      expect(
        ((full.value! as Map)['conflicts'] as Map)[signature],
        [...mine]..sort(),
      );

      final over = combineSyncCollection(
        'walkthrough_snippets',
        snippetsWith({signature: mine}),
        snippetsWith({
          signature: ['another version'],
        }),
      )!;
      expect(over.count, 1, reason: 'the snippet count is not the limit hit');
      expect(over.losesSnippetVersions, isTrue);
      expect(over.overLimit, isFalse, reason: 'a warning, not a refusal');
    });

    test('reports a combination that would keep the versions of only some '
        'snippets', () {
      final over = combineSyncCollection(
        'walkthrough_snippets',
        snippetsWith({
          for (var i = 0; i < kMaxSnippetLibraryEntries; i++) 'mine$i': ['A'],
        }),
        snippetsWith({
          'theirs': ['B'],
        }),
      )!;
      expect(over.losesSnippetVersions, isTrue);
      expect(over.overLimit, isFalse, reason: 'a warning, not a refusal');
    });

    test('reports versions one library already loses as it is read, when two '
        'old signatures become one', () {
      List<String> versions(String from) => [
        for (var i = 0; i < 20; i++) '$from version $i',
      ];
      // Each old signature is within the limit; both migrate to `pull_by`.
      final old = {
        'version': kFigureSnippetSignatureVersion - 1,
        'snippets': <String, Object?>{},
        'conflicts': {
          'pull_by_dancers(where=along,who=neighbor)': versions('a'),
          'pull_by_direction(where=along,who=neighbor)': versions('b'),
        },
      };
      final keys = {
        for (final key in (old['conflicts']! as Map).keys)
          migrateFigureSnippetSignature(key as String),
      };
      expect(keys, hasLength(1), reason: 'the premise: they become one');

      final over = combineSyncCollection(
        'walkthrough_snippets',
        snippetsWith(const {}),
        old,
      )!;
      expect(over.losesSnippetVersions, isTrue);
    });

    test('themes have no limit', () {
      expect(syncCollectionLimit('custom_themes'), isNull);
    });
  });
}
