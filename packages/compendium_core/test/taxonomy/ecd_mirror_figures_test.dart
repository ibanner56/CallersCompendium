// Tests for the ECD half of #2829 (ECD taxonomy v2): a mirror shoulder round
// (`shoulder: mirror`, the token contra's shoulder round takes, with no
// `center`), and a turn single toward or away from the partner
// (`shoulder: towardPartner` / `awayFromPartner`). The maintainer's rulings
// of 12 December 2026 are on the issue.

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

final Taxonomy _ecd = shippedTaxonomies.forForm(DanceForm.ecd);
final FigureRenderer _renderer = FigureRenderer(_ecd);

/// [line] as an English dance's typed line reads it.
Figure _one(String line) {
  final figures = parseFreeTextFigureEntry(
    line,
    taxonomy: _ecd,
    formationShape: FormationShape.dupleMinor,
  );
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

Figure _f(String move, Map<String, Object?> params) =>
    testFigure(move: move, params: params);

/// A figure the ECD taxonomy must reject, built without the fixture check.
Figure _bad(String move, Map<String, Object?> params) => invalidTestFigure(
  move: move,
  params: params,
  reason: 'a value the move does not take, checked to be refused',
);

void main() {
  group('the taxonomy', () {
    test('a shoulder round takes a mirror shoulder, and only a shoulder '
        'round', () {
      expect(
        _ecd.validateFigure(_f('ecd_shoulder_round', {'shoulder': mirrorSide})),
        isEmpty,
      );
      // A hey keeps its sides only: the moves that take a mirror are the
      // ones the maintainer ruled on (see ecd_mirror_moves_test.dart).
      for (final move in ['ecd_hey_for_three']) {
        expect(
          _ecd.validateFigure(_bad(move, {'shoulder': mirrorSide})),
          isNotEmpty,
          reason: move,
        );
      }
      // ECD's mirror has no center: the param does not exist.
      expect(
        _ecd.moves['ecd_shoulder_round']!.params,
        isNot(contains('center')),
      );
      expect(
        _ecd.validateFigure(
          _bad('ecd_shoulder_round', {
            'shoulder': mirrorSide,
            'center': 'ones',
          }),
        ),
        isNotEmpty,
      );
    });

    test('a turn single takes toward and away from partner, and a shoulder '
        'round does not', () {
      for (final side in [ecdTowardPartner, ecdAwayFromPartner]) {
        expect(
          _ecd.validateFigure(_f('ecd_turn_single', {'shoulder': side})),
          isEmpty,
          reason: side,
        );
        expect(
          _ecd.validateFigure(_bad('ecd_shoulder_round', {'shoulder': side})),
          isNotEmpty,
          reason: side,
        );
      }
      // A turn single is not a mirror: it has no `mirror` shoulder.
      expect(
        _ecd.validateFigure(_bad('ecd_turn_single', {'shoulder': mirrorSide})),
        isNotEmpty,
      );
    });

    test('a mirror is its own opposite; toward and away from the partner '
        'oppose each other', () {
      expect(ParamOpposites.of(ParamKind.shoulder, mirrorSide), mirrorSide);
      // Each dancer turning by the other side turns the other way relative
      // to the partner.
      expect(
        ParamOpposites.of(ParamKind.shoulder, ecdTowardPartner),
        ecdAwayFromPartner,
      );
      expect(
        ParamOpposites.of(ParamKind.shoulder, ecdAwayFromPartner),
        ecdTowardPartner,
      );
      expect(ParamOpposites.of(ParamKind.shoulder, 'cloverleaf'), isNull);
    });

    test('the ECD mirror is kept apart from the contra center rules', () {
      expect(mirrorSideParamOf('ecd_shoulder_round'), 'shoulder');
      expect(mirrorSideParamOf('shoulder_round'), 'shoulder');
      expect(mirrorSideParamOf('ecd_turn_single'), isNull);
      final params = {'shoulder': mirrorSide};
      expect(readsAsMirror('ecd_shoulder_round', params), isTrue);
      expect(isMirrored('ecd_shoulder_round', params), isFalse);
      expect(
        hidesMirrorCenter('ecd_shoulder_round', 'center', params),
        isFalse,
      );
    });
  });

  group('the line reader', () {
    final cases = <(String, String, Map<String, Object?>, String?)>[
      ('mirror gypsy', 'ecd_shoulder_round', {'shoulder': mirrorSide}, null),
      (
        'partners mirror gypsy',
        'ecd_shoulder_round',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
        },
        null,
      ),
      (
        'partners mirror shoulder round once and a half',
        'ecd_shoulder_round',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
          'travel': 1.5,
        },
        null,
      ),
      (
        'partners shoulder round, men by the right, women by the left',
        'ecd_shoulder_round',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
        },
        'role1s by the right, role2s by the left',
      ),
      (
        'partners gypsy, women by the left shoulder, men by the right shoulder',
        'ecd_shoulder_round',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
        },
        'role2s by the left shoulder, role1s by the right shoulder',
      ),
      (
        'turn single away from partner',
        'ecd_turn_single',
        {'shoulder': ecdAwayFromPartner},
        null,
      ),
      (
        'turn single toward partner',
        'ecd_turn_single',
        {'shoulder': ecdTowardPartner},
        null,
      ),
      (
        'turn single towards your partner',
        'ecd_turn_single',
        {'shoulder': ecdTowardPartner},
        null,
      ),
      (
        'partners turn single away from each other',
        'ecd_turn_single',
        {
          'who': ['partners'],
          'shoulder': ecdAwayFromPartner,
        },
        null,
      ),
    ];
    for (final (line, move, params, note) in cases) {
      test(line, () {
        final f = parseEcdFigureLine(line);
        expect(f?.move, move);
        for (final MapEntry(:key, :value) in params.entries) {
          expect(f!.params[key], value, reason: key);
        }
        expect(f!.note, note);
      });
    }

    for (final line in [
      // The same side twice is not a mirror.
      'partners shoulder round, men by the right, women by the right',
      // A mirror and a side say two things.
      'mirror gypsy right',
      // Only a partner is turned toward or away from.
      'turn single away from neighbor',
      // One side, of whatever kind, per turn single.
      'cloverleaf turn single away from partner',
      'turn single right away from partner',
      // A set takes no mirror.
      'mirror set',
      // Each clause names one role, and the two clauses the two roles.
      'partners shoulder round, men by the right, men by the left',
      'gypsy, partners by the right, neighbors by the left',
      'ones gypsy, twos by the right, threes by the left',
      'partners gypsy, ones by the right, twos by the left',
      // "Each other" is the partner only for partners or one couple.
      'neighbors turn single toward each other',
      'corners turn single away from each other',
      'role1s turn single away from each other',
    ]) {
      test('not read: $line', () {
        expect(parseEcdFigureLine(line)?.move, 'custom');
      });
    }

    test('a couple\'s roles keep the line\'s words in the note', () {
      final f = parseEcdFigureLine(
        'partners gypsy, M1 by the right, W1 by the left',
      );
      expect(f?.params['shoulder'], mirrorSide);
      expect(f?.note, isNot(contains('Role')));
      expect(f?.note, contains('by the right'));
    });

    test('one couple turning away from each other is the partner', () {
      expect(
        parseEcdFigureLine(
          'ones turn single away from each other',
        )?.params['shoulder'],
        ecdAwayFromPartner,
      );
    });

    test('a mirror hey is still a mirror hey', () {
      expect(parseEcdFigureLine('mirror hey')?.move, 'ecd_mirror_hey');
    });

    test('typed entry reads them too', () {
      expect(_one('partners mirror gypsy').params['shoulder'], mirrorSide);
      expect(
        _one('turn single away from partner').params['shoulder'],
        ecdAwayFromPartner,
      );
    });
  });

  group('the display', () {
    final cases = <(Figure, String, String)>[
      (
        _f('ecd_shoulder_round', {
          'who': ['partners'],
          'shoulder': mirrorSide,
        }),
        'partner mirror shoulder round',
        'partners mirror shoulder round',
      ),
      (
        _f('ecd_shoulder_round', {'shoulder': mirrorSide, 'travel': 1.5}),
        'mirror shoulder round 1½',
        'mirror shoulder round 1½',
      ),
      (
        _f('ecd_turn_single', {'shoulder': ecdAwayFromPartner}),
        'turn single away from partner',
        'turn single away from partner',
      ),
      (
        _f('ecd_turn_single', {
          'who': ['ones'],
          'shoulder': ecdTowardPartner,
        }),
        'ones turn single toward partner',
        'ones turn single toward partner',
      ),
      (
        _f('ecd_turn_single', {
          'who': ['partners'],
          'shoulder': ecdAwayFromPartner,
        }),
        'partner turn single away from each other',
        'partners turn single away from each other',
      ),
      // With an end facing (#2861): the side and the facing each keep
      // their place.
      (
        _f('ecd_turn_single', {
          'who': ['partners'],
          'shoulder': ecdAwayFromPartner,
          'endFacing': ecdEndFacingDancer,
          ecdEndFacingWhomParam: 'partners',
        }),
        'partner turn single away from each other and face partner',
        'partners turn single away from each other and face partners',
      ),
      (
        _f('ecd_shoulder_round', {
          'who': ['partners'],
          'shoulder': mirrorSide,
          'endFacing': ecdEndFacingDancer,
          ecdEndFacingWhomParam: 'partners',
        }),
        'partner mirror shoulder round and face partner',
        'partners mirror shoulder round and face partners',
      ),
    ];
    for (final (figure, shown, canonical) in cases) {
      test(shown, () {
        expect(_renderer.render(figure, Dialect.canonical), shown);
        expect(_renderer.renderCanonical(figure), canonical);
        // The line the app shows reads back as the same figure.
        final back = parseEcdFigureLine(shown);
        expect(back?.move, figure.move, reason: shown);
        expect(back?.params['shoulder'], figure.params['shoulder']);
        expect(back?.params['endFacing'], figure.params['endFacing']);
        expect(
          back?.params[ecdEndFacingWhomParam],
          figure.params[ecdEndFacingWhomParam],
        );
      });
    }

    test('a dialect\'s own move name keeps the mirror', () {
      final dialect = Dialect.canonical.copyWith(
        moves: {'ecd_shoulder_round': 'gyre %S'},
      );
      expect(
        _renderer.render(
          _f('ecd_shoulder_round', {'shoulder': mirrorSide}),
          dialect,
        ),
        'mirror gyre',
      );
      // `%S` states no side for a turn single toward or away from the
      // partner: its own slot words it.
      final turned = Dialect.canonical.copyWith(
        moves: {'ecd_turn_single': '%S turn single'},
      );
      expect(
        _renderer.render(
          _f('ecd_turn_single', {'shoulder': ecdAwayFromPartner}),
          turned,
        ),
        'turn single away from partner',
      );
    });

    test(
      'a dialect wording that leaves out the move name keeps the mirror',
      () {
        final figure = _f('ecd_shoulder_round', {
          'who': ['neighbors'],
          'shoulder': mirrorSide,
        });
        final check = checkWording(
          '{who} gyre {shoulder}',
          _renderer.moveWordingVocabulary(
            'ecd_shoulder_round',
            Dialect.canonical,
          ),
        );
        expect(check.error, isNull);
        final line = _renderer.render(
          figure,
          Dialect.canonical.copyWith(
            moveWordings: {'ecd_shoulder_round': check.stored!},
          ),
        );
        // The wording would read "neighbor gyre": the default line instead.
        expect(line, contains('mirror shoulder round'));
      },
    );

    test('a "while" line keeps the mirror', () {
      final line = _renderer.render(
        Figure.modifier(
          figures: [
            _f('ecd_lead', {
              'who': ['ones'],
            }),
            _f('ecd_shoulder_round', {
              'who': ['neighbors'],
              'shoulder': mirrorSide,
            }),
          ],
          beats: 8,
        ),
        Dialect.canonical,
      );
      // As an English shoulder round reads there, not contra's "doing a"
      // (the maintainer's ruling of 13 December 2026).
      expect(
        line,
        'ones lead, neighbor turning mirror shoulder round',
        reason: line,
      );
    });

    test('a figure that is not mirrored keeps its canonical text', () {
      // Unchanged by v2's mirror: no figure stored earlier moves. (#2945
      // dropped the shoulder round's doubled "shoulder", which the v2
      // rebuild re-indexes.)
      expect(
        _renderer.renderCanonical(
          _f('ecd_shoulder_round', {
            'who': ['partners'],
            'shoulder': 'right',
          }),
        ),
        'partners right shoulder round',
      );
      expect(
        _renderer.renderCanonical(_f('ecd_turn_single', {'shoulder': 'left'})),
        'turn single left',
      );
      expect(
        _renderer.renderCanonical(
          _f('ecd_turn_single', {'shoulder': 'cloverleaf'}),
        ),
        'cloverleaf turn single',
      );
    });
  });

  group('what else reads them', () {
    test('a mirror and each side relative to the partner has its own '
        'snippet key', () {
      String? key(String move, Object side) =>
          figureSnippetSignature(_f(move, {'shoulder': side}), _ecd);
      expect({
        key('ecd_shoulder_round', 'right'),
        key('ecd_shoulder_round', mirrorSide),
      }, hasLength(2));
      expect({
        key('ecd_turn_single', 'right'),
        key('ecd_turn_single', ecdTowardPartner),
        key('ecd_turn_single', ecdAwayFromPartner),
      }, hasLength(3));
    });

    test('a contra mirror shoulder round has an ECD twin only without a '
        'split', () {
      final bare = shippedCounterparts.fullTwin(
        _f('shoulder_round', {'who': 'partners', 'shoulder': mirrorSide}),
        DanceForm.ecd,
      );
      expect(bare?.move, 'ecd_shoulder_round');
      expect(bare?.params['shoulder'], mirrorSide);
      // ECD holds no center, so a split has nowhere to go.
      expect(
        shippedCounterparts.fullTwin(
          _f('shoulder_round', {
            'who': 'neighbors',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'ones',
          }),
          DanceForm.ecd,
        ),
        isNull,
      );
    });
  });
}
