import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A caller's own wording for a figure that describes how another is danced
/// (#2996): in a dialect, under `gerund:<moveId>`, and in a figure of their
/// own.
void main() {
  const figureId = 'zoom';

  Taxonomy taxonomyOf(DanceForm form) => shippedTaxonomies.forForm(form);

  final parents = {
    DanceForm.contra: testFigure(
      move: 'swing',
      params: const {'who': 'partners'},
    ),
    DanceForm.ecd: testFigure(
      move: 'ecd_lead',
      params: const {
        'who': ['ones'],
        'where': 'up',
      },
    ),
  };

  Map<String, Object?> payload({String? gerund, String form = 'contra'}) => {
    'form': form,
    'template': '{who} {move} {hand}',
    'gerundTemplate': ?gerund,
    'defaultBeats': 8,
    'params': [
      {'key': 'who', 'kind': 'dancerSet', 'default': 'neighbors'},
      {'key': 'hand', 'kind': 'handedness', 'default': 'right'},
    ],
  };

  UserFigureCatalog catalogOf(Map<String, Object?> payload) =>
      UserFigureCatalog.fromEntries([
        UserGlossaryEntry(
          id: figureId,
          kindName: UserGlossaryEntryKind.customFigure.name,
          name: 'zoom',
          definition: '',
          description: '',
          payload: payload,
          createdAt: DateTime.utc(2026),
        ),
      ]);

  final use = userFigureUseFigure(id: figureId, args: const {}, text: 'zoom');

  Dialect worded(Map<String, String> wordings) =>
      Dialect.larksRobins.copyWith(moveWordings: wordings);

  String child(
    Figure figure,
    Dialect dialect, {
    DanceForm form = DanceForm.contra,
    UserFigureCatalog figures = UserFigureCatalog.empty,
  }) => FigureRenderer(taxonomyOf(form), userFigures: figures).render(
    Figure.modifier(figures: [parents[form]!, figure], beats: 8),
    dialect,
  );

  final doSiDo = testFigure(
    move: 'do_si_do',
    params: const {'who': 'neighbors'},
  );
  final gerund = {gerundWordingKey('do_si_do'): '{who} do-si-doing gently'};

  group("a dialect's gerundive wording", () {
    test('reads as given, slots filled, as a modifier child', () {
      expect(
        child(doSiDo, worded(gerund)),
        'partner swing, neighbor do-si-doing gently',
      );
    });

    test('and in English country dance', () {
      final turnSingle = testFigure(move: 'ecd_turn_single');
      final reading = child(
        turnSingle,
        worded({
          gerundWordingKey('ecd_turn_single'): 'spinning',
        }).copyWith(moves: const {'ecd_turn_single': 'spin'}),
        form: DanceForm.ecd,
      );
      expect(reading, 'ones lead up, spinning');
    });

    test('replaces the whole text, so no balance is added before it', () {
      final petronella = testFigure(move: 'petronella');
      expect(
        child(petronella, Dialect.larksRobins),
        contains('balance &'),
        reason: 'the default does add one',
      );
      expect(
        child(
          petronella,
          worded({gerundWordingKey('petronella'): 'spinning to the right'}),
        ),
        'partner swing, spinning to the right',
      );
    });

    test('replaces the dancers, "single file" and mirror split a plain wording '
        'has added', () {
      final circle = testFigure(
        move: 'circle',
        params: const {'who': 'ones', 'singleFile': true},
      );
      final star = testFigure(move: 'star', params: const {'who': 'role1s'});
      for (final (figure, id) in [(circle, 'circle'), (star, 'star')]) {
        String reading(String wording) =>
            child(figure, worded({gerundWordingKey(id): wording}));
        expect(reading('spinning'), 'partner swing, spinning');
        // Nothing of the caller's left is no wording, whatever is around it.
        expect(
          reading('{nope}'),
          child(figure, Dialect.larksRobins),
          reason: id,
        );
      }
      final mirror = testFigure(
        move: 'do_si_do',
        params: const {
          'who': 'neighbors',
          'shoulder': mirrorSide,
          'center': 'ones',
        },
      );
      expect(child(mirror, Dialect.larksRobins), contains('ones split'));
      expect(
        child(mirror, worded({gerundWordingKey('do_si_do'): 'slow {move}'})),
        'partner swing, slow mirror dosido',
      );
      expect(
        child(mirror, worded({gerundWordingKey('do_si_do'): 'going round'})),
        child(mirror, Dialect.larksRobins),
        reason: 'it would lose the word "mirror"',
      );
    });

    test('and in a square', () {
      final renderer = FigureRenderer(taxonomyOf(DanceForm.square));
      expect(
        renderer.render(
          Figure.modifier(
            figures: [
              testFigure(move: 'sq_swing'),
              testFigure(move: 'sq_do_si_do'),
            ],
            beats: 8,
          ),
          worded({gerundWordingKey('sq_do_si_do'): 'spinning'}),
        ),
        endsWith(', spinning'),
      );
    });

    test('is not used on the figure\'s own line, a top-level meanwhile, or '
        'the canonical text', () {
      final renderer = FigureRenderer(taxonomyOf(DanceForm.contra));
      final dialect = worded(gerund);
      final meanwhile = Figure.meanwhile(
        figures: [parents[DanceForm.contra]!, doSiDo],
        beats: 8,
      );
      for (final figure in [doSiDo, meanwhile]) {
        expect(
          renderer.renderSummary(figure, dialect),
          renderer.renderSummary(figure, Dialect.larksRobins),
        );
      }
      final modifier = Figure.modifier(
        figures: [parents[DanceForm.contra]!, doSiDo],
        beats: 8,
      );
      expect(renderer.renderCanonical(modifier), isNot(contains('gently')));
    });

    test('words the first figure of a meanwhile child, and every figure of a '
        'sequence child', () {
      final other = testFigure(move: 'allemande');
      expect(
        child(
          Figure.meanwhile(figures: [doSiDo, other], beats: 8),
          worded(gerund),
        ),
        contains('neighbor do-si-doing gently while '),
      );
      expect(
        'do-si-doing gently'.allMatches(
          child(
            Figure.sequence(figures: [doSiDo, doSiDo], beats: 8),
            worded(gerund),
          ),
        ),
        hasLength(2),
      );
    });

    test('goes before a plain wording, and one covers every branch', () {
      expect(
        child(doSiDo, worded({...gerund, 'do_si_do': '{who} circle round'})),
        'partner swing, neighbor do-si-doing gently',
      );
      final dialect = worded({gerundWordingKey('promenade'): 'strolling'});
      for (final singleFile in [true, false]) {
        expect(
          child(
            testFigure(move: 'promenade', params: {'singleFile': singleFile}),
            dialect,
          ),
          endsWith('strolling'),
          reason: 'singleFile: $singleFile',
        );
      }
    });

    test('one that can\'t be used leaves the reading as it was', () {
      final before = child(doSiDo, Dialect.larksRobins);
      for (final bad in [
        '{who',
        '[if nonsense is true then x]{?if nonsense}x',
        '   ',
        '{other}',
      ]) {
        expect(
          child(doSiDo, worded({gerundWordingKey('do_si_do'): bad})),
          before,
          reason: 'gerund "$bad"',
        );
      }
    });

    test('is not used for a figure it would misdescribe, as a plain wording '
        'is not', () {
      for (final (move, params) in [
        ('roll_away', {'halfSashay': false}),
        ('zig_zag', {'places': halfPlaceValue}),
        ('cast', {'places': 0}),
      ]) {
        final figure = testFigure(move: move, params: params);
        final dialect = worded({gerundWordingKey(move): 'wandering'});
        expect(
          child(figure, dialect),
          child(figure, Dialect.larksRobins),
          reason: move,
        );
        expect(
          child(testFigure(move: move), dialect),
          endsWith('wandering'),
          reason: 'control: a plain $move',
        );
      }
    });

    test('a figure worded in its dance keeps that wording', () {
      final reworded = doSiDo.copyWith(wordingOverride: 'dance about');
      expect(child(reworded, worded(gerund)), 'partner swing, dance about');
      // Inside a group, where its move's name is still reworded.
      final group = Figure.meanwhile(
        figures: [
          testFigure(
            move: 'swing',
            params: const {'who': 'neighbors'},
          ).copyWith(wordingOverride: 'slow swing'),
          testFigure(move: 'allemande'),
        ],
        beats: 8,
      );
      final before = child(group, Dialect.larksRobins);
      expect(before, startsWith('partner swing, slow swinging while '));
      expect(
        child(group, worded({gerundWordingKey('swing'): '{who} twirling'})),
        before,
      );
    });

    test('round-trips, and an older build\'s reading keeps it', () {
      final json =
          jsonDecode(jsonEncode(worded(gerund).toJson()))
              as Map<String, Object?>;
      expect(Dialect.fromJson(json).moveWordings, gerund);
      expect(json['v'], 2, reason: 'no version moves');
    });

    test('goes with its move to a dance that borrows it', () {
      final ecd = worded({gerundWordingKey('ecd_turn_single'): 'spinning'});
      final contra = worded({gerundWordingKey('ecd_turn_single'): 'stale'});
      final shown = withBorrowedWording(
        contra,
        DanceForm.contra,
        (home) => home == DanceForm.ecd ? ecd : contra,
      );
      expect(
        shown.moveWordings[gerundWordingKey('ecd_turn_single')],
        'spinning',
      );
    });
  });

  group('a figure of the user\'s own', () {
    test('reads its own gerundive as a child, and its plain line alone', () {
      final figures = catalogOf(payload(gerund: '{who} zooming {hand}'));
      expect(
        child(use, Dialect.larksRobins, figures: figures),
        'partner swing, neighbor zooming right',
      );
      expect(
        FigureRenderer(
          taxonomyOf(DanceForm.contra),
          userFigures: figures,
        ).render(use, Dialect.larksRobins),
        'neighbor zoom right',
      );
    });

    test('without one reads as it did', () {
      expect(
        child(use, Dialect.larksRobins, figures: catalogOf(payload())),
        'partner swing, neighbor zoom right',
      );
    });

    test('a dialect\'s gerundive for it goes first; a dialect that words the '
        'figure sets the figure\'s own aside', () {
      final figures = catalogOf(payload(gerund: '{who} zooming {hand}'));
      final key = userFigureKeyFor(figureId);
      expect(
        child(
          use,
          worded({gerundWordingKey(key): '{who} whooshing'}),
          figures: figures,
        ),
        'partner swing, neighbor whooshing',
      );
      expect(
        child(use, worded({key: '{who} whoosh'}), figures: figures),
        'partner swing, neighbor whoosh',
      );
      expect(
        child(use, worded({key: '{who} {move} {hand}'}), figures: figures),
        'partner swing, neighbor zooming right',
        reason: 'a copy of the figure\'s own wording replaces nothing',
      );
    });

    test('a bad gerundive never makes the figure unreadable', () {
      for (final bad in <Object?>['{who', '{gone} zooming', '', 7, 'x' * 900]) {
        final definition = decodeUserFigureDefinition({
          ...payload(),
          'gerundTemplate': bad,
        });
        expect(definition, isNotNull, reason: '$bad');
      }
      for (final bad in ['{who', '{gone} zooming']) {
        expect(
          child(
            use,
            Dialect.larksRobins,
            figures: catalogOf(payload(gerund: bad)),
          ),
          'partner swing, neighbor zoom right',
          reason: bad,
        );
      }
    });

    test(
      'round-trips, and a value this build can\'t read is carried through',
      () {
        final stored = payload(gerund: '{who} zooming {hand}');
        expect(decodeUserFigureDefinition(stored)!.toJson(), stored);
        final newer = {
          ...payload(),
          'gerundTemplate': {'v': 2},
        };
        expect(decodeUserFigureDefinition(newer)!.toJson(), newer);
        expect(
          decodeUserFigureDefinition(payload())!.toJson(),
          isNot(contains('gerundTemplate')),
        );
      },
    );

    test('deleting the figure drops a dialect\'s gerundive for it', () {
      final dialect = worded({
        gerundWordingKey(userFigureKeyFor(figureId)): '{who} whooshing',
        ...gerund,
      });
      expect(dialectWithoutUserFigure(dialect, figureId).moveWordings, gerund);
    });
  });
}
