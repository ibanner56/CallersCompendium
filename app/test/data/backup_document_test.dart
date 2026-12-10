import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:isolate';

import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_app/src/data/backup_io.dart'
    show kMaxBackupFileBytes;
import 'package:compendium_app/src/data/custom_theme.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';

BackupDocument _sampleDoc() => BackupDocument(
  createdAt: DateTime.utc(2026, 7, 15, 12),
  core: CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15, 12),
    dances: [
      Dance(
        id: 'd1',
        title: 'Full Dance',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
      ),
      Dance(
        id: 'd2',
        title: 'Another',
        createdAt: DateTime.utc(2026, 1, 3),
        updatedAt: DateTime.utc(2026, 1, 3),
      ),
    ],
  ),
  customDialects: [
    Dialect(
      name: 'My Dialect',
      moveWordings: const {'circle': '{move} {turn} {places}'},
    ),
  ],
  activeDialectRef: 'My Dialect',
  customThemes: [
    const CustomTheme(
      id: 'custom-1',
      name: 'Sunset',
      brightness: Brightness.dark,
      roles: {'primary': 0xFF112233},
    ),
  ],
  activeCustomThemeId: 'custom-1',
  settings: {
    'sort_ignore_articles': true,
    'soft_delete_retention_days': 90,
    'date_format': 'ymd',
  },
);

void main() {
  // Ratchet for DAT-04: a 20k-dance library must encode under the restore cap.
  // Slow (several seconds of encoding, ~30 MiB), so never on the CI path; run
  // with `BACKUP_SCALE=1 fvm flutter test test/data/backup_document_test.dart`.
  test(
    'a synthetic 20k-dance backup encodes under the restore cap',
    () async {
      const dances = 20000;
      final at = DateTime.utc(2026, 1, 1);
      final doc = BackupDocument(
        createdAt: at,
        core: CompendiumArchive(
          exportedAt: at,
          dances: [
            for (var i = 0; i < dances; i++)
              Dance(
                id: 'dance-${i.toString().padLeft(8, '0')}-0000-4000-8000',
                title: 'Synthetic Contra Dance Number $i',
                // Pads a dance toward the ~1.6 KiB the audit measured for a
                // lean library entry (31.7 MiB / 20k).
                callingNotes: 'c' * 500,
                walkthrough: 'w' * 500,
                createdAt: at,
                updatedAt: at,
              ),
          ],
          // #1458 (v7): tombstoned tags each retain the dances still pointing
          // at them. Stated assumption: 50 deleted tags x 400 dances each.
          deletedTags: [
            for (var t = 0; t < 50; t++)
              ArchivedDeletedTag(
                tag: Tag(id: 'tag-$t', name: 'Deleted tag $t'),
                deletedAt: at,
                danceIds: [
                  for (var i = t * 400; i < (t + 1) * 400; i++)
                    'dance-${i.toString().padLeft(8, '0')}-0000-4000-8000',
                ],
              ),
          ],
        ),
        customDialects: const [],
        customThemes: const [],
        settings: const {},
      );
      final sized = await encodeBackupSizedOnIsolate(doc);
      // ignore: avoid_print
      print(
        'bytes/dance: ${(sized.byteLength / dances).toStringAsFixed(0)} '
        '(total ${(sized.byteLength / (1024 * 1024)).toStringAsFixed(1)} MiB)',
      );
      expect(sized.byteLength, lessThan(kMaxBackupFileBytes));
    },
    timeout: const Timeout(Duration(minutes: 5)),
    skip: Platform.environment['BACKUP_SCALE'] == null
        ? 'slow 20k-dance ratchet; set BACKUP_SCALE=1 to run'
        : false,
  );

  group('on a worker isolate', () {
    test(
      'encodes and decodes on a different isolate than the caller',
      () async {
        final worker = await runBackupCodecOnIsolate(
          () => Isolate.current.controlPort,
        );
        expect(worker, isNot(Isolate.current.controlPort));
      },
    );

    test(
      'encodeBackupOnIsolate equals encodeBackup, with the UTF-8 length',
      () async {
        final doc = _sampleDoc();
        final sized = await encodeBackupSizedOnIsolate(doc);
        expect(sized.json, encodeBackup(doc));
        expect(sized.byteLength, utf8.encode(sized.json).length);
        expect(await encodeBackupOnIsolate(doc), sized.json);
      },
    );

    test('decodeBackupOnIsolate round-trips like decodeBackup', () async {
      final json = encodeBackup(_sampleDoc());
      final read = await decodeBackupOnIsolate(json);
      expect(read.hasErrors, isFalse);
      expect(read.warnings, isEmpty);
      expect(encodeBackup(read.document), json);
    });

    test('decodeBackupOnIsolate still reports a failed checksum', () async {
      final container = jsonDecode(encodeBackup(_sampleDoc())) as Map;
      container['payload'] = (container['payload'] as String).replaceFirst(
        'Full Dance',
        'Full Danse',
      );
      final read = await decodeBackupOnIsolate(jsonEncode(container));
      expect(read.integrityFailed, isTrue);
    });
  });

  test('backup document round-trips deterministically', () {
    final doc = _sampleDoc();
    final json = encodeBackup(doc);
    final decoded = decodeBackup(json);

    expect(decoded.hasErrors, isFalse);
    expect(decoded.warnings, isEmpty);
    // Re-encoding the decoded document reproduces the exact JSON (identity).
    expect(encodeBackup(decoded.document), json);
  });

  test('decoded document carries every app-local piece', () {
    final decoded = decodeBackup(encodeBackup(_sampleDoc())).document;

    expect(decoded.core.dances.map((d) => d.id), ['d1', 'd2']);
    expect(decoded.customDialects.single.name, 'My Dialect');
    expect(
      decoded.customDialects.single.moveWordings,
      _sampleDoc().customDialects.single.moveWordings,
    );
    expect(decoded.activeDialectRef, 'My Dialect');
    expect(decoded.customThemes.single.id, 'custom-1');
    expect(decoded.customThemes.single.brightness, Brightness.dark);
    expect(decoded.activeCustomThemeId, 'custom-1');
    expect(decoded.settings['soft_delete_retention_days'], 90);
    expect(decoded.settings['date_format'], 'ymd');
  });

  test('invalid JSON yields a structured error and an empty document', () {
    final decoded = decodeBackup('not json {');
    expect(decoded.hasErrors, isTrue);
    expect(decoded.fatal, isTrue);
    expect(decoded.errors.single.entityType, 'backup');
    expect(decoded.document.core.dances, isEmpty);
    expect(decoded.document.customDialects, isEmpty);
  });

  test('a backup missing its core section is fatal', () {
    final decoded = decodeBackup(
      '{"backupVersion": 1, "app": {"settings": {}}}',
    );
    expect(decoded.fatal, isTrue);
    expect(decoded.errors.any((e) => e.entityType == 'backup'), isTrue);
  });

  test('a non-object core section is fatal', () {
    final decoded = decodeBackup('{"backupVersion": 1, "core": 5}');
    expect(decoded.fatal, isTrue);
  });

  test('a newer backupVersion is read best-effort with a warning', () {
    final decoded = decodeBackup(
      '{"backupVersion": 999, "createdAt": "2026-07-15T00:00:00.000Z", '
      '"core": {}, "app": {}}',
    );
    expect(decoded.hasErrors, isFalse);
    expect(decoded.warnings, isNotEmpty);
    expect(decoded.document.schemaVersion, 999);
  });

  test(
    'a newer backupVersion or newer core schemaVersion sets newerSchema',
    () {
      expect(
        decodeBackup(
          '{"backupVersion": 999, "core": {}, "app": {}}',
        ).newerSchema,
        isTrue,
      );
      expect(
        decodeBackup(
          '{"backupVersion": 1, "app": {}, '
          '"core": {"schemaVersion": ${archiveSchemaVersion + 1}}}',
        ).newerSchema,
        isTrue,
      );
      expect(
        decodeBackup('{"backupVersion": 1, "core": {}, "app": {}}').newerSchema,
        isFalse,
      );
    },
  );

  test('app section presence is tracked per section', () {
    BackupReadResult read(String app) =>
        decodeBackup('{"backupVersion": 1, "core": {}$app}');

    expect(read('').hasAppSection, isFalse);
    expect(read(', "app": 5').hasAppSection, isFalse);

    final empty = read(', "app": {}');
    expect(empty.hasAppSection, isTrue);
    expect(empty.hasSettingsSection, isFalse);
    expect(empty.hasDialectsSection, isFalse);
    expect(empty.hasThemesSection, isFalse);

    final full = read(
      ', "app": {"settings": {}, "dialects": {}, "themes": {}}',
    );
    expect(full.hasSettingsSection, isTrue);
    expect(full.hasDialectsSection, isTrue);
    expect(full.hasThemesSection, isTrue);

    expect(read(', "app": {"settings": 5}').hasSettingsSection, isFalse);
  });

  test(
    'a malformed custom-theme entry is skipped and recorded, rest loads',
    () {
      final decoded = decodeBackup(
        '{"backupVersion": 1, "createdAt": "2026-07-15T00:00:00.000Z", '
        '"core": {}, "app": {"themes": {"custom": ['
        '{"id": "ok", "name": "Ok", "brightness": "light", "roles": {}},'
        '{"id": "bad"}'
        ']}}}',
      );
      // The good theme still loads; the malformed one is recorded as an error.
      expect(decoded.document.customThemes.single.id, 'ok');
      expect(decoded.errors.any((e) => e.entityType == 'theme'), isTrue);
      // A per-entity problem is NOT fatal — the rest of the backup is usable.
      expect(decoded.fatal, isFalse);
    },
  );

  test('unknown top-level and app keys are ignored', () {
    final decoded = decodeBackup(
      '{"backupVersion": 1, "createdAt": "2026-07-15T00:00:00.000Z", '
      '"core": {}, "app": {"future": 1}, "extra": true}',
    );
    expect(decoded.hasErrors, isFalse);
    expect(decoded.document.settings, isEmpty);
  });

  test('custom dialect restore caps entries and records the skipped tail', () {
    final custom = List.generate(
      kMaxCustomDialects + 3,
      (index) => <String, Object?>{'name': 'Dialect $index'},
    );
    final decoded = decodeBackup(
      jsonEncode({
        'backupVersion': 1,
        'createdAt': '2026-07-15T00:00:00.000Z',
        'core': <String, Object?>{},
        'app': {
          'dialects': {'custom': custom},
        },
      }),
    );
    expect(decoded.document.customDialects, hasLength(kMaxCustomDialects));
    expect(decoded.document.customDialects.last.name, 'Dialect 127');
    expect(
      decoded.errors.where((e) => e.entityType == 'dialect'),
      hasLength(1),
    );
  });

  group('integrity container (#536)', () {
    test('encodeBackup wraps the document in a SHA-256 checksum container', () {
      final envelope = jsonDecode(encodeBackup(_sampleDoc())) as Map;
      expect(envelope['backupContainer'], backupContainerVersion);
      final checksum = envelope['checksum'] as Map;
      expect(checksum['algorithm'], kBackupChecksumAlgorithm);
      expect(checksum['value'], isA<String>());
      expect((checksum['value'] as String), isNotEmpty);
      // The payload is the bare document JSON string (encodeBackupPayload).
      expect(envelope['payload'], isA<String>());
      expect(envelope['payload'], encodeBackupPayload(_sampleDoc()));
    });

    test('a container round-trips through decodeBackup', () {
      final decoded = decodeBackup(encodeBackup(_sampleDoc()));
      expect(decoded.fatal, isFalse);
      expect(decoded.hasErrors, isFalse);
      expect(decoded.integrityFailed, isFalse);
      expect(decoded.document.core.dances.map((d) => d.id), ['d1', 'd2']);
    });

    test('a tampered payload fails the integrity check (fatal, no data)', () {
      final envelope = jsonDecode(encodeBackup(_sampleDoc())) as Map;
      // Alter the payload without recomputing the checksum.
      envelope['payload'] = (envelope['payload'] as String).replaceFirst(
        'Full Dance',
        'Tampered Dance',
      );
      final decoded = decodeBackup(jsonEncode(envelope));

      expect(decoded.fatal, isTrue);
      expect(decoded.integrityFailed, isTrue);
      expect(decoded.document.core.dances, isEmpty);
    });

    test('a container missing its checksum is refused', () {
      final envelope = jsonDecode(encodeBackup(_sampleDoc())) as Map
        ..remove('checksum');
      final decoded = decodeBackup(jsonEncode(envelope));
      expect(decoded.fatal, isTrue);
      expect(decoded.integrityFailed, isTrue);
    });

    test('a container naming an unsupported algorithm is refused', () {
      final envelope = jsonDecode(encodeBackup(_sampleDoc())) as Map;
      (envelope['checksum'] as Map)['algorithm'] = 'md5';
      final decoded = decodeBackup(jsonEncode(envelope));
      expect(decoded.fatal, isTrue);
      expect(decoded.integrityFailed, isTrue);
    });

    test('a container missing its version is refused (not tamper)', () {
      final envelope = jsonDecode(encodeBackup(_sampleDoc())) as Map
        ..remove('backupContainer');
      final decoded = decodeBackup(jsonEncode(envelope));
      expect(decoded.fatal, isTrue);
      // A version problem is a format refusal, not a failed integrity check.
      expect(decoded.integrityFailed, isFalse);
      expect(decoded.document.core.dances, isEmpty);
    });

    test('a container from a newer version is refused cleanly', () {
      final envelope = jsonDecode(encodeBackup(_sampleDoc())) as Map;
      envelope['backupContainer'] = backupContainerVersion + 1;
      final decoded = decodeBackup(jsonEncode(envelope));
      expect(decoded.fatal, isTrue);
      expect(decoded.integrityFailed, isFalse);
      expect(decoded.document.core.dances, isEmpty);
    });

    test('a legacy bare document (no container) still decodes', () {
      // The payload string is exactly a pre-#536 plain `.json` backup.
      final bare = encodeBackupPayload(_sampleDoc());
      final decoded = decodeBackup(bare);
      expect(decoded.fatal, isFalse);
      expect(decoded.integrityFailed, isFalse);
      expect(decoded.document.core.dances.map((d) => d.id), ['d1', 'd2']);
    });
  });
}
