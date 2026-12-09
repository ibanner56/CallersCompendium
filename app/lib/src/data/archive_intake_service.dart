import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_core/compendium_core.dart';

import 'backup_io.dart' show kMaxBackupFileBytes;
import 'import_io.dart'
    show
        ImportFileIsBackupException,
        ImportFileTooLargeException,
        importMaxResponseBytes,
        kBackupEnvelopeSniffBytes,
        readCappedBytes,
        startsWithBackupEnvelope;

/// Hard cap on the size of an incoming shared archive, in bytes.
///
/// A received file is **untrusted input** (OWASP): AirDrop / "Open with" hands
/// us an arbitrary file. We refuse anything larger than this *before* reading it
/// fully into memory, so a hostile or accidental multi-gigabyte file can't
/// exhaust memory. 25 MiB is far above any realistic program+dances bundle
/// (which is compact JSON) while still bounding the blast radius.
///
/// A full backup over this cap but within [kMaxBackupFileBytes] is named a
/// backup ([ArchiveIntakeRejectionReason.backup]) rather than too large, so the
/// user is sent to Restore, which accepts it. So the Android, iOS and macOS
/// staging code stops at this cap unless a file's first bytes open a backup's
/// envelope, and then at [kMaxBackupFileBytes]; the Windows and Linux open
/// check (`desktop_open_path.dart`) stops at [kMaxBackupFileBytes]. A file
/// either refuses is [ArchiveIntakeRejectionReason.tooLarge], and this service
/// applies this cap itself. `test/incoming_native_limits_test.dart` pins the
/// native literals to this cap, [kMaxBackupFileBytes] and
/// `kBackupEnvelopeSniffBytes`.
const int kMaxIncomingArchiveBytes = 25 * 1024 * 1024;

/// Whether [json]'s root is a full backup's envelope (`backupContainer`,
/// written by `encodeBackup`), which Restore reads, not an import (PLAT-2).
///
/// Shared by every way a backup can reach an import: a file opened from the
/// operating system ([ArchiveIntakeService]), and on Import dances
/// (`ImportReviewScreen`) a file chosen with Choose file…, text pasted into
/// the text box, or a body fetched by URL. Text that is not JSON is not a
/// backup; this never throws.
///
/// Text longer than [importMaxResponseBytes] characters (the URL route's body
/// cap, which is also the size above which that route judges a body by its
/// envelope alone) is judged by [startsWithBackupEnvelope] on its first
/// [kBackupEnvelopeSniffBytes] characters, not by a full parse, so a very large
/// paste is not decoded on the UI thread. The length is in UTF-16 units, so it
/// is a close proxy for bytes, not an exact one. A backup this size is written
/// with its envelope first, so the sniff finds it; a damaged backup of this
/// size is named a backup too, as the file route names one.
bool isBackupContainerJson(String json) {
  // A container is a JSON object that names its envelope; skip the parse for
  // anything else, so an ordinary share file of many megabytes is not decoded
  // an extra time when it is chosen.
  if (!json.trimLeft().startsWith('{') || !json.contains('backupContainer')) {
    return false;
  }
  if (json.length > importMaxResponseBytes) {
    // The first kBackupEnvelopeSniffBytes characters hold at least that many
    // bytes, so their encoding carries the same first bytes as the text.
    return startsWithBackupEnvelope(
      utf8.encode(json.substring(0, kBackupEnvelopeSniffBytes)),
    );
  }
  try {
    final root = jsonDecode(json);
    return root is Map && root.containsKey('backupContainer');
  } on FormatException {
    // diagnostics: silent — not JSON, so not a backup; the caller reads it as it would any other text
    return false;
  }
}

/// Reads the bytes of a file at [path]. The default reads from disk (enforcing
/// the size cap); tests inject bytes directly, so no real file or platform
/// channel is touched.
typedef ArchiveByteReader = Future<Uint8List> Function(String path);

/// Raised by the default file reader when a file exceeds the size cap, so the
/// oversized case is rejected *without* reading the whole file into memory.
class OversizedArchiveException implements Exception {
  const OversizedArchiveException(this.length);
  final int length;
  @override
  String toString() => 'OversizedArchiveException($length)';
}

/// Whether an intake attempt produced a validated bundle or rejected it.
enum ArchiveIntakeStatus { validated, rejected }

/// Why an intake attempt was rejected. This is the stable, localization-friendly
/// discriminator the UI maps to a user-facing string (via
/// `archive_intake_labels.dart`) — intake itself never bakes English prose.
///
/// Every reason maps to a **generic, non-leaking** message: none echoes a path,
/// raw bytes, or lower-layer parser text (CWE-209).
enum ArchiveIntakeRejectionReason {
  /// The file exceeds the size cap (rejected before/without full read).
  tooLarge,

  /// The file could not be read from disk at all.
  unreadable,

  /// The file was empty.
  empty,

  /// The bytes are not a well-formed Caller's Compendium archive (bad UTF-8,
  /// non-archive JSON, or an unreadable envelope).
  notArchive,

  /// The archive decoded fine but carried neither dances nor programs.
  noContent,

  /// The file is a full backup (its root is the `backupContainer` envelope),
  /// which Restore reads, not a share file (PLAT-2). Told apart from
  /// [noContent] so the caller is not told a whole library is empty.
  backup,
}

/// The outcome of an [ArchiveIntakeService] attempt. Intake **never throws** to
/// the caller: every failure — missing/unreadable file, oversized input,
/// non-text bytes, non-archive JSON, or an empty bundle — resolves to a
/// [rejected] result carrying a stable, non-leaking [reason] the UI maps to a
/// user-facing string.
///
/// A [validated] result carries the decoded [archive], the raw [json] the
/// review screen re-plans from, and the pre-computed [entityCount]
/// ([compendiumArchiveEntityCount]) used to decide the soft-cap warning. It
/// **does not** write anything: the commit is deferred to the review/consent
/// screen so nothing lands in the collection until the user confirms
/// (issue #432).
class ArchiveIntakeValidation {
  const ArchiveIntakeValidation._(
    this.status, {
    this.json,
    this.archive,
    this.entityCount = 0,
    this.reason,
  });

  factory ArchiveIntakeValidation.validated({
    required String json,
    required CompendiumArchive archive,
    required int entityCount,
  }) => ArchiveIntakeValidation._(
    ArchiveIntakeStatus.validated,
    json: json,
    archive: archive,
    entityCount: entityCount,
  );

  factory ArchiveIntakeValidation.rejected(
    ArchiveIntakeRejectionReason reason,
  ) => ArchiveIntakeValidation._(ArchiveIntakeStatus.rejected, reason: reason);

  final ArchiveIntakeStatus status;

  /// The raw, validated archive JSON. The review screen re-plans the dance side
  /// from this via the same `GenericJsonAdapter` path every import uses.
  final String? json;

  /// The decoded, validated archive. Committed (dances + programs + venues) by
  /// the review screen through [CompendiumArchiveImporter] **after** consent.
  final CompendiumArchive? archive;

  /// Total entities the bundle would write (dances + choreographers + programs
  /// + venues), computed pre-render from the validated decode — never trusted
  /// from a self-reported field in the untrusted bundle.
  final int entityCount;

  /// User-facing rejection reason as a stable discriminator. Deliberately
  /// carries no prose — the UI maps it to a generic, non-leaking localized
  /// string (`archive_intake_labels.dart`); it never echoes parser internals,
  /// paths, or stack traces (no information leak).
  final ArchiveIntakeRejectionReason? reason;

  bool get isValidated => status == ArchiveIntakeStatus.validated;
  bool get isRejected => status == ArchiveIntakeStatus.rejected;
}

/// Receives a shared [CompendiumArchive] file (from AirDrop / OS "Open with"),
/// and **validates it as untrusted input** — without writing anything.
///
/// This is the ingest gate for the share target (issue #298 receive side): the
/// bundle is decoded and every safety check runs Dart-side **before** any UI is
/// shown and **before** any write. A validated result is then handed to the
/// existing import review/consent screen, which is the only thing that commits —
/// so a shared/AirDropped bundle can never silently write into the trusted
/// collection without the user confirming first (issue #432).
///
/// Validation (OWASP — the file is untrusted):
/// - **Size cap** enforced while the file is read, whatever length it reports.
///   A full backup over it, up to [backupMaxBytes], is rejected as a backup
///   rather than too large; only its first bytes are looked at, and no more
///   than [maxBytes] is ever held.
/// - **Read deadline** ([readTimeout]): a read that never finishes, such as a
///   named pipe with no writer or a hung network drive, is rejected as
///   unreadable, so intake always ends and the next file can follow.
/// - Bytes must decode as UTF-8 text.
/// - The text must decode as a **well-formed** [CompendiumArchive]; a root that
///   isn't a Compendium archive is rejected.
/// - An archive from a **newer** build is not refused: it is read for the
///   fields this build knows, and the review says so for the whole file.
/// - An empty bundle (no dances and no programs) is rejected.
/// - **Parse-never-throws:** all of the above resolve to an
///   [ArchiveIntakeValidation] — the caller never sees an exception.
class ArchiveIntakeService {
  ArchiveIntakeService({
    ArchiveByteReader? readBytes,
    this.maxBytes = kMaxIncomingArchiveBytes,
    this.backupMaxBytes = kMaxBackupFileBytes,
    this.readTimeout = const Duration(seconds: 30),
  }) : _injectedReader = readBytes;

  final ArchiveByteReader? _injectedReader;
  final int maxBytes;

  /// The largest full backup that is named a backup rather than too large.
  final int backupMaxBytes;

  /// Longest a file read may take before it is rejected as unreadable. Far
  /// above the time to read [backupMaxBytes] from any local disk.
  final Duration readTimeout;

  /// Reads the file at [path], then validates it. Any read failure is rejected
  /// gracefully; an oversized file is rejected without being read into memory.
  Future<ArchiveIntakeValidation> validateFromPath(String path) async {
    final Uint8List bytes;
    try {
      bytes = await (_injectedReader ?? _readFileWithCap)(
        path,
      ).timeout(readTimeout);
    } on OversizedArchiveException {
      // diagnostics: silent — surfaced via ArchiveIntakeValidation.rejected(tooLarge) to the intake screen
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.tooLarge,
      );
    } on ImportFileIsBackupException {
      // diagnostics: silent — surfaced via ArchiveIntakeValidation.rejected(backup) to the intake screen
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.backup,
      );
    } catch (_) {
      // diagnostics: silent — surfaced via ArchiveIntakeValidation.rejected(unreadable) to the intake screen
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.unreadable,
      );
    }
    return validateBytes(bytes);
  }

  /// Validates raw archive [bytes] and, on success, returns the decoded archive,
  /// the raw JSON, and the entity count — **without writing anything**. Exposed
  /// for the intake wiring and for tests (which inject bytes directly, avoiding
  /// disk and channels).
  Future<ArchiveIntakeValidation> validateBytes(Uint8List bytes) async {
    // Defense in depth: re-check the cap even when bytes are supplied directly.
    if (bytes.length > maxBytes) {
      return ArchiveIntakeValidation.rejected(
        bytes.length <= backupMaxBytes && startsWithBackupEnvelope(bytes)
            ? ArchiveIntakeRejectionReason.backup
            : ArchiveIntakeRejectionReason.tooLarge,
      );
    }
    if (bytes.isEmpty) {
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.empty,
      );
    }

    final String json;
    try {
      json = utf8.decode(bytes);
    } catch (_) {
      // diagnostics: silent — surfaced via ArchiveIntakeValidation.rejected(notArchive) to the intake screen
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.notArchive,
      );
    }

    final ArchiveReadResult read;
    try {
      read = decodeArchive(json);
    } catch (_) {
      // diagnostics: silent — surfaced via ArchiveIntakeValidation.rejected(notArchive) to the intake screen;
      // decodeArchive is contract-bound not to throw for recoverable problems,
      // but stay defensive — never let anything escape intake.
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.notArchive,
      );
    }

    final rootUnreadable = read.errors.any(
      (e) => e.entityType == 'archive' && e.kind == ArchiveErrorKind.read,
    );
    if (rootUnreadable) {
      return ArchiveIntakeValidation.rejected(
        ArchiveIntakeRejectionReason.notArchive,
      );
    }

    // An archive from a newer build is let through: the review reads the
    // fields this build knows and says, once for the file, that some may be
    // left out, as it does for a file picked on the Import screen. That is
    // what a version bump is for (`archiveSchemaVersion`): refusing the file
    // here kept every bumped bundle out of a share-sheet or "Open with" import.
    final archive = read.archive;

    if (archive.dances.isEmpty && archive.programs.isEmpty) {
      return ArchiveIntakeValidation.rejected(
        isBackupContainerJson(json)
            ? ArchiveIntakeRejectionReason.backup
            : ArchiveIntakeRejectionReason.noContent,
      );
    }

    return ArchiveIntakeValidation.validated(
      json: json,
      archive: archive,
      entityCount: compendiumArchiveEntityCount(archive),
    );
  }

  /// Reads [path], stopping once more than [maxBytes] have arrived
  /// ([readCappedBytes]). The reported length is only a fast path and a buffer
  /// size hint: a device, a `/proc` file or a FUSE file can report 0 and
  /// stream without end, and a file can grow after it was measured, so the
  /// read itself is what is capped. Length and read share one open handle, so
  /// both see the same file.
  ///
  /// A file that reports more than [maxBytes] is refused from its first
  /// [kBackupEnvelopeSniffBytes] bytes unless they open a full backup's
  /// envelope; one that reports more than [backupMaxBytes] is refused unread.
  /// A backup is then read through to the end, held no further than
  /// [maxBytes], and refused as one ([ImportFileIsBackupException]) if it
  /// ends within [backupMaxBytes].
  Future<Uint8List> _readFileWithCap(String path) async {
    final file = await File(path).open();
    try {
      final length = await file.length();
      if (length > backupMaxBytes) {
        throw OversizedArchiveException(length);
      }
      if (length > maxBytes) {
        final head = await file.read(kBackupEnvelopeSniffBytes);
        if (!startsWithBackupEnvelope(head)) {
          throw OversizedArchiveException(length);
        }
        await file.setPosition(0);
      }
      return await readCappedBytes(
        _chunks(file),
        maxBytes: maxBytes,
        sizeHint: length,
        backupMaxBytes: backupMaxBytes,
      );
    } on ImportFileTooLargeException catch (error) {
      // diagnostics: silent — rethrown as the intake's own oversize signal
      throw OversizedArchiveException(error.length);
    } finally {
      await file.close();
    }
  }

  static Stream<List<int>> _chunks(RandomAccessFile file) async* {
    while (true) {
      final chunk = await file.read(64 * 1024);
      if (chunk.isEmpty) return;
      yield chunk;
    }
  }
}
