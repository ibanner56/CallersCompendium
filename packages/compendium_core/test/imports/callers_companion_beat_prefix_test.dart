import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// Unit coverage for issue #560: robust CC beat-prefix parsing. Exercises
/// [splitCcBeatPrefix] directly (beats + residual text) across single, compound,
/// bare/absent, and malformed prefixes — the parse must never throw.
void main() {
  group('splitCcBeatPrefix', () {
    test('a lone (16) yields its beats and strips the prefix', () {
      final p = splitCcBeatPrefix('(16) neighbors balance and swing');
      expect(p.beats, 16);
      expect(p.parts, [16]);
      expect(p.text, 'neighbors balance and swing');
    });

    test('a compound (4,12) sums to 16 and keeps the ordered parts', () {
      final p = splitCcBeatPrefix('(4,12) neighbors balance and swing');
      expect(p.beats, 16);
      expect(p.parts, [4, 12]);
      expect(p.text, 'neighbors balance and swing');
    });

    test('a compound (4, 12) tolerates whitespace after the comma', () {
      final p = splitCcBeatPrefix('(4, 12) neighbors balance and swing');
      expect(p.beats, 16);
      expect(p.parts, [4, 12]);
      expect(p.text, 'neighbors balance and swing');
    });

    test('whitespace inside the parentheses is tolerated', () {
      final p = splitCcBeatPrefix('(  4 , 12  )  do si do');
      expect(p.beats, 16);
      expect(p.parts, [4, 12]);
      expect(p.text, 'do si do');
    });

    test('a three-part compound sums and keeps all parts', () {
      final p = splitCcBeatPrefix('(4,4,8) balance the ring');
      expect(p.beats, 16);
      expect(p.parts, [4, 4, 8]);
      expect(p.text, 'balance the ring');
    });

    test('no prefix yields beats 0 and the whole line as text', () {
      final p = splitCcBeatPrefix('neighbors balance and swing');
      expect(p.beats, 0);
      expect(p.parts, isEmpty);
      expect(p.text, 'neighbors balance and swing');
    });

    test('empty parens () are plain text (beats 0, line intact)', () {
      final p = splitCcBeatPrefix('() neighbors balance and swing');
      expect(p.beats, 0);
      expect(p.parts, isEmpty);
      expect(p.text, '() neighbors balance and swing');
    });

    test('a non-numeric (x) prefix is plain text', () {
      final p = splitCcBeatPrefix('(x) neighbors balance and swing');
      expect(p.beats, 0);
      expect(p.parts, isEmpty);
      expect(p.text, '(x) neighbors balance and swing');
    });

    test('a trailing-comma (4,) prefix is plain text', () {
      final p = splitCcBeatPrefix('(4,) neighbors balance and swing');
      expect(p.beats, 0);
      expect(p.parts, isEmpty);
      expect(p.text, '(4,) neighbors balance and swing');
    });

    test('a leading-comma (,12) prefix is plain text', () {
      final p = splitCcBeatPrefix('(,12) neighbors balance and swing');
      expect(p.beats, 0);
      expect(p.parts, isEmpty);
      expect(p.text, '(,12) neighbors balance and swing');
    });

    test(
      'an empty text after a lone (16) keeps beats and the original line',
      () {
        final p = splitCcBeatPrefix('(16)');
        expect(p.beats, 16);
        expect(p.parts, [16]);
        expect(p.text, '(16)');
      },
    );

    test('a digit run past four digits is not read as a beat count', () {
      final p = splitCcBeatPrefix('(99999) neighbors swing');
      expect(p.beats, 0);
      expect(p.parts, isEmpty);
      expect(p.text, '(99999) neighbors swing');
    });

    test('a four-digit run is still bounded-but-valid', () {
      final p = splitCcBeatPrefix('(9999) swing');
      expect(p.beats, 9999);
      expect(p.parts, [9999]);
      expect(p.text, 'swing');
    });
  });

  group('compound-beat allocation (mapCallersCompanionDance)', () {
    List<Figure> figuresFor(String line) => figuresOf(
      mapCallersCompanionDance(
        CcDanceRecord(
          name: 'D',
          body: [
            CcBodySection(label: 'A1', lines: [line]),
          ],
        ),
      ).dance,
    );

    test('a compound line that structures as ONE move carries the total', () {
      // Balance-and-swing is a single swing (balance is a prefix param), so the
      // (4,12) total rides on that lone figure.
      final figures = figuresFor('(4,12) neighbors balance and swing');
      expect(figures, hasLength(1));
      expect(figures.single.move, 'swing');
      expect(figures.single.beats, 16);
    });

    test(
      'a compound line that cleanly SPLITS distributes the parts in order',
      () {
        // The fan-out `;`-splits this into two clean figures, so each part is
        // distributed to its figure: balance→4, swing→12 (sum still 16).
        final figures = figuresFor('(4,12) balance; swing partner');
        expect(figures, hasLength(2));
        expect(figures[0].move, 'balance');
        expect(figures[0].beats, 4);
        expect(figures[1].move, 'swing');
        expect(figures[1].beats, 12);
      },
    );

    test('a count after the figure is its beats', () {
      // Lines of a beta tester's library.
      final circle = figuresFor('Circle Left (8 beats)').single;
      expect(circle.move, 'circle');
      expect(circle.beats, 8);
      expect(circle.note, isNull);
      // A figure borrowed from an English dance.
      final siding = figuresFor('Siding (8)').single;
      expect(siding.move, 'ecd_siding');
      expect(siding.beats, 8);
      expect(siding.note, isNull);
      // A count of one of a line's figures is that one's note, as before.
      final [left, turn] = figuresFor('circle left; turn alone (4)');
      expect(left.params.containsKey('beats'), isFalse);
      expect(turn.note, '4');
      expect(figuresFor('Circle Left [64]').single.beats, 64);
      // No figure takes 99 beats.
      expect(figuresFor('Circle Left (99)').single.note, '99');
      // This number is which neighbor, not a count.
      final swing = figuresFor('Neighbor (1) swing').single;
      expect(swing.params.containsKey('beats'), isFalse);
      expect(swing.note, '1');
    });

    test('a count stated twice is read once; two that disagree keep the line '
        'text', () {
      final once = figuresFor('(8) Circle Left (8)').single;
      expect(once.move, 'circle');
      expect(once.beats, 8);
      expect(once.note, isNull);
      final text = figuresFor('(8) Circle Left (4)').single;
      expect(text.params['text'], 'Circle Left (4)');
      expect(text.beats, 8);
    });

    test('a malformed compound stays plain text and never throws', () {
      // "(4,)" is not a beat prefix, so the whole line is the figure text.
      final figures = figuresFor('(4,) balance and swing');
      expect(figures, hasLength(1));
      expect(figures.single.beats, 0);
    });
  });
}
