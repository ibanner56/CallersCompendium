import 'dart:convert';

import 'package:compendium_app/src/data/archive_intake_service.dart';
import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pasted text has no size cap, so [isBackupContainerJson] decides whether a
/// pasted backup is a backup. Above [importMaxResponseBytes] characters it
/// must judge by the envelope's first bytes (as the URL route does above that
/// cap), not parse the whole text on the UI thread. Below it, the full parse
/// stays. Texts are built in memory; nothing large is committed.

/// Just over the threshold, in characters.
const int _over = importMaxResponseBytes + 1;

/// A library of one dance, as Settings ▸ General ▸ Export a backup writes it.
String _backupJson() => encodeBackup(
  BackupDocument(
    createdAt: DateTime.utc(2026, 7, 15),
    core: CompendiumArchive(
      exportedAt: DateTime.utc(2026, 7, 15),
      dances: [
        Dance(
          id: 'd1',
          title: 'My Whole Library',
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
      ],
    ),
  ),
);

/// [json] grown with whitespace to exactly [length] characters, still the same
/// valid JSON document (the closing brace stays last).
String _padded(String json, int length) =>
    '${json.substring(0, json.length - 1)}'
    '${' ' * (length - json.length)}}';

void main() {
  test('the threshold is the URL route\'s body cap', () {
    expect(importMaxResponseBytes, 8 * 1024 * 1024);
  });

  // Mutation caught: removing the envelope check above the threshold leaves a
  // full parse, which fails on this damaged body and answers "not a backup".
  test('a pasted backup over the threshold, damaged after its envelope, is '
      'still named a backup', () {
    final text = '{"backupContainer":{"version":1,${'x' * _over}';
    expect(text.length, greaterThan(importMaxResponseBytes));
    expect(isBackupContainerJson(text), isTrue);
  });

  // Mutation caught: a threshold that is too low, or a check that drops the
  // full parse for valid input, would fail this valid backup.
  test('a valid pasted backup over the threshold is named a backup', () {
    final text = _padded(_backupJson(), _over);
    expect(text.length, _over);
    expect(isBackupContainerJson(text), isTrue);
  });

  // Mutation caught: an envelope check applied to every size (threshold of 0)
  // would name this damaged text a backup; below the threshold the full parse
  // answers "not a backup".
  test('damaged text of exactly the threshold is judged by the full parse, '
      'not the envelope', () {
    final text = '{"backupContainer":{"version":1,'.padRight(
      importMaxResponseBytes,
      'x',
    );
    expect(text.length, importMaxResponseBytes);
    expect(isBackupContainerJson(text), isFalse);
  });

  // Mutation caught: an envelope check that wrongly accepts any over-threshold
  // text containing the word would name an ordinary dance list a backup.
  test('an ordinary pasted dance list over the threshold, whose title names '
      'the envelope, is not a backup', () {
    final text = _padded(
      encodeArchive(
        CompendiumArchive(
          exportedAt: DateTime.utc(2026, 7, 15),
          dances: [
            Dance(
              id: 's1',
              title: 'backupContainer notes',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          ],
        ),
      ),
      _over,
    );
    expect(isBackupContainerJson(text), isFalse);
    expect(jsonDecode(text), isA<Map<String, dynamic>>());
  });
}
