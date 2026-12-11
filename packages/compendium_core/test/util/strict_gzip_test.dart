import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_core/strict_gzip.dart';
import 'package:test/test.dart';

/// Guards [strictGzipDecoder], which reads the gzip bodies Device Sync sends
/// and receives without `dart:io`'s gzip decoder: that decoder, before Dart
/// 3.15, mishandles a body of several gzip members (dart-lang/sdk#64218).
void main() {
  // Text that compresses as a batch of records does.
  final records = utf8.encode(
    [for (var i = 0; i < 4000; i++) '{"id":"r$i","n":${i * 7 % 13}}'].join(),
  );

  /// Decodes [body] fed to the decoder in pieces of [piece] bytes.
  Future<List<int>> decodeInPieces(List<int> body, int piece) async {
    final chunks = [
      for (var i = 0; i < body.length; i += piece)
        body.sublist(i, i + piece < body.length ? i + piece : body.length),
    ];
    final out = BytesBuilder();
    await for (final chunk in strictGzipDecoder.bind(
      Stream.fromIterable(chunks),
    )) {
      out.add(chunk);
    }
    return out.takeBytes();
  }

  /// One gzip member around [deflate], with [flags] and the header fields
  /// they name, and a trailer for [data].
  List<int> member(
    List<int> data, {
    int flags = 0,
    List<int> fields = const [],
    List<int>? deflate,
  }) => [
    0x1f, 0x8b, 8, flags, 0, 0, 0, 0, 0, 3, //
    ...fields,
    ...deflate ?? ZLibEncoder(raw: true).convert(data),
    ...(ByteData(8)
          ..setUint32(0, _crc32(data), Endian.little)
          ..setUint32(4, data.length, Endian.little))
        .buffer
        .asUint8List(),
  ];

  Matcher fails(String message) => throwsA(
    isA<FormatException>().having((e) => e.message, 'message', message),
  );

  group('reads one gzip member', () {
    for (final piece in [1, 7, 8, 9, 4096, 1 << 20]) {
      test('as dart:io writes it, in pieces of $piece bytes', () async {
        expect(await decodeInPieces(gzip.encode(records), piece), records);
      });
    }

    test('of nothing', () {
      expect(strictGzipDecoder.convert(gzip.encode(const [])), isEmpty);
    });

    test('as the server streams it', () async {
      final encoded = await gzip.encoder
          .bind(
            Stream.fromIterable([
              for (var i = 0; i < records.length; i += 1000)
                records.sublist(
                  i,
                  i + 1000 < records.length ? i + 1000 : records.length,
                ),
            ]),
          )
          .fold<List<int>>([], (all, chunk) => all..addAll(chunk));
      expect(await decodeInPieces(encoded, 4096), records);
    });

    for (final piece in [1, 1 << 20]) {
      test(
        'with every optional header field, in pieces of $piece bytes',
        () async {
          final body = member(
            records,
            flags: 0x02 | 0x04 | 0x08 | 0x10,
            fields: [
              3, 0, 1, 2, 3, // extra field: length 3, then its bytes
              ...ascii.encode('records.json'), 0, // file name
              ...ascii.encode('a comment'), 0, // comment
              0, 0, // header CRC
            ],
          );
          expect(await decodeInPieces(body, piece), records);
        },
      );
    }

    test('with an empty extra field', () {
      final body = member(records, flags: 0x04, fields: [0, 0]);
      expect(strictGzipDecoder.convert(body), records);
    });
  });

  test('reads an empty body, with no member, as nothing', () async {
    expect(strictGzipDecoder.convert(const []), isEmpty);
    final chunks = await strictGzipDecoder
        .bind(Stream.fromIterable([<int>[], <int>[]]))
        .toList();
    expect(chunks.expand((chunk) => chunk), isEmpty);
  });

  test('has yielded, when its input fails part-way, all that the bytes before '
      'the failure inflate to', () async {
    final body = gzip.encode(records.sublist(0, 2000));
    // Cut anywhere after the 10-byte header, up to and including the whole
    // member: a connection that drops before the body ends.
    for (var cut = 10; cut <= body.length; cut++) {
      final input = StreamController<List<int>>();
      final yielded = BytesBuilder();
      final failure = Completer<Object>();
      strictGzipDecoder
          .bind(input.stream)
          .listen(
            yielded.add,
            onError: (Object e) => failure.complete(e),
            cancelOnError: true,
          );
      input
        ..add(body.sublist(0, cut))
        ..addError(const SocketException('connection dropped'));
      expect(await failure.future, isA<SocketException>());

      final inflated = BytesBuilder();
      ZLibDecoder(
        raw: true,
      ).startChunkedConversion(_Collect(inflated)).add(body.sublist(10, cut));
      expect(
        yielded.takeBytes(),
        inflated.takeBytes(),
        reason: 'cut at $cut of ${body.length}',
      );
    }
  });

  group('refuses', () {
    final body = gzip.encode(records);

    test('a body that is not gzip', () {
      expect(
        () => strictGzipDecoder.convert(utf8.encode('{"plain":true}')),
        fails('not a gzip member'),
      );
    });

    test('a member of another compression method', () {
      expect(
        () => strictGzipDecoder.convert([...body]..[2] = 7),
        fails('gzip member is not deflate data'),
      );
    });

    test('a member with a reserved flag', () {
      expect(
        () => strictGzipDecoder.convert([...body]..[3] = 0x20),
        fails('gzip member sets a reserved flag'),
      );
    });

    test('a body cut anywhere', () async {
      // A cut at 0 leaves an empty body, which decodes as nothing (above).
      for (final cut in [1, 5, 10, 11, body.length ~/ 2, body.length - 1]) {
        expect(
          () => decodeInPieces(body.sublist(0, cut), 4096),
          throwsA(isA<FormatException>()),
          reason: 'cut at $cut of ${body.length}',
        );
      }
    });

    test('a trailer whose CRC-32 or length does not match', () {
      for (final at in [body.length - 8, body.length - 1]) {
        final changed = [...body]..[at] ^= 1;
        expect(
          () => strictGzipDecoder.convert(changed),
          fails('gzip trailer does not match its data'),
          reason: 'byte $at changed',
        );
      }
    });

    test('a second member after the first', () {
      expect(
        () => strictGzipDecoder.convert([
          ...body,
          ...gzip.encode(utf8.encode('more')),
        ]),
        fails('gzip trailer does not match its data'),
      );
    });

    test('bytes after the member', () {
      expect(
        () => strictGzipDecoder.convert([...body, 1, 2, 3]),
        fails('gzip trailer does not match its data'),
      );
    });

    test('a body once, and reads nothing more of it', () async {
      for (final (where, refused) in [
        ('its first byte', [0]),
        ('its deflate data', member(records, deflate: List.filled(64, 0xff))),
      ]) {
        final data = <List<int>>[];
        final errors = <Object>[];
        final done = Completer<void>();
        final input = StreamController<List<int>>();
        strictGzipDecoder
            .bind(input.stream)
            .listen(data.add, onError: errors.add, onDone: done.complete);
        // Then a whole member, which a decoder that read on would decode, or
        // check against a trailer and refuse again.
        input
          ..add(refused)
          ..add(body);
        await input.close();
        await done.future;
        expect(errors, [isA<FormatException>()], reason: 'refused at $where');
        expect(data, isEmpty, reason: 'refused at $where');
      }
    });

    test('deflate data that is not deflate', () {
      expect(
        () => strictGzipDecoder.convert(
          member(records, deflate: List.filled(64, 0xff)),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  // What the decoder's doc says it does not check, pinned so that the doc
  // stays true.
  group('does not check', () {
    test('that the deflate data ends where the trailer begins', () {
      // An empty member, its one deflate block fixed-Huffman and empty, cut by
      // its last byte: the deflate data's own last byte, a zero, and the 7
      // zeros left of the trailer still read as an empty member's trailer.
      final empty = member(const [], deflate: [3, 0]);
      expect(
        strictGzipDecoder.convert(empty.sublist(0, empty.length - 1)),
        isEmpty,
      );
    });

    test('what lies between the member and 8 bytes that match it', () {
      // The body ends with the first member's own trailer, so the member of
      // data between is ignored.
      final first = gzip.encode(utf8.encode('first'));
      expect(
        strictGzipDecoder.convert([
          ...first,
          ...gzip.encode(records),
          ...first.sublist(first.length - 8),
        ]),
        utf8.encode('first'),
      );
      // The same, when that trailer is an empty member's own.
      final empty = gzip.encode(const []);
      expect(
        strictGzipDecoder.convert([
          ...empty,
          ...gzip.encode(records),
          ...empty,
        ]),
        isEmpty,
      );
    });

    test('the header CRC', () {
      final body = member(records, flags: 0x02, fields: [0xde, 0xad]);
      expect(strictGzipDecoder.convert(body), records);
    });
  });

  // Bodies that `dart:io`'s gzip decoder, before Dart 3.15, mishandles.
  group('a run of empty gzip members', () {
    final emptyStored = member(const [], deflate: [1, 0, 0, 0xff, 0xff]);
    final emptyFixed = member(const [], deflate: [3, 0]);
    Uint8List run(List<int> unit, int bytes) {
      final out = BytesBuilder();
      while (out.length < bytes) {
        out.add(unit);
      }
      return out.takeBytes();
    }

    for (final (name, unit) in [
      ('stored', emptyStored),
      ('fixed-Huffman', emptyFixed),
    ]) {
      test('of $name blocks decodes as the first member alone', () async {
        // Each member's trailer matches the first member's contents, nothing,
        // so the body reads as that member would alone.
        for (final piece in [1, 4096, 1 << 22]) {
          expect(await decodeInPieces(run(unit, 1500 << 10), piece), isEmpty);
        }
      });

      test('of $name blocks after a real member is refused', () async {
        final body = [...gzip.encode(records), ...run(unit, 1500 << 10)];
        for (final piece in [4096, 1 << 22]) {
          await expectLater(
            decodeInPieces(body, piece),
            throwsA(isA<FormatException>()),
          );
        }
      });
    }
  });
}

/// Keeps what an inflater yields.
final class _Collect implements Sink<List<int>> {
  _Collect(this._out);

  final BytesBuilder _out;

  @override
  void add(List<int> chunk) => _out.add(chunk);

  @override
  void close() {}
}

int _crc32(List<int> data) {
  var crc = 0xffffffff;
  for (final byte in data) {
    crc ^= byte;
    for (var k = 0; k < 8; k++) {
      crc = crc & 1 != 0 ? 0xedb88320 ^ (crc >>> 1) : crc >>> 1;
    }
  }
  return crc ^ 0xffffffff;
}
