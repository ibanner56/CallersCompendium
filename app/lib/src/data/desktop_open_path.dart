import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;

import 'backup_io.dart' show kMaxBackupFileBytes;

/// The extension Windows and Linux register for the app (PLAT-3). The only
/// files a desktop "open with" request may name.
const String kDesktopShareFileExtension = '.ccshare';

/// Why a desktop open request was refused before anything read the file.
enum DesktopOpenRejection {
  /// Empty, or holds a control character (no real share file is named so,
  /// and a newline would split the loopback request line), or, on Windows, a
  /// `:` after the drive letter, which names an alternate data stream.
  malformed,

  /// Not an absolute path. The two launches have different working
  /// directories, so a relative path could name the wrong file. On Windows
  /// only a drive-absolute path (`C:\...`) counts: a root-relative `\x`
  /// resolves against whichever drive is current.
  notAbsolute,

  /// A path that starts with two separators in any mix (`\\server\share`,
  /// `/\server`, `\\?\`, `\\.\`) or with the NT prefix `\??\`. On Windows
  /// these reach a named host or a device, and a loopback peer must not be
  /// able to make the app contact a host: the stat alone would send the
  /// user's credentials to it.
  remote,

  /// The name does not end in [kDesktopShareFileExtension].
  wrongExtension,

  /// Missing, or not a regular file: a symlink (not followed), a directory, a
  /// named pipe, a socket or a device. On Windows also a file under a
  /// symlinked or junctioned directory.
  notRegularFile,

  /// A reserved Windows device name such as `COM1.ccshare` or `nul.ccshare`,
  /// which Windows 10 and earlier open as the device.
  deviceName,

  /// Larger than [kMaxBackupFileBytes], the largest file intake reads any of.
  /// A smaller file over the share-file cap is intake's to judge: it names a
  /// full backup a backup and refuses anything else as too large.
  tooLarge,
}

/// The outcome of [checkDesktopOpenPath]: either the [path] to hand to intake,
/// or the [rejection].
class DesktopOpenCheck {
  const DesktopOpenCheck.accepted(String this.path) : rejection = null;
  const DesktopOpenCheck.rejected(DesktopOpenRejection this.rejection)
    : path = null;

  final String? path;
  final DesktopOpenRejection? rejection;
}

/// Checks a path that reached the app from a desktop launch: the command line
/// of this launch, or an `open` request on the single-instance loopback
/// channel.
///
/// The loopback channel is unauthenticated, so any local process can send a
/// path. A path that passes here only ever reaches import review, which reads
/// and validates the content itself and commits nothing until the user
/// confirms. The checks keep the request from naming anything but a local,
/// regular, size-capped `.ccshare` file:
///
/// - no control characters, and an absolute path (on Windows, drive-absolute
///   with no alternate data stream);
/// - no UNC, device or NT-namespace path (two leading separators, or `\??\`);
/// - on Windows, no reserved device name (`CON`, `NUL`, `COM1`, ...);
/// - the [kDesktopShareFileExtension] extension, compared case-insensitively;
/// - on Windows, no directory above the file is a symlink or junction: a
///   directory symlink can point at a UNC path, so a link there reaches a
///   remote host as surely as one at the file does. The walk runs from the
///   drive root down and stops at the first link without stat'ing past it;
/// - the last path component is a regular file, checked without following a
///   symlink or junction there (on Windows, another reparse point, such as a
///   OneDrive file, is followed);
/// - at most [maxBytes] ([kMaxBackupFileBytes] by default: intake applies
///   the share-file cap itself, and names a backup over it a backup).
///
/// [context] decides the path rules (the platform's by default), so the
/// Windows rules can be tested on any host. The file-system checks go through
/// [probe], which is the real file system unless a test substitutes it.
///
/// The read happens later, by path, so a file swapped between this check and
/// that read is not caught here. Intake's read stops at the cap whatever the
/// file reports as its length (`ArchiveIntakeService`), it validates the bytes,
/// and review still needs the user's confirmation. Only the last component is
/// checked for a symlink off Windows: a symlinked parent directory is followed
/// there (`/tmp` and `/home` are links on some systems, and a POSIX link
/// cannot reach a network host the way a Windows directory symlink can).
Future<DesktopOpenCheck> checkDesktopOpenPath(
  String raw, {
  int maxBytes = kMaxBackupFileBytes,
  p.Context? context,
  @visibleForTesting DesktopFileProbe? probe,
}) async {
  final path = context ?? p.context;
  final windows = path.style == p.Style.windows;
  if (raw.isEmpty || raw.codeUnits.any((c) => c < 0x20 || c == 0x7f)) {
    return const DesktopOpenCheck.rejected(DesktopOpenRejection.malformed);
  }
  if (_twoLeadingSeparators.hasMatch(raw) || raw.startsWith(r'\??\')) {
    return const DesktopOpenCheck.rejected(DesktopOpenRejection.remote);
  }
  if (windows) {
    if (!_windowsDriveAbsolute.hasMatch(raw)) {
      return const DesktopOpenCheck.rejected(DesktopOpenRejection.notAbsolute);
    }
    if (raw.indexOf(':', 2) >= 0) {
      return const DesktopOpenCheck.rejected(DesktopOpenRejection.malformed);
    }
  } else if (!path.isAbsolute(raw)) {
    return const DesktopOpenCheck.rejected(DesktopOpenRejection.notAbsolute);
  }
  if (path.extension(raw).toLowerCase() != kDesktopShareFileExtension) {
    return const DesktopOpenCheck.rejected(DesktopOpenRejection.wrongExtension);
  }
  if (windows && _isReservedWindowsName(path.basename(raw))) {
    return const DesktopOpenCheck.rejected(DesktopOpenRejection.deviceName);
  }
  final fs = probe ?? const DesktopFileProbe();
  try {
    if (windows && await _hasLinkedParent(path, raw, fs)) {
      return const DesktopOpenCheck.rejected(
        DesktopOpenRejection.notRegularFile,
      );
    }
    var type = await fs.type(raw, followLinks: false);
    // Windows reports every reparse point as a link when not following, and
    // OneDrive keeps a cloud reparse point on files it has downloaded. Only a
    // symlink or junction is a link here; any other reparse point is judged
    // by what it resolves to.
    if (windows &&
        type == FileSystemEntityType.link &&
        !await fs.isSymlinkOrJunction(raw)) {
      type = await fs.type(raw, followLinks: true);
    }
    if (type != FileSystemEntityType.file) {
      return const DesktopOpenCheck.rejected(
        DesktopOpenRejection.notRegularFile,
      );
    }
    if (await fs.length(raw) > maxBytes) {
      return const DesktopOpenCheck.rejected(DesktopOpenRejection.tooLarge);
    }
  } on FileSystemException {
    // diagnostics: silent — a file that cannot be stat'ed is refused like a missing one
    return const DesktopOpenCheck.rejected(DesktopOpenRejection.notRegularFile);
  }
  return DesktopOpenCheck.accepted(raw);
}

/// Whether a directory above [raw] is a symlink or junction, judged from the
/// drive root down without following any link: the first one found ends the
/// walk, so nothing below it is touched.
///
/// [raw] is normalized first. Win32 folds `.` and `..` before it reaches the
/// disk, so a linked directory that a `..` cancels out is never traversed and
/// is not a reason to refuse. A directory that does not exist, or a reparse
/// point that is neither a symlink nor a junction (a OneDrive folder), is not
/// a link here; the file itself is judged next and a missing one is refused
/// there.
///
/// Known cost: Dart's `Link.target()` is believed to answer for every mount
/// point reparse tag, which junctions share with NTFS volume mounts, so a
/// folder that mounts a second disk is probably refused as well. Unverified
/// on a real Windows host.
Future<bool> _hasLinkedParent(
  p.Context path,
  String raw,
  DesktopFileProbe fs,
) async {
  final parts = path.split(path.normalize(raw));
  // parts: the drive root (`C:\`), each directory, then the file name.
  if (parts.length < 3) return false;
  var current = parts.first;
  for (final part in parts.sublist(1, parts.length - 1)) {
    current = path.join(current, part);
    final type = await fs.type(current, followLinks: false);
    if (type == FileSystemEntityType.link &&
        await fs.isSymlinkOrJunction(current)) {
      return true;
    }
  }
  return false;
}

/// The file-system calls [checkDesktopOpenPath] makes, so a test can stand in
/// for Windows behaviour on any host.
class DesktopFileProbe {
  const DesktopFileProbe();

  Future<FileSystemEntityType> type(String path, {required bool followLinks}) =>
      FileSystemEntity.type(path, followLinks: followLinks);

  /// Whether [path] is a symlink or a junction. `Link.target` reads the link
  /// without following it, and on Windows it fails for any other reparse
  /// point (such as a OneDrive file).
  Future<bool> isSymlinkOrJunction(String path) async {
    try {
      await Link(path).target();
      return true;
    } on FileSystemException {
      // diagnostics: silent — not a symlink or junction; the caller follows it instead
      return false;
    }
  }

  Future<int> length(String path) => File(path).length();
}

final RegExp _twoLeadingSeparators = RegExp(r'^[\\/]{2}');
final RegExp _windowsDriveAbsolute = RegExp(r'^[A-Za-z]:[\\/]');

/// Device names Windows (10 and earlier) maps a file name to whatever its
/// extension: the part before the first dot, ignoring case and trailing
/// spaces and dots. Includes the superscript-digit ports Microsoft's naming
/// rules also reserve.
const Set<String> _reservedWindowsNames = {
  'CON', 'PRN', 'AUX', 'NUL', 'CONIN\$', 'CONOUT\$', //
  'COM0', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8',
  'COM9', 'LPT0', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7',
  'LPT8', 'LPT9', 'COM¹', 'COM²', 'COM³', 'LPT¹', 'LPT²', //
  'LPT³',
};

bool _isReservedWindowsName(String basename) {
  final stem = basename.split('.').first.replaceFirst(RegExp(r'[ .]+$'), '');
  return _reservedWindowsNames.contains(stem.toUpperCase());
}

/// The share file this launch was asked to open, from its command-line
/// [args], made absolute against this process's working directory. `null`
/// when no argument names a [kDesktopShareFileExtension] file, or off Windows
/// and Linux (macOS delivers files through its app delegate instead).
///
/// The `.desktop` launcher passes the file as `%f` and the Windows
/// association as `"%1"`, so the path is one argument. The result is not
/// checked: [checkDesktopOpenPath] does that wherever it ends up.
String? desktopOpenPathFromArgs(List<String> args, {bool? platformOpensArgs}) {
  final opens = platformOpensArgs ?? (Platform.isWindows || Platform.isLinux);
  if (!opens) return null;
  for (final arg in args) {
    if (arg.toLowerCase().endsWith(kDesktopShareFileExtension)) {
      return p.normalize(p.absolute(arg));
    }
  }
  return null;
}
