import 'dart:convert';
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';

/// The bytes of a small, valid record blob, distinct for each [name]: the
/// server refuses an upload that is not a whole Device Sync record (sync spec
/// §7.2), so a test about anything else needs one of these.
Uint8List testRecord(String name) => utf8.encode(
  encodeSyncRecordBlob(
    SyncRecordBlob(
      kind: SyncRecordKind.tag,
      id: 'tag-one',
      updatedAt: DateTime.utc(2026, 9, 3),
      deletedAt: null,
      existenceAt: DateTime.utc(2026, 9, 3),
      body: {'id': 'tag-one', 'name': name, 'color': null},
    ),
  ),
);
