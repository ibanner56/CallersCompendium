import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import 'package:compendium_core/testing.dart';

void main() {
  final tax = contraTaxonomy;
  final renderer = FigureRenderer(tax);
  final dialect = Dialect.larksRobins;
  const structure = PhraseStructure.standard;

  FigureDiffResult diff(List<Figure> oldFigures, List<Figure> newFigures) =>
      diffFigures(
        oldFigures: oldFigures,
        oldStructure: structure,
        newFigures: newFigures,
        newStructure: structure,
        taxonomy: tax,
        renderer: renderer,
        dialect: dialect,
      );

  group('figureCanonicalKey', () {
    test('folds taxonomy defaults so explicit == defaulted', () {
      final defaulted = Figure(move: 'allemande');
      final explicit = Figure(
        move: 'allemande',
        params: {'who': 'neighbors', 'hand': 'right', 'travel': 1.5},
      );
      expect(
        figureCanonicalKey(defaulted, tax),
        figureCanonicalKey(explicit, tax),
      );
    });

    // Mutations caught: folding a missing `who` into the `role1s` default,
    // which keyed a subjectless star promenade stored before v41 apart from
    // the same line read now (`who: unspecified`, #2789 ruling 2c); and
    // keying only a missing `who` as unspecified, which kept an editor-entered
    // `role1s` figure, displayed as the same subjectless line, apart from it.
    test('a star promenade keys its pick-up as the display shows it', () {
      Figure star(Map<String, Object?> params) => testFigure(
        move: 'star_promenade',
        params: {'travel': 0.5, ...params},
      );
      final readNow = figureCanonicalKey(star({'who': 'unspecified'}), tax);
      expect(figureCanonicalKey(star({}), tax), readNow);
      expect(figureCanonicalKey(star({'who': 'role1s'}), tax), readNow);
      expect(figureCanonicalKey(star({'who': 'role2s'}), tax), isNot(readNow));
      expect(
        figureCanonicalKey(star({'who': 'partners'}), tax),
        isNot(readNow),
      );
    });

    test('ignores beats (owner-locked #686 decision)', () {
      final short = Figure(move: 'swing', params: {'beats': 8});
      final long = Figure(move: 'swing', params: {'beats': 16});
      expect(figureCanonicalKey(short, tax), figureCanonicalKey(long, tax));
    });

    test(
      'ignores progression (a top-level Figure field, never in the key)',
      () {
        final a = Figure(move: 'swing', progression: false);
        final b = Figure(move: 'swing', progression: true);
        expect(figureCanonicalKey(a, tax), figureCanonicalKey(b, tax));
      },
    );

    test('ignores note/walkthroughOverride/customOrigin/assumedSubject', () {
      final plain = Figure(move: 'do_si_do');
      final annotated = Figure(
        move: 'do_si_do',
        note: 'scoop them up',
        walkthroughOverride: 'do-si-do your neighbor',
        customOrigin: CustomOrigin.importGap,
        assumedSubject: true,
      );
      expect(
        figureCanonicalKey(plain, tax),
        figureCanonicalKey(annotated, tax),
      );
    });

    test('distinguishes a real param difference (hand)', () {
      final left = Figure(move: 'allemande', params: {'hand': 'left'});
      final right = Figure(move: 'allemande', params: {'hand': 'right'});
      expect(
        figureCanonicalKey(left, tax),
        isNot(figureCanonicalKey(right, tax)),
      );
    });

    test('custom figures key on trimmed/whitespace-collapsed text', () {
      final a = customFigure('  Circle   left   once  around  ');
      final b = customFigure('Circle left once around');
      expect(figureCanonicalKey(a, tax), figureCanonicalKey(b, tax));
    });

    test('custom figures with real text differences key differently', () {
      final a = customFigure('Circle left once around');
      final b = customFigure('Circle right once around');
      expect(figureCanonicalKey(a, tax), isNot(figureCanonicalKey(b, tax)));
    });

    test('malformed (non-String) custom text is treated as empty, never throws '
        '(OWASP: params come from untrusted import content)', () {
      final malformed = invalidTestFigure(
        move: customMove,
        params: {'text': 42},
        reason:
            'non-String custom text must be treated as empty and never throw (OWASP: import content is untrusted)',
      );
      expect(() => figureCanonicalKey(malformed, tax), returnsNormally);
      expect(
        figureCanonicalKey(malformed, tax),
        figureCanonicalKey(customFigure(''), tax),
      );
    });

    test('meanwhile container folds all sides into one key', () {
      final a = Figure.meanwhile(
        beats: 8,
        figures: [
          Figure(move: 'allemande', params: {'hand': 'left'}),
          customFigure('shadow does a solo twirl'),
        ],
      );
      final aAgain = Figure.meanwhile(
        beats: 8,
        figures: [
          Figure(move: 'allemande', params: {'hand': 'left'}),
          customFigure('shadow does a solo twirl'),
        ],
      );
      final differentSide = Figure.meanwhile(
        beats: 8,
        figures: [
          Figure(move: 'allemande', params: {'hand': 'right'}),
          customFigure('shadow does a solo twirl'),
        ],
      );
      expect(figureCanonicalKey(a, tax), figureCanonicalKey(aAgain, tax));
      expect(
        figureCanonicalKey(a, tax),
        isNot(figureCanonicalKey(differentSide, tax)),
      );
    });

    test('meanwhile beats-only difference still folds identical (beats '
        'excluded even at the container level)', () {
      final a = Figure.meanwhile(
        beats: 8,
        figures: [
          Figure(move: 'allemande'),
          Figure(move: 'do_si_do'),
        ],
      );
      final b = Figure.meanwhile(
        beats: 16,
        figures: [
          Figure(move: 'allemande'),
          Figure(move: 'do_si_do'),
        ],
      );
      expect(figureCanonicalKey(a, tax), figureCanonicalKey(b, tax));
    });

    test('modifier child keys are collision-safe for custom text', () {
      final a = Figure.modifier(
        beats: 8,
        figures: [customFigure('a'), customFigure('b|custom:c')],
      );
      final b = Figure.modifier(
        beats: 8,
        figures: [customFigure('a|custom:b'), customFigure('c')],
      );

      expect(figureCanonicalKey(a, tax), isNot(figureCanonicalKey(b, tax)));
    });

    test('unknown move still gets a comparable key (never throws/null)', () {
      // invalid-fixture: move is deliberately outside the taxonomy — unknown move still gets a comparable key (never throws/null)
      final a = Figure(move: 'some_future_move', params: {'foo': 'bar'});
      // invalid-fixture: move is deliberately outside the taxonomy — unknown move still gets a comparable key (never throws/null)
      final b = Figure(move: 'some_future_move', params: {'foo': 'bar'});
      // invalid-fixture: move is deliberately outside the taxonomy — unknown move still gets a comparable key (never throws/null)
      final c = Figure(move: 'some_future_move', params: {'foo': 'baz'});
      expect(figureCanonicalKey(a, tax), figureCanonicalKey(b, tax));
      expect(figureCanonicalKey(a, tax), isNot(figureCanonicalKey(c, tax)));
    });
  });

  group('diffFigures', () {
    test('a balance-only change reads differently on each side (PRES-7)', () {
      final result = diff(
        [Figure(move: 'petronella')],
        [
          Figure(move: 'petronella', params: {'balance': false}),
        ],
      );
      expect(result.identical, isFalse);
      expect(result.entries.map((e) => e.displayText).toSet(), {
        'balance & petronella',
        'petronella',
      });
    });

    test('display text honours decimals and canonical discouraged terms', () {
      final figure = Figure(
        move: 'allemande',
        params: {'hand': 'left', 'travel': 0.75},
      );
      String text({required bool decimals, required bool canonical}) =>
          diffFigures(
            oldFigures: const [],
            oldStructure: structure,
            newFigures: [figure],
            newStructure: structure,
            taxonomy: tax,
            renderer: renderer,
            dialect: dialect,
            decimals: decimals,
            canonicalDiscouragedTerms: canonical,
          ).entries.single.displayText;
      expect(text(decimals: false, canonical: false), contains('¾'));
      expect(text(decimals: true, canonical: false), contains('0.75'));
      expect(
        text(decimals: true, canonical: true),
        renderer.renderSummaryWithCanonicalDiscouragedTerms(
          figure,
          dialect,
          decimals: true,
        ),
      );
    });

    test('identical canonical sequences → identical, no entries', () {
      final figures = [
        Figure(move: 'allemande', params: {'hand': 'left'}),
        Figure(move: 'swing'),
      ];
      final result = diff(figures, figures);
      expect(result.identical, isTrue);
      expect(result.entries, isEmpty);
      expect(result.truncated, isFalse);
      expect(result.omittedCount, 0);
    });

    test('dialect-only / annotation-only differences still compare '
        'identical (regression guard)', () {
      final oldFigures = [
        Figure(move: 'allemande', params: {'hand': 'left'}, note: 'gently'),
      ];
      final newFigures = [
        Figure(
          move: 'allemande',
          params: {'hand': 'left', 'beats': 16},
          walkthroughOverride: 'go left',
        ),
      ];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isTrue);
    });

    test('a single real param change produces a removed+added pair', () {
      final oldFigures = [
        Figure(move: 'allemande', params: {'hand': 'left'}),
      ];
      final newFigures = [
        Figure(move: 'allemande', params: {'hand': 'right'}),
      ];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.entries, hasLength(2));
      expect(result.entries[0].kind, FigureDiffKind.removed);
      expect(result.entries[1].kind, FigureDiffKind.added);
      expect(result.entries[0].displayText, contains('left'));
      expect(result.entries[1].displayText, contains('right'));
    });

    test('added figure at the end produces one added entry', () {
      final oldFigures = [Figure(move: 'swing')];
      final newFigures = [Figure(move: 'swing'), Figure(move: 'do_si_do')];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.entries, hasLength(1));
      expect(result.entries.single.kind, FigureDiffKind.added);
    });

    test('removed figure at the start produces one removed entry', () {
      final oldFigures = [Figure(move: 'do_si_do'), Figure(move: 'swing')];
      final newFigures = [Figure(move: 'swing')];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.entries, hasLength(1));
      expect(result.entries.single.kind, FigureDiffKind.removed);
    });

    test('reordered-but-otherwise-identical figures are NOT identical '
        '(order matters)', () {
      final a = [Figure(move: 'swing'), Figure(move: 'do_si_do')];
      final b = [Figure(move: 'do_si_do'), Figure(move: 'swing')];
      final result = diff(a, b);
      expect(result.identical, isFalse);
    });

    test('phrase labels on entries reflect deriveSections', () {
      // 16 beats per phrase (standard structure): a leading 16-beat swing
      // occupies A1. The differing figure that follows starts at beat 16 with
      // no explicit beat count (beats == 0). Beat 16 is the A1/A2 boundary;
      // a zero-beat figure at a phrase boundary is attributed to the preceding
      // phrase (A1), not the one that follows — see labelForFigure.
      final oldFigures = [
        Figure(move: 'swing', params: {'beats': 16}),
        Figure(move: 'allemande', params: {'hand': 'left'}),
      ];
      final newFigures = [
        Figure(move: 'swing', params: {'beats': 16}),
        Figure(move: 'allemande', params: {'hand': 'right'}),
      ];
      final result = diff(oldFigures, newFigures);
      expect(result.entries, hasLength(2));
      for (final entry in result.entries) {
        expect(entry.phraseLabel, 'A1');
      }
    });

    test('custom figure whitespace-only difference is identical', () {
      final oldFigures = [customFigure('Circle left once around')];
      final newFigures = [customFigure('  Circle   left once   around  ')];
      expect(diff(oldFigures, newFigures).identical, isTrue);
    });

    test('custom figure real text difference produces a diff', () {
      final oldFigures = [customFigure('Circle left once around')];
      final newFigures = [customFigure('Circle right once around')];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.entries, hasLength(2));
    });

    test('meanwhile sub-figure difference produces a diff at the container '
        'position', () {
      final oldFigures = [
        Figure.meanwhile(
          beats: 8,
          figures: [
            Figure(move: 'allemande', params: {'hand': 'left'}),
            Figure(move: 'do_si_do'),
          ],
        ),
      ];
      final newFigures = [
        Figure.meanwhile(
          beats: 8,
          figures: [
            Figure(move: 'allemande', params: {'hand': 'right'}),
            Figure(move: 'do_si_do'),
          ],
        ),
      ];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.entries, hasLength(2));
    });

    test('truncates rendered entries at kMaxFigureDiffLines', () {
      // Two entirely disjoint canonical-key spaces (different moves), so the
      // LCS finds zero overlap and every figure on both sides shows up as a
      // removed/added line — comfortably over kMaxFigureDiffLines.
      final count = kMaxFigureDiffLines + 5;
      final oldFigures = [
        for (var i = 0; i < count; i++)
          invalidTestFigure(
            move: 'allemande',
            params: {'turn': 1.0 + i},
            reason:
                'the loop sweeps turn past the taxonomy domain to exceed kMaxFigureDiffLines',
          ),
      ];
      final newFigures = [
        for (var i = 0; i < count; i++)
          invalidTestFigure(
            move: 'do_si_do',
            params: {'turn': 1.0 + i},
            reason:
                'the loop sweeps turn past the taxonomy domain to exceed kMaxFigureDiffLines',
          ),
      ];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.truncated, isTrue);
      expect(result.entries.length, kMaxFigureDiffLines);
      expect(result.omittedCount, greaterThan(0));
    });

    test('declines the full diff above kMaxFiguresForDiff, reporting a '
        'coarse omittedCount without throwing', () {
      final count = kMaxFiguresForDiff + 1;
      final oldFigures = [
        for (var i = 0; i < count; i++) Figure(move: 'swing'),
      ];
      final newFigures = [
        for (var i = 0; i < count; i++) Figure(move: 'do_si_do'),
      ];
      final result = diff(oldFigures, newFigures);
      expect(result.identical, isFalse);
      expect(result.truncated, isTrue);
      expect(result.entries, isEmpty);
      expect(result.omittedCount, oldFigures.length + newFigures.length);
    });
  });

  group('figuresCanonicallyIdentical', () {
    bool identical(List<Figure> oldFigures, List<Figure> newFigures) =>
        figuresCanonicallyIdentical(
          oldFigures: oldFigures,
          newFigures: newFigures,
          taxonomy: tax,
        );

    test('agrees with diffFigures.identical on an identical sequence', () {
      final figures = [
        Figure(move: 'allemande', params: {'hand': 'left'}),
        Figure(move: 'swing'),
      ];
      expect(identical(figures, figures), isTrue);
      expect(diff(figures, figures).identical, isTrue);
    });

    test('agrees with diffFigures.identical on a differing sequence', () {
      final oldFigures = [
        Figure(move: 'allemande', params: {'hand': 'left'}),
      ];
      final newFigures = [
        Figure(move: 'allemande', params: {'hand': 'right'}),
      ];
      expect(identical(oldFigures, newFigures), isFalse);
      expect(diff(oldFigures, newFigures).identical, isFalse);
    });

    test('ignores dialect/annotation-only differences, same as diffFigures '
        '(regression guard)', () {
      final oldFigures = [
        Figure(move: 'allemande', params: {'hand': 'left'}, note: 'gently'),
      ];
      final newFigures = [
        Figure(
          move: 'allemande',
          params: {'hand': 'left', 'beats': 16},
          walkthroughOverride: 'go left',
        ),
      ];
      expect(identical(oldFigures, newFigures), isTrue);
    });

    test('never computes the O(n·m) LCS pass — no FigureRenderer/Dialect '
        'required and no exception above kMaxFiguresForDiff', () {
      final count = kMaxFiguresForDiff + 1;
      final oldFigures = [
        for (var i = 0; i < count; i++) Figure(move: 'swing'),
      ];
      final newFigures = [
        for (var i = 0; i < count; i++) Figure(move: 'do_si_do'),
      ];
      expect(identical(oldFigures, newFigures), isFalse);
    });
  });

  group('a top-level sequence is compared as its steps', () {
    final balance = testFigure(
      move: 'balance',
      params: const {'who': 'partners', 'beats': 4},
    );
    final swing = testFigure(
      move: 'swing',
      params: const {'who': 'partners', 'beats': 12},
    );
    final circle = testFigure(
      move: 'circle',
      params: const {'direction': 'left', 'places': 3, 'beats': 8},
    );
    bool same(List<Figure> a, List<Figure> b) =>
        figuresCanonicallyIdentical(
          oldFigures: a,
          newFigures: b,
          taxonomy: tax,
        ) &&
        diff(a, b).identical;

    test('grouping figures, or naming the group, is no difference', () {
      final grouped = Figure.sequence(figures: [balance, swing], beats: 16);
      final named = Figure.sequence(
        figures: [balance, swing],
        beats: 16,
        title: 'Balance and swing',
      );
      expect(same([balance, swing, circle], [grouped, circle]), isTrue);
      expect(same([named, circle], [balance, swing, circle]), isTrue);
      expect(same([grouped], [named]), isTrue);
    });

    test('a Caller\'s Box compound imported flat matches it imported as a '
        'titled sequence', () {
      // Before container titles: the steps in rows, the block's name the
      // first step's note. After: one sequence titled with the name.
      final flat = [balance.copyWith(note: 'Neighbor flutterwheel'), swing];
      final titled = [
        Figure.sequence(
          figures: [balance, swing],
          beats: 16,
          title: 'Neighbor flutterwheel',
        ),
      ];
      expect(same(flat, titled), isTrue);
    });

    test('different steps still differ, shown as the step that changed', () {
      final result = diff(
        [
          Figure.sequence(figures: [balance, swing], beats: 16),
        ],
        [
          Figure.sequence(figures: [balance, circle], beats: 12),
        ],
      );
      expect(result.identical, isFalse);
      expect(result.entries.map((e) => (e.kind, e.phraseLabel)), [
        (FigureDiffKind.removed, 'A1'),
        (FigureDiffKind.added, 'A1'),
      ]);
      expect(
        result.entries.first.displayText,
        renderer.renderSummary(swing, dialect),
      );
    });

    test('a sequence nested in a meanwhile is not expanded: its steps are '
        'not concurrent with the other side', () {
      final nested = Figure.meanwhile(
        figures: [
          Figure.sequence(figures: [balance, swing], beats: 16),
          circle,
        ],
        beats: 16,
      );
      final threeSides = Figure.meanwhile(
        figures: [balance, swing, circle],
        beats: 16,
      );
      expect(same([nested], [threeSides]), isFalse);
    });
  });

  group('a line of two things at once kept as text matches the pair it was '
      'stored as', () {
    // Until an import kept such a line whole, neither side of which it reads, it
    // stored a meanwhile of two texts.
    Figure text(String words) => customFigure(words, beats: 8);
    Figure pair(List<String> sides) => Figure.meanwhile(
      figures: [
        for (final side in sides)
          customFigure(side, origin: CustomOrigin.importGap),
      ],
      beats: 8,
    );
    bool same(Figure a, Figure b) =>
        figuresCanonicallyIdentical(
          oldFigures: [a],
          newFigures: [b],
          taxonomy: tax,
        ) &&
        diff([a], [b]).identical;

    // Dances 12616, 6590 and 16493, in The Caller's Box's words.
    for (final (line, sides) in [
      (
        'Left-hand side turn as couples || Right-hand side turn alone',
        ['Left-hand side turn as couples', 'Right-hand side turn alone'],
      ),
      (
        'Stomp; stomp; stomp while falling back from partner',
        ['Stomp; stomp; stomp', 'falling back from partner'],
      ),
      (
        'role1 one go down center to bottom || role2 one go down outside to '
            'bottom || Others arch',
        [
          'role1 one go down center to bottom',
          'role2 one go down outside to bottom',
          'Others arch',
        ],
      ),
    ]) {
      test('"$line"', () {
        expect(same(pair(sides), text(line)), isTrue);
        expect(same(text(line), pair(sides)), isTrue);
        // Other words, or the sides the other way round, are another line.
        expect(same(pair(sides.reversed.toList()), text(line)), isFalse);
        expect(same(pair([sides.first, 'Twos meet']), text(line)), isFalse);
      });
    }

    test('but not where a side reads', () {
      final read = Figure.meanwhile(
        figures: [
          testFigure(move: 'swing', params: const {'who': 'partners'}),
          customFigure('Twos meet', origin: CustomOrigin.importGap),
        ],
        beats: 8,
      );
      expect(same(read, text('Partner swing || Twos meet')), isFalse);
      expect(same(read, text('Twos meet')), isFalse);
    });

    test('nor where a side is a figure of your own, or the pair says where it '
        'ends', () {
      // Not corpus wording but for dance 12616's words: no import gives either.
      const words = ['Left-hand side turn as couples', 'Twos meet'];
      final own = Figure.meanwhile(
        figures: [
          userFigureUseFigure(
            id: 'turn-id',
            args: const {'who': 'neighbors'},
            text: words.first,
          ),
          customFigure(words.last, origin: CustomOrigin.importGap),
        ],
        beats: 8,
      );
      final line = text(words.join(' || '));
      expect(same(own, line), isFalse);
      final ending = pair(words);
      final placed = ending.copyWith(
        params: {...ending.params, 'destination': 'allImproper'},
      );
      expect(same(ending, line), isTrue);
      expect(same(placed, line), isFalse);
    });

    test('with a key no longer than the line, however many connectives', () {
      // Not corpus wording: imported text can be anything.
      final line = List.filled(2000, 'zork').join(' while ');
      final key = figureCanonicalKey(text(line), tax);
      expect(key.length, lessThan(line.length * 2));
    });
  });

  // F27 (#3119): a hey whose only change is its second pair, or a figure's
  // note, must not read the same on both sides of the comparison.
  group('comparison lines that would read alike (#3119)', () {
    Figure hey(String? pass2, {String note = ''}) => testFigure(
      move: 'hey',
      params: {
        'pass1': 'role2s',
        'length': 'half',
        'shoulder': 'right',
        'pass2': ?pass2,
      },
      note: note,
    );

    test('a change of the second pair shows on the line', () {
      final result = diff([hey('partners')], [hey('neighbors')]);
      expect(result.identical, isFalse);
      final removed = result.entries.singleWhere(
        (e) => e.kind == FigureDiffKind.removed,
      );
      final added = result.entries.singleWhere(
        (e) => e.kind == FigureDiffKind.added,
      );
      expect(removed.displayText, isNot(added.displayText));
      expect(removed.displayText, contains('partners'));
      expect(added.displayText, contains('neighbors'));
    });

    test('an unstated second pair reads as the hey always has', () {
      final result = diff([hey(null)], [hey('neighbors')]);
      final removed = result.entries.singleWhere(
        (e) => e.kind == FigureDiffKind.removed,
      );
      expect(removed.displayText, renderer.renderSummary(hey(null), dialect));
    });

    // Pins the hey line every other screen and export shows (calling cards,
    // Perform, the plain-text card): the second pair is for comparisons only,
    // since the line reader reads that line back (#2121). Mutation caught:
    // adding the comparison clause to renderSummary.
    test('the second pair stays off the ordinary summary', () {
      const line = 'robins start a half hey - rights in center, lefts on ends';
      expect(renderer.renderSummary(hey('partners'), dialect), line);
      expect(renderer.renderSummary(hey(null), dialect), line);
      expect(
        renderer.renderComparisonSummary(hey('partners'), dialect),
        '$line - then partners pass left',
      );
    });

    test('an unspecified or wildcard pair or shoulder writes no sentinel', () {
      String compare(
        Map<String, Object?> params,
      ) => renderer.renderComparisonSummary(
        // invalid-fixture: the sentinel and wildcard values an import can carry
        Figure(move: 'hey', params: {'pass1': 'role2s', ...params}),
        dialect,
      );
      final plain = renderer.renderSummary(
        testFigure(move: 'hey', params: {'pass1': 'role2s'}),
        dialect,
      );
      expect(compare({'pass2': 'unspecified'}), plain);
      expect(compare({'pass2': '*'}), isNot(contains('then')));
      for (final shoulder in ['unspecified', '*']) {
        final text = compare({'pass2': 'partners', 'shoulder': shoulder});
        // The clause names the pair and no shoulder. (What the summary
        // before it says of such a shoulder is the summary's own business.)
        expect(text, endsWith(' - then partners'), reason: shoulder);
      }
    });

    test('a note never makes figures differ (#686/#711)', () {
      expect(
        diff(
          [hey('partners')],
          [hey('partners', note: 'watch the ends')],
        ).identical,
        isTrue,
      );
      expect(
        figuresCanonicallyIdentical(
          oldFigures: [hey('partners')],
          newFigures: [hey('partners', note: 'watch the ends')],
          taxonomy: tax,
        ),
        isTrue,
      );
    });
  });
}
