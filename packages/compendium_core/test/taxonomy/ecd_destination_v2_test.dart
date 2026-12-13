import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// ECD taxonomy v2 (#2860, ADR-006 §6.4): a `custom` destination with its own
/// words, the place of any selector (`placeOf`), and four set shapes.

final Taxonomy _ecd = shippedTaxonomies.forForm(DanceForm.ecd);
final FigureRenderer _renderer = FigureRenderer(shippedTaxonomies.anyForm);

String _show(Figure f, [Dialect? dialect]) =>
    _renderer.render(f, dialect ?? Dialect.canonical);

Figure _fig(String move, Map<String, Object?> params) =>
    testFigure(move: move, params: params);

/// [params] after the editor changes [key] to [value] on an ECD [move].
Map<String, Object?> _change(
  String move,
  Map<String, Object?> params,
  String key,
  Object? value,
) {
  final out = Map<String, Object?>.of(params);
  applyParamChange(
    _ecd,
    move: move,
    params: out,
    key: key,
    value: value,
    beatsTouched: false,
    aggressiveBeats: false,
  );
  return out..remove('beats');
}

Figure _read(String line) => parseEcdFigureLine(line, beats: 8)!;

const Set<String> _v2 = {
  'placeOf',
  'lineOfFour',
  'square',
  'diamond',
  'becket',
  'custom',
};

void main() {
  group('taxonomy', () {
    test('is version 2', () => expect(ecdTaxonomyVersion, 2));

    test('every movement with a destination takes the v2 values and their '
        'two params', () {
      var seen = 0;
      for (final def in ecdTaxonomy.moves.values) {
        final destination = def.params['destination'];
        if (destination == null) {
          expect(def.params, isNot(contains(ecdDestinationOfParam)));
          expect(def.params, isNot(contains(ecdDestinationTextParam)));
          continue;
        }
        seen++;
        expect(destination.choices, containsAll(_v2), reason: def.id);
        expect(
          def.params[ecdDestinationOfParam]?.kind,
          ParamKind.dancerSet,
          reason: def.id,
        );
        expect(def.params[ecdDestinationOfParam]?.choices, ecdSelectors);
        expect(
          def.params[ecdDestinationTextParam]?.kind,
          ParamKind.text,
          reason: def.id,
        );
      }
      // 46 with the hey for five (#2873) and the three couple turns
      // (#2964–#2966).
      expect(seen, 46);
    });

    test('a new figure seeds neither param', () {
      for (final id in ecdTaxonomy.moves.keys) {
        final seeded = _ecd.entryParams(id);
        expect(seeded, isNot(contains(ecdDestinationOfParam)), reason: id);
        expect(seeded, isNot(contains(ecdDestinationTextParam)), reason: id);
      }
    });

    test('a figure stored at v1 still validates and reads as before', () {
      for (final value in [
        'place',
        'partnersPlace',
        'neighborsPlace',
        'diagonalsPlace',
        'allImproper',
      ]) {
        final f = _fig('ecd_cross', {
          'who': ['partners'],
          'destination': value,
        });
        expect(_ecd.validateFigure(f), isEmpty, reason: value);
      }
      expect(
        _show(
          _fig('ecd_cross', {
            'who': ['partners'],
            'destination': 'partnersPlace',
          }),
        ),
        "partner cross, to partner's place",
      );
    });

    test('dropUnstatedParams keeps the words only beside the value that '
        'reads them', () {
      Map<String, Object?> dropped(Map<String, Object?> p) =>
          Map.of(p)..let((m) => _ecd.dropUnstatedParams('ecd_cross', m));
      expect(
        dropped({'destination': 'place', 'destinationOf': 'firstCorners'}),
        {'destination': 'place'},
      );
      expect(
        dropped({'destination': 'placeOf', 'destinationOf': 'unspecified'}),
        {'destination': 'placeOf'},
      );
      expect(
        dropped({'destination': 'placeOf', 'destinationOf': 'firstCorners'}),
        {'destination': 'placeOf', 'destinationOf': 'firstCorners'},
      );
      expect(dropped({'destination': 'square', 'destinationText': 'a box'}), {
        'destination': 'square',
      });
      expect(dropped({'destination': 'custom', 'destinationText': '  '}), {
        'destination': 'custom',
      });
      expect(
        dropped({'destination': 'custom', 'destinationText': 'the middle'}),
        {'destination': 'custom', 'destinationText': 'the middle'},
      );
    });
  });

  group('stored keys', () {
    test("a v1 figure's canonical key is unchanged", () {
      final f = _fig('ecd_cross', {
        'who': ['partners'],
        'destination': 'partnersPlace',
      });
      final key = figureCanonicalKey(f, _ecd);
      expect(key, isNot(contains(ecdDestinationOfParam)));
      expect(key, isNot(contains(ecdDestinationTextParam)));
    });

    test("a v2 destination's own words are in its canonical key", () {
      String key(String who) => figureCanonicalKey(
        _fig('ecd_cross', {'destination': 'placeOf', 'destinationOf': who}),
        _ecd,
      );
      expect(key('firstCorners'), isNot(key('secondCorners')));
    });

    test('words that differ only in spacing share a key', () {
      Figure f(String text) =>
          _fig('ecd_cross', {'destination': 'custom', 'destinationText': text});
      expect(
        figureCanonicalKey(f(' the  middle '), _ecd),
        figureCanonicalKey(f('the middle'), _ecd),
      );
      expect(
        figureSnippetSignature(f(' the  middle '), _ecd),
        figureSnippetSignature(f('the middle'), _ecd),
      );
    });

    test("a v2 destination's own words are in its snippet key", () {
      String? key(Map<String, Object?> p) =>
          figureSnippetSignature(_fig('ecd_cross', p), _ecd);
      expect(
        key({'destination': 'placeOf', 'destinationOf': 'firstCorners'}),
        isNot(
          key({'destination': 'placeOf', 'destinationOf': 'secondCorners'}),
        ),
      );
      expect(
        key({'destination': 'custom', 'destinationText': 'a'}),
        isNot(key({'destination': 'custom', 'destinationText': 'b'})),
      );
      // A v1 figure's key names neither.
      expect(
        key({'destination': 'place'}),
        isNot(contains(ecdDestinationOfParam)),
      );
    });
  });

  group('editor rules', () {
    test('custom keeps its words; leaving it clears them', () {
      var p = _change('ecd_cross', {}, 'destination', 'custom');
      expect(p, {'destination': 'custom'});
      p = _change('ecd_cross', p, ecdDestinationTextParam, 'the middle');
      expect(p, {'destination': 'custom', 'destinationText': 'the middle'});
      p = _change('ecd_cross', p, 'destination', 'secondPlace');
      expect(p, {'destination': 'secondPlace'});
    });

    test('emptying the words removes them', () {
      final p = _change(
        'ecd_cross',
        {'destination': 'custom', 'destinationText': 'x'},
        ecdDestinationTextParam,
        '',
      );
      expect(p, {'destination': 'custom'});
    });

    test('placeOf keeps its selector; leaving it clears it', () {
      var p = _change('ecd_cross', {}, 'destination', 'placeOf');
      p = _change('ecd_cross', p, ecdDestinationOfParam, 'firstCorners');
      expect(p, {'destination': 'placeOf', 'destinationOf': 'firstCorners'});
      p = _change('ecd_cross', p, 'destination', 'custom');
      expect(p, {'destination': 'custom'});
    });

    test('a selector with a value of its own is stored as that value', () {
      for (final MapEntry(key: who, value: value)
          in ecdPlaceOfShorthand.entries) {
        final p = _change(
          'ecd_cross',
          {'destination': 'placeOf'},
          ecdDestinationOfParam,
          who,
        );
        expect(p, {'destination': value}, reason: who);
      }
    });

    test('the same rule applies to a cast, which has its own destination '
        'list', () {
      final p = _change(
        'ecd_cast',
        {'destination': 'custom', 'destinationText': 'x'},
        'destination',
        'top',
      );
      expect(p, {'destination': 'top'});
    });

    test("contra's destinations are left to the ordinary path", () {
      final params = <String, Object?>{'destination': 'unspecified'};
      expect(
        applyEcdDestinationChange(
          contraTaxonomy,
          move: 'cast',
          params: params,
          key: 'destination',
          value: 'top',
        ),
        isFalse,
      );
    });

    test('the editor shows each param only beside its value', () {
      expect(
        hidesDependentParam(ecdDestinationOfParam, {'destination': 'place'}),
        isTrue,
      );
      expect(
        hidesDependentParam(ecdDestinationOfParam, {'destination': 'placeOf'}),
        isFalse,
      );
      expect(
        hidesDependentParam(ecdDestinationTextParam, {'destination': 'place'}),
        isTrue,
      );
      expect(
        hidesDependentParam(ecdDestinationTextParam, {'destination': 'custom'}),
        isFalse,
      );
      expect(hidesDependentParam('destination', {}), isFalse);
    });
  });

  group('display', () {
    Figure cross(Map<String, Object?> p) => _fig('ecd_cross', {
      'who': ['ones'],
      ...p,
    });

    test('the place of a selector, in the dialect\'s terms', () {
      expect(
        _show(
          cross({'destination': 'placeOf', 'destinationOf': 'firstCorners'}),
        ),
        "ones cross, to first corners' place",
      );
      expect(
        _show(
          cross({'destination': 'placeOf', 'destinationOf': 'role1s'}),
          Dialect.larksRobins,
        ),
        "ones cross, to larks' place",
      );
      expect(
        _renderer.renderCanonical(
          cross({'destination': 'placeOf', 'destinationOf': 'firstCorners'}),
        ),
        contains("to first corners' place"),
      );
    });

    test('a custom destination shows its words', () {
      expect(
        _show(
          cross({'destination': 'custom', 'destinationText': 'the middle'}),
        ),
        'ones cross, to the middle',
      );
    });

    test('a placeOf or custom that does not yet say whose or what reads as '
        'nothing', () {
      expect(_show(cross({'destination': 'placeOf'})), 'ones cross');
      expect(_show(cross({'destination': 'custom'})), 'ones cross');
    });

    test('the four set shapes', () {
      expect(
        _show(cross({'destination': 'lineOfFour'})),
        'ones cross, into a line of four',
      );
      expect(
        _show(cross({'destination': 'square'})),
        'ones cross, into a square',
      );
      expect(
        _show(cross({'destination': 'diamond'})),
        'ones cross, into a diamond',
      );
      expect(
        _show(cross({'destination': 'becket'})),
        'ones cross, into Becket formation',
      );
    });

    test("a line of four's facing is endFacing's own words", () {
      final f = _fig('ecd_two_hand_turn', {
        'who': ['partners'],
        'endFacing': 'up',
        'destination': 'lineOfFour',
      });
      expect(
        _show(f),
        'partner two-hand turn and face up, into a line of four',
      );
    });

    test('a wording keeps the facing whether or not it shows the '
        'destination, and says it once', () {
      final f = _fig('ecd_cross', {
        'who': ['ones'],
        'endFacing': 'up',
        'destination': 'lineOfFour',
      });
      for (final (wording, line) in [
        ('{who} cross and face {endFacing}', 'ones cross and face up'),
        (
          "{who} cross and face {endFacing}[{?if destination is 'square'}, "
              '{destination}]',
          'ones cross and face up',
        ),
        (
          '{who} cross and face {!endFacing}, {destination}',
          'ones cross and face up, into a line of four',
        ),
      ]) {
        final dialect = Dialect.canonical.copyWith(
          moveWordings: {'ecd_cross': wording},
        );
        expect(_show(f, dialect), line, reason: wording);
      }
    });
  });

  group('line reader', () {
    test("reads the place of any selector", () {
      final f = _read("1st corners cross to first corners' place");
      expect(f.move, 'ecd_cross');
      expect(f.params, {
        'who': ['firstCorners'],
        'destination': 'placeOf',
        'destinationOf': 'firstCorners',
        'beats': 8,
      });
      expect(
        _read("1s cross into 2nd diagonal's place").params['destinationOf'],
        'secondDiagonals',
      );
    });

    test("a selector with its own value is read as it", () {
      expect(_read("partners cross to partner's place").params, {
        'who': ['partners'],
        'destination': 'partnersPlace',
        'beats': 8,
      });
      expect(
        _read("1s cross to your partner's place").params['destination'],
        'partnersPlace',
      );
    });

    test('reads the four set shapes', () {
      for (final (line, value) in [
        ('1s cast into a line of four', 'lineOfFour'),
        ('1s cast into lines of 4', 'lineOfFour'),
        ('1s cross into a square', 'square'),
        ('1s cross ending in a diamond', 'diamond'),
        ('1s cross into becket formation', 'becket'),
      ]) {
        final f = _read(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.params['destination'], value, reason: line);
      }
    });

    test("a line of four's facing is the movement's endFacing", () {
      final f = _read(
        'partners two hand turn half into a line of four facing up',
      );
      expect(f.params, {
        'who': ['partners'],
        'travel': 0.5,
        'endFacing': 'up',
        'destination': 'lineOfFour',
        'beats': 8,
      });
    });

    test('any other place is kept as custom words', () {
      expect(_read("1s cross to jane's place").params, {
        'who': ['ones'],
        'destination': 'custom',
        'destinationText': "jane's place",
        'beats': 8,
      });
      for (final line in [
        '1s cross to the middle place',
        '1s cross into the middle place',
      ]) {
        expect(_read(line).params, {
          'who': ['ones'],
          'destination': 'custom',
          'destinationText': 'the middle place',
          'beats': 8,
        }, reason: line);
      }
      expect(_read('1s cross finishing in the middle place').params, {
        'who': ['ones'],
        'destination': 'custom',
        'destinationText': 'the middle place',
        'beats': 8,
      });
    });

    test('"and back to" a place keeps whose place it is', () {
      final f = _read("1s lead down and back to first corners' place");
      expect(f.move, sequenceMove);
      expect(f.subFigures.last.params, {
        'who': ['ones'],
        'where': 'back',
        'destination': 'placeOf',
        'destinationOf': 'firstCorners',
      });
      expect(
        _read(
          '1s lead down and back to the middle place',
        ).subFigures.last.params,
        {
          'who': ['ones'],
          'where': 'back',
          'destination': 'custom',
          'destinationText': 'the middle place',
        },
      );
    });

    test('every selector the display names reads back as itself', () {
      final misread = <String>[];
      for (final who in ecdSelectors) {
        if (who == ParamVocab.unspecified) continue;
        final shown = _show(
          _fig('ecd_cross', {
            'who': ['ones'],
            'destination': 'placeOf',
            'destinationOf': who,
          }),
        );
        final params = _read(shown).params;
        final shorthand = ecdPlaceOfShorthand[who];
        final ok = shorthand != null
            ? params['destination'] == shorthand
            : params['destination'] == 'placeOf' &&
                  params['destinationOf'] == who;
        if (!ok) misread.add('$who: "$shown" -> $params');
      }
      expect(misread, isEmpty);
    });

    test('a double figure eight that names who starts reads back with a '
        'placeOf or custom destination', () {
      for (final destination in <Map<String, Object?>>[
        {'destination': 'placeOf', 'destinationOf': 'firstCorners'},
        {'destination': 'custom', 'destinationText': 'the middle place'},
      ]) {
        final params = <String, Object?>{
          'who': ['ones', 'twos'],
          'double': true,
          'crosses': 'ones',
          'casts': 'twos',
          ...destination,
        };
        final shown = _show(_fig('ecd_figure_eight', params));
        final read = _read(shown);
        expect(read.move, 'ecd_figure_eight', reason: shown);
        expect(read.params, {...params, 'beats': 8}, reason: shown);
      }
    });

    test('a side and a count of places are read as before, not as a '
        'custom place', () {
      expect(
        parseEcdFigureLine(
          'circle to the left three places',
          beats: 8,
          ringDancers: 4,
        )!.params,
        {'direction': 'left', 'places': 3, 'beats': 8},
      );
      expect(_read('petronella to the right one place').params, {
        'places': 1,
        'direction': 'right',
        'beats': 8,
      });
    });

    test('a movement or a facing after `to` is not a custom place', () {
      expect(_read('1s cross to change places').isCustom, isTrue);
      expect(_read("1s cross to face partner's place").isCustom, isTrue);
    });

    test('your own place is place', () {
      for (final line in [
        'partners turn single to your place',
        '1s cross to own places',
        '1s cross to your own places',
      ]) {
        expect(_read(line).params['destination'], 'place', reason: line);
      }
    });

    test('words that do not end in a place are read as before', () {
      expect(_read('partners set to partner').params['whom'], 'partners');
      expect(_read('1s cast to 2s').isCustom, isTrue);
    });

    test('a movement with no destination leaves the line unread', () {
      expect(_read('partners set into a square').isCustom, isTrue);
      expect(_read("partners set to first corners' place").isCustom, isTrue);
    });

    test('every reading validates and displays back', () {
      for (final line in [
        "1st corners cross to first corners' place",
        '1s cross into a square',
        "1s cross to jane's place",
      ]) {
        final f = _read(line);
        expect(_ecd.validateFigure(f), isEmpty, reason: line);
        expect(_show(f), isNot(contains('unspecified')), reason: line);
      }
    });
  });
}

extension<T> on T {
  void let(void Function(T) f) => f(this);
}
