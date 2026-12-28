import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// The Caller's Box's `Balance <shape>` (taxonomy v41, #2809): a balance by
/// the whole set in that shape, where it was a custom figure. Wordings are
/// the corpus's (cb-dances), as #2809's table quotes them.
Future<List<Figure>> _figuresFor(List<String> lines) async {
  final payload = jsonEncode({
    'ID': '42',
    'Name': 'Test Dance',
    'Permission': 'full',
    'phrases': [
      {'name': 'A1', 'figures': lines},
    ],
  });
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return figuresOf(adapter.parse(raw).dance);
}

Future<Figure> _one(String line) async {
  final figures = await _figuresFor([line]);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

Future<Figure> _one2(List<String> lines) async {
  final figures = await _figuresFor(lines);
  expect(figures, hasLength(1), reason: lines.join(' / '));
  return figures.single;
}

void main() {
  group('a named shape', () {
    for (final (line, formation) in const [
      ('(4) Balance diamond', 'diamond'),
      ('(4) Balance star', 'star'),
      ('(4) Balance facing star', 'facingStar'),
      ('(4) Balance cloverleaf', 'cloverleaf'),
      ('(4) Balance long lines', 'longLines'),
    ]) {
      test(line, () async {
        final f = await _one(line);
        expect(f.move, 'balance');
        expect(f.params['who'], 'everyone');
        expect(f.params['formation'], formation);
        expect(f.params.containsKey('formationText'), isFalse);
        expect(f.assumedSubject, isFalse);
        expect(f.beats, 4);
      });
    }

    test('a star states its hand', () async {
      final f = await _one('(4) Balance star (RH)');
      expect(f.move, 'balance');
      expect(f.params['who'], 'everyone');
      expect(f.params['formation'], 'star');
      expect(f.params['hand'], 'right');
    });

    test('a note in brackets is kept as the note', () async {
      final f = await _one('(4) Balance diamond (role2s in center)');
      expect(f.move, 'balance');
      expect(f.params['formation'], 'diamond');
      expect(f.note, isNotNull);
      expect(f.note, contains('center'));
    });
  });

  group('a shape no token names is a custom formation', () {
    for (final (line, words) in const [
      ('(4) Balance wave of three', 'wave of three'),
      ('(4) Balance wave of six', 'wave of six'),
      ('(4) Balance wave of eight', 'wave of eight'),
      ('(4) Balance magic wave', 'magic wave'),
      ('(4) Balance two-faced line', 'two-faced line'),
      ('(4) Balance alone', 'alone'),
    ]) {
      test(line, () async {
        final f = await _one(line);
        expect(f.move, 'balance');
        expect(f.params['who'], 'everyone');
        expect(f.params['formation'], 'custom');
        expect(f.params['formationText'], words);
      });
    }
  });

  test('a custom shape keeps its codes as the note', () async {
    final f = await _one('(4) Balance wave of eight (OR,SRNL)');
    expect(f.move, 'balance');
    expect(f.params['formationText'], 'wave of eight');
    expect(f.note, 'OR,SRNL');
  });

  group('what stays as it was', () {
    test('a ring is still a balance the ring', () async {
      final f = await _one('(4) Balance ring');
      expect(f.move, 'balance_the_ring');
      expect(f.params, {'beats': 4});
    });

    test(
      'a wave of two is the pair its code names, not the whole set',
      () async {
        // Read since #3023 as a balance by that pair, not by everyone: its
        // shape is not one of #2809's. See callersbox_wave_balance_codes_test.
        final f = await _one('(4) Balance wave of two (PR)');
        expect(f.move, 'balance');
        expect(f.params['who'], 'partners');
        expect(f.params.containsKey(balanceFormationParam), isFalse);
      },
    );

    test('intersecting waves stay custom, by ruling', () async {
      final f = await _one('(4) Balance intersecting waves of four');
      expect(f.isCustom, isTrue);
    });

    test('a wave of four stays with the wave figures', () async {
      final f = await _one('(4) Balance wave of four (NR,WL)');
      expect(f.move, isNot('balance'));
    });

    test('a plain balance is unchanged', () async {
      final f = await _one('(4) Neighbor balance');
      expect(f.move, 'balance');
      expect(f.params.containsKey('formation'), isFalse);
    });
  });

  group('a balance in a shape never folds into the next figure', () {
    test('before a swing by the same dancers', () async {
      // Not corpus wording: a swing by everyone would take a balance by
      // everyone, were it not in a shape.
      final figures = await _figuresFor([
        '(4) Balance diamond',
        '(12) Everyone swing',
      ]);
      expect(figures.map((f) => f.move), ['balance', 'swing']);
      expect(figures.first.params['formation'], 'diamond');
    });

    test('before a petronella', () async {
      final figures = await _figuresFor([
        '(4) Balance star (RH)',
        '(4) Petronella turn',
      ]);
      expect(figures.first.move, 'balance');
      expect(figures.first.params['formation'], 'star');
      expect(figures, hasLength(2));
      expect(figures.last.params['balance'], isFalse);
    });
  });
  // The maintainer's rulings on #2809's follow-ups (2026-12-12). Wordings
  // are not the corpus's unless said.
  group('a subset in a shape keeps the shape as the note', () {
    for (final (line, who, note) in const [
      ('(4) Partner balance diamond', 'partners', 'diamond'),
      ('(4) Partner balance ring', 'partners', 'ring'),
      ('(4) Partner balance long lines', 'partners', 'long lines'),
      (
        '(4) Partner balance diamond (facing in)',
        'partners',
        'diamond; facing in',
      ),
    ]) {
      test(line, () async {
        final f = await _one(line);
        expect(f.isCustom, isFalse);
        expect(f.move, 'balance');
        expect(f.params['who'], who);
        expect(f.params.containsKey('formation'), isFalse);
        expect(f.note, note);
      });
    }

    test('with the hand a star states', () async {
      final f = await _one('(4) Neighbor balance star (RH)');
      expect(f.move, 'balance');
      expect(f.params['who'], 'neighbors');
      expect(f.params['hand'], 'right');
      expect(f.note, 'star');
    });

    test('and never folds into the next figure', () async {
      final figures = await _figuresFor([
        '(4) Partner balance diamond',
        '(12) Partner swing',
      ]);
      expect(figures.map((f) => f.move), ['balance', 'swing']);
      expect(figures.first.note, 'diamond');
    });
  });

  group('typed with a subject, a shape that names a move', () {
    // `star` and `long lines` name moves, which typed entry and Re-check
    // otherwise take as words left unread.
    for (final (text, note) in const [
      ('partners balance star', 'star'),
      ('partners balance facing star', 'facing star'),
      ('partners balance long lines', 'long lines'),
    ]) {
      test(text, () {
        final f = parseFreeTextFigureEntry(text).single;
        expect(f.move, 'balance');
        expect(f.params['who'], 'partners');
        expect(f.note, note);
      });
    }
  });

  group('a ring of three', () {
    test('is a balance in that shape', () async {
      final f = await _one('(4) Balance ring of three');
      expect(f.move, 'balance');
      expect(f.params['formation'], 'custom');
      expect(f.params['formationText'], 'ring of three');
    });

    test('with its bracketed group as the note (corpus wording)', () async {
      final f = await _one('(4) [Ones+W2] balance ring of three');
      expect(f.move, 'balance');
      expect(f.params['formationText'], 'ring of three');
      expect(f.note, 'Ones+W2');
    });

    test('never folds into the petronella after it', () async {
      final figures = await _figuresFor([
        '(4) Balance ring of three',
        '(4) Petronella turn',
      ]);
      expect(figures, hasLength(2));
      expect(figures.first.params['formationText'], 'ring of three');
      expect(figures.last.move, 'petronella');
      expect(figures.last.params['balance'], isFalse);
      expect(figures.last.beats, 4);
    });
  });

  group('lines already read before the follow-ups', () {
    // Pinned so a later change cannot lose them: items 2 and 3 of the
    // follow-ups were found already read.
    test('a bracketed group before a ring balance', () async {
      final f = await _one('(4) [Groups of four] balance ring');
      expect(f.move, 'balance_the_ring');
      expect(f.note, 'Groups of four');
    });

    test('In long lines, balance', () async {
      final f = await _one('(4) In long lines, balance');
      expect(f.move, 'balance');
      expect(f.params['who'], 'everyone');
      expect(f.params['formation'], 'longLines');
    });
  });

  group('Balance the star', () {
    test('reads as Balance star', () async {
      final f = await _one('(4) Balance the star');
      expect(f.move, 'balance');
      expect(f.params['formation'], 'star');
    });

    test('with its hand', () async {
      final f = await _one('(4) Balance the star (RH)');
      expect(f.params['formation'], 'star');
      expect(f.params['hand'], 'right');
    });
  });

  group('a petronella after a balance in a shape', () {
    // The balance in a shape stays its own figure (no fold claims it), and
    // the petronella's balance is what its own line says (contra v41: a line
    // that states none is `balance: false`).
    test('keeps the balance its own line states', () async {
      final figures = await _figuresFor([
        '(4) Balance diamond',
        '(4) Balance and petronella',
      ]);
      expect(figures, hasLength(2));
      expect(figures.first.params['formation'], 'diamond');
      expect(figures.last.move, 'petronella');
      expect(figures.last.params['balance'], isTrue);
    });

    test("after a subset's balance, which stays its own figure", () async {
      // A partner two-person petronella is one a plain `Partner balance`
      // folds into, so only the shape holds this balance back.
      final figures = await _figuresFor([
        '(4) Partner balance diamond',
        '(4) Partner two-person petronella turn',
      ]);
      expect(figures, hasLength(2));
      expect(figures.first.move, 'balance');
      expect(figures.first.note, 'diamond');
      expect(figures.last.params['balance'], isFalse);
    });

    test('in a named compound, which stays whole', () async {
      final figures = await _figuresFor([
        '(8) Mix:',
        '  (4) Balance star (RH)',
        '  (4) Petronella turn',
      ]);
      expect(figures.single.move, 'sequence');
      expect(figures.single.subFigures.map((f) => f.move), [
        'balance',
        'petronella',
      ]);
    });
  });

  group('a bracketed group beside codes', () {
    test('leads the note', () async {
      final f = await _one('(4) [Ones+W2] balance ring of three (PR)');
      expect(f.params['formationText'], 'ring of three');
      expect(f.note, 'Ones+W2; PR');
    });

    test('follows the codes after the balance (dance 20142)', () async {
      final f = await _one('(4) Balance wave of eight (OR,SRNL) [with N2]');
      expect(f.params['formationText'], 'wave of eight');
      expect(f.note, 'OR,SRNL; with N2');
    });

    test('and a role-set descriptor, as the source writes it', () async {
      final f = await _one(
        '(4) [Heads (ones+fours)] balance ring of three (PR)',
      );
      expect(f.params['formationText'], 'ring of three');
      expect(f.note, 'Heads (ones+fours); PR');
    });
  });

  // The maintainer's rulings, 2026-12-13: a role-set descriptor before a
  // balance in a shape goes in its note, and the balance keeps the `who` the
  // rest of the line gives it.
  group('a bracketed group before a balance in a shape', () {
    for (final (line, move, note) in const [
      (
        '(4) [Heads (ones+fours)] balance ring of three',
        'balance',
        'Heads (ones+fours)',
      ),
      (
        '(4) [Heads (ones+fours)] balance ring',
        'balance_the_ring',
        'Heads (ones+fours)',
      ),
      (
        '(4) [Heads (ones+fours)] balance diamond',
        'balance',
        'Heads (ones+fours)',
      ),
      ('(4) [Ones+W2] balance star (RH)', 'balance', 'Ones+W2'),
      (
        '(4) [Heads (ones+fours)] [Ones+W2] balance ring of three',
        'balance',
        'Heads (ones+fours); Ones+W2',
      ),
      (
        '(4) [Heads (ones+fours)] balance diamond (facing in)',
        'balance',
        'Heads (ones+fours); facing in',
      ),
    ]) {
      test(line, () async {
        final f = await _one(line);
        expect(f.move, move);
        expect(f.note, note);
        if (move == 'balance') expect(f.params['who'], 'everyone');
      });
    }

    test("comes after a subset's shape, which stays out of folds", () async {
      final figures = await _figuresFor([
        '(4) [Heads (ones+fours)] Partner balance diamond',
        '(12) Partner swing',
      ]);
      expect(figures.map((f) => f.move), ['balance', 'swing']);
      expect(figures.first.note, 'diamond; Heads (ones+fours)');
    });

    test('but not on an either-or line, read as before', () async {
      final f = await _one(
        '(4) [Heads (ones+fours)] balance ring // Balance star',
      );
      expect(f.move, 'balance_the_ring');
      expect(f.note, 'or Balance star');
      // Not corpus wording: a balance in no shape.
      final plain = await _one(
        '(4) [Heads (ones+fours)] Neighbor balance // Balance star',
      );
      expect(plain.move, 'balance');
      expect(plain.note, 'or Balance star');
    });

    test('and after a balance', () async {
      // Not corpus wording.
      for (final (line, note) in [
        ('Balance ring [with shadow (M1+W2)]', 'with shadow (M1+W2)'),
        ('Neighbor balance [with shadow (M1+W2)]', 'with shadow (M1+W2)'),
        ('Partner balance (RH) [with shadow (M1+W2)]', 'with shadow (M1+W2)'),
      ]) {
        final f = await _one('(4) $line');
        expect(f.isCustom, isFalse, reason: line);
        expect(f.note, note, reason: line);
      }
    });

    test('but not a dancer that fills the who the line leaves open', () async {
      final f = await _one('(4) [Ones] balance ring');
      expect(f.move, 'balance_the_ring');
      expect(f.params['who'], 'ones');
    });

    test('but not a bare number, dropped as before', () async {
      final f = await _one('(4) [8] balance ring');
      expect(f.move, 'balance_the_ring');
      expect(f.note, isNull);
    });

    // The maintainer, 27 December 2026: "This detail should not be lost".
    test('and before a balance in no shape (dances 8226, 8168)', () async {
      final corners = await _one(
        '(4) [Second corners (W1+M2, W3+M4)] Neighbor balance (RH)',
      );
      expect(corners.params['hand'], 'right');
      expect(corners.note, 'Second corners (W1+M2, W3+M4)');
      final f = await _one('(9-12) [Other four (left-end couples)] balance');
      expect(f.move, 'balance');
      expect(f.params['who'], 'neighbors');
      expect(f.note, 'Other four (left-end couples)');
    });
  });

  group('a shape in brackets is no subset shape', () {
    test('a bare balance still folds into the petronella', () async {
      final f = await _one2(['(4) Balance (ring)', '(4) Petronella turn']);
      expect(f.move, 'petronella');
      expect(f.params['balance'], isTrue);
    });

    test('typed, it leaves the subject as it read', () {
      final f = parseFreeTextFigureEntry('balance (star)').single;
      expect(f.move, 'balance');
      expect(f.params['who'], 'everyone');
    });
  });

  group('a balance in a shape while another figure', () {
    test('is a meanwhile', () async {
      final f = await _one('(8) Balance the star while neighbors swing');
      expect(f.move, 'meanwhile');
      final balance = f.subFigures.first;
      expect(balance.move, 'balance');
      expect(balance.params['who'], 'everyone');
      expect(balance.params['formation'], 'star');
      expect(balance.assumedSubject, isFalse);
      expect(f.subFigures.last.move, 'swing');
    });
  });
}
