import 'dart:io';

import 'package:compendium_app/src/data/archive_intake_service.dart';
import 'package:compendium_app/src/data/backup_io.dart'
    show kMaxBackupFileBytes;
import 'package:compendium_app/src/data/import_io.dart';
import 'package:flutter_test/flutter_test.dart';

/// The native layers enforce the incoming-size limits while staging (so an
/// oversize payload is never fully copied or read), but they cannot import Dart
/// constants. These tests pin each native literal to its Dart source of truth so
/// the limits cannot drift apart silently.
void main() {
  String read(String path) => File(path).readAsStringSync();

  /// The integer literal assigned to [name] in [source], underscores removed.
  int literal(String source, String name) {
    final match = RegExp(
      '$name\\s*(?::\\s*\\w+)?\\s*=\\s*([0-9_]+)',
    ).firstMatch(source);
    expect(match, isNotNull, reason: '$name literal not found');
    return int.parse(match!.group(1)!.replaceAll('_', ''));
  }

  // Native staging stops at the share-file cap, except for a file whose first
  // bytes open a full backup's envelope, which is staged up to the backup cap
  // so Dart can name it a backup.
  final stagers = {
    'Android': (
      path:
          'android/app/src/main/kotlin/org/callerscompendium/compendiumApp/'
          'IncomingFileStager.kt',
      cap: 'MAX_INCOMING_BYTES',
      backupCap: 'MAX_BACKUP_BYTES',
      sniff: 'BACKUP_SNIFF_BYTES',
    ),
    'iOS': (
      path: 'ios/Runner/IncomingFilesPlugin.swift',
      cap: 'static let maxBytes',
      backupCap: 'static let backupMaxBytes',
      sniff: 'static let backupSniffBytes',
    ),
    'macOS': (
      path: 'macos/Runner/IncomingFilesBridge.swift',
      cap: 'static let maxBytes',
      backupCap: 'static let backupMaxBytes',
      sniff: 'static let backupSniffBytes',
    ),
  };
  group('incoming file staging byte caps', () {
    for (final MapEntry(key: platform, value: s) in stagers.entries) {
      test('$platform IncomingFileStager matches the Dart caps', () {
        final source = read(s.path);
        expect(literal(source, s.cap), kMaxIncomingArchiveBytes);
        expect(literal(source, s.backupCap), kMaxBackupFileBytes);
        expect(literal(source, s.sniff), kBackupEnvelopeSniffBytes);
        // The envelope the stager looks for is the one Dart looks for.
        expect(source, contains(r'backupContainer\"'));
      });
    }
  });

  group('shared text byte cap', () {
    // A character is at most 4 UTF-8 bytes, so this bound can never reject text
    // Dart's character check would accept.
    const expected = kMaxSharedImportTextLength * 4;

    test('iOS host queue matches 4 x kMaxSharedImportTextLength', () {
      final source = read('ios/Runner/IncomingFilesPlugin.swift');
      expect(literal(source, 'static let maxPayloadBytes'), expected);
    });

    test('iOS Share Extension matches the host queue', () {
      final source = read('ios/ShareExtension/ShareViewController.swift');
      expect(literal(source, 'static let maxPayloadBytes'), expected);
    });
  });

  test('every Share Extension locale defines the too-long strings', () {
    for (final locale in ['da', 'de', 'en', 'fr', 'ja', 'nl']) {
      final strings = read(
        'ios/ShareExtension/$locale.lproj/Localizable.strings',
      );
      expect(
        strings,
        contains('"share_extension.title.too_long"'),
        reason: locale,
      );
      expect(
        strings,
        contains('"share_extension.message.too_long"'),
        reason: locale,
      );
    }
  });
}
