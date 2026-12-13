/// Survey family T6, row 23 (batch F): a loop is a cast of 0 places
/// (taxonomy v41, `cast.places` takes 0, [ParamSpec.zeroPlace]).
///
/// - The maintainer, 2026-12-12: "`cast`, but updated to accept 0 places.
///   When places is zero, the text goes from "larks cast back left" to just a
///   plain "larks cast left". All loop lines with recognized named dancers
///   parse to this, but unrecognized groups remain custom." Loop left and
///   right are the cast's direction; "Leave looping around someone custom";
///   `loop right to neighbor's place` is a loop with a note (the agent's
///   proposal, approved).
/// - The maintainer, 2026-12-13: a bare `cast left`/`cast right` (no "back",
///   no count) now reads as 0 places, so the display reads back as itself;
///   `cast back left` keeps places unstated.
/// - The agent's calls, each tested here: a bare cast around someone keeps
///   places unstated; a cast of 0 places the loop line cannot show (no side,
///   up or down, around someone, to a place) shows "0 places"; a dialect's
///   cast wording does not apply to a loop.
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".
library;

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';

List<Figure> _lines(String line, [int beats = 4]) =>
    parseFigureLines(line, beats: beats, frontEnd: tcbFigureFrontEnd);

Figure _one(String line, [int beats = 4]) {
  final figures = _lines(line, beats);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

Map<String, Object?> _castParams(Figure f) {
  expect(f.move, 'cast', reason: '$f');
  return {...f.params}..remove('beats');
}

final _renderer = FigureRenderer(contraTaxonomy);
final _larks = Dialect.larksRobins;

void main() {
  group('the taxonomy', () {
    test('only cast.places takes 0', () {
      final spec = contraTaxonomy.resolve('cast')!.params['places']!;
      expect(spec.zeroPlace, isTrue);
      expect(spec.validate(0), isTrue);
      expect(placesValues(spec).first, 0);
      for (final def in contraTaxonomy.moves.values) {
        for (final MapEntry(:key, :value) in def.params.entries) {
          if (value.kind != ParamKind.places) continue;
          if (def.id == 'cast' && key == 'places') continue;
          expect(value.zeroPlace, isFalse, reason: '${def.id}.$key');
          expect(value.validate(0), isFalse, reason: '${def.id}.$key');
        }
      }
    });
  });

  group('the display', () {
    String show(Map<String, Object?> params, [Dialect? dialect]) => _renderer
        .render(testFigure(move: 'cast', params: params), dialect ?? _larks);

    test('a loop drops "back": "larks cast left"', () {
      expect(
        show({'who': 'role1s', 'direction': 'left', 'places': 0}),
        'larks cast left',
      );
      expect(
        show({'who': 'role1s', 'direction': 'left'}),
        'larks cast back left',
        reason: 'an unstated count keeps "back"',
      );
    });

    // The agent's call: only the line the parsers read back as a loop drops
    // its count; any other cast of 0 places (the editor's) shows it.
    for (final (params, line) in const [
      ({'who': 'role1s', 'places': 0}, 'larks cast back 0 places'),
      (
        {'who': 'ones', 'direction': 'up', 'places': 0},
        'ones cast up 0 places',
      ),
      (
        {
          'who': 'role1s',
          'direction': 'right',
          'places': 0,
          'whom': 'neighbors',
        },
        'larks cast back right 0 places around neighbor',
      ),
      (
        {
          'who': 'role1s',
          'direction': 'right',
          'places': 0,
          'destination': 'top',
        },
        'larks cast back right 0 places to the top',
      ),
    ]) {
      test('"$line" shows its count, and reads back', () {
        expect(show(params), line);
        final back = parseFreeTextFigureEntry(line, dialect: _larks);
        expect(back, hasLength(1));
        expect(_castParams(back.single), params);
      });
    }

    for (final params in const [
      {'who': 'role1s', 'direction': 'left', 'places': 0},
      {'who': 'role2s', 'direction': 'right', 'places': 0},
      {'direction': 'right', 'places': 0},
    ]) {
      test('a loop reads back from its own display: $params', () {
        final line = show(params);
        final back = parseFreeTextFigureEntry(line, dialect: _larks);
        expect(back, hasLength(1), reason: line);
        expect(_castParams(back.single), params, reason: line);
      });
    }

    test(
      'a dialect\'s cast wording does not apply to a loop (agent\'s call)',
      () {
        final dialect = _larks.copyWith(
          moveWordings: {'cast': '{who} peel {direction} {places}'},
        );
        expect(
          show({'who': 'role1s', 'direction': 'left', 'places': 2}, dialect),
          'larks peel back left 2 places',
          reason: 'the wording applies to a cast that travels',
        );
        expect(
          show({'who': 'role1s', 'direction': 'left', 'places': 0}, dialect),
          'larks cast left',
        );
      },
    );
  });

  group('a Caller\'s Box loop reads as a cast of 0 places', () {
    for (final (id, line, side, who, direction) in const [
      (
        '2510',
        'Women allemande left 1 || Men loop right',
        1,
        'role1s',
        'right',
      ),
      ('34', 'Women trade by right || Men loop left', 1, 'role1s', 'left'),
      (
        '2842',
        'Men allemande right 1 || Women loop right',
        1,
        'role2s',
        'right',
      ),
      (
        '16605',
        'Men loop right || On left diagonal, women trade by right',
        0,
        'role1s',
        'right',
      ),
    ]) {
      test('$line ($id)', () {
        final meanwhile = _one(line);
        expect(meanwhile.move, meanwhileMove);
        expect(_castParams(meanwhile.subFigures[side]), {
          'who': who,
          'direction': direction,
          'places': 0,
        });
      });
    }

    test(
      'Men loop right to neighbor\'s place (130): the place is the note',
      () {
        final meanwhile = _one(
          'Women walk forward; form long wave in center || '
          'Men loop right to neighbor\'s place',
        );
        final loop = meanwhile.subFigures.last;
        expect(_castParams(loop), {
          'who': 'role1s',
          'direction': 'right',
          'places': 0,
        });
        expect(loop.note, "to neighbor's place");
      },
    );

    test('a bare line, no dancer (Not corpus wording)', () {
      expect(_castParams(_one('Loop right')), {
        'direction': 'right',
        'places': 0,
      });
    });
  });

  group('left as it was', () {
    for (final (id, line) in const [
      // "Leave looping around someone custom."
      ('11474', 'Men loop clockwise around partner'),
      ('6406', 'Men loop counterclockwise around neighbor'),
      // "Unrecognized groups remain custom."
      ('4026', 'First corner positions loop left'),
      ('4123', 'Others loop left'),
      // Not a dancer's place: a travelling cast, not a loop.
      ('Not corpus wording', 'Men loop right to the top'),
      ('Not corpus wording', "Men loop right past neighbor's place"),
      ('Not corpus wording', 'Men loop right 2 places'),
    ]) {
      test('$line ($id) stays custom', () {
        expect(_one(line).isCustom, isTrue, reason: line);
      });
    }
  });

  group('a bare cast', () {
    test('Men cast counterclockwise (6153) is a loop', () {
      expect(_castParams(_one('Men cast counterclockwise')), {
        'who': 'role1s',
        'direction': 'left',
        'places': 0,
      });
    });

    test('cast back keeps places unstated (Not corpus wording)', () {
      expect(_castParams(_one('Men cast back left')), {
        'who': 'role1s',
        'direction': 'left',
      });
    });

    test('a count keeps the count (Not corpus wording)', () {
      expect(_castParams(_one('Men cast left 2 places')), {
        'who': 'role1s',
        'direction': 'left',
        'places': 2,
      });
    });

    test('around someone keeps places unstated (14650, agent\'s call)', () {
      expect(_castParams(_one('Women cast clockwise around neighbor')), {
        'who': 'role2s',
        'direction': 'right',
        'whom': 'neighbors',
      });
    });

    // The agent's call: a run, a spin or "inverting lines" says the cast
    // travels, so a bare shoulder there is not a loop.
    for (final (line, places, note) in const [
      ('Women cast clockwise (past N2)', 1, 'past N2'),
      ('Women cast clockwise (past twos; threes)', 2, 'past twos; threes'),
      ('Women cast right, inverting lines', null, 'inverting lines'),
      ('Men cast left (ccw)', null, null),
    ]) {
      test('$line is not a loop (Not corpus wording)', () {
        final f = _one(line);
        expect(f.move, 'cast', reason: line);
        expect(f.params['places'], places, reason: line);
        expect(f.note, note, reason: line);
      });
    }

    test('cast off 0 places is not read as 0 places (Not corpus wording)', () {
      expect(_one('Ones cast off 0 places').params['places'], isNot(0));
    });

    test('to a place keeps places unstated (Not corpus wording)', () {
      expect(_castParams(_one('Women cast clockwise to the bottom')), {
        'who': 'role2s',
        'direction': 'right',
        'destination': 'bottom',
      });
    });
  });

  test('the ECD migration leaves a loop as it is', () {
    final loop = testFigure(
      move: 'cast',
      params: {'who': 'role1s', 'direction': 'left', 'places': 0},
    );
    final migrated = migrateEcdDance(
      figures: [loop],
      formation: const Formation(FormationShape.dupleMinor),
    );
    expect(migrated.figures.single, loop);
  });

  group('every entry', () {
    const line = 'Women allemande left 1 || Men loop right';

    test('import', () async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '2510',
        'Name': 'T6',
        'Permission': 'full',
        'phrases': [
          {
            'name': 'A1',
            'figures': ['(4) $line'],
          },
        ],
      });
      final found = await adapter.discover(ImportRequest(payload: payload));
      final figures = figuresOf(
        adapter.parse(await adapter.fetch(found.single)).dance,
      );
      expect(figures.single.move, meanwhileMove);
      expect(figures.single.subFigures.last.params['places'], 0);
    });

    test('typed entry', () {
      final figures = parseFreeTextFigureEntry('role1s loop right');
      expect(_castParams(figures.single), {
        'who': 'role1s',
        'direction': 'right',
        'places': 0,
      });
    });

    test('Re-check upgrades a stored line', () {
      final stored = customFigure(
        'role1s loop right',
        beats: 4,
        origin: CustomOrigin.importGap,
      );
      final result = reparseImportGapFigures([stored]);
      expect(result.figures.single.params['places'], 0);
    });
  });
}
