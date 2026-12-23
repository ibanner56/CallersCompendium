import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Tests for the relocated CallersBox/TCB figure-text front-end
/// (`callersbox_figure_dialect.dart`) and the seam it plugs into.
///
/// The exhaustive TCB grammar assertions (every hey pass-list shape, every
/// annotation/`;`-compound case) live in `figure_parser_test.dart`, which now
/// binds to [tcbFigureFrontEnd]. This suite instead pins the RELOCATION itself:
/// the narrowed canonical core does NOT carry the TCB idioms, the TCB front-end
/// re-adds them (byte-identical to the pre-split behavior), and the other two
/// source front-ends are the neutral canonical dialect for now.
void main() {
  group('tcbFigureFrontEnd — mirror pass annotations', () {
    test('pass by matches literal pass through center extraction', () {
      final passBy = parseFigureLine(
        'Neighbor mirror pass by (ones split twos)',
        frontEnd: tcbFigureFrontEnd,
      )!;
      final passThrough = parseFigureLine(
        'Neighbor mirror pass through (ones split twos)',
        frontEnd: tcbFigureFrontEnd,
      )!;
      expect(passBy.move, 'pass_by');
      expect(passThrough.move, 'pass_through');
      expect(passBy.params, passThrough.params);
      expect(passBy.params['center'], 'ones');
      expect(passBy.note, isNull);
      expect(passThrough.note, isNull);
    });

    for (final wording in ['pass by', 'pass through']) {
      test(
        '$wording extracts the same mirror center without changing identity',
        () {
          final bare = parseFigureLine(
            'Neighbor mirror $wording',
            frontEnd: tcbFigureFrontEnd,
          )!;
          final annotated = parseFigureLine(
            'Neighbor mirror $wording (ones split twos) (keep this note)',
            frontEnd: tcbFigureFrontEnd,
          )!;
          expect(annotated.isCustom, isFalse);
          expect(annotated.move, bare.move);
          expect(annotated.params, {...bare.params, 'center': 'ones'});
          expect(annotated.note, 'keep this note');
        },
      );

      test('$wording preserves unmodelled splits as notes', () {
        final f = parseFigureLine(
          'Neighbor mirror $wording (right-end pair split left-end pair)',
          frontEnd: tcbFigureFrontEnd,
        )!;
        expect(f.isCustom, isFalse);
        expect(f.params.containsKey('center'), isFalse);
        expect(f.note, 'right-end pair split left-end pair');
      });

      test('$wording declines non-inverse splits without losing text', () {
        final line = 'Neighbor mirror $wording (ones split threes)';
        final f = parseFigureLine(line, frontEnd: tcbFigureFrontEnd)!;
        expect(f.isCustom, isTrue);
        expect(f.params['text'], line);
      });
    }

    test('a non-mirror pass by keeps its split annotation as a note', () {
      final f = parseFigureLine(
        'Neighbor pass by (ones split twos)',
        frontEnd: tcbFigureFrontEnd,
      )!;
      expect(f.move, 'pass_by');
      expect(f.params.containsKey('center'), isFalse);
      expect(f.note, 'ones split twos');
    });
  });

  group('tcbFigureFrontEnd — hey pass-list decoder (relocated)', () {
    test('decodes a TCB hey pass list into a structured hey', () {
      final f = parseFigureLine(
        'Hey 1/2 (WR;PL;MR;N2L~)',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f, isNotNull);
      expect(f!.isCustom, isFalse);
      expect(f.move, 'hey');
      expect(f.params['length'], 'half');
      expect(f.params['pass1'], 'role2s'); // WR -> W = role2s
      expect(f.params['shoulder'], 'right');
      expect(f.params['pass2'], 'partners'); // PL -> P
    });

    test('the canonical core does NOT decode a hey pass list (→ custom)', () {
      // Without the front-end the pass list is just a parenthetical annotation
      // no recognizer accounts for, so the whole line stays an honest custom.
      final f = parseFigureLine('Hey 1/2 (WR;PL;MR;N2L~)');
      expect(f, isNotNull);
      expect(f!.isCustom, isTrue);
    });
  });

  group('tcbFigureFrontEnd — ()/[] recognition-only annotation strip', () {
    test('strips a TCB param annotation for recognition', () {
      final f = parseFigureLine(
        'Pass through (NR)',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f, isNotNull);
      expect(f!.isCustom, isFalse);
      expect(f.move, 'pass_through');
    });

    test('the canonical core keeps the annotation → line stays custom', () {
      final f = parseFigureLine('Pass through (NR)');
      expect(f, isNotNull);
      expect(f!.isCustom, isTrue);
      // The annotation survives verbatim on the custom fallback (unchanged).
      expect(f.params['text'], contains('(NR)'));
    });

    test('the strip is recognition-only: an unrecognised TCB line keeps '
        'its annotation verbatim even under the front-end', () {
      // "spin the top" is not a covered move, so even with the front-end the
      // line falls to custom carrying the full annotated text.
      final f = parseFigureLine(
        'Spin the top (NR)',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f!.isCustom, isTrue);
      expect(f.params['text'], contains('(NR)'));
    });
  });

  group('parseFigureLines — `;`-compound splitter (relocated)', () {
    test('splits a top-level `;` compound into one figure per clause', () {
      final fs = parseFigureLines(
        'Circle left 3/4; turn alone',
        beats: 8,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(fs.map((f) => f.move), ['circle', 'turn_alone']);
      expect(fs.every((f) => !f.isCustom), isTrue);
      // Lossless beats: the source total rides on the first clause only.
      expect(fs.first.params['beats'], 8);
      expect(fs.last.params.containsKey('beats'), isFalse);
    });

    group('laterClausesShareLineCount (issue #2602)', () {
      test('a counted line stores 0 on every later clause', () {
        final fs = parseFigureLines(
          'Partner swing; cast down; turn alone',
          beats: 8,
          frontEnd: tcbFigureFrontEnd,
          laterClausesShareLineCount: true,
        );
        expect(fs.map((f) => f.move), ['swing', 'cast', 'turn_alone']);
        expect([for (final f in fs) f.params['beats']], [8, 0, 0]);
      });

      test('a line with no count leaves every clause beats-absent', () {
        final fs = parseFigureLines(
          'Partner swing; cast down',
          frontEnd: tcbFigureFrontEnd,
          laterClausesShareLineCount: true,
        );
        expect(fs, hasLength(2));
        expect(fs.any((f) => f.params.containsKey('beats')), isFalse);
      });

      test('a walk-forward fold later in the line shares the count', () {
        // #733's fold reads the last two clauses as one figure, which is a
        // later figure of the line.
        final fs = parseFigureLines(
          'Partner swing; walk forward; form long wave in center',
          beats: 8,
          frontEnd: tcbFigureFrontEnd,
          laterClausesShareLineCount: true,
        );
        expect(fs.map((f) => f.move), ['swing', 'form_a_long_wave']);
        expect([for (final f in fs) f.params['beats']], [8, 0]);
      });

      test('a clause note fallback keeps the later figure at 0', () {
        // The facing clause becomes a note on the circle; turn alone still
        // shares the line's count.
        final fs = parseFigureLines(
          'Circle left 3/4; face up; turn alone',
          beats: 8,
          frontEnd: tcbFigureFrontEnd,
          laterClausesShareLineCount: true,
        );
        expect(fs.map((f) => f.move), ['circle', 'turn_alone']);
        expect(fs.first.note, 'face up');
        expect([for (final f in fs) f.params['beats']], [8, 0]);
      });
    });

    test('the front-end flows through to each clause (all-or-nothing)', () {
      // First clause needs the TCB annotation strip. With the front-end both
      // clauses structure; without it the first clause fails and the whole
      // line collapses to a single custom figure.
      const line = 'Pass through (NR); turn alone';
      final tcb = parseFigureLines(line, beats: 8, frontEnd: tcbFigureFrontEnd);
      expect(tcb.map((f) => f.move), ['pass_through', 'turn_alone']);

      final canonical = parseFigureLines(line, beats: 8);
      expect(canonical, hasLength(1));
      expect(canonical.single.isCustom, isTrue);
    });

    test('a line with no top-level `;` yields the single-line result', () {
      final fs = parseFigureLines('Neighbor swing', beats: 16);
      expect(fs, hasLength(1));
      expect(fs.single.move, 'swing');
    });

    test('a top-level `||` (simultaneity) fans into a `meanwhile` container '
        '(#591/#572)', () {
      // Both "Balance" and "swing" structure via the TCB front-end, so the
      // line fans into one meanwhile container carrying both sides — no
      // longer a single opaque whole-custom figure.
      final fs = parseFigureLines(
        'Balance || swing',
        beats: 6,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(fs, hasLength(1));
      final container = fs.single;
      expect(container.isCustom, isFalse);
      expect(container.isMeanwhile, isTrue);
      expect(container.subFigures.map((f) => f.move), ['balance', 'swing']);
      expect(container.subFigures.every((f) => !f.isCustom), isTrue);
      // Shared beats ride on the container, never per-side.
      expect(container.params['beats'], 6);
      expect(
        container.subFigures.every((f) => !f.params.containsKey('beats')),
        isTrue,
      );
    });

    test('issue #591\'s own example: "Women allemande left 1 || Men orbit '
        'clockwise ½" fans into a meanwhile container', () {
      // Both sides structure: allemande and (issue #295) the now-first-class
      // orbit. The container is built either way, and neither side is dropped.
      final fs = parseFigureLines(
        'Women allemande left 1 || Men orbit clockwise ½',
        beats: 6,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(fs, hasLength(1));
      final container = fs.single;
      expect(container.isMeanwhile, isTrue);
      expect(container.params['beats'], 6);
      final sides = container.subFigures;
      expect(sides, hasLength(2));
      expect(sides[0].move, 'allemande');
      expect(sides[0].isCustom, isFalse);
      expect(sides[0].params['who'], 'role2s');
      expect(sides[1].move, 'orbit');
      expect(sides[1].isCustom, isFalse);
      expect(sides[1].params['who'], 'role1s');
      expect(sides[1].params['direction'], 'clockwise');
      expect(sides[1].params['travel'], 0.5);
    });

    test('a security bound: more than kMaxMeanwhileSides top-level `||` '
        'separators safely degrades to the pre-#591 whole-custom fallback '
        '(never throws, never truncates)', () {
      // 7 sides: one more than kMaxMeanwhileSides (6). A hostile/malformed
      // import line can't force an oversized meanwhile container or crash
      // the factory's precondition — it just falls back to today's
      // behaviour, unmodified and undropped.
      final line = List.filled(7, 'Circle left').join(' || ');
      final fs = parseFigureLines(line, beats: 8, frontEnd: tcbFigureFrontEnd);
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.isMeanwhile, isFalse);
      expect(fs.single.params['text'], line);
    });

    test('a degenerate leading `||` (empty first side) declines to fan out '
        'and stays whole-custom', () {
      final fs = parseFigureLines(
        '|| swing',
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.isMeanwhile, isFalse);
    });

    test('a degenerate trailing `||` (empty last side) declines to fan out '
        'and stays whole-custom', () {
      final fs = parseFigureLines(
        'Balance ||',
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.isMeanwhile, isFalse);
    });

    test('a degenerate empty middle side (`A|| ||B`) declines to fan out '
        'and stays whole-custom', () {
      final fs = parseFigureLines(
        'Balance|| ||swing',
        beats: 4,
        frontEnd: tcbFigureFrontEnd,
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.isMeanwhile, isFalse);
    });
  });

  group('adapter front-ends are independently-callable', () {
    test('CallersCompanion stays canonical; ContraDB-HTML is now enriched', () {
      // Named, independently-callable seams, which the free-text fan-out
      // (`figureFanOutFrontEnds`) selects among. CallersCompanion is still the
      // neutral canonical dialect; ContraDB-HTML now carries its own dedicated
      // reverse-parsers.
      expect(
        identical(callersCompanionFigureFrontEnd, canonicalFigureFrontEnd),
        isTrue,
      );
      expect(
        identical(contraDbHtmlFigureFrontEnd, canonicalFigureFrontEnd),
        isFalse,
      );
      expect(contraDbHtmlFigureFrontEnd.preRecognizers, isNotEmpty);
    });

    test('the neutral front-ends leave TCB notation unstructured', () {
      for (final frontEnd in [
        contraDbHtmlFigureFrontEnd,
        callersCompanionFigureFrontEnd,
      ]) {
        expect(
          parseFigureLine('Hey 1/2 (WR;PL)', frontEnd: frontEnd)!.isCustom,
          isTrue,
        );
      }
      // The canonical/CallersCompanion front-end still leaves a bare
      // `Pass through (NR)` unstructured (no ContraDB direction render).
      expect(
        parseFigureLine(
          'Pass through (NR)',
          frontEnd: callersCompanionFigureFrontEnd,
        )!.isCustom,
        isTrue,
      );
      // The ContraDB HTML front-end now recognises a bare `pass through` and
      // keeps the trailing qualifier as a verbatim note (#585): programs render
      // bare pass-throughs (e.g. The Hobbit, Sweet Vicki), so this is a modeled
      // figure rather than custom.
      final passThrough = parseFigureLine(
        'Pass through (NR)',
        frontEnd: contraDbHtmlFigureFrontEnd,
      )!;
      expect(passThrough.isCustom, isFalse);
      expect(passThrough.move, 'pass_through');
      expect(passThrough.note, '(NR)');
    });
  });

  // Issue #749 / #840 Part E — single-file promenade clockwise/counterclockwise
  // recognized from TCB source text and mapped to circle.
  group('tcbFigureFrontEnd — single file promenade → circle (#749 Part E)', () {
    // "Single file promenade clockwise" is TCB's label for a circle-left in
    // single-file formation. In contra convention, "circle left" travels
    // clockwise. The recognizer maps:
    //   clockwise → direction:'left'   (circle left = clockwise)
    //   counterclockwise → direction:'right'  (circle right = counterclockwise)
    test(
      'Single file promenade clockwise → circle, direction:left, singleFile:true',
      () {
        final f = parseFigureLine(
          'Single file promenade clockwise 4 places',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isFalse);
        expect(f.move, 'circle');
        expect(f.params['direction'], 'left');
        expect(f.params['singleFile'], isTrue);
      },
    );

    test(
      'Single file promenade counterclockwise → circle, direction:right',
      () {
        final f = parseFigureLine(
          'Single file promenade counterclockwise 4 places',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isFalse);
        expect(f.move, 'circle');
        expect(f.params['direction'], 'right');
        expect(f.params['singleFile'], isTrue);
      },
    );

    // Hudson's failure-sheet note on Frannie's Alarm Clock (#12216,
    // 2026-12-04): "the 1 here means once around, not one place".
    for (final (amount, places) in [
      ('1', 4),
      ('1 & 1/4', 5),
      ('1 and 1/4', 5),
      ('1-1/4', 5),
      ('1 1/4', 5),
      ('1 1/2', 6),
      ('1 & ½', 6),
      ('2', 8),
      ('1 place', 1),
      ('3 places', 3),
    ]) {
      test('Single file promenade counterclockwise $amount is $places places '
          '(times around)', () {
        final f = parseFigureLine(
          'Single file promenade counterclockwise $amount; women turn around',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isFalse);
        expect(f.move, 'circle');
        expect(f.params['places'], places);
      });
    }

    test('a mixed number with a non-quarter part rounds and keeps the source '
        'amount in the note', () {
      final f = parseFigureLine(
        'Single file promenade clockwise 1 & 1/3',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f!.isCustom, isFalse);
      expect(f.params['places'], 5);
      expect(f.note, '1 & 1/3');
    });

    for (final amount in ['3', '2 & 3/4']) {
      test('Single file promenade clockwise $amount (past 10 places) '
          'declines to custom', () {
        final f = parseFigureLine(
          'Single file promenade clockwise $amount',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f!.isCustom, isTrue);
      });
    }

    test('Single file promenade clockwise 3 places — places captured', () {
      final f = parseFigureLine(
        'Single file promenade clockwise 3 places',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f, isNotNull);
      expect(f!.params['places'], 3);
    });

    test(
      'Single file promenade clockwise 3/4 — slash fraction decoded as 3 places',
      () {
        // `3/4` in TCB circle context = 3 quarter-turns = 3 places.
        // Red-run target: the bug was alt-1 of _placesRe matching `3` alone,
        // leaving `/4` as the note and storing places:3 with a garbage note.
        // After fix: `3/4` matches as a unit → places:3, no note.
        final f = parseFigureLine(
          'Single file promenade clockwise 3/4',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isFalse);
        expect(f.params['places'], 3);
        expect(f.note, isNull); // no orphaned `/4` in note
      },
    );

    // Maintainer ruling: non-quarter places fractions ROUND to the nearest
    // quarter place (ties half up) rather than declining to custom, and the
    // source amount leads the note so the rounded count is never silent. This
    // supersedes the 2026-08-11 ruling these lines used to decline under.
    final rounded = <String, ({int places, String note})>{
      'Single file promenade clockwise 1/3': (places: 1, note: '1/3'),
      'Single file promenade clockwise ⅓': (places: 1, note: '⅓'),
      'Single file promenade clockwise 5/8': (places: 3, note: '5/8'),
      'Single file promenade clockwise 1⅔': (places: 7, note: '1⅔'),
      'Single file promenade counterclockwise 2/3 (NL)': (
        places: 3,
        note: '2/3; (NL)',
      ),
    };
    rounded.forEach((line, expected) {
      test(
        '$line — non-quarter amount rounds to ${expected.places} places',
        () {
          final f = parseFigureLine(line, frontEnd: tcbFigureFrontEnd);
          expect(f, isNotNull);
          expect(f!.isCustom, isFalse, reason: line);
          expect(f.move, 'circle', reason: line);
          expect(f.params['singleFile'], isTrue, reason: line);
          expect(f.params['places'], expected.places, reason: line);
          expect(f.note, expected.note, reason: line);
        },
      );
    });

    group('explicit fractional places stay custom', () {
      for (final amount in [
        '1 1/2',
        '1 & 1/2',
        '1 and 1/2',
        '1-1/2',
        '1 & ½',
        '1½',
        '1/2',
        '½',
        '3/8',
        '⅔',
        '1⅔',
      ]) {
        test('$amount is not a number of turns', () {
          for (final direction in ['clockwise', 'counterclockwise']) {
            for (final unit in ['places', 'place']) {
              final line = 'Single file promenade $direction $amount $unit';
              final f = parseFigureLine(
                line,
                beats: 8,
                progression: true,
                frontEnd: tcbFigureFrontEnd,
              )!;
              expect(f.isCustom, isTrue, reason: '$line: ${f.params}');
              expect(f.params['text'], line);
              expect(f.params.containsKey('places'), isFalse);
              expect(f.beats, 8);
              expect(f.progression, isTrue);
            }
          }
        });
      }
    });

    // The _declineSingleFileCircle veto still guards amounts that match
    // _placesRe but are not decodable fractions at all (improper, or a
    // denominator past the rounding cap): without it `_promenadeAnnotation`
    // would claim the line as a `promenade` — wrong move.
    for (final line in [
      'Single file promenade clockwise 5/3',
      'Single file promenade clockwise 1/32',
    ]) {
      test('$line — undecodable amount declines to custom', () {
        final f = parseFigureLine(line, frontEnd: tcbFigureFrontEnd);
        expect(f, isNotNull);
        expect(f!.isCustom, isTrue, reason: line);
      });
    }

    test(
      'Single file promenade clockwise 1½ — mixed-number glyph decoded as 6 places',
      () {
        final f = parseFigureLine(
          'Single file promenade clockwise 1½',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f, isNotNull);
        expect(f!.params['places'], 6);
        expect(f.note, isNull);
      },
    );

    test('plain "Single file promenade clockwise" (no places) — not custom', () {
      // Without a places count the figure is still structured (default places=4
      // from the taxonomy).
      final f = parseFigureLine(
        'Single file promenade clockwise',
        frontEnd: tcbFigureFrontEnd,
      );
      expect(f, isNotNull);
      expect(f!.isCustom, isFalse);
      expect(f.move, 'circle');
    });

    test(
      'trailing whitespace in input — note casing preserved, no truncation',
      () {
        // Guards the suffix arithmetic: `source` and `lower` are both trimmed
        // from the same string, so their lengths are equal and the offset is safe.
        final f = parseFigureLine(
          'Single file promenade clockwise SomeNote  ',
          frontEnd: tcbFigureFrontEnd,
        );
        expect(f, isNotNull);
        expect(f!.note, 'SomeNote'); // original casing, no front-truncation
      },
    );

    // Red-run target: comment out _singleFileCircleRecognizer in
    // tcbFigureFrontEnd.preRecognizers → parseFigureLine falls through to
    // custom, isCustom becomes true.
  });

  group(
    'tcbFigureFrontEnd — other front-ends do NOT recognize single-file circle',
    () {
      // This pattern is TCB-specific. The canonical and callersCompanion
      // front-ends should leave it as custom.
      test(
        'canonicalFigureFrontEnd leaves "Single file promenade clockwise" as custom',
        () {
          final f = parseFigureLine(
            'Single file promenade clockwise 4 places',
            frontEnd: canonicalFigureFrontEnd,
          );
          expect(f?.isCustom ?? true, isTrue);
        },
      );

      test(
        'callersCompanionFigureFrontEnd leaves "Single file promenade clockwise" as custom',
        () {
          final f = parseFigureLine(
            'Single file promenade clockwise 4 places',
            frontEnd: callersCompanionFigureFrontEnd,
          );
          expect(f?.isCustom ?? true, isTrue);
        },
      );
    },
  );
}
