/// A dance as a link, and as a QR code to show in person (#2334).
///
/// The link carries exactly what a shared dance file carries: the output of
/// `buildDanceShareBundle`. This file never builds or filters that JSON;
/// whatever privacy filtering `buildDanceShareBundle` applies is therefore
/// inherited, and there is no second serialiser.
///
/// Two formats, told apart by the version after the scheme:
///
/// * **Version 2**, the one [encodeDanceLink] writes: `ccdance://2/` then
///   decimal digits. The bundle is compressed by zlib against a preset
///   dictionary of what every bundle repeats ([danceLinkDictionaryV2]). The
///   zlib stream's first six bytes are always the same, so the link leaves
///   them out and the reader puts them back; its last four, an Adler-32
///   checksum of the bundle, stay. Each seven bytes become seventeen digits,
///   and a last group of 1 to 6 bytes becomes 3, 5, 8, 10, 13 or 15. The code
///   holds the scheme as bytes and the digits in the QR code's numeric mode,
///   which spends 10 bits on three digits: about 57 bits for every 56 of
///   payload, where version 1's Base64 text spent 8 bits on every 6.
/// * **Version 1**, written by 0.11: `ccdance://1/` then the bundle compressed
///   with raw DEFLATE and Base64url-encoded without padding. Still read, never
///   written.
///
/// The payload lives in the URL *path*, never the host: an operating system
/// lowercases a URL's host, and Base64url is case-sensitive.
///
/// Two halves:
///
/// * [encodeDanceLink] and [planDanceCode]: what to show. The plan picks the
///   strongest error-correction level at which the link fits, and says whether
///   the brand mark may sit in the middle of the code.
/// * [decodeDanceLink]: the inverse, for the receiving side (#2335). It treats
///   its input as hostile and answers with a [DanceLinkException], never an
///   `Error`: it refuses a link past [kMaxDanceLinkLength], anything that is
///   not a version 1 or 2 dance link, a payload that inflates past
///   [kMaxDanceInflatedBytes], and one that inflates to nothing, to bytes that
///   are not UTF-8, or to text that is not a JSON object. A truncated
///   compressed stream is *not* an error to `dart:io`: it returns whatever it
///   has, possibly nothing. What turns that into a refusal is the JSON-object
///   check, since no proper prefix of a JSON object is itself one. A version 2
///   link's checksum is checked when the stream ends; a version 1 link has
///   none, so one changed in a character can still read, as a different
///   dance. Whether the JSON is a well-formed archive is the importer's
///   question, not this file's.
///
/// No network is involved in either half.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:qr/qr.dart';

import 'dance_link_dictionary.dart';

/// The text every dance link [encodeDanceLink] writes starts with: scheme and
/// format version.
const String danceLinkPrefix = 'ccdance://2/';

/// The format version [encodeDanceLink] writes, and the latest
/// [decodeDanceLink] reads. It also reads version 1.
const int danceLinkVersion = 2;

const String _danceLinkScheme = 'ccdance://';

/// The largest QR version (1 to 40, 4 modules wider each step) the app will
/// draw: 35, which is 157 by 157 modules.
///
/// Set from the maintainer's scan of real codes on a phone screen: a version
/// 35 code read, and a version 40 one (177 by 177) was uncertain. 35 is the
/// largest version known to read, not a measured edge, so versions 36 to 39
/// may read too; raising the cap needs the same scan. At this cap a level H
/// code with the mark holds a link of up to 2,326 digits after the prefix
/// (957 bytes of link payload), and one past 5,494 digits is
/// [DanceCodeTooLong] even at level L.
const int kMaxDanceCodeVersion = 35;

/// The longest link [decodeDanceLink] reads, in characters. A bound on hostile
/// input, with slack over the longest link a code can hold: a version 40 code
/// at level L holds a version 2 link of 7,066 characters (5,506 at the
/// [kMaxDanceCodeVersion] cap), and a version 1 link of at most 2,953.
/// [encodeDanceLink] on its own can return a longer link for a large dance;
/// [planDanceCode] reports such a dance as [DanceCodeTooLong].
const int kMaxDanceLinkLength = 8192;

/// The most a payload may inflate to, in bytes. A real dance's bundle is a few
/// KiB, and a link of [kMaxDanceLinkLength] characters carries about 6 KiB of
/// compressed data in version 1, or 3.3 KiB in version 2. The cap bounds more than the inflated bytes: validating
/// them parses the JSON, which costs tens of times their size in memory when
/// it is deeply nested (an 8 MiB payload cost about 370 MiB). Far below the
/// 25 MiB an opened file may be (`kMaxIncomingArchiveBytes`).
const int kMaxDanceInflatedBytes = 512 * 1024;

/// QR error-correction levels, strongest first, with how many data codewords
/// (bytes) a code of each version holds at that level (ISO/IEC 18004).
enum DanceCodeLevel {
  /// Recovers about 30% of the code: the only level safe to put the brand
  /// mark over.
  high(QrErrorCorrectLevel.H, [
    9, 16, 26, 36, 46, 60, 66, 86, 100, 122, 140, 158, 180, 197, 223, 253, //
    283, 313, 341, 385, 406, 442, 464, 514, 538, 596, 628, 661, 701, 745, //
    793, 845, 901, 961, 986, 1054, 1096, 1142, 1222, 1276,
  ]),
  quartile(QrErrorCorrectLevel.Q, [
    13, 22, 34, 48, 62, 76, 88, 110, 132, 154, 180, 206, 244, 261, 295, //
    325, 367, 397, 445, 485, 512, 568, 614, 664, 718, 754, 808, 871, 911, //
    985, 1033, 1115, 1171, 1231, 1286, 1354, 1426, 1502, 1582, 1666,
  ]),
  medium(QrErrorCorrectLevel.M, [
    16, 28, 44, 64, 86, 108, 124, 154, 182, 216, 254, 290, 334, 365, 415, //
    453, 507, 563, 627, 669, 714, 782, 860, 914, 1000, 1062, 1128, 1193, //
    1267, 1373, 1455, 1541, 1631, 1725, 1812, 1914, 1992, 2102, 2216, 2334,
  ]),
  low(QrErrorCorrectLevel.L, [
    19, 34, 55, 80, 108, 136, 156, 194, 232, 274, 324, 370, 428, 461, 523, //
    589, 647, 721, 795, 861, 932, 1006, 1094, 1174, 1276, 1370, 1468, 1531, //
    1631, 1735, 1843, 1955, 2071, 2191, 2306, 2434, 2566, 2702, 2812, 2956,
  ]);

  const DanceCodeLevel(this._qrLevel, this._dataCodewords);

  final int _qrLevel;
  final List<int> _dataCodewords;

  /// Data bits a code of [version] (1 to 40) holds at this level.
  int dataBits(int version) => _dataCodewords[version - 1] * 8;
}

/// The dictionary's bytes. ASCII, so its code units are its UTF-8 bytes.
final Uint8List _dictionary = Uint8List.fromList(
  danceLinkDictionaryV2.codeUnits,
);

/// The six bytes every version 2 zlib stream starts with, left out of the
/// link: the method byte, the flags byte (preset dictionary, best
/// compression), and the dictionary's Adler-32.
final Uint8List _v2StreamHeader = Uint8List.fromList([
  0x78,
  0xF9,
  ..._bigEndian32(_adler32(_dictionary)),
]);

List<int> _bigEndian32(int v) => [
  (v >> 24) & 0xFF,
  (v >> 16) & 0xFF,
  (v >> 8) & 0xFF,
  v & 0xFF,
];

int _adler32(List<int> bytes) {
  var a = 1, b = 0;
  for (final byte in bytes) {
    a = (a + byte) % 65521;
    b = (b + a) % 65521;
  }
  return (b << 16) | a;
}

/// Digits a last group of `index` bytes takes: the fewest that hold
/// 256^index - 1. A full group of [_groupBytes] takes [_groupDigits]. No two
/// differ by a multiple of [_groupDigits], so a link's length says how long
/// its last group is.
const List<int> _tailDigits = [0, 3, 5, 8, 10, 13, 15];
const int _groupBytes = 7;
const int _groupDigits = 17;

String _digitsOf(List<int> bytes) {
  final out = StringBuffer();
  for (var i = 0; i < bytes.length; i += _groupBytes) {
    final end = i + _groupBytes < bytes.length ? i + _groupBytes : bytes.length;
    var value = 0;
    for (var j = i; j < end; j++) {
      value = (value << 8) | bytes[j];
    }
    final width = end - i == _groupBytes ? _groupDigits : _tailDigits[end - i];
    out.write(value.toString().padLeft(width, '0'));
  }
  return out.toString();
}

/// The inverse of [_digitsOf], or null when [digits] are not a whole number of
/// groups or a group holds more than its bytes can. [digits] are ASCII digits.
Uint8List? _bytesOfDigits(String digits) {
  final whole = digits.length ~/ _groupDigits;
  final tail = _tailDigits.indexOf(digits.length % _groupDigits);
  if (tail < 0) return null;
  final out = Uint8List(whole * _groupBytes + tail);
  var at = 0;
  var o = 0;
  for (var g = 0; g <= whole; g++) {
    final bytes = g < whole ? _groupBytes : tail;
    if (bytes == 0) break;
    final width = g < whole ? _groupDigits : _tailDigits[tail];
    var value = 0;
    for (var i = at; i < at + width; i++) {
      value = value * 10 + (digits.codeUnitAt(i) - 0x30);
    }
    at += width;
    if (value >= 1 << (8 * bytes)) return null;
    for (var k = bytes - 1; k >= 0; k--) {
      out[o + k] = value & 0xFF;
      value >>= 8;
    }
    o += bytes;
  }
  return out;
}

bool _isDigits(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c < 0x30 || c > 0x39) return false;
  }
  return true;
}

/// Turns a share bundle's JSON into a version 2 dance link.
String encodeDanceLink(String shareBundleJson) {
  final stream = ZLibCodec(
    level: 9,
    dictionary: _dictionary,
  ).encode(utf8.encode(shareBundleJson));
  // The reader puts back its own copy of the header, so the header written
  // must be one it would accept: zlib's method byte, the preset-dictionary
  // flag, and this dictionary. (The compression-level bits are not checked
  // by inflate, and do not matter.)
  if (stream.length < _v2StreamHeader.length + 4 ||
      stream[0] != _v2StreamHeader[0] ||
      stream[1] & 0x20 == 0 ||
      stream[2] != _v2StreamHeader[2] ||
      stream[3] != _v2StreamHeader[3] ||
      stream[4] != _v2StreamHeader[4] ||
      stream[5] != _v2StreamHeader[5]) {
    throw StateError('zlib wrote an unexpected stream header');
  }
  return '$danceLinkPrefix${_digitsOf(stream.sublist(_v2StreamHeader.length))}';
}

/// What to show for one dance.
sealed class DanceCodePlan {
  const DanceCodePlan();
}

/// A code that can be shown.
final class DanceCodeShown extends DanceCodePlan {
  DanceCodeShown({
    required this.link,
    required this.level,
    required this.version,
    required this.moduleCount,
    required this.modules,
  });

  /// The link the code holds.
  final String link;

  final DanceCodeLevel level;

  /// QR version, 1 to 40.
  final int version;

  /// Modules per side: `version * 4 + 17`.
  final int moduleCount;

  /// Row-major, [moduleCount] squared entries; 1 is a dark module.
  final Uint8List modules;

  /// Whether the brand mark may cover the middle of the code. Only at level H.
  bool get withMark => level == DanceCodeLevel.high;

  bool isDark(int row, int column) => modules[row * moduleCount + column] == 1;
}

/// The dance does not fit a code at any level within the version limit.
final class DanceCodeTooLong extends DanceCodePlan {
  const DanceCodeTooLong({required this.linkBytes});

  /// How long the link would have been, in bytes (it is ASCII, so also in
  /// characters).
  final int linkBytes;
}

/// Picks how to show [shareBundleJson] as a code.
///
/// Tries level H, then Q, M and L, and takes the first that fits within
/// [maxVersion]; only H carries the mark ([DanceCodeShown.withMark]). When
/// none fits the result is [DanceCodeTooLong]. So is a bundle whose JSON is
/// longer than [kMaxDanceInflatedBytes]: a very repetitive one can compress
/// into a small link that [decodeDanceLink] would then refuse, and a code is
/// only shown for a dance the receiving side can read back.
DanceCodePlan planDanceCode(
  String shareBundleJson, {
  int maxVersion = kMaxDanceCodeVersion,
}) {
  final link = encodeDanceLink(shareBundleJson);
  if (utf8.encode(shareBundleJson).length > kMaxDanceInflatedBytes) {
    return DanceCodeTooLong(linkBytes: link.length);
  }
  return planDanceLink(link, maxVersion: maxVersion);
}

/// The bits a code of [version] spends on a version 2 link with [digits]
/// digits after [danceLinkPrefix]: the prefix as a byte segment, then the
/// digits as a numeric segment, each with its 4-bit mode and its length field
/// (ISO/IEC 18004).
@visibleForTesting
int danceLinkBits(int version, int digits) {
  final byteLengthBits = version < 10 ? 8 : 16;
  final numericLengthBits = version < 10
      ? 10
      : version < 27
      ? 12
      : 14;
  return 4 +
      byteLengthBits +
      8 * danceLinkPrefix.length +
      4 +
      numericLengthBits +
      10 * (digits ~/ 3) +
      const [0, 4, 7][digits % 3];
}

/// [planDanceCode] for a version 2 link already built. Separate so a test can
/// offer a link of an exact length, which compression makes hard to reach
/// from JSON. Throws [ArgumentError] for anything else.
@visibleForTesting
DanceCodePlan planDanceLink(
  String link, {
  int maxVersion = kMaxDanceCodeVersion,
}) {
  RangeError.checkValueInInterval(maxVersion, 1, 40, 'maxVersion');
  final digits = link.startsWith(danceLinkPrefix)
      ? link.substring(danceLinkPrefix.length)
      : '';
  if (digits.isEmpty || !_isDigits(digits)) {
    throw ArgumentError.value(link, 'link', 'not a version 2 dance link');
  }
  for (final level in DanceCodeLevel.values) {
    for (var version = 1; version <= maxVersion; version++) {
      if (danceLinkBits(version, digits.length) > level.dataBits(version)) {
        continue;
      }
      final QrImage image;
      try {
        image = QrImage(
          QrCode(version, level._qrLevel)
            ..addData(danceLinkPrefix)
            ..addNumeric(digits),
        );
      } on InputTooLongException {
        // diagnostics: silent — the count above and the encoder disagree;
        // a test holds them equal. Try the next version rather than fail.
        continue;
      }
      final n = image.moduleCount;
      final modules = Uint8List(n * n);
      for (var row = 0; row < n; row++) {
        for (var column = 0; column < n; column++) {
          if (image.isDark(row, column)) modules[row * n + column] = 1;
        }
      }
      return DanceCodeShown(
        link: link,
        level: level,
        version: version,
        moduleCount: n,
        modules: modules,
      );
    }
  }
  return DanceCodeTooLong(linkBytes: link.length);
}

/// Why a link was refused.
enum DanceLinkFailure {
  /// Longer than the length limit, which is checked before anything else.
  tooLong,

  /// Not `ccdance://<version>/<payload>`, or a version no build would write.
  notADanceLink,

  /// A dance link of a later format version than this build reads. A version
  /// no later build would write (0, 01, +3, letters) is [notADanceLink].
  unknownVersion,

  /// The payload is not in its version's alphabet: unpadded Base64url for
  /// version 1; for version 2, digits in whole groups, each no larger than its
  /// bytes can hold.
  malformedPayload,

  /// The payload is not a valid compressed stream, or, in version 2, its
  /// checksum does not match what it inflates to.
  inflateFailed,

  /// The payload inflates past the cap.
  tooLarge,

  /// The payload inflates to nothing. Includes a stream cut short: `dart:io`
  /// does not report truncation.
  empty,

  /// The inflated bytes are not UTF-8.
  notUtf8,

  /// The inflated text is not a JSON object. Includes a stream cut short.
  notAJsonObject,
}

class DanceLinkException implements Exception {
  const DanceLinkException(this.failure);

  final DanceLinkFailure failure;

  @override
  String toString() => 'DanceLinkException: $failure';
}

/// Whether every character of [text] is in the Base64url alphabet. A loop,
/// not a regular expression: the VM's regular expression engine overflows its
/// stack on a payload of several million characters.
bool _isBase64Url(String text) {
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    final ok =
        (c >= 0x41 && c <= 0x5A) || // A-Z
        (c >= 0x61 && c <= 0x7A) || // a-z
        (c >= 0x30 && c <= 0x39) || // 0-9
        c == 0x2D || // -
        c == 0x5F; // _
    if (!ok) return false;
  }
  return true;
}

/// Reads the share bundle JSON out of [link]. Throws [DanceLinkException] when
/// the link cannot be read as one.
///
/// What is checked is the shape, and for version 2 a checksum: the link must
/// be a version 1 or 2 dance link whose payload inflates to a JSON object. A
/// link cut short is refused, since no proper prefix of a JSON object is one.
/// A version 2 link changed in a digit is refused when its Adler-32 checksum
/// no longer matches, which a 32-bit checksum catches all but rarely. A
/// version 1 link changed in a character or two often is not: that format
/// carries no checksum (raw DEFLATE has none), and such a change can inflate
/// to a different JSON object, which is returned. A scanned code is also
/// covered by the QR code's own error correction.
///
/// A link longer than [maxLinkLength] is refused before it is looked at. The
/// payload may inflate to at most [maxInflatedBytes]; the stream is read in
/// chunks and abandoned at the cap, so a small link cannot make a large
/// allocation. [onInflated] is told the running total after each chunk, for
/// tests that must show the bound held.
String decodeDanceLink(
  String link, {
  int maxLinkLength = kMaxDanceLinkLength,
  int maxInflatedBytes = kMaxDanceInflatedBytes,
  @visibleForTesting void Function(int inflatedBytes)? onInflated,
}) {
  if (link.length > maxLinkLength) {
    throw const DanceLinkException(DanceLinkFailure.tooLong);
  }
  if (link.length < _danceLinkScheme.length ||
      link.substring(0, _danceLinkScheme.length).toLowerCase() !=
          _danceLinkScheme) {
    throw const DanceLinkException(DanceLinkFailure.notADanceLink);
  }
  final rest = link.substring(_danceLinkScheme.length);
  final slash = rest.indexOf('/');
  if (slash <= 0) {
    throw const DanceLinkException(DanceLinkFailure.notADanceLink);
  }
  final version = rest.substring(0, slash);
  final payload = rest.substring(slash + 1);
  final Uint8List compressed;
  final ZLibDecoder decoder;
  switch (version) {
    case '1':
      compressed = _version1Payload(payload);
      decoder = ZLibDecoder(raw: true);
    case '2':
      compressed = _version2Payload(payload);
      decoder = ZLibDecoder(dictionary: _dictionary);
    default:
      throw DanceLinkException(
        _isLaterVersion(version)
            ? DanceLinkFailure.unknownVersion
            : DanceLinkFailure.notADanceLink,
      );
  }

  final sink = _CappedSink(maxInflatedBytes, onInflated);
  try {
    final conversion = decoder.startChunkedConversion(sink);
    conversion.add(compressed);
    conversion.close();
  } on _InflateCapExceeded {
    // diagnostics: silent — hostile input is refused by returning a typed
    // failure to the caller, which owns what to tell the user.
    throw const DanceLinkException(DanceLinkFailure.tooLarge);
  } on FormatException {
    // diagnostics: silent — see above.
    throw const DanceLinkException(DanceLinkFailure.inflateFailed);
  }
  final inflated = sink.takeBytes();
  if (inflated.isEmpty) {
    throw const DanceLinkException(DanceLinkFailure.empty);
  }
  // `utf8.decode` drops a leading byte-order mark, which would make the result
  // differ from what was encoded. A bundle never starts with one, and JSON
  // may not.
  if (inflated.length >= 3 &&
      inflated[0] == 0xEF &&
      inflated[1] == 0xBB &&
      inflated[2] == 0xBF) {
    throw const DanceLinkException(DanceLinkFailure.notAJsonObject);
  }
  final String text;
  try {
    text = utf8.decode(inflated);
  } on FormatException {
    // diagnostics: silent — see above.
    throw const DanceLinkException(DanceLinkFailure.notUtf8);
  }
  try {
    if (jsonDecode(text) is! Map) {
      throw const DanceLinkException(DanceLinkFailure.notAJsonObject);
    }
  } on FormatException {
    // diagnostics: silent — see above.
    throw const DanceLinkException(DanceLinkFailure.notAJsonObject);
  }
  return text;
}

/// A version 1 payload's raw DEFLATE bytes.
Uint8List _version1Payload(String payload) {
  if (payload.isEmpty) {
    throw const DanceLinkException(DanceLinkFailure.empty);
  }
  if (!_isBase64Url(payload) || payload.length % 4 == 1) {
    throw const DanceLinkException(DanceLinkFailure.malformedPayload);
  }
  try {
    return base64Url.decode(base64Url.normalize(payload));
  } on FormatException {
    // diagnostics: silent — hostile input is refused by returning a typed
    // failure to the caller, which owns what to tell the user.
    throw const DanceLinkException(DanceLinkFailure.malformedPayload);
  }
}

/// A version 2 payload as the whole zlib stream: the header the link leaves
/// out, then its bytes.
Uint8List _version2Payload(String payload) {
  if (payload.isEmpty) {
    throw const DanceLinkException(DanceLinkFailure.empty);
  }
  if (!_isDigits(payload)) {
    throw const DanceLinkException(DanceLinkFailure.malformedPayload);
  }
  final bytes = _bytesOfDigits(payload);
  if (bytes == null) {
    throw const DanceLinkException(DanceLinkFailure.malformedPayload);
  }
  return Uint8List.fromList([..._v2StreamHeader, ...bytes]);
}

/// Whether [version] is a whole number later than [danceLinkVersion], written
/// as a later build would write it: ASCII digits, no sign, no leading zero.
/// Anything else is damage, not a link from a newer app.
bool _isLaterVersion(String version) {
  if (version.isEmpty || version.codeUnitAt(0) == 0x30) return false;
  for (var i = 0; i < version.length; i++) {
    final c = version.codeUnitAt(i);
    if (c < 0x30 || c > 0x39) return false;
  }
  // Longer than the current version's digits, or as long and larger.
  const current = '$danceLinkVersion';
  return version.length > current.length ||
      (version.length == current.length && version.compareTo(current) > 0);
}

class _InflateCapExceeded implements Exception {
  const _InflateCapExceeded();
}

class _CappedSink implements Sink<List<int>> {
  _CappedSink(this._cap, this._onInflated);

  final int _cap;
  final void Function(int)? _onInflated;
  final BytesBuilder _bytes = BytesBuilder();
  int _total = 0;

  @override
  void add(List<int> chunk) {
    _total += chunk.length;
    _onInflated?.call(_total);
    if (_total > _cap) throw const _InflateCapExceeded();
    _bytes.add(chunk);
  }

  @override
  void close() {}

  Uint8List takeBytes() => _bytes.takeBytes();
}
