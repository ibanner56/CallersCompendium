import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// What a Caller's Box line used to say only in a figure's note and now says in
/// its params: whom a hey ends facing, the two-faced line a weave ends in, a
/// weave to a partner or shadow named by the word, and a swing that finishes
/// proper (the maintainer, 2026-12-29: a note is free text, so what it says
/// belongs in a field).
///
/// Each wording is quoted from the corpus with a dance id that writes it,
/// unless marked "Not corpus wording".

Figure _one(String text, [int beats = 8]) {
  final figures = parseFigureLines(
    text,
    beats: beats,
    frontEnd: tcbFigureFrontEnd,
  );
  expect(figures, hasLength(1), reason: text);
  return figures.single;
}

void main() {
  group('a hey and whom it ends facing', () {
    for (final (id, line, length, target, note) in const [
      // Three passes of a half hey: it stops at the next neighbors.
      (
        'dance 1182',
        'Hey 1/2 (WR;PL;MR); face N2',
        'lessThanHalf',
        'nextNeighbors',
        null,
      ),
      (
        'dance 10023',
        'Hey 1/2 with hands (PR;ML;NR); face N2',
        'lessThanHalf',
        'nextNeighbors',
        'with hands',
      ),
      // Every pass listed: the length stands.
      (
        'dance 18028',
        'Hey 1/2 (WR;PL;MR;N2L~); face N3',
        'half',
        'thirdNeighbors',
        'last pass partial',
      ),
      (
        'dance 12384',
        'Hey 1/2 with hands (NR;ML;PR;WL); face N0',
        'half',
        'prevNeighbors',
        'with hands',
      ),
      (
        'dance 289',
        'Hey 1/2 (WR;NL;MR;PL~); face shadow',
        'half',
        'shadows',
        'last pass partial',
      ),
      (
        'dance 234',
        'Hey 1/2 (WR;NL;MR;PL~); face next',
        'half',
        'nextNeighbors',
        'last pass partial',
      ),
      (
        'dance 2462',
        'Hey 1/2 (WR;N3L;MR;PL~); face shadow (new partner)',
        'half',
        'shadows',
        'last pass partial; new partner',
      ),
      (
        'dance 18631',
        'Ricochet hey 1/2 (WR;N1L;M ricochet;N1L~); face N2',
        'half',
        'nextNeighbors',
        'last pass partial',
      ),
      (
        'dance 14676',
        'Hey (ML;NR;WL;PR;ML;NR;WL;PR~); face partner',
        'full',
        'partners',
        'last pass partial',
      ),
      // Not corpus wording: every pass, though the last is not marked partial.
      (
        'four passes',
        'Hey 1/2 (WR;PL;MR;NL); face N2',
        'half',
        'nextNeighbors',
        null,
      ),
    ]) {
      test('$id: "$line"', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['length'], length);
        expect(f.params['meetTarget'], target);
        expect(f.note, note);
        expect(contraTaxonomy.validateFigure(f), isEmpty);
      });
    }

    // The facing stays a note: the list is neither every pass nor the three
    // the maintainer ruled on, or the facing names no pair a hey can meet.
    for (final (id, line, length, note) in const [
      (
        'dance 14791',
        'Hey (WR;PL;MR;N2L;WR;PL;MR); face N2',
        'full',
        'face N2',
      ),
      (
        'dance 6894',
        'Ricochet hey 1/2 (M ricochet;N2L;W ricochet); face N2',
        'half',
        'face N2',
      ),
      (
        'dance 16883',
        'Hey 1/2 (WR;NL;MR;PL~); face out',
        'half',
        'last pass partial; face out',
      ),
      (
        'three passes to someone else, not corpus wording',
        'Hey 1/2 (WR;PL;MR); face partner',
        'half',
        'face partner',
      ),
      (
        'three passes to N2 in other words, not corpus wording',
        'Hey 1/2 (WR;PL;MR); face next neighbor',
        'half',
        'face next neighbor',
      ),
    ]) {
      test('$id: "$line" keeps the note', () {
        final f = _one(line);
        expect(f.move, 'hey');
        expect(f.params['length'], length);
        expect(f.params, isNot(contains('meetTarget')));
        expect(f.note, note);
      });
    }
  });

  group('a weave the line', () {
    test('dance 13694: form two-faced line is the allemande ender', () {
      final f = _one(
        'Weave the line with partner (L;R to N2; R); form two-faced line',
        6,
      );
      expect(f.move, 'zig_zag');
      expect(f.params['ender'], 'allemande');
      expect(f.note, 'L;R to N2; R');
    });

    test('dance 19327: with whom stays the note beside it', () {
      final f = _one(
        'Weave the line with partner (L;R to N2; R); form two-faced line '
        'with N2',
        6,
      );
      expect(f.params['ender'], 'allemande');
      expect(f.note, 'L;R to N2; R; form two-faced line with N2');
    });

    test('only a two-faced line, and only after a weave', () {
      // Not corpus wording.
      final line = _one('Weave the line with partner (L;R to N2); form ring');
      expect(line.params, isNot(contains('ender')));
      final other = _one('Partner swing; form two-faced line');
      expect(other.params, isNot(contains('ender')));
      expect(other.note, 'form two-faced line');
    });

    for (final (id, line, places, destination) in const [
      (
        'dance 14434',
        'Weave the line with neighbor (L;R to S1; R;L to partner)',
        2,
        'partners',
      ),
      (
        'dance 15791',
        'Weave the line with neighbor N2 (R;L to shadow S1; L;R to shadow S2)',
        2,
        'secondShadows',
      ),
      (
        'dance 11192',
        'Weave the line with neighbor N2 (L;R to partner)',
        null,
        'partners',
      ),
      (
        'dance 14220',
        'Weave the line with neighbor (R;L to shadow)',
        null,
        'shadows',
      ),
    ]) {
      test('$id: "$line"', () {
        final f = _one(line);
        expect(f.move, 'zig_zag');
        expect(f.params['places'], places);
        expect(f.params['destination'], destination);
        expect(f.note, isNull);
      });
    }

    test('dance 19808: a shadow no code names stays the note', () {
      final f = _one('Weave the line with neighbor (R;L to shadow S-1)', 4);
      expect(f.params, isNot(contains('destination')));
      expect(f.note, 'R;L to shadow S-1');
    });
  });

  group('a swing that finishes proper', () {
    test('ends facing up, and keeps the words', () {
      final f = _one('Ones swing; finish proper');
      expect(f.params['endFacing'], 'up');
      expect(f.note, 'finish proper');
      final centre = _one('Partner swing (in center); finish proper');
      expect(centre.params['endFacing'], 'up');
      expect(centre.note, 'in center; finish proper');
    });

    test('a facing the line states wins, in either order', () {
      // Not corpus wording.
      for (final line in [
        'Ones swing; finish proper; face down',
        'Ones swing; face down; finish proper',
      ]) {
        final f = _one(line);
        expect(f.params['endFacing'], 'down', reason: line);
        expect(f.note, 'finish proper', reason: line);
      }
    });

    test('a facing the param cannot hold leaves the swing its notes', () {
      // Dance 16845; the other two are not corpus wording.
      for (final line in [
        'Ones swing; finish proper; face partner',
        'Ones swing; face neighbor; finish proper',
        'Ones swing; finish proper; ones face down',
      ]) {
        final f = _one(line);
        expect(f.params, isNot(contains('endFacing')), reason: line);
        expect(f.note, line.substring('Ones swing; '.length));
      }
    });

    test('a side of a meanwhile reads it too', () {
      final f = _one(
        '[Ones and twos] Circle left 1 || Threes swing; finish proper',
      );
      expect(f.isMeanwhile, isTrue);
      expect(f.subFigures.last.params['endFacing'], 'up');
    });

    test('another front end keeps only the note', () {
      final f = parseFigureLines('Partner swing; finish proper').single;
      expect(f.move, 'swing');
      expect(f.params, isNot(contains('endFacing')));
      expect(f.note, 'finish proper');
    });

    test('another figure keeps only the note', () {
      final f = _one('Long lines forward and back; finish proper');
      expect(f.params, isNot(contains('endFacing')));
      expect(f.note, 'finish proper');
    });
  });
}
