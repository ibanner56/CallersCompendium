import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:compendium_app/src/export/dance_code.dart';
import 'package:compendium_app/src/export/dance_link_dictionary.dart';
import 'package:compendium_app/src/export/dance_share_bundle.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';

final _now = DateTime.utc(2026, 11, 22);

/// The six-figure seed dance, through the real share-bundle builder, with
/// [figures] in place of its own when given.
String _bundle({String? title, String? walkthrough, List<Figure>? figures}) {
  final read = decodeArchive(
    File('assets/seed/baby_rose.json').readAsStringSync(),
  );
  if (read.errors.isNotEmpty) throw StateError('seed: ${read.errors}');
  var dance = read.archive.dances.single;
  dance = dance.copyWith(
    title: title ?? dance.title,
    walkthrough: walkthrough ?? dance.walkthrough,
  );
  if (figures != null) dance = dance.copyWith(figures: figures);
  final people = {for (final c in read.archive.choreographers) c.id: c};
  return buildDanceShareBundle(
    dance,
    choreographerFor: (id) => people[id],
    tagFor: (_) => null,
    publishedSourceFor: (_) => null,
    customFieldFor: (_) => null,
    now: _now,
  );
}

/// Deterministic prose-like text that compresses about as English does.
String _prose(int length) {
  const words = [
    'balance',
    'circle',
    'left',
    'swing',
    'allemande',
    'partner',
    'neighbor',
    'gents',
    'ladies',
    'robins',
    'larks',
    'promenade',
    'star',
    'right',
    'forward',
    'back',
    'petronella',
    'hey',
    'chain',
    'down',
    'the',
    'hall',
    'ones',
    'twos',
    'across',
    'set',
    'slide',
    'pass',
    'through',
    'on',
    'to',
  ];
  final out = StringBuffer();
  var state = 12345;
  while (out.length < length) {
    state = (state * 1103515245 + 12345) & 0x7fffffff;
    out
      ..write(words[(state >> 8) % words.length])
      ..write(' ');
  }
  return out.toString().substring(0, length);
}

/// A version 2 link with [digits] pseudo-random digits after the prefix. Not
/// decodable; the planner only measures it.
String _linkOfDigits(int digits) {
  var state = 24680;
  final body = String.fromCharCodes([
    for (var i = 0; i < digits; i++)
      0x30 +
          (() {
            state = (state * 1103515245 + 12345) & 0x7fffffff;
            return (state >> 8) % 10;
          })(),
  ]);
  return '$danceLinkPrefix$body';
}

/// The version 1 prefix: 0.11 wrote these links, and they must still read.
const _v1 = 'ccdance://1/';

Uint8List _deflate(List<int> bytes) =>
    Uint8List.fromList(ZLibCodec(raw: true, level: 9).encode(bytes));

/// A version 1 link to raw DEFLATE bytes, as 0.11 wrote it.
String _linkFor(List<int> deflated) =>
    '$_v1${base64Url.encode(deflated).replaceAll('=', '')}';

/// A version 1 link to [json], exactly as 0.11's encoder wrote it.
String _v1LinkOf(String json) => _linkFor(_deflate(utf8.encode(json)));

/// [bytes] as version 2 digits: a second implementation of the format, so the
/// codec's own cannot agree with itself.
String _digitsOfBytes(List<int> bytes) {
  const tail = [0, 3, 5, 8, 10, 13, 15];
  final out = StringBuffer();
  for (var i = 0; i < bytes.length; i += 7) {
    final group = bytes.sublist(i, i + 7 > bytes.length ? bytes.length : i + 7);
    var value = BigInt.zero;
    for (final b in group) {
      value = (value << 8) + BigInt.from(b);
    }
    final width = group.length == 7 ? 17 : tail[group.length];
    out.write(value.toString().padLeft(width, '0'));
  }
  return out.toString();
}

const _qrLevel = {
  DanceCodeLevel.high: QrErrorCorrectLevel.H,
  DanceCodeLevel.quartile: QrErrorCorrectLevel.Q,
  DanceCodeLevel.medium: QrErrorCorrectLevel.M,
  DanceCodeLevel.low: QrErrorCorrectLevel.L,
};

/// The digits after the prefix of a version 2 link.
String _digitsOf(String link) {
  expect(link, startsWith(danceLinkPrefix));
  return link.substring(danceLinkPrefix.length);
}

DanceLinkFailure _failureOf(String link, {int? cap, int? maxLinkLength}) {
  try {
    decodeDanceLink(
      link,
      maxInflatedBytes: cap ?? kMaxDanceInflatedBytes,
      maxLinkLength: maxLinkLength ?? kMaxDanceLinkLength,
    );
  } on DanceLinkException catch (e) {
    return e.failure;
  }
  fail('expected $link to be refused');
}

void main() {
  group('encode and decode', () {
    test('a dance link decodes to exactly the bundle JSON', () {
      final json = _bundle();
      final link = encodeDanceLink(json);
      expect(decodeDanceLink(link), json);
      // No state is kept between calls.
      expect(decodeDanceLink(encodeDanceLink(json)), json);
    });

    test('a mirror figure and its center read back (taxonomy v41)', () {
      final figures = [
        testFigure(
          move: 'allemande',
          params: const {
            'who': 'neighbors',
            'hand': mirrorSide,
            'travel': 1.5,
            mirrorCenterParam: 'ones',
            'beats': 8,
          },
        ),
        testFigure(
          move: 'mad_robin',
          params: const {
            'who': ParamVocab.unspecified,
            'direction': mirrorSide,
            'whom': 'neighbors',
            mirrorCenterParam: 'twos',
            'beats': 8,
          },
        ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      expect(source, isA<DecodedFigures>());
      expect((source as DecodedFigures).figures, figures);
    });

    test('an English forward and back on a diagonal reads back (ECD v2, '
        '#2968)', () {
      // The dictionary holds `"where":"rightDiagonal"` from contra; the link
      // must still carry each side exactly and validate as the same figure.
      final figures = [
        for (final side in ['rightDiagonal', 'leftDiagonal'])
          testFigure(
            move: 'ecd_forward_and_back',
            params: {
              'who': const ['partners'],
              'where': side,
              'distance': 'double',
              'goBack': true,
              'beats': 8,
            },
          ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final back =
          (read.archive.dances.single.figuresSource as DecodedFigures).figures;
      expect(back, figures);
      final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
      for (final figure in back) {
        expect(ecd.validateFigure(figure), isEmpty);
      }
    });

    test('a custom forward and back formation reads back with its words', () {
      // #2808 (taxonomy v41): a value and a param the frozen dictionary has
      // never seen still read back exactly, and import as the same figure.
      final figure = Figure(
        move: 'forward_and_back',
        params: const {
          'formation': 'custom',
          'formationText': 'lines of eight',
          'beats': 8,
        },
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back.move, 'forward_and_back');
      expect(back.params, figure.params);
      expect(contraTaxonomy.validateFigure(back), isEmpty);
    });

    test('the role2 right hand high ender reads back (#3191)', () {
      // Taxonomy v42: a value the frozen dictionary has never seen.
      final figure = testFigure(
        move: 'down_the_hall',
        params: const {'ender': 'rightHandHighRole2', 'beats': 8},
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back.params, figure.params);
      expect(contraTaxonomy.validateFigure(back), isEmpty);
    });

    test('an ECD end facing and a face step read back (ECD v2)', () {
      // #2861: values, params and a movement the frozen dictionary has never
      // seen still read back exactly, and validate as the same figures.
      final figures = [
        testFigure(
          move: 'ecd_cross',
          params: const {
            'who': ['partners'],
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'firstCorners',
            'beats': 4,
          },
        ),
        testFigure(
          move: 'ecd_lead',
          params: const {
            'who': ['ones'],
            'endFacing': ecdEndFacingCustom,
            ecdEndFacingTextParam: 'the music',
            'beats': 4,
          },
        ),
        testFigure(
          move: 'ecd_face',
          params: const {
            'who': ['everyone'],
            'endFacing': 'up',
            'beats': 2,
          },
        ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures;
      expect(back, figures);
      final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
      for (final figure in back) {
        expect(ecd.validateFigure(figure), isEmpty, reason: figure.move);
      }
    });

    test("an English group's destination reads back (ECD taxonomy v2)", () {
      // #2875: a container's own destination, with a custom one's words, is
      // a key and values the frozen dictionary has never seen; it still
      // reads back exactly, and the archive sanitizer keeps it.
      final figure = Figure.meanwhile(
        figures: [
          Figure(
            move: 'ecd_cast',
            params: const {
              'who': ['ones'],
              'direction': 'down',
            },
          ),
          Figure(
            move: 'ecd_lead',
            params: const {
              'who': ['twos'],
              'where': 'up',
            },
          ),
        ],
        beats: 8,
        extraParams: const {
          'destination': 'custom',
          ecdDestinationTextParam: 'the middle of the set',
        },
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back, figure);
      expect(containerDestinationOf(back), 'custom');
    });

    test('a double Mad Robin reads back double (ECD taxonomy v2, #2862)', () {
      // The frozen dictionary predates the ECD flag; the link must still
      // carry it, or a shared double Mad Robin arrives as a plain one.
      final figure = testFigure(
        move: 'ecd_mad_robin',
        params: const {
          'who': ['ones'],
          'whom': 'twos',
          'direction': 'clockwise',
          ecdMadRobinDoubleParam: true,
          'beats': 8,
        },
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back.move, 'ecd_mad_robin');
      expect(back.params, figure.params);
      expect(back.params[ecdMadRobinDoubleParam], isTrue);
      expect(ecdTaxonomy.validateFigure(back), isEmpty);
    });

    test('a hey for five reads back (ECD taxonomy v2, #2873)', () {
      // The frozen dictionary has never seen this move: its id costs its own
      // bytes in the link and still reads back exactly.
      final figure = testFigure(
        move: 'ecd_hey_for_five',
        params: const {
          'who': ['ones'],
          'whom': 'neighbors',
          'shoulder': 'right',
          'fraction': 'half',
          'beats': 8,
        },
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back.move, 'ecd_hey_for_five');
      expect(back.params, figure.params);
      expect(ecdTaxonomy.validateFigure(back), isEmpty);
    });

    test('the couple turns read back (ECD taxonomy v2, #2964, #2965, '
        '#2966)', () {
      // Three movements the frozen dictionary has never seen still read
      // back exactly, and validate as the same figures.
      final figures = [
        testFigure(
          move: 'ecd_turn_as_couples',
          params: const {
            'who': ['ones'],
            'endFacing': 'up',
            'beats': 4,
          },
        ),
        testFigure(
          move: 'ecd_california_twirl',
          params: const {
            'who': ['partners'],
            'destination': 'place',
            'beats': 4,
          },
        ),
        testFigure(
          move: 'ecd_courtesy_turn',
          params: const {
            'who': ['partners'],
            'direction': 'clockwise',
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'nextNeighbors',
            'beats': 4,
          },
        ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures;
      expect(back, figures);
      for (final figure in back) {
        expect(
          ecdTaxonomy.validateFigure(figure),
          isEmpty,
          reason: figure.move,
        );
      }
    });

    test('a square sweep a quarter reads back (square taxonomy v2)', () {
      // A move the frozen dictionary has never seen costs its own bytes in
      // the link and still reads back exactly.
      final figure = Figure(
        move: 'sq_sweep_a_quarter',
        params: const {'who': 'heads', 'beats': 2},
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back.move, 'sq_sweep_a_quarter');
      expect(back.params, figure.params);
      expect(squareTaxonomy.validateFigure(back), isEmpty);
    });

    test('a square grand square reads back (square taxonomy v2)', () {
      final figure = Figure(
        move: 'sq_grand_square',
        params: const {'fraction': 'half', 'reverse': true, 'beats': 8},
      );
      final json = _bundle(figures: [figure]);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures.single;
      expect(back.move, 'sq_grand_square');
      expect(back.params, figure.params);
      expect(squareTaxonomy.validateFigure(back), isEmpty);
    });

    test('a set to one side and a set to both read back (#2850)', () {
      // ECD taxonomy v2: a param the frozen dictionary has never seen still
      // reads back exactly, so the two sets stay apart through a link.
      final figures = [
        for (final bothSides in [false, true])
          testFigure(
            move: 'ecd_set',
            params: {
              'who': const ['partners'],
              'direction': 'left',
              ecdSetBothSidesParam: bothSides,
              'beats': 4,
            },
          ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final back =
          (read.archive.dances.single.figuresSource as DecodedFigures).figures;
      expect(back, figures);
      expect(back[0].params, isNot(back[1].params));
    });

    test('the ECD head couples, and the head, side, end and middle dancers '
        'by role read back (ECD taxonomy v2, #2864, and v3)', () {
      // The dictionary is frozen. It holds the head and side words as a
      // square's `who` and a contra formation, not as an ECD `who` list, and
      // the end and middle dancers not at all; either way the figures read
      // back exactly.
      final figures = [
        Figure(
          move: 'ecd_forward_and_back',
          params: const {
            'who': ['headCouples'],
            'distance': 'double',
            'goBack': true,
            'beats': 8,
          },
        ),
        for (final who in const [
          'headRole1s',
          'headRole2s',
          'sideRole1s',
          'sideRole2s',
          'endRole1s',
          'endRole2s',
          'middleRole1s',
          'middleRole2s',
        ])
          testFigure(
            move: 'ecd_cross',
            params: {
              'who': [who],
              'beats': 4,
            },
          ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final source = read.archive.dances.single.figuresSource;
      final back = (source as DecodedFigures).figures;
      expect(back, figures);
      for (final figure in back) {
        expect(ecdTaxonomy.validateFigure(figure), isEmpty);
      }
    });

    test('ECD mirror figures and a turn single relative to the partner '
        'read back (#2829)', () {
      // ECD taxonomy v2: values the frozen dictionary has never seen travel
      // as plain text and read back exactly.
      final figures = [
        testFigure(
          move: 'ecd_shoulder_round',
          params: {
            'who': const ['partners'],
            'shoulder': mirrorSide,
            'beats': 8,
          },
          note: 'role1s by the right, role2s by the left',
        ),
        for (final side in [ecdTowardPartner, ecdAwayFromPartner])
          testFigure(
            move: 'ecd_turn_single',
            params: {
              'who': const ['partners'],
              'shoulder': side,
              'beats': 4,
            },
          ),
        // Siding, back to back, hand and arm turns take the same mirror.
        for (final (move, side) in [
          ('ecd_siding', 'shoulder'),
          ('ecd_back_to_back', 'shoulder'),
          ('ecd_hand_turn', 'hand'),
          ('ecd_arm_turn', 'hand'),
        ])
          testFigure(
            move: move,
            params: {
              'who': const ['neighbors'],
              side: mirrorSide,
              'beats': 8,
            },
          ),
      ];
      final json = _bundle(figures: figures);
      final read = decodeArchive(decodeDanceLink(encodeDanceLink(json)));
      expect(read.errors, isEmpty);
      final back =
          (read.archive.dances.single.figuresSource as DecodedFigures).figures;
      expect(back, figures);
    });

    test('keeps characters outside Latin-1 byte for byte', () {
      final json = _bundle(title: 'Æblegrød 薔薇の舞 🌹 café');
      expect(json, contains('薔薇の舞'));
      expect(decodeDanceLink(encodeDanceLink(json)), json);
    });

    test('is the version 2 prefix and digits, nothing else', () {
      expect(danceLinkPrefix, 'ccdance://2/');
      expect(encodeDanceLink(_bundle()), startsWith('ccdance://2/'));
      // The last group of the payload is 0 to 6 bytes, each with its own
      // digit count, so sweep inputs until every one has been seen; a single
      // input exercises one.
      final tails = <int>{};
      for (var extra = 0; extra < 40; extra++) {
        final json = '{"a":"${'x' * extra}${_prose(extra * 7)}"}';
        final link = encodeDanceLink(json);
        final digits = _digitsOf(link);
        expect(digits, matches(r'^[0-9]+$'), reason: json);
        tails.add(digits.length % 17);
        expect(decodeDanceLink(link), json);
      }
      expect(tails, {
        0,
        3,
        5,
        8,
        10,
        13,
        15,
      }, reason: 'the sweep must reach every length of last group');
    });

    test('a link read in upper case still opens', () {
      // A scheme is case-insensitive, and the payload is digits.
      final json = _bundle();
      expect(decodeDanceLink(encodeDanceLink(json).toUpperCase()), json);
    });
  });

  group('version 1 links, as 0.11 wrote them', () {
    test('still decode to exactly the bundle JSON', () {
      final json = _bundle(title: 'Æblegrød 薔薇の舞 🌹 café');
      expect(decodeDanceLink(_v1LinkOf(json)), json);
    });

    test(
      'a version 2 link is far shorter than the same dance in version 1',
      () {
        final json = _bundle();
        final v1 = _v1LinkOf(json).length;
        final v2 = encodeDanceLink(json);
        // Measured on the seed dance: 780 characters in version 1. Compare
        // what a code spends: version 1 is all bytes, version 2's digits cost
        // 10 bits for three.
        final v1Bits = 8 * v1;
        final v2Bits = danceLinkBits(40, _digitsOf(v2).length);
        expect(v2Bits, lessThan(v1Bits * 0.5), reason: '$v2Bits vs $v1Bits');
      },
    );
  });

  group('the version 2 dictionary', () {
    test('is frozen: every version 2 link depends on these exact bytes', () {
      // Changing the dictionary makes every version 2 link ever shown
      // unreadable. A better dictionary is a new link version.
      expect(danceLinkDictionaryV2.length, 22776);
      expect(
        sha256.convert(utf8.encode(danceLinkDictionaryV2)).toString(),
        '77249b5721a7f97a05b4c4374d2610361b40e414a28bdca189a95aa859d808a0',
      );
      expect(danceLinkDictionaryV2.codeUnits.every((c) => c < 0x80), isTrue);
    });
  });

  group('version 2 payload checks', () {
    test('a changed digit never reads as a different dance', () {
      // The Adler-32 checksum the link keeps from the zlib stream, checked
      // when the stream ends. Every position, changed to the next digit.
      final json = _bundle();
      final link = encodeDanceLink(json);
      final start = danceLinkPrefix.length;
      var refused = 0;
      for (var i = start; i < link.length; i++) {
        final d = (link.codeUnitAt(i) - 0x30 + 1) % 10;
        final changed = '${link.substring(0, i)}$d${link.substring(i + 1)}';
        try {
          final read = decodeDanceLink(changed);
          fail('digit $i: read as ${read.length} characters');
        } on DanceLinkException {
          refused++;
        }
      }
      expect(refused, link.length - start);
    });

    test('digits that are not whole groups, or a group too large for its '
        'bytes, are malformed', () {
      final digits = _digitsOf(encodeDanceLink(_bundle()));
      // 17 digits a 7-byte group; a last group of 1 to 6 bytes takes 3, 5, 8,
      // 10, 13 or 15. Any other remainder is no length a link can have.
      for (final remainder in [1, 2, 4, 6, 7, 9, 11, 12, 14, 16]) {
        final cut = digits.substring(
          0,
          (digits.length ~/ 17 - 1) * 17 + remainder,
        );
        expect(
          _failureOf('$danceLinkPrefix$cut'),
          DanceLinkFailure.malformedPayload,
          reason: 'remainder $remainder',
        );
      }
      // Three digits hold one byte: 255 is the most.
      expect(
        _failureOf('${danceLinkPrefix}256'),
        DanceLinkFailure.malformedPayload,
      );
      // Seventeen digits hold seven bytes: 2^56 - 1 is the most.
      expect(
        _failureOf('$danceLinkPrefix${(1 << 56).toString().padLeft(17, '0')}'),
        DanceLinkFailure.malformedPayload,
      );
      expect(
        _failureOf('${danceLinkPrefix}12a'),
        DanceLinkFailure.malformedPayload,
      );
      expect(
        _failureOf('${danceLinkPrefix}1 2'),
        DanceLinkFailure.malformedPayload,
      );
      expect(_failureOf(danceLinkPrefix), DanceLinkFailure.empty);
    });

    test('a truncated link is never returned as a shorter dance', () {
      // `dart:io` checks the checksum only when the stream ends, so a cut
      // inside the last few digits, after the compressed data but before the
      // whole checksum, can still read: as the whole dance. Every other cut
      // must be refused.
      final json = _bundle(walkthrough: _prose(3000));
      final digits = _digitsOf(encodeDanceLink(json));
      var refused = 0;
      for (var cut = 0; cut < digits.length; cut++) {
        try {
          expect(
            decodeDanceLink('$danceLinkPrefix${digits.substring(0, cut)}'),
            json,
            reason: 'cut $cut',
          );
        } on DanceLinkException {
          refused++;
        }
      }
      expect(refused, greaterThan(digits.length - 17));
    });

    test('a version 2 inflate bomb is refused at the cap', () {
      final bomb = ZLibCodec(
        level: 9,
        dictionary: utf8.encode(danceLinkDictionaryV2),
      ).encode(Uint8List(5 * 1024 * 1024));
      // The link format drops the six-byte header the encoder writes.
      final link = '$danceLinkPrefix${_digitsOfBytes(bomb.sublist(6))}';
      var inflated = 0;
      Object? thrown;
      try {
        decodeDanceLink(
          link,
          maxLinkLength: 1 << 20,
          onInflated: (total) => inflated = total,
        );
      } on DanceLinkException catch (e) {
        thrown = e.failure;
      }
      expect(thrown, DanceLinkFailure.tooLarge);
      expect(inflated, greaterThan(kMaxDanceInflatedBytes));
      expect(inflated, lessThan(4 * kMaxDanceInflatedBytes));
    });
  });

  group('planDanceCode tiers', () {
    test('the seed dance shows at level H with the mark', () {
      final plan = planDanceCode(_bundle());
      expect(plan, isA<DanceCodeShown>());
      plan as DanceCodeShown;
      expect(plan.level, DanceCodeLevel.high);
      expect(plan.withMark, isTrue);
      expect(plan.modules.length, plan.moduleCount * plan.moduleCount);
      expect((plan.moduleCount - 17) % 4, 0);
      expect(plan.link, encodeDanceLink(_bundle()));
    });

    test('a dance too long for the mark in version 1 keeps it now', () {
      // The seed with a walkthrough of 900 characters: its version 1 link
      // is past the 983 bytes a version 35 code holds at H.
      final json = _bundle(walkthrough: _prose(900));
      expect(_v1LinkOf(json).length, greaterThan(983));
      final plan = planDanceCode(json) as DanceCodeShown;
      expect(plan.level, DanceCodeLevel.high);
      expect(plan.withMark, isTrue);
    });

    test(
      'a dance over the H limit drops to a lower level, without the mark',
      () {
        final json = _bundle(walkthrough: _prose(4800));
        final digits = _digitsOf(encodeDanceLink(json)).length;
        // The fixture must really sit between the H and Q limits at version
        // 40 (3,022 and 3,958 digits), well inside the band.
        expect(digits, inInclusiveRange(3150, 3850));
        // Past the shipped cap's own limits too, so lift the cap to the QR
        // maximum: this test is about the level ladder.
        final plan = planDanceCode(json, maxVersion: 40);
        expect(plan, isA<DanceCodeShown>());
        plan as DanceCodeShown;
        expect(plan.level, DanceCodeLevel.quartile);
        expect(plan.withMark, isFalse);
      },
    );

    test('a dance over every limit is too long', () {
      final json = _bundle(walkthrough: _prose(40000));
      final plan = planDanceCode(json);
      expect(plan, isA<DanceCodeTooLong>());
      expect(
        (plan as DanceCodeTooLong).linkBytes,
        greaterThan(danceLinkPrefix.length + 5494),
      );
    });

    test('anything but a version 2 link is not planned', () {
      for (final link in [
        _v1LinkOf('{}'),
        danceLinkPrefix,
        '${danceLinkPrefix}12a',
        'ccdance://3/123',
      ]) {
        expect(() => planDanceLink(link), throwsArgumentError, reason: link);
      }
    });
  });

  group('the shipped version cap', () {
    // Literals, derived from the ISO/IEC 18004 data codewords at version 35
    // (986 at H, 1,286 at Q, 1,812 at M, 2,306 at L) less the prefix's byte
    // segment and the numeric segment's header. Not derived from the code
    // under test.
    test('is 35, the largest version the maintainer saw read', () {
      expect(kMaxDanceCodeVersion, 35);
    });

    test('the seed dance keeps the mark under it', () {
      final plan = planDanceCode(_bundle()) as DanceCodeShown;
      expect(plan.level, DanceCodeLevel.high);
      expect(plan.version, lessThanOrEqualTo(35));
    });

    test('a link takes the strongest level that fits version 35', () {
      const fits = {
        2326: DanceCodeLevel.high,
        2327: DanceCodeLevel.quartile,
        3046: DanceCodeLevel.quartile,
        3047: DanceCodeLevel.medium,
        4308: DanceCodeLevel.medium,
        4309: DanceCodeLevel.low,
        5494: DanceCodeLevel.low,
      };
      for (final e in fits.entries) {
        final plan = planDanceLink(_linkOfDigits(e.key)) as DanceCodeShown;
        expect(plan.level, e.value, reason: '${e.key} digits');
        expect(plan.version, lessThanOrEqualTo(35), reason: '${e.key} digits');
      }
    });

    test('a link past what version 35 holds at L is too long', () {
      // It would fit a version 40 code (7,054 digits at L), which no longer
      // draws.
      expect(planDanceLink(_linkOfDigits(5495)), isA<DanceCodeTooLong>());
      expect(planDanceLink(_linkOfDigits(7054)), isA<DanceCodeTooLong>());
    });
  });

  group('a code is only shown for a dance that reads back', () {
    String repetitive(int bytes) {
      const frame = '{"a":""}';
      return '{"a":"${'a' * (bytes - frame.length)}"}';
    }

    test(
      'a bundle past the inflate cap is too long, however small its link',
      () {
        final json = repetitive(kMaxDanceInflatedBytes + 1);
        // The link is tiny, so the capacity check alone would show it.
        expect(encodeDanceLink(json).length, lessThan(5000));
        expect(planDanceCode(json), isA<DanceCodeTooLong>());
      },
    );

    test('a bundle at the inflate cap is shown, and reads back', () {
      final json = repetitive(kMaxDanceInflatedBytes);
      final plan = planDanceCode(json);
      expect(plan, isA<DanceCodeShown>());
      expect(decodeDanceLink((plan as DanceCodeShown).link), json);
    });
  });

  group('capacity', () {
    test('the bit count agrees with the QR encoder at every version and '
        'level', () {
      for (final level in DanceCodeLevel.values) {
        for (var version = 1; version <= 40; version++) {
          var most = 0;
          while (danceLinkBits(version, most + 1) <= level.dataBits(version)) {
            most++;
          }
          QrCode code(int digits) => QrCode(version, _qrLevel[level]!)
            ..addData(danceLinkPrefix)
            ..addNumeric(_digitsOf(_linkOfDigits(digits)));
          // One digit more than the count allows does not fit; the count
          // itself does (or, at the smallest versions, not even the prefix
          // fits).
          expect(
            () => QrImage(code(most + 1)),
            throwsA(isA<InputTooLongException>()),
            reason: '$level v$version: ${most + 1} digits',
          );
          if (most > 0) {
            expect(
              QrImage(code(most)).moduleCount,
              version * 4 + 17,
              reason: '$level v$version: $most digits',
            );
          }
        }
      }
    });

    test('each level at version 40 takes exactly its capacity and no more', () {
      // ISO/IEC 18004 data codewords at version 40 (1,276 at H, 1,666 at Q,
      // 2,334 at M, 2,956 at L), less the segment overheads. Literals, not the
      // enum's own numbers, so a wrong constant cannot agree with itself.
      const capacity = {
        DanceCodeLevel.high: 3022,
        DanceCodeLevel.quartile: 3958,
        DanceCodeLevel.medium: 5561,
        DanceCodeLevel.low: 7054,
      };
      for (final level in DanceCodeLevel.values) {
        final atCap = planDanceLink(
          _linkOfDigits(capacity[level]!),
          maxVersion: 40,
        );
        expect(atCap, isA<DanceCodeShown>(), reason: '$level at capacity');
        // The strongest level that fits is used, so a link of exactly this
        // level's capacity is at this level.
        expect((atCap as DanceCodeShown).level, level);
        expect(atCap.version, 40);
        final over = planDanceLink(
          _linkOfDigits(capacity[level]! + 1),
          maxVersion: 40,
        );
        if (level == DanceCodeLevel.low) {
          expect(over, isA<DanceCodeTooLong>());
        } else {
          expect(
            (over as DanceCodeShown).level.index,
            greaterThan(level.index),
            reason: 'one digit over $level moves to a weaker level',
          );
        }
      }
    });

    test('a version cap moves a code to a lower level, never over the cap', () {
      final json = _bundle();
      final unlimited = planDanceCode(json, maxVersion: 40) as DanceCodeShown;
      expect(unlimited.version, greaterThan(1));
      final capped = planDanceCode(json, maxVersion: unlimited.version);
      expect((capped as DanceCodeShown).level, DanceCodeLevel.high);
      final tighter =
          planDanceCode(json, maxVersion: unlimited.version - 1)
              as DanceCodeShown;
      expect(tighter.level, isNot(DanceCodeLevel.high));
      expect(tighter.withMark, isFalse);
      expect(tighter.version, lessThan(unlimited.version));
      expect(planDanceCode(json, maxVersion: 1), isA<DanceCodeTooLong>());
      expect(() => planDanceCode(json, maxVersion: 41), throwsRangeError);
      expect(() => planDanceCode(json, maxVersion: 0), throwsRangeError);
    });

    test('the module grid has the finder and timing patterns of a QR code', () {
      for (final digits in [100, 778, 2326, 3022, 3958, 5561, 7054]) {
        final plan =
            planDanceLink(_linkOfDigits(digits), maxVersion: 40)
                as DanceCodeShown;
        final n = plan.moduleCount;
        expect(n, plan.version * 4 + 17);
        // Timing patterns alternate along row 6 and column 6, dark first,
        // between the finder patterns. A grid read with the wrong module
        // size or offset would not alternate.
        for (var i = 8; i < n - 8; i++) {
          expect(plan.isDark(6, i), i.isEven, reason: 'row 6, col $i, n=$n');
          expect(plan.isDark(i, 6), i.isEven, reason: 'col 6, row $i, n=$n');
        }
        // The 7x7 finder pattern: dark ring, light ring, dark 3x3 core.
        for (final (r0, c0) in [(0, 0), (0, n - 7), (n - 7, 0)]) {
          for (var r = 0; r < 7; r++) {
            for (var c = 0; c < 7; c++) {
              final ring = [r, c].any((v) => v == 0 || v == 6);
              final core = r >= 2 && r <= 4 && c >= 2 && c <= 4;
              expect(plan.isDark(r0 + r, c0 + c), ring || core);
            }
          }
        }
      }
    });
  });

  group('module grid orientation', () {
    // The finder and timing patterns are symmetric, so they cannot tell a
    // grid from its transpose or mirror image. The format information (error
    // correction level and mask) is stored twice, in different bit orders
    // along the left column and the top row, and the dark module sits at a
    // fixed place; both break under a transpose or a mirror.
    int formatWord(int levelBits, int mask) {
      final data = (levelBits << 3) | mask;
      var remainder = data << 10;
      for (var bit = 14; bit >= 10; bit--) {
        if ((remainder >> bit) & 1 == 1) remainder ^= 0x537 << (bit - 10);
      }
      return ((data << 10) | remainder) ^ 0x5412;
    }

    // ISO/IEC 18004 error-correction indicator bits.
    const levelBits = {
      DanceCodeLevel.low: 1,
      DanceCodeLevel.medium: 0,
      DanceCodeLevel.quartile: 3,
      DanceCodeLevel.high: 2,
    };
    // The most each level holds at version 40.
    const atCapacity = {
      DanceCodeLevel.high: 3022,
      DanceCodeLevel.quartile: 3958,
      DanceCodeLevel.medium: 5561,
      DanceCodeLevel.low: 7054,
    };

    for (final level in DanceCodeLevel.values) {
      test('${level.name}: both format-information copies read back, '
          'and the dark module is in place', () {
        final plan =
            planDanceLink(_linkOfDigits(atCapacity[level]!), maxVersion: 40)
                as DanceCodeShown;
        expect(plan.level, level);
        final n = plan.moduleCount;
        var down = 0; // copy along the left column, reading downwards
        var across = 0; // copy along the top row, reading leftwards
        for (var i = 0; i < 15; i++) {
          final r = i < 6 ? i : (i < 8 ? i + 1 : n - 15 + i);
          if (plan.isDark(r, 8)) down |= 1 << i;
          final c = i < 8 ? n - i - 1 : (i == 8 ? 7 : 14 - i);
          if (plan.isDark(8, c)) across |= 1 << i;
        }
        expect(down, across, reason: 'the two copies must agree');
        expect(
          [for (var m = 0; m < 8; m++) formatWord(levelBits[level]!, m)],
          contains(down),
          reason: 'format word ${down.toRadixString(2)} for $level',
        );
        expect(plan.isDark(n - 8, 8), isTrue, reason: 'the dark module');
      });
    }
  });

  group('decodeDanceLink refuses', () {
    final good = encodeDanceLink(_bundle());
    final goodV1 = _v1LinkOf(_bundle());

    test('anything that is not a dance link', () {
      for (final link in [
        '',
        'https://example.com/1/abc',
        'ccdance:1/abc',
        'ccdance://',
        'ccdance://1',
        'ccdance:///abc',
        'callerscompendium://1/abc',
      ]) {
        expect(_failureOf(link), DanceLinkFailure.notADanceLink, reason: link);
      }
    });

    test('a later version is one this build does not read', () {
      final payload = good.substring(danceLinkPrefix.length);
      for (final version in ['3', '10', '99999999999999999999']) {
        expect(
          _failureOf('ccdance://$version/$payload'),
          DanceLinkFailure.unknownVersion,
          reason: version,
        );
      }
    });

    // No later app would write these, so "update the app" would send the
    // user looking for an update that does not exist.
    test('a version that is not a later whole number is damage', () {
      final payload = good.substring(danceLinkPrefix.length);
      for (final version in [
        '0',
        '00',
        '01',
        '02',
        '+1',
        '-1',
        '+2',
        '1.0',
        '2.0',
        '１',
        ' 2',
        'v1',
        'zz',
      ]) {
        expect(
          _failureOf('ccdance://$version/$payload'),
          DanceLinkFailure.notADanceLink,
          reason: version,
        );
      }
    });

    test('a version 1 payload that is not unpadded Base64url', () {
      final payload = goodV1.substring(_v1.length);
      expect(_failureOf('$_v1$payload='), DanceLinkFailure.malformedPayload);
      expect(_failureOf('${_v1}ab+/'), DanceLinkFailure.malformedPayload);
      expect(_failureOf('${_v1}ab cd'), DanceLinkFailure.malformedPayload);
      // Five characters is not a whole number of bytes in any padding.
      expect(_failureOf('${_v1}abcde'), DanceLinkFailure.malformedPayload);
      expect(_failureOf(_v1), DanceLinkFailure.empty);
    });

    test("one version's payload under the other's prefix", () {
      final v2Digits = good.substring(danceLinkPrefix.length);
      // Digits are Base64url characters, so they decode as bytes, which are
      // not a DEFLATE stream that ends in a JSON object.
      expect(
        () => decodeDanceLink('$_v1$v2Digits'),
        throwsA(isA<DanceLinkException>()),
      );
      expect(
        _failureOf('$danceLinkPrefix${goodV1.substring(_v1.length)}'),
        DanceLinkFailure.malformedPayload,
      );
    });

    test('bytes that are not a DEFLATE stream', () {
      expect(
        _failureOf(_linkFor(Uint8List.fromList(List.filled(40, 0xFF)))),
        DanceLinkFailure.inflateFailed,
      );
    });

    test('a stream that inflates to nothing, bytes that are not UTF-8, and '
        'text that is not a JSON object', () {
      expect(_failureOf(_linkFor(_deflate(const []))), DanceLinkFailure.empty);
      expect(
        _failureOf(_linkFor(_deflate(const [0xC3, 0x28]))),
        DanceLinkFailure.notUtf8,
      );
      expect(
        _failureOf(_linkFor(_deflate(utf8.encode('[1,2]')))),
        DanceLinkFailure.notAJsonObject,
      );
      expect(
        _failureOf(_linkFor(_deflate(utf8.encode('{"a":')))),
        DanceLinkFailure.notAJsonObject,
      );
    });

    test('a truncated link is never returned as a shorter dance', () {
      // `dart:io` does not report a cut-short DEFLATE stream: it returns what
      // it has. At every cut point the link must be refused, or give back the
      // whole bundle; never a prefix.
      final json = _bundle(walkthrough: _prose(3000));
      final deflated = _deflate(utf8.encode(json));
      var partial = 0;
      for (var cut = 0; cut < deflated.length; cut++) {
        final slice = deflated.sublist(0, cut);
        final raw = ZLibDecoder(raw: true).convert(slice);
        if (raw.isNotEmpty && raw.length < utf8.encode(json).length) partial++;
        try {
          expect(decodeDanceLink(_linkFor(slice)), json, reason: 'cut $cut');
        } on DanceLinkException {
          // Refused, as it should be.
        }
      }
      // The sweep is only meaningful if the raw decoder really does hand back
      // partial text for some cuts; if it ever stops, this says so.
      expect(partial, greaterThan(0), reason: 'no cut yielded partial text');
    });
  });

  group('inflate cap', () {
    test('a 50 MiB bomb is refused without being inflated', () {
      const cap = 1024 * 1024;
      final bomb = _deflate(Uint8List(50 * 1024 * 1024));
      expect(bomb.length, lessThan(100 * 1024));
      var inflated = 0;
      Object? thrown;
      try {
        decodeDanceLink(
          _linkFor(bomb),
          maxLinkLength: 1 << 20,
          maxInflatedBytes: cap,
          onInflated: (total) => inflated = total,
        );
      } on DanceLinkException catch (e) {
        thrown = e.failure;
      }
      expect(thrown, DanceLinkFailure.tooLarge);
      // The stream is abandoned at the cap, not read to the end.
      expect(inflated, greaterThan(cap));
      expect(inflated, lessThan(4 * cap));
    });

    test('output exactly at the cap is accepted, one byte over is not', () {
      // {"a":"xxxx"} padded to the length wanted.
      String objectOf(int length) {
        const frame = '{"a":""}';
        return '{"a":"${'x' * (length - frame.length)}"}';
      }

      final link = _linkFor(_deflate(utf8.encode(objectOf(2000))));
      expect(decodeDanceLink(link, maxInflatedBytes: 2000), objectOf(2000));
      expect(_failureOf(link, cap: 1999), DanceLinkFailure.tooLarge);
    });
  });
  group('hostile input that is cheap to send', () {
    test('a link past the length limit is refused before it is read', () {
      // Regression: a regular expression over a payload of several million
      // characters overflowed the VM's stack, and an `Error` is not a
      // `DanceLinkException`.
      final huge = '$danceLinkPrefix${'A' * 16000000}';
      expect(_failureOf(huge), DanceLinkFailure.tooLong);
      expect(
        _failureOf('$danceLinkPrefix${'A' * (kMaxDanceLinkLength + 1)}'),
        DanceLinkFailure.tooLong,
      );
      // At the limit the link is read (and fails later, as garbage).
      expect(
        _failureOf(
          '$danceLinkPrefix${'A' * (kMaxDanceLinkLength - danceLinkPrefix.length)}',
        ),
        isNot(DanceLinkFailure.tooLong),
      );
    });

    test(
      'a small link of deeply nested JSON is refused by the inflate cap',
      () {
        // Validating the text parses it, and nested JSON costs far more memory
        // than its length. 600 KB of brackets is a link of a few hundred bytes.
        const depth = 300000;
        final json = '{"a":${'[' * depth}${']' * depth}}';
        expect(utf8.encode(json).length, greaterThan(kMaxDanceInflatedBytes));
        final link = _linkFor(_deflate(utf8.encode(json)));
        expect(link.length, lessThan(kMaxDanceLinkLength));
        expect(_failureOf(link), DanceLinkFailure.tooLarge);
      },
    );

    test('a leading byte-order mark is refused, not silently dropped', () {
      final link = _linkFor(
        _deflate([0xEF, 0xBB, 0xBF, ...utf8.encode('{"a":1}')]),
      );
      expect(_failureOf(link), DanceLinkFailure.notAJsonObject);
    });
  });
}
