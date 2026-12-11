import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Decodes a body sent with `Content-Encoding: gzip` that holds one gzip
/// member, as Device Sync's own clients and server write it, without handing
/// gzip's framing to `dart:io`.
///
/// `dart:io`'s gzip decoder ([gzip], `ZLibDecoder(gzip: true)`) mishandles a
/// member that ends without output while more input follows it: before Dart
/// 3.15 it can throw or lose data (dart-lang/sdk#64218). This decoder reads the
/// member's header and trailer itself and inflates only its deflate data, with
/// `dart:io`'s raw decoder, which never steps from one member to the next.
///
/// The trailer is the body's last 8 bytes: the CRC-32 and the length, modulo
/// 2^32, of what the member holds. Both must match what was inflated. So a
/// body with anything after its member (a second member, say) fails, unless
/// the body's last 8 bytes match the first member's contents: then whatever
/// lies between that member's deflate data and those 8 bytes is ignored, data
/// included, and the body decodes as the first member alone. An empty member,
/// then a member of data, then an empty member, reads as empty. And a body
/// cut short fails, unless what is left still ends in 8 bytes that match
/// (below). A header field this decoder skips (`FEXTRA`, `FNAME`, `FCOMMENT`,
/// `FHCRC`) is skipped unchecked.
///
/// It does not check that the deflate data ends where the trailer begins,
/// only that the body's last 8 bytes match what the whole body inflated to.
/// So a body whose deflate data runs on into those 8 bytes can pass: an empty
/// member of one empty fixed-Huffman block, as zlib writes it at any level but
/// 0, cut by its last byte, reads as empty, since its last 8 bytes are still
/// zeros, an empty member's trailer. And what it yields is unchecked until it
/// closes: a caller that acts on bytes as they arrive must be ready for the
/// trailer to refuse them afterwards.
///
/// It yields what each chunk inflates to as the chunk arrives, holding none of
/// it back for the trailer, so a stream that fails part-way has already
/// yielded everything the bytes before the failure hold. Once it has refused a
/// body, it reads nothing more of it.
///
/// An empty body, with no member at all, decodes as nothing: HTTP can label a
/// response with no content, a `304` say, as gzip. Anything else that is not
/// one gzip member of deflate data fails with a [FormatException]. It bounds
/// nothing: a caller caps the bytes it reads and the bytes this yields, as it
/// would for [gzip].
const strictGzipDecoder = StrictGzipDecoder._();

/// The type of [strictGzipDecoder].
final class StrictGzipDecoder extends Converter<List<int>, List<int>> {
  const StrictGzipDecoder._();

  @override
  List<int> convert(List<int> input) {
    late List<int> output;
    startChunkedConversion(
        ByteConversionSink.withCallback((bytes) => output = bytes),
      )
      ..add(input)
      ..close();
    return output;
  }

  @override
  ByteConversionSink startChunkedConversion(Sink<List<int>> sink) =>
      _StrictGzipSink(sink);
}

const _trailerBytes = 8;
const _flagHeaderCrc = 0x02;
const _flagExtra = 0x04;
const _flagName = 0x08;
const _flagComment = 0x10;
const _flagsReserved = 0xe0;

enum _Part { fixed, extraLength, extra, name, comment, headerCrc, deflate }

final class _StrictGzipSink with ByteConversionSink {
  _StrictGzipSink(this._sink);

  final Sink<List<int>> _sink;
  late final _Checked _checked = _Checked(_sink);
  late final ByteConversionSink _inflater = ZLibDecoder(
    raw: true,
  ).startChunkedConversion(_checked);

  var _part = _Part.fixed;
  // Bytes still to skip in the current part, or read so far of the fixed
  // header or the extra field's length.
  var _count = 0;
  var _flags = 0;
  var _extraLength = 0;
  // A copy of the last bytes after the header: when the body ends, the final
  // 8 are its trailer.
  final _tail = Uint8List(_trailerBytes);
  var _tailLength = 0;
  var _closed = false;
  // Set once this has thrown, so that it reads nothing more of the body.
  var _failed = false;

  @override
  void add(List<int> chunk) {
    if (_closed) throw StateError('add after close');
    if (_failed) return;
    try {
      var i = 0;
      while (i < chunk.length && _part != _Part.deflate) {
        i = _header(chunk, i);
      }
      if (i < chunk.length) _deflate(chunk, i);
    } catch (_) {
      _failed = true;
      rethrow;
    }
  }

  /// Reads header bytes from [chunk] at [i]; returns where it stopped.
  int _header(List<int> chunk, int i) {
    switch (_part) {
      case _Part.fixed:
        final byte = chunk[i];
        switch (_count) {
          case 0 when byte != 0x1f:
          case 1 when byte != 0x8b:
            throw const FormatException('not a gzip member');
          case 2 when byte != 8:
            throw const FormatException('gzip member is not deflate data');
          case 3 when byte & _flagsReserved != 0:
            throw const FormatException('gzip member sets a reserved flag');
          case 3:
            _flags = byte;
        }
        if (++_count == 10) _finishPart();
        return i + 1;
      case _Part.extraLength:
        _extraLength |= chunk[i] << (8 * _count);
        if (++_count == 2) _finishPart();
        return i + 1;
      case _Part.extra:
      case _Part.headerCrc:
        final available = chunk.length - i;
        final skip = _count < available ? _count : available;
        _count -= skip;
        if (_count == 0) _finishPart();
        return i + skip;
      case _Part.name:
      case _Part.comment:
        final end = chunk.indexOf(0, i);
        if (end < 0) return chunk.length;
        _finishPart();
        return end + 1;
      case _Part.deflate:
        return i;
    }
  }

  /// Moves on to the next part the header's flags say is there.
  void _finishPart() {
    var part = _Part.values[_part.index + 1];
    while (!_present(part)) {
      part = _Part.values[part.index + 1];
    }
    _part = part;
    _count = switch (part) {
      _Part.extra => _extraLength,
      _Part.headerCrc => 2,
      _ => 0,
    };
  }

  bool _present(_Part part) => switch (part) {
    _Part.fixed || _Part.deflate => true,
    _Part.extraLength => _flags & _flagExtra != 0,
    _Part.extra => _extraLength > 0,
    _Part.name => _flags & _flagName != 0,
    _Part.comment => _flags & _flagComment != 0,
    _Part.headerCrc => _flags & _flagHeaderCrc != 0,
  };

  void _deflate(List<int> chunk, int start) {
    // The trailer goes to the inflater too, as part of whichever chunk brings
    // it: the raw decoder ignores what follows the end of its deflate data, so
    // a member inflates to the same bytes, and nothing that has arrived waits
    // on bytes that may never come.
    _inflater.addSlice(chunk, start, chunk.length, false);
    final length = chunk.length - start;
    if (length >= _trailerBytes) {
      _tail.setRange(0, _trailerBytes, chunk, chunk.length - _trailerBytes);
      _tailLength = _trailerBytes;
      return;
    }
    final overflow = _tailLength + length - _trailerBytes;
    if (overflow > 0) {
      _tail.setRange(0, _tailLength - overflow, _tail, overflow);
      _tailLength -= overflow;
    }
    _tail.setRange(_tailLength, _tailLength + length, chunk, start);
    _tailLength += length;
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    if (_failed || (_part == _Part.fixed && _count == 0)) {
      // Refused already, or no bytes at all: no member to read.
      _sink.close();
      return;
    }
    // Nothing is copied until the header is complete, so this also refuses a
    // body cut inside its header.
    if (_tailLength < _trailerBytes) {
      throw const FormatException('gzip member ends before its trailer');
    }
    _inflater.close();
    final trailer = ByteData.sublistView(_tail);
    if (trailer.getUint32(0, Endian.little) != _checked.crc ||
        trailer.getUint32(4, Endian.little) != _checked.length & 0xffffffff) {
      throw const FormatException('gzip trailer does not match its data');
    }
    _sink.close();
  }
}

/// Passes inflated bytes on, keeping their CRC-32 and length. Its own `close`
/// does nothing: the trailer is checked first.
final class _Checked implements Sink<List<int>> {
  _Checked(this._sink);

  final Sink<List<int>> _sink;
  var _crc = 0xffffffff;
  var length = 0;

  int get crc => _crc ^ 0xffffffff;

  @override
  void add(List<int> chunk) {
    var crc = _crc;
    // Indexed, on a typed list where it is one (as the inflater's output is):
    // faster, compiled ahead of time, than iterating a `List<int>`.
    final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
    for (var i = 0; i < bytes.length; i++) {
      crc = _crcTable[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
    }
    _crc = crc;
    length += chunk.length;
    _sink.add(chunk);
  }

  @override
  void close() {}
}

final _crcTable = Uint32List.fromList([
  for (var n = 0; n < 256; n++)
    () {
      var c = n;
      for (var k = 0; k < 8; k++) {
        c = c & 1 != 0 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      }
      return c;
    }(),
]);
