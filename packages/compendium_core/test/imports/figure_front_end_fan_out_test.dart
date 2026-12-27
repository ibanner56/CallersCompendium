import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// A stub front-end whose pre-recognizer structures any scrubbed line that
/// satisfies [when] to a valid `swing`/neighbors figure carrying [note], so a
/// test can tell WHICH front-end produced a fan-out winner by its note. Because
/// it always carries a note it is a NOTE-BEARING (tier-2) attempt, which is
/// exactly what the precedence-within-a-tier tests below want (they compare
/// several note-bearing stubs with equal-length notes, so the highest-precedence
/// one wins; #1971 ranks unequal notes by length first). When [when]
/// is not satisfied the pre-recognizer returns null and the line falls to the
/// shared recognizers (which do not recognize the nonsense sentinels used here),
/// so the stub effectively "misses" and degrades to custom.
FigureFrontEnd _stub(String note, {required bool Function(String) when}) =>
    FigureFrontEnd(
      preRecognizers: [
        (scrubbed) => when(scrubbed.toLowerCase())
            ? FigureMatch('swing', params: {'who': 'neighbors'}, note: note)
            : null,
      ],
    );

/// A CLEAN (noteless) stub front-end that structures any line satisfying [when]
/// to a `swing` figure with the given [who], identifiable by that param rather
/// than a note. Used to test precedence WITHIN the clean (tier-1) band, where a
/// note would otherwise change the tier.
FigureFrontEnd _cleanStub(String who, {required bool Function(String) when}) =>
    FigureFrontEnd(
      preRecognizers: [
        (scrubbed) => when(scrubbed.toLowerCase())
            ? FigureMatch('swing', params: {'who': who})
            : null,
      ],
    );

bool _always(String _) => true;
bool _never(String _) => false;

void main() {
  // A nonsense sentinel the shared recognizers never structure, so ONLY a
  // stub's pre-recognizer can turn it non-custom.
  const sentinel = 'plover';

  group('figureFanOutFrontEnds (default precedence list)', () {
    test('is ordered ContraDB > CallersBox/TCB > CallersCompanion', () {
      expect(figureFanOutFrontEnds, hasLength(3));
      expect(
        identical(figureFanOutFrontEnds[0], contraDbHtmlFigureFrontEnd),
        isTrue,
      );
      expect(identical(figureFanOutFrontEnds[1], tcbFigureFrontEnd), isTrue);
      expect(
        identical(figureFanOutFrontEnds[2], callersCompanionFigureFrontEnd),
        isTrue,
      );
    });

    test('is unmodifiable', () {
      expect(
        () => figureFanOutFrontEnds.add(canonicalFigureFrontEnd),
        throwsUnsupportedError,
      );
    });
  });

  group('parseFigureLineFanOut — precedence ordering', () {
    test('highest-precedence non-custom result wins when >1 structures', () {
      final f = parseFigureLineFanOut(
        sentinel,
        frontEnds: [
          _stub('fe1', when: _always),
          _stub('fe2', when: _always),
          _stub('fe3', when: _always),
        ],
      );
      expect(f, isNotNull);
      expect(f!.isCustom, isFalse);
      expect(f.note, 'fe1');
    });

    test('a lower-precedence front-end is used only when higher ones miss', () {
      final f = parseFigureLineFanOut(
        sentinel,
        frontEnds: [
          _stub('fe1', when: _never), // misses -> custom
          _stub('fe2', when: _always), // wins
          _stub('fe3', when: _always),
        ],
      );
      expect(f!.isCustom, isFalse);
      expect(f.note, 'fe2');
    });

    test('the third front-end wins when the first two miss', () {
      final f = parseFigureLineFanOut(
        sentinel,
        frontEnds: [
          _stub('fe1', when: _never),
          _stub('fe2', when: _never),
          _stub('fe3', when: _always),
        ],
      );
      expect(f!.isCustom, isFalse);
      expect(f.note, 'fe3');
    });
  });

  // #1971: among note-bearing readings, the one leaving fewer letters and
  // digits unexplained wins; precedence only breaks a tie (the stubs above
  // carry equal-length notes for that reason).
  group('parseFigureLineFanOut — coverage between note-bearing readings', () {
    test('a later front-end that explains more of the line wins', () {
      final f = parseFigureLineFanOut(
        sentinel,
        frontEnds: [
          _stub('1.5 (face P)', when: _always),
          _stub('face P', when: _always),
        ],
      );
      expect(f!.note, 'face P');
    });

    test('brackets and punctuation do not count', () {
      final f = parseFigureLineFanOut(
        sentinel,
        frontEnds: [
          _stub('(NR)', when: _always),
          _stub('NR', when: _always),
        ],
      );
      expect(f!.note, '(NR)');
    });
  });

  group('parseFigureLineFanOut — custom fallback when all miss', () {
    test(
      'returns an import-gap custom preserving text, beats, progression',
      () {
        final f = parseFigureLineFanOut(
          'qwx zzz nonsense',
          beats: 8,
          progression: true,
          frontEnds: [
            _stub('a', when: _never),
            _stub('b', when: _never),
            _stub('c', when: _never),
          ],
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isTrue);
        expect(f.customOrigin, CustomOrigin.importGap);
        expect(f.params['text'], 'qwx zzz nonsense');
        expect(f.params['beats'], 8);
        expect(f.progression, isTrue);
      },
    );

    test('returns null (nothing to store) when empty after scrubbing', () {
      expect(parseFigureLineFanOut('   '), isNull);
      expect(
        parseFigureLineFanOut('   ', frontEnds: [_stub('a', when: _always)]),
        isNull,
      );
    });

    test('an EMPTY frontEnds list is coalesced to the defaults (never drops '
        'a non-empty line)', () {
      // A structurable line still structures via the default precedence list.
      final structured = parseFigureLineFanOut('neighbor swing', frontEnds: []);
      expect(structured, isNotNull);
      expect(structured!.isCustom, isFalse);
      expect(structured.move, 'swing');
      // A nonsense line still becomes an import-gap custom, NOT dropped to null.
      final custom = parseFigureLineFanOut(
        'qwx zzz nonsense',
        beats: 4,
        frontEnds: [],
      );
      expect(custom, isNotNull);
      expect(custom!.isCustom, isTrue);
      expect(custom.customOrigin, CustomOrigin.importGap);
      expect(custom.params['beats'], 4);
    });
  });

  group(
    'parseFigureLineFanOut — structured result carries beats/progression',
    () {
      test(
        'a winning structured figure keeps the source beats and progression',
        () {
          final f = parseFigureLineFanOut(
            sentinel,
            beats: 12,
            progression: true,
            frontEnds: [_stub('win', when: _always)],
          );
          expect(f!.isCustom, isFalse);
          expect(f.move, 'swing');
          expect(f.params['beats'], 12);
          expect(f.progression, isTrue);
          expect(f.note, 'win');
        },
      );
    },
  );

  group('parseFigureLineFanOut — defaults reach the real front-ends', () {
    test('a plain line structures via the default precedence list', () {
      final f = parseFigureLineFanOut('neighbor swing');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.params['who'], 'neighbors');
    });

    test('a TCB hey pass-list structures via the CallersBox attempt', () {
      // The parenthetical pass list is TCB-specific; the enriched ContraDB
      // front-end does not decode it, so the fan-out falls through to TCB.
      final f = parseFigureLineFanOut('hey 1/2 (ml;pr)');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'hey');
    });

    test(
      'a TCB long-wave fall-back pair upgrades through the singular path',
      () {
        final f = parseFigureLineFanOut(
          'Women walk forward; form long wave in center || Men fall back',
          beats: 4,
          progression: true,
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isFalse);
        expect(f.isMeanwhile, isFalse);
        expect(f.move, 'form_a_long_wave');
        expect(f.params['who'], 'role2s');
        expect(f.params['out'], isTrue);
        expect(f.params['beats'], 4);
        expect(f.progression, isTrue);
      },
    );
  });

  group('parseFigureLineFanOut — ContraDB precedence (real enriched front-end)', () {
    // `slide left along set` renders ContraDB's slideAlongSetWords; only the
    // enriched contraDbHtmlFigureFrontEnd reverse-parses it. The shared/TCB
    // recognizers choke on the trailing "along set" and fall to custom, so this
    // line proves the fan-out actually consults ContraDB — and that ContraDB
    // sits at the FRONT of the precedence list.
    test('a ContraDB-only line structures via the ContraDB front-end', () {
      final f = parseFigureLineFanOut('slide left along set');
      expect(f, isNotNull);
      expect(f!.isCustom, isFalse);
      expect(f.move, 'slide_along_set');
      expect(f.params['slide'], 'left');
    });

    test(
      'the same line stays custom when ContraDB is removed from the fan-out',
      () {
        // With only TCB + CC, nothing reverse-parses "along set", so the win above
        // is attributable specifically to ContraDB's presence and precedence.
        final f = parseFigureLineFanOut(
          'slide left along set',
          frontEnds: [tcbFigureFrontEnd, callersCompanionFigureFrontEnd],
        );
        expect(f, isNotNull);
        expect(f!.isCustom, isTrue);
        expect(f.customOrigin, CustomOrigin.importGap);
      },
    );

    test('a ContraDB allemande carries its verbatim trailing note through the '
        'fan-out', () {
      // ContraDB appends a figure's free-text note with no separator; its
      // reverse-parser captures the tail as the figure note. TCB/CC would reject
      // the leftover prose and fall to custom, so a preserved note is a
      // ContraDB-front-end signature proving ContraDB produced the winner.
      final f = parseFigureLineFanOut(
        "role1s allemande left 1x - don't let go",
      );
      expect(f!.isCustom, isFalse);
      expect(f.move, 'allemande');
      expect(f.params['who'], 'role1s');
      expect(f.params['hand'], 'left');
      expect(f.note, "1x - don't let go");
    });

    test(
      'ContraDB wins over a lower-precedence front-end that also structures',
      () {
        // Place the REAL enriched ContraDB front-end ahead of a CLEAN stub that
        // would structure the same line to a DIFFERENT move: within the clean
        // tier, precedence decides, so the fan-out must take ContraDB's
        // slide_along_set, not the stub's swing.
        final f = parseFigureLineFanOut(
          'slide left along set',
          frontEnds: [
            contraDbHtmlFigureFrontEnd,
            _cleanStub('neighbors', when: _always),
          ],
        );
        expect(f!.isCustom, isFalse);
        expect(f.move, 'slide_along_set');
      },
    );

    test('a lower-precedence CLEAN front-end wins by position over another '
        'clean one ordered behind it', () {
      // Two clean stubs, distinguished by `who`: the FIRST (highest-precedence)
      // wins, confirming position governs within the clean tier.
      final f = parseFigureLineFanOut(
        'plover',
        frontEnds: [
          _cleanStub('partners', when: _always),
          _cleanStub('neighbors', when: _always),
        ],
      );
      expect(f!.isCustom, isFalse);
      expect(f.params['who'], 'partners');
    });

    test('a CLEAN lower-precedence parse beats a NOTE-BEARING higher one '
        '(balance & swing fidelity)', () {
      // The enriched ContraDB front-end reads "balance and swing" as a bare
      // `balance` and drops "and swing (NR)" into a note; TCB reads the whole
      // line cleanly as swing with a balance prefix. The clean TCB parse must
      // win over ContraDB's higher-precedence note-bearing one so the swing is
      // not silently lost.
      final f = parseFigureLineFanOut('neighbors balance and swing (NR)');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.params['who'], 'neighbors');
      expect(f.params['prefix'], 'balance');
      expect(f.note, 'NR');
    });

    test('a single line with a real fractional-places move prefers the clean '
        'TCB parse over ContraDBs note-bearing one', () {
      // "circle left 3/4": ContraDB captures "3/4" as a note (no fractional
      // places recognizer); TCB parses places:3. The clean TCB parse wins.
      final f = parseFigureLineFanOut('circle left 3/4');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'circle');
      expect(f.params['places'], 3);
      expect(f.note, isNull);
    });

    test('a top-level `||` fans into a `meanwhile` container even in the '
        'SINGULAR (reparse) path (#591/#572)', () {
      // Both "circle left" and "swing" structure via the TCB attempt's
      // `meanwhileFromDoublePipe` fan-out, tried BEFORE ContraDB's
      // note-swallowing whole-line attempt would otherwise win — the clean
      // container beats the note-bearing single figure per the existing
      // clean > note-bearing tier rule.
      final f = parseFigureLineFanOut('circle left || swing');
      expect(f!.isCustom, isFalse);
      expect(f.isMeanwhile, isTrue);
      expect(f.subFigures.map((s) => s.move), ['circle', 'swing']);
      expect(f.subFigures.every((s) => !s.isCustom), isTrue);
    });

    test('the plural entry point also structures a ContraDB-only line', () {
      final fs = parseFigureLinesFanOut('slide left along set');
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isFalse);
      expect(fs.single.move, 'slide_along_set');
    });
  });

  group('parseFigureLinesFanOut — single line', () {
    test('a recognised single line yields one structured figure', () {
      final fs = parseFigureLinesFanOut('neighbor swing');
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isFalse);
      expect(fs.single.move, 'swing');
    });

    test('empty after scrubbing yields no figures', () {
      expect(parseFigureLinesFanOut('   '), isEmpty);
    });

    test('an EMPTY frontEnds list is coalesced to the defaults (never drops '
        'a non-empty line)', () {
      final structured = parseFigureLinesFanOut(
        'neighbor swing',
        frontEnds: [],
      );
      expect(structured, hasLength(1));
      expect(structured.single.isCustom, isFalse);
      expect(structured.single.move, 'swing');

      final custom = parseFigureLinesFanOut('qwx zzz nonsense', frontEnds: []);
      expect(custom, hasLength(1));
      expect(custom.single.isCustom, isTrue);
      expect(custom.single.customOrigin, CustomOrigin.importGap);
    });
  });

  group('parseFigureLinesFanOut — segmentation (only TCB `;`-splits)', () {
    test(
      'a fully-structured `;`-compound splits via the CallersBox attempt',
      () {
        final fs = parseFigureLinesFanOut('Circle left 3/4; turn alone');
        expect(fs.map((f) => f.move), ['circle', 'turn_alone']);
        expect(fs.every((f) => !f.isCustom), isTrue);
      },
    );

    test(
      'all-or-nothing: an unstructurable clause keeps the whole line custom',
      () {
        final fs = parseFigureLinesFanOut('Circle left 3/4; yadda blorp');
        expect(fs, hasLength(1));
        expect(fs.single.isCustom, isTrue);
        expect(fs.single.customOrigin, CustomOrigin.importGap);
      },
    );

    test('a top-level `||` fans into a `meanwhile` container (#591/#572)', () {
      final fs = parseFigureLinesFanOut('circle left || swing');
      expect(fs, hasLength(1));
      final container = fs.single;
      expect(container.isCustom, isFalse);
      expect(container.isMeanwhile, isTrue);
      expect(container.subFigures.map((f) => f.move), ['circle', 'swing']);
    });

    test('front-ends other than TCB do NOT `;`-split the line', () {
      // With TCB excluded from the fan-out, the `;`-compound is never split:
      // each remaining front-end tries the whole line as one figure, which
      // cannot structure, so the line stays a single whole-line custom.
      final fs = parseFigureLinesFanOut(
        'Circle left 3/4; turn alone',
        frontEnds: [contraDbHtmlFigureFrontEnd, callersCompanionFigureFrontEnd],
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
    });
  });

  group('parseFigureLinesFanOut — precedence with injected front-ends', () {
    test('highest-precedence structured whole-line attempt wins', () {
      final fs = parseFigureLinesFanOut(
        'plover',
        frontEnds: [
          _stub('fe1', when: _always),
          _stub('fe2', when: _always),
        ],
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isFalse);
      expect(fs.single.note, 'fe1');
    });

    test('falls through to a lower front-end when the higher one misses', () {
      final fs = parseFigureLinesFanOut(
        'plover',
        frontEnds: [
          _stub('fe1', when: _never),
          _stub('fe2', when: _always),
        ],
      );
      expect(fs.single.isCustom, isFalse);
      expect(fs.single.note, 'fe2');
    });

    test('all miss -> single import-gap custom carrying the line', () {
      final fs = parseFigureLinesFanOut(
        'qwx zzz nonsense',
        beats: 6,
        frontEnds: [
          _stub('a', when: _never),
          _stub('b', when: _never),
        ],
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.customOrigin, CustomOrigin.importGap);
      expect(fs.single.params['beats'], 6);
    });
  });

  group('TCB combined-note agreement with import path (#777)', () {
    test('chain clause-note: import and entry agree on combined note (#734+#777)', () {
      // 'Ladies chain to partner; face down' — TCB splits on `;` and combines
      // the recognizer note ('to partner') with the clause note ('face down')
      // via combineFigureNotes, producing note='to partner; face down'.
      // Before #777's fix _classify demoted that result to none (note had `; `),
      // and ContraDB's non-splitting attempt produced the same note and was also
      // demoted — both paths went to none and the fan-out fell back to custom.
      // After the fix the TCB result is accepted (TCB is exempt from the check).
      const line = 'Ladies chain to partner; face down';
      final importResult = parseFigureLines(line, frontEnd: tcbFigureFrontEnd);
      final entryResult = parseFigureLinesFanOut(line);

      expect(importResult, hasLength(1));
      expect(importResult.single.isCustom, isFalse);
      expect(importResult.single.move, 'chain');
      expect(importResult.single.note, 'to partner; face down');

      // The entry path must agree — structured, same move, same note.
      expect(entryResult, hasLength(1));
      expect(entryResult.single.isCustom, isFalse);
      expect(entryResult.single.move, importResult.single.move);
      expect(entryResult.single.note, importResult.single.note);
    });

    test('promenade bracket+annotation: import and entry agree (#740+#777)', () {
      // '[Ones and twos] Partner promenade across (without courtesy turn)' —
      // TCB's _promenadeAnnotation joins both annotations with _joinAnnotations
      // into note='Ones and twos; without courtesy turn'. ContraDB cannot
      // structure the bracketed subject and degrades to custom; TCB's result
      // was also demoted by _noteSwallowedCompound (note had `; `) on origin/main,
      // making the fan-out return custom. After the fix TCB is accepted.
      const line =
          '[Ones and twos] Partner promenade across (without courtesy turn)';
      final importResult = parseFigureLines(line, frontEnd: tcbFigureFrontEnd);
      final entryResult = parseFigureLinesFanOut(line);

      expect(importResult.single.isCustom, isFalse);
      expect(importResult.single.move, 'promenade');
      expect(importResult.single.note, 'Ones and twos; without courtesy turn');

      expect(entryResult.single.isCustom, isFalse);
      expect(entryResult.single.move, importResult.single.move);
      expect(entryResult.single.note, importResult.single.note);
    });

    test('non-TCB front-end: ;-note demoted by guard, custom fallback returned '
        '(#777)', () {
      // Use a stub (non-tcbFigureFrontEnd) whose pre-recognizer always returns
      // a swing figure carrying a top-level ';' in the note. _classify calls
      // _noteSwallowedCompound, which fires → _AttemptTier.none. A second stub
      // that always MISSES supplies the custom fallback (shared recognizers
      // produce an import-gap custom for the sentinel, which is an unrecognised
      // nonsense word).
      //
      // This test goes RED when the guard is disabled for ALL front-ends
      // (e.g. `if (false && !identical(frontEnd, tcbFigureFrontEnd) && …)` in
      // _classify): the note-bearing swing slips through as noteBearing and
      // f.isCustom is false.  The reverse mutation — dropping the
      // `!identical(frontEnd, tcbFigureFrontEnd)` exemption so the guard fires
      // for every front-end — is pinned by the two TCB combined-note tests above,
      // which go RED under that mutation.
      final f = parseFigureLineFanOut(
        sentinel,
        frontEnds: [
          _stub(
            'has; separator',
            when: _always,
          ), // fires _noteSwallowedCompound → none
          _stub(
            'irrelevant',
            when: _never,
          ), // misses → custom fallback from shared recognizers
        ],
      );
      expect(f, isNotNull);
      expect(
        f!.isCustom,
        isTrue,
      ); // guard rejected the note-bearing swing result
    });
    test('annotation-borne || in TCB note: import and entry agree (#777)', () {
      // 'Partner promenade across (a || b)' — the || is inside parens, so
      // _splitTopLevel ignores it; meanwhileFromDoublePipe never sees it.
      // TCB's _promenadeAnnotation preserves the bracketed text as-is, producing
      // note='a || b'.  _noteSwallowedCompound fires on that note (top-level ||
      // after the note field is examined), but the TCB exemption skips the check.
      // On origin/main (no exemption) the import path still returned
      // promenade with note='a || b' — parseFigureLines never calls _classify,
      // so the guard can't reach it. The entry path (parseFigureLinesFanOut)
      // returned custom; the exemption restores agreement between them.
      const line = 'Partner promenade across (a || b)';
      final importResult = parseFigureLines(line, frontEnd: tcbFigureFrontEnd);
      final entryResult = parseFigureLinesFanOut(line);

      expect(importResult.single.isCustom, isFalse);
      expect(importResult.single.move, 'promenade');
      expect(importResult.single.note, 'a || b');

      expect(entryResult.single.isCustom, isFalse);
      expect(entryResult.single.move, importResult.single.move);
      expect(entryResult.single.note, importResult.single.note);
    });
    test('TCB oversized-|| line is custom — isCustom guard fires before note '
        'check (#777)', () {
      // kMaxMeanwhileSides = 6; 7 sides decline meanwhileFromDoublePipe.
      // _attemptLine falls back to parseFigureLine on the raw '||'-bearing text;
      // no recogniser structures it → custom figure.  _classify's first check
      // (result.any((f) => f.isCustom)) short-circuits before
      // _noteSwallowedCompound — the TCB exemption is inert for ||.
      final result = parseFigureLineFanOut(
        'Balance || Swing || Allemande || Star || Circle || Dosado || Chain',
        frontEnds: [tcbFigureFrontEnd],
      );
      expect(result?.isCustom, isTrue);
    });
  });

  group('parseFigureLinesFanOut — demoteNoteTails', () {
    test('default (imports) no longer keeps a bare-number tail (#1971)', () {
      // A note opening with a number is an amount the reader did not take, so
      // imports leave the line custom too, rather than a swing noting "16".
      final f = parseFigureLinesFanOut('neighbors swing 16').single;
      expect(f.isCustom, isTrue);
    });

    test('demoteNoteTails turns a bare-number note tail into a custom', () {
      final f = parseFigureLinesFanOut(
        'neighbors swing 16',
        demoteNoteTails: true,
      ).single;
      expect(f.isCustom, isTrue);
      expect(f.customOrigin, CustomOrigin.importGap);
    });

    test('demoteNoteTails keeps a genuine prose tail as a note', () {
      // `slowly` is not a move name, `and back` or a number, so the note must
      // survive; demoting every note-bearing attempt would turn this custom.
      final f = parseFigureLinesFanOut(
        'neighbors swing slowly',
        demoteNoteTails: true,
      ).single;
      expect(f.isCustom, isFalse);
      expect(f.move, 'swing');
      expect(f.note, 'slowly');
    });

    test('demoteNoteTails also sees notes on container children', () {
      // A move-name tail: a number tail would now leave imports custom too
      // (#1971), so it could not show the two modes differing.
      final f = parseFigureLinesFanOut(
        'neighbors swing petronella while partners swing',
        demoteNoteTails: true,
      ).single;
      expect(f.isCustom, isTrue);
      // Default (imports) keeps the structured container.
      expect(
        parseFigureLinesFanOut(
          'neighbors swing petronella while partners swing',
        ).single.isCustom,
        isFalse,
      );
    });
  });

  group('hand-prefixed star through the default fan-out (#1908)', () {
    // The star fix lives in the shared recognizer, so every default fan-out
    // consumer (CC import, free-text entry, call-button seeding, reparse)
    // reads the glossary's "left-hand star".
    test('the plural and singular fan-outs both read it', () {
      for (final line in ['Left-hand star 3/4', 'Right hand star once']) {
        final plural = parseFigureLinesFanOut(line, beats: 8).single;
        final singular = parseFigureLineFanOut(line, beats: 8)!;
        for (final f in [plural, singular]) {
          expect(f.move, 'star', reason: line);
          expect(f.params['hand'], line.startsWith('Left') ? 'left' : 'right');
          expect(f.note, isNull, reason: line);
        }
      }
    });

    test("Caller's Companion's hyphenated-hand retry stays out of it", () {
      // Call-button seeding and the reparse upgrade use these defaults; the
      // retry lives in mapCallersCompanionDance only.
      for (final line in ['Left-hand allemande', 'Right-hand pull by']) {
        expect(
          parseFigureLinesFanOut(line, beats: 8).single.isCustom,
          isTrue,
          reason: line,
        );
        expect(parseFigureLineFanOut(line, beats: 8)!.isCustom, isTrue);
      }
    });
  });

  group('an aside the readers read past', () {
    Figure one(String line) => parseFigureLinesFanOut(line).single;

    test('is the note of its figure', () {
      // A beta tester's Caller's Companion library, which read as a cross
      // trails that says nothing of its passes.
      final trails = one('Cross trails (PR, NL)');
      expect(trails.move, 'cross_trails');
      expect(trails.note, 'PR, NL');
      // Caller's Box wording, as typed or pasted: dance 4008, whose couples
      // turn by different amounts, and dance 3084.
      expect(
        one('Neighbor allemande left (M1+W2 1 & 1/4, W1+M2 3/4)').note,
        'M1+W2 1 & 1/4, W1+M2 3/4',
      );
      expect(
        one('In a line of four, go down the hall (M1-W2-M2-W1)').note,
        'first role1, second role2, second role1, first role2',
        reason: "the walk's own reader puts it in role words",
      );
      expect(
        parseFigureLineFanOut('Cross trails (PR, NL)')!.note,
        'PR, NL',
        reason: "Re-check's reader keeps it too",
      );
    });

    test('is kept beside one the reader takes', () {
      // Dance 18731: the hand is read, and the place was lost.
      final balance = one('Neighbor balance (RH) (on side)');
      expect(balance.params['hand'], 'right');
      expect(balance.note, 'on side');
    });

    test('is kept whole when it holds brackets, or stands in square ones', () {
      // Dances 18781, 8144 and 7962.
      expect(
        one('[Groups of three (ones+M2, threes+W2)] Star right 1').note,
        'Groups of three (ones+M2, threes+W2)',
      );
      expect(
        one(
          '[Groups of three] Circle left [(M1 or W1)+twos, (W1 or M1)+threes]',
        ).note,
        'Groups of three; (M1 or W1)+twos, (W1 or M1)+threes',
      );
      final balance = one('[Ones and threes] Partner balance (RH)');
      expect(balance.params['hand'], 'right');
      expect(balance.note, 'Ones and threes');
    });

    test('that is a range at the start does not hide another', () {
      // Dance 11917.
      final pass = one('(1-4) Pass through across (PR)');
      expect(pass.params['who'], 'partners');
      expect(pass.note, '1-4');
      // Dance 14372, which was text with the range before it.
      final ones = one('(1-4) Ones pass through across (1R)');
      expect(ones.params['who'], 'ones');
      expect(ones.params['shoulder'], 'right');
      expect(ones.note, '1-4');
    });

    test('says the roles as the rest of the line does', () {
      // Dance 6846.
      expect(
        one('[Groups of three (man and two other women)] Star right 1').note,
        'Groups of three (role1 and two other role2s)',
      );
    });

    test('does not make the corpus line with the most of them text', () {
      // Dance 204, which has five.
      final meanwhile = one(
        '[W1+M2] Balance long wave in center (R;L) || '
        '[M1+W2] Balance wave of two (L;R) [with N3]',
      );
      expect(meanwhile.isMeanwhile, isTrue);
    });

    test('goes on the clause it is written on', () {
      // Dance 18868.
      final figures = parseFigureLinesFanOut(
        'Pass through across (PR); turn alone (MR,WL)',
      );
      expect(figures.map((f) => f.move), ['pass_through', 'turn_alone']);
      expect(figures.map((f) => f.note), [null, 'MR,WL']);
      // Dance 15486's A1 typed as one line: the form line is a note of the
      // shoulder round, so there is one figure fewer than there are clauses.
      expect(
        parseFigureLinesFanOut(
          'Neighbor right shoulder round 1 & 1/4; form line of four; '
          'In a line of four, go down the hall (M1-W2-W1-M2); Turn alone',
        ).map((f) => f.note),
        [
          'form line of four',
          'first role1, second role2, first role2, second role1',
          null,
        ],
      );
    });

    test('goes on the side it is written on', () {
      // Dance 10768.
      final both = one('Men go forward || Women turn alone (R)');
      expect(both.isMeanwhile, isTrue);
      expect(both.note, isNull);
      expect(both.subFigures.map((f) => f.note), [null, 'R']);
      // As the text export writes that figure. ContraDB's reader, tried first,
      // keeps the brackets.
      final exported = one('role1s forward while role2s turn alone (R)');
      expect(exported.isMeanwhile, isTrue);
      expect(exported.note, isNull);
      expect(exported.subFigures.map((f) => f.note), [null, '(R)']);
      // Dance 18295, whose other side is not read.
      final centers = one('Centers turn alone (R) || Ends walk forward');
      expect(centers.subFigures.first.note, 'R');
      expect(centers.subFigures.last.isCustom, isTrue);
    });

    test("does not stop a line being read by its role words' meaning", () {
      // Dance 10768's line in other role words: as typed, `ravens turn alone`
      // is not read.
      final both = parseFreeTextFigureEntry(
        'larks go forward || ravens turn alone (R)',
        dialect: Dialect.larksRobins,
      ).single;
      expect(both.subFigures.last.move, 'turn_alone');
      expect(both.subFigures.last.params['who'], 'role2s');
      expect(both.subFigures.last.note, 'R');
    });

    test('is not repeated when the reader takes it', () {
      // Dance 15543.
      final pass = one('Pass through across (PR)');
      expect(pass.params['who'], 'partners');
      expect(pass.note, isNull);
    });

    test('stays in the words of a line that is not read', () {
      // Dance 17613.
      final unread = one('Grand right and left (R;L;R;L)');
      expect(unread.params['text'], 'Grand right and left (R;L;R;L)');
      expect(unread.note, isNull);
    });

    test('leaves a spelled-out amount read', () {
      final typed = parseFreeTextFigureEntry(
        'neighbors allemande left once and a half (2H)',
      ).single;
      expect(typed.params['travel'], 1.5);
      expect(typed.note, '2H');
    });

    test('leaves a line stuffed with asides as text', () {
      final line = 'Partner swing ${List.filled(9, '(X)').join(' ')}';
      expect(one(line).params['text'], line);
    });
  });
}
