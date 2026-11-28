import 'dart:io';

import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ratchet for the sections a backup file carries (PRIV-06).
///
/// A backup leaves the device as a file the user can put anywhere, so what it
/// holds is part of the privacy boundary. Database columns and settings keys
/// are reconciled against the registry by their own ratchets; a new *section*
/// of the `app` object had nothing to reconcile against, and adding one left
/// every backup test green. This pins the set: a section [backupToJson] writes
/// that is not listed here fails until someone has written down what it
/// carries, and a listed one it no longer writes fails as stale. Both what a
/// full document writes and the keys written in the source are checked, so a
/// section written only when the document has some is caught even before a
/// test fills it.
///
/// The note is the place to say how the section's contents are kept inside
/// the boundary. It is not a classification: the fields themselves are
/// classified in `packages/compendium_core/lib/src/privacy/`.
const _appSections = <String, String>{
  'dialects':
      "contra's custom dialect library and active dialect name "
      '(custom_dialects, active_dialect_ref); the other forms\' libraries '
      'travel in settings',
  'themes':
      'the custom themes and the active custom theme id (custom_themes, '
      'active_custom_theme)',
  'settings':
      'every settings key not in kBackupSettingsDenylist(Prefixes): a new '
      'key that must stay on the device reaches backups unless it is '
      'denylisted there',
  'glossary':
      'live user glossary entries and figure notes (#709); only when the '
      'document has any',
  'eventRules':
      'live event rules (#2340), the fields Device Sync carries; only when '
      'the document has any',
};

/// The top level of the file, around `core` and `app`.
const _topLevel = <String, String>{
  'backupVersion': 'the format version the reader needs',
  'createdAt': 'when the backup was made (UTC)',
  'core': 'the user-content archive in backup mode (archiveToJson)',
  'app': 'the app-local sections, pinned in _appSections',
};

/// A document with every optional section present, so [backupToJson] writes
/// the most it can.
BackupDocument _fullDoc() => BackupDocument(
  createdAt: DateTime.utc(2026, 7, 15, 12),
  core: CompendiumArchive(exportedAt: DateTime.utc(2026, 7, 15, 12)),
  customDialects: [
    Dialect(name: 'Mine', moveWordings: const {'circle': '{move}'}),
  ],
  activeDialectRef: 'Mine',
  activeCustomThemeId: 'custom-1',
  settings: const {'sort_ignore_articles': true},
  figureNotes: const [FigureNote(figureId: 'circle', notes: 'slow')],
  eventRules: const [
    EventRule(
      id: 'r1',
      savedSearchId: 's1',
      quantifierName: 'none',
      count: 0,
      scopeName: 'wholeProgram',
    ),
  ],
);

void main() {
  test('backupToJson writes exactly the listed top-level keys', () {
    final json = backupToJson(_fullDoc());
    expect(json.keys.toSet(), _topLevel.keys.toSet());
  });

  test('backupToJson writes exactly the listed app sections', () {
    final app = backupToJson(_fullDoc())['app']! as Map<String, Object?>;
    final written = app.keys.toSet();
    final listed = _appSections.keys.toSet();

    expect(
      written.difference(listed).toList()..sort(),
      isEmpty,
      reason:
          'backupToJson writes an app section this test does not list. A '
          'backup is a file that leaves the device: add the section to '
          '_appSections with a note of what it carries and how its contents '
          'stay inside the privacy boundary.',
    );
    expect(
      listed.difference(written).toList()..sort(),
      isEmpty,
      reason:
          'These listed sections are no longer written (or _fullDoc no '
          'longer fills them). Remove them, or the list documents sections '
          'that do not exist.',
    );
  });

  test('optional sections are left out of a document without them', () {
    final app =
        backupToJson(
              BackupDocument(
                createdAt: DateTime.utc(2026, 7, 15, 12),
                core: CompendiumArchive(
                  exportedAt: DateTime.utc(2026, 7, 15, 12),
                ),
              ),
            )['app']!
            as Map<String, Object?>;
    expect(app.keys.toSet(), {'dialects', 'themes', 'settings'});
  });

  test('every key written in the app map of backupToJson is listed', () {
    // A section written only when the document has some (as glossary and
    // event rules are) is missed by the runtime test above unless _fullDoc
    // fills it, so the source is read too: each key at the top of the
    // `'app': {` map in backupToJson.
    final written = appMapKeysIn(
      File('lib/src/data/backup_document.dart').readAsStringSync(),
    );
    expect(written, containsAll(['dialects', 'settings']));
    expect(written.toSet(), _appSections.keys.toSet());
  });

  test(
    'the source reader sees a conditional section and skips nested keys',
    () {
      const source = '''
Map<String, Object?> backupToJson(BackupDocument doc) => {
  'app': {
    'dialects': {'custom': [], 'activeRef': null},
    'settings': doc.settings,
    if (doc.hasFoo)
      'foo': {'inner': 1},
  },
};
''';
      expect(appMapKeysIn(source), ['dialects', 'settings', 'foo']);
    },
  );
}

/// The keys at the top of the `'app': {` map in [source]'s `backupToJson`,
/// in order: string keys at that map's own nesting depth only.
List<String> appMapKeysIn(String source) {
  final fn = source.indexOf('backupToJson(');
  expect(fn, isNonNegative, reason: 'backupToJson not found');
  final open = source.indexOf("'app': {", fn);
  expect(open, isNonNegative, reason: "the 'app' map not found");
  final keys = <String>[];
  var depth = 0;
  for (var i = source.indexOf('{', open); i < source.length; i++) {
    final c = source[i];
    if ('{[('.contains(c)) {
      depth++;
    } else if ('}])'.contains(c)) {
      depth--;
      if (depth == 0) break;
    } else if (c == "'" && depth == 1) {
      final end = source.indexOf("'", i + 1);
      final key = RegExp(r'^\s*:').hasMatch(source.substring(end + 1))
          ? source.substring(i + 1, end)
          : null;
      if (key != null) keys.add(key);
      i = end;
    } else if (c == "'") {
      i = source.indexOf("'", i + 1);
    }
  }
  return keys;
}
