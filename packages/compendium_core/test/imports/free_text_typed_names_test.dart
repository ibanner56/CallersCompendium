import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// Free text reads what a caller types (#1826): every taxonomy display name
/// and alias as typed, plus the caller phrasings the import grammar does not
/// accept.
void main() {
  final taxonomy = contraTaxonomy;

  /// Display names that do NOT parse to a structured figure of their own move,
  /// and why. Every entry is asserted below, so the list cannot go stale.
  const exceptions = {
    // `custom` is the sentinel move for text the parser does not read, not a
    // call. The word typed alone is kept as a custom figure whose text is
    // `custom`; reading it as an empty custom would lose the word.
    'custom': 'the unparsed-text sentinel, not a call',
  };

  /// Display names whose move, at the defaults the bare name states, is
  /// stored under an alias's id ([Taxonomy.resolvedMoveId]). A forward and
  /// back states no formation, so it is in long lines, its default, and is
  /// stored as `long_lines` (taxonomy v39).
  const storedAs = {'forward_and_back': 'long_lines'};

  String describe(List<Figure> fs) => fs
      .map(
        (f) => f.isCustom
            ? 'custom(${f.params['text']})'
            : '${f.move}${f.params}${f.note == null ? '' : ' note=${f.note}'}',
      )
      .join(' | ');

  group('every display name parses as itself', () {
    for (final dialect in [null, ...Dialect.presets]) {
      final label = dialect?.name ?? 'no dialect';
      test('under $label', () {
        final failures = <String>[];
        for (final move in taxonomy.moves.values) {
          if (exceptions.containsKey(move.id)) continue;
          for (final typed in {
            move.displayName,
            move.displayName.toLowerCase(),
            move.displayName.toUpperCase(),
          }) {
            final fs = parseFreeTextFigureEntry(
              typed,
              taxonomy: taxonomy,
              dialect: dialect,
            );
            final ok =
                fs.length == 1 &&
                !fs.single.isCustom &&
                fs.single.note == null &&
                taxonomy.resolvedMoveId(fs.single) ==
                    (storedAs[move.id] ?? move.id);
            if (!ok) failures.add('"$typed" -> ${describe(fs)}');
          }
        }
        expect(failures, isEmpty);
      });
    }

    test('every exception is a real move and still fails as described', () {
      for (final id in exceptions.keys) {
        final move = taxonomy.moves[id];
        expect(move, isNotNull, reason: 'stale exception "$id"');
        final fs = parseFreeTextFigureEntry(move!.displayName);
        expect(fs.single.isCustom, isTrue);
        expect(fs.single.params['text'], move.displayName);
      }
    });

    test('every stored-as entry is a move routed to its alias', () {
      for (final MapEntry(key: id, value: aliasId) in storedAs.entries) {
        expect(taxonomy.moves[id], isNotNull, reason: 'stale entry "$id"');
        expect(taxonomy.aliases[aliasId]?.targetMove, id);
        expect(taxonomy.resolvedMoveId(testFigure(move: id)), aliasId);
      }
    });

    test('every alias display name parses to that alias or its move', () {
      for (final alias in taxonomy.aliases.values) {
        final fs = parseFreeTextFigureEntry(alias.displayName);
        expect(fs, hasLength(1), reason: alias.displayName);
        final f = fs.single;
        expect(f.isCustom, isFalse, reason: alias.displayName);
        expect(f.note, isNull, reason: alias.displayName);
        expect(
          f.move == alias.id || f.move == alias.targetMove,
          isTrue,
          reason: '"${alias.displayName}" -> ${describe(fs)}',
        );
      }
    });
  });

  group('a bare name', () {
    test('states only the beats it was given', () {
      final f = parseFreeTextFigureEntry('mad robin').single;
      expect(f.move, 'mad_robin');
      expect(f.params, isEmpty);
      final counted = parseFreeTextFigureEntry('hey (16)').single;
      expect(counted.move, 'hey');
      expect(counted.params, {'beats': 16});
    });

    test('marks a defaulted subject as assumed (#460)', () {
      expect(parseFreeTextFigureEntry('mad robin').single.assumedSubject, true);
      // `slice` has no subject to assume.
      expect(parseFreeTextFigureEntry('slice').single.assumedSubject, false);
    });

    test('accepts `&` for `and` and a hyphen for a space', () {
      expect(
        parseFreeTextFigureEntry('give and take').single.move,
        'give_and_take',
      );
      expect(
        parseFreeTextFigureEntry('arch & dive').single.move,
        'arch_and_dive',
      );
      expect(parseFreeTextFigureEntry('zig-zag').single.move, 'zig_zag');
    });

    test('a name with anything else on the line stays custom', () {
      for (final line in ['mad robin twice round', 'the gate', 'hey hey']) {
        expect(
          parseFreeTextFigureEntry(line).single.isCustom,
          isTrue,
          reason: line,
        );
      }
    });

    test('the import grammar wins when it reads the line', () {
      // The grammar reads `swing` with its subject; the name table would
      // state none, so it must not be consulted first.
      expect(parseFreeTextFigureEntry('swing').single.params, {
        'who': 'partners',
      });
      // `pull by` is the move's name and two aliases' names: the move.
      expect(parseFreeTextFigureEntry('pull by').single.move, 'pull_by');
    });

    test(
      'imports are unchanged: the fan-out still keeps a bare `hey` custom',
      () {
        expect(parseFigureLinesFanOut('hey').single.isCustom, isTrue);
        expect(parseFigureLinesFanOut('mad robin').single.isCustom, isTrue);
      },
    );

    test("the active dialect's own move name is read", () {
      final dialect = Dialect(
        name: 'Custom',
        moves: const {'mad_robin': 'dizzy robin', 'orbit': 'gate'},
      );
      expect(
        parseFreeTextFigureEntry('dizzy robin', dialect: dialect).single.move,
        'mad_robin',
      );
      expect(parseFreeTextFigureEntry('dizzy robin').single.isCustom, isTrue);
      // A wording with a `%S` side placeholder is a template, not a name.
      final templated = Dialect(
        name: 'Custom',
        moves: const {'orbit': '%S whirligig'},
      );
      expect(
        parseFreeTextFigureEntry(
          '%S whirligig',
          dialect: templated,
        ).single.isCustom,
        isTrue,
      );
      // A dialect name that is another move's taxonomy name reads as the
      // taxonomy move.
      expect(
        parseFreeTextFigureEntry('gate', dialect: dialect).single.move,
        'gate',
      );
    });
  });

  group('caller phrasings', () {
    test('the turn-amount rewrite never changes a line the grammar read', () {
      // The rewritten line does not read cleanly, so the line is read as
      // typed, and the user's words are kept. As typed, the spelled-out turn
      // amount is one the allemande would ignore, so the whole line stays a
      // custom rather than a once-around allemande with "one and a half" in
      // its note (audit F3).
      final f = parseFreeTextFigureEntry(
        'neighbors allemande right one and a half times',
      ).single;
      expect(f.isCustom, isTrue);
      expect(f.customOrigin, CustomOrigin.importGap);
      expect(
        f.params['text'],
        'neighbors allemande right one and a half times',
      );
    });

    test('hey for four, half hey, full hey', () {
      final four = parseFreeTextFigureEntry('hey for four').single;
      expect(four.move, 'hey');
      expect(four.params, {'length': 'full'});
      expect(parseFreeTextFigureEntry('half hey').single.params, {
        'length': 'half',
      });
      expect(parseFreeTextFigureEntry('Full hey').single.params, {
        'length': 'full',
      });
      expect(parseFreeTextFigureEntry('full hey for four').single.params, {
        'length': 'full',
      });
    });

    test('hey for four is a full hey unless its count is a half hey', () {
      for (final line in ['hey for four', 'Hey for 4', 'hey for 4.']) {
        final hey = parseFreeTextFigureEntry(line).single;
        expect(hey.move, 'hey', reason: line);
        expect(hey.params['length'], 'full', reason: line);
        expect(contraTaxonomy.effectiveParams(hey)['beats'], 16, reason: line);
      }
      // A count of a full hey's beats agrees with the default.
      expect(parseFreeTextFigureEntry('(16) hey for four').single.params, {
        'length': 'full',
        'beats': 16,
      });
      // A count of a half hey's beats says which hey the caller means.
      for (final line in [
        '(8) hey for four',
        '8 hey for 4',
        'hey for four (8)',
      ]) {
        expect(parseFreeTextFigureEntry(line).single.params, {
          'length': 'half',
          'beats': 8,
        }, reason: line);
      }
      // A length the line states wins over the count.
      expect(parseFreeTextFigureEntry('(8) full hey for four').single.params, {
        'length': 'full',
        'beats': 8,
      });
      // A bare `hey` keeps the taxonomy default.
      expect(
        parseFreeTextFigureEntry('hey').single.params.containsKey('length'),
        isFalse,
      );
    });

    test('turn as a couple', () {
      expect(
        parseFreeTextFigureEntry('turn as a couple').single.move,
        'turn_as_couples',
      );
    });

    test('`once and a half` is one and a half times, not once plus a note', () {
      for (final line in [
        'allemande right once and a half',
        'neighbors allemande right once and a half',
        'neighbors do si do one and a half',
        'partners two hand turn once & a half',
      ]) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.isCustom, isFalse, reason: line);
        expect(f.params['travel'], 1.5, reason: line);
        expect(f.note, isNull, reason: line);
      }
    });

    test('`once and a half` is read after a role word too', () {
      // One of the caller's dialect, and one the app knows the meaning of.
      for (final (role, dialect) in [
        (
          'jets',
          Dialect(name: 'Jets', roles: const {'role2': RoleTerm('jet')}),
        ),
        ('follows', Dialect.leadsFollows),
        ('ravens', null),
      ]) {
        List<Figure> read(String line) =>
            parseFreeTextFigureEntry('$role $line', dialect: dialect);
        final f = read('allemande left once and a half').single;
        expect(f.params['who'], 'role2s', reason: role);
        expect(f.params['travel'], 1.5, reason: role);
        expect(f.note, isNull, reason: role);
        // Words after it that the grammar can't use are a note, as without.
        final noted = read('allemande left once and a half to neighbor').single;
        expect(noted.move, 'allemande', reason: role);
        expect(noted.params['travel'], 1.0, reason: role);
        expect(noted.note, 'and a half to neighbor', reason: role);
        final smile = read('allemande left once and a half (smile)').single;
        expect(smile.params['travel'], 1.5, reason: role);
        expect(smile.note, 'smile', reason: role);
        final chain = read('chain once and a half (across)').single;
        expect(chain.move, 'chain', reason: role);
        expect(chain.note, 'once and a half (across)', reason: role);
      }
    });

    test('an amount in words is read with a remark in brackets after it', () {
      for (final (line, param, amount) in [
        ('neighbor allemande left once and a half (smile)', 'travel', 1.5),
        ('neighbor do si do once and a quarter [smile]', 'travel', 1.25),
        ('circle left once and a half (smile)', 'places', 6),
      ]) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.params[param], amount, reason: line);
        expect(f.note, 'smile', reason: line);
      }
      // One in the remark is the caller's words.
      expect(
        parseFreeTextFigureEntry(
          'neighbor swing (and once and a half more)',
        ).single.note,
        'and once and a half more',
      );
    });

    test('half after a hey or a poussette is how far it goes, in brackets or '
        'not', () {
      for (final amount in [
        'half',
        '(half)',
        'halfway',
        'half way',
        '(half way)',
        '(1/2)',
        '(½)',
      ]) {
        for (final hey in ['hey for four', 'Hey for 4', 'hey']) {
          expect(parseFreeTextFigureEntry('$hey $amount').single.params, {
            'length': 'half',
          }, reason: '$hey $amount');
        }
        expect(
          parseFreeTextFigureEntry('partner poussette $amount').single.params,
          {'who': 'partners', 'fraction': 'half'},
          reason: amount,
        );
      }
      expect(parseFreeTextFigureEntry('hey for four (full)').single.params, {
        'length': 'full',
      });
      expect(
        parseFreeTextFigureEntry('(8) hey for four (half)').single.params,
        {'length': 'half', 'beats': 8},
      );
      // Two lengths are no length.
      expect(
        parseFreeTextFigureEntry('full hey (half)').single.isCustom,
        isTrue,
      );
    });

    test('whom a right and left through is danced with is its note', () {
      List<String?> notes(String line) => [
        for (final f in parseFreeTextFigureEntry(line))
          for (final part in f.isContainer ? f.subFigures : [f])
            '${part.move}: ${part.note}',
      ];
      for (final (line, whom) in [
        ('right and left through with neighbor', 'with neighbor'),
        ('Right & left thru across with your partner (8)', 'with your partner'),
        ('R&L thru with neighbor', 'with neighbor'),
        (
          'right and left through with neighbor (smile)',
          'with neighbor; smile',
        ),
        ('right and left through with larks', 'with role1s'),
        ('right and left through, with neighbor', 'with neighbor'),
        (
          'right and left through (across) with neighbor',
          'with neighbor; across',
        ),
        ('right and left through , with neighbor', 'with neighbor'),
        (
          'right and left through [across] with neighbor',
          'with neighbor; across',
        ),
        (
          'right and left through with partner (with N2 watching)',
          'with partner; with N2 watching',
        ),
        (
          'right and left through with neighbor (with a smile)',
          'with neighbor; with a smile',
        ),
        ('right and left through with partner N2', 'with partner N2'),
        // Kept so already.
        ('right and left through with neighbor N2', 'with N2'),
        ('right and left through', null),
      ]) {
        expect(notes(line), ['right_left_through: $whom'], reason: line);
      }
      expect(
        notes(
          'right and left through; right and left through with partner; '
          'neighbor swing',
        ),
        [
          'right_left_through: null',
          'right_left_through: with partner',
          'swing: null',
        ],
      );
      expect(notes('right and left through with neighbor while ones swing'), [
        'right_left_through: with neighbor',
        'swing: null',
      ]);
      // So do the readers of the caller's own files; the Caller's Box's doesn't.
      const line = 'right and left through with neighbor';
      expect(parseFigureLineFanOut(line)!.note, 'with neighbor');
      expect(parseFigureLinesFanOut(line).single.note, 'with neighbor');
      expect(
        parseTypedFigureLine('$line; face down')?.note,
        'with neighbor; face down',
      );
    });

    test('whom it is danced with is no leftover, so a line of several figures '
        'is still split', () {
      List<String> read(String line) => [
        for (final f in parseFreeTextFigureEntry(line))
          '${f.move} ${f.params['beats']} ${f.note}',
      ];
      for (final whom in [
        'neighbor',
        'your partner',
        'N',
        'neighbor N2',
        'trail buddy',
      ]) {
        final note = whom == 'neighbor N2' ? 'with N2' : 'with $whom';
        expect(
          read('(8) right and left through with $whom (8) partner swing'),
          ['right_left_through 8 $note', 'swing 8 null'],
        );
        expect(read('(8) circle left (8) right and left through with $whom'), [
          'circle 8 null',
          'right_left_through 8 $note',
        ]);
      }
      // Words that are left over still are.
      expect(
        read('(8) circle left (8) right and left through with a wobble'),
        isNot(hasLength(2)),
      );
    });

    test('an amount in brackets is the figure\'s, not a note', () {
      void reads(String line, String move, Map<String, Object?> params) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.move, move, reason: line);
        expect(f.params, params, reason: line);
        expect(f.note, isNull, reason: line);
      }

      for (final amount in [
        '(1 1/2)',
        '[1 1/2]',
        '( 1-1/2 )',
        '(1½)',
        '(1 ½)',
        '(1.5)',
        '(1 1/2x)',
        '(once and a half)',
        '(1 & 1/2)',
      ]) {
        reads('partner do si do $amount', 'do_si_do', {
          'who': 'partners',
          'travel': 1.5,
        });
      }
      reads('ravens allemande left (3/4)', 'allemande', {
        'who': 'role2s',
        'hand': 'left',
        'travel': 0.75,
      });
      reads('neighbor allemande left (1x)', 'allemande', {
        'who': 'neighbors',
        'hand': 'left',
        'travel': 1.0,
      });
      for (final (amount, places) in [
        ('half', 2),
        ('halfway', 2),
        ('full', 4),
        ('once', 4),
        ('twice', 8),
        ('2x', 8),
      ]) {
        reads('circle left ($amount)', 'circle', {
          'direction': 'left',
          'places': places,
        });
      }
      reads('circle left (¾)', 'circle', {'direction': 'left', 'places': 3});
      // An amount that the figure keeps in two values.
      reads('poussette (1 1/2)', 'poussette', {
        'fraction': 'other',
        'amount': 1.5,
      });
      // The count at either end is still the count.
      for (final line in ['circle left (3/4) (8)', '8 circle left (3/4)']) {
        reads(line, 'circle', {'direction': 'left', 'places': 3, 'beats': 8});
      }
    });

    test('an amount in brackets stays with the figure it follows', () {
      final both = parseFreeTextFigureEntry(
        'partner swing; ladies allemande right (1 1/2)',
      );
      expect(both.first.params, {'who': 'partners'});
      expect(both.last.params['travel'], 1.5);
      // It was lost without a trace on a side of a meanwhile.
      final sides = parseFreeTextFigureEntry(
        'circle left (1/2) || ladies chain',
      ).single.subFigures;
      expect(sides.first.params, {'direction': 'left', 'places': 2});
      expect(sides.last.move, 'chain');
      // Though the other side isn't read.
      final hey = parseFreeTextFigureEntry(
        'hey || circle left, [1 1/2]',
      ).single.subFigures;
      expect(hey.map((f) => f.move), ['custom', 'circle']);
      expect(hey.last.params['places'], 6);
      // Each on its own: a swing takes no amount, so that one is its note.
      final one = parseFreeTextFigureEntry(
        'partner swing (1/2); neighbor allemande left (1 1/2)',
      );
      expect(one.first.note, '1/2');
      expect((one.last.params['travel'], one.last.note), (1.5, null));
    });

    test('an amount in brackets never changes anything else', () {
      void keeps(String line, Map<String, Object?> params, String? note) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.params, params, reason: line);
        expect(f.note, note, reason: line);
      }

      const once = {'who': 'neighbors', 'hand': 'left', 'travel': 1.0};
      // The line states another amount already.
      keeps('neighbor allemande left once (1 1/2)', once, '1 1/2');
      keeps('neighbor allemande left 1 (1/2)', once, '1/2');
      // The figure takes none.
      keeps('partner swing (1/2)', {'who': 'partners'}, '1/2');
      // A whole number is a count.
      keeps('partner do si do (2)', {'who': 'partners', 'beats': 2}, null);
      // Other words in brackets are a note as before.
      keeps('partner do si do (1 1/2) (smile)', {
        'who': 'partners',
        'travel': 1.5,
      }, 'smile');
      keeps('ladies do si do (1 1/2) (smile)', {
        'who': 'role2s',
        'travel': 1.5,
      }, 'smile');
      keeps('circle left (8) (5/4)', {'direction': 'left', 'places': 5}, '8');
      // Without its brackets, the 2 would be a count, and the turn a quarter.
      keeps('(2 1/4) partner do si do', {'who': 'partners'}, '2 1/4');
      // Nor is it six places, which a circle once and a half is.
      const places = 'circle left (1 1/2) places';
      expect(parseFreeTextFigureEntry(places).single.params['text'], places);
      final sides = parseFreeTextFigureEntry(
        '(2 1/4) partner do si do || ladies chain',
      ).single;
      expect(sides.params['beats'], 0);
      expect(sides.subFigures.first.params, {'who': 'partners'});
      expect(sides.subFigures.first.note, '2 1/4');
    });

    test('neither of two amounts in brackets is a figure\'s', () {
      for (final (line, params, note) in [
        (
          'ladies allemande left (full) (1 1/2)',
          {'who': 'role2s', 'hand': 'left'},
          'full',
        ),
        ('circle left (3 places) (once)', {'direction': 'left'}, null),
      ]) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.params, params, reason: line);
        expect(f.note, note ?? isNotNull, reason: line);
      }
      const both = 'circle left (half) (twice)';
      expect(parseFreeTextFigureEntry(both).single.params['text'], both);
      // One for each of two figures is.
      final two = parseFreeTextFigureEntry(
        'partner swing (1/2); circle left (twice)',
      );
      expect(two.first.note, '1/2');
      expect(two.last.params['places'], 8);
    });

    test('an amount in brackets leaves the other side its dancers', () {
      (Object?, Object?) read(String side) {
        final sides = parseFreeTextFigureEntry(
          'balance while $side (1 1/2)',
        ).single.subFigures;
        expect(sides.first.move, 'balance');
        return (sides.first.params['who'], sides.last.params['travel']);
      }

      expect(read('ones do si do'), ('neighbors', 1.5));
      // With no brackets this balance is everyone's, so the amount isn't used.
      expect(read('first corners gypsy'), ('neighbors', null));
    });

    test('the 1 of an amount that starts a line is not its count', () {
      void reads(String line, Map<String, Object?> params) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.params, params, reason: line);
        expect(f.note, isNull, reason: line);
      }

      const turn = {'who': 'neighbors', 'hand': 'left', 'travel': 1.5};
      reads('1 1/2 allemande left neighbor', turn);
      reads('1 ½ allemande left neighbor', turn);
      reads('1 and a half allemande left neighbor', turn);
      reads('1 & 1/2 allemande left neighbor', turn);
      reads('1 and three quarters allemande left neighbor', {
        ...turn,
        'travel': 1.75,
      });
      const hyphen = '1 and three-quarters allemande left neighbor';
      expect(parseFreeTextFigureEntry(hyphen).single.params, {'text': hyphen});
      reads('(1 1/2) neighbor allemande left', turn);
      reads('(1 and a half) neighbor allemande left', turn);
      reads('8 1 1/2 neighbor allemande left', {...turn, 'beats': 8});
      // Any other number before a fraction is one still.
      reads('8 3/4 circle left', {
        'direction': 'left',
        'places': 3,
        'beats': 8,
      });
    });

    test('an English line reads an amount in brackets the same way', () {
      final f = parseFreeTextFigureEntry(
        'partners two hand turn (1 1/2)',
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        danceForm: DanceForm.ecd,
      ).single;
      expect(f.move, 'ecd_two_hand_turn');
      expect((f.params['travel'], f.note), (1.5, null));
      // The English reader keeps the `x` in the note it makes.
      final arming = parseFreeTextFigureEntry(
        'arm right (1 1/2x)',
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        danceForm: DanceForm.ecd,
      ).single;
      expect((arming.params['travel'], arming.note), (1.5, null));
    });

    test('an English circle keeps an amount over its hands as a note', () {
      // The grammar reads `circle left 4 1/2` as four hands, half way.
      for (final amount in ['4 1/2', '4.5']) {
        final f = parseFreeTextFigureEntry(
          'circle left ($amount)',
          danceForm: DanceForm.ecd,
          taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        ).single;
        expect(f.params, {'direction': 'left'}, reason: amount);
        expect(f.note, amount);
      }
    });

    test(
      'a square line keeps the sides it reads beside one with an amount',
      () {
        final sides = parseFreeTextFigureEntry(
          'gents star left (3/4) while ladies orbit',
          danceForm: DanceForm.square,
          taxonomy: shippedTaxonomies.forForm(DanceForm.square),
        ).single.subFigures;
        expect(sides.map((f) => f.move), ['custom', 'orbit']);
      },
    );

    test('a spoken amount and a role word leave a square line its sides', () {
      final sides = parseFreeTextFigureEntry(
        'ravens two hand turn once and a half while larks square through',
        danceForm: DanceForm.square,
        taxonomy: shippedTaxonomies.forForm(DanceForm.square),
      ).single.subFigures;
      expect(sides.map((f) => f.isCustom), [false, false]);
      expect(sides.first.params['travel'], 1.5);
    });

    test('a side that is not read keeps a spoken amount as typed', () {
      final sides = parseFreeTextFigureEntry(
        'ravens swing || larks swing once and a half',
      ).single.subFigures;
      expect(sides.last.isCustom, isTrue);
      expect(sides.last.params['text'], contains('once and a half'));
    });

    test('a long line keeps its amounts in brackets', () {
      const line = 'partner do si do (1 1/2)';
      Figure read(int spaces) => parseFreeTextFigureEntry(
        '$line; partner swing (${'x' * spaces})',
      ).first;
      expect(read(100).params['travel'], 1.5);
      expect(read(110).params['travel'], isNull);
      expect(read(110).note, '1 1/2');
    });

    test('six amounts in brackets are read off one line', () {
      final read = parseFreeTextFigureEntry(
        List.filled(7, 'ones do si do (1/2)').join('; '),
      );
      expect(read.map((f) => f.params['travel']), [
        for (var i = 0; i < 6; i++) 0.5,
        null,
      ]);
      expect(read.last.note, '1/2');
    });

    test('a line the rewrite does not rescue keeps its typed text', () {
      final f = parseFreeTextFigureEntry('frobnicate once and a half').single;
      expect(f.isCustom, isTrue);
      expect(f.params['text'], 'frobnicate once and a half');
    });

    test(
      'a discouraged role term reads by its meaning (`ravens` → role2s)',
      () {
        for (final dialect in [null, ...Dialect.presets]) {
          final f = parseFreeTextFigureEntry(
            'ravens chain',
            dialect: dialect,
          ).single;
          expect(f.isCustom, isFalse, reason: dialect?.name);
          expect(f.params['who'], 'role2s', reason: dialect?.name);
        }
      },
    );

    test('a dialect that claims the term keeps its own meaning', () {
      final ravensLarks = Dialect(
        name: 'Custom',
        roles: const {'role1': RoleTerm('raven'), 'role2': RoleTerm('lark')},
      );
      final f = parseFreeTextFigureEntry(
        'ravens chain',
        dialect: ravensLarks,
      ).single;
      expect(f.params['who'], 'role1s');
    });
  });

  group('a count with a `beats` unit', () {
    test('is the figure\'s beats, not a note', () {
      for (final line in [
        'neighbor swing (16 beats)',
        'neighbor swing [16 beats]',
        'neighbor swing 16 beats',
        '(16 beats) neighbor swing',
        '16 beats neighbor swing',
        'neighbor swing (16 Beats)',
      ]) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.isCustom, isFalse, reason: line);
        expect(f.move, 'swing', reason: line);
        expect(f.params['beats'], 16, reason: line);
        expect(f.note, isNull, reason: line);
      }
      final one = parseFreeTextFigureEntry('circle left [8 beat]').single;
      expect(one.params['beats'], 8);
    });

    test(
      'a trailing unit count that is not the beats keeps the line custom',
      () {
        final f = parseFreeTextFigureEntry('circle left 8 beats (16)').single;
        expect(f.isCustom, isTrue);
        expect(f.params['text'], 'circle left 8 beats (16)');
      },
    );

    test('the re-parse upgrade reads a bracketed count as the imports do: '
        'two that disagree stay text, and one with no brackets is a note', () {
      Figure saved(String text, int beats) =>
          customFigure(text, beats: beats, origin: CustomOrigin.importGap);
      final outcome = reparseImportGapFigures([
        saved('neighbors swing (8 beats)', 16),
        saved('neighbors swing 8 beats', 0),
        // A beta tester's Caller's Companion line.
        saved('Circle Left (8 beats)', 0),
        saved('Circle Left (8 beats)', 8),
      ]);
      final [mismatched, unitless, circle, twice] = outcome.figures;
      expect(mismatched.params['text'], 'neighbors swing (8 beats)');
      expect(mismatched.params['beats'], 16);
      expect(circle.move, 'circle');
      expect(circle.params['beats'], 8);
      expect(circle.note, isNull);
      expect(twice, circle);
      expect(unitless.move, 'swing');
      expect(unitless.note, '8 beats');
      // A figure borrowed from an English dance.
      final siding = reparseImportGapFigures([
        saved('Siding (8)', 0),
      ], taxonomy: contraTaxonomy).figures.single;
      expect(siding.move, 'ecd_siding');
      expect(siding.params['beats'], 8);
      expect(siding.note, isNull);
    });

    test('a line free text kept custom for a stray unit count stays custom '
        'on re-parse', () {
      for (final line in [
        'circle left 8 beats (16)',
        // The honoured count has a unit too, which re-parse does not peel.
        'circle left 8 beats (16 beats)',
        '(8 beats) circle left 16 beats',
        '16 beats circle left (8 beats)',
      ]) {
        final typed = parseFreeTextFigureEntry(line).single;
        expect(typed.isCustom, isTrue, reason: line);
        final outcome = reparseImportGapFigures([typed]);
        expect(outcome.upgradedCount, 0, reason: line);
        expect(outcome.figures.single.params['text'], line, reason: line);
      }
    });

    test('a count stated twice is read once', () {
      for (final line in [
        '(8) neighbor swing (8)',
        'neighbor swing (8) (8 beats)',
        '8 neighbor swing (8)',
      ]) {
        final f = parseFreeTextFigureEntry(line).single;
        expect(f.move, 'swing', reason: line);
        expect(f.params['beats'], 8, reason: line);
        expect(f.note, isNull, reason: line);
      }
    });

    test("a count on a side of a meanwhile is that side's", () {
      // A count after each side, and the group's after them.
      final both = parseFreeTextFigureEntry(
        'larks allemande left (4 beats) while robins turn alone (2 beats) '
        '(8 beats)',
      ).single;
      expect(both.isMeanwhile, isTrue);
      expect(both.params['beats'], 8);
      expect(both.subFigures.map((f) => f.params['beats']), [4, 2]);
      expect(both.subFigures.map((f) => f.note), [null, null]);
      // The group's count in front, as an import's line has it.
      final front = parseFreeTextFigureEntry(
        '(8) Men zork || Women turn single right (4)',
        taxonomy: contraTaxonomy,
        danceForm: DanceForm.contra,
      ).single;
      expect(front.params['beats'], 8);
      expect(front.subFigures.last.move, 'ecd_turn_single');
      expect(front.subFigures.last.params['beats'], 4);
    });

    test("a side's count is read beside a side whose note holds a `;`", () {
      // Two figures of dance 10155, grouped, as the text export writes them.
      final read = parseFreeTextFigureEntry(
        'neighbor California twirl (4) while balance & petronella (face next; '
        'with shadow S1) (8 beats)',
      ).single;
      expect(read.beats, 8);
      expect(read.subFigures.map((f) => f.move), [
        'california_twirl',
        'petronella',
      ]);
      expect(read.subFigures.map((f) => f.beats), [4, 0]);
      expect(read.subFigures.last.note, contains('face next; with shadow S1'));
    });

    test('a second count keeps the whole line custom', () {
      final f = parseFreeTextFigureEntry(
        '(8 beats) neighbor swing (16)',
      ).single;
      expect(f.isCustom, isTrue);
      expect(f.params['text'], '(8 beats) neighbor swing (16)');
    });

    test('`bars` is not converted: it stays a note', () {
      // Beats per bar is the dance's phrase structure, which a typed line
      // does not see.
      final f = parseFreeTextFigureEntry('circle left 4 bars').single;
      expect(f.move, 'circle');
      expect(f.note, '4 bars');
      expect(f.params.containsKey('beats'), isFalse);
    });
  });

  group('a square dance never reads typed text into contra calls '
      '(Hudson, 24 November 2026); a square call\'s name reads as that call '
      '(ADR-010 §9) until squares have a parser (ADR-007 §9)', () {
    final square = shippedTaxonomies.forForm(DanceForm.square);
    for (final line in ['hey.', 'hey', 'separate', 'backtrack', 'hand turn']) {
      test(line, () {
        final read = parseFreeTextFigureEntry(line, taxonomy: square);
        expect(read, hasLength(1));
        expect(read.single.move, startsWith('sq_'), reason: '$read');
        expect(figureFitsForm(read.single, DanceForm.square), isTrue);
      });
    }
    test('"hey" is a contra call in a contra dance and a square call in a '
        'square', () {
      expect(
        parseFreeTextFigureEntry('hey', taxonomy: contraTaxonomy).single.move,
        'hey',
      );
      expect(
        parseFreeTextFigureEntry('hey', taxonomy: square).single.move,
        'sq_hey',
      );
    });
    test("a contra call's name that is no square call's stays custom", () {
      expect(
        parseFreeTextFigureEntry('mad robin', taxonomy: square).single.isCustom,
        isTrue,
      );
    });
  });
}
