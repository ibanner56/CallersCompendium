import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/archive_intake_service.dart';
import 'package:compendium_app/src/data/backup_document.dart';
import 'package:compendium_app/src/data/backup_io.dart'
    show kMaxBackupFileBytes;
import 'package:compendium_app/src/data/desktop_open_path.dart';
import 'package:compendium_app/src/data/import_error_labels.dart';
import 'package:compendium_app/src/data/import_io.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// A full backup larger than a share file may be, but no larger than Restore
/// accepts, must be named a backup on every route that reads one as an
/// import, not called too large. A larger backup, and any other file over the
/// import cap, is still too large. Fixtures are built in memory (or written to
/// a temporary directory) at the real sizes; nothing large is committed.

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

/// A share file of one dance, as Share ▸ Share file writes it.
String _shareJson() => encodeArchive(
  CompendiumArchive(
    exportedAt: DateTime.utc(2026, 7, 15),
    dances: [
      Dance(
        id: 's1',
        title: 'Shared Reel',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    ],
  ),
);

/// [json] grown to exactly [size] bytes with whitespace before its closing
/// brace, so it is still the same, valid JSON document.
Uint8List _padded(String json, int size) {
  final head = utf8.encode(json.substring(0, json.length - 1));
  final out = Uint8List(size);
  out.setRange(0, head.length, head);
  out.fillRange(head.length, size - 1, 0x20);
  out[size - 1] = 0x7d; // }
  return out;
}

/// A picked file called [name]. On the io platform `XFile.fromData` takes its
/// name from `path` and ignores `name:`, so a file given only `name:` has an
/// empty name and is not routed by its extension.
XFile _named(Uint8List bytes, String name) =>
    XFile.fromData(bytes, name: name, path: '/virtual/$name');

/// Between the share-file cap and the backup cap.
const int _midSize = kMaxImportFileBytes + 5 * 1024 * 1024;

/// Just over the backup cap.
const int _overBackupSize = kMaxBackupFileBytes + 1;

/// Between the fetch cap and the share-file cap.
const int _midFetchSize = importMaxResponseBytes + 1024 * 1024;

const int _chunk = 64 * 1024;

Stream<List<int>> _chunked(Uint8List bytes) async* {
  for (var i = 0; i < bytes.length; i += _chunk) {
    yield Uint8List.sublistView(
      bytes,
      i,
      i + _chunk > bytes.length ? bytes.length : i + _chunk,
    );
  }
}

final _l10n = AppLocalizationsEn();

void main() {
  test('the sizes sit where the cases need them', () {
    expect(importMaxResponseBytes, lessThan(_midFetchSize));
    expect(_midFetchSize, lessThan(kMaxImportFileBytes));
    expect(kMaxImportFileBytes, kMaxIncomingArchiveBytes);
    expect(kMaxImportFileBytes, lessThan(_midSize));
    expect(_midSize, lessThan(kMaxBackupFileBytes));
  });

  // A small full backup (well under the spreadsheet and text cap) saved with a
  // .csv, .txt or .md name must reach the same backup message as under any
  // other name, not be read as a spreadsheet or text document.
  group('a small backup renamed .csv, .txt or .md', () {
    final small = utf8.encode(_backupJson());
    for (final name in ['backup.csv', 'Compendium backup.txt', 'backup.md']) {
      test('$name at any size is named a backup on every route', () async {
        expect(small.length, lessThan(kMaxCsvImportBytes));
        final file = _named(Uint8List.fromList(small), name);
        await expectLater(
          readImportAnyFileBytes(file),
          throwsA(isA<ImportFileIsBackupException>()),
        );
        await expectLater(
          readImportCsvTextBytesCapped(file),
          throwsA(isA<ImportFileIsBackupException>()),
        );
      });
    }

    // Mutation caught: a sniff that searches the file's opening (or the whole
    // file) for the key, rather than requiring it as the first key of a bare
    // `{`, would refuse a real spreadsheet or text file that only mentions the
    // key. A quoted first cell is not an envelope: the envelope opens with a
    // bare `{`. (A sniff that ran only above the cap is caught by the positive
    // tests above, not these.)
    for (final name in ['cells.csv', 'notes.txt', 'notes.md']) {
      test(
        '$name that only mentions the envelope key is read as text',
        () async {
          final text = '"{""backupContainer"": 1}",Dance\n"x",y\n';
          final bytes = Uint8List.fromList(utf8.encode(text));
          expect(await readImportAnyFileBytes(_named(bytes, name)), bytes);
        },
      );
    }

    test('a text file that names the key after its first line is read as '
        'text', () async {
      final text = 'Waltz Set\n{"backupContainer": 1} is quoted below\n';
      final bytes = Uint8List.fromList(utf8.encode(text));
      expect(await readImportCsvTextBytesCapped(_named(bytes, 'a.txt')), bytes);
    });
  });

  group('Choose file… (readImportAnyFileBytes)', () {
    for (final name in ['Compendium backup.json', 'library.ccshare']) {
      test('a $_midSize-byte backup ($name) is named a backup', () async {
        await expectLater(
          readImportAnyFileBytes(
            _named(_padded(_backupJson(), _midSize), name),
          ),
          throwsA(isA<ImportFileIsBackupException>()),
        );
      });
    }

    // Mutation caught: the .txt/.md/.csv branch of readImportAnyFileBytes
    // reading without backupMaxBytes, so a backup between the spreadsheet and
    // text cap (= the share cap here) and the backup cap is called too large.
    for (final name in ['Compendium backup.txt', 'backup.md', 'backup.csv']) {
      test('a $_midSize-byte backup named $name is named a backup', () async {
        await expectLater(
          readImportAnyFileBytes(
            _named(_padded(_backupJson(), _midSize), name),
          ),
          throwsA(isA<ImportFileIsBackupException>()),
        );
      });
    }

    // Mutation caught: a `>=` in place of the inclusive `>` at the backup cap
    // refuses a backup of exactly kMaxBackupFileBytes. It is still a backup.
    test('a backup of exactly the backup cap named .txt is a backup', () async {
      await expectLater(
        readImportAnyFileBytes(
          _named(_padded(_backupJson(), kMaxBackupFileBytes), 'backup.txt'),
        ),
        throwsA(isA<ImportFileIsBackupException>()),
      );
    });

    test(
      'a backup over the backup cap named .txt is still too large',
      () async {
        await expectLater(
          readImportAnyFileBytes(
            _named(
              _padded(_backupJson(), _overBackupSize),
              'Compendium backup.txt',
            ),
          ),
          throwsA(isA<ImportFileTooLargeException>()),
        );
      },
    );

    // Mutation caught: a branch that names every over-cap text file a backup
    // (dropping the envelope check) would fail this; it must stay too large.
    test(
      'a text file over the cap that is not a backup is still too large',
      () async {
        await expectLater(
          readImportAnyFileBytes(
            _named(_padded(_shareJson(), _midSize), 'notes.txt'),
          ),
          throwsA(
            isA<ImportFileTooLargeException>().having(
              (e) => e.maxBytes,
              'maxBytes',
              kMaxCsvImportBytes,
            ),
          ),
        );
      },
    );

    test('a share file over the cap is still too large', () async {
      await expectLater(
        readImportAnyFileBytes(
          _named(_padded(_shareJson(), _midSize), 'library.ccshare'),
        ),
        throwsA(
          isA<ImportFileTooLargeException>().having(
            (e) => e.maxBytes,
            'maxBytes',
            kMaxImportFileBytes,
          ),
        ),
      );
    });

    test('a backup over the backup cap is still too large', () async {
      await expectLater(
        readImportAnyFileBytes(
          _named(
            _padded(_backupJson(), _overBackupSize),
            'Compendium backup.json',
          ),
        ),
        throwsA(isA<ImportFileTooLargeException>()),
      );
    });
  });

  group('readCappedBytes with a backup cap', () {
    test('never reads past the backup cap from an endless backup', () async {
      final head = utf8.encode(_backupJson());
      var produced = 0;
      Stream<List<int>> endless() async* {
        yield head;
        produced += head.length;
        final filler = Uint8List(_chunk)..fillRange(0, _chunk, 0x20);
        while (true) {
          produced += filler.length;
          yield filler;
        }
      }

      await expectLater(
        readCappedBytes(
          endless(),
          maxBytes: kMaxImportFileBytes,
          backupMaxBytes: kMaxBackupFileBytes,
        ),
        throwsA(isA<ImportFileTooLargeException>()),
      );
      expect(produced, lessThanOrEqualTo(kMaxBackupFileBytes + _chunk));
    });

    test('a backup read in chunks past the backup cap is too large', () async {
      await expectLater(
        readCappedBytes(
          _chunked(_padded(_backupJson(), _overBackupSize)),
          maxBytes: kMaxImportFileBytes,
          backupMaxBytes: kMaxBackupFileBytes,
        ),
        throwsA(isA<ImportFileTooLargeException>()),
      );
    });

    test('a file just over the cap that is not a backup stops at the cap, '
        'without reading on', () async {
      var produced = 0;
      final bytes = _padded(_shareJson(), _midSize);
      Stream<List<int>> counted() async* {
        await for (final c in _chunked(bytes)) {
          produced += c.length;
          yield c;
        }
      }

      await expectLater(
        readCappedBytes(
          counted(),
          maxBytes: kMaxImportFileBytes,
          backupMaxBytes: kMaxBackupFileBytes,
        ),
        throwsA(isA<ImportFileTooLargeException>()),
      );
      expect(produced, lessThanOrEqualTo(kMaxImportFileBytes + _chunk));
    });

    test('names the envelope only when it opens the file', () async {
      // The key appears, but not as the root object's first: not a backup.
      final json = '{"note": "backupContainer", "backupContainer": 1}';
      await expectLater(
        readCappedBytes(
          _chunked(_padded(json, 4096)),
          maxBytes: 1024,
          backupMaxBytes: 8192,
        ),
        throwsA(isA<ImportFileTooLargeException>()),
      );
      // Leading whitespace and spacing inside the envelope are allowed.
      await expectLater(
        readCappedBytes(
          _chunked(_padded(' \n{ "backupContainer" : 1, "payload": ""}', 4096)),
          maxBytes: 1024,
          backupMaxBytes: 8192,
        ),
        throwsA(isA<ImportFileIsBackupException>()),
      );
    });

    test('a file within the cap is read as before', () async {
      final bytes = utf8.encode(_backupJson());
      final read = await readCappedBytes(
        _chunked(Uint8List.fromList(bytes)),
        maxBytes: kMaxImportFileBytes,
        backupMaxBytes: kMaxBackupFileBytes,
      );
      expect(read, bytes);
    });
  });

  group('Opened from the operating system (ArchiveIntakeService)', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('oversize-backup'));
    tearDown(() => dir.deleteSync(recursive: true));

    String write(String name, Uint8List bytes) {
      final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
      return file.path;
    }

    test('a $_midSize-byte backup file is named a backup', () async {
      final path = write(
        'Compendium backup.json',
        _padded(_backupJson(), _midSize),
      );
      final result = await ArchiveIntakeService().validateFromPath(path);
      expect(result.reason, ArchiveIntakeRejectionReason.backup);
    });

    test('a share file over the cap is still too large', () async {
      final path = write('library.ccshare', _padded(_shareJson(), _midSize));
      final result = await ArchiveIntakeService().validateFromPath(path);
      expect(result.reason, ArchiveIntakeRejectionReason.tooLarge);
    });

    test('a backup over the backup cap is still too large', () async {
      final path = write(
        'Compendium backup.json',
        _padded(_backupJson(), _overBackupSize),
      );
      final result = await ArchiveIntakeService().validateFromPath(path);
      expect(result.reason, ArchiveIntakeRejectionReason.tooLarge);
    });

    test('bytes handed over directly are judged the same way', () async {
      final service = ArchiveIntakeService();
      expect(
        (await service.validateBytes(_padded(_backupJson(), _midSize))).reason,
        ArchiveIntakeRejectionReason.backup,
      );
      expect(
        (await service.validateBytes(_padded(_shareJson(), _midSize))).reason,
        ArchiveIntakeRejectionReason.tooLarge,
      );
      expect(
        (await service.validateBytes(
          _padded(_backupJson(), _overBackupSize),
        )).reason,
        ArchiveIntakeRejectionReason.tooLarge,
      );
    });

    // Windows and Linux check the path before intake reads it. The check must
    // let a file through that intake would name a backup.
    test('the desktop open check lets a $_midSize-byte file through to '
        'intake, and refuses one over the backup cap', () async {
      final mid = write('mid.ccshare', _padded(_backupJson(), _midSize));
      final over = write(
        'over.ccshare',
        _padded(_backupJson(), _overBackupSize),
      );
      expect((await checkDesktopOpenPath(mid)).path, mid);
      expect(
        (await checkDesktopOpenPath(over)).rejection,
        DesktopOpenRejection.tooLarge,
      );
    });
  });

  group('Fetched by URL (fetchImportUrl)', () {
    var produced = 0;
    http.Client serving(Uint8List bytes, {bool declareLength = false}) =>
        MockClient.streaming((_, _) async {
          produced = 0;
          Stream<List<int>> counted() async* {
            await for (final c in _chunked(bytes)) {
              produced += c.length;
              yield c;
            }
          }

          return http.StreamedResponse(
            counted(),
            200,
            contentLength: declareLength ? bytes.length : null,
          );
        });

    Future<UrlFetchException> failure(
      Uint8List bytes, {
      bool declareLength = false,
    }) async {
      try {
        await fetchImportUrl(
          'https://example.com/library.json',
          client: serving(bytes, declareLength: declareLength),
        );
      } on UrlFetchException catch (e) {
        return e;
      }
      fail('expected a UrlFetchException');
    }

    for (final size in [_midFetchSize, _midSize]) {
      test('a $size-byte backup is named a backup', () async {
        final e = await failure(_padded(_backupJson(), size));
        expect(importErrorMessage(_l10n, e), _l10n.archiveIntakeRejectedBackup);
      });
    }

    // With a declared length, nothing past the fetch cap is downloaded.
    test(
      'a declared $_midSize-byte backup is named a backup at the cap',
      () async {
        final e = await failure(
          _padded(_backupJson(), _midSize),
          declareLength: true,
        );
        expect(e.reason, UrlFetchFailureReason.backupFile);
        expect(produced, lessThanOrEqualTo(importMaxResponseBytes + _chunk));
      },
    );

    test(
      'a declared backup over the backup cap is too large at the cap',
      () async {
        final e = await failure(
          _padded(_backupJson(), _overBackupSize),
          declareLength: true,
        );
        expect(e.reason, UrlFetchFailureReason.responseTooLarge);
        expect(produced, lessThanOrEqualTo(importMaxResponseBytes + _chunk));
      },
    );

    test('a share file over the cap is still too large, and the rest of '
        'it is not read', () async {
      final e = await failure(_padded(_shareJson(), _midSize));
      expect(e.reason, UrlFetchFailureReason.responseTooLarge);
      expect(produced, lessThanOrEqualTo(importMaxResponseBytes + _chunk));
    });

    test('a backup over the backup cap is still too large, and no more '
        'than the backup cap is read', () async {
      final e = await failure(_padded(_backupJson(), _overBackupSize));
      expect(e.reason, UrlFetchFailureReason.responseTooLarge);
      expect(produced, lessThanOrEqualTo(kMaxBackupFileBytes + _chunk));
    });
  });
}
