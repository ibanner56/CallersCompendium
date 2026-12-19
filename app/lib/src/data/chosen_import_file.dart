import 'dart:convert';

import '../../l10n/app_localizations.dart';
import 'import_io.dart';
import 'import_work_runner.dart';

/// What the import screen shows for a file chosen with **Choose file…**
/// instead of pouring it into the editable paste box (#3131): its name, the
/// kind of file, its size and, for a file of dances, how many it holds.
///
/// Display only. The file's content still reaches the importer unchanged.

/// The `importReviewChosenFileKind` select key for a file named [name], or,
/// when the picker gave no name, for the byte source [kind] it was chosen
/// for. `other` when neither says. An extension whose source is not among
/// [available] names nothing: such a file is read as text by the selected
/// source, so calling it, say, a spreadsheet would name an importer that
/// does not run.
String chosenImportFileKindKey(
  String? name,
  ImportSourceKind kind, {
  required Set<ImportSourceKind> available,
}) {
  if (name != null) {
    final byName = importSourceKindForFileName(name);
    if (byName != null && available.contains(byName)) return _kindKey(byName);
    if (name.toLowerCase().endsWith('.json')) return 'json';
    return 'other';
  }
  return _kindKey(kind);
}

String _kindKey(ImportSourceKind kind) => switch (kind) {
  ImportSourceKind.genericJson => 'share',
  ImportSourceKind.callersCompanionUsr => 'usr',
  ImportSourceKind.danceOrganiser => 'mdb',
  ImportSourceKind.csv => 'csv',
  ImportSourceKind.textDocument => 'text',
  _ => 'other',
};

/// [bytes] as the chosen-file summary states a size: whole kilobytes, rounded
/// up so a non-empty file never reads 0 KB, below 1 MB; megabytes to one decimal
/// place from there.
String chosenImportFileSize(AppLocalizations l10n, int bytes) {
  const mb = 1024 * 1024;
  if (bytes < mb) {
    return l10n.importReviewChosenFileSizeKb((bytes / 1024).ceil());
  }
  return l10n.importReviewChosenFileSizeMb(
    (bytes / mb * 10).roundToDouble() / 10,
  );
}

/// How many dances and programs a chosen text file holds, read from its JSON
/// the way the importers find them: a root array of dances, or an object with
/// a `dances` (or The Caller's Box's `records`) array and, in a Caller's
/// Compendium file, a `programs` array. `null` when the text is not JSON of
/// that shape, so the summary claims no count it did not read.
///
/// The count is of the entries in the file. Any that cannot be read are said
/// at review, which counts them apart.
///
/// Pure, so it can run on a worker ([countChosenImportFileOnWorker]): a file
/// can be tens of megabytes.
({int dances, int programs})? countChosenImportFile(String text) {
  final Object? root;
  try {
    root = jsonDecode(text);
  } on FormatException {
    // diagnostics: silent — not JSON; the summary just shows no count.
    return null;
  }
  if (root is List) return (dances: root.length, programs: 0);
  if (root is! Map) return null;
  final dances = root['dances'] ?? root['records'];
  if (dances is! List) return null;
  final programs = root['programs'];
  return (
    dances: dances.length,
    programs: programs is List ? programs.length : 0,
  );
}

/// [countChosenImportFile] on the import worker ([importWorkRunner]).
///
/// Top-level on purpose: a closure built inside a widget's State shares its
/// context with the State's other closures, captures the State, and cannot be
/// sent to a worker isolate, so the count would never arrive (#3131 review).
Future<({int dances, int programs})?> countChosenImportFileOnWorker(
  String text,
) => importWorkRunner(() => countChosenImportFile(text));
