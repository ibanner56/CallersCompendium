// Tests for mirror siding, back to back, hand turns and arm turns (ECD
// taxonomy v2, after #2829): `mirror` in siding's and back to back's
// `shoulder` and in a hand or arm turn's `hand`, the token contra takes, with
// no `center`. The maintainer ruled on 13 December 2026 that these four
// carry a mirror, and that a set does not; the shape follows the 12
// December ruling for shoulder round.

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

final Taxonomy _ecd = shippedTaxonomies.forForm(DanceForm.ecd);
final FigureRenderer _renderer = FigureRenderer(_ecd);

Figure _f(String move, Map<String, Object?> params) =>
    testFigure(move: move, params: params);

/// A figure the ECD taxonomy must reject, built without the fixture check.
Figure _bad(String move, Map<String, Object?> params) => invalidTestFigure(
  move: move,
  params: params,
  reason: 'a value the move does not take, checked to be refused',
);

/// Each move that gained a mirror, with the param that holds it.
const _moves = {
  'ecd_siding': 'shoulder',
  'ecd_back_to_back': 'shoulder',
  'ecd_hand_turn': 'hand',
  'ecd_arm_turn': 'hand',
};

void main() {
  group('the taxonomy', () {
    for (final MapEntry(key: move, value: side) in _moves.entries) {
      test('$move takes a mirror $side, with no center', () {
        expect(_ecd.validateFigure(_f(move, {side: mirrorSide})), isEmpty);
        expect(_ecd.moves[move]!.params, isNot(contains(mirrorCenterParam)));
        expect(mirrorSideParamOf(move), side);
        final params = {side: mirrorSide};
        expect(readsAsMirror(move, params), isTrue);
        // Kept apart from contra's center rules.
        expect(isMirrored(move, params), isFalse);
        expect(hidesMirrorCenter(move, mirrorCenterParam, params), isFalse);
        // A mirror is its own opposite, as in contra.
        expect(
          ParamOpposites.of(_ecd.moves[move]!.params[side]!.kind, mirrorSide),
          mirrorSide,
        );
      });
    }

    test('a set, a two-hand turn and a balance take no mirror', () {
      // The maintainer dropped the mirror set on 13 December 2026: no
      // candidate in the dances reviewed.
      expect(
        _ecd.validateFigure(_bad('ecd_set', {'direction': mirrorSide})),
        isNotEmpty,
      );
      expect(_ecd.moves['ecd_two_hand_turn']!.params, isNot(contains('hand')));
      expect(
        _ecd.validateFigure(_bad('ecd_balance', {'hand': mirrorSide})),
        isNotEmpty,
      );
      expect(mirrorSideParamOf('ecd_set'), isNull);
    });
  });

  group('the line reader', () {
    final read = <String, (String, Map<String, Object?>, String?)>{
      'neighbors mirror siding': (
        'ecd_siding',
        {
          'who': ['neighbors'],
          'shoulder': mirrorSide,
        },
        null,
      ),
      'partners swirly mirror siding': (
        'ecd_siding',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
          'style': 'swirly',
        },
        null,
      ),
      'partners mirror back to back': (
        'ecd_back_to_back',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
        },
        null,
      ),
      'neighbors mirror back to back once and a half': (
        'ecd_back_to_back',
        {
          'who': ['neighbors'],
          'shoulder': mirrorSide,
          'travel': 1.5,
        },
        null,
      ),
      // A bare `mirror turn` is by one hand each: a two-hand turn has no
      // side to mirror.
      'neighbors mirror turn': (
        'ecd_hand_turn',
        {
          'who': ['neighbors'],
          'hand': mirrorSide,
        },
        null,
      ),
      'neighbors mirror turn once and a half': (
        'ecd_hand_turn',
        {
          'who': ['neighbors'],
          'hand': mirrorSide,
          'travel': 1.5,
        },
        null,
      ),
      'neighbors mirror hand turn': (
        'ecd_hand_turn',
        {
          'who': ['neighbors'],
          'hand': mirrorSide,
        },
        null,
      ),
      'neighbors mirror handy hand turn': (
        'ecd_hand_turn',
        {
          'who': ['neighbors'],
          'hand': mirrorSide,
        },
        null,
      ),
      'partners mirror arm': (
        'ecd_arm_turn',
        {
          'who': ['partners'],
          'hand': mirrorSide,
        },
        null,
      ),
      // A turn's end facing after it, even where `turn and face` would
      // otherwise start a facing step.
      'neighbors mirror turn and face up': (
        'ecd_hand_turn',
        {
          'who': ['neighbors'],
          'hand': mirrorSide,
          'endFacing': 'up',
        },
        null,
      ),
      'neighbors mirror handy hand turn to face up': (
        'ecd_hand_turn',
        {
          'who': ['neighbors'],
          'hand': mirrorSide,
          'endFacing': 'up',
        },
        null,
      ),
      // The style may come between the mirror and the siding.
      'partners mirror swirly siding': (
        'ecd_siding',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
          'style': 'swirly',
        },
        null,
      ),
      'partners mirror arm turn and face up': (
        'ecd_arm_turn',
        {
          'who': ['partners'],
          'hand': mirrorSide,
          'endFacing': 'up',
        },
        null,
      ),
      // Each role's side named after a shoulder move: a mirror whose note
      // keeps which role takes which side, as for shoulder round.
      'partners siding, men by the right, women by the left': (
        'ecd_siding',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
        },
        'role1s by the right, role2s by the left',
      ),
      'partners back to back, women by the left, men by the right': (
        'ecd_back_to_back',
        {
          'who': ['partners'],
          'shoulder': mirrorSide,
        },
        'role2s by the left, role1s by the right',
      ),
    };
    for (final MapEntry(key: line, value: (move, params, note))
        in read.entries) {
      test(line, () {
        final f = parseEcdFigureLine(line);
        expect(f?.move, move, reason: line);
        expect(f?.params, params);
        expect(f?.note, note);
      });
    }

    for (final line in [
      // A mirror beside a stated side.
      'partners mirror arm right',
      'partners mirror siding by the right',
      'partners arm right, men by the right, women by the left',
      // A hand or arm turn's mirror is two pairs by opposite hands, which
      // each role's hand in one pair does not say.
      'partners turn, men by the right, women by the left',
      'partners arm, men by the left, women by the right',
      // Not a turn: a mirror turn single or turn alone stays unread.
      'mirror turn single',
      'mirror turn alone',
      // Two hands have no side to mirror.
      'partners mirror two hand turn',
      // The same side for both roles is no mirror.
      'partners siding, men by the right, women by the right',
      // A set takes no mirror.
      'mirror set',
      'partners set, men to the right, women to the left',
    ]) {
      test('not read: $line', () {
        expect(parseEcdFigureLine(line)?.move, 'custom');
      });
    }

    test('a turn that names no hand is still not read', () {
      // Unchanged: only the mirror says which turn a bare `turn` is.
      expect(parseEcdFigureLine('neighbors turn')?.move, 'custom');
    });
  });

  group('the display', () {
    final cases = <(Figure, String, String)>[
      (
        _f('ecd_siding', {
          'who': ['neighbors'],
          'shoulder': mirrorSide,
        }),
        'neighbor mirror siding',
        'neighbors mirror siding',
      ),
      (
        _f('ecd_back_to_back', {
          'who': ['partners'],
          'shoulder': mirrorSide,
          'travel': 1.5,
        }),
        'partner mirror back-to-back 1½',
        'partners mirror back-to-back 1½',
      ),
      (
        _f('ecd_hand_turn', {
          'who': ['neighbors'],
          'hand': mirrorSide,
          'travel': 1.5,
        }),
        'neighbor mirror hand turn 1½',
        'neighbors mirror hand turn 1½',
      ),
      // Arm turn's line has no move name to put the word before, so the
      // ECD template says it ("mirror arm").
      (
        _f('ecd_arm_turn', {
          'who': ['partners'],
          'hand': mirrorSide,
        }),
        'partner mirror arm',
        'partners mirror arm',
      ),
    ];
    for (final (figure, shown, canonical) in cases) {
      test(shown, () {
        expect(_renderer.render(figure, Dialect.canonical), shown);
        expect(_renderer.renderCanonical(figure), canonical);
        // The line the app shows reads back as the same figure.
        final back = parseEcdFigureLine(shown);
        expect(back?.move, figure.move, reason: shown);
        expect(back?.params, figure.params);
      });
    }

    test('a "while" line keeps the mirror', () {
      for (final (move, side, words) in [
        // Each says its mirror after the movement's own verb, not contra's
        // "doing a" (the maintainer's ruling of 13 December 2026).
        (
          'ecd_siding',
          'shoulder',
          'neighbor straight siding by mirror shoulders',
        ),
        ('ecd_hand_turn', 'hand', 'neighbor turning by mirror hands'),
        ('ecd_arm_turn', 'hand', 'neighbor turning by mirror arms'),
      ]) {
        final line = _renderer.render(
          Figure.modifier(
            figures: [
              _f('ecd_lead', {
                'who': ['ones'],
              }),
              _f(move, {
                'who': ['neighbors'],
                side: mirrorSide,
                if (move == 'ecd_siding') 'style': 'straight',
              }),
            ],
            beats: 8,
          ),
          Dialect.canonical,
        );
        expect(line, 'ones lead, $words', reason: line);
      }
    });

    test('under a dialect\'s wording for the movement, a "while" line reads '
        'as with none', () {
      // The seed wording, a word added, and one that leaves the move name out
      // (the default line reads instead): the name takes its movement's
      // rule, never contra's "doing a".
      for (final (move, side, wording, words) in [
        ('ecd_hand_turn', 'hand', null, 'neighbor turning by mirror hands'),
        (
          'ecd_hand_turn',
          'hand',
          '{who} turn by the {hand}',
          'neighbor turning by mirror hands',
        ),
        (
          'ecd_back_to_back',
          'shoulder',
          null,
          'neighbor with a mirror back-to-back',
        ),
        (
          'ecd_shoulder_round',
          'shoulder',
          null,
          'neighbor turning mirror shoulder round',
        ),
        ('ecd_siding', 'shoulder', null, 'neighbor siding by mirror shoulders'),
        // An arm turn's line names no move, under a wording too.
        ('ecd_arm_turn', 'hand', null, 'neighbor turning by mirror arms'),
        (
          'ecd_arm_turn',
          'hand',
          '{who} {move}',
          'neighbor turning by mirror arms',
        ),
      ]) {
        // The seed with a word added: unedited it is no wording (#2996).
        final stored = checkWording(
          wording ?? '${_renderer.moveWordingTemplate(move)!} indeed',
          _renderer.moveWordingVocabulary(move, Dialect.canonical),
        ).stored!;
        final line = _renderer.render(
          Figure.modifier(
            figures: [
              _f('ecd_lead', {
                'who': ['ones'],
              }),
              _f(move, {
                'who': ['neighbors'],
                side: mirrorSide,
              }),
            ],
            beats: 8,
          ),
          Dialect.canonical.copyWith(moveWordings: {move: stored}),
        );
        expect(
          line,
          'ones lead, $words${wording == null && move != 'ecd_arm_turn' ? ' indeed' : ''}',
          reason: '$move $wording',
        );
      }
    });

    test('under a dialect\'s own name, a "while" line reads "turning"', () {
      // The movement's rule does not know the dialect's name, so the general
      // one words it: "turning", never contra's "doing a"; a siding, a
      // gerund already, as named. (An arm turn's line shows no name for
      // the move, a dialect's or its own.)
      for (final (move, side, name, words) in [
        ('ecd_hand_turn', 'hand', 'wheel', 'neighbor turning mirror wheel'),
        ('ecd_siding', 'shoulder', 'side', 'neighbor mirror side'),
      ]) {
        final line = _renderer.render(
          Figure.modifier(
            figures: [
              _f('ecd_lead', {
                'who': ['ones'],
              }),
              _f(move, {
                'who': ['neighbors'],
                side: mirrorSide,
              }),
            ],
            beats: 8,
          ),
          Dialect.canonical.copyWith(moves: {move: name}),
        );
        expect(line, 'ones lead, $words', reason: line);
      }
    });

    test('a figure that is not mirrored keeps its canonical text', () {
      // Unchanged from before the mirror: no figure stored earlier moves.
      String canonical(String move, Map<String, Object?> params) =>
          _renderer.renderCanonical(_f(move, params));
      expect(
        canonical('ecd_siding', {
          'who': ['partners'],
          'shoulder': 'right',
        }),
        'partners right-shoulder siding',
      );
      expect(
        canonical('ecd_back_to_back', {'shoulder': 'left'}),
        'left-shoulder back-to-back',
      );
      expect(
        canonical('ecd_hand_turn', {
          'who': ['neighbors'],
          'hand': 'right',
        }),
        'neighbors right-hand turn',
      );
      expect(
        canonical('ecd_arm_turn', {
          'who': ['partners'],
          'hand': 'left',
        }),
        'partners arm left',
      );
    });
  });

  group('what else reads them', () {
    test('a mirror has its own snippet key', () {
      for (final MapEntry(key: move, value: side) in _moves.entries) {
        String? key(Object value) =>
            figureSnippetSignature(_f(move, {side: value}), _ecd);
        expect({key('right'), key(mirrorSide)}, hasLength(2), reason: move);
      }
    });

    test('a contra mirror allemande and do-si-do have ECD twins only '
        'without a split', () {
      for (final (contra, side, ecd) in [
        ('allemande', 'hand', 'ecd_hand_turn'),
        ('do_si_do', 'shoulder', 'ecd_back_to_back'),
      ]) {
        final bare = shippedCounterparts.fullTwin(
          _f(contra, {'who': 'neighbors', side: mirrorSide}),
          DanceForm.ecd,
        );
        expect(bare?.move, ecd, reason: contra);
        expect(bare?.params[side], mirrorSide, reason: contra);
        expect(
          shippedCounterparts.fullTwin(
            _f(contra, {
              'who': 'neighbors',
              side: mirrorSide,
              mirrorCenterParam: 'ones',
            }),
            DanceForm.ecd,
          ),
          isNull,
          reason: contra,
        );
      }
    });
  });
}
