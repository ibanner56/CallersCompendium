import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

Figure _f(String move) => testFigure(move: move);

void main() {
  group('whileModifierContainer', () {
    test('the six named pairings build a modifier', () {
      for (final core in ['long_lines', 'forward_and_back', 'slice']) {
        for (final modifier in ['roll_away', 'give_and_take']) {
          final f = whileModifierContainer([_f(core), _f(modifier)], beats: 8);
          expect(f, isNotNull, reason: '$core + $modifier');
          expect(f!.isModifier, isTrue);
          expect(f.params['beats'], 8);
          expect(f.subFigures.map((s) => s.move), [core, modifier]);
        }
      }
    });

    test('progression rides on the container', () {
      final f = whileModifierContainer(
        [_f('long_lines'), _f('roll_away')],
        beats: 8,
        progression: true,
      );
      expect(f!.progression, isTrue);
    });

    test('anything else declines', () {
      final custom = customFigure(
        'x',
        beats: 0,
        origin: CustomOrigin.importGap,
      );
      final declined = <String, List<Figure>>{
        'reversed': [_f('roll_away'), _f('long_lines')],
        'two groups': [_f('swing'), _f('circle')],
        'core twice': [_f('long_lines'), _f('slice')],
        'custom modifier': [_f('long_lines'), custom],
        'custom core': [custom, _f('roll_away')],
        'one side': [_f('long_lines')],
        'three sides': [_f('long_lines'), _f('roll_away'), _f('give_and_take')],
        'container side': [
          _f('long_lines'),
          Figure.meanwhile(figures: [_f('roll_away'), _f('swing')], beats: 8),
        ],
      };
      declined.forEach((name, sides) {
        expect(whileModifierContainer(sides, beats: 8), isNull, reason: name);
      });
    });
  });

  // #2808 follow-up: a side of a meanwhile, or of a `while` modifier, reads a
  // forward and back in a custom formation as a line of its own does.
  group('a meanwhile side reads a custom forward and back formation', () {
    Map<String, Object?> fab(String words, {bool goBack = true}) => {
      'formation': 'custom',
      'formationText': words,
      if (!goBack) 'goBack': false,
    };

    // Each side as read, through both entry points every importer and typed
    // line reaches: the import fan-out and the free-text entry.
    void expectSides(String line, String container, List<Object> sides) {
      for (final (via, figures) in [
        ('fan-out', parseFigureLinesFanOut(line)),
        ('typed', parseFreeTextFigureEntry(line)),
      ]) {
        final f = figures.single;
        expect(f.move, container, reason: '$via: $line');
        expect(f.subFigures, hasLength(sides.length), reason: '$via: $line');
        for (final (i, side) in sides.indexed) {
          final read = f.subFigures[i];
          if (side is Map) {
            expect(read.move, 'forward_and_back', reason: '$via: $line [$i]');
            expect(read.params, side, reason: '$via: $line [$i]');
          } else {
            expect(read.move, side, reason: '$via: $line [$i]');
          }
        }
      }
    }

    test('either side of a while, by the typed-line reading', () {
      expectSides('Ones forward and back while twos balance', 'meanwhile', [
        fab('ones'),
        'balance',
      ]);
      expectSides(
        'Partners swing while lines of eight forward and back',
        'meanwhile',
        ['swing', fab('lines of eight')],
      );
      // A role word is stored as its token, as custom text stores it.
      expectSides(
        'Robins forward and back while larks allemande left',
        'meanwhile',
        [fab('role2s'), 'allemande'],
      );
    });

    test('either side of a while, by the Caller\'s Box reading', () {
      expectSides(
        'Balance the ring while ones go forward and back',
        'meanwhile',
        ['balance_the_ring', fab('ones')],
      );
      expectSides(
        'In two rings, go forward and back while ones swing',
        'meanwhile',
        [fab('in two rings'), 'swing'],
      );
      expectSides('Ones go forward while twos stand still', 'meanwhile', [
        fab('ones', goBack: false),
        'custom',
      ]);
    });

    test('a side of a `||` line', () {
      expectSides(
        'Lines of eight forward and back || partners swing',
        'meanwhile',
        [fab('lines of eight'), 'swing'],
      );
      expect(
        parseFigureLines(
          'ones forward and back || twos balance',
          frontEnd: tcbFigureFrontEnd,
        ).single.subFigures.first.params,
        fab('ones'),
      );
    });

    test('the core of a while modifier', () {
      expectSides(
        'Ones forward and back while larks roll away neighbors',
        'modifier',
        [fab('ones'), 'roll_away'],
      );
      // The Caller's Box front end's own `while` modifier reads it too, here
      // in words only the typed-line reading takes (the Caller's Box writes
      // `In lines of eight, go forward and back`).
      final tcb = parseFigureLines(
        'Lines of eight forward and back while larks roll away neighbors',
        frontEnd: tcbFigureFrontEnd,
      ).single;
      expect(tcb.isModifier, isTrue);
      expect(tcb.subFigures.first.params, fab('lines of eight'));
    });

    test('a side that names no shape or group stays custom text', () {
      for (final line in [
        'Partners rock forward and back while ones swing',
        'All go forward and back while the ones cross',
        'Everyone forward and back while ones cross',
      ]) {
        expect(
          parseFigureLinesFanOut(line).single.subFigures.first.isCustom,
          isTrue,
          reason: line,
        );
      }
    });

    test('Re-check upgrades a side stored before as custom text', () {
      Figure gap(String text) => testFigure(
        move: 'custom',
        params: {'text': text},
        customOrigin: CustomOrigin.importGap,
      );
      // Words only the typed-line reading takes, so a side's own line read
      // by the import fan-out would leave them custom.
      final meanwhile = Figure.meanwhile(
        figures: [
          gap('Lines of eight forward and back'),
          testFigure(move: 'swing', params: const {'who': 'partners'}),
        ],
        beats: 8,
      );
      final upgraded = reparseImportGapFigures([meanwhile]).figures.single;
      expect(upgraded.subFigures.first.move, 'forward_and_back');
      expect(upgraded.subFigures.first.params, fab('lines of eight'));
      expect(upgraded.subFigures.last.move, 'swing');
    });

    test('Re-check keeps a stored meanwhile a meanwhile, though its sides '
        'would now make a modifier', () {
      Figure gap(String text) => testFigure(
        move: 'custom',
        params: {'text': text},
        customOrigin: CustomOrigin.importGap,
      );
      // A stored meanwhile does not say whether it was a `||` line (a
      // meanwhile on import) or a ContraDB `while` line (a modifier on import
      // now), so Re-check upgrades the side and keeps the container.
      final rollAway = parseFigureLinesFanOut(
        'Larks roll away neighbors',
      ).single;
      expect(rollAway.move, 'roll_away');
      final meanwhile = Figure.meanwhile(
        figures: [gap('Lines of eight forward and back'), rollAway],
        beats: 8,
      );
      final upgraded = reparseImportGapFigures([meanwhile]).figures.single;
      // The premise: these sides make a modifier on a fresh `while` import.
      expect(whileModifierContainer(upgraded.subFigures, beats: 8), isNotNull);
      expect(upgraded.isMeanwhile, isTrue);
      expect(upgraded.subFigures.first.move, 'forward_and_back');
      expect(upgraded.subFigures.last.move, 'roll_away');
    });

    test('a side is read only as a forward and back, not as whatever else '
        'the extra readings would take', () {
      // ContraDB's `star promenade` names the centre role, so its front end
      // leaves it custom on purpose (taxonomy v26, #843); the Caller's Box
      // side reading runs the shared grammar too, which would structure it.
      final f = parseFigureLinesFanOut(
        'Gentlespoons star promenade right 1 while ladles swing',
      ).single;
      expect(f.subFigures.first.isCustom, isTrue);
      expect(f.subFigures.last.move, 'swing');
    });
  });
}
