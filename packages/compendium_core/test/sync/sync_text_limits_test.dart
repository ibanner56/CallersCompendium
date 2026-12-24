import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Text that is long without any run that looks like encoded data.
String words(int length) => ('abcd ' * (length ~/ 5 + 1)).substring(0, length);

String? overIn(Map<String, Object?> body, [SyncRecordKind? kind]) =>
    firstOverLimitSyncTextPath(kind ?? SyncRecordKind.dance, body);

void main() {
  test('every wire path that can hold text has a limit, and nothing else', () {
    for (final kind in SyncRecordKind.values) {
      expect(syncTextLimits[kind]!.keys.toSet(), {
        for (final field in syncWireFields[kind]!)
          if (switch (field.type) {
            SyncWireType.number || SyncWireType.boolean => false,
            // An object the mapping lists the fields of has none of its own.
            SyncWireType.object ||
            SyncWireType.objectList => field.sourceFields.isNotEmpty,
            _ => true,
          })
            field.path,
      }, reason: kind.name);
    }
  });

  group('length', () {
    for (final (kind, path, body, limit)
        in <
          (SyncRecordKind, String, Map<String, Object?> Function(String), int)
        >[
          (
            SyncRecordKind.dance,
            'title',
            (t) => {'title': t},
            maxSyncShortTextLength,
          ),
          (
            SyncRecordKind.dance,
            'callingNotes',
            (t) => {'callingNotes': t},
            maxSyncLongTextLength,
          ),
          (
            SyncRecordKind.dance,
            'alternateTitles',
            (t) => {
              'alternateTitles': ['Short', t],
            },
            kMaxAlternateTitleLength,
          ),
          (
            SyncRecordKind.dance,
            'figures',
            (t) => {
              'figures': [
                {
                  'params': {'custom': t},
                },
              ],
            },
            maxSyncLongTextLength,
          ),
          (
            SyncRecordKind.dance,
            'links.label',
            (t) => {
              'links': [
                {'label': t},
              ],
            },
            maxSyncShortTextLength,
          ),
          (
            SyncRecordKind.dance,
            'links.url',
            (t) => {
              'links': [
                {'url': t},
              ],
            },
            maxSyncLinkLength,
          ),
          (
            SyncRecordKind.setting,
            'value',
            (t) => {
              'value': {
                'a': [t],
              },
            },
            maxSyncLongTextLength,
          ),
        ]) {
      test('${kind.name} $path holds $limit', () {
        expect(overIn(body(words(limit)), kind), isNull);
        expect(overIn(body(words(limit + 1)), kind), path);
      });
    }

    test('a field from a newer version is held to the long limit', () {
      expect(overIn({'new': words(maxSyncLongTextLength)}), isNull);
      expect(overIn({'new': words(maxSyncLongTextLength + 1)}), 'new');
    });

    test('JSON kept as text counts by its pieces, and names no key', () {
      final entry = {'name of mine': words(300)};
      final many = jsonEncode([for (var i = 0; i < 100; i++) entry]);
      expect(many.length, greaterThan(maxSyncLongTextLength));
      for (final (kind, key) in [
        (SyncRecordKind.glossaryEntry, 'payload'),
        (SyncRecordKind.setting, 'value'),
      ]) {
        expect(overIn({key: many}, kind), isNull);
        expect(
          overIn({
            key: jsonEncode({'name of mine': words(20001)}),
          }, kind),
          key,
        );
      }
      // Notes a person typed are text even when they look like JSON.
      expect(overIn({'callingNotes': many}), 'callingNotes');
    });
  });

  group('text that looks like encoded data', () {
    String notes(String text) => overIn({'callingNotes': text}) ?? 'sent';

    test('is a run of more than 200 base64 characters', () {
      final run = 'aB3dEf7+aB3dEf7/aB3dEf7-aB3dEf7_aB3dEf7=' * 5;
      expect(run, hasLength(maxSyncUnbrokenRun));
      expect(notes('Before $run after'), 'sent');
      expect(notes('Before ${run}x after'), 'callingNotes');
      expect(notes('${run}x'), 'callingNotes');
      expect(notes('ダンス${run}xダンス'), 'callingNotes');
    });

    test('is found in a short field and in a key', () {
      expect(overIn({'title': 'a' * 201}), 'title');
      expect(
        overIn({
          'value': {'a' * 201: 1},
        }, SyncRecordKind.setting),
        'value',
      );
    });

    test('is found when it is broken into lines', () {
      final encoded = 'aB3dEfGhI7+' * 7;
      for (final (length, end) in [(64, '\n'), (76, '\r\n'), (76, '\n')]) {
        expect(notes(encoded.substring(0, length) + end), 'sent');
        expect(
          notes('See:\n${(encoded.substring(0, length) + end) * 5}'),
          'callingNotes',
        );
      }
      for (final wrapped in [
        '  $encoded\n',
        '> $encoded\n',
        '$encoded \n',
        '$encoded\n\n',
        '$encoded\u2028',
      ]) {
        expect(notes(wrapped * 5), 'callingNotes', reason: wrapped);
      }
      // A blank area at the top of a picture is a row of marks.
      expect(notes('${'/' * 800}${encoded * 3}'), 'callingNotes');
      // One-word lines are a list, however many there are.
      expect(notes('petronella\nswing\n' * 100), 'sent');
      expect(notes('${'a' * 59}\n' * 20), 'sent');
    });

    test('is not Japanese or accented prose without spaces', () {
      expect(notes('輪になって右へ進む' * 100), 'sent');
      expect(notes('éàüß' * 100), 'sent');
    });

    test('is not a ruler', () {
      expect(notes('Notes\n${'-' * 300}\n${'=_' * 300}'), 'sent');
      expect(notes('Notes${'-' * 300}End'), 'sent');
      expect(notes('Name${'_' * 80}\n' * 10), 'sent');
      expect(notes('${'=-' * 30}\n' * 4 + 'swing'), 'sent');
      expect(notes('${'+-----' * 40}+Lead'), 'sent');
      expect(notes('e-0--2--3--0${'--2--3--0' * 7}\n' * 4), 'sent');
      expect(
        notes(
          'left-hand-star-and-back-by-the-right-hand-and-swing-your-partner\n' *
              9,
        ),
        'sent',
      );
    });

    test('is not a link up to 2,048 characters', () {
      final link = 'https://example.com/${'a' * 2028}';
      expect(link, hasLength(maxSyncLinkLength));
      expect(notes('See $link for more'), 'sent');
      expect(notes('$link${'輪になって' * 500}'), 'sent');
      expect(notes('See https://example.com/?${'a=b&' * 600}'), 'callingNotes');
      expect(notes('See www.example.com/${'a' * 400}'), 'sent');
      expect(notes('See ${link}a'), 'callingNotes');
      // One link does not excuse what is beside it.
      expect(notes('See $link ${'a' * 201}'), 'callingNotes');
      expect(notes('${'a' * 201} $link'), 'callingNotes');
      expect(
        overIn({'website': 'example.com/${'a' * 400}'}, SyncRecordKind.venue),
        isNull,
      );
    });
  });

  group('a deleted record', () {
    final at = DateTime.utc(2026, 7, 15, 12);
    SyncRecordBlob blob(
      SyncRecordKind kind,
      Map<String, Object?> body, {
      bool deleted = true,
    }) => SyncRecordBlob(
      kind: kind,
      id: 'x1',
      updatedAt: at,
      deletedAt: deleted ? at : null,
      existenceAt: at,
      body: {if (kind != SyncRecordKind.setting) 'id': 'x1', ...body},
    );
    final full = <String, Object?>{
      'name': words(501),
      'website': 'https://example.com',
      'notes': 'x' * 300,
      'new': [words(20001), 3],
    };

    test('is cut only where it must be, and is newer than the full one', () {
      final cut = publishableDeletedBlob(blob(SyncRecordKind.venue, full));
      expect(overIn(cut.body, SyncRecordKind.venue), isNull);
      expect(cut.body, {
        'id': 'x1',
        'name': words(maxSyncUnbrokenRun).trimRight(),
        'website': 'https://example.com',
        'notes': 'x' * maxSyncUnbrokenRun,
        'new': [words(maxSyncUnbrokenRun).trimRight(), 3],
      });
      expect(cut.updatedAt, at.add(const Duration(seconds: 1)));
      expect(cut.deletedAt, at);
      expect(cut.existenceAt, at);
      expect(publishableDeletedBlob(cut), same(cut));
    });

    test('keeps a glossary payload readable', () {
      expect(
        jsonDecode(
          cutOverLimitSyncText(SyncRecordKind.glossaryEntry, {
                'payload': jsonEncode({'text': 'x' * 300, 'beats': 8}),
              })['payload']!
              as String,
        ),
        {'text': 'x' * maxSyncUnbrokenRun, 'beats': 8},
      );
    });

    test('is untouched when it fits, is live, or can be restored', () {
      for (final untouched in [
        blob(SyncRecordKind.venue, {'name': 'Hall'}),
        blob(SyncRecordKind.venue, full, deleted: false),
        blob(SyncRecordKind.dance, {'title': words(501)}),
        blob(SyncRecordKind.program, {'title': words(501)}),
      ]) {
        expect(publishableDeletedBlob(untouched), same(untouched));
      }
    });

    test('leaves the full text with a device that still has it', () {
      final local = blob(SyncRecordKind.venue, full, deleted: false);
      final cut = publishableDeletedBlob(blob(SyncRecordKind.venue, full));
      final kept = deletionKeepingLocalText(cut, local);
      expect(kept.body, local.body);
      expect(kept.updatedAt, at);
      expect(kept.deletedAt, cut.deletedAt);
      // Published, it is the deletion it answered.
      expect(
        encodeSyncRecordBlob(publishableDeletedBlob(kept)),
        encodeSyncRecordBlob(cut),
      );
      // Deleting moves a record's own date on; the text is still the same.
      final later = SyncRecordBlob(
        kind: SyncRecordKind.venue,
        id: 'x1',
        updatedAt: at.add(const Duration(minutes: 3)),
        deletedAt: at.add(const Duration(minutes: 3)),
        existenceAt: at.add(const Duration(minutes: 3)),
        body: local.body,
      );
      final keptLater = deletionKeepingLocalText(
        publishableDeletedBlob(later),
        local,
      );
      expect(encodeSyncRecordBlob(keptLater), encodeSyncRecordBlob(later));
      // Anything else the deletion changes is taken, field by field.
      final other = blob(SyncRecordKind.venue, {
        ...full,
        'website': 'https://example.org',
        'notes': 'other ${words(20001)}',
      }, deleted: false);
      final mixed = deletionKeepingLocalText(cut, other);
      expect(mixed.body, {...local.body, 'notes': cut.body['notes']});
      expect(
        encodeSyncRecordBlob(publishableDeletedBlob(mixed)),
        encodeSyncRecordBlob(cut),
      );
      final short = blob(SyncRecordKind.venue, {'name': 'Hall'});
      expect(deletionKeepingLocalText(cut, short), same(cut));
      expect(deletionKeepingLocalText(local, local), same(local));
    });
  });
}
