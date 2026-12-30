import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/counted_figures.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A line that gives several figures a count each is read a figure at a time,
/// typed and in a Caller's Companion import.
void main() {
  List<Figure> typed(String line, {DanceForm form = DanceForm.contra}) =>
      parseFreeTextFigureEntry(
        line,
        danceForm: form,
        taxonomy: shippedTaxonomies.forForm(form),
        dialect: Dialect.larksRobins,
      );
  // As it reads when it isn't split.
  List<Figure> undivided(String line) => parseFreeTextFigureEntry(
    line,
    danceForm: DanceForm.contra,
    taxonomy: contraTaxonomy,
    dialect: Dialect.larksRobins,
    splitCounts: false,
  );
  List<(String, Object?)> moves(List<Figure> figures) => [
    for (final figure in figures) (figure.move, figure.params['beats']),
  ];

  // The figures' words and counts that a line is split into.
  List<(String, int)>? split(String line) => splitCountedFigures(
    line,
  )?.figures.map((part) => (part.text, part.beats)).toList();

  // Whether the count at the edge of [line] is more than all the others.
  bool mayBeAllOfIt(String line) {
    final counts = [
      for (final count in RegExp(
        r'[(\[]\s*(\d+)\s*(?:beats?|bars?)?\s*[)\]]',
      ).allMatches(line))
        int.parse(count[1]!),
    ];
    final edge = line.startsWith(RegExp(r'[(\[]')) ? counts.first : counts.last;
    return edge % 8 == 0 && edge * 2 > counts.reduce((a, b) => a + b);
  }

  group('splitCountedFigures', () {
    test('gives a count to the figure before it, or after a leading one', () {
      const expected = [('circle left', 8), ('partner swing', 12)];
      for (final line in [
        'circle left (8) partner swing (12)',
        '(8) circle left (12) partner swing',
        '(8) circle left (12), partner swing',
        'circle left (8), partner swing (12).',
        'circle left (8), partner swing (12)!',
        'circle left [8]; partner swing [12]',
        'circle left (8 beats) partner swing ( 12 )',
        'circle left (8 beats) partner swing (12 beats)',
        '(8) circle left (12 beats) partner swing',
      ]) {
        expect(split(line), expected, reason: line);
      }
    });

    test('leaves a line whose counts could be either figure\'s', () {
      for (final line in [
        'circle left (8) partner swing',
        'circle left (8) partner swing (8) ladies chain',
        '(8) circle left (12) partner swing (8)',
        '(12) balance (4); partner swing',
        '(8) circle left (8); partner swing',
        '(8) circle left',
        'circle left (8)',
        'circle left (8) (8)',
        'circle left (8) partner swing (0)',
        // Off this app's card, where the last is the first figure's.
        'partner do si do (12) partner swing (8 beats)',
        'circle left (8 beats) star left (8) partner swing (8 beats)',
      ]) {
        expect(split(line), isNull, reason: line);
      }
    });

    test('leaves a line with a number that may be no count of beats', () {
      for (final line in [
        // What it counts is said, or a figure that starts with such a word.
        'circle left (3) places (8) partner swing (8)',
        'partner swing (12) circle left (4) hands across star right (8)',
        '(16) Hands across star left (8) circle left (8)',
        // No figure takes one beat.
        'circle left (8) long lines (1) partner swing (8)',
        '(1) neighbor swing (2) partner swing (3) long lines',
        'ones (1) swing (8) circle left (8)',
        // A dancer's number, or the count.
        'swing neighbor (2), ladies chain (6)',
        'swing neighbor (3), ladies chain (5)',
        '(6) swing neighbor (2), ladies chain',
        // A range, two numbers, too many beats, bars.
        '(1-4) partners set (4) turn single (4)',
        '(4,12) partner balance and swing (8) circle left (8)',
        'circle left (8) partner swing (100)',
        '(2 bars) circle left (8) partner swing',
        'partners set (1-4) turn single (8) circle left (8)',
        // Outside brackets, or in other words.
        '16 partner balance (4) partner swing (12)',
        'circle left 6 counts star left (8) partner swing (8)',
        'circle left (6 counts) star left (8) partner swing (8)',
        'circle left (6 cts) star left (8) partner swing (8)',
        'circle left (6 bts) star left (8) partner swing (8)',
        '4 partner balance (4) partner swing (4)',
        'circle left (8) partner swing [face down; (4)] (8 people)',
        'circle left (8b) star left (8) partner swing (8)',
        'circle left (8 steps) star left (8) partner swing (8)',
        'circle left {8} star left (8) partner swing (8)',
        '(8) 8 partner balance (8) partner swing',
        // Nor the number of a list, or one that isn't the figure's.
        '2. neighbor allemande left (8) partner swing (8)',
        '2) neighbor allemande left (8) partner swing (8)',
        '12: neighbor allemande left (8) partner swing (8)',
        'partner swing (8) 2 neighbor allemande left (8)',
        // A count for no figure.
        'circle left (8) and (8) star left (8)',
        '(8) circle left (8) then (8) star left',
        '1-4 partners set (8) turn single (4)',
        '(8) circle left (8) partner swing 8 beats',
        // More words, or another amount, after the last.
        'partner do si do (8) neighbor allemande right (8) 1 1/2',
        'circle left (8) partner swing (8) (100)',
        // No figure is only its dancers, or a part of a phrase.
        '(4 beats) neighbor swing (4 beats) neighbors (8 beats) allemande left',
        'ladies (4) chain (4)',
        '(4) with your next neighbor (4) swing',
        '(4) the new neighbor (4) swing',
        '(4) same partner (4) swing',
        'partner swing (8) with neighbor do si do (8)',
        'partner swing (8) w/ neighbor do si do (8)',
        'circle left w/ (8) ladies do si do (8)',
        '(4) circle left (4) w/ neighbor',
        '(4) w/ N (4) circle left',
        'partner swing (8) to a wave (8)',
        'the ones and twos (4) swing (4)',
        'lines of (4) down the hall (4)',
        'circle left to (8) partner swing (8)',
        '(4) lines of (4) down the hall',
        '(4) circle left to the (4) left',
        'partner swing (8) of course (8)',
        'partner swing (8) or neighbor swing (8)',
        '(8) partner swing or (8) neighbor swing',
        '(8) face your (8) partner swing',
        '(8) form a (8) star left',
        '(8) form an (8) ocean wave',
        for (final word in ['with', 'for', 'from', 'into', 'until'])
          'circle left $word (8) partner swing (8)',
        for (final word in ['by', 'into', 'until'])
          'circle left (8) $word the right hand (8)',
        for (final dancer in ['neighbour', 'n', 'shadow', 'sh'])
          'swing $dancer (2), ladies chain (6)',
        // A remark after a count may go with either.
        'partner swing (8) (end facing down) ladies chain (8)',
        'partner swing (8) [end facing down] ladies chain (8)',
      ]) {
        // The next test's reason, which would hide this one's.
        expect(mayBeAllOfIt(line), isFalse, reason: line);
        expect(split(line), isNull, reason: line);
      }
      // Few beats are a count all the same.
      expect(split('(6) circle left (2) partner balance'), [
        ('circle left', 6),
        ('partner balance', 2),
      ]);
      expect(split('(4) balance the wave (2) walk forward'), hasLength(2));
      expect(split('swing neighbor (2 beats), ladies chain (6)'), [
        ('swing neighbor', 2),
        ('ladies chain', 6),
      ]);
      expect(split('down 4 in line (8) turn alone (2) come back (6)'), [
        ('down 4 in line', 8),
        ('turn alone', 2),
        ('come back', 6),
      ]);
      expect(split('4 in line go down (8) turn as a couple (8)'), hasLength(2));
      expect(split('2 hand turn (8) partner swing (8)'), hasLength(2));
      expect(split('1 1/2 allemande left (8) swing (8)'), hasLength(2));
      expect(
        split('4 changes of rights and lefts (16) partners set (16)'),
        hasLength(2),
      );
      // One inside brackets is a part of the remark.
      expect(split('circle left (8) partner swing [face down (4)] (8)'), [
        ('circle left', 8),
        ('partner swing [face down (4)]', 8),
      ]);
    });

    test('leaves a line whose first or last count may be for all of it', () {
      for (final line in [
        '(16) neighbor balance (4) and swing',
        '(16) neighbor balance (4) swing (8) circle left',
        '(16) partner promenade across (8) ladies chain',
        '(16) partner balance (4) neighbor swing',
        '(16) circle left 3/4 (6) - neighbor swing',
        '(8) circle left 3/4 (2) pass through',
        'circle left 3/4 (6) pass through (8)',
        'partner promenade across (8), ladies chain (16)',
        // Nor is it told from a running count.
        'long lines (8) ladies chain (16) hey (32)',
        'long lines (8) ladies chain (16) half hey (24) partner swing (32)',
        'circle left (8) star left (16) partner swing (24)',
        '(4) balance the ring (8) ladies chain (12) partner swing',
      ]) {
        expect(split(line), isNull, reason: line);
      }
      // One no longer than the others together isn't, nor one of no whole or
      // half phrase, nor one inside the line.
      expect(split('(8) partner swing (8), and circle left'), hasLength(2));
      expect(split('circle left (8) partner swing (8)'), hasLength(2));
      expect(split('(12) partner swing (4) circle left'), hasLength(2));
      expect(split('circle left 3/4 (6) partner swing (12)'), hasLength(2));
      expect(split('(4) balance (8) swing (2) pass through'), hasLength(3));
      expect(split('balance (4) circle left (6) star left (6)'), hasLength(3));
      // Counts that make a phrase don't count on through it.
      for (final line in [
        '(2) slide left (6) circle left 3/4 (8) neighbor swing',
        'slide left (2) circle left 3/4 (6) neighbor swing (8)',
      ]) {
        expect(split(line)?.map((figure) => figure.$2), [2, 6, 8]);
      }
      expect(split('slide left (2) star left (6) petronella (10)'), isNull);
    });

    test('starts a figure at a count that is before its words', () {
      for (final (line, first, second) in [
        (
          '(4) role2s allemande right 1/2 to (4) with partner, star left',
          'role2s allemande right 1/2 to',
          'with partner, star left',
        ),
        (
          '(4) neighbor pull by (4) allemande left to your',
          'neighbor pull by',
          'allemande left to your',
        ),
      ]) {
        expect(split(line), [(first, 4), (second, 4)], reason: line);
      }
      // A fraction is how far round, so what follows it is the count.
      expect(split('(4) gents allemande left ¾ (2) pass through'), [
        ('gents allemande left ¾', 4),
        ('pass through', 2),
      ]);
      // Six beats are no line's.
      expect(split('(6) circle left 3/4 (2) and pass through'), hasLength(2));
    });

    test('leaves a dancer\'s number and an amount in the words', () {
      for (final (line, first, second) in [
        (
          'partner do si do (1 1/2) (8) star left (3/4) (8)',
          'partner do si do (1 1/2)',
          'star left (3/4)',
        ),
        (
          'circle left (8) neighbor (1) swing (8)',
          'circle left',
          'neighbor (1) swing',
        ),
        (
          'partner swing (8) neighbor (2) do si do (8)',
          'partner swing',
          'neighbor (2) do si do',
        ),
        (
          'swing neighbor (1) (8) circle left (8)',
          'swing neighbor (1)',
          'circle left',
        ),
        (
          'swing (your neighbor (2)) (8) circle left (8)',
          'swing (your neighbor (2))',
          'circle left',
        ),
      ]) {
        expect(split(line), [(first, 8), (second, 8)], reason: line);
      }
    });

    test('leaves figures danced at once, or one with a figure uncounted', () {
      for (final line in [
        'men circle left (8) women circle right (at the same time) (8)',
        'men circle left (8) (meanwhile) women circle right (8)',
        'men circle left (8) women circle right at same time (8)',
        '(8) men circle left (8) in the meantime women circle right',
        '(8) men circle left (8) meantime women circle right',
        '(8) men circle left (8) (meanwhile) women circle right',
        'circle left || ladies chain (8) partner swing (8)',
        '(8) men circle left (8) women circle right, concurrently',
        'petronella (8) || circle left (8)',
        'ones swing (8) while twos circle left (8)',
        '(8) ones swing (8) and while twos circle left',
        '(8) ones swing (8) meanwhile twos circle left',
        '(8) ones swing (8) simultaneously twos circle left',
        '(8) ones swing (8) at the same time twos circle left',
        '(8) ones swing while (8) twos circle left',
        '(8) ones swing (8) - while twos circle left',
        '(8) ones swing (8) as twos circle left',
        'circle left; (8) partner swing (8)',
        'circle left; partner swing (8) ladies chain (8)',
        '(8) circle left; star left (8) partner swing',
        '(8) ladies chain (8) circle left; star left',
      ]) {
        expect(split(line), isNull, reason: line);
      }
    });

    test('says which figures a `;` divides', () {
      for (final line in [
        '(4) neighbor balance; (12) neighbor swing (8) circle left',
        '(4) neighbor balance; then (12) neighbor swing (8) circle left',
        'neighbor balance (4); then neighbor swing (12) circle left (8)',
      ]) {
        expect(
          splitCountedFigures(line)!.figures.map((figure) => figure.apart),
          [false, true, false],
          reason: line,
        );
      }
    });

    test('leaves figures that a sign beside a count sets against others', () {
      for (final line in [
        'partner swing (8) // neighbor swing (8)',
        '(8) circle left // (8) circle right',
        '(8) circle left//right (8) partner swing',
        for (final sign in ['/', '|', '=', ':', '<', '>', '->', '~'])
          for (final (first, next) in [('$sign ', ''), ('', ' $sign')])
            'partner swing (8) ${first}neighbor swing$next (8)',
      ]) {
        expect(split(line), isNull, reason: line);
      }
      for (final line in [
        '(8) "partner swing" (8) circle left!',
        '(8) ‘Partner swing’ (8) “circle left”',
        '(8) 1/2 hey (8) circle left ¾',
        '(8) half hey? (8) ébauche.',
        '(8) (partner) swing (8) circle left 1x',
        '(8) *partner swing* (8) circle left*',
      ]) {
        expect(split(line), hasLength(2), reason: line);
      }
    });

    test('splits a line of no more than $maxCountedLineLength characters', () {
      String line(int length) {
        const rest = '(8) circle left (8) swing ';
        return '$rest${'x' * (length - rest.length)}';
      }

      expect(split(line(maxCountedLineLength)), hasLength(2));
      expect(split(line(maxCountedLineLength + 1)), isNull);
    });

    test('splits a line of no more than $maxCountedFigures', () {
      String line(int length) => List.filled(length, 'swing (8)').join(' ');
      expect(split(line(maxCountedFigures)), hasLength(maxCountedFigures));
      expect(split(line(maxCountedFigures + 1)), isNull);
    });
  });

  group('a typed line', () {
    test('is read as its figures, each with its own count', () {
      for (final line in [
        'partner do si do (8) partner swing (12)',
        '(8) partner do si do (12) partner swing',
        'partner do si do (8) and partner swing (12)',
        'partner do si do (8), then partner swing (12)',
        '(8) partner do si do and (12) partner swing',
        '(8) partner do si do, then (12) partner swing',
        '(8) partner do si do; then (12) partner swing',
        'partner do si do (8) & partner swing (12)',
        'partner do si do (8) + partner swing (12)',
        'partner do si do (8) - partner swing (12)',
        '(8) partner do si do & (12) partner swing',
        '(8) partner do si do + (12) partner swing',
      ]) {
        final read = typed(line);
        expect(moves(read), [('do_si_do', 8), ('swing', 12)], reason: line);
        expect(read.map((f) => f.note), [null, null], reason: line);
        expect(read.map((f) => f.params['who']), ['partners', 'partners']);
      }
    });

    test('has no `and` left over from between its figures', () {
      final read = typed('(8) circle left and (8) star left');
      expect(moves(read), [('circle', 8), ('star', 8)]);
      expect(read.map((f) => f.note), [null, null]);
    });

    test('is not read when a number may be no count of beats', () {
      // Half the time of its figure, where the counts make no phrase.
      const half = 'box circulate (2) neighbor swing (12)';
      expect(typed(half), undivided(half));
      // Whether the total could be a phrase or not.
      for (final (figure, number) in [
        ('circle left', 3),
        ('circle left', 4),
        ('circle left once around', 4),
        ('circle to the left', 3),
        ('star right', 2),
        ('star by the right', 3),
        ('hands across left', 3),
        ('square through', 2),
        ('square through', 4),
        ('petronella', 2),
        ('neighbor do si do', 2),
        ('neighbor allemande right', 3),
        ('partner right shoulder round', 2),
        ('partner two hand turn', 2),
        ('rights and lefts', 3),
        ('grand chain', 3),
        ('ladies chain', 2),
        ('hey', 3),
        ('hey', 4),
        ('half hey', 4),
        ('hey for three', 4),
        ('neighbor balance and swing', 4),
        ('cast down', 2),
        ('ones cast off', 2),
      ]) {
        for (final other in [8 - number, 8, 16 - number]) {
          final line = '$figure ($number) partner swing ($other)';
          expect(typed(line), hasLength(1), reason: line);
        }
        // Nor after a balance that is a part of the figure.
        if (['square through', 'petronella', 'hey'].contains(figure)) {
          for (final beats in {2, number}) {
            final line = 'partner balance ($beats) $figure ($number)';
            expect(typed(line), hasLength(1), reason: line);
          }
        }
        final line = '(8) $figure ($number) partner swing (8) ladies chain';
        final read = typed(line);
        expect(read, hasLength(1), reason: line);
      }
      // It is one after a figure that takes that time, or not twice as long and
      // goes no places, or whose words say how many, or where it says so.
      for (final (line, beats) in [
        ('partner balance the ring (4) star left (12)', [4, 12]),
        ('neighbor allemande left (4) partner swing (12)', [4, 12]),
        ('women cast down one place (4) partner swing (12)', [4, 12]),
        ('petronella (4) partner swing (12)', [4, 12]),
        ('mad robin (3) partner swing (13)', [3, 13]),
        (
          'neighbor balance (4) circle left 3/4 (6) pass through (2)',
          [4, 6, 2],
        ),
        ('down the hall (6) turn alone (2)', [6, 2]),
        ('ones balance while twos turn alone (4) partner swing (12)', [4, 12]),
        ('circle left 3/4 (4) partner swing (12)', [4, 12]),
        ('hey (6) partner swing (10)', [6, 10]),
        ('circle left (4 beats) partner swing (12)', [4, 12]),
        ('circle left (5) partner swing (11)', [5, 11]),
        // Or before the figures, where the counts make a phrase, or no figure
        // that takes one comes before it.
        ('(12) circle left (4) partner balance', [12, 4]),
        ('(8) circle left (4 beats) star left (8) partner swing', [8, 4, 8]),
        ('(4) circle left (6) partner swing', [4, 6]),
        ('(4) neighbor balance (3) pass through', [4, 3]),
        ('down the hall (6) turn alone (2)', [6, 2]),
        ('(4) balance the ring (2) turn alone', [4, 2]),
      ]) {
        final read = typed(line);
        expect([for (final f in read) f.params['beats']], beats, reason: line);
        expect(read.map((f) => f.note), everyElement(isNull), reason: line);
      }
    });

    test('is not read when a later figure leaves open who dances it', () {
      for (final line in [
        // The app has usual dancers for these, or they may be any.
        'neighbor do si do (8) swing (8)',
        'neighbor gypsy (4) and swing (12)',
        'neighbor swing (8) promenade across (8)',
        'neighbor swing (8) circle left (8) swing (8)',
        'ladies chain (8) swing (8)',
        'neighbor swing (8) roll away (4)',
        'ones cross (4) cast off (4)',
        // Everyone does these, but for the dancers who are in the hall.
        'ones down the center (8) turn alone (2) up the center (6)',
        'ones down the center (8) ones turn alone (2) up the center (6)',
        'ones down the center (8), up the center (8)',
        'twos down the hall (8) up the hall (8)',
        'twos down the hall (8) turn alone (8)',
        'ladies allemande right (8) turn alone (4)',
        'threes down the center (8) up the center (8)',
        'fours down the center (8) up the center (8)',
        'fives swing (8) turn alone (8)',
        // Only some go down the center, whatever they danced before.
        'ones swing (8) up the center (8)',
        'ones set (4), lead up (4)',
        'men trade (4), lead up (4)',
        // Or for those who danced the like of them.
        'women star right (8) star left (8)',
        'men circle left (8) circle right (8)',
        "ones rory o'more right (8) rory o'more left (8)",
        'first corners star right (8) star left (8)',
        // Whatever others danced in between.
        'ones down the hall (8) twos swing (8) up the hall (8)',
        'ones down the hall (8) circle left (8) up the hall (8)',
        'ones down the center (8) partner swing (8) up the center (8)',
        'women star right (8) partner swing (8) star left (8)',
        'men give and take (8) circle left (8)',
        'ones down the center (8) circle left (8)',
        'ones swing (8) down the hall (8)',
        // Also a figure that has nobody to name.
        'women forward and back (8) long lines (8)',
        'men shift left (4) shift right (4)',
        'men allemande left (8) right and left through (8)',
        // In whatever words a role is named.
        'ravens star right (8) star left (8)',
        'W1 star right (8) star left (8)',
        // Or where the app has a role or couple as its usual dancers.
        'contra corners (8) circle left (8)',
        'roll away (4) circle left (12)',
        // A role has it where nobody is named, or starts it or is in the middle,
        // and another was named, whatever is between the two.
        'men chain (8), chain (8)',
        '(8) men chain (8) chain',
        'men chain (8) neighbor swing (8) chain (8)',
        'ladies poussette (8) poussette (8)',
        'men box circulate (4) box circulate (4)',
        'men grand chain (8) grand chain (8)',
        'men allemande left (8) hey (8)',
        'men allemande left (8) partner swing (8) pass the ocean (8)',
        'ladies chain (8) facing star (8)',
        'ladies chain (8) men allemande left (8) chain (8)',
        // A balance of those who danced last.
        'ones balance (4) balance (4)',
        'ladies balance right (4) balance left (4)',
        'ones swing (8) balance (4)',
        'ones balance (8) circle left (8)',
        'ones turn alone (4) down the hall (4)',
        // The balance that is in the last swing has the neighbor.
        'swing (8) neighbor balance (4) swing (12)',
        // The figure before it says whose it is in more than one word.
        'next neighbor swing (8) do si do (8)',
        // The dancers are named in other words than the figure's own.
        'roll away neighbor (4) swing (12)',
        'neighbor balance (4) contra corners (12)',
        'neighbor do si do (8) figure eight (8)',
        // Whom they dance it with is open, before it or after.
        'neighbor swing (8) men allemande left (4) men roll away (4)',
        'neighbor swing (8) men roll away (4)',
        'neighbor balance (4) men roll away (4)',
        'men roll away (4) neighbor swing (12)',
        'partner swing (8) men roll away (4) neighbor swing (12)',
        'men give and take (8) neighbor swing (8)',
        'partner swing (8) men poussette (8)',
        'neighbor swing (8) men starburst (8)',
        'neighbor swing (8) ladies revolving door (8)',
        'partner swing (8) partner cross trails (8)',
        'partner swing (8) square through (8)',
        'partner swing (8) pass the ocean (8)',
        // Or only after it.
        'box the gnat (4) neighbor swing (12)',
        '(4) box the gnat (12) neighbor swing',
        'star through (4) and swing your neighbor (12)',
        'gypsy (8) and swing your partner (8)',
        'swing (8) circle left (8) neighbor swing (8)',
        'swing (8) next neighbor swing (8) partner swing (8)',
      ]) {
        final whole = typed(line);
        expect(whole, hasLength(1), reason: line);
        final said = whole.single;
        expect(said.isCustom || said.note != null, isTrue, reason: line);
        // And it is for its dancers, not for its counts or words.
        final counted = splitCountedFigures(
          canonicalizeText(line, Dialect.larksRobins),
        )!;
        final parts = readCountedParts(counted, typed);
        expect(parts, isNotNull, reason: line);
        final figures = parts!.expand((part) => part.figures);
        expect(figures.any((f) => f.isCustom), isFalse, reason: line);
        expect(leaveDancersOpen(parts), isTrue, reason: line);
      }
      for (final line in [
        // They are named, or nobody else is.
        'neighbor swing (8) men roll away partner (4)',
        'men allemande left (4) men roll away (4) partner swing (8)',
        'roll away neighbor (4) partner swing (12)',
        // One of the ones leads it.
        'ones do si do (8) figure eight (8)',
        'ones swing (16) contra corners (16)',
        // An `R` in words the app reads is no dancer.
        'R & L through (8) chain (8)',
        'down the center (8) partner swing (8)',
        'circle left (8) square through (8)',
        // Nobody is named before it, or the same dancers.
        'swing (8) circle left (8)',
        'circle left (8) swing (8)',
        'down the hall (6) turn alone (2) swing (8)',
        'everyone turn alone (4) swing (12)',
        'star promenade (4) swing (12)',
        'partner do si do (8) swing (8)',
        'partner swing (8) promenade across (8)',
        'neighbor do si do (8) neighbor swing (8)',
        // Everyone, whoever danced the one before.
        'neighbor swing (8) down the hall (6) turn alone (2)',
        'ladies chain (8) down the hall (8)',
        'ladies chain (8) circle left (8)',
        'ones down the center (8) ones turn alone (2) ones up the center (6)',
        'ones down the center (8) everyone turn alone (8)',
        // The usual dancers of this one are those who were named.
        'neighbors do si do (8) allemande right 1 1/2 (8)',
        // Whom they roll away is no doubt about who does.
        'circle left (8) roll away neighbor (4)',
        // Those named after it are the same, or none that it may be for.
        'box the gnat (4) partner swing (12)',
        'swing (8) partner do si do (8) neighbor swing (8)',
        'partner do si do (8) swing (8) neighbor do si do (8)',
        'swing (8) ladies chain (8)',
        'mad robin (6) partner swing (10)',
        // The usual role is the one that was named, or the only one.
        'chain (8) men chain (8)',
        'men chain (8) ladies chain (8)',
        'men allemande left (8) partner swing (8) promenade across (8)',
        'ladies chain (8) partner swing (8) chain (8)',
        'neighbor swing (8) chain (8)',
        'ladies allemande right (8) hey (8)',
        'neighbor balance (8) circle left (8)',
        'neighbor do si do (8) balance (8)',
        // The app asks for the dancers of this one.
        'partner swing (8) pass through (4)',
        'men allemande left (8) pass through (4)',
      ]) {
        final read = typed(line);
        expect(read.length, greaterThan(1), reason: line);
        expect(read.map((f) => f.note), everyElement(isNull), reason: line);
      }
      // Everyone is one of these.
      for (final who in [
        'partner',
        'next neighbor',
        'shadow',
        'opposite',
        'trail buddy',
      ]) {
        final line = '$who do si do (8) turn alone (4)';
        expect(typed(line), hasLength(2), reason: line);
      }
      expect(typed('couples lead up (8) turn alone (4)'), hasLength(2));
      expect(typed('contra corners (8) partner swing (8)'), hasLength(2));
      expect(typed('circle left (8) swing (8)').map((f) => f.assumedSubject), [
        false,
        true,
      ]);
    });

    test('is not read when a figure has words left over', () {
      for (final line in [
        // They may say who dances it, or the next.
        'ones down the center (8) up the center with partner (8)',
        'women circle left (8) circle right with partner (8)',
        'women turn alone (4) turn alone facing partner (4)',
        'men star left (8) star right (hand to partner) (8)',
        'ladies allemande right (8) balance to partner (4)',
        'neighbor swing (ones end facing down) (8) down the hall (8)',
        'neighbor allemande left (ladies to the center) (8) star right (8)',
        'pass through to the next (4) swing (12)',
        'circle left zork (8) chain (8)',
        'circle left with the actives (8) chain (8)',
        'chain (men start) (8) circle left (8)',
        'circle left with third couple (8) turn alone (4)',
        'swing (neighbor) (8) circle left (8)',
        'circle left with neighbors (8) swing (8)',
        'pass through to new neighbors (4) swing (12)',
        // Or when.
        'men circle left (8) women circle right (while men circle left) (8)',
        'balance wave (4) neighbor swing (12)',
        'men allemande left (4) balance wave (4)',
        '(8) Balance and zork (8) Neighbor swing',
        'balance and zork (8) neighbor swing (8)',
        // Or what else is danced.
        'ladies chain, zork (8) partner swing (8)',
        'down the hall and turn alone, zork (8) partner swing (8)',
        'partner swing (face across) (8) circle left (8)',
        'circle left (8) partner swing, zork (8)',
      ]) {
        expect(split(line), isNotNull, reason: line);
        expect(typed(line), undivided(line), reason: line);
      }
    });

    test('leaves open every part that others may have in a figure', () {
      const kinds = {
        ParamKind.dancerSet,
        ParamKind.dancerPair,
        ParamKind.dancerList,
      };
      final pair = RegExp(
        r'partners$|neighbors$|shadows$',
        caseSensitive: false,
      );
      final seen = <String>{};
      CountedPart part(String text, Figure figure) =>
          (text: text, figures: [figure], beats: 8, lines: ['(8) $text']);
      CountedPart swing(String who, String text) => part(
        '$text swing',
        testFigure(move: 'swing', params: {'who': who, 'beats': 8}),
      );
      for (final taxonomy in [contraTaxonomy, ecdTaxonomy]) {
        for (final move in taxonomy.moves.values) {
          final figure = testFigure(move: move.id, params: const {'beats': 8});
          final usual = taxonomy.effectiveParams(figure);
          for (final MapEntry(key: param, value: spec) in move.params.entries) {
            final who = usual[param];
            if (!kinds.contains(spec.kind) || who is! String) continue;
            if (who == ParamVocab.unspecified || who == 'everyone') continue;
            final what = '${move.id}.$param';
            final bare = part(move.displayName, figure);
            if (pair.hasMatch(who)) {
              final others = who == 'partners'
                  ? swing('neighbors', 'neighbor')
                  : swing('partners', 'partner');
              expect(leaveDancersOpen([others, bare]), isTrue, reason: what);
              expect(leaveDancersOpen([bare, others]), isTrue, reason: what);
            } else {
              final others = who.startsWith('role1') || who == 'ones'
                  ? swing('role2s', 'role2s')
                  : swing('role1s', 'role1s');
              expect(leaveDancersOpen([others, bare]), isTrue, reason: what);
            }
            seen.add(what);
          }
        }
      }
      // And any figure after one that only some danced, or after words that don't
      // read, but one that the app asks for the dancers of.
      final unread = part(
        'zork',
        customFigure('zork', beats: 8, origin: CustomOrigin.importGap),
      );
      final asks = <String>{};
      for (final taxonomy in [contraTaxonomy, ecdTaxonomy]) {
        for (final move in taxonomy.moves.values) {
          if (move.id == customMove) continue;
          final figure = testFigure(move: move.id, params: const {'beats': 8});
          final bare = part(move.displayName, figure);
          bool isOpenAfter(List<CountedPart> before) =>
              before.any((part) => leaveDancersOpen([part, bare]));
          final after = isOpenAfter([
            swing('role1s', 'role1s'),
            swing('role2s', 'role2s'),
          ]);
          expect(isOpenAfter([unread]), after, reason: move.id);
          if (after) continue;
          asks.add(move.id);
          expect(
            taxonomy.unstatedRequiredParams(figure),
            isNotEmpty,
            reason: move.id,
          );
        }
      }
      expect(asks, contains('pass_through'));
      expect(
        seen,
        containsAll([
          'swing.who',
          'chain.who',
          'hey.pass1',
          'roll_away.who',
          'roll_away.whom',
          'give_and_take.whom',
          'starburst.whom',
          'revolving_door.whom',
          'cross_trails.who2',
          'square_through.who2',
          'pass_the_ocean.center',
          'pass_the_ocean.sides',
          'figure_8.lead',
        ]),
      );
    });

    test('is not read when a figure leaves its count over', () {
      final shorthands = ShorthandMappings([
        ShorthandMapping(
          token: 'combo',
          figures: [...typed('petronella'), ...typed('partner swing')],
        ),
      ]);
      List<Figure> read(String line) => parseFreeTextFigureEntry(
        line,
        danceForm: DanceForm.contra,
        shorthands: shorthands,
      );
      expect(read('combo'), hasLength(2));
      const line = 'circle left (8) combo (8)';
      expect(
        read(line).single.note ?? read(line).single.params['text'],
        contains('combo'),
      );
      expect(read('neighbor balance (4) combo (12)'), hasLength(1));
    });

    test("may have the caller's own word that starts or ends with `+`", () {
      final shorthands = ShorthandMappings([
        for (final (token, line) in [
          ('ps', 'partner swing'),
          ('ps+', 'petronella'),
          ('-ns', 'neighbor swing'),
          ('ns', 'hey'),
          ('then home', 'star left'),
          ('home', 'circle left'),
          ('star left', 'neighbor swing'),
        ])
          ShorthandMapping(token: token, figures: typed(line)),
      ]);
      for (final (line, expected) in [
        ('ps+ (8) ps (8)', ['petronella', 'swing']),
        ('ps (8) ps+ (8)', ['swing', 'petronella']),
        ('ps (8) -ns (8)', ['swing', 'swing']),
        ('(8) ps (8) then home', ['swing', 'star']),
        // A sign that joins the two is no part of them.
        ('ps (8) + ps (8)', ['swing', 'swing']),
        ('ps (8), home (8)', ['swing', 'circle']),
        // Nor is the word that does, whose own `+` is another word's part.
        ('ps (8) and star left (8)', ['swing', 'swing']),
        ('(8) ps and (8) star left', ['swing', 'swing']),
        ('ps (8) and ps+ (8)', ['swing', 'petronella']),
        ('ps (8) and + ps (8)', ['swing', 'swing']),
      ]) {
        final read = parseFreeTextFigureEntry(
          line,
          danceForm: DanceForm.contra,
          shorthands: shorthands,
        );
        expect(read.map((f) => f.move), expected, reason: line);
      }
    });

    test('names the words of its figures', () {
      bool any(String line, String words) =>
          anyCountedFigure(line, (figure) => figure == words);
      expect(any('ps (8) and hey (8)', 'hey'), isTrue);
      expect(any('ps (8) and hey (8)', 'and hey'), isTrue);
      expect(any('ps (8) and hey+ (8)', 'hey+'), isTrue);
      expect(any('ps (8) + hey (8)', 'hey'), isTrue);
      expect(any('(8) ps (8) hey', 'ps'), isTrue);
      expect(any('hey, (8) ps (8)', 'hey,'), isTrue);
      expect(any('ps (8) and hey (8)', 'swing'), isFalse);
      expect(any('ps; hey (8)', 'hey'), isFalse);
      expect(any('ps; star left (8) hey (8)', 'hey'), isTrue);
      expect(any('ps (8) ns (8); hey', 'ns'), isTrue);
    });

    test('has a balance in the move it belongs to, with both counts', () {
      final gnat = typed('neighbor right hand balance (4) box the gnat (4)');
      expect(moves(gnat), [('box_the_gnat', 8)]);
      expect(gnat.single.params['who'], 'neighbors');
      expect(gnat.single.params['balance'], isTrue);
      final swing = typed('neighbor balance (4) and swing (12)');
      expect(moves(swing), [('swing', 16)]);
      expect(swing.single.params['prefix'], 'balance');
      expect(swing.single.note, isNull);
    });

    test('leaves open whose a balance after another figure is', () {
      for (final line in [
        "rory o'more right (4) balance (4) partner swing (8)",
        'pass the ocean (4) balance (4) neighbor swing (8)',
        'partner allemande left (4) balance (4) partner swing (8)',
        'ladies form a long wave (4) balance (4) partner swing (8)',
        'men allemande left (4) balance (4) partner swing (8)',
        'give and take (4) balance (4) partner swing (8)',
      ]) {
        expect(typed(line), undivided(line), reason: line);
      }
      for (final line in [
        // It says whose it is.
        'men allemande left (4) partner balance (4) partner swing (8)',
        'pass through (4) balance the ring (4) petronella (4)',
        'ladies chain (8) balance ring (4) petronella (4)',
      ]) {
        final read = typed(line);
        expect(read, hasLength(2), reason: line);
        expect(read.map((f) => f.note), everyElement(isNull), reason: line);
      }
      // One that nothing is before is its move's.
      expect(typed('balance (4) partner swing (12)'), hasLength(1));
      expect(moves(typed('balance (4) partner swing (12)')), [('swing', 16)]);
    });

    test('leaves open who swings after one role balances', () {
      for (final who in ['women', 'men', 'larks', 'ravens', 'ones', 'W1']) {
        for (final next in ['swing', 'box the gnat']) {
          final line = '$who balance (4) $next (12)';
          expect(typed(line), undivided(line), reason: line);
        }
        final both = '$who balance (4) $who swing (12)';
        expect(moves(typed(both)), [('swing', 16)], reason: both);
      }
      expect(moves(typed('neighbor balance (4) swing (12)')), [('swing', 16)]);
      // Also in the words of a dialect.
      const follows = 'follows balance (4) swing (12)';
      List<Figure> read({required bool splitCounts}) =>
          parseFreeTextFigureEntry(
            follows,
            danceForm: DanceForm.contra,
            dialect: Dialect.leadsFollows,
            splitCounts: splitCounts,
          );
      expect(read(splitCounts: true), read(splitCounts: false));
    });

    test('has a balance of its own when it says so', () {
      expect(moves(typed('(4) balance the ring (4) spin to the right')), [
        ('petronella', 8),
      ]);
      // The balance that the count alone makes of a square through is this one.
      expect(moves(typed('(4) balance (8) square through')), [
        ('square_through', 12),
      ]);
      // It is counted twice where it can't be, so nothing is read.
      for (final line in [
        '(4) balance the ring (8) square through',
        'balance the ring (4) square through (8)',
        '(4) balance; (8) square through',
      ]) {
        expect(
          typed(line).where((f) => f.params['balance'] == true),
          isEmpty,
          reason: line,
        );
      }
      for (final line in [
        '(4) balance (8) square through',
        '(4) balance the ring (8) square through',
      ]) {
        expect(typed(line, form: DanceForm.ecd), hasLength(1), reason: line);
      }
      // Another figure's balance is no other's.
      expect(moves(typed('balance and swing (8) square through (8)')), [
        ('swing', 8),
        ('square_through', 8),
      ]);
      // One that says so has its own.
      expect(
        moves(typed('(4) balance (4) neighbor balance and box the gnat')),
        [('balance', 4), ('box_the_gnat', 4)],
      );
      expect(
        typed('(4) balance (8) balance and square through').single.isCustom,
        isTrue,
      );
      // No balance takes longer than its move, so these count something else.
      for (final line in [
        '(12) neighbor balance (4), swing',
        '(20) balance (4), swing (12), circle left',
        'neighbor balance (12) swing (4)',
      ]) {
        expect(typed(line), hasLength(1), reason: line);
        expect(typed(line).single.isCustom, isTrue, reason: line);
      }
      expect(moves(typed('neighbor balance (8) swing (8)')), [('swing', 16)]);
    });

    test('has no figure of more beats than one can have', () {
      expect(moves(typed('partner balance (60) partner swing (60)')), [
        ('balance', 60),
        ('swing', 60),
      ]);
      expect(moves(typed('partner balance (32) partner swing (32)')), [
        ('swing', 64),
      ]);
    });

    test('is one figure where only its words together read', () {
      final read = typed('balance the ring (4) spin to the right (4)');
      expect(moves(read), [('petronella', 8)]);
      expect(read.single.note, isNull);
      // Neither of these does alone.
      final both = typed('partners california (2) twirl (2)');
      expect(moves(both), [('california_twirl', 4)]);
      // Not after a figure that isn't a balance: they may be two.
      for (final line in [
        'partners siding (8) left shoulder (8)',
        'petronella (8) reverse (8)',
        'petronella (8) spin to the right (12)',
        'down the hall (8) backward (8)',
        'circle left (8) 3 places (8)',
        'partner allemande (8) left (8)',
        'turn single (4) left (4)',
        "rory o'more (8), left (8)",
        '(4) half (4) hey',
      ]) {
        expect(typed(line), undivided(line), reason: line);
      }
    });

    test('stays whole when one of its figures has no count', () {
      for (final line in [
        'neighbor swing (8), circle left, partner swing (8)',
        'ladies chain, star left (8), partner swing (8)',
        '(8) circle left and star left (8) partner swing',
        for (final joint in [
          '/',
          '->',
          '|',
          ' - ',
          ' – ',
          'into',
          'followed by',
        ])
          'ladies chain $joint star left (8) partner swing (8)',
      ]) {
        expect(typed(line), hasLength(1), reason: line);
      }
      // A joint may be inside one.
      expect(
        typed('partner balance and swing (8) right and left through (8)'),
        hasLength(2),
      );
    });

    test('stays whole when one of its figures does not read', () {
      expect(typed('zork (8) partner swing (8)').single.isCustom, isTrue);
      final read = typed('partner swing (8) zork (8)');
      expect(read.single.isCustom, isTrue);
      expect(read.single.params['text'], 'partner swing (8) zork (8)');
    });

    test('with a `;` in it is read by its `;`s first', () {
      final list = typed('partner swing (8); turn alone (4)');
      expect(moves(list), [('swing', 8), ('turn_alone', 4)]);
      expect(
        list.last.params,
        typed('partner swing; turn alone (4)').last.params,
      );
      expect(
        moves(typed('partner swing (8) circle left (8); ladies chain (8)')),
        [('swing', 8), ('circle', 8), ('chain', 8)],
      );
      // It says that these are two figures.
      expect(moves(typed('neighbor balance (4); then neighbor swing (12)')), [
        ('balance', 4),
        ('swing', 12),
      ]);
      // Unless only their words together read, as for the grammar.
      expect(moves(typed('balance the ring (4); spin to the right (4)')), [
        ('petronella', 8),
      ]);
    });

    test('is a shorthand of the caller\'s before it is split', () {
      const line = 'partner do si do (8) partner swing (8)';
      final read = parseFreeTextFigureEntry(
        line,
        danceForm: DanceForm.contra,
        shorthands: ShorthandMappings([
          ShorthandMapping(token: line, figures: typed('hey')),
        ]),
      );
      expect(read.single.move, 'hey');
    });

    test('is a shorthand with a count of its own too', () {
      const token = 'balance (4) zork';
      // The 12 is no more than the count of the last figure would be.
      for (final line in ['$token (16)', '(16) $token', '$token (12)']) {
        final read = parseFreeTextFigureEntry(
          line,
          danceForm: DanceForm.contra,
          shorthands: ShorthandMappings([
            ShorthandMapping(token: token, figures: typed('partner swing')),
            ShorthandMapping(token: 'zork', figures: typed('hey')),
          ]),
        );
        expect(moves(read).single.$1, 'swing', reason: line);
      }
    });

    test('keeps the dancers that one figure has from another', () {
      const line = 'women set (4), turn single right (4)';
      for (final form in [DanceForm.ecd, DanceForm.contra]) {
        final steps = typed(line, form: form).single.subFigures;
        expect(steps.map((f) => f.params['who']), [
          ['role2s'],
          ['role2s'],
        ]);
      }
      for (final line in [
        'ones cross (4) cast off (4)',
        'women set (4) turn single right (4)',
      ]) {
        expect(typed(line).single.isCustom, isTrue, reason: line);
      }
      // Nobody is named before this one, or it says who dances it.
      expect(typed('circle left (8) cast off (8)'), hasLength(2));
      expect(typed('swing (8) cast off (8)'), hasLength(2));
      expect(typed('women set (4) women turn single (4)'), hasLength(2));
      expect(typed('partner swing (8) pass through (4)'), hasLength(2));
    });

    test('has a figure that its form borrows', () {
      final read = typed('partner swing (8) partner siding (8)');
      expect(moves(read), [('swing', 8), ('ecd_siding', 8)]);
    });

    test('that ends with a facing is read as before', () {
      final hall = typed('down the hall (6) face partner (2)').single;
      expect(hall.move, 'down_the_hall');
      expect(hall.note, contains('face partner'));
      expect(
        typed('partner swing (12); face down (4)').single.isCustom,
        isTrue,
      );
    });

    test('is not split in a square dance', () {
      final formOfTaxonomy = parseFreeTextFigureEntry(
        'allemande left (8) swing (8)',
        taxonomy: shippedTaxonomies.forForm(DanceForm.square),
      );
      expect(formOfTaxonomy.single.isCustom, isTrue);
      for (final (line, move) in [
        ('allemande left (8) swing (8)', 'custom'),
        ('(8) petronella (8) long lines forward and back', 'petronella'),
        ('down the hall [8] partner promenade across [8]', 'down_the_hall'),
      ]) {
        expect(typed(line), hasLength(2), reason: line);
        final read = typed(line, form: DanceForm.square);
        expect(read.single.move, move, reason: line);
      }
    });

    test('is read so in an English dance', () {
      expect(
        moves(
          typed(
            'partners set (4) partners turn single (4)',
            form: DanceForm.ecd,
          ),
        ),
        [('ecd_set', 4), ('ecd_turn_single', 4)],
      );
      // Whose heys can be for three or four dancers too.
      for (final (beats, figures) in [(4, 1), (8, 2)]) {
        expect(
          typed(
            'half mirror hey ($beats) partners set (4)',
            form: DanceForm.ecd,
          ),
          hasLength(figures),
        );
      }
    });
  });

  group("a Caller's Companion contra line", () {
    test('is read as its figures, each with its own count', () async {
      expect(moves(await _imported('(8) Partner do si do (8) Partner swing')), [
        ('do_si_do', 8),
        ('swing', 8),
      ]);
      expect(moves(await _imported('Circle left (8) Partner swing (8)')), [
        ('circle', 8),
        ('swing', 8),
      ]);
    });

    test('keeps what it read as when that says more', () async {
      // Who turns, which the second figure's own words don't say.
      final turn = await _imported('Women set (4), turn single (4)');
      expect(turn.single.subFigures.map((f) => f.params['who']), [
        ['role2s'],
        ['role2s'],
      ]);
      // A number that may be no count stays in the line's words.
      const zork = 'Circle zork (4) Partner swing (12)';
      expect((await _imported(zork)).single.params['text'], zork);
      const circle = 'Circle left (4) Partner zork (12)';
      expect((await _imported(circle)).single.note, '(4) Partner zork (12)');
      // But figures it read without their counts get those.
      expect(moves(await _imported('Petronella (8), partner swing (8)')), [
        ('petronella', 8),
        ('swing', 8),
      ]);
    });

    test('has a balance in the move it belongs to, with both counts', () async {
      final read = await _imported('(4) N RH balance (4) Box the gnat');
      expect(moves(read), [('box_the_gnat', 8)]);
      expect(read.single.params['who'], 'neighbors');
    });

    test('has the passes of its hey', () async {
      final read = await _imported(
        '(2) Partner allemande left 1/2 (6) Hey 1/2 (WR;NL;MR)',
      );
      expect(moves(read), [('allemande', 2), ('hey', 6)]);
      expect(read.last.params['pass2'], 'neighbors');
    });

    test('keeps the figures it reads beside one that it does not', () async {
      final read = await _imported('(8) Partner swing (8) Zork, and more,');
      expect(moves(read), [('swing', 8), ('custom', 8)]);
      expect(read.last.params['text'], 'Zork, and more');
      final joined = await _imported('(8) Partner swing (8) and zork');
      expect(joined.last.params['text'], 'and zork');
    });

    test('is split where it has a `;` too, but folds no balance', () async {
      final read = await _imported(
        '(4) Neighbor balance; (12) Neighbor swing (8) Circle left',
      );
      expect(moves(read), [('balance', 4), ('swing', 12), ('circle', 8)]);
      // It doesn't count the balance twice either.
      final through = await _imported('(4) Balance; (8) Square through');
      expect(through.where((f) => f.params['balance'] == true), isEmpty);
    });

    test('is a figure for each count, even where one could hold both', () {
      expect(moves(typed('down the hall (6) and turn alone (2)')), [
        ('down_the_hall', 6),
        ('turn_alone', 2),
      ]);
    });

    test('is one figure for two that read only together', () async {
      for (final line in [
        '(4) Balance the ring; (4) spin to the right',
        '(4) Balance the ring (4) spin to the right',
      ]) {
        final read = await _imported(line);
        expect(moves(read), [('petronella', 8)], reason: line);
        expect(read.single.note, isNull, reason: line);
      }
      // Not several figures.
      final several = await _imported(
        '(4) Balance the ring (8) spin to the right, partner swing',
      );
      expect(moves(several), [('balance_the_ring', 4), ('custom', 8)]);
      const twice =
          '(4) Balance the ring (4) spin to the right '
          '(4) Balance the ring (4) spin to the right';
      expect(moves(await _imported(twice)), [
        ('petronella', 8),
        ('petronella', 8),
      ]);
    });

    test('is not one figure with words left over, or too many beats', () async {
      // `circle left, swing` is a circle with a note.
      expect(moves(await _imported('(8) Circle left (8) zork')), [
        ('circle', 8),
        ('custom', 8),
      ]);
      final sides = await _imported(
        'Ones swing while twos circle left (8) then bend the line (8)',
      );
      expect(moves(sides), [(meanwhileMove, 8), ('custom', 8)]);
      expect(
        moves(await _imported('(60) Balance the ring (60) spin to the right')),
        [('balance_the_ring', 60), ('custom', 60)],
      );
    });

    test('is as it was in a square dance', () async {
      final read = await _imported(
        '(8) Allemande left (8) Swing',
        type: 'Square',
      );
      expect(read, hasLength(1));
    });

    test('has a facing in the walk down the hall before it', () async {
      final read = await _imported('(6) Down the hall (2) Face neighbor');
      expect(moves(read), [('down_the_hall', 8)]);
      expect(read.single.params['ender'], hallEnderFace);
    });

    test('loses no figure that it read as', () async {
      // Without their counts, since one of them has none.
      for (final line in [
        'Partner swing (8), circle left 3/4, pass through (8)',
        'Star left 1x, neighbors do si do (8), partner swing (8)',
        'Neighbor swing (8), circle left, partner swing (8)',
        'Ladies chain, star left (8), partner swing (8)',
        'Down the hall four in line (8), neighbor swing, ladies chain (8)',
      ]) {
        final read = moves(await _imported(line));
        expect(read, hasLength(3), reason: line);
        expect(read.map((f) => f.$1), isNot(contains('custom')), reason: line);
      }
      // A contra dance borrows these figures, but with no count between them.
      for (final line in [
        '(4) men face partner, (4) ladies cross',
        '(8) partner set (8) face down',
        'women face down (8), men cross (8)',
      ]) {
        final read = (await _imported(
          line,
        )).expand((f) => f.isContainer ? f.subFigures : [f]);
        expect(read, hasLength(2), reason: line);
        expect(read.any((f) => f.isCustom), isFalse, reason: line);
      }
    });

    test('is as it was where one of its figures has no count', () async {
      for (final line in [
        for (final joint in ['&', '+', 'and', 'then', ','])
          'Circle left zork $joint star left (8) partner swing (8)',
        'Ones swing while twos circle left, star left (8) partner swing (8)',
      ]) {
        final read = (await _imported(line)).single;
        final note = read.isContainer ? read.subFigures.last.note : read.note;
        expect(note, endsWith('star left (8) partner swing (8)'), reason: line);
      }
      // Or has words over.
      final zork = await _imported('Circle left zork (8) partner swing (8)');
      expect(zork.single.note, 'zork (8) partner swing (8)');
    });

    test('is as it was where it leaves open who dances one', () async {
      for (final line in [
        '(4) N1 Right Hand Balance (2) pull by R (2) N2 pull by L',
        '(4) New N Right Hand Balance (4) Box the gnat',
        '(8) Women star right (8) star left',
        '(8) Neighbor do si do (8) swing',
        // The dancers are in words that aren't read.
        '(8) Ones down the middle (8) up the center',
        "(8) 1's down the center (8) up the center",
        '(8) Actives down the center (2) turn alone (6) up the center',
        '(8) First couple zork (8) up the center',
        "(8) One's down the hall (8) up the hall",
        '(8) W star right (8) star left',
        '(8) M down the hall (8) up the hall',
        '(8) G down the hall (8) up the hall',
        '(8) L zork (8) star left',
        '(8) R zork (8) star left',
        '(8) 1C down the hall (8) up the hall',
        '(4) W zork (4) balance (8) partner swing',
        '(4) Men zork (4) balance (8) partner swing',
        '(8) Ravens star right (8) star left',
        '(4) Those facing out form a wave (4) balance (8) partner swing',
        '(4) Corners balance (12) swing',
        for (final next in [
          'swing',
          'men roll away',
          'chain',
          'circle left',
          'down the hall',
          'long lines',
          'right and left through',
          'balance the ring',
        ])
          '(8) Zork (8) $next',
      ]) {
        final read = await _imported(line);
        expect(read.single.isCustom, isTrue, reason: line);
      }
      // It says who dances what comes after the text.
      expect(moves(await _imported('(8) Zork (8) Partner swing')), [
        ('custom', 8),
        ('swing', 8),
      ]);
      expect(moves(await _imported('(8) Zork (8) everyone circle left')), [
        ('custom', 8),
        ('circle', 8),
      ]);
      // Or nothing is before it.
      expect(moves(await _imported('(8) Circle left (8) zork')), [
        ('circle', 8),
        ('custom', 8),
      ]);
    });

    test('with a count for all of it is read as before', () async {
      expect(
        moves(
          await _imported('(16) Partner promenade across (8), ladies chain'),
        ),
        [('promenade', 8), ('chain', 8)],
      );
      expect(moves(await _imported('(12) Neighbor balance (4), swing')), [
        ('swing', 12),
      ]);
    });

    test('is not cut in the middle of a phrase', () async {
      final read = await _imported('Lines of (4) down the hall (8)');
      expect(read.single.params['text'], 'Lines of (4) down the hall (8)');
    });

    test('keeps the one count it has for the whole line', () async {
      expect(moves(await _imported('(16) Partner balance and swing')), [
        ('swing', 16),
      ]);
      // Written after it too, and where the line is left as text.
      final text = await _imported('Zork (100), then partner swing (16)');
      expect(moves(text), [('custom', 16)]);
      expect(text.single.params['text'], 'Zork (100), then partner swing');
    });
  });
}

/// The figures a Caller's Companion text export imports for one body line.
Future<List<Figure>> _imported(String line, {String type = 'Contra'}) async {
  final adapter = CallersCompanionTextAdapter();
  final discovered = await adapter.discover(
    ImportRequest(payload: 'Test Dance\nType: $type\n\nA1   $line\n'),
  );
  final draft = adapter.parse(await adapter.fetch(discovered.single));
  return switch (draft.dance.figuresSource) {
    DecodedFigures(:final figures) => figures,
    UnreadableFigures() => throw StateError('figures did not decode'),
  };
}
