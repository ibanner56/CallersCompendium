import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// Contra taxonomy v41 (#3022): `circle` and `star` take a `who`, defaulting
/// to everyone, shown behind "More options", stored and displayed only while
/// it names someone else, and never part of canonical text.
void main() {
  final renderer = FigureRenderer(contraTaxonomy);
  final d = Dialect.canonical;

  group('taxonomy', () {
    for (final id in ['circle', 'star']) {
      final def = contraTaxonomy.moves[id]!;

      test('$id: who defaults to everyone and offers every dancer set', () {
        final who = def.params['who']!;
        expect(who.kind, ParamKind.dancerSet);
        expect(who.defaultValue, 'everyone');
        expect(who.choices, isNull, reason: 'no narrower list than the sets');
      });

      test('$id: who comes after the first three params and beats, so the '
          'editor puts it behind "More options"', () {
        final keys = def.params.keys.toList();
        expect(keys.last, 'who');
        expect(keys.indexOf('who'), greaterThanOrEqualTo(3));
      });

      test('$id: a new figure seeds no who', () {
        expect(contraTaxonomy.entryParams(id).containsKey('who'), isFalse);
      });

      test('$id: who is stored only while it is not everyone', () {
        final plain = <String, Object?>{'who': 'everyone', 'beats': 8};
        contraTaxonomy.dropUnstatedParams(id, plain);
        expect(plain, {'beats': 8});

        final stated = <String, Object?>{'who': 'role1s', 'beats': 8};
        contraTaxonomy.dropUnstatedParams(id, stated);
        expect(stated, {'who': 'role1s', 'beats': 8});
      });

      test('$id: Settings offers no per-move default for who', () {
        expect(statedByOmission(id, 'who'), isTrue);
      });

      test('$id: a stated who validates', () {
        expect(
          contraTaxonomy.validateFigure(
            testFigure(move: id, params: {'who': 'role2s'}),
          ),
          isEmpty,
        );
      });
    }
  });

  group('display', () {
    String line(String move, Map<String, Object?> params) =>
        renderer.render(testFigure(move: move, params: params), d);

    test('a figure that states no who reads as before', () {
      expect(line('star', const {}), 'star left 4 places');
      expect(line('circle', const {}), 'circle left 3 places');
      expect(line('star', {'who': 'everyone'}), line('star', const {}));
      expect(line('circle', {'who': 'everyone'}), line('circle', const {}));
    });

    test('a stated who leads the line', () {
      expect(
        line('star', {'who': 'role1s', 'hand': 'left', 'places': 4}),
        startsWith('role1s star left'),
      );
      expect(
        line('circle', {'who': 'role2s', 'direction': 'right'}),
        startsWith('role2s circle right'),
      );
    });

    test('a single-file circle names who too', () {
      expect(
        line('circle', {'who': 'ones', 'singleFile': true}),
        startsWith('ones single file circle'),
      );
    });

    test('canonical text is unchanged by who', () {
      for (final move in ['star', 'circle']) {
        expect(
          renderer.renderCanonical(
            testFigure(move: move, params: {'who': 'role1s'}),
          ),
          renderer.renderCanonical(testFigure(move: move)),
          reason: move,
        );
      }
    });

    // A wording saved before v41 has no `{who}`, and could not have: a
    // stated who still shows, in front, rather than vanishing and leaving a
    // line that reads as everyone's.
    group('a saved wording', () {
      Dialect worded(String move, String wording) =>
          Dialect(name: 'Worded', moveWordings: {move: wording});
      String shown(String move, Map<String, Object?> params, String wording) =>
          renderer.render(
            testFigure(move: move, params: params),
            worded(move, wording),
          );

      test('without {who} still names who', () {
        expect(
          shown('star', {
            'who': 'role1s',
            'hand': 'left',
            'places': 4,
          }, '{move} {hand} {places}'),
          'role1s star left 4 places',
        );
        expect(
          shown('circle', {
            'who': 'role1s',
            'direction': 'left',
            'places': 4,
          }, '{move} {turn} {places}'),
          'role1s circle left 4 places',
        );
      });

      test('without {who} and a single-file circle puts who before the '
          'single-file words', () {
        expect(
          shown('circle', {
            'who': 'role1s',
            'singleFile': true,
            'direction': 'left',
            'places': 4,
          }, '{move} {turn} {places}'),
          'role1s single file circle left 4 places',
        );
      });

      test('with {who} places it where the wording says, and a single-file '
          'circle keeps the subject first', () {
        expect(
          shown('star', {
            'who': 'role1s',
            'hand': 'left',
            'places': 4,
          }, '{who} {move} {hand} {places}'),
          'role1s star left 4 places',
        );
        expect(
          shown('circle', {
            'who': 'role1s',
            'singleFile': true,
            'direction': 'left',
            'places': 4,
          }, '{who} {move} {turn} {places}'),
          'role1s single file circle left 4 places',
        );
      });

      test('a figure with no who is worded as before', () {
        expect(
          shown('star', {
            'hand': 'left',
            'places': 4,
          }, '{move} {hand} {places}'),
          'star left 4 places',
        );
        expect(
          shown('circle', {
            'singleFile': true,
            'direction': 'left',
          }, '{move} {turn} {places}'),
          startsWith('single file circle left'),
        );
      });
    });

    test('the displayed line reads back as the figure', () {
      for (final params in <(String, Map<String, Object?>)>[
        ('star', {'who': 'role1s', 'hand': 'left', 'places': 4}),
        ('star', {'who': 'role2s', 'hand': 'right', 'places': 2}),
        ('star', {'who': 'partners', 'hand': 'left', 'places': 3}),
        ('circle', {'who': 'role1s', 'direction': 'left', 'places': 4}),
        ('circle', {'who': 'role2s', 'direction': 'right', 'places': 3}),
        // The ContraDB-dialect readers of a single-file circle and a gripped
        // star read the display too (#2121), so they take the subject.
        (
          'circle',
          {
            'who': 'role1s',
            'singleFile': true,
            'direction': 'left',
            'places': 4,
          },
        ),
        ('star', {'who': 'role1s', 'hand': 'left', 'grip': 'wristGrip'}),
        (
          'star',
          {
            'who': 'role2s',
            'hand': 'right',
            'grip': 'handsAcross',
            'places': 3,
          },
        ),
      ]) {
        final shown = line(params.$1, params.$2);
        final read = parseFreeTextFigureEntry(shown);
        expect(read, hasLength(1), reason: shown);
        expect(read.single.move, params.$1, reason: shown);
        for (final MapEntry(:key, :value) in params.$2.entries) {
          expect(read.single.params[key], value, reason: '$shown: $key');
        }
      }
    });
  });

  group("The Caller's Box lines", () {
    Figure read(String line) {
      final figures = parseFigureLines(
        line,
        beats: 8,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures, hasLength(1), reason: line);
      return figures.single;
    }

    final cases = <String, (String, Map<String, Object?>)>{
      'role1s star left 1': ('star', {'who': 'role1s', 'hand': 'left'}),
      'role2s star right 1/2': ('star', {'who': 'role2s', 'hand': 'right'}),
      'role1s star left 3/4': ('star', {'who': 'role1s', 'places': 3}),
      'role2s circle right 1': ('circle', {'who': 'role2s'}),
      'role1s circle left 1': ('circle', {'who': 'role1s'}),
      'Women circle left 1/2': ('circle', {'who': 'role2s'}),
      'Men star left 1': ('star', {'who': 'role1s'}),
    };
    for (final MapEntry(key: line, value: (move, expected)) in cases.entries) {
      test(line, () {
        final f = read(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.move, move);
        for (final MapEntry(:key, :value) in expected.entries) {
          expect(f.params[key], value, reason: key);
        }
      });
    }

    test('a bracketed neighbour number is kept as the note', () {
      final f = read('role1s star left 1/2 [with N2]');
      expect(f.move, 'star');
      expect(f.params['who'], 'role1s');
      expect(f.note, 'with N2');
    });

    test('a numbered pair reads the same', () {
      final f = read('N2 Men star left 1');
      expect(f.move, 'star');
      expect(f.params['who'], 'role1s');
      expect(f.note, 'with N2');
    });

    test('a line with no subject still has no who', () {
      for (final line in ['Star left 1', 'Circle left 1']) {
        final f = read(line);
        expect(f.isCustom, isFalse, reason: line);
        expect(f.params.containsKey('who'), isFalse, reason: line);
      }
    });

    test('a subject that is not at the front stays custom', () {
      expect(read('star left 1 role1s').isCustom, isTrue);
    });
  });
}
