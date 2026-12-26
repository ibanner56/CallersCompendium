import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';

/// Tests for the `;`-clause NOTE FALLBACK in [parseFigureLines]
/// (`callersbox_figure_dialect.dart`) and the machinery it depends on:
/// [combineFigureNotes], the note-eligibility allowlist, and the CallersBox
/// adapter's cross-line folds.
///
/// Before this change a single unstructurable clause collapsed the WHOLE line
/// to one custom figure. Now a clause the dialect can preserve losslessly as
/// prose is dropped from the figure list and kept as a note on the nearest
/// preceding figure, so the line's moves survive.
///
/// Every wording asserted here was measured over the whole Caller's Box mirror
/// (non-mixer, `Permission: full`, top-level `;` clauses only); the counts in
/// the comments are that census, not estimates. No corpus file is read — the
/// adapter cases are built from synthetic JSON to the documented TCB schema.

List<Figure> _lines(String text, {int beats = 8}) =>
    parseFigureLines(text, beats: beats, frontEnd: tcbFigureFrontEnd);

Figure _one(String text, {int beats = 8}) {
  final figures = _lines(text, beats: beats);
  expect(figures, hasLength(1), reason: text);
  return figures.single;
}

void _staysWholeCustom(String text, {int beats = 8}) {
  final only = _one(text, beats: beats);
  expect(only.isCustom, isTrue, reason: text);
  expect(only.beats, beats, reason: text);
  expect(only.note, isNull, reason: text);
}

Map<String, Object?> _tcbDance(List<String> figures) => {
  'ID': '4242',
  'Name': 'Clause Note Probe',
  'Permission': 'full',
  'FormationBase': 'Duple Minor - Improper',
  'phrases': [
    {'name': 'A1', 'figures': figures},
  ],
};

List<Figure> _importFigures(List<String> figureLines) {
  final dance = _tcbDance(figureLines);
  final draft = CallersBoxAdapter().parse(
    RawRecord(
      source: ProvenanceSource.callersbox,
      externalId: '4242',
      payload: jsonEncode(dance),
      contentType: 'application/json',
      permission: 'full',
    ),
  );
  return figuresOf(draft.dance);
}

void main() {
  group('note fallback — the ruled-in clause families', () {
    test('a trailing facing clause becomes a note; the move survives', () {
      // `face up` 351, `face N2` 293, `face next` 229, `face down` 211,
      // `face partner` 209 clause occurrences.
      const cases = {
        'Circle left 3/4; face up': 'face up',
        'Partner swing; face N2': 'face N2',
        'Petronella turn; face next': 'face next',
        'Pass through; face down': 'face down',
        'Long lines forward and back; face across': 'face across',
      };
      for (final entry in cases.entries) {
        final only = _one(entry.key);
        expect(only.isCustom, isFalse, reason: entry.key);
        expect(only.note, entry.value, reason: entry.key);
      }
    });

    test('`finish proper` (137) and `return to place` (235) are eligible', () {
      expect(
        _one('Long lines forward and back; finish proper').note,
        'finish proper',
      );
      expect(
        _one('Ones go up outside; return to place').note,
        'return to place',
      );
    });

    test('`women/men turn around` is a turn alone, not a note', () {
      // User-ruled 2026-11-27: turn around is turn alone, so the clause is a
      // figure of its own (0 beats: the line's count rides on the first).
      const cases = {
        'Partner swing; women turn around': 'role2s',
        'Partner swing; men turn around': 'role1s',
      };
      for (final MapEntry(key: line, value: who) in cases.entries) {
        final [swing, turn] = _lines(line);
        expect(swing.move, 'swing', reason: line);
        expect(swing.note, isNull, reason: line);
        expect(swing.beats, 8, reason: line);
        expect(turn.move, 'turn_alone', reason: line);
        expect(turn.params['who'], who, reason: line);
        expect(turn.beats, 0, reason: line);
      }
    });

    test('selected formation labels become trailing notes', () {
      const cases = {
        'Partner swing; form line of four': 'form line of four',
        'Partner swing; form diamond': 'form diamond',
        'Partner swing; form wave of two': 'form wave of two',
        'Partner swing; form two-faced line': 'form two-faced line',
        'Partner swing; merge into column': 'merge into column',
      };
      for (final entry in cases.entries) {
        final only = _one(entry.key);
        expect(only.move, 'swing', reason: entry.key);
        expect(only.note, entry.value, reason: entry.key);
      }
    });

    test('selected parent moves absorb trailing fall back as a note', () {
      const cases = {
        'Women allemande left 1; fall back': (
          move: 'allemande',
          note: 'fall back',
        ),
        'Women give and take neighbor; fall back': (
          move: 'give_and_take',
          note: 'fall back',
        ),
        'Star left 1; fall back [to place]': (
          move: 'star',
          note: 'fall back [to place]',
        ),
        'Star right 1; fall back (to place)': (
          move: 'star',
          note: 'fall back (to place)',
        ),
      };
      for (final entry in cases.entries) {
        final only = _one(entry.key, beats: 6);
        expect(only.move, entry.value.move, reason: entry.key);
        expect(only.note, entry.value.note, reason: entry.key);
        expect(only.beats, 6, reason: entry.key);
      }
    });

    test('a turn around reads the same in any SOURCE casing', () {
      for (final source in [
        'women turn around',
        'Women turn around',
        'WOMEN turn around',
      ]) {
        final turn = _lines('Partner swing; $source').last;
        expect(turn.move, 'turn_alone', reason: source);
        expect(turn.params['who'], 'role2s', reason: source);
      }
    });

    test('an annotated turn around keeps its annotation as the note', () {
      const cases = {
        'Partner swing; women turn around (cw)': (who: 'role2s', note: 'cw'),
        'Partner swing; women turn around (by left)': (
          who: 'role2s',
          note: 'by left',
        ),
        // The larks turn alone by themselves, so the number is the note
        // (user-ruled 2026-11-28).
        'Partner swing; men turn around [with N2]': (
          who: 'role1s',
          note: 'with N2',
        ),
      };
      for (final MapEntry(key: line, value: want) in cases.entries) {
        final figures = _lines(line);
        expect(figures, hasLength(2), reason: line);
        expect(figures.last.move, 'turn_alone', reason: line);
        expect(figures.last.params['who'], want.who, reason: line);
        expect(figures.last.note, want.note, reason: line);
      }
    });

    test('a [with N…] after a star and a turn around is the star\'s', () {
      // Agent's call, 2026-12-01: the bracket says which couples make the
      // star, as it did when the turn around was the star's note.
      const cases = {
        '(6) Star right 3/4; men turn around [with N3]': (
          hand: 'right',
          note: 'with N3',
        ),
        'Star left 1; women turn around [with N2, partner]': (
          hand: 'left',
          note: 'with N2, partner',
        ),
      };
      for (final MapEntry(key: line, value: want) in cases.entries) {
        final figures = _lines(line);
        expect(figures, hasLength(2), reason: line);
        expect(figures.first.move, 'star', reason: line);
        expect(figures.first.params['hand'], want.hand, reason: line);
        expect(figures.first.note, want.note, reason: line);
        expect(figures.last.move, 'turn_alone', reason: line);
        expect(figures.last.note, isNull, reason: line);
      }
      // Any other note on the turn around stays on it.
      final cw = _lines('Star right 1; women turn around (cw)');
      expect(cw.first.note, isNull);
      expect(cw.last.note, 'cw');
      // So does one after a star that already says whom it is with, or with
      // a clause kept as the star's note in between.
      final twice = _lines(
        'Star right 3/4 [with N2]; men turn around [with N3]',
      );
      expect(twice.first.note, 'with N2');
      expect(twice.last.note, 'with N3');
      final between = _lines(
        'Star right 3/4; face in; men turn around [with N3]',
      );
      expect(between.first.note, 'face in');
      expect(between.last.note, 'with N3');
    });

    test(
      'any subject turns around, but a turn around inside prose does not',
      () {
        expect(
          _lines('Partner swing; ones turn around').last.params['who'],
          'ones',
        );
        expect(
          _lines('Partner swing; everyone turn around').last.params['who'],
          'everyone',
        );
        final bare = _lines('Partner swing; turn around (by right)').last;
        expect(bare.move, 'turn_alone');
        expect(bare.params.containsKey('who'), isFalse);
        expect(bare.note, 'by right');
        // Wordings no recognizer reads keep the whole line as text, and so
        // does a dancer AFTER the phrase: that is who is turned around.
        for (final line in [
          'Partner swing; turn around your partner',
          'Partner swing; turn around the corner',
          'Partner swing; turn around N2',
          'Partner swing; woman one and man two turn around',
          'Partner swing; walk forward then women turn around',
        ]) {
          _staysWholeCustom(line);
        }
      },
    );

    test('the line KEEPS its source beats — nothing is redistributed', () {
      // The compound's whole budget already rides on the first clause and a
      // note-ified clause emits no figure, so the cumulative total that
      // `deriveSections` reads is byte-identical to the old whole-custom line.
      final figures = _lines('Circle left 3/4; face up', beats: 6);
      expect(figures, hasLength(1));
      expect(figures.single.beats, 6);
      final three = _lines('Men allemande left 1; face out; form long wave');
      expect(three.map((f) => f.beats).toList(), [8, 0]);
      expect(three.fold<int>(0, (a, f) => a + f.beats), 8);
    });
  });

  group('note fallback — placement', () {
    test('a MEDIAL clause lands on the nearest PRECEDING figure', () {
      // 5 corpus lines put the facing between two structured clauses.
      final figures = _lines('Men allemande left 1; face out; form long wave');
      expect(figures.map((f) => f.move).toList(), [
        'allemande',
        'form_long_waves',
      ]);
      expect(figures.first.note, 'face out');
      expect(figures.last.note, isNull);
    });

    test(
      'several eligible clauses accumulate on one host, in source order',
      () {
        final only = _one(
          'Ones go up outside; return to place; face woman two',
        );
        expect(only.isCustom, isFalse);
        // Scrubbed, so the gendered term is already a canonical role token.
        expect(only.note, 'return to place; face role2 two');
      },
    );

    test('a LEADING clause never note-ifies — nothing precedes it', () {
      // A note belongs TO a figure. Hanging it on a LATER figure would assert
      // an order the source never stated, so the line keeps its honest
      // whole-custom reading.
      //
      // The example line changed at #733, and the invariant did NOT. This test
      // used `Walk forward; form long wave in center`, which #733 now
      // structures — not by note-ifying the leading clause, but by ABSORBING
      // it into the `form_a_long_wave` the next clause names (the move's `in`
      // flag already renders the inbound travel). That removes the line from
      // the set where a leading clause FAILS; it does not weaken the rule.
      // `Walk forward one step; form wave of four with N2` is the same shape and
      // still exercises it exactly: a qualified walk forward is no clause
      // #733 folds, so the leading clause still fails while the trailing
      // `form wave of four with N2` still structures — which is precisely the
      // "note would have to hang on a LATER figure" case. (The example was
      // `Women walk forward; …` until a stated subject became the pass
      // through's note, 2026-11-26.)
      _staysWholeCustom('Walk forward one step; form wave of four with N2');
      _staysWholeCustom('Fall back; face up');
    });
  });

  group('note fallback — the host is the figure emitted before the clause', () {
    // A note hangs on the last figure emitted BEFORE its clause. That used to be
    // reconstructed from clause counts (`index - failuresBefore - 1`), which
    // only agrees while every structured clause yields exactly one figure. The
    // walk-forward fold (#733) consumes TWO clauses for ONE figure, so after a
    // fold the count ran ahead of the figures: a trailing note indexed past the
    // end (a RangeError that dropped the whole dance from an import), and a
    // note between figures hung on the figure AFTER it — the very thing the
    // fallback promises never to do.

    test('a note after a fold and a later figure no longer throws', () {
      final figures = _lines(
        'Women walk forward; form long wave in center; '
        '(8) Star right 3/4 [with N2]; face up',
        beats: 2,
      );
      expect(figures.map((f) => f.move), ['form_a_long_wave', 'star']);
      // The note hangs on the star, the last figure before it, after the star's
      // own recognizer note.
      expect(figures[0].note, isNull);
      expect(figures[1].note, endsWith('face up'));
    });

    test('a note between a fold and the next figure stays on the fold', () {
      final figures = _lines(
        'Women walk forward; form long wave in center; face down; '
        '(8) Star right 3/4 [with N2]',
        beats: 2,
      );
      expect(figures.map((f) => f.move), ['form_a_long_wave', 'star']);
      expect(figures[0].note, 'face down');
      expect(
        figures[1].note,
        isNot(contains('face down')),
        reason: 'a note must never hang on the figure AFTER its clause',
      );
    });

    test('two notes after a fold both stay on it', () {
      final figures = _lines(
        'Women walk forward; form long wave in center; face down; face up',
        beats: 2,
      );
      expect(figures, hasLength(1));
      expect(figures.single.move, 'form_a_long_wave');
      expect(figures.single.note, 'face down; face up');
    });

    test('without a fold the same note lands where it always did', () {
      final figures = _lines(
        'Ladies chain to partner; face down; (8) Star right 3/4 [with N2]',
        beats: 2,
      );
      expect(figures.map((f) => f.move), ['chain', 'star']);
      expect(figures[0].note, 'to partner; face down');
    });
  });

  group('note fallback — the allowlist is closed', () {
    test('an ineligible clause still collapses the whole line', () {
      for (final line in [
        'Partner swing; fall back', // Not an approved parent move.
        'Star left 1; fall back with N2',
        'Star left 1; fall back to place',
        'Fall back; Star left 1',
        'Star left 1; face up; fall back',
        'Partner swing; bend the line', // 59
        'Partner swing; cross over',
      ]) {
        _staysWholeCustom(line);
      }
    });

    test('a `cast … to place` clause is a cast, never a `return to place` '
        'note', () {
      // `return to place` is matched as an EXACT phrase, so these clauses are
      // never swept into a note on the swing. Until taxonomy v40 (#770) that
      // kept the whole line custom; now each clause is a `cast` of its own.
      for (final (line, direction) in [
        ('Partner swing; cast down to place', 'down'),
        ('Partner swing; cast up to place', 'up'),
        ('Partner swing; cast back to place', null),
      ]) {
        final figures = parseFigureLines(
          line,
          beats: 8,
          frontEnd: tcbFigureFrontEnd,
        );
        expect(figures.map((f) => f.move), ['swing', 'cast'], reason: line);
        expect(figures.first.note, isNull, reason: line);
        expect(figures.last.params['direction'], direction, reason: line);
        expect(figures.last.params['destination'], 'place', reason: line);
      }
    });

    // A relational trailer (`; return to original place`) is the figure's
    // note since S8 (tcbFigureWithTrailerNote,
    // callersbox_s8_trailer_test.dart), not through this allowlist. So is a
    // clause that says where a swing leaves the dancers, after a swing alone
    // (the maintainer, 25 December 2026; callersbox_swing_manner_test.dart).
    test('neighbouring `finish`/`return` wordings are excluded', () {
      // Dances 16519, 16834 and 15214.
      for (final line in [
        'N1 neighbor swing; finish across from shadow',
        'Partner swing (in center); finish indecent',
        'Basket swing; return to place',
      ]) {
        _staysWholeCustom(line);
      }
    });

    test('`face` is matched on a WORD BOUNDARY, so `facing star` is safe', () {
      // Without `\b` the allowlist would claim a real, recognised move.
      final star = parseFigureLine(
        'Facing star clockwise 1/2',
        beats: 6,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(star!.move, 'facing_star');
      // And as a trailing clause it still structures as a FIGURE, not a note.
      final figures = _lines('Pass through; facing star clockwise 1/2');
      expect(figures.map((f) => f.move).toList(), [
        'pass_through',
        'facing_star',
      ]);
      expect(figures.every((f) => f.note == null), isTrue);
    });
  });

  group('notes COMBINE, never overwrite', () {
    test(
      'a recognizer note LEADS the clause note (chain, 38 corpus lines)',
      () {
        // `chain` keeps its "to <dancer>" target as a note. Resolving this with
        // `existing ?? added` silently dropped one of the two.
        final only = _one('Ladies chain to partner; face down');
        expect(only.move, 'chain');
        expect(only.note, 'to partner; face down');
      },
    );

    test(
      'an ANNOTATION note also combines (courtesy turn, 2 corpus lines)',
      () {
        final only = _one(
          'Partner courtesy turn (power turn); face out',
          beats: 4,
        );
        expect(only.move, 'courtesy_turn');
        expect(only.note, 'power turn; face out');
      },
    );

    test('combineFigureNotes: order, blanks, duplicates, bounds', () {
      expect(
        combineFigureNotes('to partner', 'face down'),
        'to partner; face down',
      );
      expect(combineFigureNotes(null, 'face up'), 'face up');
      expect(combineFigureNotes('to partner', null), 'to partner');
      expect(combineFigureNotes(null, null), isNull);
      expect(combineFigureNotes('  ', 'face up'), 'face up');
      expect(combineFigureNotes('face up', '  '), 'face up');
      // A duplicate is not repeated.
      expect(combineFigureNotes('face up', 'face up'), 'face up');
      // A lone note passes through unchanged even when it exceeds the bound —
      // only the JOINED result is truncated, which is what makes the switch
      // away from `??` provably behaviour-preserving.
      final long = 'x' * (kMaxFigureNote + 50);
      expect(combineFigureNotes(long, null), long);
      expect(combineFigureNotes(long, 'face up')!.length, kMaxFigureNote);
    });

    test('truncateOnRuneBoundary never splits a surrogate pair', () {
      // A naive `substring` would leave a lone surrogate in stored text.
      const emoji = '👍'; // one rune, two UTF-16 code units
      final text = emoji * 10;
      for (var limit = 0; limit <= text.length + 2; limit++) {
        final cut = truncateOnRuneBoundary(text, limit);
        expect(cut.length.isEven, isTrue, reason: 'limit $limit');
        expect(
          cut.runes.every((r) => r > 0xFFFF),
          isTrue,
          reason: 'limit $limit',
        );
        expect(cut.length, lessThanOrEqualTo(limit < 0 ? 0 : limit));
      }
    });
  });

  group('security — untrusted import text (OWASP)', () {
    test('an over-long eligible clause declines rather than making a note', () {
      final huge = 'face ${'a' * (kMaxClauseNote + 10)}';
      _staysWholeCustom('Partner swing; $huge');
    });

    test('an over-long `;` run declines the fallback, never fans out', () {
      final hostile = [
        'Partner swing',
        ...List.filled(40, 'face up'),
      ].join('; ');
      final figures = _lines(hostile);
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
    });

    test('above the cap, the early exit is BEHAVIOUR-IDENTICAL', () {
      // The early exit is a shortcut, not a behaviour change: above the cap
      // `_withClauseNotes` already declined for any failure, so the caller
      // already landed on the whole-line custom reading. Assert the emitted
      // figure EQUALS that reading — move, text, beats and note — rather than
      // merely being "some custom figure", which would still pass if the
      // shortcut had changed what gets emitted.
      final hostile = [
        'Partner swing',
        ...List.filled(20, 'fall back'),
      ].join('; ');
      final figures = _lines(hostile, beats: 12);
      final wholeLine = parseFigureLine(
        hostile,
        beats: 12,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(wholeLine, isNotNull);
      expect(figures, hasLength(1));
      expect(figures.single, wholeLine);
      expect(figures.single.params['text'], wholeLine!.params['text']);
      expect(figures.single.beats, 12);
      expect(figures.single.note, isNull);
    });

    test('above the clause cap, parsing STOPS at the first failure', () {
      // The cap only ever gated the note fallback, so a crafted line used to
      // cost one `parseFigureLine` per clause before the result was discarded.
      // Bailing early is behaviour-identical (the fallback is unreachable above
      // the cap) and bounds attacker-controlled work.
      var parsed = 0;
      String countingScrub(String s) {
        parsed++;
        return scrubFigureText(s);
      }

      final hostile = [
        'not a move at all',
        ...List.filled(500, 'also not a move'),
      ].join('; ');
      final figures = parseFigureLines(
        hostile,
        beats: 8,
        scrub: countingScrub,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
      // One scrub for the failing first clause, one for the whole-line custom
      // fallback — NOT 501.
      expect(parsed, lessThan(5));
    });

    test('at or below the cap, every clause is still tried', () {
      // The early return must not change the normal path: the fallback needs to
      // see the WHOLE line to know that every failure is note-eligible.
      final figures = _lines('Partner swing; face up; fall back');
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
    });

    test('truncation is bounded by the LIMIT, not the input length', () {
      // A hostile note must not pay an allocation proportional to its own
      // length before being cut down: the walk stops at the limit.
      expect(truncateOnRuneBoundary('a' * 2000000, 32).length, 32);
      // Still rune-safe at scale — 👍 is two code units, so a limit of 7 cuts
      // after three runes rather than splitting the fourth.
      final wide = truncateOnRuneBoundary('👍' * 500000, 7);
      expect(wide.length, 6);
      expect(wide.runes.every((r) => r > 0xFFFF), isTrue);
    });

    test('a combined note is bounded', () {
      // Eight clauses is the fallback's cap; each note is itself capped, so the
      // combined note can never grow without bound.
      final line = [
        'Partner swing',
        ...List.filled(7, 'face partner'),
      ].join('; ');
      final only = _one(line);
      expect(only.note!.length, lessThanOrEqualTo(kMaxFigureNote));
    });
  });

  group('paths that must NOT be disturbed', () {
    test('a hey pass list keeps its bracketed `;` (never split)', () {
      final f = parseFigureLine(
        'Hey 1/2 (WR;PL;MR;N2L~)',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f!.move, 'hey');
      // The `;` stays inside the pass list; the only note is the trailing
      // `~`'s (Caller's Box "partial hey pass"), kept so the mark is not lost
      // on import (agent's call 2026-11-24).
      expect(f.note, 'last pass partial');
    });

    test('a hey whose last pass has no `~` carries no note', () {
      final f = parseFigureLine(
        'Hey 1/2 (WR;PL;MR;N2L)',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f!.move, 'hey');
      expect(f.note, isNull);
    });

    test('a `||` line still fans into a meanwhile container', () {
      final figures = _lines('Balance the ring || California twirl');
      expect(figures, hasLength(1));
      expect(figures.single.isMeanwhile, isTrue);
      expect(figures.single.params['beats'], 8);
    });

    test('a `;` inside a `||` side is still NOT split (unchanged)', () {
      // `meanwhileFromDoublePipe` parses each side with the SINGULAR parser, so
      // the note fallback cannot reach inside a side. Pinned so the asymmetry
      // is a recorded decision, not an accident.
      final figures = _lines('Men walk forward; face up || Women fall back');
      expect(figures, hasLength(1));
      expect(figures.single.isMeanwhile, isTrue);
      expect(figures.single.subFigures.first.isCustom, isTrue);
    });

    test('a complementary long-wave fall-back pair forms one wave', () {
      final only = _one(
        'Women walk forward; form long wave in center || Men fall back',
        beats: 4,
      );
      expect(only.isMeanwhile, isFalse);
      expect(only.move, 'form_a_long_wave');
      expect(only.params['who'], 'role2s');
      expect(only.params['out'], isTrue);
      expect(only.beats, 4);
    });

    test('a non-complementary long-wave fall-back pair stays meanwhile', () {
      final only = _one(
        'Women walk forward; form long wave in center || Women fall back',
        beats: 4,
      );
      expect(only.isMeanwhile, isTrue);
      expect(only.subFigures.any((figure) => figure.isCustom), isTrue);
    });

    test('an all-structuring compound is untouched', () {
      final figures = _lines('Circle left 3/4; form wave of four');
      expect(figures.map((f) => f.move).toList(), [
        'circle',
        'form_short_waves',
      ]);
      expect(figures.every((f) => f.note == null), isTrue);
    });

    test('a degenerate separator run still declines to split', () {
      _staysWholeCustom('Partner swing;; face up');
    });

    test('a single-clause line is unchanged', () {
      final only = _one('Partner swing');
      expect(only.move, 'swing');
      expect(only.note, isNull);
    });
  });

  group('adapter — end to end', () {
    test('a Double slice maps to the existing diagonal-return slice', () {
      final figures = _importFigures([
        '(8) Double slice left:',
        '     (4) On left diagonal, go forward to S1',
        '     (4) On other diagonal, fall back to S2',
      ]);
      expect(figures, hasLength(1));
      final only = figures.single;
      expect(only.move, 'slice');
      expect(only.params['slice'], 'left');
      expect(only.params['return'], 'diagonal');
      expect(only.beats, 8);
      expect(only.note, contains('fall back to S2'));
    });

    test('a Double slice naming a neighbour and the next one maps too', () {
      for (final pair in [
        ['N1', 'N2'],
        ['N2', 'N3'],
      ]) {
        final figures = _importFigures([
          '(8) Double slice left:',
          '     (4) On left diagonal, go forward to ${pair[0]}',
          '     (4) On other diagonal, fall back to ${pair[1]}',
        ]);
        expect(figures, hasLength(1), reason: '$pair');
        expect(figures.single.move, 'slice', reason: '$pair');
        expect(figures.single.params['return'], 'diagonal', reason: '$pair');
        expect(figures.single.note, contains('fall back to ${pair[1]}'));
      }
    });

    test('a Double slice whose diagonals are not consecutive stays custom', () {
      for (final pair in [
        ['N2', 'N2'],
        ['N1', 'N3'],
        ['N1', 'S2'],
        ['S1', 'N2'],
        ['N3', 'N4'],
      ]) {
        final figures = _importFigures([
          '(8) Double slice left:',
          '     (4) On left diagonal, go forward to ${pair[0]}',
          '     (4) On other diagonal, fall back to ${pair[1]}',
        ]);
        expect(figures, hasLength(1), reason: '$pair');
        expect(figures.single.isCustom, isTrue, reason: '$pair');
      }
    });

    test('a near-miss Double slice stays a custom atomic parent', () {
      final figures = _importFigures([
        '(8) Double slice left:',
        '     (4) On left diagonal, go forward to S1',
        '     (4) On other diagonal, fall back from S2',
      ]);
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
      expect(figures.single.params['text'], 'Double slice left');
    });

    test('a cross-line fold PRESERVES the consumed figure\'s clause note', () {
      // `Balance the ring; face up` now structures to `balance_the_ring` + a
      // note, is still a balance LINE, and folds into the following
      // petronella (whose balance IS the ring's). The fold `copyWith`s the
      // SURVIVOR, so without note propagation "face up" would be silently
      // dropped — and it was, before this change: the old whole-custom
      // balance line was consumed by the very same fold. (A ring balance no
      // longer folds into a swing — that would make it the swing pair's.)
      final figures = _importFigures([
        '(4) Balance the ring; face up',
        '(4) Petronella',
      ]);
      expect(figures, hasLength(1));
      expect(figures.single.move, 'petronella');
      expect(figures.single.params['balance'], isTrue);
      expect(figures.single.beats, 8); // 4 + 4, unchanged
      expect(figures.single.note, 'face up');
    });

    test('a hall/ender fold keeps the hall\'s clause note', () {
      final figures = _importFigures([
        '(4) Go down the hall; face down',
        '(4) Bend the line',
      ]);
      expect(figures, hasLength(1));
      expect(figures.single.move, 'down_the_hall');
      expect(figures.single.params['ender'], 'bendTheLine');
      expect(figures.single.beats, 8);
      expect(figures.single.note, 'face down');
    });

    test('the dance\'s total beats are unchanged by the fallback', () {
      final figures = _importFigures([
        '(6) Circle left 3/4; face up',
        '(10) Partner swing',
        '(8) Long lines forward and back; finish proper',
        '(8) Pass through; form long wave in center',
      ]);
      expect(figures.fold<int>(0, (a, f) => a + f.beats), 32);
    });

    test('the note is dialect-rendered, so no canonical token reaches the '
        'reader (#717)', () {
      final figures = _importFigures(['(8) Partner swing; face women']);
      expect(figures.single.note, 'face role2s');
      final renderer = FigureRenderer(contraTaxonomy);
      expect(
        renderer.renderFreeText(figures.single.note!, Dialect.larksRobins),
        'face robins',
      );
      expect(
        renderer.renderFreeText(figures.single.note!, Dialect.leadsFollows),
        'face follows',
      );
    });

    test('a role-bearing note is STORED canonical and only RENDERED per '
        'dialect (#715/#717)', () {
      final renderer = FigureRenderer(contraTaxonomy);
      const expected = {
        '(8) Partner swing; face women': [
          'face role2s',
          'face robins',
          'face follows',
        ],
        '(8) Partner swing; face men': [
          'face role1s',
          'face larks',
          'face leads',
        ],
      };
      for (final entry in expected.entries) {
        final note = _importFigures([entry.key]).single.note!;
        // Stored canonical...
        expect(note, entry.value[0], reason: entry.key);
        // ...and the canonical dialect renders it unchanged, which is exactly
        // why storing the canonical token is correct rather than lossy.
        expect(
          renderer.renderFreeText(note, Dialect.canonical),
          entry.value[0],
          reason: entry.key,
        );
        expect(
          renderer.renderFreeText(note, Dialect.larksRobins),
          entry.value[1],
          reason: entry.key,
        );
        expect(
          renderer.renderFreeText(note, Dialect.leadsFollows),
          entry.value[2],
          reason: entry.key,
        );
      }
    });

    test('a note with NO role token is byte-identical in every dialect', () {
      // The control case for the rule above: dialect rendering only ever
      // touches role terms, so a note that names none must never change.
      final renderer = FigureRenderer(contraTaxonomy);
      const lines = {
        // A swing's facing is its `endFacing` (2026-12-12), so a move with
        // no such param carries the note here.
        '(8) Ones cast off; face up': 'face up',
        '(8) Long lines forward and back; finish proper': 'finish proper',
        '(8) Ones go up outside; return to place': 'return to place',
      };
      for (final entry in lines.entries) {
        final note = _importFigures([entry.key]).single.note!;
        expect(note, entry.value, reason: entry.key);
        for (final dialect in [
          Dialect.canonical,
          Dialect.larksRobins,
          Dialect.leadsFollows,
        ]) {
          expect(
            renderer.renderFreeText(note, dialect),
            entry.value,
            reason: '${entry.key} / ${dialect.name}',
          );
        }
      }
    });

    test('a turn-around line keeps its source beats end to end', () {
      final figures = _importFigures([
        '(4) Petronella turn; women turn around',
        '(12) Partner swing',
      ]);
      expect(figures.fold<int>(0, (a, f) => a + f.beats), 16);
    });
  });
}
