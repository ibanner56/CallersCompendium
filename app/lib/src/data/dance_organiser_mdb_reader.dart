import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:mdb_reader/mdb_reader.dart';

import 'usr_archive_isolate.dart' show runOnIsolateWithBytes;

/// Reads the tables a Dance Organiser import needs from a `DanceOrg.mdb`'s
/// [bytes] (#2806), with the `mdb_reader` package.
///
/// `mdb_reader`'s typed exceptions are turned into a
/// [DanceOrganiserReadException], so the core adapter maps a failure to a
/// clear message without knowing the package:
/// - [MdbEncryptedException]: an encrypted or encoded database;
/// - any other `mdb_reader` exception (a malformed file, or an unsupported
///   version): not a readable Access database;
/// - no `Dances` table, or [MdbNotFoundException] reading it: an Access
///   database that is not Dance Organiser's.
///
/// Anything else `mdb_reader` throws is not one of its documented exceptions;
/// it is left to propagate, so a reader bug fails the import loudly rather
/// than reading as a bad file.
DanceOrganiserDatabase readDanceOrganiserDatabase(Uint8List bytes) {
  try {
    final reader = MdbReader(bytes);
    final name = _tableNamed(reader.getTableNames(), 'Dances');
    if (name == null) {
      throw const DanceOrganiserReadException(
        DanceOrganiserReadFailure.noDancesTable,
      );
    }
    final table = reader.getTable(name);
    final present = {
      for (final column in table.getColumnNames()) column.toLowerCase(): column,
    };
    final columns = [
      for (final wanted in kDanceOrganiserDanceColumns)
        ?present[wanted.toLowerCase()],
    ];
    if (table.rowCount > DanceOrganiserAdapter.maxDances) {
      throw const DanceOrganiserReadException(
        DanceOrganiserReadFailure.tooLarge,
      );
    }
    final rows = table.getData(columns: columns);
    return DanceOrganiserDatabase(
      dances: [for (final row in rows) _canonicalColumns(row)],
    );
  } on MdbEncryptedException catch (e) {
    // diagnostics: silent — rethrown as a typed failure, which the import
    // review reports.
    throw DanceOrganiserReadException(
      DanceOrganiserReadFailure.encrypted,
      e.message,
    );
  } on MdbNotFoundException catch (e) {
    // diagnostics: silent — rethrown as a typed failure, as above.
    throw DanceOrganiserReadException(
      DanceOrganiserReadFailure.noDancesTable,
      e.message,
    );
  } on MdbException catch (e) {
    // diagnostics: silent — rethrown as a typed failure, as above.
    throw DanceOrganiserReadException(
      DanceOrganiserReadFailure.notAccessDatabase,
      e.message,
    );
  }
}

/// [readDanceOrganiserDatabase] on a short-lived background isolate: a large
/// database takes long enough to read that the review screen would freeze on
/// the UI isolate. Throws what it throws.
Future<DanceOrganiserDatabase> readDanceOrganiserDatabaseInIsolate(
  Uint8List bytes,
) => runOnIsolateWithBytes(bytes, readDanceOrganiserDatabase);

/// The table in [names] called [wanted], ignoring case as Access does.
String? _tableNamed(List<String> names, String wanted) {
  final lower = wanted.toLowerCase();
  for (final name in names) {
    if (name.toLowerCase() == lower) return name;
  }
  return null;
}

/// [row] keyed by the spelling the core reads ([kDanceOrganiserDanceColumns]),
/// whatever case the file stores a column name in.
Map<String, Object?> _canonicalColumns(Map<String, Object?> row) {
  final canonical = {
    for (final column in kDanceOrganiserDanceColumns)
      column.toLowerCase(): column,
  };
  return {
    for (final entry in row.entries)
      canonical[entry.key.toLowerCase()] ?? entry.key: entry.value,
  };
}
