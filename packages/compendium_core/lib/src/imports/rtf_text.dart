/// A small RTF-to-plain-text reader for the Dance Organiser import (#2806),
/// whose `Instructions` column holds each dance as Rich Text Format.
///
/// It reads what that text needs and nothing more: groups and control words;
/// the `\fonttbl`, `\colortbl` and `\*` destinations (and the other
/// destinations that hold no body text) skipped whole; `\par` and `\line` as
/// line breaks and `\tab` as a tab; `\'hh` escapes in code page 1252; `\uN`
/// with its fallback; and `\~` as a non-breaking space. Formatting (bold,
/// fonts, sizes) is dropped.
///
/// The text comes from a file the caller picked, so it is untrusted input and
/// is bounded like every other importer's: [RtfTextLimits.maxDepth] groups
/// deep and [RtfTextLimits.maxOutputLength] characters out. Reading never
/// throws; where a bound stops it, or the text ends inside a group, the
/// result says so ([RtfText.complete]) and holds what was read up to there.
library;

import 'package:meta/meta.dart';

/// Bounds on one [rtfToPlainText] read.
@immutable
class RtfTextLimits {
  const RtfTextLimits({
    this.maxDepth = defaultMaxDepth,
    this.maxOutputLength = defaultMaxOutputLength,
  });

  /// Deepest group nesting read. A real dance's instructions nest a handful
  /// of groups (the document, the font table, a font); a hundred is far past
  /// any of them.
  static const int defaultMaxDepth = 100;

  /// Most characters of text produced. A dance's instructions run to a few
  /// thousand; this leaves room for a long one and stops a hostile file from
  /// building an unbounded string.
  static const int defaultMaxOutputLength = 100000;

  final int maxDepth;
  final int maxOutputLength;
}

/// The result of [rtfToPlainText].
@immutable
class RtfText {
  const RtfText(this.text, {required this.complete});

  /// The text read, with `\n` between lines and `\t` for a tab.
  final String text;

  /// False when the read stopped early: the input ended inside a group, a
  /// group was nested past [RtfTextLimits.maxDepth], the text reached
  /// [RtfTextLimits.maxOutputLength], or a `\binN` claimed more bytes than
  /// remained.
  final bool complete;

  @override
  String toString() =>
      'RtfText(${complete ? 'complete' : 'incomplete'}, '
      '${text.length} chars)';
}

/// Whether [text] looks like RTF: it opens, after any whitespace, with
/// `{\rtf`.
bool looksLikeRtf(String text) => text.trimLeft().startsWith(r'{\rtf');

/// Reads the plain text out of the RTF document [rtf] (see the library doc).
RtfText rtfToPlainText(
  String rtf, {
  RtfTextLimits limits = const RtfTextLimits(),
}) => _RtfReader(rtf, limits).read();

/// Destinations whose content is not body text, skipped with their group.
const Set<String> _skippedDestinations = {
  'fonttbl',
  'colortbl',
  'stylesheet',
  'info',
  'pict',
  'object',
  'header',
  'headerl',
  'headerr',
  'headerf',
  'footer',
  'footerl',
  'footerr',
  'footerf',
  'footnote',
  'listtable',
  'listoverridetable',
  'revtbl',
  'rsidtbl',
  'generator',
  'xmlnstbl',
  'themedata',
  'colorschememapping',
  'latentstyles',
  'datastore',
  'filetbl',
};

/// Control words that stand for one character of text.
const Map<String, String> _symbolWords = {
  'par': '\n',
  'line': '\n',
  'sect': '\n',
  'page': '\n',
  'row': '\n',
  'tab': '\t',
  'cell': '\t',
  'emdash': '\u2014',
  'endash': '\u2013',
  'emspace': '\u2003',
  'enspace': '\u2002',
  'bullet': '\u2022',
  'lquote': '\u2018',
  'rquote': '\u2019',
  'ldblquote': '\u201C',
  'rdblquote': '\u201D',
};

/// Code page 1252's characters for bytes 0x80–0x9F, where it differs from
/// Latin-1; a byte with no character there maps to itself.
const Map<int, int> _cp1252High = {
  0x80: 0x20AC,
  0x82: 0x201A,
  0x83: 0x0192,
  0x84: 0x201E,
  0x85: 0x2026,
  0x86: 0x2020,
  0x87: 0x2021,
  0x88: 0x02C6,
  0x89: 0x2030,
  0x8A: 0x0160,
  0x8B: 0x2039,
  0x8C: 0x0152,
  0x8E: 0x017D,
  0x91: 0x2018,
  0x92: 0x2019,
  0x93: 0x201C,
  0x94: 0x201D,
  0x95: 0x2022,
  0x96: 0x2013,
  0x97: 0x2014,
  0x98: 0x02DC,
  0x99: 0x2122,
  0x9A: 0x0161,
  0x9B: 0x203A,
  0x9C: 0x0153,
  0x9E: 0x017E,
  0x9F: 0x0178,
};

/// The character code page 1252 gives [byte].
int cp1252CodeUnit(int byte) => _cp1252High[byte] ?? byte;

/// Two hex digits, as a `\'hh` escape holds.
final RegExp _hexByte = RegExp(r'^[0-9A-Fa-f]{2}$');

/// Most digits a control word's parameter is read from. The RTF spec allows
/// a signed 16-bit value; anything longer is not a parameter a real file
/// writes, and is read no further so it cannot overflow.
const int _maxParamDigits = 10;

class _Group {
  _Group({required this.skip, required this.ucSkip});

  /// Whether this group's text is dropped (a skipped destination, or inside
  /// one).
  bool skip;

  /// How many fallback characters follow a `\uN` (`\ucN`, default 1).
  int ucSkip;
}

class _RtfReader {
  _RtfReader(this.src, this.limits);

  final String src;
  final RtfTextLimits limits;
  final StringBuffer out = StringBuffer();
  int pos = 0;
  bool complete = true;

  /// Fallback characters still to drop after a `\uN`.
  int pendingSkip = 0;

  RtfText read() {
    final stack = <_Group>[_Group(skip: false, ucSkip: 1)];
    var opened = false;
    while (pos < src.length) {
      if (out.length >= limits.maxOutputLength) {
        complete = false;
        break;
      }
      final c = src.codeUnitAt(pos);
      if (c == 0x7B /* { */ ) {
        pos++;
        if (stack.length > limits.maxDepth) {
          complete = false;
          break;
        }
        final top = stack.last;
        stack.add(_Group(skip: top.skip, ucSkip: top.ucSkip));
        opened = true;
        pendingSkip = 0;
        // A `{\*\word …}` group is an optional destination a reader that does
        // not know it must skip.
        if (src.startsWith(r'\*', pos)) {
          stack.last.skip = true;
          pos += 2;
        }
        continue;
      }
      if (c == 0x7D /* } */ ) {
        pos++;
        pendingSkip = 0;
        if (stack.length > 1) stack.removeLast();
        // The document group closed: anything after it is not RTF.
        if (opened && stack.length == 1) break;
        continue;
      }
      if (c == 0x5C /* \ */ ) {
        _controlWord(stack);
        if (!complete) break;
        continue;
      }
      pos++;
      // Line breaks in the source are not text in RTF.
      if (c == 0x0D || c == 0x0A) continue;
      _emit(stack.last, String.fromCharCode(c));
    }
    if (stack.length > 1 && complete && pos >= src.length) complete = false;
    var text = out.toString();
    if (text.length > limits.maxOutputLength) {
      text = text.substring(0, limits.maxOutputLength);
      complete = false;
    }
    return RtfText(text, complete: complete);
  }

  /// Writes [text] unless the group is skipped or a `\uN` fallback is being
  /// dropped. Each call is one fallback character.
  void _emit(_Group group, String text) {
    if (pendingSkip > 0) {
      pendingSkip--;
      return;
    }
    if (group.skip) return;
    out.write(text);
  }

  void _controlWord(List<_Group> stack) {
    final group = stack.last;
    pos++; // the backslash
    if (pos >= src.length) return;
    final c = src.codeUnitAt(pos);
    // A control symbol: a backslash and one non-letter.
    if (!_isLetter(c)) {
      pos++;
      switch (c) {
        case 0x27: // \'hh
          final hex = pos + 2 <= src.length ? src.substring(pos, pos + 2) : '';
          // Exactly two hex digits: `int.tryParse` alone would take a sign
          // (`\'-1`) and give a negative byte.
          if (!_hexByte.hasMatch(hex)) return;
          final byte = int.parse(hex, radix: 16);
          pos += 2;
          _emit(group, String.fromCharCode(cp1252CodeUnit(byte)));
        case 0x7E: // \~
          _emit(group, '\u00A0');
        case 0x5F: // \_ non-breaking hyphen
          _emit(group, '\u2011');
        case 0x5C || 0x7B || 0x7D: // \\ \{ \}
          _emit(group, String.fromCharCode(c));
        case 0x0A || 0x0D: // a backslash before a line break is \par
          _emit(group, '\n');
        default:
          // `\-` (optional hyphen), `\|`, `\:` and the like: no text.
          break;
      }
      return;
    }
    final start = pos;
    while (pos < src.length && _isLetter(src.codeUnitAt(pos))) {
      pos++;
    }
    final word = src.substring(start, pos);
    int? param;
    final numStart = pos;
    if (pos < src.length && src.codeUnitAt(pos) == 0x2D /* - */ ) pos++;
    final digitsStart = pos;
    while (pos < src.length &&
        _isDigit(src.codeUnitAt(pos)) &&
        pos - digitsStart < _maxParamDigits) {
      pos++;
    }
    if (pos > digitsStart) {
      param = int.parse(src.substring(numStart, pos));
      // Digits past the cap are not part of any real parameter; step over
      // them so they are not read as text.
      while (pos < src.length && _isDigit(src.codeUnitAt(pos))) {
        pos++;
      }
    } else {
      pos = numStart;
    }
    // One space after a control word belongs to it.
    if (pos < src.length && src.codeUnitAt(pos) == 0x20) pos++;

    if (word == 'bin') {
      // Binary data follows: skip exactly that many bytes, which may include
      // braces. A count past the end of the text stops the read.
      final n = param ?? 0;
      if (n < 0 || n > src.length - pos) {
        pos = src.length;
        complete = false;
        return;
      }
      pos += n;
      return;
    }
    if (_skippedDestinations.contains(word)) {
      group.skip = true;
      return;
    }
    if (word == 'uc') {
      group.ucSkip = (param ?? 1).clamp(0, 10);
      return;
    }
    if (word == 'u') {
      if (param == null) return;
      var code = param;
      if (code < 0) code += 65536;
      if (code < 0 || code > 0xFFFF) code = 0xFFFD;
      // A lone surrogate is not text; write the replacement character.
      final ch = (code >= 0xD800 && code <= 0xDFFF) ? 0xFFFD : code;
      final skip = group.ucSkip;
      pendingSkip = 0;
      _emit(group, String.fromCharCode(ch));
      pendingSkip = skip;
      return;
    }
    final symbol = _symbolWords[word];
    if (symbol != null) _emit(group, symbol);
  }

  static bool _isLetter(int c) =>
      (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);
  static bool _isDigit(int c) => c >= 0x30 && c <= 0x39;
}
