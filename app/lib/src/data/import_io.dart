import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import 'backup_io.dart' show kMaxBackupFileBytes;
import 'file_dialog_labels.dart';
import 'picker_copy.dart';
import 'picker_extensions.dart';
import 'dance_organiser_mdb_reader.dart';
import 'usr_archive_isolate.dart';

/// Hard cap on the size of a **local file** chosen for import, in bytes.
///
/// A picked file is **untrusted input** (OWASP A04 Insecure Design / A05
/// Security Misconfiguration — uncontrolled resource consumption): the native
/// open-file dialog hands us an arbitrary file (often originally sourced from a
/// "safer" community site, but still not to be trusted). We refuse anything
/// larger than this by reading the file as a **bounded stream** and failing
/// closed the instant more than this many bytes have been consumed (see
/// [readCappedBytes]), so a hostile or accidental multi-gigabyte file can't
/// exhaust memory. We deliberately do **not** trust a separate [XFile.length]
/// probe: a file can grow or be swapped between the probe and the read (a
/// TOCTOU window), so the cap is enforced *during* consumption, not before it.
/// 25 MiB is deliberately **aligned with the archive intake cap**
/// (`kMaxIncomingArchiveBytes`) and sits far above any real Compendium share
/// bundle while bounding the blast radius. The Caller's Companion `.USR` path has
/// its own, higher cap ([kMaxImportUsrBytes]) and adds *structural* bounds on
/// top of it (see `FmpReadLimits`) because the FileMaker reader's
/// per-table traversal makes a small-but-pathological file quadratic in work.
const int kMaxImportFileBytes = 25 * 1024 * 1024;

/// Hard cap on the size of a picked Caller's Companion `.USR`, in bytes.
///
/// Higher than [kMaxImportFileBytes] because a `.USR` is a FileMaker container
/// that grows with the user's own data: the ~20 MB shipped sample is already
/// close to the general cap, a tester's real file measured ~30 MB, and a
/// modelled ~20,000-dance library (Caller's Box scale, with FileMaker's own
/// indexes) is ~237 MiB. The share-bundle text path and the archive intake keep
/// the 25 MiB cap — only the `.USR` byte path is widened. Enforced the same way
/// (a bounded stream, failing closed the moment the cap is crossed), so the
/// raise costs up to this many bytes of buffered input — one buffer, sized from
/// the file's length up front and filled in place — before the structural
/// bounds in `FmpReadLimits` take over, and more once the reader has decoded the
/// file.
/// `kMaxFmpSectors` is sized to this cap (256 MiB of 4 KiB sectors); raise them
/// together, or the sector guard becomes the effective ceiling.
const int kMaxImportUsrBytes = 256 * 1024 * 1024;

/// Hard cap on the size of a picked Dance Organiser database (`DanceOrg.mdb`,
/// #2806), in bytes.
///
/// The installer's own database, holding Colin Hume's ~3,000 dances and his
/// events, is about 16 MB, and Access files grow with use and are compacted
/// only by hand. The cap matches [kMaxImportUsrBytes], the other database
/// import's, and is enforced the same way (a bounded stream that fails closed
/// the moment it is crossed); `mdb_reader` bounds its own reads by the file's
/// size beyond that.
const int kMaxImportDanceOrganiserBytes = 256 * 1024 * 1024;

/// Raised when a picked import file exceeds its cap ([kMaxImportFileBytes], or
/// [kMaxImportUsrBytes] for a `.USR`), so the oversized case is rejected
/// *without* buffering the whole file into memory
/// (the bounded read abandons the stream as soon as the cap is crossed).
///
/// Carries only the typed [length] and [maxBytes] — no user prose. The
/// presentation layer maps this to a localized message (see
/// `importFileTooLargeMessage` in
/// `import_error_labels.dart`); the data layer never bakes English in.
class ImportFileTooLargeException implements Exception {
  const ImportFileTooLargeException(
    this.length, {
    this.maxBytes = kMaxImportFileBytes,
  });

  /// The number of bytes consumed before the cap tripped (always greater than
  /// the cap; kept for diagnostics/tests — never shown to the user).
  final int length;

  /// The cap that was exceeded (the `.USR` path uses a higher one than the
  /// text/JSON path). Shown to the user, rounded down to whole MiB, so the
  /// message can name the limit that actually applied.
  final int maxBytes;

  @override
  String toString() => 'ImportFileTooLargeException(length: $length)';
}

/// Raised instead of [ImportFileTooLargeException] when a file begins with a
/// full backup's envelope ([startsWithBackupEnvelope]) and is no larger than a
/// backup may be, so the user is sent to Restore rather than told the file is
/// too large. A `.csv`, `.txt` or `.md` file is judged this way at any size
/// that is within a backup's, even under its import cap
/// ([readImportCsvTextBytesCapped]).
///
/// Carries only the typed [length] read — no user prose.
class ImportFileIsBackupException implements Exception {
  const ImportFileIsBackupException(this.length);

  /// The number of bytes read (kept for diagnostics/tests — never shown).
  final int length;

  @override
  String toString() => 'ImportFileIsBackupException(length: $length)';
}

/// How many leading bytes [startsWithBackupEnvelope] looks at.
const int kBackupEnvelopeSniffBytes = 1024;

const List<int> _backupEnvelopeKey = [
  0x22, 0x62, 0x61, 0x63, 0x6B, 0x75, 0x70, 0x43, 0x6F, 0x6E, 0x74, 0x61, //
  0x69, 0x6E, 0x65, 0x72, 0x22, // "backupContainer"
];

/// Whether [head], the first bytes of a file or response, opens a full
/// backup's envelope: optional JSON whitespace, `{`, then `"backupContainer"`
/// as the first key, followed by `:`. Only the first
/// [kBackupEnvelopeSniffBytes] bytes are looked at.
///
/// This is the cheap check for a file too large to read as an import, and for
/// a `.csv`, `.txt` or `.md` file at any size ([readImportCsvTextBytesCapped]),
/// so it is never parsed: `encodeBackup` writes the envelope's version first,
/// and a file that opens this way but is damaged is Restore's to refuse. Other
/// files within the import cap are judged by `isBackupContainerJson` instead,
/// which accepts the key anywhere in the root object, unless the text is longer than
/// [importMaxResponseBytes] characters: then, like this sniff, it needs the key
/// to open the object.
bool startsWithBackupEnvelope(List<int> head) {
  final end = math.min(head.length, kBackupEnvelopeSniffBytes);
  var i = 0;
  int skipSpace(int i) {
    while (i < end) {
      final b = head[i];
      if (b != 0x20 && b != 0x09 && b != 0x0A && b != 0x0D) break;
      i++;
    }
    return i;
  }

  i = skipSpace(i);
  if (i >= end || head[i] != 0x7B) return false; // {
  i = skipSpace(i + 1);
  if (i + _backupEnvelopeKey.length > end) return false;
  for (final b in _backupEnvelopeKey) {
    if (head[i++] != b) return false;
  }
  i = skipSpace(i);
  return i < end && head[i] == 0x3A; // :
}

/// The first [kBackupEnvelopeSniffBytes] of [buffered] bytes followed by
/// [next].
List<int> _envelopeHead(List<int> buffered, List<int> next) {
  if (buffered.length >= kBackupEnvelopeSniffBytes) {
    return buffered.sublist(0, kBackupEnvelopeSniffBytes);
  }
  return [
    ...buffered,
    ...next.take(kBackupEnvelopeSniffBytes - buffered.length),
  ];
}

/// Reads [stream] fully into memory, but **fails closed** the instant more than
/// [maxBytes] bytes have been consumed — throwing [ImportFileTooLargeException]
/// and abandoning the stream *without* buffering the remainder. Enforcing the
/// cap during consumption (rather than trusting a prior [XFile.length]) closes
/// the TOCTOU window: a file that grows or is swapped after it was picked still
/// can't push peak allocation past ~[maxBytes], because we stop reading the
/// moment the bound is crossed. A file of exactly [maxBytes] is accepted (the
/// boundary is inclusive), mirroring the archive intake cap.
///
/// [sizeHint], when given, is **only an allocation hint**: the buffer starts at
/// that size (ignored when over [maxBytes]) so a large file is filled in place instead
/// of being collected as chunks and then joined into a second buffer, which held
/// about twice the file in memory at once (measured: 613 MB peak for a 249 MB
/// file, against 378 MB preallocated). A wrong hint — a file that grew, shrank
/// or was swapped — costs nothing worse than that old peak: the buffer grows if
/// the stream outruns it, the cap is still enforced from what actually arrives,
/// and an overshooting hint is trimmed away.
///
/// With [backupMaxBytes] (above [maxBytes]), a stream that crosses [maxBytes]
/// but opens a full backup's envelope ([startsWithBackupEnvelope]) is not
/// refused as too large there: what was buffered is dropped and the rest is
/// counted, not kept, until the stream ends — then it throws
/// [ImportFileIsBackupException] — or until it crosses [backupMaxBytes], when
/// it throws [ImportFileTooLargeException] after all. So no more than
/// [maxBytes] is ever held, and no more than [backupMaxBytes] (plus one chunk)
/// is ever read.
///
/// Stream-typed (rather than [XFile]-typed) so the fail-closed behaviour is
/// unit-testable against a synthetic multi-chunk stream that keeps producing
/// data, with no real file or picker plugin.
Future<Uint8List> readCappedBytes(
  Stream<List<int>> stream, {
  int maxBytes = kMaxImportFileBytes,
  int? sizeHint,
  int? backupMaxBytes,
}) async {
  // A hint over the cap is not used: such a file is refused, or, as a backup,
  // counted rather than kept, so filling a buffer of the whole cap is waste.
  final hint = math.max(0, sizeHint ?? 0);
  var capacity = hint > maxBytes ? 0 : hint;
  var buffer = Uint8List(capacity);
  var length = 0;
  // Set once the stream is known to be a backup over [maxBytes]: the bytes
  // counted so far, none of them kept.
  int? backupLength;
  await for (final chunk in stream) {
    if (backupLength != null) {
      backupLength += chunk.length;
      if (backupLength > backupMaxBytes!) {
        throw ImportFileTooLargeException(backupLength, maxBytes: maxBytes);
      }
      continue;
    }
    final total = length + chunk.length;
    if (total > maxBytes) {
      if (backupMaxBytes != null &&
          backupMaxBytes > maxBytes &&
          startsWithBackupEnvelope(
            _envelopeHead(Uint8List.sublistView(buffer, 0, length), chunk),
          )) {
        buffer = Uint8List(0);
        length = 0;
        backupLength = total;
        if (total > backupMaxBytes) {
          throw ImportFileTooLargeException(total, maxBytes: maxBytes);
        }
        continue;
      }
      // `await for` cancels the subscription when we throw, so we never read
      // (or buffer) the rest of the file — allocation stays bounded even if the
      // underlying file keeps growing.
      throw ImportFileTooLargeException(total, maxBytes: maxBytes);
    }
    if (total > capacity) {
      // The stream outran the hint (or there was none): grow geometrically, but
      // never past the cap, which was just checked.
      capacity = math.min(math.max(total, capacity * 2), maxBytes);
      buffer = Uint8List(capacity)..setRange(0, length, buffer);
    }
    buffer.setRange(length, total, chunk);
    length = total;
  }
  if (backupLength != null) throw ImportFileIsBackupException(backupLength);
  if (length == capacity) return buffer;
  final used = Uint8List.sublistView(buffer, 0, length);
  // A view pins the whole buffer; only worth keeping when little is wasted.
  return length >= capacity * 0.9 ? used : Uint8List.fromList(used);
}

/// Reads [file]'s raw bytes, failing closed via [readCappedBytes] if the file
/// exceeds [maxBytes]. Consumes [XFile.openRead] so the cap is enforced *while*
/// reading — an oversized (or mid-read growing) file is never fully buffered,
/// unlike checking `length()` and then reading the whole file, which trusts a
/// stale length and still allocates the whole file. [XFile.length] is consulted only to size
/// the buffer up front (see [readCappedBytes]'s `sizeHint`), never to decide
/// whether the file is acceptable. Split out from [pickImportUsrFile] so the cap
/// is unit-testable without the native picker (tests inject an [XFile] + a small
/// [maxBytes], mirroring `ArchiveIntakeService`). [backupMaxBytes] is passed
/// on to [readCappedBytes].
Future<Uint8List> readImportBytesCapped(
  XFile file, {
  int maxBytes = kMaxImportFileBytes,
  int? backupMaxBytes,
}) async {
  int? hint;
  try {
    hint = await file.length();
  } on Object {
    // diagnostics: silent — the size is only an allocation hint; without it the
    // read is merely less frugal, and nothing about the file is lost or hidden.
    hint = null;
  }
  return readCappedBytes(
    file.openRead(),
    maxBytes: maxBytes,
    sizeHint: hint,
    backupMaxBytes: backupMaxBytes,
  );
}

/// Reads a picked `.USR` [file]'s bytes under [kMaxImportUsrBytes] — the
/// `.USR`-specific counterpart to [readImportBytesCapped]'s general cap. Split
/// out from [pickImportUsrFile] so the `.USR` cap is unit-testable without the
/// native picker.
Future<Uint8List> readImportUsrBytesCapped(
  XFile file, {
  int maxBytes = kMaxImportUsrBytes,
}) => readImportBytesCapped(file, maxBytes: maxBytes);

/// Reads [file]'s text, failing closed via [readImportBytesCapped] if the file
/// exceeds [maxBytes] *before* it is decoded to a string. The byte cap is
/// enforced while streaming (never trusting a prior length probe); only once
/// the whole content is confirmed within the cap is it UTF-8 decoded. The text
/// counterpart to [readImportBytesCapped] (used by the share-bundle path).
Future<String> readImportTextCapped(
  XFile file, {
  int maxBytes = kMaxImportFileBytes,
}) async {
  final bytes = await readImportBytesCapped(file, maxBytes: maxBytes);
  return utf8.decode(bytes);
}

/// Prompts the user to choose a source file for an import and returns its
/// contents, or `null` if they cancelled. See [pickImportFile] for the default
/// implementation; widget tests override this seam to return canned text so no
/// real file/picker plugin is invoked.
///
/// Mirrors [BackupPicker] in `backup_io.dart` — the import experience reuses the
/// same file-picker / paste-fallback shape as backup restore (ROADMAP 6.3).
typedef ImportPicker = Future<String?> Function();

/// Default [ImportPicker]: opens the native open-file dialog (via
/// `file_selector`), restricted to Compendium share bundles, and reads the
/// chosen file's text. Returns `null` when the user cancels.
///
/// Accepts both the app's dedicated share-bundle type — extension `.ccshare`,
/// exported UTI `org.callerscompendium.compendiumApp.share` (issue #298, PR 2) —
/// **and** plain `.json`/`public.json` for backward compatibility with bundles
/// produced before the dedicated type existed. The payload is the same
/// canonical Caller's Compendium JSON in either case; the extension only decides
/// whether the OS hands the file to this app, never how it is read.
///
/// **Which importer consumes it depends on the payload, not the extension**
/// (issue #874): the review screen decodes text carrying `"programs"` as a
/// [CompendiumArchive] and commits it through `CompendiumArchiveImporter`
/// (dances *and* programs, choreographers and venues); anything else falls
/// through to the dance-only `GenericJsonAdapter`. A `.ccshare` file picked here
/// therefore imports its program too — before #874 it did not, which was the
/// defect that issue fixed. The review flow itself is adapter-agnostic; a future
/// source (CallersBox/ContraDB) can supply its own picker/type group without
/// changing the queue UI.
Future<String?> pickImportFile() async {
  final file = await openFile(acceptedTypeGroups: [importJsonTypeGroup()]);
  if (file == null) return null;
  return readPickedFile(file, readImportTextCapped);
}

/// A file chosen in the import dialog: its [name] (as the picker reports it)
/// and raw [bytes]. Unlike [ImportPicker] this keeps the file name, so the
/// review screen can recognize a special file type from its extension.
class PickedImportFile {
  const PickedImportFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;
}

/// Prompts the user to choose an import file and returns it with its name, or
/// `null` if they cancelled. Widget tests override this seam (via
/// `ImportReviewScreen.filePicker`) so no real picker plugin is invoked.
typedef ImportFilePicker = Future<PickedImportFile?> Function();

/// The import source a picked file's extension identifies, or `null` when the
/// extension says nothing about the source.
///
/// Only the dedicated file types are recognized: `.ccshare` (a Caller's
/// Compendium share bundle), `.usr` (a Caller's Companion export), `.mdb` (a
/// Dance Organiser database, #2806), `.csv` (a spreadsheet, #2329) and `.txt`
/// or `.md` (the caller's own notes, #2330). A plain
/// `.json` is deliberately **not** claimed: The Caller's Box and others serve
/// JSON too, so the extension does not say which source it came from. Matching
/// is case-insensitive (`.USR` is how Caller's Companion names its export).
ImportSourceKind? importSourceKindForFileName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.ccshare')) return ImportSourceKind.genericJson;
  if (lower.endsWith('.usr')) return ImportSourceKind.callersCompanionUsr;
  if (lower.endsWith('.mdb')) return ImportSourceKind.danceOrganiser;
  if (lower.endsWith('.csv')) return ImportSourceKind.csv;
  if (lower.endsWith('.txt') || lower.endsWith('.md')) {
    return ImportSourceKind.textDocument;
  }
  return null;
}

/// Default [ImportFilePicker]: opens the native open-file dialog restricted to
/// the file types the import screen understands (`.ccshare`, `.json`, `.usr`,
/// `.mdb`, `.csv`, `.txt`, `.md`) and reads the chosen file's bytes — under
/// [kMaxImportUsrBytes] for a `.usr`, [kMaxImportDanceOrganiserBytes] for a
/// `.mdb`, [kMaxCsvImportBytes] for a `.csv`,
/// `.txt` or `.md`, [kMaxImportFileBytes] otherwise. Returns `null` when the
/// user cancels.
Future<PickedImportFile?> pickImportAnyFile() async {
  final file = await openFile(
    acceptedTypeGroups: [
      importJsonTypeGroup(),
      importUsrTypeGroup(),
      importDanceOrganiserTypeGroup(),
      importCsvTypeGroup(),
      importTextDocumentTypeGroup(),
    ],
  );
  if (file == null) return null;
  final bytes = await readPickedFile(file, readImportAnyFileBytes);
  return PickedImportFile(name: file.name, bytes: bytes);
}

/// Reads a `.csv`, `.txt` or `.md` [file] under [kMaxCsvImportBytes]. A full
/// backup (a backup renamed with one of these extensions) throws
/// [ImportFileIsBackupException] rather than being read as a spreadsheet or a
/// text document, so it is sent to Restore, as a backup under any other
/// extension is. That is checked from the file's opening bytes
/// ([startsWithBackupEnvelope]), at any size, so a backup under the cap is
/// refused as well as one over it. Over the cap, a backup up to
/// [kMaxBackupFileBytes] throws the same exception rather than
/// [ImportFileTooLargeException]. Shared by [readImportAnyFileBytes] and the
/// spreadsheet and text-document pickers, so they give the same cap and the
/// same backup handling.
Future<Uint8List> readImportCsvTextBytesCapped(XFile file) async {
  // A file over the backup cap is too large, as one under any other name is,
  // so it is not sniffed; it falls through to the reader, which says so. The
  // length is only read here, and a failure to read it leaves the sniff to
  // the reader, as [readImportBytesCapped] does with its size hint.
  int? length;
  try {
    length = await file.length();
  } on Object {
    // diagnostics: silent — the length is only a size hint here.
    length = null;
  }
  if ((length == null || length <= kMaxBackupFileBytes) &&
      startsWithBackupEnvelope(await _readOpeningBytes(file))) {
    throw ImportFileIsBackupException(length ?? 0);
  }
  return readImportBytesCapped(
    file,
    maxBytes: kMaxCsvImportBytes,
    backupMaxBytes: kMaxBackupFileBytes,
  );
}

/// The first [kBackupEnvelopeSniffBytes] bytes of [file] (fewer if it is
/// shorter). On a native file only those bytes are read; a web file is one
/// chunk and is read whole by the platform, so the sniff is not cheaper there.
Future<List<int>> _readOpeningBytes(XFile file) async {
  final head = <int>[];
  await for (final chunk in file.openRead()) {
    head.addAll(chunk.take(kBackupEnvelopeSniffBytes - head.length));
    if (head.length >= kBackupEnvelopeSniffBytes) break;
  }
  return head;
}

/// Reads a file chosen with [pickImportAnyFile] under the cap its extension
/// names: [kMaxImportUsrBytes] for a `.usr`, [kMaxImportDanceOrganiserBytes]
/// for a `.mdb`, [kMaxCsvImportBytes] for a
/// `.csv`, `.txt` or `.md`, [kMaxImportFileBytes] otherwise. A full backup
/// saved with a `.csv`, `.txt` or `.md` name throws [ImportFileIsBackupException]
/// at any size ([readImportCsvTextBytesCapped]); with another extension, a
/// backup over the cap but within [kMaxBackupFileBytes] does. Either way it is
/// sent to Restore. Split out so the caps are testable without the native
/// picker.
@visibleForTesting
Future<Uint8List> readImportAnyFileBytes(XFile file) =>
    switch (importSourceKindForFileName(file.name)) {
      ImportSourceKind.callersCompanionUsr => readImportBytesCapped(
        file,
        maxBytes: kMaxImportUsrBytes,
      ),
      ImportSourceKind.danceOrganiser => readImportBytesCapped(
        file,
        maxBytes: kMaxImportDanceOrganiserBytes,
      ),
      ImportSourceKind.csv ||
      ImportSourceKind.textDocument => readImportCsvTextBytesCapped(file),
      _ => readImportBytesCapped(
        file,
        maxBytes: kMaxImportFileBytes,
        backupMaxBytes: kMaxBackupFileBytes,
      ),
    };

/// Prompts the user to choose a **binary** source file for an import and returns
/// its raw bytes, or `null` if they cancelled. See [pickImportUsrFile] for the
/// default implementation; widget tests override this seam (via
/// [ImportSource.bytePicker]) to return canned bytes so no real picker plugin is
/// invoked.
///
/// Distinct from [ImportPicker] because binary sources (Caller's Companion
/// `.USR`, a FileMaker 12 database) must be read as bytes, not decoded as text.
typedef ImportBytePicker = Future<Uint8List?> Function();

/// Default [ImportBytePicker]: opens the native open-file dialog (via
/// `file_selector`), restricted to `.usr`, and reads the chosen file's bytes.
/// Returns `null` when the user cancels.
///
/// Wired for the Caller's Companion `.USR` migration (`docs/ROADMAP-archive.md`
/// 6.5): the `.USR` is a binary FileMaker 12 container, so the review flow
/// needs the raw bytes to hand to `CallersCompanionUsrAdapter` (via
/// `options['bytes']`),
/// not a decoded string.
Future<Uint8List?> pickImportUsrFile() async {
  final file = await openFile(acceptedTypeGroups: [importUsrTypeGroup()]);
  if (file == null) return null;
  return readPickedFile(file, readImportUsrBytesCapped);
}

/// Default [ImportBytePicker] for a Dance Organiser database (#2806): opens
/// the native open-file dialog restricted to `.mdb` and reads the chosen
/// file's bytes under [kMaxImportDanceOrganiserBytes]. The bytes go to
/// `DanceOrganiserAdapter`, which reads them with `mdb_reader` on a
/// background isolate. Returns `null` when the user cancels.
Future<Uint8List?> pickImportDanceOrganiserFile() async {
  final file = await openFile(
    acceptedTypeGroups: [importDanceOrganiserTypeGroup()],
  );
  if (file == null) return null;
  return readPickedFile(file, readImportDanceOrganiserBytesCapped);
}

/// Reads a picked Dance Organiser [file]'s bytes under
/// [kMaxImportDanceOrganiserBytes]. Split out from
/// [pickImportDanceOrganiserFile] so the cap is testable without the native
/// picker.
Future<Uint8List> readImportDanceOrganiserBytesCapped(
  XFile file, {
  int maxBytes = kMaxImportDanceOrganiserBytes,
}) => readImportBytesCapped(file, maxBytes: maxBytes);

/// The file-type filter behind [pickImportDanceOrganiserFile].
@visibleForTesting
XTypeGroup importDanceOrganiserTypeGroup({bool? isLinux}) => XTypeGroup(
  label: FileDialogLabels.current.fileDialogTypeDanceOrganiser,
  extensions: pickerExtensions(['mdb'], isLinux),
  uniformTypeIdentifiers: const ['com.microsoft.access.mdb', 'public.data'],
  mimeTypes: const [
    'application/x-msaccess',
    'application/vnd.ms-access',
    'application/msaccess',
  ],
);

/// Default [ImportBytePicker] for a spreadsheet (#2329): opens the native
/// open-file dialog restricted to `.csv` and reads the chosen file's bytes,
/// under [kMaxCsvImportBytes] (a backup in it, at any size:
/// [readImportCsvTextBytesCapped]).
/// The bytes, not decoded text, go to the review
/// screen, which refuses a file that is not UTF-8 ([decodeCsvBytes]) rather
/// than importing mojibake. Returns `null` when the user cancels.
Future<Uint8List?> pickImportCsvFile() async {
  final file = await openFile(acceptedTypeGroups: [importCsvTypeGroup()]);
  if (file == null) return null;
  return readPickedFile(file, readImportCsvTextBytesCapped);
}

/// The file-type filter behind [pickImportCsvFile]. Its label is the format
/// name, not prose, so it stays a literal (as the JSON bundle filter's does).
@visibleForTesting
XTypeGroup importCsvTypeGroup({bool? isLinux}) => XTypeGroup(
  label: 'CSV',
  extensions: pickerExtensions(['csv'], isLinux),
  uniformTypeIdentifiers: const ['public.comma-separated-values-text'],
  mimeTypes: const ['text/csv', 'text/comma-separated-values'],
);

/// Default [ImportBytePicker] for a text or Markdown file of dances (#2330):
/// opens the native open-file dialog restricted to `.txt` and `.md` and reads
/// the chosen file's bytes, under [kMaxCsvImportBytes], as a spreadsheet's
/// are. Returns `null` when the user cancels.
Future<Uint8List?> pickImportTextDocumentFile() async {
  final file = await openFile(
    acceptedTypeGroups: [importTextDocumentTypeGroup()],
  );
  if (file == null) return null;
  return readPickedFile(file, readImportCsvTextBytesCapped);
}

/// The file-type filter behind [pickImportTextDocumentFile]: `.txt` and
/// `.md` only (a Word file is not offered, #2330). Its label names the
/// formats, so it stays a literal.
@visibleForTesting
XTypeGroup importTextDocumentTypeGroup({bool? isLinux}) => XTypeGroup(
  label: 'TXT, MD',
  extensions: pickerExtensions(['txt', 'md'], isLinux),
  uniformTypeIdentifiers: const [
    'public.plain-text',
    'net.daringfireball.markdown',
  ],
  mimeTypes: const ['text/plain', 'text/markdown', 'text/x-markdown'],
);

/// The file-type filter behind [pickImportFile].
///
/// **Android also accepts `application/octet-stream`** (PLAT-4). Android's
/// picker filters by MIME type, not extension, and nothing on the device knows
/// `.ccshare`, so a saved share file is usually typed as a generic binary and
/// would be greyed out under `application/json` alone. The cost is that the
/// picker then offers any file of an unknown type; the app tells the caller
/// plainly when what they picked is not a share file, and nothing is imported
/// before review. Other platforms keep the narrow filter: GTK treats
/// `application/octet-stream` as a supertype of every file, so adding it there
/// would show all files.
@visibleForTesting
XTypeGroup importJsonTypeGroup({bool? isLinux, bool? isAndroid}) => XTypeGroup(
  label: FileDialogLabels.current.fileDialogTypeCompendiumShare,
  extensions: pickerExtensions(['ccshare', 'json'], isLinux),
  uniformTypeIdentifiers: [
    'org.callerscompendium.compendiumApp.share',
    'public.json',
  ],
  mimeTypes: [
    'application/json',
    if (isAndroid ?? Platform.isAndroid) 'application/octet-stream',
  ],
);

/// The file-type filter behind [pickImportUsrFile].
@visibleForTesting
XTypeGroup importUsrTypeGroup({bool? isLinux}) => XTypeGroup(
  label: FileDialogLabels.current.fileDialogTypeCompanionUsr,
  extensions: pickerExtensions(['usr'], isLinux),
  // FileMaker's `.usr` has no registered UTI/MIME; match on extension only.
  uniformTypeIdentifiers: ['public.data'],
);

/// Fetches the text body of an import source over HTTP and returns it, or
/// throws a [UrlFetchException] with a user-presentable message. See
/// [fetchImportUrl] for the default implementation; tests override this seam to
/// return canned text (or throw) so no real network call is made.
///
/// Mirrors [ImportPicker] above — HTTP transport lives in the app layer only,
/// so the pure-Dart core adapters never perform I/O. The fetched body lands in
/// the same review-screen input as the file/paste paths (it is written into the
/// paste field), so it is routed the same way: a payload carrying `"programs"`
/// decodes as a [CompendiumArchive] and commits through
/// `CompendiumArchiveImporter`, and anything else goes to the dance-only
/// `GenericJsonAdapter`. The source URL is stashed on `ImportRequest.uri` for
/// provenance. A future source (CallersBox/ContraDB link) can reuse this seam
/// without changing the queue.
typedef UrlFetcher = Future<String> Function(String url);

/// Why a [UrlFetcher] / URL builder / online-import step failed.
///
/// A discriminator carried by [UrlFetchException] so the data/service layer
/// never bakes user prose into an exception. The presentation layer maps each
/// reason to a localized message (see `importErrorMessage` in
/// `import_error_labels.dart`). Reasons whose message embeds a dynamic value
/// carry it as a typed field on the exception ([UrlFetchException.statusCode],
/// [UrlFetchException.timeoutSeconds]) — never as pre-formatted text and never
/// echoing a URL, path, or raw lower-layer/server error (OWASP; CWE-209).
enum UrlFetchFailureReason {
  // Generic URL import (fetchImportUrl / _guardFetchUri / _sendGuarded).
  emptyUrl,
  invalidUrl,
  insecureScheme,

  /// A destination the fetch layer refuses to reach: a private/reserved network
  /// address ([isBlockedImportHost]), or a redirect hop that left the source
  /// allowlist a fetch was pinned to (see [_redirectAllowlistFor]). Both are
  /// "that URL points somewhere this app will not import from" as far as the
  /// user is concerned, so they share one non-leaking message rather than
  /// telling an attacker which guard caught them.
  blockedHost,
  tooManyRedirects,
  responseTooLarge,

  /// The response is a full backup (its envelope starts the body) too large
  /// for an import but small enough to restore, so the user is sent to Restore.
  backupFile,
  timeout,
  unreachable,
  httpStatus,
  emptyResponse,
  // A URL shared through the operating system matched no supported import type.
  unsupportedSharedLink,

  /// A calendar import (#2352) fetched something that is not an iCalendar
  /// document — most often an HTML page, such as a private Google Calendar's
  /// ordinary link instead of its iCal address.
  notACalendar,
  // The Caller's Box.
  callersBoxEmptyInput,
  callersBoxInvalidUrl,
  callersBoxMissingId,
  callersBoxEmptySearch,
  callersBoxUnreachable,

  /// A fetch for The Caller's Box timed out. The shared fetcher throws the
  /// generic [timeout]; `attributeFetchFailure` re-labels it with this reason
  /// so the message names the source rather than "the URL". Carries
  /// [UrlFetchException.timeoutSeconds].
  callersBoxTimeout,
  callersBoxHttpStatus,
  callersBoxEmptyPage,
  callersBoxNoImportableDance,
  callersBoxImportFailed,
  callersBoxUnsupportedHost,
  // ContraDB.
  contraDbEmptyTitle,
  contraDbUnsupportedFigure,
  contraDbUnsupportedAdvanced,
  contraDbEmptyDanceInput,
  contraDbInvalidDanceUrl,
  contraDbMissingDanceId,
  contraDbEmptyProgramInput,
  contraDbInvalidProgramUrl,
  contraDbMissingProgramId,
  contraDbInvalidProgramLink,
  contraDbUnsupportedHost,
  contraDbUnreachable,

  /// A fetch for ContraDB timed out; the ContraDB twin of [callersBoxTimeout].
  /// Carries [UrlFetchException.timeoutSeconds].
  contraDbTimeout,
  contraDbHttpStatus,
  contraDbEmptyResponse,
  contraDbNoImportableDance,
  contraDbImportFailed,
  // Shared by the Caller's Box + ContraDB search transports (identical wording).
  searchTimeout,
}

/// Raised by a [UrlFetcher] (or a URL builder / online-import step) when a URL
/// import cannot be completed.
///
/// Carries a typed [reason] discriminator plus any dynamic values as typed
/// fields — never pre-formatted user prose, and never a URL, path, or raw
/// lower-layer/server error (OWASP; CWE-209). The presentation layer maps
/// [reason] (with [statusCode] / [timeoutSeconds]) to a localized message.
class UrlFetchException implements Exception {
  const UrlFetchException(this.reason, {this.statusCode, this.timeoutSeconds})
    : assert(
        // An HTTP-status reason must carry the status code it describes.
        !(reason == UrlFetchFailureReason.httpStatus ||
                reason == UrlFetchFailureReason.callersBoxHttpStatus ||
                reason == UrlFetchFailureReason.contraDbHttpStatus) ||
            statusCode != null,
        'statusCode is required for an HTTP-status reason',
      ),
      assert(
        // A timeout reason must carry the elapsed seconds it describes.
        !(reason == UrlFetchFailureReason.timeout ||
                reason == UrlFetchFailureReason.searchTimeout ||
                reason == UrlFetchFailureReason.callersBoxTimeout ||
                reason == UrlFetchFailureReason.contraDbTimeout) ||
            timeoutSeconds != null,
        'timeoutSeconds is required for a timeout reason',
      );

  /// What went wrong.
  final UrlFetchFailureReason reason;

  /// The HTTP status code, for [UrlFetchFailureReason.httpStatus] /
  /// [UrlFetchFailureReason.callersBoxHttpStatus] /
  /// [UrlFetchFailureReason.contraDbHttpStatus]; `null` otherwise.
  final int? statusCode;

  /// The elapsed timeout in whole seconds, for [UrlFetchFailureReason.timeout] /
  /// [UrlFetchFailureReason.searchTimeout] /
  /// [UrlFetchFailureReason.callersBoxTimeout] /
  /// [UrlFetchFailureReason.contraDbTimeout]; `null` otherwise.
  final int? timeoutSeconds;

  /// Debug-only, non-prose form (safe for logs — no user prose, no URL/path).
  @override
  String toString() =>
      'UrlFetchException(${reason.name}'
      '${statusCode != null ? ', statusCode: $statusCode' : ''}'
      '${timeoutSeconds != null ? ', timeoutSeconds: $timeoutSeconds' : ''})';
}

/// How long [fetchImportUrl] waits for a response before giving up.
const Duration importFetchTimeout = Duration(seconds: 30);

/// Hard cap on the number of bytes read from an import response body.
///
/// OWASP guidance (SSRF / uncontrolled resource consumption): a fetch of a
/// user-supplied URL must not be able to exhaust memory with a hostile or
/// accidentally huge response. 8 MiB comfortably exceeds any real dance /
/// program payload while bounding the blast radius; [_sendGuarded] aborts with
/// a generic [UrlFetchException] once this many bytes have been read — unless
/// [fetchImportUrl]'s response opens a full backup's envelope, which it counts
/// on to [kMaxBackupFileBytes] without keeping it, to tell the user it is a
/// backup ([UrlFetchFailureReason.backupFile]).
const int importMaxResponseBytes = 8 * 1024 * 1024;

/// Maximum number of HTTP redirects [_sendGuarded] will follow before giving up.
///
/// Redirects are followed manually (not by `package:http`) so the SSRF host
/// guard can be re-applied to every hop's resolved `Location`; without a cap a
/// redirect loop could otherwise run forever. Five hops is generous for the
/// canonicalizing 30x's the supported sources use in practice.
const int importMaxRedirects = 5;

/// Returns `true` if [host] must not be fetched from an online-import path,
/// because it names a loopback / private / link-local / otherwise-reserved
/// destination inside the device's trust boundary (the SSRF blast radius:
/// localhost, the LAN, and cloud metadata at 169.254.169.254).
///
/// This is the core SSRF guard for every online-import fetch. The realistic
/// threat is the shared-link angle: a malicious author shares a crafted "import
/// link"; a victim pastes it and taps Fetch, causing the victim's own device to
/// issue a GET from inside its trust boundary. Blocking reserved destinations
/// kills that blast radius while still allowing legitimate **public**
/// self-hosted instances.
///
/// Behavior:
/// - `localhost`, `*.localhost`, and `*.local` hostnames are rejected.
/// - A value that parses as an IP literal is rejected when it falls in a
///   loopback / private / link-local / CGNAT / reserved / multicast range
///   (IPv4 and IPv6, including IPv4-mapped and IPv4-compatible IPv6).
/// - A value made only of numbers between dots, other than a dotted quad, is
///   rejected whatever address it names. The system resolver reads such a
///   host as an IPv4 address (`2130706433`, `0x7f.0.0.1`, `0177.0.0.1` and
///   `127.1` are all 127.0.0.1), but [InternetAddress.tryParse] does not, or
///   (on Apple platforms, for a part with a leading zero) reads it as decimal,
///   so it cannot be checked against the ranges above; no real host is
///   written that way.
/// - A value with a `:` that does not parse (an IPv6 literal with a zone, such
///   as `fe80::1%25eth0`) is rejected: no DNS hostname contains one.
/// - Any other value (a real DNS hostname) is **allowed**. Per #332,
///   DNS-resolution-time IP checking (to defeat DNS rebinding) is an explicit
///   non-goal here; a hostname is trusted to resolve to a public address.
bool isBlockedImportHost(String host) {
  var h = host.trim().toLowerCase();
  if (h.isEmpty) return true;
  // Strip the brackets Dart keeps around IPv6 literals in a URI host.
  if (h.startsWith('[') && h.endsWith(']')) {
    h = h.substring(1, h.length - 1);
  }
  // Strip any trailing dot(s): a fully-qualified form like `localhost.` or
  // `127.0.0.1.` is equivalent to the bare name/IP, but would otherwise slip
  // past the hostname checks and parse as null (an "allowed" DNS host).
  while (h.endsWith('.')) {
    h = h.substring(0, h.length - 1);
  }
  if (h.isEmpty) return true;
  // Hostname-based blocks (these never parse as IPs).
  if (h == 'localhost' || h.endsWith('.localhost') || h.endsWith('.local')) {
    return true;
  }
  // A numeric host that is not a plain dotted quad is refused before
  // [InternetAddress.tryParse] sees it, because what `tryParse` makes of one
  // depends on the platform: glibc's `inet_pton` rejects `0177.0.0.1`, but
  // Apple's reads it as decimal, 177.0.0.1 (public), while the resolver that
  // makes the request reads it as octal, 127.0.0.1.
  if (_isNumericHost(h) && !_isPlainDottedQuad(h)) return true;
  final addr = InternetAddress.tryParse(h);
  if (addr != null) return _isBlockedIp(addr);
  // Not an address Dart reads, but one the system resolver may: see above.
  if (h.contains(':')) return true;
  // A DNS hostname (not an IP literal) — allow; see the dartdoc non-goal note.
  return false;
}

/// Whether every dot-separated part of [host] (lower case, trailing dots
/// removed) is a number as `inet_aton` reads one: decimal digits, or `0x`
/// and hex digits. A leading `0` (octal) is digits too.
bool _isNumericHost(String host) {
  for (final part in host.split('.')) {
    if (part.isEmpty) return false;
    final hex = part.startsWith('0x');
    final digits = hex ? part.substring(2) : part;
    for (var i = 0; i < digits.length; i++) {
      final c = digits.codeUnitAt(i);
      final isDigit = c >= 0x30 && c <= 0x39;
      final isHexLetter = c >= 0x61 && c <= 0x66;
      if (!isDigit && !(hex && isHexLetter)) return false;
    }
    if (!hex && digits.isEmpty) return false;
  }
  return true;
}

/// Whether [host] is four decimal parts from 0 to 255 with no leading zero:
/// the one numeric spelling every `inet_pton` and resolver read alike.
bool _isPlainDottedQuad(String host) {
  final parts = host.split('.');
  if (parts.length != 4) return false;
  for (final part in parts) {
    if (part.isEmpty || part.length > 3) return false;
    if (part.length > 1 && part.startsWith('0')) return false;
    final value = int.tryParse(part);
    if (value == null || value > 255) return false;
  }
  return true;
}

/// Classifies a parsed IP literal as reserved (blocked) or public (allowed).
bool _isBlockedIp(InternetAddress addr) {
  final bytes = addr.rawAddress;
  if (addr.type == InternetAddressType.IPv4) {
    return _isBlockedIpv4(bytes);
  }
  // IPv4-mapped IPv6 (::ffff:a.b.c.d): re-check the embedded IPv4 so an
  // attacker can't smuggle 127.0.0.1 past the guard as ::ffff:127.0.0.1.
  if (_isIpv4MappedIpv6(bytes)) {
    return _isBlockedIpv4(bytes.sublist(12));
  }
  // ::/96: :: (unspecified), ::1 (loopback), and the deprecated
  // IPv4-compatible form (::127.0.0.1), which no public host uses.
  var ipv4Compatible = true;
  for (var i = 0; i < 12; i++) {
    if (bytes[i] != 0) {
      ipv4Compatible = false;
      break;
    }
  }
  if (ipv4Compatible) return true;
  final first = bytes[0];
  // fc00::/7 (unique local address).
  if ((first & 0xFE) == 0xFC) return true;
  // fe80::/10 (link-local).
  if (first == 0xFE && (bytes[1] & 0xC0) == 0x80) return true;
  // ff00::/8 (multicast).
  if (first == 0xFF) return true;
  return false;
}

/// `true` when 16 raw bytes are an IPv4-mapped IPv6 address (::ffff:0:0/96).
bool _isIpv4MappedIpv6(List<int> bytes) {
  for (var i = 0; i < 10; i++) {
    if (bytes[i] != 0) return false;
  }
  return bytes[10] == 0xFF && bytes[11] == 0xFF;
}

/// Classifies 4 raw IPv4 bytes as reserved (blocked) or public (allowed).
bool _isBlockedIpv4(List<int> b) {
  final o1 = b[0], o2 = b[1], o3 = b[2];
  // 0.0.0.0/8 ("this network").
  if (o1 == 0) return true;
  // 10.0.0.0/8 (private).
  if (o1 == 10) return true;
  // 127.0.0.0/8 (loopback).
  if (o1 == 127) return true;
  // 169.254.0.0/16 (link-local, incl. 169.254.169.254 cloud metadata).
  if (o1 == 169 && o2 == 254) return true;
  // 172.16.0.0/12 (private).
  if (o1 == 172 && o2 >= 16 && o2 <= 31) return true;
  // 192.168.0.0/16 (private).
  if (o1 == 192 && o2 == 168) return true;
  // 100.64.0.0/10 (carrier-grade NAT).
  if (o1 == 100 && o2 >= 64 && o2 <= 127) return true;
  // 192.0.0.0/24 (IETF protocol assignments).
  if (o1 == 192 && o2 == 0 && o3 == 0) return true;
  // 224.0.0.0/4 (multicast).
  if (o1 >= 224 && o1 <= 239) return true;
  // 240.0.0.0/4 (reserved) incl. 255.255.255.255 (broadcast).
  if (o1 >= 240) return true;
  return false;
}

/// Validates a fetch [uri] against the SSRF guard and returns a fetch-safe copy.
///
/// Requires an `https` scheme and rejects any [isBlockedImportHost] host with a
/// generic [UrlFetchException] (the message never echoes the URL, so pasted
/// credentials or internal hostnames can't leak into the UI). On success the
/// returned URI has any embedded `userInfo` (credentials) stripped.
///
/// Requiring `https` (rather than allowing cleartext `http`) enforces encrypted
/// transport at the import trust boundary: the supported community sources are
/// all https, so this breaks nothing real while blocking a MITM on a cleartext
/// import (OWASP A02 cryptographic failures / A08 data-integrity). Because
/// [_sendGuarded] re-runs this guard on every redirect hop, it also refuses an
/// `https` → `http` downgrade in a `30x` `Location`.
///
/// This is the *source-neutral* half of the hop guard: it knows nothing about
/// which community archive a fetch belongs to. [_redirectAllowlistFor] supplies
/// the source-specific half, and [_sendGuarded] applies both to every hop.
Uri _guardFetchUri(Uri uri) {
  if (!uri.isScheme('https')) {
    throw const UrlFetchException(UrlFetchFailureReason.insecureScheme);
  }
  if (isBlockedImportHost(uri.host)) {
    throw const UrlFetchException(UrlFetchFailureReason.blockedHost);
  }
  return uri.userInfo.isEmpty ? uri : uri.replace(userInfo: '');
}

/// Selects the source predicate that every redirect hop of a fetch starting at
/// [origin] must keep satisfying, or `null` when [origin] belongs to no known
/// online source.
///
/// It is a predicate over the whole [Uri], not just its host: [_isCallersBoxUrl]
/// accepts an `ibiblio.org` URL only under the [callersBoxPathPrefix] mirror
/// prefix, because that host also serves many unrelated archives. A
/// host-only check would let a hop wander off the mirror into one of them.
///
/// The source allowlists ([_isCallersBoxUrl] / [_isContraDbUrl]) are enforced
/// by the URL builders at construction, but a builder only ever sees the URL
/// the user pasted — not where that URL later `30x`-redirects to. Without this,
/// an allowlisted archive that is compromised or carries an open redirect can
/// bounce the fetch to **any** public https host and have the body parsed as
/// trusted structured import data (issue #743; the follow-up #332 deferred when
/// it hardened redirects against internal addresses only). "The community
/// source is trustworthy" is precisely the assumption this project's security
/// posture declines to make.
///
/// Pinning is derived from the origin rather than threaded through the fetch
/// because Caller's Box JSON, ContraDB HTML, the ContraDB program index, and
/// the review screen all share the single generic [fetchImportUrl] seam
/// ([UrlFetcher] is a bare url→body function). Deriving it here means every
/// call site — including a Caller's Box link pasted while the review screen's
/// source selector sits on generic JSON — inherits the guard, and a new caller
/// cannot forget to pass it.
///
/// The pin is *per source*, not "any known source": a ContraDB fetch may not
/// hop into Caller's Box territory, or vice versa. An [origin] on no allowlist
/// (a generic Caller's Compendium JSON URL, which is untrusted-by-design and
/// may legitimately live anywhere) is left unpinned and keeps the
/// source-neutral [_guardFetchUri] protections only.
bool Function(Uri)? _redirectAllowlistFor(Uri origin) {
  if (_isCallersBoxUrl(origin)) return _isCallersBoxUrl;
  if (_isContraDbUrl(origin)) return _isContraDbUrl;
  return null;
}

/// Performs a guarded HTTP GET of [url] using [client], shared by every online
/// import fetcher so they all inherit the SSRF protections.
///
/// The initial URL and every redirect hop are validated with [_guardFetchUri],
/// redirects are followed manually (`followRedirects = false`) so the host
/// guard re-runs on each resolved `Location` (an allowed host cannot 30x to an
/// internal address), the hop count is capped at [importMaxRedirects], and the
/// response body is read with a running [importMaxResponseBytes] cap. Returns a
/// buffered [http.Response] so callers decode charset/body exactly as before.
///
/// With [backupMaxBytes], a body that crosses the cap but opens a full
/// backup's envelope ([startsWithBackupEnvelope]) is refused as
/// [UrlFetchFailureReason.backupFile] if it is no larger than
/// [backupMaxBytes], and as [UrlFetchFailureReason.responseTooLarge] if it is.
/// A response that declares its length (`Content-Length`) is judged by it at
/// once, with nothing more downloaded; one that does not is counted on, not
/// kept, to its end or to [backupMaxBytes] — never more than
/// [importMaxResponseBytes] held, or [backupMaxBytes] (plus one chunk) read.
/// That count runs inside the caller's timeout, so on a slow connection such a
/// backup can time out instead.
///
/// When [url] belongs to a known online source, [_redirectAllowlistFor] pins
/// the fetch to that source's host allowlist and **every hop is re-checked
/// against it**, so an allowlisted archive cannot redirect the fetch off its
/// own hosts (#743). This mirrors `artifact_downloader.dart`'s
/// `_sendFollowingHttpsRedirects`, which re-calls `isAllowedArtifactHost` on
/// each hop for the same reason.
///
/// The pin is the *source* allowlist, deliberately not host equality: the
/// canonical-domain redirect `www.contradb.com` → `contradb.com` is live today
/// (measured 2026-08-02) and is cross-host but entirely within the ContraDB
/// allowlist, so a same-host rule would refuse a redirect real users hit.
Future<http.Response> _sendGuarded(
  String url,
  http.Client client, {
  int? backupMaxBytes,
}) async {
  final parsed = Uri.tryParse(url.trim());
  if (parsed == null || !parsed.hasScheme) {
    throw const UrlFetchException(UrlFetchFailureReason.invalidUrl);
  }
  var uri = _guardFetchUri(parsed);
  // Not `isAllowedHost`: the predicate validates the whole redirect URI, and
  // for Caller's Box the path matters as much as the host (ibiblio.org is only
  // Caller's Box under the callersBoxPathPrefix mirror prefix).
  final isAllowedRedirect = _redirectAllowlistFor(uri);
  var redirects = 0;
  while (true) {
    final request = http.Request('GET', uri)..followRedirects = false;
    final streamed = await client.send(request);
    final status = streamed.statusCode;
    final location = streamed.headers['location'];
    if (status >= 300 && status < 400 && location != null) {
      // Drain the redirect response before issuing the next hop.
      await streamed.stream.drain<void>();
      if (redirects >= importMaxRedirects) {
        throw const UrlFetchException(UrlFetchFailureReason.tooManyRedirects);
      }
      redirects++;
      // Re-validate the resolved target so a redirect can't reach a blocked
      // host; userInfo on the hop is stripped by _guardFetchUri.
      final next = _guardFetchUri(uri.resolve(location));
      // ...and, for a fetch pinned to a source, that it has not left that
      // source's allowlist. Checked after _guardFetchUri so a downgrade or
      // internal-address hop still reports its own (equally non-leaking)
      // reason, and before the request is issued so the refused target is
      // never contacted at all.
      if (isAllowedRedirect != null && !isAllowedRedirect(next)) {
        throw const UrlFetchException(UrlFetchFailureReason.blockedHost);
      }
      uri = next;
      continue;
    }
    // Buffer with a running byte total checked before each add, so a single
    // oversized chunk can't push the allocation past the cap.
    final builder = BytesBuilder(copy: false);
    // The body's first bytes, for the backup check (kept apart because the
    // builder cannot be read back without copying it whole).
    final head = <int>[];
    // Set once the body is known to be a backup over the cap: the bytes
    // counted so far, none of them kept.
    int? backupLength;
    await for (final chunk in streamed.stream) {
      if (backupLength != null) {
        backupLength += chunk.length;
        if (backupLength > backupMaxBytes!) {
          throw const UrlFetchException(UrlFetchFailureReason.responseTooLarge);
        }
        continue;
      }
      final total = builder.length + chunk.length;
      if (total > importMaxResponseBytes) {
        if (backupMaxBytes != null &&
            backupMaxBytes > importMaxResponseBytes &&
            startsWithBackupEnvelope(_envelopeHead(head, chunk))) {
          // A declared length settles it here, with nothing more downloaded.
          final declared = streamed.contentLength;
          if (declared != null && declared >= total) {
            throw UrlFetchException(
              declared > backupMaxBytes
                  ? UrlFetchFailureReason.responseTooLarge
                  : UrlFetchFailureReason.backupFile,
            );
          }
          builder.clear();
          backupLength = total;
          if (total > backupMaxBytes) {
            throw const UrlFetchException(
              UrlFetchFailureReason.responseTooLarge,
            );
          }
          continue;
        }
        throw const UrlFetchException(UrlFetchFailureReason.responseTooLarge);
      }
      if (head.length < kBackupEnvelopeSniffBytes) {
        head.addAll(chunk.take(kBackupEnvelopeSniffBytes - head.length));
      }
      builder.add(chunk);
    }
    if (backupLength != null) {
      throw const UrlFetchException(UrlFetchFailureReason.backupFile);
    }
    return http.Response.bytes(
      builder.takeBytes(),
      status,
      headers: streamed.headers,
      request: streamed.request,
      reasonPhrase: streamed.reasonPhrase,
    );
  }
}

/// Default [UrlFetcher]: validates the URL, performs an HTTP GET (with a
/// [importFetchTimeout]), and returns the response body. Throws a
/// [UrlFetchException] with a clear, user-presentable message for an invalid or
/// empty URL, a network failure, a timeout, a non-2xx status, an empty body,
/// or a body over [importMaxResponseBytes] — named
/// [UrlFetchFailureReason.backupFile] instead when it is a full backup no
/// larger than [kMaxBackupFileBytes] (see [_sendGuarded]).
///
/// [client] is an injection point for tests (e.g. `package:http`'s
/// `MockClient`); production callers omit it and a one-shot client is used.
Future<String> fetchImportUrl(String url, {http.Client? client}) async {
  final trimmed = url.trim();
  if (trimmed.isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.emptyUrl);
  }

  final ownClient = client == null;
  final effectiveClient = client ?? http.Client();
  final http.Response response;
  try {
    response = await _sendGuarded(
      trimmed,
      effectiveClient,
      backupMaxBytes: kMaxBackupFileBytes,
    ).timeout(importFetchTimeout);
  } on UrlFetchException {
    // diagnostics: silent — converts to UrlFetchException and rethrows; logged at the UI boundary
    rethrow;
  } on TimeoutException {
    // diagnostics: silent — converts to UrlFetchException(timeout) and rethrows; logged at the UI boundary
    throw UrlFetchException(
      UrlFetchFailureReason.timeout,
      timeoutSeconds: importFetchTimeout.inSeconds,
    );
  } on Object {
    // diagnostics: silent — converts to UrlFetchException(unreachable) and rethrows;
    // Never interpolate the error/URL here: it could leak the pasted URL or
    // embedded credentials into a user-facing message.
    throw const UrlFetchException(UrlFetchFailureReason.unreachable);
  } finally {
    if (ownClient) effectiveClient.close();
  }

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw UrlFetchException(
      UrlFetchFailureReason.httpStatus,
      statusCode: response.statusCode,
    );
  }
  final body = response.body;
  if (body.trim().isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.emptyResponse);
  }
  return body;
}

/// The address a calendar feed is fetched from: `webcal://` (and
/// `webcals://`) rewritten to `https://`, anything else unchanged, so the
/// usual address rules still apply (`https` only).
String calendarFeedFetchUrl(String url) {
  final trimmed = url.trim();
  final lower = trimmed.toLowerCase();
  for (final scheme in const ['webcals://', 'webcal://']) {
    if (lower.startsWith(scheme)) {
      return 'https://${trimmed.substring(scheme.length)}';
    }
  }
  return trimmed;
}

/// Undoes RFC 5545 line folding (§3.1) on raw bytes: each line break (CRLF,
/// a bare LF, or a bare CR as old Mac files end lines) followed by one space
/// or tab is removed. Done before UTF-8 decoding because §3.1 warns that some
/// generators fold in the middle of a multi-byte character, which decoding
/// first would turn into U+FFFD. A bare-CR fold left for the parser cost it
/// time in proportion to the square of the line (pre-release audit finding
/// SEC-03).
@visibleForTesting
List<int> unfoldICalendarBytes(List<int> bytes) {
  final out = <int>[];
  var i = 0;
  while (i < bytes.length) {
    final b = bytes[i];
    if (b == 0x0D &&
        i + 2 < bytes.length &&
        bytes[i + 1] == 0x0A &&
        (bytes[i + 2] == 0x20 || bytes[i + 2] == 0x09)) {
      i += 3;
      continue;
    }
    // A bare LF or a bare CR (one not followed by LF, so not the CRLF
    // above).
    if ((b == 0x0A || b == 0x0D) &&
        i + 1 < bytes.length &&
        (bytes[i + 1] == 0x20 || bytes[i + 1] == 0x09)) {
      i += 2;
      continue;
    }
    out.add(b);
    i++;
  }
  return out;
}

/// Fetches a calendar feed (#2352) through the same guarded path as every
/// other online import ([_sendGuarded]): `https` only, no redirect to `http`,
/// the private-network guard ([isBlockedImportHost]) on every hop, at most
/// [importMaxRedirects] redirects, [importFetchTimeout], and
/// [importMaxResponseBytes].
///
/// `webcal://` is rewritten first ([calendarFeedFetchUrl]). The body is
/// unfolded ([unfoldICalendarBytes]) and then decoded as UTF-8, iCalendar's
/// default, whatever the response's charset says. A body with no `BEGIN:VCALENDAR` throws
/// [UrlFetchFailureReason.notACalendar]. As in [fetchImportUrl], no failure
/// carries the address.
Future<String> fetchCalendarFeed(String url, {http.Client? client}) async {
  final target = calendarFeedFetchUrl(url);
  if (target.isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.emptyUrl);
  }
  final ownClient = client == null;
  final effectiveClient = client ?? http.Client();
  final http.Response response;
  try {
    response = await _sendGuarded(
      target,
      effectiveClient,
    ).timeout(importFetchTimeout);
  } on UrlFetchException {
    // diagnostics: silent — rethrown as is; logged at the UI boundary
    rethrow;
  } on TimeoutException {
    // diagnostics: silent — converts to UrlFetchException(timeout) and rethrows; logged at the UI boundary
    throw UrlFetchException(
      UrlFetchFailureReason.timeout,
      timeoutSeconds: importFetchTimeout.inSeconds,
    );
  } on Object {
    // diagnostics: silent — converts to UrlFetchException(unreachable) and rethrows;
    // Never interpolate the error/URL here: a private calendar's address
    // holds a secret token.
    throw const UrlFetchException(UrlFetchFailureReason.unreachable);
  } finally {
    if (ownClient) effectiveClient.close();
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw UrlFetchException(
      UrlFetchFailureReason.httpStatus,
      statusCode: response.statusCode,
    );
  }
  final body = utf8.decode(
    unfoldICalendarBytes(response.bodyBytes),
    allowMalformed: true,
  );
  if (body.trim().isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.emptyResponse);
  }
  if (!body.toUpperCase().contains('BEGIN:VCALENDAR')) {
    throw const UrlFetchException(UrlFetchFailureReason.notACalendar);
  }
  return body;
}

/// Transforms the raw text a user typed in URL mode (a pasted link or a bare
/// id) into the actual URL that should be fetched. Returns the fetch URL, or
/// throws a [UrlFetchException] whose [UrlFetchException.message] is safe to
/// show directly. Returning the input unchanged (see [ImportSource.urlBuilder]
/// being `null`) means "fetch exactly what was typed".
typedef ImportUrlBuilder = String Function(String input);

/// One selectable import source in [ImportReviewScreen]: a human [label], the
/// [adapterFactory] that parses its payloads, and an optional [urlBuilder] that
/// rewrites URL-mode input before it is fetched.
///
/// Keeping the adapter choice and URL rewrite together (rather than sniffing a
/// hostname) lets the user pick the source explicitly, which is the only way to
/// route a **bare id** (e.g. `1`) — it has no host to auto-detect from.
/// Which import source a given [ImportSource] is, so the presentation layer can
/// render a localized label (see `importSourceLabel` in
/// `import_error_labels.dart`) instead of baking English on the data object.
enum ImportSourceKind {
  /// A Caller's Compendium JSON share file (the generic, adapter-agnostic
  /// source). It was the default selection until #823 moved that to The
  /// Caller's Box; see [ImportSource.preselected].
  genericJson,

  /// The Caller's Box online source.
  callersBox,

  /// The ContraDB online source.
  contraDb,

  /// A Caller's Companion `.USR` binary migration file.
  callersCompanionUsr,

  /// A pasted list of dance titles, one per line, resolved against the local
  /// collection and then The Caller's Box (issue #823). The only source whose
  /// input is neither a file nor a URL.
  titleList,

  /// A signed, immutable collection from the pinned Compendium Analect
  /// catalog. Its payload and metadata are verified before this source enters
  /// review.
  publishedCollection,

  /// The caller's own spreadsheet saved as CSV (#2329). A byte source: the
  /// file is read as bytes, decoded as UTF-8 and mapped column by column
  /// before it is planned.
  csv,

  /// The caller's own text or Markdown file of dances (#2330). A byte source:
  /// decoded as UTF-8, read into the spreadsheet import's columns
  /// ([textDocumentToCsv]) and mapped label by label in the same step, then
  /// planned and committed as a spreadsheet is.
  textDocument,

  /// A Dance Organiser database, `DanceOrg.mdb` (#2806). A byte source: the
  /// Access file is read with `mdb_reader` on a background isolate, its
  /// `Dances` rows are reviewed with nothing selected, and its `Events` become
  /// programs and venues at commit (#2807).
  danceOrganiser,
}

class ImportSource {
  const ImportSource({
    required this.kind,
    required this.adapterFactory,
    this.urlBuilder,
    this.matchesUrl,
    this.bytePicker,
    this.pastedTextOnly = false,
    this.preselected = false,
  });

  /// Which source this is. Drives the localized label at the render site.
  final ImportSourceKind kind;

  /// Builds a fresh [SourceAdapter] for each planning run (adapters may hold
  /// per-discovery state).
  final SourceAdapter Function() adapterFactory;

  /// Rewrites URL-mode input into the URL actually fetched; `null` fetches the
  /// input verbatim (the generic-JSON case).
  final ImportUrlBuilder? urlBuilder;

  /// Returns `true` if this source recognizes [uri] as one of its own dance
  /// URLs, used by [detectSourceForUrl] to auto-select the source as the user
  /// types a URL (so they need not toggle the dropdown manually). `null` means
  /// the source is never auto-detected from a URL (the generic-JSON case —
  /// there is no host to recognize).
  ///
  /// A predicate (rather than a simple host set) is used because The Caller's
  /// Box is served from ibiblio.org under the [callersBoxPathPrefix] path,
  /// which a host-only match cannot express.
  final bool Function(Uri uri)? matchesUrl;

  /// When non-null, this source imports from a **file the user picks as
  /// bytes**, rather than from pasted/fetched text. A Caller's Companion
  /// `.USR`'s bytes are handed to its adapter via
  /// `ImportRequest.options['bytes']`; a spreadsheet's are decoded as UTF-8
  /// and mapped column by column first, then carried as the payload (#2329).
  /// This governs the **input** concern only — the picker shown and how the
  /// payload is carried. It deliberately does **not** decide how commit/undo is
  /// routed (that is gated on the concrete adapter type, so a future byte source
  /// can't accidentally inherit Caller's Companion program persistence).
  ///
  /// The byte sources today are Caller's Companion `.USR`, a Dance Organiser
  /// database, the spreadsheet (CSV) and the text document (see
  /// [defaultImportSources]).
  final ImportBytePicker? bytePicker;

  /// When true this source's payload is **typed or pasted by the user**, not
  /// read from a file or fetched from a URL, so the review screen hides its
  /// file-picker button and URL row and relabels the paste field.
  ///
  /// Like [bytePicker] this governs the **input** concern only — which
  /// affordances are shown and where the payload comes from. It deliberately
  /// does **not** decide how the payload is planned or how commit/undo is
  /// routed; commit routing stays gated on the concrete adapter type.
  ///
  /// The only pasted-text source today is the title list (see
  /// [defaultImportSources]).
  final bool pastedTextOnly;

  /// Whether this source is the one selected when the review screen opens.
  ///
  /// Selection is deliberately **decoupled from list order** (issue #823): the
  /// dropdown is ordered for scannability, with the pasted-title list first
  /// because it is the entry point a caller reaches for most often, while The
  /// Caller's Box is the source most imports actually come from and so is what
  /// the screen opens on. Before #823 the screen simply selected
  /// `sources.first`, which made the two inseparable. At most one source in a
  /// list should set this; the screen falls back to the first source when none
  /// does.
  final bool preselected;
}

/// The host used to build a Caller's Box JSON endpoint from a **bare id**. The
/// Caller's Box is served from ibiblio.org under [callersBoxPathPrefix].
/// Confirmed live: `.../contradance/thecallersbox/dance.php?id=1&format=JSON`
/// returns real
/// TCB JSON. A pasted full URL keeps its own host; only bare-id input needs a
/// host supplied here.
const String callersBoxHost = 'www.ibiblio.org';

/// The path prefix under which [callersBoxHost] serves The Caller's Box: both
/// the `index.php` title search and the per-dance `dance.php` JSON endpoint live
/// beneath it (e.g. `/contradance/thecallersbox/dance.php?id=N&format=JSON`).
const String callersBoxPathPrefix = '/contradance/thecallersbox';

/// Builds the Caller's Box per-dance JSON endpoint from what the user typed.
///
/// The Caller's Box serves per-dance JSON at `dance.php?id=N&format=JSON`. This
/// accepts either:
/// - a **bare numeric id** (`"1"`) → `https://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1&format=JSON`;
/// - a pasted **https URL** matching [_isCallersBoxUrl] — an `ibiblio.org` /
///   `www.ibiblio.org` URL under the [callersBoxPathPrefix] mirror prefix —
///   and an `id` query param (`.../dance.php?id=N`, with or without an existing
///   `format=…`) → the same URL with `format=JSON` set (any existing `format`
///   is overwritten, so it is never doubled and an already-`format=JSON` link
///   is returned effectively unchanged). The pasted path/other params are
///   preserved; the host is **not** — it must already be an allowlisted host,
///   or the input is rejected before any URL is built.
///
/// Throws a [UrlFetchException] (message safe to show) for empty input, a
/// non-https URL, a URL that isn't a recognized Caller's Box URL, or a URL
/// with no dance id. Only `https` is accepted (a bare `http://` URL is
/// rejected as an insecure scheme, matching the transport-security guard
/// every online-import fetch already enforces) and the URL must satisfy the
/// known allowlist (OWASP: never trust/fetch an arbitrary user-supplied host
/// as "Caller's Box JSON" — see #621).
String buildCallersBoxJsonUrl(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxEmptyInput);
  }

  // Bare numeric id: build the canonical endpoint from scratch.
  if (RegExp(r'^\d+$').hasMatch(trimmed)) {
    return Uri.https(callersBoxHost, '$callersBoxPathPrefix/dance.php', {
      'id': trimmed,
      'format': 'JSON',
    }).toString();
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !uri.hasScheme ||
      (!uri.isScheme('http') && !uri.isScheme('https'))) {
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxInvalidUrl);
  }
  if (!uri.isScheme('https')) {
    throw const UrlFetchException(UrlFetchFailureReason.insecureScheme);
  }
  // Reject before building anything: an arbitrary public host must never be
  // trusted/fetched as Caller's Box JSON (#621). Checked against the parsed
  // `uri.host` (never a substring match), so a lookalike host or a
  // userinfo (`user@host`) trick can't slip past this — `Uri.host` already
  // resolves to the real authority.
  if (!_isCallersBoxUrl(uri)) {
    throw const UrlFetchException(
      UrlFetchFailureReason.callersBoxUnsupportedHost,
    );
  }

  final id = uri.queryParameters['id'];
  if (id == null || id.trim().isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxMissingId);
  }

  // Preserve the pasted host/path/other params; force format=JSON (overwrites
  // any existing value, case-insensitively, so it is never duplicated).
  final params = <String, String>{};
  uri.queryParameters.forEach((key, value) {
    if (key.toLowerCase() != 'format') params[key] = value;
  });
  params['format'] = 'JSON';
  // Reconstruct from parts rather than `uri.replace(queryParameters: ...)`,
  // which would preserve any embedded credentials (userInfo) and fragment.
  // Dropping them matches the ContraDB builders and avoids leaking creds.
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: uri.path,
    queryParameters: params,
  ).toString();
}

/// Fetches a **Caller's Box** search results page and returns its decoded HTML,
/// or throws a [UrlFetchException] with a user-presentable message. See
/// [fetchCallersBoxSearch] for the default implementation; tests override this
/// seam to return a canned results page (or throw) so no real network call is
/// made.
///
/// Kept separate from [UrlFetcher] because the search page is `windows-1252`
/// (not the JSON import path's UTF-8) and must be decoded from raw bytes.
typedef CallersBoxSearchFetcher = Future<String> Function(String url);

/// Builds the Caller's Box title- or author-search URL, optionally combined
/// with by-phrase figure criteria ([phrases]). [CallersBoxOnline] represents
/// its free-text Figure criterion by appending it to [phrases]' global positive
/// figure lines before calling this helper.
///
/// The Caller's Box search surface is an HTTP GET to `index.php` (under
/// [callersBoxPathPrefix]). It accepts `title` or `author` query params
/// (confirmed live) plus a set of figure-line fields for "search by phrase"
/// (verified live against the TCB search form, 2026):
///
/// - Global (any-phrase) figure match: `pos_lines`/`pos_mode` ("figures match")
///   and `neg_lines`/`neg_mode` ("but do not match").
/// - Per-phrase, indexed `phr1..phr4` (= the standard phrases A1, A2, B1, B2):
///   `phrN_pos_lines`/`phrN_pos_mode` and `phrN_neg_lines`/`phrN_neg_mode`.
///
/// Each `*_lines` value is a newline-separated list of figure lines. The mode
/// values are `all_any` for positives ("all of these lines, in any order" — the
/// dance must contain EVERY selected figure, order irrelevant) and `any_any`
/// for negatives ("any of these lines" — exclude if any appears). These mirror
/// the local by-phrase semantics (AND the matches, negate the excludes).
///
/// A text criterion and phrase criteria are non-exclusive: TCB accepts them in
/// one request, so title/author text or a global Figure criterion can combine
/// with phrase figures. Title and author are mutually exclusive.
///
/// LIMITATION (v1): [CallersBoxPhraseQuery.fromSelections] maps each selected
/// move to its taxonomy display name as the TCB figure line. TCB uses its own
/// figure vocabulary and recommends one word per figure, so a display name may
/// over- or under-match (e.g. our "star through" vs TCB "star thru"). There is
/// no curated compatibility table yet; this is accepted for v1.
///
/// Returns e.g.
/// `https://www.ibiblio.org/contradance/thecallersbox/index.php?title=<encoded>`
/// or `...?author=<encoded>`.
///
/// Pass [showAll] to append TCB's `show_all` parameter, which lifts the default
/// 50-row cap and returns the complete match set (verified live 2026-08-06:
/// `?title=moon` returns 50 of a stated 68, `?title=moon&show_all` returns all
/// 68; the `show_all=` form with an empty value behaves identically to the bare
/// flag). Broad queries can match many thousands of dances, so callers must
/// decide against the page's stated total rather than requesting it
/// unconditionally — see [parseCallersBoxMatchCount] and
/// `CallersBoxOnline.search`.
///
/// Title, author and every figure line are normalized to what TCB stores and
/// how it compares (measured live 2026-10-08, `docs/research/callersbox.md`):
///
/// - [foldTitlePunctuation]: TCB stores only ASCII apostrophes, quotes and
///   hyphens and matches them exactly, so a `’` typed by a phone keyboard
///   would otherwise make a correct title match nothing.
/// - Lower-cased: TCB's case-insensitivity covers ASCII only (`DÉJÀ` misses
///   `Déjà vu`), and every accented letter in its titles and authors is
///   lower-case.
/// - Percent-encoded as **windows-1252** ([_encodeTcbQuery]), the page's
///   charset: TCB compares bytes, so the UTF-8 `%C3%A9` for `é` matches
///   nothing while `%E9` matches.
///
/// The URL is still a string re-parsed by [_sendGuarded], so the hand-built
/// query stays inside the same fetch guard as every other request.
///
/// Throws a [UrlFetchException] (message safe to show) when there is nothing to
/// search — empty title and author values with no effective [phrases].
String buildCallersBoxSearchUrl(
  String title, {
  String author = '',
  CallersBoxPhraseQuery? phrases,
  String host = callersBoxHost,
  bool showAll = false,
}) {
  String normalize(String text) => foldTitlePunctuation(text).toLowerCase();
  final trimmed = normalize(title).trim();
  final trimmedAuthor = normalize(author).trim();
  final hasPhrases = phrases != null && !phrases.isEmpty;
  String joinLines(List<String> lines) => lines.map(normalize).join('\n');
  if (trimmed.isNotEmpty && trimmedAuthor.isNotEmpty) {
    throw ArgumentError('title and author cannot both be specified');
  }
  if (trimmed.isEmpty && trimmedAuthor.isEmpty && !hasPhrases) {
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxEmptySearch);
  }

  final params = <String, String>{};
  if (trimmed.isNotEmpty) params['title'] = trimmed;
  if (trimmedAuthor.isNotEmpty) params['author'] = trimmedAuthor;
  if (showAll) params['show_all'] = '';
  if (hasPhrases) {
    if (phrases.globalPos.isNotEmpty) {
      params['pos_lines'] = joinLines(phrases.globalPos);
      params['pos_mode'] = _tcbPosMode;
    }
    if (phrases.globalNeg.isNotEmpty) {
      params['neg_lines'] = joinLines(phrases.globalNeg);
      params['neg_mode'] = _tcbNegMode;
    }
    phrases.phrasePos.forEach((slot, lines) {
      if (lines.isEmpty) return;
      params['phr${slot}_pos_lines'] = joinLines(lines);
      params['phr${slot}_pos_mode'] = _tcbPosMode;
    });
    phrases.phraseNeg.forEach((slot, lines) {
      if (lines.isEmpty) return;
      params['phr${slot}_neg_lines'] = joinLines(lines);
      params['phr${slot}_neg_mode'] = _tcbNegMode;
    });
  }

  return Uri.https(
    host,
    '$callersBoxPathPrefix/index.php',
  ).replace(query: _encodeTcbQuery(params)).toString();
}

/// Serializes [params] as an `application/x-www-form-urlencoded` query in
/// **windows-1252**, the way a browser submits TCB's own search form.
///
/// A character windows-1252 cannot represent is sent as the numeric character
/// reference `&#N;`, again as a browser does for that form. No TCB title
/// contains `&#` (`?title=%26%23` matches 0, 2026-10-08), so such a query
/// matches nothing rather than a wrong dance.
String _encodeTcbQuery(Map<String, String> params) {
  final out = StringBuffer();
  void writeByte(int b) =>
      out.write('%${b.toRadixString(16).toUpperCase().padLeft(2, '0')}');
  void writeText(String text) {
    for (final rune in text.runes) {
      if (rune == 0x20) {
        out.write('+');
      } else if (_isFormSafe(rune)) {
        out.writeCharCode(rune);
      } else if (rune < 0x80 || (rune >= 0xA0 && rune <= 0xFF)) {
        writeByte(rune);
      } else if (_cp1252High.indexOf(rune) case final i when i >= 0) {
        writeByte(0x80 + i);
      } else {
        writeText('&#$rune;');
      }
    }
  }

  var first = true;
  params.forEach((key, value) {
    if (!first) out.write('&');
    first = false;
    writeText(key);
    out.write('=');
    writeText(value);
  });
  return out.toString();
}

/// Whether a form submission sends [rune] unescaped: `A-Z a-z 0-9 * - . _`.
bool _isFormSafe(int rune) =>
    (rune >= 0x30 && rune <= 0x39) ||
    (rune >= 0x41 && rune <= 0x5A) ||
    (rune >= 0x61 && rune <= 0x7A) ||
    rune == 0x2A ||
    rune == 0x2D ||
    rune == 0x2E ||
    rune == 0x5F;

/// TCB positive figure-match mode: "all of these lines, in any order" — the
/// dance must contain EVERY selected figure (order irrelevant). Confirmed
/// against TCB's own search help (2026): the "all of these lines, in any order"
/// option requires every listed figure to be present.
const String _tcbPosMode = 'all_any';

/// TCB negative figure mode: "any of these lines, in any order" — exclude the
/// dance if ANY of the do-not-match figures appears.
const String _tcbNegMode = 'any_any';

/// The four TCB online "search by phrase" slots (`phr1..phr4`) correspond to the
/// standard contra phrases A1, A2, B1, B2 (verified live against the TCB search
/// form, 2026). Selections on any other (non-standard) phrase label can't target
/// a slot, so [CallersBoxPhraseQuery.fromSelections] folds them into the global
/// any-phrase figure fields rather than dropping them.
const Map<String, int> _tcbPhraseSlots = {'A1': 1, 'A2': 2, 'B1': 3, 'B2': 4};

/// Resolved TCB by-phrase figure criteria, ready to serialize into the search
/// request by [buildCallersBoxSearchUrl]. Lines are already resolved to figure
/// text (not move ids). [globalPos]/[globalNeg] carry any-phrase figures;
/// [phrasePos]/[phraseNeg] map a 1-based TCB phrase slot (`phr1..phr4`) to its
/// per-phrase figure lines.
class CallersBoxPhraseQuery {
  const CallersBoxPhraseQuery({
    this.globalPos = const [],
    this.globalNeg = const [],
    this.phrasePos = const {},
    this.phraseNeg = const {},
  });

  final List<String> globalPos;
  final List<String> globalNeg;
  final Map<int, List<String>> phrasePos;
  final Map<int, List<String>> phraseNeg;

  /// True when nothing would be sent to TCB (no positive or negative lines).
  bool get isEmpty =>
      globalPos.isEmpty &&
      globalNeg.isEmpty &&
      phrasePos.values.every((l) => l.isEmpty) &&
      phraseNeg.values.every((l) => l.isEmpty);

  /// Builds a query from local by-phrase [selections], resolving each move id to
  /// its [taxonomy] display name (falling back to the raw id) as the TCB figure
  /// line. Standard phrase labels (A1/A2/B1/B2) target their `phr1..phr4` slot;
  /// any other label's figures are aggregated into the global any-phrase fields
  /// so non-standard programs degrade gracefully instead of losing selections.
  factory CallersBoxPhraseQuery.fromSelections(
    ByPhraseSelections selections,
    Taxonomy taxonomy,
  ) {
    List<String> toLines(List<String> moveIds) {
      final out = <String>[];
      for (final id in moveIds) {
        // An alias's own name (`long lines`), not its target's.
        final line =
            (taxonomy.aliases[id]?.displayName ??
                    taxonomy.resolve(id)?.displayName ??
                    id)
                .trim();
        if (line.isNotEmpty) out.add(line);
      }
      return out;
    }

    final phrasePos = <int, List<String>>{};
    final phraseNeg = <int, List<String>>{};
    final globalPos = <String>[];
    final globalNeg = <String>[];

    void distribute(
      Map<String, List<String>> source,
      Map<int, List<String>> perSlot,
      List<String> global,
    ) {
      source.forEach((label, moves) {
        final lines = toLines(moves);
        if (lines.isEmpty) return;
        final slot = _tcbPhraseSlots[label];
        if (slot != null) {
          (perSlot[slot] ??= <String>[]).addAll(lines);
        } else {
          global.addAll(lines);
        }
      });
    }

    distribute(selections.match, phrasePos, globalPos);
    distribute(selections.exclude, phraseNeg, globalNeg);

    return CallersBoxPhraseQuery(
      globalPos: globalPos,
      globalNeg: globalNeg,
      phrasePos: phrasePos,
      phraseNeg: phraseNeg,
    );
  }
}

/// Caller's Box HTML pages are served as `windows-1252`. The 0x80–0x9F range is
/// where windows-1252 differs from ISO-8859-1 (latin1); every other byte maps
/// to the identical code point. Undefined windows-1252 slots (0x81, 0x8D, 0x8F,
/// 0x90, 0x9D) pass through as their byte value (latin1 behavior).
const List<int> _cp1252High = <int>[
  0x20AC, 0x0081, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, // 80-87
  0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x008D, 0x017D, 0x008F, // 88-8F
  0x0090, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, // 90-97
  0x02DC, 0x2122, 0x0161, 0x203A, 0x0153, 0x009D, 0x017E, 0x0178, // 98-9F
];

/// Decodes [bytes] as `windows-1252` (CP1252) into a Dart string. Used for the
/// Caller's Box search results page; hand-rolled so no charset dependency is
/// needed (`dart:convert` ships latin1/utf8 but not windows-1252).
String decodeWindows1252(List<int> bytes) {
  final units = List<int>.generate(bytes.length, (i) {
    final b = bytes[i] & 0xFF;
    return (b >= 0x80 && b <= 0x9F) ? _cp1252High[b - 0x80] : b;
  }, growable: false);
  return String.fromCharCodes(units);
}

/// Default [CallersBoxSearchFetcher]: validates the URL, performs an HTTP GET
/// (with an [importFetchTimeout]), and returns the `windows-1252`-decoded
/// response body. Throws a [UrlFetchException] with a clear, user-presentable
/// message for an invalid URL, a network failure, a timeout, a non-2xx status,
/// or an empty body.
///
/// [client] is an injection point for tests (e.g. `package:http`'s
/// `MockClient`); production callers omit it and a one-shot client is used.
Future<String> fetchCallersBoxSearch(String url, {http.Client? client}) async {
  final ownClient = client == null;
  final effectiveClient = client ?? http.Client();
  final http.Response response;
  try {
    response = await _sendGuarded(
      url,
      effectiveClient,
    ).timeout(importFetchTimeout);
  } on UrlFetchException {
    // diagnostics: silent — converts to UrlFetchException and rethrows; logged at the UI boundary
    rethrow;
  } on TimeoutException {
    // diagnostics: silent — converts to UrlFetchException(searchTimeout) and rethrows; logged at the UI boundary
    throw UrlFetchException(
      UrlFetchFailureReason.searchTimeout,
      timeoutSeconds: importFetchTimeout.inSeconds,
    );
  } on Object {
    // diagnostics: silent — converts to UrlFetchException(callersBoxUnreachable) and rethrows;
    // Never interpolate the error/URL here (see fetchImportUrl).
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxUnreachable);
  } finally {
    if (ownClient) effectiveClient.close();
  }

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw UrlFetchException(
      UrlFetchFailureReason.callersBoxHttpStatus,
      statusCode: response.statusCode,
    );
  }
  final body = decodeWindows1252(response.bodyBytes);
  if (body.trim().isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxEmptyPage);
  }
  return body;
}

/// The host used to build a ContraDB dance URL from a **bare id**. ContraDB
/// serves the dance page as server-rendered HTML at `contradb.com/dances/N`
/// (there is no JSON endpoint — `dances/N.json` → HTTP 406). A pasted full URL
/// keeps its own host; only bare-id input needs a host supplied here.
const String contraDbHost = 'contradb.com';

/// Builds the canonical ContraDB dance-page URL from what the user typed.
///
/// ContraDB serves each dance as HTML at `contradb.com/dances/N`. This accepts
/// either:
/// - a **bare numeric id** (`"1"`) → `https://contradb.com/dances/1`;
/// - a pasted **https URL**, with a host in [_isContraDbUrl]'s allowlist
///   (`contradb.com` or `www.contradb.com`), whose path contains `/dances/N`
///   (with or without a trailing slash, query string, or fragment) → the
///   canonical `https://<host>/dances/N` (the dance id is re-extracted so
///   query/fragment cruft is dropped).
///
/// Throws a [UrlFetchException] (message safe to show) for empty input, a
/// non-https URL, a URL whose host isn't a known ContraDB host, or a URL with
/// no dance id. Only `https` is accepted (a bare `http://` URL is rejected as
/// an insecure scheme, matching the transport-security guard every online-
/// import fetch already enforces) and the host must be on the known allowlist
/// (OWASP: never trust/fetch an arbitrary user-supplied host as "ContraDB" —
/// see #667/#621; this intentionally drops self-hosted-ContraDB-mirror
/// support, since the mirror's host can no longer be constructed via this
/// builder).
String buildContraDbUrl(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbEmptyDanceInput,
    );
  }

  // Bare numeric id: build the canonical page URL from scratch.
  if (RegExp(r'^\d+$').hasMatch(trimmed)) {
    return Uri.https(contraDbHost, '/dances/$trimmed').toString();
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !uri.hasScheme ||
      (!uri.isScheme('http') && !uri.isScheme('https'))) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbInvalidDanceUrl,
    );
  }
  if (!uri.isScheme('https')) {
    throw const UrlFetchException(UrlFetchFailureReason.insecureScheme);
  }
  // Reject before building anything: an arbitrary public host must never be
  // trusted/fetched as "ContraDB" (#667/#621). Checked against the parsed
  // `uri.host` (never a substring match), so a lookalike host or a userinfo
  // (`user@host`) trick can't slip past this — `Uri.host` already resolves to
  // the real authority.
  if (!_isContraDbUrl(uri)) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbUnsupportedHost,
    );
  }

  final match = RegExp(r'/dances/(\d+)').firstMatch(uri.path);
  if (match == null) {
    throw const UrlFetchException(UrlFetchFailureReason.contraDbMissingDanceId);
  }
  final id = match.group(1)!;
  // Preserve the pasted host/port (already allowlisted above); canonicalize
  // the path and drop any query/fragment. User-info (credentials) is
  // intentionally dropped — it is never needed to fetch /dances/N and could
  // leak via logs or the UI.
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: '/dances/$id',
  ).toString();
}

/// The numeric Caller's Box dance id in what the user typed: a bare id or a
/// pasted `dance.php?id=N` link.
///
/// Validation is [buildCallersBoxJsonUrl]'s, so every input it rejects raises
/// the same typed [UrlFetchException]. A link to another page under the
/// mirror (`index.php?id=…`), or an `id` that is not a number, raises
/// [UrlFetchFailureReason.callersBoxMissingId]: only the id is kept, so any
/// other page's id would silently load whichever dance has that number, which
/// is also why [extractSharedDanceLink] requires `dance.php`. Returning the id,
/// not the built URL, lets `CallersBoxOnline.loadPreview` rebuild its own
/// canonical fetch URL from it, as it does for an OS-shared link
/// ([SharedDanceLink]).
String callersBoxDanceIdFromInput(String input) {
  final uri = Uri.parse(buildCallersBoxJsonUrl(input));
  final id = uri.queryParameters['id'];
  if (uri.normalizePath().path.toLowerCase() !=
          '$callersBoxPathPrefix/dance.php' ||
      id == null ||
      !_numericIdRe.hasMatch(id)) {
    throw const UrlFetchException(UrlFetchFailureReason.callersBoxMissingId);
  }
  return id;
}

/// The numeric ContraDB dance id in what the user typed: a bare id or a pasted
/// `…/dances/N` link. Validation is [buildContraDbUrl]'s, so every input it
/// rejects raises the same typed [UrlFetchException].
String contraDbDanceIdFromInput(String input) => _contraDbDancePathRe
    .firstMatch(Uri.parse(buildContraDbUrl(input)).path)!
    .group(1)!;

final RegExp _numericIdRe = RegExp(r'^\d+$');

/// [buildContraDbUrl] always returns exactly this path.
final RegExp _contraDbDancePathRe = RegExp(r'^/dances/(\d+)$');

/// Builds the canonical ContraDB **program**-page URL from what the user typed.
///
/// ContraDB serves each program (set list) as HTML at `contradb.com/programs/N`.
/// Accepts either a bare numeric id (`"33"`) → `https://contradb.com/programs/33`,
/// or a pasted **https URL**, with a host in [_isContraDbUrl]'s allowlist
/// (`contradb.com` or `www.contradb.com`), whose path contains `/programs/N`
/// (query/fragment and user-info are dropped). Throws a [UrlFetchException]
/// (safe message) for empty input, a non-https URL, a URL whose host isn't a
/// known ContraDB host, or a URL with no program id. Only `https` is accepted
/// and the host must be on the known allowlist (OWASP: never trust/fetch an
/// arbitrary user-supplied host as "ContraDB" — see #667/#621; this
/// intentionally drops self-hosted-ContraDB-mirror support).
String buildContraDbProgramUrl(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbEmptyProgramInput,
    );
  }

  if (RegExp(r'^\d+$').hasMatch(trimmed)) {
    return Uri.https(contraDbHost, '/programs/$trimmed').toString();
  }

  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !uri.hasScheme ||
      (!uri.isScheme('http') && !uri.isScheme('https'))) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbInvalidProgramUrl,
    );
  }
  if (!uri.isScheme('https')) {
    throw const UrlFetchException(UrlFetchFailureReason.insecureScheme);
  }
  // Reject before building anything — see buildContraDbUrl above (#667/#621).
  if (!_isContraDbUrl(uri)) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbUnsupportedHost,
    );
  }

  final match = RegExp(r'/programs/(\d+)').firstMatch(uri.path);
  if (match == null) {
    throw const UrlFetchException(
      UrlFetchFailureReason.contraDbMissingProgramId,
    );
  }
  final id = match.group(1)!;
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    port: uri.hasPort ? uri.port : null,
    path: '/programs/$id',
  ).toString();
}

/// Upper bound on the number of digits accepted as a ContraDB program id when
/// deriving import provenance. Real ids are short; a longer run of digits is
/// untrusted noise and is rejected so a pathological value never reaches storage
/// or the marker index (defense-in-depth on top of the numeric-only shape).
const int _kMaxContraDbProgramIdDigits = 18;

/// Extracts the **canonical numeric ContraDB program id** from what the user
/// typed (a bare id or a `/programs/N` URL), for use as import provenance
/// (`Provenance.externalId`). Returns `null` — never throws — when no valid,
/// length-bounded numeric id can be found, so a failure to capture provenance
/// degrades gracefully to a title-only "possibly imported" hint rather than
/// blocking or corrupting the import.
///
/// The id is treated as untrusted input: only digits are accepted and the digit
/// count is capped ([_kMaxContraDbProgramIdDigits]).
String? contraDbProgramIdFromInput(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;
  String? candidate;
  if (RegExp(r'^\d+$').hasMatch(trimmed)) {
    candidate = trimmed;
  } else {
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      candidate = RegExp(r'/programs/(\d+)').firstMatch(uri.path)?.group(1);
    }
  }
  if (candidate == null || candidate.length > _kMaxContraDbProgramIdDigits) {
    return null;
  }
  return candidate;
}

/// Hard cap on the length of a URL string shared into the app from the OS
/// share sheet / an `ACTION_SEND` intent (issue #343).
///
/// The shared string is **untrusted OS-provided input** — a malicious app or
/// user can hand this entry point *any* string. We reject anything longer than
/// a generous real URL before parsing it, so a pathological megabyte-long
/// "URL" can't be fed into `Uri.parse` / a regex (OWASP: uncontrolled input /
/// resource consumption). A real `contradb.com/programs/N` link is well under
/// this.
const int kMaxSharedImportUrlLength = 2048;

/// OWASP-hardens a URL shared into the app from the OS **share sheet** /
/// `ACTION_SEND` intent (issue #343) and returns the canonical
/// `https://contradb.com/programs/N` URL to hand the import pipeline, or throws
/// a [UrlFetchException] whose message is safe to show and **never echoes the
/// raw shared string** (so a hostile or credential-bearing input can't leak
/// into the UI/logs).
///
/// The shared string is **untrusted input**: any app or user can share any
/// string to this boundary. This validator runs *before* the string reaches
/// [buildContraDbProgramUrl] / [fetchImportUrl], as a first, ingest-time gate
/// in **front of** — never a replacement for — the shared SSRF host guard
/// (#332, [isBlockedImportHost] / [_guardFetchUri], re-applied at fetch time
/// and on every redirect hop). Defense in depth.
///
/// Validation (in order, fail-closed):
/// 1. **Length cap** — reject empty / whitespace-only / longer than
///    [kMaxSharedImportUrlLength] input before parsing.
/// 2. **Parse + scheme allow-list** — must parse as a URI with an **`https`**
///    scheme. `http`, `file`, `javascript:`, `data:`, `content:`, a custom
///    scheme, or an unparseable/relative string are all rejected. (Stricter
///    than the manual paste flow, which tolerates `http`, because this input is
///    hostile OS text rather than something the user typed.)
/// 3. **Host allow-list** — the host must equal [contraDbHost]
///    (`contradb.com`, case-insensitively). Any other host — including a
///    self-hosted ContraDB, an SSRF probe at an internal name, or a look-alike
///    — is rejected. A shared link always carries a full host, so no bare-id
///    branch is offered here.
/// 4. **Path shape** — the path must be exactly `/programs/<digits>` (a
///    trailing slash is tolerated). `/dances/N`, arbitrary paths, path-traversal
///    attempts, and missing ids are rejected.
///
/// On success it returns the canonicalized URL built from the validated id
/// only (query, fragment, and any user-info credentials are dropped — nothing
/// from the shared string is interpolated verbatim), so there is no injection
/// surface into the URL handed onward.
String validateSharedContraDbProgramUrl(String shared) {
  const rejected = UrlFetchException(
    UrlFetchFailureReason.contraDbInvalidProgramLink,
  );

  final trimmed = shared.trim();
  if (trimmed.isEmpty || trimmed.length > kMaxSharedImportUrlLength) {
    throw rejected;
  }

  final uri = Uri.tryParse(trimmed);
  // Require an absolute https URL: reject unparseable input, relative refs,
  // and any non-https scheme (http/file/javascript/data/content/custom).
  if (uri == null || !uri.hasScheme || !uri.isScheme('https')) {
    throw rejected;
  }

  // Host allow-list: contradb.com only. `Uri.host` is already lowercased.
  if (uri.host != contraDbHost) {
    throw rejected;
  }

  // Path shape: exactly /programs/<digits> (optionally a trailing slash).
  final match = RegExp(r'^/programs/(\d+)/?$').firstMatch(uri.path);
  if (match == null) {
    throw rejected;
  }

  // Build the canonical URL from the validated id only — nothing from the
  // shared string is carried over verbatim (no query/fragment/user-info), so
  // there is no injection path into the URL handed to the pipeline.
  return Uri.https(contraDbHost, '/programs/${match.group(1)!}').toString();
}

/// Hard cap on the length of the **raw** OS share payload (issue #343) before
/// any tokenizing/scanning happens.
///
/// Unlike a bare link, this payload may legitimately be `"Title\nURL"` (see
/// [extractSharedContraDbProgramUrl]), so it can be a little longer than a lone
/// URL — but it is still untrusted OS input and must be bounded before it
/// reaches a regex, so a pathological multi-megabyte "share" can't drive
/// resource consumption (OWASP: uncontrolled input). Comfortably fits a real
/// page title plus a `contradb.com/programs/N` link.
const int kMaxSharedImportTextLength = 8192;

/// Matches a single `https://…` token (whitespace-delimited) inside a raw share
/// payload. Deliberately **ReDoS-safe**: a single linear `\S+` quantifier with
/// no nesting/alternation/backtracking traps, run only over already
/// length-bounded input ([kMaxSharedImportTextLength]). Scheme match is
/// case-insensitive; the token itself is handed to
/// [validateSharedContraDbProgramUrl] for the real, strict checks.
final RegExp _sharedHttpsUrlToken = RegExp(
  r'https://\S+',
  caseSensitive: false,
);

/// OWASP-hardens raw text shared into the app from the OS **share sheet** /
/// `ACTION_SEND` intent (issue #343) and returns the canonical
/// `https://contradb.com/programs/N` URL, or throws a [UrlFetchException] whose
/// message is safe to show and **never echoes the raw shared string**.
///
/// Why this exists in front of [validateSharedContraDbProgramUrl]: the OS hands
/// us the sharing app's `EXTRA_TEXT` verbatim, and that is **not** always a bare
/// URL. Chrome and Samsung Internet share a bare URL (title travels separately
/// in `EXTRA_SUBJECT`), but Firefox for Android puts `"<page title>\n<url>"` in
/// `EXTRA_TEXT`. Validating the whole string would silently reject every share
/// from those browsers. So we first extract exactly one URL token, then run the
/// full strict validator on it.
///
/// The shared string is **untrusted input** — any app or user can share any
/// string here. Fail-closed, in order:
/// 1. **Length cap** — reject empty / whitespace-only / longer than
///    [kMaxSharedImportTextLength] before scanning (bounds the regex).
/// 2. **Single-candidate extraction** — collect `https://…` tokens with a
///    ReDoS-safe linear regex ([_sharedHttpsUrlToken]). Require **exactly one**:
///    zero candidates (a title with no link) and more than one candidate (an
///    ambiguous payload that could smuggle an attacker URL past a human) are
///    both rejected. `http`/other-scheme tokens are never candidates.
/// 3. **Full validation** — the single candidate is passed to
///    [validateSharedContraDbProgramUrl] (https-only, `contradb.com` host
///    allow-list, `/programs/<digits>` path, canonical rebuild), which remains
///    the single source of truth and front-runs — never replaces — the #332
///    SSRF guard applied at fetch time.
String extractSharedContraDbProgramUrl(String rawShared) {
  const rejected = UrlFetchException(
    UrlFetchFailureReason.contraDbInvalidProgramLink,
  );

  final trimmed = rawShared.trim();
  if (trimmed.isEmpty || trimmed.length > kMaxSharedImportTextLength) {
    throw rejected;
  }

  final candidates = _sharedHttpsUrlToken
      .allMatches(trimmed)
      .map((m) => m.group(0)!)
      .toList(growable: false);
  if (candidates.length != 1) {
    throw rejected;
  }

  // Delegates every real check (scheme/host/path/canonicalization) to the
  // strict validator — extraction only decides *which* token to validate.
  return validateSharedContraDbProgramUrl(candidates.first);
}

/// Source of a single-dance URL shared through the operating system.
enum SharedDanceSource { callersBox, contraDb }

/// A validated, source-specific single-dance target from an OS share payload.
///
/// The canonical [id] is deliberately kept separate from the original URL. The
/// import services rebuild their fixed source URLs from it, so query parameters,
/// fragments, and credentials from the shared string can never reach a fetch.
class SharedDanceLink {
  const SharedDanceLink({required this.source, required this.id});

  final SharedDanceSource source;
  final String id;
}

/// Extracts one supported single-dance URL from raw OS share text.
///
/// A browser may share a bare URL or title plus URL. As with
/// [extractSharedContraDbProgramUrl], this accepts exactly one bounded `https`
/// token, then requires an allowlisted source and a canonical dance-page shape.
/// It never returns a URL supplied by the sharing app; downstream services
/// rebuild their source-specific fetch URLs from the validated numeric [id].
SharedDanceLink extractSharedDanceLink(String rawShared) {
  const rejected = UrlFetchException(
    UrlFetchFailureReason.unsupportedSharedLink,
  );

  final trimmed = rawShared.trim();
  if (trimmed.isEmpty || trimmed.length > kMaxSharedImportTextLength) {
    throw rejected;
  }

  final candidates = _sharedHttpsUrlToken
      .allMatches(trimmed)
      .map((m) => m.group(0)!)
      .toList(growable: false);
  if (candidates.length != 1) throw rejected;

  final uri = Uri.tryParse(candidates.first);
  if (uri == null || !uri.isScheme('https')) throw rejected;

  final callersBoxPath = uri.normalizePath().path.toLowerCase();
  if (_isCallersBoxUrl(uri) &&
      callersBoxPath == '$callersBoxPathPrefix/dance.php') {
    final id = uri.queryParameters['id'];
    if (id != null && RegExp(r'^\d+$').hasMatch(id)) {
      return SharedDanceLink(source: SharedDanceSource.callersBox, id: id);
    }
  }

  if (_isContraDbUrl(uri)) {
    final match = RegExp(r'^/dances/(\d+)/?$').firstMatch(uri.path);
    if (match != null) {
      return SharedDanceLink(
        source: SharedDanceSource.contraDb,
        id: match.group(1)!,
      );
    }
  }

  throw rejected;
}

/// The ContraDB JSON search endpoint. ContraDB (a Rails app) exposes
/// `POST https://contradb.com/api/v1/dances` (Content-Type application/json);
/// the controller does `skip_before_action :verify_authenticity_token`, so no
/// CSRF token / login / cookie is required. The request body is built by
/// [buildContraDbSearchBody] and the JSON response is parsed by
/// [parseContraDbSearchResults]. Verified live 2026-07-17.
const String contraDbSearchUrl = 'https://contradb.com/api/v1/dances';

/// Fetches **ContraDB** title-, choreographer-, or figure-search results and
/// returns the raw JSON body, or throws a [UrlFetchException] with a
/// user-presentable message. See
/// [fetchContraDbSearch] for the default implementation; tests override this
/// seam to return a canned JSON response (or throw) so no real network call is
/// made.
///
/// Takes a [ContraDbSearchRequest] (not a URL, unlike
/// [CallersBoxSearchFetcher]):
/// ContraDB search is a POST to a single fixed endpoint whose JSON body carries
/// the query, so the transport — not the caller — assembles the request.
typedef ContraDbSearchFetcher =
    Future<String> Function(ContraDbSearchRequest request);

/// A validated ContraDB search criterion for the injected transport seam.
///
/// [filter] is an internal fixed vocabulary value, never user-controlled
/// structure. It is `title`, `choreographer`, or `figure`; Figure [query] text
/// is normalized and must resolve to an exact canonical ContraDB move name.
///
/// An **expression** request ([ContraDbSearchRequest.expression]) instead
/// carries a complete ContraDB filter array, built by the app from the
/// Advanced query builder (`translateDanceFilterToContraDb`) and never from
/// raw user text; its [query] is empty and its [filter] is `advanced`.
class ContraDbSearchRequest {
  const ContraDbSearchRequest({
    required this.query,
    required this.filter,
    this.offset = 0,
  }) : expression = null;

  const ContraDbSearchRequest.expression(
    List<Object?> this.expression, {
    this.offset = 0,
  }) : query = '',
       filter = 'advanced';

  final String query;
  final String filter;

  /// The complete ContraDB filter array for an Advanced search, else `null`.
  final List<Object?>? expression;

  /// How many matches to skip: the start of the page to fetch. ContraDB's
  /// `numberMatching` does not change with it.
  final int offset;
}

/// POSTs [body] to the ContraDB search endpoint [uri] with [client].
///
/// Kept separate from the GET-oriented [_sendGuarded] because the two need
/// different redirect policies, not because this request is less trusted: the
/// caller validates [uri] with [_guardFetchUri] exactly as [_sendGuarded] does,
/// so this POST inherits the same `https`-only, [isBlockedImportHost] and
/// userInfo-stripping guarantees.
///
/// Where it differs is that it **refuses** redirects (`followRedirects =
/// false`) rather than following them under the host allowlist (#765). A raw
/// [http.Request] defaults `followRedirects` to `true`, so before this the
/// search POST followed hops with no guard at all — no scheme check, no
/// blocked-host check, no allowlist. Declining is deliberate and is *stricter*
/// than [_sendGuarded], for two reasons:
///
/// - **A followed POST redirect can retransmit the request body.** The body
///   here is the user's search text; a `307`/`308` hop would resend it to the
///   new host. Refusing keeps it from ever leaving the endpoint it was
///   addressed to.
/// - **POST redirect semantics are status-dependent** (RFC 9110 §15.4):
///   `301`/`302`/`303` change the method to `GET` and drop the body, while
///   `307`/`308` preserve both. A hop loop that simply re-issued the POST would
///   implement neither correctly, and getting it right would add
///   method-switching branches that no call path can reach — [contraDbSearchUrl]
///   is a fixed endpoint that serves no redirect (measured live, 2026-08-02).
///   Untestable branches inside a guard are worse than a guard that declines
///   the capability.
///
/// A `30x` therefore arrives back at [fetchContraDbSearch] as an ordinary
/// non-2xx and surfaces as [UrlFetchFailureReason.contraDbHttpStatus] — an
/// existing, localized, non-URL-echoing failure. The search fails closed and
/// visibly rather than following an unvalidated hop.
///
/// The response is buffered under a running [importMaxResponseBytes] cap,
/// aborting with a generic [UrlFetchException] the moment the body would exceed
/// it (a single oversized chunk, or a lying/absent Content-Length, can't push
/// the allocation past the cap). The caller wraps the returned future in
/// [importFetchTimeout], so both the `send` and this body read are bounded by a
/// single deadline.
Future<http.Response> _sendContraDbSearch(
  Uri uri,
  String body,
  http.Client client,
) async {
  final request = http.Request('POST', uri)
    ..followRedirects = false
    ..headers['Content-Type'] = 'application/json'
    ..body = body;
  final streamed = await client.send(request);
  final builder = BytesBuilder(copy: false);
  await for (final chunk in streamed.stream) {
    if (builder.length + chunk.length > importMaxResponseBytes) {
      throw const UrlFetchException(UrlFetchFailureReason.responseTooLarge);
    }
    builder.add(chunk);
  }
  return http.Response.bytes(
    builder.takeBytes(),
    streamed.statusCode,
    headers: streamed.headers,
    request: streamed.request,
    reasonPhrase: streamed.reasonPhrase,
  );
}

/// Default [ContraDbSearchFetcher]: POSTs [query] using [filter] as a ContraDB
/// title-, choreographer-, or figure-search JSON body to [contraDbSearchUrl]
/// (or, when [expression] is given, that complete Advanced filter array and
/// neither [query] nor [filter])
/// (with an [importFetchTimeout]) and returns the response body. Figure queries
/// are normalized and invalid or partial names are rejected before the POST.
/// Throws a [UrlFetchException] with a clear, user-presentable message for a
/// network failure, a timeout, a non-2xx status, or an empty body.
///
/// [client] is an injection point for tests (e.g. `package:http`'s
/// `MockClient`); production callers omit it and a one-shot client is used.
Future<String> fetchContraDbSearch(
  String query, {
  String filter = 'title',
  List<Object?>? expression,
  int offset = 0,
  http.Client? client,
}) async {
  // [contraDbSearchUrl] is a hard-coded public https constant, so this guard
  // has nothing to reject today. It runs anyway because "the destination is a
  // constant" is a property of the current code rather than an invariant, and
  // this is the line that would catch a later change making the endpoint
  // configurable or non-https (#765). Deliberately not unit-tested: observing
  // it would mean adding a URL-injection seam to production purely so a test
  // could feed it a bad value, which widens the very surface the guard exists
  // to narrow. _sendContraDbSearch additionally refuses redirects, so no
  // unvalidated hop can follow this check.
  final uri = _guardFetchUri(Uri.parse(contraDbSearchUrl));
  final body = expression != null
      ? buildContraDbFilterBody(expression, offset: offset)
      : buildContraDbSearchBody(query, filter: filter, offset: offset);
  final ownClient = client == null;
  final effectiveClient = client ?? http.Client();
  final http.Response response;
  try {
    // The timeout wraps the whole send + body-read (not just send), so a slow
    // or never-ending response body is bounded by [importFetchTimeout] too.
    response = await _sendContraDbSearch(
      uri,
      body,
      effectiveClient,
    ).timeout(importFetchTimeout);
  } on UrlFetchException {
    // diagnostics: silent — converts to UrlFetchException and rethrows; logged at the UI boundary
    rethrow;
  } on TimeoutException {
    // diagnostics: silent — converts to UrlFetchException(searchTimeout) and rethrows; logged at the UI boundary
    throw UrlFetchException(
      UrlFetchFailureReason.searchTimeout,
      timeoutSeconds: importFetchTimeout.inSeconds,
    );
  } on Object {
    // diagnostics: silent — converts to UrlFetchException(contraDbUnreachable) and rethrows;
    // Never interpolate the error here: keep ContraDB's failure message generic
    // and free of internal detail (matching the other guarded fetchers).
    throw const UrlFetchException(UrlFetchFailureReason.contraDbUnreachable);
  } finally {
    if (ownClient) effectiveClient.close();
  }

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw UrlFetchException(
      UrlFetchFailureReason.contraDbHttpStatus,
      statusCode: response.statusCode,
    );
  }
  final responseBody = response.body;
  if (responseBody.trim().isEmpty) {
    throw const UrlFetchException(UrlFetchFailureReason.contraDbEmptyResponse);
  }
  return responseBody;
}

/// Hosts serving The Caller's Box: the ibiblio.org mirror, which is the
/// canonical home. A Caller's Box URL there lives under the
/// [callersBoxPathPrefix] mirror prefix (so host alone is not enough to
/// recognize it — ibiblio.org serves many unrelated archives).
///
/// `thecallersbox.com` / `www.thecallersbox.com` were removed here (#766):
/// they have no DNS records at all, and the canonical prefix is
/// `https://www.ibiblio.org/contradance/thecallersbox/`. A registrable domain
/// left on an import allowlist is a standing risk — anyone who registers the
/// lapsed name inherits a host this app treats as a trusted import source —
/// so the entries are deleted rather than kept "just in case".
const Set<String> _ibiblioHosts = {'ibiblio.org', 'www.ibiblio.org'};

/// Hosts serving ContraDB dance pages.
const Set<String> _contraDbHosts = {'contradb.com', 'www.contradb.com'};

/// The canonical mirror path as lowercase segments, derived from
/// [callersBoxPathPrefix] so [_isCallersBoxUrl] and the URL builders cannot
/// drift apart on what "the Caller's Box mirror" means.
final List<String> _callersBoxPathSegments = callersBoxPathPrefix
    .split('/')
    .where((segment) => segment.isNotEmpty)
    .map((segment) => segment.toLowerCase())
    .toList(growable: false);

/// Returns `true` if [uri] is a Caller's Box URL: an [_ibiblioHosts] host whose
/// path begins with the canonical mirror prefix [callersBoxPathPrefix].
///
/// Compares the **parsed** `uri.host` against the allowlist by exact string
/// equality (never substring/`contains`), so a lookalike host — e.g.
/// `ibiblio.org.evil.com` or `evilibiblio.org` — never matches, and a userinfo
/// trick (`https://www.ibiblio.org@evil.com/...`) can't slip through either:
/// `Uri.host` already resolves to the real authority (`evil.com`), not the
/// string before the `@`.
///
/// The path check normalizes dot-segments (`.`/`..`) via [Uri.normalizePath]
/// and then matches **exact leading path segments** (not a raw substring match
/// on the joined path string), so neither a crafted
/// `/contradance/thecallersbox/../someotherarchive/x` (which resolves away from
/// the mirror directory) nor an unrelated path that merely contains the
/// substring (e.g. `/notthecallersboxfeed/x`) can slip past it.
///
/// It requires the **whole** prefix rather than a `thecallersbox` segment
/// anywhere in the path. ibiblio.org hosts many independent archives, so
/// accepting `/anyarchive/thecallersbox/...` would let unrelated ibiblio
/// content be fetched and parsed as trusted Caller's Box import data — and
/// would be broader than what [buildCallersBoxJsonUrl] builds, what the update
/// to `docs/user/imports.md` promises users, and what
/// [UrlFetchFailureReason.callersBoxUnsupportedHost]'s message tells them.
///
/// Both limbs matter, which is why callers must treat this as a predicate over
/// the whole [Uri] and never as a host check.
///
/// Shared by [ImportSource.matchesUrl] (UI auto-detection),
/// [buildCallersBoxJsonUrl] (the actual fetch-URL builder), and
/// [_redirectAllowlistFor] (the per-hop redirect guard) so the three can never
/// drift — a URL the UI recognizes as Caller's Box is exactly the set the
/// builder will ever fetch from, and exactly the set a Caller's Box fetch may
/// redirect within.
bool _isCallersBoxUrl(Uri uri) {
  if (!_ibiblioHosts.contains(uri.host.toLowerCase())) return false;
  final segments = uri.normalizePath().pathSegments;
  if (segments.length < _callersBoxPathSegments.length) return false;
  for (var i = 0; i < _callersBoxPathSegments.length; i++) {
    if (segments[i].toLowerCase() != _callersBoxPathSegments[i]) return false;
  }
  return true;
}

/// Returns `true` if [uri] names a known ContraDB host ([_contraDbHosts]).
///
/// Compares the **parsed** `uri.host` against the allowlist by exact string
/// equality (never substring/`contains`), so a lookalike host — e.g.
/// `evilcontradb.com` or `contradb.com.evil.com` — never matches, and a
/// userinfo trick (`https://contradb.com@evil.com/...`) can't slip through
/// either: `Uri.host` already resolves to the real authority (`evil.com`),
/// not the string before the `@`.
///
/// Shared by [ImportSource.matchesUrl] (UI auto-detection),
/// [buildContraDbUrl] / [buildContraDbProgramUrl] (the actual fetch-URL
/// builders), and [_redirectAllowlistFor] (the per-hop redirect guard) so they
/// can never drift — a URL the UI recognizes as ContraDB is exactly the set of
/// hosts the builders will ever fetch from, and exactly the set a ContraDB
/// fetch may redirect within. That last part matters in practice:
/// `www.contradb.com` 301s to `contradb.com`, so the allowlist (not host
/// equality) is what keeps a live canonical-domain redirect working.
///
/// #667/#621: this intentionally drops self-hosted-ContraDB-mirror support —
/// only the official host set is trusted/fetched as "ContraDB".
bool _isContraDbUrl(Uri uri) => _contraDbHosts.contains(uri.host.toLowerCase());

/// The canonical, ordered list of selectable import sources
/// (`docs/ROADMAP-archive.md` Phase 6.3/6.4/6.5): a pasted title list
/// (issue #823), the [CallersBoxAdapter] ("The Caller's Box"), the
/// [ContraDbHtmlAdapter] ("ContraDB"), the generic [GenericJsonAdapter] ("a
/// Caller's Compendium JSON file"), and the [CallersCompanionUsrAdapter] ("a
/// Caller's Companion .USR file", a binary FileMaker 12 migration that also
/// imports the program history), and the [DanceOrganiserAdapter] ("a Dance
/// Organiser database", #2806).
///
/// Order and default selection are separate concerns (see
/// [ImportSource.preselected]): the title list leads the dropdown, while The
/// Caller's Box is what the screen opens on. Before #823 the screen selected
/// `sources.first`, so the generic-JSON source was both first *and* the default;
/// this list changes that default deliberately, per the maintainer's request on
/// issue #823.
///
/// Extracted here so every launch point (Settings and the Collection blade)
/// shares one definition and the two can never drift. `picker`/`fetcher`
/// injection is handled separately by each caller via [ImportReviewScreen].
List<ImportSource> defaultImportSources() => [
  ImportSource(
    kind: ImportSourceKind.titleList,
    // The drafts this source reviews are parsed by the Caller's Box adapter (it
    // resolves each title through `CallersBoxOnline.loadPreview`), so this is
    // the honest factory — and it keeps the source on the shared dance-only
    // commit path, never Caller's Companion's program persistence.
    adapterFactory: CallersBoxAdapter.new,
    pastedTextOnly: true,
  ),
  ImportSource(
    kind: ImportSourceKind.callersBox,
    adapterFactory: CallersBoxAdapter.new,
    urlBuilder: buildCallersBoxJsonUrl,
    matchesUrl: _isCallersBoxUrl,
    preselected: true,
  ),
  ImportSource(
    kind: ImportSourceKind.contraDb,
    adapterFactory: ContraDbHtmlAdapter.new,
    urlBuilder: buildContraDbUrl,
    matchesUrl: _isContraDbUrl,
  ),
  ImportSource(
    kind: ImportSourceKind.genericJson,
    adapterFactory: GenericJsonAdapter.new,
  ),
  ImportSource(
    kind: ImportSourceKind.callersCompanionUsr,
    // Parsed on a background isolate: a library-sized file takes seconds to
    // read, which would otherwise freeze the review screen.
    adapterFactory: () =>
        CallersCompanionUsrAdapter(reader: readCcUsrArchiveInIsolate),
    bytePicker: pickImportUsrFile,
  ),
  ImportSource(
    kind: ImportSourceKind.danceOrganiser,
    // Read on a background isolate, as a `.USR` is.
    adapterFactory: () =>
        DanceOrganiserAdapter(reader: readDanceOrganiserDatabaseInIsolate),
    bytePicker: pickImportDanceOrganiserFile,
  ),
  ImportSource(
    kind: ImportSourceKind.csv,
    adapterFactory: CsvAdapter.new,
    bytePicker: pickImportCsvFile,
  ),
  ImportSource(
    kind: ImportSourceKind.textDocument,
    adapterFactory: CsvAdapter.new,
    bytePicker: pickImportTextDocumentFile,
  ),
];

/// Auto-detects which [ImportSource] a URL-mode [input] belongs to, so the
/// review screen can flip the source selector for the user as they paste a
/// link. Returns the first source in [sources] whose [ImportSource.matchesUrl]
/// recognizes the parsed URL, or `null` when nothing matches.
///
/// Returns `null` (leaving the current selection unchanged — never forcing the
/// generic source) for:
/// - empty input;
/// - a **bare numeric id** (`"1"`) — it has no host to detect, which is exactly
///   why the explicit selector is retained;
/// - any input that is not a valid http(s) URL;
/// - a valid URL whose host no source recognizes.
ImportSource? detectSourceForUrl(String input, List<ImportSource> sources) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;
  // A bare id has no host — keep whatever the user selected.
  if (RegExp(r'^\d+$').hasMatch(trimmed)) return null;

  final uri = Uri.tryParse(trimmed);
  if (uri == null ||
      !uri.hasScheme ||
      (!uri.isScheme('http') && !uri.isScheme('https'))) {
    return null;
  }

  for (final source in sources) {
    if (source.matchesUrl?.call(uri) ?? false) return source;
  }
  return null;
}
