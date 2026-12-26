import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2026, 7, 10);
  final larks = Dialect.larksRobins;

  Dance dance({
    String title = 'Rory O\'More',
    List<String> authorIds = const [],
    Formation formation = const Formation(FormationShape.dupleImproper),
    String phraseStructure = '',
    List<Figure> figures = const [],
    String callingNotes = '',
    String walkthrough = '',
    DanceStatus status = DanceStatus.active,
    String? difficultyLevelId,
    bool mixer = false,
    List<String> tunes = const [],
  }) => Dance(
    id: 'd1',
    title: title,
    authorIds: authorIds,
    formation: formation,
    phraseStructure: phraseStructure,
    figures: figures,
    callingNotes: callingNotes,
    walkthrough: walkthrough,
    status: status,
    difficultyLevelId: difficultyLevelId,
    mixer: mixer,
    tunes: tunes,
    createdAt: now,
    updatedAt: now,
  );

  String render(
    Dance d, {
    Dialect? dialect,
    List<String> authorNames = const [],
    String formationLabel = 'Duple improper',
    String? levelLabel,
    String statusLabel = 'Active',
    String mixerLabel = 'Mixer',
    Set<DanceShareField>? fields,
    bool compactFigures = false,
  }) => danceToPlainText(
    d,
    dialect: dialect ?? Dialect.canonical,
    authorNames: authorNames,
    formationLabel: formationLabel,
    levelLabel: levelLabel,
    statusLabel: statusLabel,
    labels: DanceExportLabels(mixer: mixerLabel),
    fields: fields ?? DanceShareField.allExceptTunes,
    compactFigures: compactFigures,
  );

  group('danceToPlainText', () {
    group("a figure that stores 0 shares its line (#2602)", () {
      Figure fig(
        String move,
        Map<String, Object?> params, {
        String? note,
        bool progression = false,
      }) => testFigure(
        move: move,
        params: params,
        note: note,
        progression: progression,
      );
      final swing = fig('swing', const {'who': 'partners', 'beats': 8});
      final cast = fig('cast', const {'direction': 'down', 'beats': 0});
      final circle = fig('circle', const {'direction': 'left', 'beats': 8});
      List<String> figureLines(List<Figure> figures) =>
          render(dance(figures: figures))
              .split('\n')
              .where((l) => l.startsWith('A') || l.startsWith('    '))
              .toList();

      test('is written on the line before it, under that count', () {
        expect(figureLines([swing, cast, circle]), [
          'A1  partner swing; cast down (8 beats)',
          'A1  circle left 3 places (8 beats)',
        ]);
      });

      test("joins in a dialect's wording and in the set-list layout", () {
        final d = dance(figures: [swing, cast, circle]);
        final larks = render(
          d,
          dialect: Dialect.larksRobins,
        ).split('\n').where((l) => l.startsWith('A')).toList();
        expect(larks.first, endsWith('; cast down (8 beats)'));
        expect(larks, hasLength(2));
        final content = DanceCardContent.build(
          d,
          dialect: Dialect.canonical,
          authorNames: const [],
          formationLabel: '',
          statusLabel: '',
        );
        final compact = danceCardFigureLines(
          d,
          content,
          renderer: FigureRenderer(shippedTaxonomies.anyForm),
          compact: true,
        );
        expect(compact, [
          'A1',
          'partner swing; cast down',
          'circle left 3 places',
        ]);
      });

      test('keeps a line of its own after a note or a progression mark', () {
        expect(
          figureLines([
            fig('swing', const {'who': 'partners', 'beats': 8}, note: 'twirl'),
            cast,
          ]),
          [
            'A1  partner swing (8 beats)',
            '    twirl',
            'A1  cast down (0 beats)',
          ],
        );
        expect(
          figureLines([
            fig('swing', const {
              'who': 'partners',
              'beats': 8,
            }, progression: true),
            cast,
          ]),
          ['A1  partner swing (8 beats) ¶', 'A1  cast down (0 beats)'],
        );
      });

      test("keeps a line of its own beside a text with a ';' of its own", () {
        final custom = fig('custom', const {
          'text': 'role2s chain; half hey',
          'beats': 8,
        });
        final lines = figureLines([custom, cast]);
        expect(lines, hasLength(2));
        expect(lines.last, 'A1  cast down (0 beats)');
      });

      test('keeps a line of its own where the joined line would not read '
          'back', () {
        for (final figures in [
          // A hey's text holds a dash and a comma; a mad robin's a comma.
          [
            fig('hey', const {
              'pass1': 'partners',
              'length': 'full',
              'beats': 16,
            }),
            cast,
          ],
          [
            swing,
            fig('mad_robin', const {'who': 'role1s', 'beats': 0}),
          ],
          // A custom figure's text says nothing of where it ends.
          [
            swing,
            fig('custom', const {'text': 'frobnicate', 'beats': 0}),
          ],
        ]) {
          expect(figureLines(figures), hasLength(2), reason: '$figures');
        }
      });

      test('a figure storing 0 does not take the next one onto its line', () {
        final lines = figureLines([
          fig('swing', const {'who': 'partners', 'beats': 8}, note: 'twirl'),
          cast,
          fig('circle', const {'direction': 'left', 'beats': 0}),
        ]);
        expect(lines.skip(2), [
          'A1  cast down (0 beats)',
          'A1  circle left 3 places (0 beats)',
        ]);
      });

      test("a free-form dance joins, but not into its only line", () {
        Dance patter(List<Figure> figures) => Dance(
          id: 'd',
          title: 'A',
          form: DanceForm.square,
          formation: const Formation(FormationShape.square),
          squareKind: SquareKind.patter,
          figures: figures,
          createdAt: now,
          updatedAt: now,
        );
        List<String> lines(Dance d) =>
            render(d).split('\n').where((l) => l.contains('beats')).toList();
        // Its only line would be a one-line cell split at its `;`.
        expect(lines(patter([swing, cast])), hasLength(2));
        // Among other lines it joins, which a cell with line breaks reads.
        expect(lines(patter([swing, cast, circle])), [
          'partner swing; cast down (8 beats)',
          'circle left 3 places (8 beats)',
        ]);
      });

      test("joins in an English dance, read as the import reads it", () {
        final d = Dance(
          id: 'd',
          title: 'A',
          form: DanceForm.ecd,
          meter: '3/4',
          figures: [
            parseEcdFigureLine('partners set', beats: 6)!,
            testFigure(move: 'ecd_turn_single', params: const {'beats': 0}),
          ],
          createdAt: now,
          updatedAt: now,
        );
        final lines = render(d).split('\n').where((l) => l.startsWith('A1'));
        expect(lines.single, contains('; '));
      });

      test(
        'joins in Leads/Follows, whose role words the import reads back',
        () {
          final lines = render(
            dance(
              figures: [
                swing,
                fig('chain', const {'who': 'role2s', 'beats': 0}),
              ],
            ),
            dialect: Dialect.leadsFollows,
          ).split('\n').where((l) => l.startsWith('A1')).toList();
          expect(lines, hasLength(1));
          expect(lines.single, contains('; '));
        },
      );

      test('keeps a line of its own after a figure that stores no count', () {
        expect(
          figureLines([
            fig('swing', const {'who': 'partners'}),
            cast,
          ]),
          ['A1  partner swing (0 beats)', 'A1  cast down (0 beats)'],
        );
      });

      test('a figure with no stored count keeps a line of its own', () {
        expect(
          figureLines([
            swing,
            fig('cast', const {'direction': 'down'}),
          ]),
          ['A1  partner swing (8 beats)', 'A1  cast down (0 beats)'],
        );
      });

      test("the joined line's note and mark are its last figure's", () {
        expect(
          figureLines([
            swing,
            fig(
              'cast',
              const {'direction': 'down', 'beats': 0},
              note: 'face up',
              progression: true,
            ),
          ]),
          ['A1  partner swing; cast down (8 beats) ¶', '    face up'],
        );
      });
    });

    test('renders the title as the first line', () {
      final text = render(dance(title: 'Rory O\'More'));
      expect(text.split('\n').first, 'Rory O\'More');
    });

    test('renders resolved author names joined, omitting blanks', () {
      final text = render(
        dance(authorIds: ['a1', 'a2']),
        authorNames: ['Carol Ormand', '  ', 'Cary Ravitz'],
      );
      expect(text, contains('Carol Ormand, Cary Ravitz'));
    });

    test('omits the author line when no names are given', () {
      final text = render(dance());
      final lines = text.split('\n');
      // Line 1 is the title; line 2 should be the type, not an author line.
      expect(lines[1], startsWith('Type:'));
    });

    test('renders formation, level, and status labels', () {
      final text = render(
        dance(
          status: DanceStatus.broken,
          difficultyLevelId: DifficultyLevel.intermediateId,
        ),
        formationLabel: 'Becket',
        levelLabel: 'Intermediate',
        statusLabel: 'Broken',
      );
      expect(text, contains('Formation: Becket'));
      expect(text, contains('Level: Intermediate'));
      expect(text, contains('Status: Broken'));
    });

    test('omits the Level line when levelLabel is null', () {
      final text = render(dance(), levelLabel: null);
      expect(text, isNot(contains('Level:')));
    });

    test('omits the Status line for an active dance', () {
      // Mirrors the detail card, which only banners a non-active status.
      final text = render(dance(status: DanceStatus.active));
      expect(text, isNot(contains('Status:')));
    });

    test('includes the Status line for a non-active dance', () {
      final text = render(
        dance(status: DanceStatus.deprecated),
        statusLabel: 'Deprecated',
      );
      expect(text, contains('Status: Deprecated'));
    });

    test('renders the non-standard phrase structure notation', () {
      final text = render(dance(phraseStructure: '6*8*2'));
      expect(text, contains('Phrase: 6*8*2'));
    });

    test('omits the Phrase line for the standard structure', () {
      final text = render(dance(phraseStructure: ''));
      expect(text, isNot(contains('Phrase:')));
    });

    test('renders figures grouped by derived section with beats', () {
      final text = render(
        dance(
          figures: [
            Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
            Figure(move: 'do_si_do', params: {'who': 'partners', 'beats': 8}),
          ],
        ),
      );
      expect(text, contains('Figures:'));
      // First figure starts at beat 0 → section A1; second at beat 16 → A2.
      expect(text, contains('A1  partner swing (16 beats)'));
      expect(text, contains('A2  partner dosido once (8 beats)'));
    });

    test('compactFigures drops beats and heads each phrase with its label', () {
      final text = danceToPlainText(
        dance(
          figures: [
            Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
            Figure(move: 'do_si_do', params: {'who': 'partners', 'beats': 8}),
            Figure(
              move: 'swing',
              params: {'who': 'neighbors', 'beats': 8},
              progression: true,
              note: 'long swing',
            ),
            Figure(move: 'do_si_do', params: {'who': 'neighbors', 'beats': 8}),
          ],
        ),
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Duple improper',
        statusLabel: 'Active',
        compactFigures: true,
      );
      final lines = text.split('\n');
      expect(lines.sublist(lines.indexOf('Figures:') + 1), [
        'A1',
        'partner swing',
        'A2',
        'partner dosido once',
        'neighbor swing ¶',
        '    long swing',
        'B1',
        'neighbor dosido once',
      ]);
    });

    // A free-form dance's figures carry no phrase label: the compact layout
    // must not write a blank heading line above the first one. Mutation:
    // drop the `isNotEmpty` check → '' heads the list.
    test('compactFigures writes no label line for a free-form dance', () {
      final text = danceToPlainText(
        dance(
          figures: [
            Figure(move: 'swing', params: {'who': 'partners', 'beats': 16}),
            Figure(move: 'do_si_do', params: {'who': 'partners', 'beats': 8}),
          ],
        ).copyWith(form: DanceForm.square, freeForm: true),
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Square',
        statusLabel: 'Active',
        compactFigures: true,
      );
      final lines = text.split('\n');
      expect(lines.sublist(lines.indexOf('Figures:') + 1), [
        'partner swing',
        'partner dosido once',
      ]);
    });

    // #594: a `meanwhile` container (#590) exports as one figure line with
    // both concurrent sides joined by "while" and the container's single
    // shared beat count — never two lines, never double-counted.
    test('renders a meanwhile container as one "A while B" line, one beat '
        'count', () {
      final container = Figure.meanwhile(
        figures: [
          Figure(move: 'allemande', params: const {'who': 'role1s'}),
          Figure(move: 'orbit', params: const {'who': 'role2s'}),
        ],
        beats: 8,
      );
      final text = render(dance(figures: [container]));
      final lines = text.split('\n');
      final figureLines = lines.where((l) => l.startsWith('A1'));
      expect(figureLines, hasLength(1));
      expect(figureLines.single, contains(' while '));
      expect(figureLines.single, endsWith('(8 beats)'));
      // Not double-counted: no second beat entry from a sub-figure leaking in.
      expect(text, isNot(contains('(16 beats)')));
    });

    test("writes a side's own count, and it reads back", () {
      // What the editor stores for a 4-beat and an 8-beat figure grouped as a
      // meanwhile, one with a note.
      final group = Figure.meanwhile(
        figures: [
          Figure(
            move: 'turn_alone',
            params: const {'who': 'role1s', 'beats': 4},
            note: 'face partner',
          ),
          Figure(move: 'swing', params: const {'who': 'neighbors', 'beats': 8}),
        ],
        beats: 8,
      );
      String line({bool compact = false}) => render(
        dance(figures: [group]),
        compactFigures: compact,
      ).split('\n').firstWhere((l) => l.contains(' while '));
      expect(
        line(),
        'A1  role1s turn alone (face partner) (4) while neighbor swing '
        '(8 beats)',
      );
      expect(
        line(compact: true),
        'role1s turn alone (face partner) while neighbor swing',
      );
      final read = parseFreeTextFigureEntry(line().substring(4)).single;
      expect(read.beats, 8);
      expect(read.subFigures.map((f) => f.beats), [4, 0]);
      expect(read.subFigures.first.note, contains('face partner'));
    });

    test("a side's count reads back after a figure whose words hold a "
        '`while`', () {
      // Two figures of dance 10725, grouped.
      final group = Figure.meanwhile(
        figures: [
          Figure(
            move: 'allemande',
            params: const {
              'who': 'partners',
              'hand': 'right',
              'travel': 1.5,
              'beats': 8,
            },
          ),
          Figure(
            move: 'box_circulate',
            params: const {'who': 'role1s', 'beats': 7},
          ),
        ],
        beats: 8,
      );
      final line = render(
        dance(figures: [group]),
      ).split('\n').firstWhere((l) => l.contains(' while '));
      expect(' while '.allMatches(line), hasLength(2));
      final read = parseFreeTextFigureEntry(line.substring(4)).single;
      expect(read.subFigures.map((f) => f.move), [
        'allemande',
        'box_circulate',
      ]);
      expect(read.subFigures.map((f) => f.beats), [0, 7]);
    });

    test("a side's count is left out where the line would not read back with "
        'it', () {
      // Two figures of dance 18835, grouped: a forward and back beside a give
      // and take reads back as one figure with a modifier.
      final group = Figure.meanwhile(
        figures: [
          Figure(
            move: 'long_lines',
            params: const {'goBack': true, 'beats': 8},
          ),
          Figure(
            move: 'give_and_take',
            params: const {'who': 'role1s', 'whom': 'partners', 'beats': 4},
          ),
        ],
        beats: 8,
      );
      final line = render(
        dance(figures: [group]),
      ).split('\n').firstWhere((l) => l.contains(' while '));
      expect(line, endsWith('(8 beats)'));
      expect('('.allMatches(line), hasLength(1));
    });

    test(
      "a side's count is left out beside a side whose own words hold a `;`",
      () {
        // Two figures of dance 15623, grouped: the count could be the last
        // clause's.
        final group = Figure.meanwhile(
          figures: [
            customFigure(
              'Push off; turn alone',
              beats: 4,
              origin: CustomOrigin.importGap,
            ),
            Figure(
              move: 'swing',
              params: const {'who': 'neighbors', 'beats': 8},
            ),
          ],
          beats: 8,
        );
        expect(
          render(dance(figures: [group])),
          contains('A1  Push off; turn alone while neighbor swing (8 beats)'),
        );
      },
    );

    test("an English dance's line has no side's count", () {
      // docs/user/imports.md's example. The English reader takes no side's
      // count, and gives this side 8 beats of its own.
      final setAndTurn = readEcdLineFigures(
        'Partners set and turn single',
        beats: 8,
      ).single;
      final group = Figure.meanwhile(
        figures: [
          setAndTurn,
          Figure(
            move: 'ecd_swing',
            params: const {
              'who': ['neighbors'],
              'beats': 16,
            },
          ),
        ],
        beats: 16,
      );
      expect(
        render(
          dance(figures: [group]).copyWith(form: DanceForm.ecd, meter: '4/4'),
        ),
        contains(
          'A1  partner set and turn single while neighbor swing (4 bars)',
        ),
      );
    });

    // Regression (#457): the export must render figures with the summary form,
    // not the terse [FigureRenderer.render], so on-screen modifiers (enders,
    // balance prefixes, long-lines direction) survive to the printed/shared
    // card. A bare down-the-hall carries a default turn-couple ender that the
    // terse form drops but the summary surfaces.
    test('surfaces figure modifiers via renderSummary (down-the-hall ender)', () {
      final text = render(
        dance(
          figures: [
            Figure(move: 'down_the_hall', params: {'beats': 8}),
          ],
        ),
      );
      expect(text, contains('down the hall and turn as a couple (8 beats)'));
      // Guard against a regression back to the terse render(), which would emit
      // only "down the hall" with no ender clause.
      expect(text, isNot(contains('down the hall (8 beats)')));
    });

    test('surfaces a balance prefix via renderSummary', () {
      final text = render(
        dance(
          figures: [
            Figure(move: 'petronella', params: {'balance': true, 'beats': 8}),
          ],
        ),
      );
      expect(text, contains('balance & petronella (8 beats)'));
    });

    test('flags a parser-assumed subject as non-authoritative (#460)', () {
      // A defaulted subject exports with the "(assumed)" marker; a stated one
      // does not, so the text export never asserts fabricated choreography.
      final assumed = render(
        dance(
          figures: [
            Figure(
              move: 'allemande',
              params: {'who': 'neighbors', 'hand': 'left', 'beats': 8},
              assumedSubject: true,
            ),
          ],
        ),
      );
      expect(assumed, contains('neighbor (assumed) allemande left'));

      final stated = render(
        dance(
          figures: [
            Figure(
              move: 'allemande',
              params: {'who': 'neighbors', 'hand': 'left', 'beats': 8},
            ),
          ],
        ),
      );
      expect(stated, isNot(contains('(assumed)')));
      expect(stated, contains('neighbor allemande left'));
    });

    test('marks a progression figure and renders per-figure notes', () {
      final text = render(
        dance(
          figures: [
            Figure(
              move: 'swing',
              params: {'who': 'neighbors', 'beats': 16},
              progression: true,
              note: 'end facing across',
            ),
          ],
        ),
      );
      expect(text, contains('¶'));
      expect(text, contains('    end facing across'));
    });

    // Regression for issue #715: a figure note is dialect-agnostic canonical
    // storage (roles as `role1s`/`role2s`), so it must be rendered through
    // the same dialect substitution as `callingNotes`/`walkthrough`, not
    // emitted raw.
    test('applies the dialect to figure note free text', () {
      final d = dance(
        figures: [
          Figure(
            move: 'allemande',
            params: {'beats': 8},
            note: 'Open role2s chain to neighbor',
          ),
        ],
      );
      final canonical = render(d, dialect: Dialect.canonical);
      final dialectal = render(d, dialect: larks);

      expect(canonical, contains('    Open role2s chain to neighbor'));
      expect(dialectal, contains('    Open robins chain to neighbor'));
      expect(dialectal, isNot(contains('role2s')));
    });

    test(
      'leaves non-role figure note prose byte-identical under any dialect',
      () {
        final d = dance(
          figures: [
            Figure(
              move: 'swing',
              params: {'beats': 16},
              note: 'smooth swing, no twirls',
            ),
          ],
        );
        final canonical = render(d, dialect: Dialect.canonical);
        final dialectal = render(d, dialect: larks);

        expect(canonical, contains('    smooth swing, no twirls'));
        expect(dialectal, contains('    smooth swing, no twirls'));
      },
    );

    test('uses singular "beat" for a one-beat figure', () {
      final text = render(
        dance(
          figures: [
            Figure(move: 'swing', params: {'beats': 1}),
          ],
        ),
      );
      expect(text, contains('(1 beat)'));
      expect(text, isNot(contains('(1 beats)')));
    });

    test('applies the dialect to figure role terms', () {
      final d = dance(
        figures: [
          Figure(move: 'swing', params: {'who': 'role1s', 'beats': 16}),
        ],
      );
      final canonical = render(d, dialect: Dialect.canonical);
      final dialectal = render(d, dialect: larks);

      // Canonical keeps the role token; the dialect substitutes it.
      expect(canonical, contains('role1s swing'));
      expect(canonical, isNot(contains('larks swing')));
      expect(dialectal, contains('larks swing'));
      expect(dialectal, isNot(contains('role1s swing')));
    });

    test('applies the dialect to calling notes free text', () {
      final d = dance(callingNotes: 'The role1s lead out.');
      expect(render(d, dialect: Dialect.canonical), contains('role1s lead'));
      expect(render(d, dialect: larks), contains('larks lead'));
    });

    test('includes a Calling notes section when notes are present', () {
      final text = render(dance(callingNotes: 'Teach the box the gnat first.'));
      expect(text, contains('Calling notes:'));
      expect(text, contains('Teach the box the gnat first.'));
    });

    test('omits the Calling notes section when notes are blank', () {
      final text = render(dance(callingNotes: '   '));
      expect(text, isNot(contains('Calling notes:')));
    });

    test('renders the header only for a figureless, note-less dance', () {
      final text = render(dance(title: 'Stub'));
      expect(text, isNot(contains('Figures:')));
      expect(text, isNot(contains('Calling notes:')));
      expect(text.split('\n').first, 'Stub');
    });

    // Privacy invariant (ROADMAP 4b.4): the shareable card is built solely from
    // the Dance plus caller-resolved *name* strings. No Choreographer record is
    // ever passed in, so private contact fields (email/location) have no path
    // into a shared export. This test locks that API shape: author content comes
    // only from the `authorNames` argument.
    test('renders authors only from the provided names (privacy)', () {
      const email = 'ted@example.com';
      const location = 'Boston, MA';
      final text = render(
        dance(authorIds: ['a1']),
        authorNames: const ['Carol Ormand'],
      );
      expect(text, contains('Carol Ormand'));
      expect(text, isNot(contains(email)));
      expect(text, isNot(contains(location)));
    });

    test('includes the Mixer line when dance.mixer is true (issue #732)', () {
      final text = render(dance(mixer: true), mixerLabel: 'Mixer');
      expect(text, contains('Mixer'));
    });

    test('omits the Mixer line when dance.mixer is false', () {
      final text = render(dance(mixer: false), mixerLabel: 'Mixer');
      // Only the formation label 'Duple improper' must appear, not the mixer line.
      expect(text, isNot(contains('Mixer')));
    });

    // Issue #1434: the picker's `fields` parameter gates each non-figures
    // block independently. Every case below constructs a dance where the
    // field WOULD render under the old (unconditional) behavior, then
    // confirms toggling it out of `fields` removes exactly that block.
    group('fields (issue #1434)', () {
      test('omitting a caller\'s default param leaves output unchanged', () {
        // Calls the real function directly (not the test `render` wrapper)
        // with no `fields` argument at all, to lock the function's own
        // default value — not just the test helper's.
        final withDefault = danceToPlainText(
          dance(authorIds: ['a1'], callingNotes: 'Teach the box.'),
          dialect: Dialect.canonical,
          authorNames: const ['Carol Ormand'],
          formationLabel: 'Duple improper',
          statusLabel: 'Active',
        );
        final withExplicitAllExceptTunes = danceToPlainText(
          dance(authorIds: ['a1'], callingNotes: 'Teach the box.'),
          dialect: Dialect.canonical,
          authorNames: const ['Carol Ormand'],
          formationLabel: 'Duple improper',
          statusLabel: 'Active',
          fields: DanceShareField.allExceptTunes,
        );
        expect(withDefault, withExplicitAllExceptTunes);
      });

      test('omits the author line when authors is not selected', () {
        final text = render(
          dance(authorIds: ['a1']),
          authorNames: const ['Carol Ormand'],
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.authors),
        );
        expect(text, isNot(contains('Carol Ormand')));
      });

      test('omits the Formation line when formation is not selected', () {
        final text = render(
          dance(),
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.formation),
        );
        expect(text, isNot(contains('Formation:')));
      });

      test('omits the Level line when level is not selected', () {
        final text = render(
          dance(),
          levelLabel: 'Intermediate',
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.level),
        );
        expect(text, isNot(contains('Level:')));
      });

      test('omits the Mixer line when mixer is not selected', () {
        final text = render(
          dance(mixer: true),
          mixerLabel: 'Mixer',
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.mixer),
        );
        expect(text, isNot(contains('Mixer')));
      });

      test('omits the Status line when status is not selected', () {
        final text = render(
          dance(status: DanceStatus.deprecated),
          statusLabel: 'Deprecated',
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.status),
        );
        expect(text, isNot(contains('Status:')));
      });

      test('omits the Phrase line when phraseStructure is not selected', () {
        final text = render(
          dance(phraseStructure: '6*8*2'),
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.phraseStructure),
        );
        expect(text, isNot(contains('Phrase:')));
      });

      test('omits Calling notes when callingNotes is not selected', () {
        final text = render(
          dance(callingNotes: 'Teach the box the gnat first.'),
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.callingNotes),
        );
        expect(text, isNot(contains('Calling notes:')));
        expect(text, isNot(contains('Teach the box')));
      });

      test('omits Walkthrough when walkthrough is not selected', () {
        final text = render(
          dance(walkthrough: 'Everyone forms a big circle.'),
          fields: {...DanceShareField.allExceptTunes}
            ..remove(DanceShareField.walkthrough),
        );
        expect(text, isNot(contains('Walkthrough:')));
        expect(text, isNot(contains('big circle')));
      });

      test('omits Tunes when tunes is not selected (the default)', () {
        final text = render(
          dance(tunes: const ['Rakes of Kildare', 'Kesh Jig']),
        );
        expect(text, isNot(contains('Tunes:')));
        expect(text, isNot(contains('Kesh Jig')));
      });

      test('renders Tunes joined by comma when tunes is selected', () {
        final text = render(
          dance(tunes: const ['Rakes of Kildare', 'Kesh Jig']),
          fields: {...DanceShareField.allExceptTunes, DanceShareField.tunes},
        );
        expect(text, contains('Tunes:'));
        expect(text, contains('Rakes of Kildare, Kesh Jig'));
      });

      test('omits blank tune entries', () {
        final text = render(
          dance(tunes: const ['Rakes of Kildare', '  ', '']),
          fields: {...DanceShareField.allExceptTunes, DanceShareField.tunes},
        );
        expect(text, contains('Rakes of Kildare'));
        expect(text, isNot(contains(', ,')));
      });

      test('omits the Tunes section entirely when the dance has no tunes', () {
        final text = render(
          dance(),
          fields: {...DanceShareField.allExceptTunes, DanceShareField.tunes},
        );
        expect(text, isNot(contains('Tunes:')));
      });
    });
  });

  group('an English dance is counted in bars (ADR-006 §5.5)', () {
    Dance ecd({String meter = '', String phrase = '4*8*2'}) =>
        dance(phraseStructure: phrase).copyWith(
          form: DanceForm.ecd,
          meter: meter,
          figures: [
            Figure(move: 'ecd_siding', params: const {'beats': 8}),
            Figure(move: 'ecd_turn_single', params: const {'beats': 3}),
            Figure(move: 'ecd_cast', params: const {'beats': 21}),
          ],
        );

    test('compactFigures drops bar counts too', () {
      final text = danceToPlainText(
        ecd(),
        dialect: Dialect.canonical,
        authorNames: const [],
        formationLabel: 'Longways',
        statusLabel: 'Active',
        compactFigures: true,
      );
      expect(text, isNot(contains('bars)')));
      expect(text, isNot(contains('beats)')));
    });

    test('a count of whole and half bars reads in bars', () {
      final text = render(ecd());
      expect(text, contains('(4 bars)'));
      expect(text, contains('(1½ bars)'));
      expect(text, isNot(contains('beats')));
    });

    test('a count that is no whole number of half bars stays in beats', () {
      // 3/4: a bar of three beats has no half bar, so 21 beats is 7 bars but
      // 8 beats is not a whole number of bars.
      final text = render(ecd(meter: '3/4', phrase: '4*24*2'));
      expect(text, contains('(7 bars)'));
      expect(text, contains('(8 beats)'));
    });

    test('a tune whose phrases differ reads each figure in the bars of its '
        'own phrase', () {
      // A:2*4*3 + B:1*8*2: figures of 18 beats (6 bars of 3), then 10 across
      // the change (3 + 3 + 2 + 2: 4 bars), then 4 beats from 28 (2 bars).
      final text = render(
        ecd(phrase: 'A:2*4*3 + B:1*8*2').copyWith(
          figures: [
            Figure(move: 'ecd_siding', params: const {'beats': 18}),
            Figure(move: 'ecd_circle', params: const {'beats': 10}),
            Figure(move: 'ecd_turn_single', params: const {'beats': 4}),
          ],
        ),
      );
      expect(text, contains('(6 bars)'));
      expect(text, contains('(4 bars)'));
      expect(text, contains('(2 bars)'));
      // No figure's count is in beats; the phrase line names each phrase's
      // beats to the bar (pre-release audit finding A2-05).
      expect(text, isNot(contains(RegExp(r'\(\d+ beats?\)'))));
      expect(text, contains('A 4 bars of 3 beats, B 8 bars of 2 beats'));
    });

    test('a Meter that states one meter does not override phrases that '
        'differ', () {
      final text = render(
        ecd(meter: '3/4', phrase: 'A:2*4*3 + B:1*8*2').copyWith(
          figures: [
            Figure(move: 'ecd_siding', params: const {'beats': 12}),
            Figure(move: 'ecd_circle', params: const {'beats': 12}),
            Figure(move: 'ecd_turn_single', params: const {'beats': 8}),
          ],
        ),
      );
      // 8 beats from 24 are 4 bars of 2, not 2⅔ bars of 3.
      expect('(4 bars)'.allMatches(text).length, 3);
    });

    test('a contra dance stays in beats', () {
      final text = render(
        dance(
          figures: [
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 8},
            ),
          ],
        ),
      );
      expect(text, contains('(8 beats)'));
      expect(text, isNot(contains('bars')));
    });
  });

  group('DanceExportLabels.count', () {
    const labels = DanceExportLabels();
    test('bars with a bar, beats without one', () {
      const two = BarTiming.fixed(2);
      expect(labels.count(8, two, 0), '4 bars');
      expect(labels.count(0, two, 0), '0 bars');
      expect(labels.count(2, two, 0), '1 bar');
      expect(labels.count(1, two, 0), '½ bar');
      expect(labels.count(3, two, 0), '1½ bars');
      expect(labels.count(8, null, 0), '8 beats');
      expect(labels.count(4, const BarTiming.fixed(3), 0), '4 beats');
    });

    test('counts from where the figure starts where the phrases differ', () {
      final mixed = BarTiming.byPhrase(
        PhraseStructure.parse('A:2*4*3 + B:1*8*2'),
      );
      expect(labels.count(12, mixed, 0), '4 bars');
      expect(labels.count(8, mixed, 24), '4 bars');
      // Bars at 18 (3), 21 (3), 24 (2), 26 (2).
      expect(labels.count(10, mixed, 18), '4 bars');
      expect(labels.count(9, mixed, 18), '3½ bars');
      expect(labels.count(1, mixed, 24), '½ bar');
      expect(labels.count(4, mixed, 0), '4 beats');
    });
  });
}
