import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

/// The Caller's Box relationships taxonomy v41 names (#2907, the maintainer's
/// rulings of 2026-12-13): the opposite neighbors (`Opposite neighbor`,
/// `ON`, `O`), the trail buddies (`Trail buddy`, `TB`, read by the dance's
/// formation), the fifth neighbors (`N5`) and the fives. Each line marked
/// "corpus" is a line the import-gap survey quoted in the issue; the rest are
/// the same move with only the relationship changed.

/// The importer's call for one line ([CallersBoxAdapter] reads each line
/// this way, inside the dance's formation).
List<Figure> _import(String line, {FormationShape? formation}) =>
    withDanceFormation(
      formation,
      () => parseFigureLines(
        line,
        beats: 8,
        frontEnd: tcbFigureFrontEnd,
        laterClausesShareLineCount: true,
      ),
    );

Figure _one(String line, {FormationShape? formation}) {
  final figures = _import(line, formation: formation);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

/// Re-check of the same line stored as an import-gap custom.
Figure _recheck(
  String line, {
  ProvenanceSource? source,
  FormationShape? formation,
}) => reparseImportGapFigures(
  [customFigure(line, beats: 8, origin: CustomOrigin.importGap)],
  taxonomy: contraTaxonomy,
  source: source,
  formation: formation,
).figures.single;

Future<Dance> _importDance({
  required String? formationBase,
  required List<String> figures,
}) async {
  final adapter = CallersBoxAdapter();
  final payload = jsonEncode({
    'ID': '4907',
    'Name': 'Trail Test',
    'Permission': 'full',
    'FormationBase': ?formationBase,
    'phrases': [
      {'name': 'A1', 'figures': figures},
    ],
  });
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final draft = adapter.parse(await adapter.fetch(discovered.single));
  return draft.dance;
}

void main() {
  group('opposite neighbor', () {
    for (final (line, move, params) in const [
      // corpus
      ('Opposite neighbor swing', 'swing', {'who': 'oppositeNeighbors'}),
      // corpus
      ('Opposite neighbor do si do', 'do_si_do', {'who': 'oppositeNeighbors'}),
      // corpus
      ('Opposite neighbor balance', 'balance', {'who': 'oppositeNeighbors'}),
      // corpus
      (
        'Opposite neighbor balance (RH)',
        'balance',
        {'who': 'oppositeNeighbors', 'hand': 'right'},
      ),
      // corpus
      (
        'Opposite neighbor allemande right 1/2',
        'allemande',
        {'who': 'oppositeNeighbors', 'hand': 'right', 'travel': 0.5},
      ),
      // corpus
      (
        'Opposite neighbor swing; face along',
        'swing',
        {'who': 'oppositeNeighbors', 'endFacing': 'along'},
      ),
      // corpus
      (
        'role1s give-and-take opposite neighbor',
        'give_and_take',
        {'who': 'role1s', 'whom': 'oppositeNeighbors'},
      ),
    ]) {
      test('"$line" names the opposite neighbors, in any formation', () {
        for (final formation in [null, FormationShape.fourFaceFour]) {
          final f = _one(line, formation: formation);
          expect(f.move, move, reason: '$formation');
          params.forEach(
            (k, v) => expect(f.params[k], v, reason: '$formation $k'),
          );
        }
      });
    }

    test('"role2s chain to opposite neighbor" (corpus) keeps its target as '
        'the note, as a neighbor chain does', () {
      final f = _one('role2s chain to opposite neighbor');
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.note, 'to opposite neighbor');
    });

    test('never reads as the opposites, which are a square\'s C2', () {
      for (final line in const [
        'Opposite neighbor swing',
        'Opposite neighbors swing',
        'Opposite neighbour swing',
        'role1s give-and-take opposite neighbor',
        'Opposite neighbor swing; face partner',
      ]) {
        for (final formation in [
          null,
          FormationShape.fourFaceFour,
          FormationShape.dupleImproper,
        ]) {
          for (final f in _import(line, formation: formation)) {
            expect(
              f.params.values,
              isNot(contains('opposites')),
              reason: '$line in $formation',
            );
          }
        }
      }
    });

    test('the pass codes ON and O name the opposite neighbors', () {
      for (final code in const ['ON', 'O']) {
        final f = _one('Hey 1/2 (PR;${code}L;SRNR;${code}L)');
        expect(f.move, 'hey', reason: code);
        expect(f.params['pass2'], 'oppositeNeighbors', reason: code);
      }
    });

    test('the bare opposite still names the opposites', () {
      expect(_one('Opposite swing').params['who'], 'opposites');
      expect(_one('C2 corner swing').params['who'], 'opposites');
    });
  });

  group('trail buddy, by the dance\'s formation', () {
    const lines = [
      'Trail buddy balance', // corpus
      'Trail buddy swing',
      'Trail-buddy swing',
      'Trail buddies swing',
    ];

    for (final line in lines) {
      test(
        '"$line": trail buddies in a four-face-four or three-face-three',
        () {
          for (final formation in fourFaceFourShapes) {
            expect(
              _one(line, formation: formation).params['who'],
              'trailBuddies',
              reason: '$formation',
            );
          }
        },
      );

      test('"$line": the shadows in any other stated formation', () {
        for (final formation in const [
          FormationShape.dupleImproper,
          FormationShape.becketCw,
          FormationShape.tripleMinor,
        ]) {
          expect(
            _one(line, formation: formation).params['who'],
            'shadows',
            reason: '$formation',
          );
        }
      });

      test('"$line": stays as written with no formation, or `other`', () {
        for (final formation in const [null, FormationShape.other]) {
          expect(
            _one(line, formation: formation).isCustom,
            isTrue,
            reason: '$formation',
          );
        }
      });
    }

    test('the pass code TB follows the same rule', () {
      const line = 'Hey 1/2 (PR;TBL;SRNR;TBL)';
      expect(
        _one(line, formation: FormationShape.fourFaceFour).params['pass2'],
        'trailBuddies',
      );
      expect(
        _one(line, formation: FormationShape.dupleImproper).params['pass2'],
        'shadows',
      );
      expect(_one(line).isCustom, isTrue);
    });

    test('the importer reads a dance\'s lines in its formation', () async {
      Future<Object?> who(String? base) async {
        final dance = await _importDance(
          formationBase: base,
          figures: ['(8) Trail buddy swing'],
        );
        return figuresOf(dance).single.params['who'];
      }

      expect(await who('Four facing four'), 'trailBuddies');
      expect(await who('Three facing three'), 'trailBuddies');
      expect(await who('Duple Minor - Improper'), 'shadows');
      // No formation stated: the importer assumes a duple improper for the
      // dance, but the line is not read in that guess.
      final unstated = await _importDance(
        formationBase: null,
        figures: ['(8) Trail buddy swing'],
      );
      expect(figuresOf(unstated).single.isCustom, isTrue);
    });
  });

  group('fifth neighbors and fives', () {
    test('"N5 neighbor swing" names the fifth neighbors', () {
      expect(_one('N5 neighbor swing').params['who'], 'fifthNeighbors');
      expect(
        _one('Hey 1/2 (PR;N5L;SRNR;N5L)').params['pass2'],
        'fifthNeighbors',
      );
    });

    test('"Fives swing" names the fives', () {
      expect(_one('Fives swing').params['who'], 'fives');
    });
  });

  group('the relationships ruled out stay as written', () {
    for (final line in const [
      'N6 neighbor swing',
      'N-1 neighbor swing',
      'S3 shadow allemande left 1', // corpus
      'P6 partner swing',
      'P7 partner swing', // corpus
      'N2 opposite neighbor swing; face partner', // corpus
      'N2 same-role neighbor do si do', // corpus
      'N2 C1 corner allemande left 1', // corpus
      'N2 C2 corner swing', // corpus
      'Next opposite balance', // corpus
      'New partner swing', // corpus
      'Original partner swing',
    ]) {
      test('"$line"', () {
        for (final formation in [null, FormationShape.fourFaceFour]) {
          expect(
            _import(line, formation: formation).every((f) => f.isCustom),
            isTrue,
            reason: '$formation',
          );
        }
      });
    }

    test('a same-role trail buddy (SRTB) declines its hey', () {
      expect(
        _one(
          'Hey 1/2 (PR;TBL;SRTBR;TBL)', // corpus
          formation: FormationShape.fourFaceFour,
        ).isCustom,
        isTrue,
      );
    });
  });

  group('Re-check reads these lines as the importer does', () {
    // A trail buddy reads by the formation; see the group below.
    for (final line in const [
      'Opposite neighbor swing',
      'Opposite neighbor balance (RH)',
      'role2s chain to opposite neighbor',
      'role2s chain to opposite neighbor (along the set)',
      'role2s chain to opposite neighbor (across the set)',
      'role1s give-and-take opposite neighbor',
      'N5 neighbor swing',
      'Fives swing',
    ]) {
      test('"$line"', () {
        final imported = _one(line);
        final rechecked = _recheck(line);
        expect(imported.isCustom, isFalse);
        expect(rechecked.move, imported.move);
        expect(rechecked.params, imported.params);
      });
    }
  });

  group(
    'Re-check reads a trail buddy by a Caller\'s Box dance\'s formation',
    () {
      // Mutation caught: Re-check reading with no formation (the line stays
      // custom where the importer structures it), or reading one for a dance
      // from another source, whose importer leaves it custom.
      const lines = [
        'Trail buddy swing',
        'Trail buddy balance',
        'Hey 1/2 (PR;TBL;SRNR;TBL)',
      ];
      for (final line in lines) {
        for (final formation in const [
          FormationShape.fourFaceFour,
          FormationShape.threeFaceThree,
          FormationShape.dupleImproper,
          FormationShape.becketCw,
        ]) {
          test('"$line" in a ${formation.name}', () {
            final imported = _one(line, formation: formation);
            final rechecked = _recheck(
              line,
              source: ProvenanceSource.callersbox,
              formation: formation,
            );
            expect(imported.isCustom, isFalse);
            expect(rechecked.move, imported.move);
            expect(rechecked.params, imported.params);
          });
        }
        test(
          '"$line" stays custom in another source\'s dance, or with none',
          () {
            for (final source in [
              ProvenanceSource.contradb,
              ProvenanceSource.callersCompanion,
              ProvenanceSource.manual,
              null,
            ]) {
              expect(
                _recheck(
                  line,
                  source: source,
                  formation: FormationShape.fourFaceFour,
                ).isCustom,
                isTrue,
                reason: '$source',
              );
            }
            expect(
              _recheck(line, source: ProvenanceSource.callersbox).isCustom,
              isTrue,
              reason: 'no formation',
            );
            expect(
              _recheck(
                line,
                source: ProvenanceSource.callersbox,
                formation: FormationShape.other,
              ).isCustom,
              isTrue,
              reason: 'formation other',
            );
          },
        );
      }
    },
  );

  group('the figure editor offers the four-face-four relationships', () {
    const domain = ParamVocab.dancerSets;

    test('in a four-face-four or three-face-three dance', () {
      for (final formation in fourFaceFourShapes) {
        final offered = offerableDancerSets(
          domain,
          mixer: false,
          formation: formation,
        );
        expect(offered, containsAll(ParamVocab.fourFaceFourRelationships));
      }
    });

    test('not in another dance, or one that states no formation', () {
      for (final formation in const [null, FormationShape.dupleImproper]) {
        for (final mixer in const [false, true]) {
          final offered = offerableDancerSets(
            domain,
            mixer: mixer,
            formation: formation,
          );
          for (final token in ParamVocab.fourFaceFourRelationships) {
            expect(offered, isNot(contains(token)), reason: '$formation');
          }
          // The rest of the domain is unchanged by the formation.
          expect(offered, contains('fifthNeighbors'));
          expect(offered, contains('fives'));
        }
      }
    });

    test('but keeps one a figure already holds', () {
      expect(
        offerableDancerSets(domain, mixer: false, currentValue: 'trailBuddies'),
        contains('trailBuddies'),
      );
    });
  });

  test('the display names each new set, and reads it back', () {
    for (final (token, words) in const [
      ('oppositeNeighbors', 'opposite neighbors'),
      ('fifthNeighbors', 'fifth neighbors'),
      ('fives', 'fives'),
    ]) {
      final figure = testFigure(
        move: 'swing',
        params: {'who': token, 'beats': 8},
      );
      final canonical = FigureRenderer(contraTaxonomy).renderCanonical(figure);
      expect(canonical, contains(words), reason: token);
      final read = parseFigureLine(canonical, beats: 8);
      expect(read?.params['who'], token, reason: canonical);
    }
  });

  group('pasted codes, numbered role pairs and tags', () {
    test(
      'a pasted TB code reads by the dance, the words always as written',
      () {
        // Mutation caught: letting the app's own wording decide `TB`, which is
        // The Caller's Box's notation, not the app's.
        Object? pass2(FormationShape? shape) => parseFreeTextFigureEntry(
          'Hey 1/2 (PR;TBL;SRNR;TBL)',
          formationShape: shape,
        ).single.params['pass2'];
        expect(pass2(FormationShape.fourFaceFour), 'trailBuddies');
        expect(pass2(FormationShape.dupleImproper), 'shadows');
        expect(pass2(null), isNull);
        for (final shape in [null, FormationShape.dupleImproper]) {
          expect(
            parseFreeTextFigureEntry(
              'trail buddy swing',
              formationShape: shape,
            ).single.params['who'],
            'trailBuddies',
            reason: '$shape',
          );
        }
      },
    );

    test('an N5 role pair keeps its number, as N4 does', () {
      for (final line in [
        'N5 Men allemande left 1',
        'Men allemande left 1 [with N5]',
      ]) {
        final f = _one(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.params['who'], 'role1s', reason: line);
        expect(f.note, 'with N5', reason: line);
      }
    });

    test('an O or ON tag is kept as the note, as N2 is', () {
      for (final tag in ['O', 'ON']) {
        final f = _one('Partner swing ($tag)');
        expect(f.params['who'], 'partners', reason: tag);
        expect(f.note, tag, reason: tag);
      }
    });

    test('a TB tag is kept as the note where the formation names one', () {
      expect(
        _one('Partner swing (TB)', formation: FormationShape.fourFaceFour).note,
        'TB',
      );
      expect(
        _one(
          'Partner swing (TB)',
          formation: FormationShape.dupleImproper,
        ).note,
        'TB',
      );
    });

    test('N5 reads wherever N4 does', () {
      // `Neighbor 5`, a chain's `to neighbor N5`, and a `[with N5]` note on
      // the clause before a `;`.
      expect(_one('Neighbor 5 swing').params['who'], 'fifthNeighbors');
      final chain = _one('Ladies chain to neighbor N5');
      expect(chain.isCustom, isFalse);
      expect(chain.note, 'to neighbor n5');
      final star = _import('Star right 3/4; men turn around [with N5]');
      expect(star.map((f) => f.note), ['with N5', null]);
    });
  });

  // The broken-hey reader (S10) came from `main` after this change was
  // written; its end pairs read through `tcbPassPerson` like every other
  // pass list. Not corpus wording: the survey quoted no broken hey with
  // these ends.
  group('a broken hey whose ends are these relationships', () {
    for (final (code, ends) in const [
      ('OR', 'oppositeNeighbors'),
      ('ONR', 'oppositeNeighbors'),
      // Coverage, not a guard: the broken-hey reader read `N5` before.
      ('N5R', 'fifthNeighbors'),
    ]) {
      test('$code ends', () {
        final figures = _import(
          'Broken hey 1/2 (WL;$code;men allemande left 1)',
        );
        expect(figures.map((f) => f.move), ['hey', 'allemande']);
        expect(figures.first.params['pass2'], ends);
        expect(figures.first.params['meetTarget'], 'role1s');
        expect(figures.last.params['who'], 'role1s');
      });
    }

    test('TB ends read by the dance\'s formation', () {
      const line = 'Broken hey 1/2 (WL;TBR;men allemande left 1)';
      for (final (shape, ends) in const [
        (FormationShape.fourFaceFour, 'trailBuddies'),
        (FormationShape.threeFaceThree, 'trailBuddies'),
        (FormationShape.dupleImproper, 'shadows'),
      ]) {
        final figures = _import(line, formation: shape);
        expect(figures.map((f) => f.move), [
          'hey',
          'allemande',
        ], reason: '$shape');
        expect(figures.first.params['pass2'], ends, reason: '$shape');
      }
      expect(_one(line).isCustom, isTrue, reason: 'no formation');
    });

    // The ends alternate by the dancers each code names, not its spelling.
    test('two codes for one pair of ends do not alternate', () {
      for (final (line, shape) in const [
        ('Broken hey (WL;OR;ML;ONR;women allemande left 1)', null),
        ('Broken hey 1/2 (OL;WR;ONL;men allemande left 1)', null),
        ('Broken hey (WL;NR;ML;N1R;women allemande left 1)', null),
        (
          'Broken hey (WL;TBR;ML;SR;women allemande left 1)',
          FormationShape.dupleImproper,
        ),
      ]) {
        final figures = withDanceFormation(
          shape,
          () => parseFigureLines(line, beats: 12, frontEnd: tcbFigureFrontEnd),
        );
        expect(figures, hasLength(1), reason: '$line @ $shape');
        expect(figures.single.isCustom, isTrue, reason: '$line @ $shape');
      }
    });

    test('a trail buddy and a shadow alternate in a four-face-four dance', () {
      final figures = withDanceFormation(
        FormationShape.fourFaceFour,
        () => parseFigureLines(
          'Broken hey (WL;TBR;ML;SR;women allemande left 1)',
          beats: 12,
          frontEnd: tcbFigureFrontEnd,
        ),
      );
      expect(figures.map((f) => f.move), ['hey', 'allemande']);
      expect(figures.first.params['pass2'], 'trailBuddies');
    });
  });

  // The hall walk's facing line (#2911) came from `main` after this change
  // was written; its code reads through `tcbPassPerson` like every other.
  // Not corpus wording.
  group('a hall walk faces these relationships', () {
    const up = '(6) In a line of four, go up the hall (W2-M1-W1-M2)';
    Future<List<Figure>> hall(String? base, String facing) async => figuresOf(
      await _importDance(formationBase: base, figures: [up, facing]),
    );

    test('O and ON fold as the face ender', () async {
      for (final line in ['(2) Face O', '(2) Face ON']) {
        final figures = await hall('Four facing four', line);
        expect(figures, hasLength(1), reason: line);
        expect(figures.single.params['faceWhom'], 'oppositeNeighbors');
      }
    });

    test('TB folds by the dance\'s formation', () async {
      for (final (base, whom) in const [
        ('Four facing four', 'trailBuddies'),
        ('Three facing three', 'trailBuddies'),
        ('Duple Minor - Improper', 'shadows'),
      ]) {
        final figures = await hall(base, '(2) Face TB');
        expect(figures, hasLength(1), reason: base);
        expect(figures.single.params['faceWhom'], whom, reason: base);
      }
      // No formation stated, or one that classifies as `other`: TB names no
      // one, so the ender keeps the line's words as its note, as for any
      // facing that names no dancer (#2911).
      for (final base in const [null, 'Mystery shape']) {
        final figures = await hall(base, '(2) Face TB');
        expect(figures, hasLength(1), reason: '$base');
        expect(figures.single.params['ender'], 'face', reason: '$base');
        expect(figures.single.params.containsKey('faceWhom'), isFalse);
        expect(
          figures.single.note,
          'second role2, first role1, first role2, second role1; face TB',
          reason: '$base',
        );
      }
    });
  });

  // The grand chain (#2950) came from `main` after this change was written;
  // its `to <dancer>` target takes the same two-word series names as
  // chain's. Not corpus wording.
  group('a grand chain to these relationships', () {
    for (final (line, note) in const [
      ('Robins grand chain to opposite neighbor', 'to opposite neighbor'),
      ('Grand ladies chain to opposite neighbor', 'to opposite neighbor'),
      ('Robins grand chain to next neighbor', 'to next neighbor'),
      ('Robins grand chain to partner', 'to partner'),
    ]) {
      test(line, () {
        final f = _one(line);
        expect(f.move, 'grand_chain', reason: line);
        expect(f.note, note, reason: line);
      });
    }

    test('the target matches chain\'s', () {
      for (final target in ['opposite neighbor', 'next neighbor']) {
        expect(
          _one('Robins grand chain to $target').note,
          _one('Ladies chain to $target').note,
          reason: target,
        );
      }
    });
  });
}
