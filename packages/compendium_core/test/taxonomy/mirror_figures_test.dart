import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// Mirror figures (taxonomy v41, #2829): a `mirror` value of each move's side
/// param (the maintainer's ruling, 2026-12-12) and a `center` naming the pair
/// that splits the other, with the split pair derived, never stored.
void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);

  Figure tcb(String line) =>
      parseFigureLines(line, frontEnd: tcbFigureFrontEnd).single;

  group('taxonomy', () {
    test('the six moves, each with the param that takes the mirror', () {
      expect(mirrorSideParams, {
        'allemande': 'hand',
        'do_si_do': 'shoulder',
        'pass_through': 'shoulder',
        'shoulder_round': 'shoulder',
        'mad_robin': 'direction',
        'pull_by': 'hand',
      });
    });

    for (final MapEntry(key: move, value: side) in mirrorSideParams.entries) {
      test('$move.$side admits mirror and keeps its kind', () {
        final spec = tax.moves[move]!.params[side]!;
        expect(spec.validate(mirrorSide), isTrue);
        expect(spec.kind, isNot(ParamKind.choice));
        // The values it held before still validate, and nothing else does.
        expect(spec.validate('sideways'), isFalse);
      });

      test('$move.center names only a pair with an inverse', () {
        final spec = tax.moves[move]!.params[mirrorCenterParam]!;
        expect(spec.kind, ParamKind.dancerSet);
        expect(spec.defaultValue, ParamVocab.unspecified);
        expect(spec.choices, [
          ...ParamVocab.pairInverse.keys,
          ParamVocab.unspecified,
        ]);
      });
    }

    test('the version is 41', () => expect(contraTaxonomyVersion, 41));

    test('the split pair is the center\'s inverse', () {
      expect(mirrorSplit({mirrorCenterParam: 'ones'}), (
        center: 'ones',
        split: 'twos',
      ));
      expect(mirrorSplit({mirrorCenterParam: 'role2s'}), (
        center: 'role2s',
        split: 'role1s',
      ));
      expect(mirrorSplit({mirrorCenterParam: 'threes'}), isNull);
      expect(mirrorSplit({}), isNull);
    });

    test('a mirror is its own opposite', () {
      expect(ParamOpposites.of(ParamKind.handedness, mirrorSide), mirrorSide);
      expect(ParamOpposites.of(ParamKind.shoulder, mirrorSide), mirrorSide);
      expect(
        ParamOpposites.of(ParamKind.spinDirection, mirrorSide),
        mirrorSide,
      );
    });
  });

  group('stored only while stated', () {
    test('a new figure seeds no center', () {
      for (final move in mirrorSideParams.keys) {
        expect(
          tax.entryParams(move).containsKey(mirrorCenterParam),
          isFalse,
          reason: move,
        );
      }
    });

    test('dropUnstatedParams keeps a center only on a mirrored figure', () {
      final mirrored = {'hand': mirrorSide, mirrorCenterParam: 'ones'};
      tax.dropUnstatedParams('allemande', mirrored);
      expect(mirrored[mirrorCenterParam], 'ones');

      final plain = {'hand': 'right', mirrorCenterParam: 'ones'};
      tax.dropUnstatedParams('allemande', plain);
      expect(plain.containsKey(mirrorCenterParam), isFalse);

      final unstated = {
        'hand': mirrorSide,
        mirrorCenterParam: ParamVocab.unspecified,
      };
      tax.dropUnstatedParams('allemande', unstated);
      expect(unstated.containsKey(mirrorCenterParam), isFalse);
    });

    test('another move\'s own center is untouched', () {
      final waves = {'center': 'role1s'};
      tax.dropUnstatedParams('form_short_waves', waves);
      expect(waves['center'], 'role1s');
    });

    String change(
      String move,
      Map<String, Object?> params,
      String key,
      Object? value,
    ) => applyParamChange(
      tax,
      move: move,
      params: params,
      key: key,
      value: value,
      beatsTouched: false,
      aggressiveBeats: false,
    );

    test('a center set on a figure that is not mirrored is not stored', () {
      // A compound's bound `center` reaches here: a figure that is not
      // mirrored must not carry a key a taxonomy v40 peer rejects.
      final params = <String, Object?>{'who': 'neighbors', 'hand': 'right'};
      change('allemande', params, mirrorCenterParam, 'ones');
      expect(params.containsKey(mirrorCenterParam), isFalse);
      final mirrored = <String, Object?>{'hand': mirrorSide};
      change('allemande', mirrored, mirrorCenterParam, 'ones');
      expect(mirrored[mirrorCenterParam], 'ones');
    });

    test('leaving the mirror drops the center', () {
      final params = <String, Object?>{
        'who': 'neighbors',
        'shoulder': mirrorSide,
        mirrorCenterParam: 'ones',
        'beats': 8,
      };
      change('do_si_do', params, 'shoulder', 'right');
      expect(params.containsKey(mirrorCenterParam), isFalse);
      expect(params['shoulder'], 'right');
    });

    test('clearing the center removes the key', () {
      final params = <String, Object?>{
        'hand': mirrorSide,
        mirrorCenterParam: 'ones',
        'beats': 8,
      };
      change('allemande', params, mirrorCenterParam, ParamVocab.unspecified);
      expect(params.containsKey(mirrorCenterParam), isFalse);
      expect(params['hand'], mirrorSide);
    });

    test('a seesaw made a mirror becomes a mirror dosido', () {
      final params = <String, Object?>{'shoulder': 'left', 'beats': 8};
      final move = change('see_saw', params, 'shoulder', mirrorSide);
      expect(move, 'do_si_do');
      expect(params['shoulder'], mirrorSide);
    });

    test('the editor shows the center only on a mirrored figure', () {
      expect(hidesMirrorCenter('allemande', mirrorCenterParam, {}), isTrue);
      expect(
        hidesMirrorCenter('allemande', mirrorCenterParam, {'hand': mirrorSide}),
        isFalse,
      );
      expect(
        hidesMirrorCenter('form_short_waves', 'center', const {}),
        isFalse,
      );
      expect(hidesMirrorCenter('allemande', 'hand', const {}), isFalse);
    });
  });

  group('rendering', () {
    final cases = <(Figure, String, String)>[
      (
        testFigure(
          move: 'allemande',
          params: {
            'who': 'neighbors',
            'hand': mirrorSide,
            'travel': 1.5,
            mirrorCenterParam: 'ones',
          },
        ),
        'neighbors mirror allemande 1½ ones split twos',
        'neighbor mirror allemande 1½, ones split twos',
      ),
      (
        testFigure(
          move: 'do_si_do',
          params: {
            'who': 'neighbors',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        'neighbors mirror dosido once ones split twos',
        'neighbor mirror dosido once, ones split twos',
      ),
      (
        testFigure(
          move: 'pass_through',
          params: {
            'who': 'neighbors',
            'where': 'along',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        'neighbors mirror pass through along ones split twos',
        'neighbor mirror pass through, ones split twos',
      ),
      (
        testFigure(
          move: 'shoulder_round',
          params: {
            'who': 'nextNeighbors',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        'next neighbors mirror shoulder round once ones split twos',
        'second neighbor mirror shoulder round once, ones split twos',
      ),
      (
        testFigure(
          move: 'mad_robin',
          params: {
            'who': ParamVocab.unspecified,
            'direction': mirrorSide,
            'whom': 'neighbors',
            mirrorCenterParam: 'twos',
          },
        ),
        'mirror mad robin once neighbors twos split ones',
        'mirror mad robin around neighbor, twos split ones',
      ),
      (
        testFigure(
          move: 'pull_by',
          params: {
            'who': 'neighbors',
            'hand': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        'neighbors mirror pull by ones split twos',
        'neighbor mirror pull by, ones split twos',
      ),
    ];
    for (final (figure, canonical, display) in cases) {
      test('${figure.move}: canonical and display', () {
        expect(renderer.renderCanonical(figure), canonical);
        expect(renderer.render(figure, Dialect.canonical), display);
      });
    }

    test('a mirror with no center reads without a split', () {
      final figure = testFigure(
        move: 'allemande',
        params: {'who': 'partners', 'hand': mirrorSide, 'travel': 1.0},
      );
      expect(
        renderer.render(figure, Dialect.canonical),
        'partner mirror '
        'allemande once',
      );
    });

    test('a mirror and a plain figure never share canonical text', () {
      for (final MapEntry(key: move, value: side) in mirrorSideParams.entries) {
        // A real side for each move: mad robin turns, the others name a
        // hand or shoulder.
        final real = side == 'direction' ? 'clockwise' : 'right';
        final plain = testFigure(move: move, params: {side: real});
        final mirrored = testFigure(move: move, params: {side: mirrorSide});
        expect(
          renderer.renderCanonical(mirrored),
          isNot(renderer.renderCanonical(plain)),
          reason: move,
        );
      }
    });

    test('a center on a figure that is not mirrored changes nothing', () {
      // Canonical text is the dedupe key: a stray center must not move it.
      for (final move in mirrorSideParams.keys) {
        final plain = testFigure(move: move);
        final stray = testFigure(
          move: move,
          params: const {mirrorCenterParam: 'ones'},
        );
        expect(
          renderer.renderCanonical(stray),
          renderer.renderCanonical(plain),
          reason: move,
        );
        expect(
          renderer.render(stray, Dialect.canonical),
          renderer.render(plain, Dialect.canonical),
          reason: move,
        );
      }
    });

    test('a built-in side name is skipped for a mirror', () {
      final figure = testFigure(
        move: 'pass_by',
        params: const {'shoulder': mirrorSide},
      );
      expect(
        renderer.render(figure, Dialect.canonical),
        isNot(contains('shoulders')),
      );
    });
  });

  group("The Caller's Box", () {
    final lines = <String, Map<String, Object?>>{
      'Neighbor mirror allemande 1 & 1/2 (ones split twos)': {
        'move': 'allemande',
        'hand': mirrorSide,
        'who': 'neighbors',
        'travel': 1.5,
      },
      'Neighbor mirror do-si-do (ones split twos)': {
        'move': 'do_si_do',
        'shoulder': mirrorSide,
        'who': 'neighbors',
      },
      'Neighbor mirror pass through along (ones split twos)': {
        'move': 'pass_through',
        'shoulder': mirrorSide,
        'who': 'neighbors',
        'where': 'along',
      },
      'N2 neighbor mirror shoulder round 1 (ones split twos)': {
        'move': 'shoulder_round',
        'shoulder': mirrorSide,
        'who': 'nextNeighbors',
      },
      'Mirror mad robin around neighbor (twos split ones)': {
        'move': 'mad_robin',
        'direction': mirrorSide,
        'whom': 'neighbors',
      },
      'Neighbor mirror pull by (ones split twos)': {
        'move': 'pull_by',
        'hand': mirrorSide,
        'who': 'neighbors',
      },
    };
    for (final MapEntry(key: line, value: want) in lines.entries) {
      test(line, () {
        final figure = tcb(line);
        expect(figure.move, want['move']);
        for (final MapEntry(:key, :value) in want.entries) {
          if (key == 'move') continue;
          expect(figure.params[key], value, reason: key);
        }
        expect(
          figure.params[mirrorCenterParam],
          line.contains('(twos split') ? 'twos' : 'ones',
        );
        expect(figure.note, isNull);
        expect(tax.validateFigure(figure), isEmpty);
      });
    }

    test('women split men is the role2s splitting the role1s', () {
      final figure = tcb('Neighbor mirror allemande 1 (women split men)');
      expect(figure.params[mirrorCenterParam], 'role2s');
    });

    test('a split whose pairs are not inverses stays custom', () {
      expect(
        tcb('Neighbor mirror allemande 1 (ones split threes)').isCustom,
        isTrue,
      );
    });

    test('a mirror that states a side stays custom', () {
      expect(
        tcb('Neighbor mirror allemande left 1 (ones split twos)').isCustom,
        isTrue,
      );
      expect(tcb('Neighbor mirror see saw').isCustom, isTrue);
      expect(
        tcb('Mirror mad robin clockwise around neighbor').isCustom,
        isTrue,
      );
    });

    test('every other annotation is kept as the note', () {
      final hands = tcb(
        'Partner mirror allemande 1 (Ones R, Twos L, Threes R, Fours L)',
      );
      expect(hands.params['hand'], mirrorSide);
      expect(hands.params.containsKey(mirrorCenterParam), isFalse);
      expect(hands.note, 'Ones R, Twos L, Threes R, Fours L');

      final toBegin = tcb(
        'Neighbor mirror allemande 1 (twos split ones to '
        'begin)',
      );
      expect(toBegin.params.containsKey(mirrorCenterParam), isFalse);
      expect(toBegin.note, 'twos split ones to begin');
    });

    test('a plain pass through still reads no subject', () {
      expect(tcb('Neighbor pass through along').isCustom, isTrue);
    });

    test('a mirror gate is read as before', () {
      final gate = tcb('Neighbor mirror gate 3/4 (twos forward)');
      expect(gate.move, 'gate');
      expect(gate.params['direction'], mirrorSide);
      expect(gate.params['whom'], 'twos');
    });
  });

  group('round trip', () {
    test('a displayed mirror figure reads back as itself', () {
      final figures = [
        testFigure(
          move: 'allemande',
          params: {
            'who': 'neighbors',
            'hand': mirrorSide,
            'travel': 1.5,
            mirrorCenterParam: 'ones',
          },
        ),
        testFigure(
          move: 'do_si_do',
          params: {
            'who': 'neighbors',
            'shoulder': mirrorSide,
            'travel': 1.0,
            mirrorCenterParam: 'role2s',
          },
        ),
        testFigure(
          move: 'mad_robin',
          params: {
            'who': ParamVocab.unspecified,
            'direction': mirrorSide,
            'whom': 'neighbors',
            mirrorCenterParam: 'twos',
          },
        ),
        testFigure(
          move: 'pull_by',
          params: {
            'who': 'neighbors',
            'hand': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        testFigure(
          move: 'pass_through',
          params: {
            'who': 'neighbors',
            'where': 'along',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        testFigure(
          move: 'shoulder_round',
          params: {
            'who': 'nextNeighbors',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'twos',
          },
        ),
        // The alias the editor offers a mirror on, and its bare form.
        testFigure(
          move: 'pass_by',
          params: {
            'who': 'neighbors',
            'shoulder': mirrorSide,
            mirrorCenterParam: 'ones',
          },
        ),
        testFigure(
          move: 'pass_by',
          params: {'who': 'neighbors', 'shoulder': mirrorSide},
        ),
        // A center of more than one word on each side of `split`.
        testFigure(
          move: 'allemande',
          params: {
            'who': 'neighbors',
            'hand': mirrorSide,
            'travel': 1.5,
            mirrorCenterParam: 'firstCorners',
          },
        ),
        testFigure(
          move: 'do_si_do',
          params: {
            'who': 'neighbors',
            'shoulder': mirrorSide,
            'travel': 1.0,
            mirrorCenterParam: 'secondCorners',
          },
        ),
      ];
      for (final dialect in Dialect.presets) {
        for (final figure in figures) {
          final text = renderer.render(figure, dialect);
          final back = parseFreeTextFigureEntry(text, dialect: dialect);
          expect(back, hasLength(1), reason: text);
          expect(
            renderer.render(back.single, dialect),
            text,
            reason: '${dialect.name}: $text',
          );
          expect(
            back.single.params[mirrorCenterParam],
            figure.params[mirrorCenterParam],
            reason: text,
          );
        }
      }
    });
  });

  group('what else reads a mirror', () {
    test('a mirror figure has its own snippet key, and so does its center', () {
      String? key(String move, Map<String, Object?> params) =>
          figureSnippetSignature(testFigure(move: move, params: params), tax);
      for (final MapEntry(key: move, value: side) in mirrorSideParams.entries) {
        final real = side == 'direction' ? 'clockwise' : 'right';
        final plain = key(move, {side: real});
        final bare = key(move, {side: mirrorSide});
        final ones = key(move, {side: mirrorSide, mirrorCenterParam: 'ones'});
        final twos = key(move, {side: mirrorSide, mirrorCenterParam: 'twos'});
        expect({plain, bare, ones, twos}, hasLength(4), reason: move);
        // A stray center on a plain figure leaves its key alone.
        expect(
          key(move, {side: real, mirrorCenterParam: 'ones'}),
          plain,
          reason: move,
        );
      }
    });

    test('a "while" line keeps the mirror', () {
      final swing = testFigure(move: 'swing', params: {'who': 'partners'});
      for (final MapEntry(key: move, value: side) in mirrorSideParams.entries) {
        final line = renderer.render(
          Figure.modifier(
            figures: [
              swing,
              testFigure(
                move: move,
                params: {
                  'who': 'neighbors',
                  side: mirrorSide,
                  mirrorCenterParam: 'ones',
                },
              ),
            ],
            beats: 8,
          ),
          Dialect.canonical,
        );
        expect(line, contains('doing a mirror '), reason: line);
        expect(line, endsWith(', ones split twos'), reason: line);
      }
    });

    group('a dialect wording', () {
      final figure = testFigure(
        move: 'allemande',
        params: {
          'who': 'neighbors',
          'hand': mirrorSide,
          'travel': 1.5,
          mirrorCenterParam: 'ones',
        },
      );
      // Stored as the dialect editor stores it, so a condition reads.
      String withWording(Figure f, String wording) {
        final check = checkWording(
          wording,
          renderer.moveWordingVocabulary('allemande', Dialect.canonical),
        );
        expect(check.error, isNull, reason: '$wording: ${check.error}');
        return renderer.render(
          f,
          Dialect.canonical.copyWith(
            moveWordings: {'allemande': check.stored!},
          ),
        );
      }

      test('offers the split as an optional {center} slot', () {
        for (final move in [...mirrorSideParams.keys, 'pass_by', 'see_saw']) {
          expect(
            renderer.moveWordingSlots(move),
            contains(mirrorCenterParam),
            reason: move,
          );
          expect(
            renderer.isOptionalMoveWordingSlot(move, mirrorCenterParam),
            isTrue,
            reason: move,
          );
        }
        // A wording saved before v41 is not made incomplete by it.
        expect(
          renderer.moveWordingErrorMissingSlots(
            'allemande',
            '{who} {move} {hand} {travel}',
          ),
          isEmpty,
        );
        // Another move's own `center` is not a mirror's.
        expect(
          renderer.isOptionalMoveWordingSlot('form_short_waves', 'center'),
          isFalse,
        );
      });

      test('places the split where {center} stands', () {
        expect(
          withWording(figure, '{who} {move} {travel} ({center})'),
          'neighbor mirror allemande 1½ (ones split twos)',
        );
      });

      test('without {center}, shows the split after a comma', () {
        // Words the default line lacks, so the wording is shown to be used.
        expect(
          withWording(figure, '{who} {move} {travel} smoothly'),
          'neighbor mirror allemande 1½ smoothly, ones split twos',
        );
      });

      test('a {center} in a branch that does not apply places nothing, so '
          'the split follows after a comma', () {
        final twos = testFigure(
          move: 'allemande',
          params: {...figure.params, mirrorCenterParam: 'twos'},
        );
        expect(
          withWording(
            twos,
            '[if center is ones then {who} {move} {travel} '
            '(ones in the middle, {center}) else {who} {move} {travel}]',
          ),
          'neighbor mirror allemande 1½, twos split ones',
        );
        expect(
          withWording(
            figure,
            '{who} {move} {hand} {travel}[if hand is left then  ({center})]',
          ),
          'neighbor mirror allemande 1½, ones split twos',
        );
      });

      test('a {move} in a branch that does not apply loses the mirror, so '
          'the default line reads', () {
        expect(
          withWording(
            figure,
            '[if hand is left then {who} {move} left {travel} '
            'else {who} turn by the {hand} {travel}]',
          ),
          'neighbor mirror allemande 1½, ones split twos',
        );
      });

      test('without {move}, is not used for a mirror figure', () {
        // Its side slot is empty for a mirror, so it would lose the mirror.
        const sided = '{who} turn by the {hand} {travel}';
        expect(
          withWording(figure, sided),
          'neighbor mirror allemande 1½, ones split twos',
        );
        expect(
          withWording(
            testFigure(
              move: 'allemande',
              params: {'who': 'neighbors', 'hand': 'left', 'travel': 1.5},
            ),
            sided,
          ),
          'neighbor turn by the left 1½',
        );
      });

      test('a figure that is not mirrored leaves {center} empty', () {
        final plain = testFigure(
          move: 'allemande',
          params: {'who': 'neighbors', 'hand': 'left', 'travel': 1.5},
        );
        // Words the default line lacks, so the wording is shown to be used.
        expect(
          withWording(plain, '{who} {move} {hand} {travel} smoothly{center}'),
          'neighbor allemande left 1½ smoothly',
        );
      });

      test('a dialect move name with doubled spaces still counts as shown', () {
        final dialect = Dialect.canonical.copyWith(
          moves: {'allemande': 'turn  around'},
          moveWordings: {
            'allemande': '{who} {move} {travel} smoothly ({center})',
          },
        );
        expect(
          renderer.render(figure, dialect),
          'neighbor mirror turn around 1½ smoothly (ones split twos)',
        );
      });

      test('set aside, the summary keeps the default line\'s balance', () {
        final balanced = testFigure(
          move: 'pull_by',
          params: {
            'who': 'neighbors',
            'hand': mirrorSide,
            mirrorCenterParam: 'ones',
            'balance': true,
          },
        );
        final unworded = renderer.renderSummary(balanced, Dialect.canonical);
        expect(unworded, 'neighbor balance & mirror pull by, ones split twos');
        expect(
          renderer.renderSummary(
            balanced,
            Dialect.canonical.copyWith(
              moveWordings: {'pull_by': '{who} pull by the {hand} {where}'},
            ),
          ),
          unworded,
        );
      });
    });
  });
}
