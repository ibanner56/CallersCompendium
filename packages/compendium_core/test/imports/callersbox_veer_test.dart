import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// A veer (#2919): one slide of a zig zag and no zag, `zig_zag` with half a
/// place, which The Caller's Box writes `Veer left with partner`.
///
/// Who decided each reading:
///
/// - The maintainer (2026-12-12, on the issue): a veer "is just a half
///   zigzag", stored as fractional places in taxonomy v41, not a flag of its
///   own; the half is the number 0.5; it defaults to 2 beats; the two
///   `role2s veer … past P… (role1s step …)` lines stay custom; canonical text
///   is unchanged.
/// - The agent's calls, each named where it is tested: a dialect's zig zag
///   wording does not apply to a veer; a leading dancer reads as `who`.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".

List<Figure> _line(String text, [int beats = 2]) => parseFigureLines(
  text,
  beats: beats,
  frontEnd: tcbFigureFrontEnd,
  laterClausesShareLineCount: true,
);

Figure _one(String text, [int beats = 2]) {
  final figures = _line(text, beats);
  expect(figures, hasLength(1), reason: text);
  return figures.single;
}

final _renderer = FigureRenderer(contraTaxonomy);
final _larks = Dialect.larksRobins;

String _display(Figure f) => _renderer.renderSummary(f, _larks);

void main() {
  group('a Caller\'s Box veer reads as half a zig zag', () {
    // One row per corpus wording: the matcher is literal, so `partner` and
    // `neighbor`, and `left` and `right`, are different inputs.
    for (final (id, line, beats, who, slide) in const [
      ('1060', 'Veer left with partner', 2, 'partners', 'left'),
      ('10080', 'Veer right with partner', 2, 'partners', 'right'),
      ('20138', 'Veer left with partner', 4, 'partners', 'left'),
      ('7859', 'Veer right with partner', 4, 'partners', 'right'),
      ('17127', 'Veer left with neighbor', 2, 'neighbors', 'left'),
      ('7445', 'Veer right with neighbor', 2, 'neighbors', 'right'),
    ]) {
      test('$line ($beats) [$id]', () {
        final f = _one(line, beats);
        expect(f.move, 'zig_zag', reason: '$f');
        expect(f.params['who'], who);
        expect(f.params['slide'], slide);
        expect(f.params['places'], halfPlaceValue);
        expect(f.beats, beats);
        expect(f.note, isNull);
        expect(
          _display(f),
          'veer $slide with ${who == 'partners' ? 'partner' : 'neighbor'}',
        );
      });
    }

    test('a trailing facing is kept as the note [19523]', () {
      final f = _one('Veer right with partner; face N3');
      expect(f.move, 'zig_zag');
      expect(f.params['places'], halfPlaceValue);
      expect(f.params['slide'], 'right');
      expect(f.note, 'face N3');
    });

    test(
      'a leading dancer is who (agent\'s call) [17067, a Singlet dance]',
      () {
        final f = _one('Partner veer left');
        expect(f.move, 'zig_zag');
        expect(f.params['who'], 'partners');
        expect(f.params['places'], halfPlaceValue);
      },
    );

    test('a leading role or group stays custom: it names who moves '
        '(agent\'s call; Not corpus wording)', () {
      for (final line in const [
        'Ladies veer left',
        'role2s veer left',
        'Ones veer right',
        'Everyone veer left',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
    });

    test('two groups moving differently stay custom (maintainer) [10703]', () {
      for (final line in const [
        'role2s veer left past P1 (role1s step right)',
        'role2s veer right past P2 (role1s step left)',
      ]) {
        final f = _one(line);
        expect(f.isCustom, isTrue, reason: '$line: $f');
      }
    });

    test('a veer with no side, or a stray word, stays custom (Not corpus '
        'wording)', () {
      for (final line in const [
        'Veer with partner',
        'Veer left with partner slowly',
        'Partner veer left with neighbor',
      ]) {
        expect(_one(line).isCustom, isTrue, reason: line);
      }
    });

    test('through the adapter, the line keeps its own beats', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '9004',
        'Name': 'Veers',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            // Dance 1060's line.
            'figures': ['(2) Veer left with partner', '(6) Partner swing'],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      final veer = figures.first;
      expect(veer.move, 'zig_zag');
      expect(veer.params['places'], halfPlaceValue);
      expect(veer.beats, 2);
    });
  });

  group('the display line', () {
    test('reads "veer", and canonical text is unchanged', () {
      final veer = testFigure(
        move: 'zig_zag',
        params: {'places': halfPlaceValue, 'slide': 'right'},
      );
      expect(_display(veer), 'veer right with partner');
      expect(
        _renderer.renderCanonical(veer),
        _renderer.renderCanonical(
          testFigure(move: 'zig_zag', params: {'slide': 'right'}),
        ),
      );
    });

    test('a destination and an ender follow, as on a whole zig zag', () {
      final veer = testFigure(
        move: 'zig_zag',
        params: {
          'places': halfPlaceValue,
          'who': 'neighbors',
          'destination': 'thirdNeighbors',
          'ender': 'ring',
        },
      );
      expect(
        _display(veer),
        'veer left with neighbor to third neighbors into a ring',
      );
    });

    test('the gerund form reads "veering"', () {
      final f = Figure.modifier(
        figures: [
          Figure(move: 'swing'),
          testFigure(move: 'zig_zag', params: {'places': halfPlaceValue}),
        ],
        beats: 8,
      );
      expect(
        _renderer.renderSummary(f, Dialect.canonical),
        contains('veering left with partner'),
      );
    });

    test('a dialect\'s zig zag wording does not apply to a veer (agent\'s '
        'call: every zig zag wording says "zig … zag …")', () {
      final dialect = _larks.copyWith(
        moveWordings: {'zig_zag': 'weave {turn} then {zag}{with}'},
      );
      final whole = testFigure(move: 'zig_zag');
      final veer = testFigure(
        move: 'zig_zag',
        params: {'places': halfPlaceValue},
      );
      expect(
        _renderer.render(whole, dialect),
        startsWith('weave left then right'),
        reason: 'the wording applies to a whole zig zag',
      );
      expect(_renderer.render(veer, dialect), 'veer left with partner');
    });

    for (final text in const [
      'veer left with partner',
      'veer right with neighbor',
      'veer left with neighbor to third neighbors into a ring',
      'veer right with partner, trailing two catching hands',
    ]) {
      test('"$text" reads back from free text (Not corpus wording)', () {
        final figures = parseFreeTextFigureEntry(text);
        expect(figures, hasLength(1), reason: '$figures');
        final f = figures.single;
        expect(f.move, 'zig_zag', reason: '$f');
        expect(f.params['places'], halfPlaceValue);
        expect(_display(f), text);
      });
    }
  });

  group('the taxonomy', () {
    final places = contraTaxonomy.moves['zig_zag']!.params['places']!;

    test('zig_zag.places takes half a place, and only zig_zag\'s does', () {
      expect(places.validate(halfPlaceValue), isTrue);
      expect(places.validate(0.25), isFalse);
      expect(places.validate(1.5), isFalse);
      expect(placesValues(places), [halfPlaceValue, 1, 2, 3, 4, 5]);
      for (final move in contraTaxonomy.moves.values) {
        for (final MapEntry(:key, value: spec) in move.params.entries) {
          if (spec.kind != ParamKind.places) continue;
          expect(
            spec.validate(halfPlaceValue),
            move.id == 'zig_zag' && key == 'places',
            reason: '${move.id}.$key',
          );
        }
      }
    });

    test('a veer defaults to 2 beats; a whole zig zag keeps 6', () {
      int beatsOf(Map<String, Object?> params) =>
          contraTaxonomy.effectiveParams(
                testFigure(move: 'zig_zag', params: params),
              )['beats']!
              as int;
      expect(beatsOf({'places': halfPlaceValue}), 2);
      expect(beatsOf({}), 6);
      expect(beatsOf({'places': 1}), 6);
      expect(beatsOf({'places': 3}), 6);
      // A 2-beat veer is typical; a 2-beat whole zig zag still is not.
      List<String> warnings(Map<String, Object?> params) => [
        for (final issue in contraTaxonomy.validateFigure(
          testFigure(move: 'zig_zag', params: params),
        ))
          issue.code,
      ];
      expect(warnings({'places': halfPlaceValue, 'beats': 2}), isEmpty);
      expect(warnings({'places': 1, 'beats': 2}), contains('atypical_beats'));
      expect(
        contraTaxonomy.validateFigure(
          testFigure(
            move: 'zig_zag',
            params: {'places': halfPlaceValue, 'beats': 2},
          ),
        ),
        isEmpty,
      );
    });

    test('picking a half re-derives untouched beats to 2', () {
      final params = <String, Object?>{'beats': 6};
      applyParamChange(
        contraTaxonomy,
        move: 'zig_zag',
        params: params,
        key: 'places',
        value: halfPlaceValue,
        beatsTouched: false,
        aggressiveBeats: false,
      );
      expect(params['places'], halfPlaceValue);
      expect(params['beats'], 2);
    });

    test('a half is its own value, never one place', () {
      expect(paramDomain(places), contains(halfPlaceValue));
      final veer = testFigure(
        move: 'zig_zag',
        params: {'places': halfPlaceValue},
      );
      final one = testFigure(move: 'zig_zag', params: {'places': 1});
      final veerSig = figureSnippetSignature(veer, contraTaxonomy);
      expect(veerSig, isNotNull);
      expect(veerSig, isNot(figureSnippetSignature(one, contraTaxonomy)));
      expect(
        describeFigureSignature(veerSig!, contraTaxonomy, _renderer, _larks),
        'veer left with partner',
      );
      expect(
        translateDanceFilterToContraDb(
          FigureFilter.leaf('zig_zag', params: {'places': halfPlaceValue}),
        ),
        isA<ContraDbAdvancedExpression>().having(
          (e) => e.ignoredParams,
          'ignoredParams',
          {'zig_zag.places'},
        ),
      );
    });
  });
}
