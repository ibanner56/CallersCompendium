import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

List<Figure> _parse(String text, {int beats = 0}) =>
    parseFigureLines(text, beats: beats, frontEnd: tcbFigureFrontEnd);

Figure _single(String text, {int beats = 0}) =>
    _parse(text, beats: beats).single;

void main() {
  group('#744 — square-bracket annotations', () {
    test('a resolved leading dancer fills an empty declared who slot', () {
      final figure = _single('[Men] Revolving door', beats: 8);

      expect(figure.isCustom, isFalse);
      expect(figure.move, 'revolving_door');
      expect(figure.params['who'], 'role1s');
      expect(figure.note, isNull);
    });

    test(
      'a resolved leading dancer fills an explicit unspecified who slot',
      () {
        final figure = _single(
          '[Men] Mad robin clockwise around neighbor',
          beats: 8,
        );

        expect(figure.isCustom, isFalse);
        expect(figure.move, 'mad_robin');
        expect(figure.params['who'], 'role1s');
        expect(figure.note, isNull);
      },
    );

    test('an unresolved leading dancer keeps mad robin custom', () {
      final figure = _single(
        '[Heads] Mad robin clockwise around neighbor',
        beats: 8,
      );

      expect(figure.isCustom, isTrue);
      expect(figure.params['text'], contains('Heads'));
    });

    test('a resolved bracket never overwrites an explicit grammar subject', () {
      final figure = _single('[women] Men do si do', beats: 8);

      expect(figure.isCustom, isFalse);
      expect(figure.move, 'do_si_do');
      expect(figure.params['who'], 'role1s');
      expect(figure.note, 'role2s');
    });

    test(
      'an explicit grammar subject wins over a bracketed dancer description',
      () {
        final figure = _single('Men do si do [All four]', beats: 8);

        expect(figure.isCustom, isFalse);
        expect(figure.move, 'do_si_do');
        expect(figure.params['who'], 'role1s');
        expect(figure.note, 'All four');
      },
    );

    test(
      'a clause-final with-body is retained after role canonicalization',
      () {
        final figure = _single('Neighbor swing [with women]', beats: 8);

        expect(figure.isCustom, isFalse);
        expect(figure.move, 'swing');
        expect(figure.note, 'with role2s');
      },
    );

    test('a bracket note renders its canonical role in the active dialect', () {
      final figure = _single('Neighbor swing [with women]', beats: 8);
      final renderer = FigureRenderer(contraTaxonomy);

      expect(
        renderer.renderFreeText(figure.note!, Dialect.larksRobins),
        'with robins',
      );
    });

    test('a bracket note does not suppress side-run decoding', () {
      final figure = _single('Pass through along [with women] (NR)', beats: 8);

      expect(figure.isCustom, isFalse);
      expect(figure.move, 'pass_through');
      expect(figure.params['shoulder'], 'right');
      expect(figure.note, 'with role2s');
    });

    test('square and parenthetical annotations combine on one figure', () {
      final figure = _single('Men do si do [All four] (in center)', beats: 8);

      expect(figure.isCustom, isFalse);
      expect(figure.params['who'], 'role1s');
      expect(figure.note, 'All four; in center');
    });

    test(
      'a clause-final bracket remains attached before a semicolon split',
      () {
        final figures = _parse(
          'Neighbor swing [with women]; circle left',
          beats: 8,
        );

        expect(figures, hasLength(2));
        expect(figures.first.move, 'swing');
        expect(figures.first.note, 'with role2s');
        expect(figures.last.move, 'circle');
        expect(figures.last.note, isNull);
      },
    );

    test('a nested role-set descriptor does not become a note', () {
      final figure = _single(
        '[Heads (ones+fours)] Pass through across (NR)',
        beats: 8,
      );

      expect(figure.isCustom, isFalse);
      expect(figure.move, 'pass_through');
      expect(figure.note, isNull);
    });

    // The maintainer, 27 December 2026: "This detail should not be lost".
    group('beside a balance\'s hands are kept', () {
      const lines = <String, (String, String?, String)>{
        // Dance 7962.
        '[Ones and threes] Partner balance (RH)': (
          'partners',
          'right',
          'Ones and threes',
        ),
        // Dance 9599.
        'Balance star (RH) [with N2]': ('everyone', 'right', 'with N2'),
        // Dance 14283.
        'Partner balance (LH) (on side)': ('partners', 'left', 'on side'),
        // Dance 5379.
        'Neighbor balance (MLH,WRH) (facing across)': (
          'neighbors',
          null,
          'facing across; role1s by the left, role2s by the right',
        ),
      };
      for (final MapEntry(key: line, value: (who, hand, note))
          in lines.entries) {
        test('"$line"', () {
          final figure = _single(line, beats: 4);
          expect(figure.move, 'balance');
          expect(figure.params['who'], who);
          expect(figure.params['hand'], hand);
          expect(figure.note, note);
        });
      }

      test('on each side of a meanwhile (dance 8230)', () {
        final sides = _single(
          '[Ends] Partner balance (RH) || [Centers] Neighbor balance (RH)',
          beats: 4,
        ).subFigures;
        expect(
          [for (final side in sides) side.params['who']],
          ['partners', 'neighbors'],
        );
        expect([for (final side in sides) side.note], ['Ends', 'Centers']);
      });

      test('after the codes of a shape no token names (dance 20208)', () {
        final figure = _single(
          'Balance two-faced line (WR) [with N2]',
          beats: 4,
        );
        expect(figure.params['formationText'], 'two-faced line');
        expect(figure.note, 'WR; with N2');
      });

      test('and a numbered role\'s balance reads with its hand', () {
        // Dance 12331, which was text.
        final next = _single('N2 men balance (RH)', beats: 4);
        expect(next.move, 'balance');
        expect(next.params['who'], 'nextRole1s');
        expect(next.params['hand'], 'right');
        expect(next.note, isNull);
        // Dance 12330: no set is the third neighbors' role.
        final third = _single('N3 men balance (RH)', beats: 4);
        expect(third.params['who'], 'role1s');
        expect(third.params['hand'], 'right');
        expect(third.note, 'with N3');
      });

      test('and a second hand annotation leaves the line as text', () {
        // Not corpus wording. The figure has one hand; and the two hand readers
        // taking turns on a line of many would read it again and again.
        for (final line in [
          'Partner balance (RH) (LH)',
          'Partner balance (RH) (MRH,WLH)',
        ]) {
          final figure = _single(line, beats: 4);
          expect(figure.isCustom, isTrue, reason: line);
        }
      });
    });

    test('a non-duple compound dancer phrase stays custom', () {
      final figure = _single('[Ones and twos] do si do', beats: 8);

      expect(figure.isCustom, isTrue);
      expect(figure.params['text'], contains('Ones and twos'));
    });
  });
}
