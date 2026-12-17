import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:test/test.dart';

import '../storage/test_database.dart';

/// Builds a dance whose figures land in known phrase sections under the
/// standard 4x16 structure (A1@0, A2@16, B1@32, B2@48).
Dance _dance({
  required String id,
  required String title,
  List<String> authorIds = const [],
  List<String> tagIds = const [],
  List<String> tunes = const [],
  String callingNotes = '',
  List<CustomFieldValue> customFields = const [],
  List<Figure>? figures,
  DanceForm form = DanceForm.contra,
  FormationShape formation = FormationShape.dupleImproper,
  Progression progression = Progression.single,
  DanceStatus status = DanceStatus.active,
  String? difficultyLevelId,
  bool mixedLevel = false,
  int? rating,
  PartialDate? composedOn,
  DateTime? createdAt,
  DateTime? updatedAt,
  DateTime? deletedAt,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return Dance(
    id: id,
    title: title,
    authorIds: authorIds,
    tagIds: tagIds,
    tunes: tunes,
    callingNotes: callingNotes,
    customFields: customFields,
    form: form,
    formation: Formation(formation),
    progression: progression,
    status: status,
    difficultyLevelId: difficultyLevelId,
    mixedLevel: mixedLevel,
    rating: rating,
    composedOn: composedOn,
    figures:
        figures ??
        [
          Figure(move: 'petronella', params: const {'beats': 16}), // A1
          Figure(move: 'swing', params: const {'who': 'partners', 'beats': 16}),
          Figure(move: 'balance', params: const {'beats': 16}), // B1
          Figure(move: 'long_lines', params: const {'beats': 16}), // B2
        ],
    createdAt: createdAt ?? now,
    updatedAt: updatedAt ?? now,
    deletedAt: deletedAt,
  );
}

String _pad6(int n) => n.toString().padLeft(6, '0');

void main() {
  late CompendiumDatabase db;
  late DanceRepository dances;
  late ChoreographerRepository choreographers;
  late TagRepository tags;
  late CustomFieldDefRepository customFieldDefs;
  late ProgramRepository programs;

  setUp(() {
    db = openTestDatabase();
    dances = DanceRepository(db, contraTaxonomy);
    choreographers = ChoreographerRepository(db);
    tags = TagRepository(db);
    customFieldDefs = CustomFieldDefRepository(db);
    programs = ProgramRepository(db);
  });

  tearDown(() => db.close());

  group('metadata leaves', () {
    test('Form', () async {
      await dances.create(
        _dance(id: 'c', title: 'Contra', form: DanceForm.contra),
      );
      await dances.create(_dance(id: 'e', title: 'ECD', form: DanceForm.ecd));
      expect(await dances.search(const FormFilter(DanceForm.ecd)), ['e']);
    });

    test('Formation, Progression, Status', () async {
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
          formation: FormationShape.becketCw,
          progression: Progression.double,
          status: DanceStatus.broken,
        ),
      );
      await dances.create(_dance(id: 'b', title: 'B'));
      expect(
        await dances.search(const FormationFilter(FormationShape.becketCw)),
        ['a'],
      );
      expect(await dances.search(const ProgressionFilter(Progression.double)), [
        'a',
      ]);
      expect(await dances.search(const StatusFilter(DanceStatus.broken)), [
        'a',
      ]);
    });

    test('Author', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'c1', name: 'Alice'));
      await dances.create(_dance(id: 'a', title: 'A', authorIds: ['c1']));
      await dances.create(_dance(id: 'b', title: 'B'));
      expect(await dances.search(const AuthorFilter('c1')), ['a']);
    });

    test('Tag', () async {
      // ignore: unused_result
      await tags.upsert(Tag(id: 't1', name: 'chestnut'));
      await dances.create(_dance(id: 'a', title: 'A', tagIds: ['t1']));
      await dances.create(_dance(id: 'b', title: 'B'));
      expect(await dances.search(const TagFilter('t1')), ['a']);
    });

    group('Tunes', () {
      Future<void> storeRawTunes(String id, String raw) => db.customStatement(
        'UPDATE dances SET tunes_json = ? WHERE id = ?',
        [raw, id],
      );

      test('is a case-insensitive substring match over every entry', () async {
        await dances.create(
          _dance(id: 'a', title: 'A', tunes: ['Dmaj / Bmin']),
        );
        await dances.create(_dance(id: 'b', title: 'B', tunes: ['Gmaj']));
        await dances.create(_dance(id: 'c', title: 'C'));
        expect(await dances.search(const TunesFilter('dmaj')), ['a']);
        expect(await dances.search(const TunesFilter('BMIN')), ['a']);
        expect(await dances.search(const TunesFilter('maj')), ['a', 'b']);
        expect(await dances.search(const TunesFilter('nothing')), isEmpty);
      });

      test(
        'AND of leaves needs every value, spread over any entries',
        () async {
          await dances.create(
            _dance(id: 'both', title: 'Both', tunes: ['Dmaj', '6/8']),
          );
          // One entry satisfying both values.
          await dances.create(
            _dance(id: 'one', title: 'One', tunes: ['Dmaj 6/8']),
          );
          await dances.create(_dance(id: 'dOnly', title: 'D', tunes: ['Dmaj']));
          await dances.create(_dance(id: 'sOnly', title: 'S', tunes: ['6/8']));
          expect(
            await dances.search(
              const AndFilter([TunesFilter('Dmaj'), TunesFilter('6/8')]),
            ),
            ['both', 'one'],
          );
          // The same two values OR-ed would match all four: the AND is real.
          expect(
            await dances.search(
              const OrFilter([TunesFilter('Dmaj'), TunesFilter('6/8')]),
            ),
            hasLength(4),
          );
        },
      );

      test('LIKE metacharacters match literally', () async {
        await dances.create(_dance(id: 'a', title: 'A', tunes: ['100% jig']));
        await dances.create(_dance(id: 'b', title: 'B', tunes: ['a_b']));
        await dances.create(_dance(id: 'c', title: 'C', tunes: ['axb']));
        expect(await dances.search(const TunesFilter('%')), ['a']);
        expect(await dances.search(const TunesFilter('a_b')), ['b']);
      });

      test('a soft-deleted dance never matches', () async {
        await dances.create(
          _dance(
            id: 'a',
            title: 'A',
            tunes: ['Dmaj'],
            deletedAt: DateTime.utc(2026, 2, 1),
          ),
        );
        expect(await dances.search(const TunesFilter('Dmaj')), isEmpty);
      });

      // Every shape `_tunesSourceFor` refuses (`unreadable_tunes_test.dart`),
      // plus valid JSON that only *looks* searchable: a JSON string, an object
      // holding the query as a value, and a list mixing in a non-string.
      const unreadable = <String, String>{
        'not JSON at all': '[{"a":',
        'root is an object holding the value': '{"a":"Dmaj"}',
        'root is a bare string': '"Dmaj"',
        'elements are numbers': '[1,2,3]',
        'a null element': '[null]',
        'a list mixing a string with a number': '["Dmaj",1]',
        'JSON5 the strict parser refuses': "['Dmaj']",
      };

      unreadable.forEach((label, raw) {
        test('$label: matches nothing and does not fail the query', () async {
          await dances.create(_dance(id: 'bad', title: 'Bad'));
          await dances.create(
            _dance(id: 'good', title: 'Good', tunes: ['Dmaj']),
          );
          await storeRawTunes('bad', raw);
          // The healthy dance is still found: one unreadable row must not
          // take the query down (`json_each` raises on malformed text).
          expect(await dances.search(const TunesFilter('Dmaj')), ['good']);
          expect(
            await dances.search(
              const AndFilter([TunesFilter('Dmaj'), TunesFilter('D')]),
            ),
            ['good'],
          );
          // Under NOT the leaf is a plain 0, so this must only not raise.
          await dances.search(const NotFilter(TunesFilter('Dmaj')));
        });

        test('$label: agrees with how Dart classifies the same text', () async {
          await dances.create(_dance(id: 'bad', title: 'Bad'));
          await storeRawTunes('bad', raw);
          final loaded = await dances.getById('bad');
          expect(loaded!.tunesSource, isA<UnreadableTunes>());
        });
      });

      test('a readable list containing the query is the only thing that '
          'matches: readable and empty lists are not swept in', () async {
        await dances.create(_dance(id: 'empty', title: 'Empty'));
        await dances.create(_dance(id: 'ok', title: 'Ok', tunes: ['Dmaj']));
        expect(await dances.search(const TunesFilter('Dmaj')), ['ok']);
      });
    });

    group('Untagged', () {
      final t0 = DateTime.utc(2026, 2, 1);
      final t1 = DateTime.utc(2026, 2, 1, 0, 0, 1);

      /// `a` has a live tag, `b` has none, `c`'s only tag is soft-deleted (its
      /// join row survives), `d` has one live and one soft-deleted tag.
      Future<void> seed() async {
        // ignore: unused_result
        await tags.upsert(Tag(id: 't1', name: 'chestnut'));
        // ignore: unused_result
        await tags.upsert(Tag(id: 't2', name: 'retired'));
        await dances.create(_dance(id: 'a', title: 'A', tagIds: ['t1']));
        await dances.create(_dance(id: 'b', title: 'B'));
        await dances.create(_dance(id: 'c', title: 'C', tagIds: ['t2']));
        await dances.create(_dance(id: 'd', title: 'D', tagIds: ['t1', 't2']));
        await tags.delete('t2', at: t0);
      }

      test('lists dances with no live tag, incl. a deleted-only tag', () async {
        await seed();
        expect(await dances.search(const UntaggedFilter()), ['b', 'c']);
      });

      test('a restored tag takes its dance out of Untagged again', () async {
        await seed();
        await tags.restore('t2', at: t1);
        expect(await dances.search(const UntaggedFilter()), ['b']);
      });

      test('OR with a tag is the union', () async {
        await seed();
        expect(
          await dances.search(
            const OrFilter([UntaggedFilter(), TagFilter('t1')]),
          ),
          ['a', 'b', 'c', 'd'],
        );
        // Untagged + a tag nobody has live: only the untagged dances remain.
        expect(
          await dances.search(
            const OrFilter([UntaggedFilter(), TagFilter('t2')]),
          ),
          ['b', 'c'],
        );
      });

      test('AND with another facet narrows the untagged set', () async {
        await seed();
        await dances.create(_dance(id: 'x', title: 'X', form: DanceForm.ecd));
        expect(
          await dances.search(
            const AndFilter([FormFilter(DanceForm.ecd), UntaggedFilter()]),
          ),
          ['x'],
        );
        expect(
          await dances.search(
            const AndFilter([FormFilter(DanceForm.contra), UntaggedFilter()]),
          ),
          ['b', 'c'],
        );
      });

      test('a soft-deleted dance never appears', () async {
        await seed();
        await dances.softDelete('b', at: t0);
        expect(await dances.search(const UntaggedFilter()), ['c']);
      });
    });

    test('Level: eq matches exactly, ordered ops respect the scale', () async {
      await dances.create(
        _dance(
          id: 'beg',
          title: 'Beg',
          difficultyLevelId: DifficultyLevel.beginnerId,
        ),
      );
      await dances.create(
        _dance(
          id: 'int',
          title: 'Int',
          difficultyLevelId: DifficultyLevel.intermediateId,
        ),
      );
      await dances.create(
        _dance(
          id: 'adv',
          title: 'Adv',
          difficultyLevelId: DifficultyLevel.advancedId,
        ),
      );
      // Unspecified level: never matches any Level leaf.
      await dances.create(_dance(id: 'non', title: 'None'));

      expect(
        await dances.search(const LevelFilter(DifficultyLevel.intermediateId)),
        ['int'],
      );
      expect(
        await dances.search(
          const LevelFilter(DifficultyLevel.intermediateId, LevelOp.lte),
        ),
        ['beg', 'int'],
      );
      expect(
        await dances.search(
          const LevelFilter(DifficultyLevel.intermediateId, LevelOp.gte),
        ),
        ['adv', 'int'],
      );
    });

    test('MixedLevel matches only the flagged rows', () async {
      await dances.create(_dance(id: 'm', title: 'Mixed', mixedLevel: true));
      await dances.create(_dance(id: 'p', title: 'Plain'));
      expect(await dances.search(const MixedLevelFilter(true)), ['m']);
      expect(await dances.search(const MixedLevelFilter(false)), ['p']);
    });

    test(
      'Rating: >= N matches the floor and above, excludes lower / unrated',
      () async {
        await dances.create(_dance(id: 'r3', title: 'R3', rating: 3));
        await dances.create(_dance(id: 'r4', title: 'R4', rating: 4));
        await dances.create(_dance(id: 'r5', title: 'R5', rating: 5));
        // Unrated (NULL rating) never matches a `>= N` floor.
        await dances.create(_dance(id: 'non', title: 'None'));

        expect(await dances.search(const RatingFilter(4)), ['r4', 'r5']);
        expect(await dances.search(const RatingFilter(1)), ['r3', 'r4', 'r5']);
        expect(await dances.search(const RatingFilter(5)), ['r5']);
      },
    );

    test('FullText', () async {
      await dances.create(_dance(id: 'a', title: 'Petronella Special'));
      await dances.create(
        _dance(
          id: 'b',
          title: 'Unrelated',
          figures: [
            Figure(move: 'do_si_do', params: const {'beats': 8}),
          ],
        ),
      );
      expect(await dances.search(const FullTextFilter('Petronella')), ['a']);
    });

    test(
      'scopes title and figure matching without the role collision',
      () async {
        await dances.create(
          _dance(
            id: 'hey-man',
            title: 'Hey Man {alternating version}',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'figure-only',
            title: 'Plain',
            figures: [
              Figure(move: 'swing', params: const {'beats': 16}),
            ],
          ),
        );

        expect(
          await dances.search(
            const FullTextFilter('man', scope: FullTextScope.title),
          ),
          ['hey-man'],
        );
        expect(
          await dances.search(
            const FullTextFilter('man {alter', scope: FullTextScope.title),
          ),
          ['hey-man'],
        );
        expect(
          await dances.search(
            const FullTextFilter('man', scope: FullTextScope.figure),
          ),
          isEmpty,
        );
        expect(
          await dances.search(
            const FullTextFilter('swing', scope: FullTextScope.figure),
          ),
          ['figure-only'],
        );
      },
    );

    test(
      'author scope searches only the author column for prefix and substring',
      () async {
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'c1', name: 'Alice Smith'),
        );
        await dances.create(
          _dance(id: 'author', title: 'Plain', authorIds: ['c1']),
        );
        await dances.create(
          _dance(
            id: 'title',
            title: 'Alice Smith Special',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'figure',
            title: 'Plain',
            figures: [
              // invalid-fixture: synthetic unknown move verifies figure-only
              // text cannot satisfy an author-scoped search
              Figure(move: 'alice_smith', params: const {'beats': 16}),
            ],
          ),
        );

        expect(
          await dances.search(
            const FullTextFilter('Al', scope: FullTextScope.author),
          ),
          ['author'],
        );
        expect(
          await dances.search(
            const FullTextFilter('Smith', scope: FullTextScope.author),
          ),
          ['author'],
        );

        // A choreographer rename must refresh both denormalized author indexes;
        // otherwise the new name is invisible until a full derived rebuild.
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'c1', name: 'Bob Jones'));
        expect(
          await dances.search(
            const FullTextFilter('Bo', scope: FullTextScope.author),
          ),
          ['author'],
        );
        expect(
          await dances.search(
            const FullTextFilter('Jones', scope: FullTextScope.author),
          ),
          ['author'],
        );
        expect(
          await dances.search(
            const FullTextFilter('Alice', scope: FullTextScope.author),
          ),
          isEmpty,
        );
      },
    );

    test(
      'Omni keeps canonical cross-field matching and raw title fallback',
      () async {
        await dances.create(
          _dance(
            id: 'title',
            title: 'Hey Man {alternating version}',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'figure',
            title: 'Plain',
            figures: [
              Figure(move: 'swing', params: const {'beats': 16}),
            ],
          ),
        );

        expect(await dances.search(const FullTextFilter('man')), ['title']);
        expect(await dances.search(const FullTextFilter('swing')), ['figure']);
      },
    );

    group('FullText tolerates punctuation and operator-like text', () {
      test('hyphenated terms match instead of throwing', () async {
        await dances.create(
          _dance(
            id: 'a',
            title: 'Do-Si-Do Delight',
            figures: [
              Figure(move: 'do_si_do', params: const {'beats': 8}),
            ],
          ),
        );
        await dances.create(_dance(id: 'b', title: 'Do Si Do Delight'));
        // Long Omni queries are literal substrings: punctuation must remain
        // significant rather than matching the space-separated variant.
        expect(await dances.search(const FullTextFilter('do-si-do')), ['a']);
        expect(
          await dances.search(const FullTextFilter('right-and-left')),
          isEmpty,
        );
      });

      test('apostrophes match instead of throwing', () async {
        await dances.create(_dance(id: 'a', title: "O'Neill's Reel"));
        await dances.create(_dance(id: 'b', title: 'Plain'));
        expect(await dances.search(const FullTextFilter("O'Neill")), ['a']);
      });

      group('straight and curly apostrophes find each other (#3069)', () {
        const curly = '\u2019';
        Future<void> seed() async {
          // ignore: unused_result
          await choreographers.upsert(
            Choreographer(id: 'straight-author', name: "Mary O'Hara"),
          );
          // ignore: unused_result
          await choreographers.upsert(
            Choreographer(id: 'curly-author', name: 'Sean O${curly}Day'),
          );
          await dances.create(_dance(id: 'straight', title: "Gene's Genius"));
          await dances.create(
            _dance(id: 'curly', title: 'Elsa${curly}s Quarter-Life Crisis'),
          );
          await dances.create(
            _dance(
              id: 'by-straight',
              title: 'First',
              authorIds: ['straight-author'],
              callingNotes: "Don't rush the balance.",
            ),
          );
          await dances.create(
            _dance(
              id: 'by-curly',
              title: 'Second',
              authorIds: ['curly-author'],
              callingNotes: 'Won${curly}t fit a short line.',
            ),
          );
          await dances.create(
            _dance(id: 'aka', title: 'Third').copyWith(
              alternateTitles: ['Robin${curly}s Rest'],
              interpreterIds: ['straight-author'],
            ),
          );
          await dances.create(_dance(id: 'plain', title: 'Plain'));
        }

        Future<List<String>> find(String q, [FullTextScope? scope]) => dances
            .search(FullTextFilter(q, scope: scope ?? FullTextScope.omni));

        test('in a title, whichever side is curly', () async {
          await seed();
          for (final scope in [FullTextScope.omni, FullTextScope.title]) {
            expect(await find('Gene${curly}s', scope), ['straight']);
            expect(await find("Gene's", scope), ['straight']);
            expect(await find("Elsa's", scope), ['curly']);
            expect(await find('Elsa${curly}s', scope), ['curly']);
            expect(await find('Robin${curly}s', scope), ['aka']);
            expect(await find("Robin's", scope), ['aka']);
          }
        });

        test('in an author or interpreter name', () async {
          await seed();
          for (final scope in [FullTextScope.omni, FullTextScope.author]) {
            expect(
              await find('O${curly}Hara', scope),
              unorderedEquals(['by-straight', 'aka']),
            );
            expect(await find("O'Day", scope), ['by-curly']);
          }
        });

        test('in notes', () async {
          await seed();
          expect(await find('Don${curly}t'), ['by-straight']);
          expect(await find("Won't"), ['by-curly']);
        });
      });

      test('hyphens, en dashes and em dashes find each other', () async {
        await dances.create(_dance(id: 'hyphen', title: 'Quarter-Life'));
        await dances.create(
          _dance(id: 'en', title: 'Half\u2013Way', callingNotes: 'x'),
        );
        await dances.create(
          _dance(
            id: 'em',
            title: 'Plain',
            callingNotes: 'Wait\u2014then swing.',
          ),
        );
        await dances.create(_dance(id: 'plain', title: 'Other'));
        for (final scope in [FullTextScope.omni, FullTextScope.title]) {
          Future<List<String>> find(String q) =>
              dances.search(FullTextFilter(q, scope: scope));
          expect(await find('Quarter\u2013Life'), ['hyphen']);
          expect(await find('Quarter\u2014Life'), ['hyphen']);
          expect(await find('Half-Way'), ['en']);
          expect(await find('Half\u2014Way'), ['en']);
        }
        expect(await dances.search(const FullTextFilter('Wait-then')), ['em']);
      });

      test('bare boolean keywords are literal, not operators', () async {
        await dances.create(_dance(id: 'a', title: 'Right and Left'));
        await dances.create(_dance(id: 'b', title: 'Solo'));
        // A trailing/standalone AND used to throw a syntax error.
        expect(await dances.search(const FullTextFilter('AND')), ['a']);
      });

      test('an unbalanced double quote does not throw', () async {
        await dances.create(_dance(id: 'a', title: 'Foo"Bar'));
        expect(await dances.search(const FullTextFilter('foo"')), ['a']);
      });

      test(
        'unbalanced parentheses match literally instead of throwing',
        () async {
          await dances.create(_dance(id: 'a', title: '(swing time'));
          await dances.create(
            _dance(
              id: 'b',
              title: 'swing) time',
              figures: [
                Figure(move: 'balance', params: const {'beats': 16}),
              ],
            ),
          );
          // Long queries keep grouping punctuation in the literal substring,
          // so each query matches only the title with the same punctuation.
          expect(await dances.search(const FullTextFilter('(swing')), ['a']);
          expect(await dances.search(const FullTextFilter('swing)')), ['b']);
        },
      );

      test('OR is a literal token, not a boolean union operator', () async {
        await dances.create(
          _dance(id: 'literal', title: 'Swing Or Petronella Medley'),
        );
        await dances.create(_dance(id: 'swingonly', title: 'Swing Time'));
        await dances.create(_dance(id: 'petonly', title: 'Petronella Reel'));
        // As an operator, `OR` would UNION swingonly + petonly (two rows). As
        // sanitized literal text it is the implicit-AND of "swing" "or"
        // "petronella", so only the row containing all three tokens matches.
        expect(
          await dances.search(const FullTextFilter('swing OR petronella')),
          ['literal'],
        );
      });

      test('NOT is a literal token, not an exclusion operator', () async {
        await dances.create(_dance(id: 'a', title: 'Swing Reel'));
        await dances.create(_dance(id: 'b', title: 'Plain'));
        // As an operator, `swing NOT reel` would EXCLUDE 'Swing Reel'. As
        // literal text it AND-matches "swing" "not" "reel"; no row has "not",
        // so the exclusion never fires and nothing matches.
        expect(
          await dances.search(const FullTextFilter('swing NOT reel')),
          isEmpty,
        );
      });

      test('prefix / column / initial-token operators stay literal', () async {
        await dances.create(_dance(id: 'a', title: 'swing* time'));
        await dances.create(
          _dance(
            id: 'b',
            title: '^swing time',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        // Quoting the whole long input keeps FTS5 operators inside the
        // literal substring query.
        expect(await dances.search(const FullTextFilter('swing*')), ['a']);
        expect(await dances.search(const FullTextFilter('^swing')), ['b']);
        // A raw column filter on a non-existent column remains a literal
        // substring and cannot alter the SQL query.
        expect(await dances.search(const FullTextFilter('foo:swing')), isEmpty);
      });

      test(
        'empty / whitespace-only text returns no rows, never throws',
        () async {
          await dances.create(_dance(id: 'a', title: 'Anything'));
          expect(await dances.search(const FullTextFilter('   ')), isEmpty);
        },
      );

      test('repository.searchText is sanitized too', () async {
        await dances.create(_dance(id: 'a', title: 'Do-Si-Do Delight'));
        expect(await dances.searchText('do-si-do'), ['a']);
        expect(await dances.searchText('foo"'), isEmpty);
      });
    });

    test('Source: matches dances citing a source by title or author', () async {
      final sources = PublishedSourceRepository(db);
      await sources.upsert(
        PublishedSource(
          id: 's1',
          title: 'Zesty Contras',
          author: 'Larry Jennings',
        ),
      );
      await sources.upsert(PublishedSource(id: 's2', title: 'Give-and-Take'));
      await dances.create(
        _dance(
          id: 'cited',
          title: 'Cited',
        ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
      );
      await dances.create(
        _dance(
          id: 'other',
          title: 'Other',
        ).copyWith(sourceCitations: [SourceCitation(sourceId: 's2')]),
      );
      await dances.create(_dance(id: 'uncited', title: 'Uncited'));

      // Substring match on the source title.
      expect(await dances.search(const SourceFilter('Zesty')), ['cited']);
      // Match on the source author.
      expect(await dances.search(const SourceFilter('Jennings')), ['cited']);
      // A source the dance does not cite must not match it.
      expect(await dances.search(const SourceFilter('Give-and-Take')), [
        'other',
      ]);
      // No citation, no match.
      expect(
        await dances.search(const SourceFilter('Zesty')),
        isNot(contains('uncited')),
      );
    });

    test(
      'Source: literal %, _ and \\ in the query do not act as SQL wildcards',
      () async {
        final sources = PublishedSourceRepository(db);
        // A literal '%' in the title that a naive LIKE '%<query>%' would let
        // an unescaped '%' or '_' query over-match against.
        await sources.upsert(
          PublishedSource(id: 's1', title: 'Save 100% Effort'),
        );
        await sources.upsert(PublishedSource(id: 's2', title: 'Unrelated'));
        // A source whose title contains a literal backslash, to prove the
        // backslash is matched literally rather than stripped or treated
        // as an escape/wildcard.
        await sources.upsert(PublishedSource(id: 's3', title: r'Path\To Tune'));
        await dances.create(
          _dance(
            id: 'discount',
            title: 'Discount',
          ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
        );
        await dances.create(
          _dance(
            id: 'plain',
            title: 'Plain',
          ).copyWith(sourceCitations: [SourceCitation(sourceId: 's2')]),
        );
        await dances.create(
          _dance(
            id: 'slashed',
            title: 'Slashed',
          ).copyWith(sourceCitations: [SourceCitation(sourceId: 's3')]),
        );

        // A literal '100%' query must match only the source that actually
        // contains that literal substring, not every row (which an
        // unescaped '%' wildcard would do).
        expect(await dances.search(const SourceFilter('100%')), ['discount']);
        // '_' must match a literal underscore, not "any single character" —
        // there is no dance citing a source with an actual underscore.
        expect(await dances.search(const SourceFilter('Sa_e')), isEmpty);
        // A literal '\' query matches only the source that actually contains
        // a backslash.
        expect(await dances.search(const SourceFilter(r'Path\To')), [
          'slashed',
        ]);
        // The same query with the backslash removed must NOT match — proving
        // the backslash is a required literal character, not silently
        // dropped or treated as a wildcard/escape by the LIKE engine.
        expect(await dances.search(const SourceFilter('PathTo')), isEmpty);
      },
    );

    test(
      'SourceId: matches dances citing a source by its id, not by title',
      () async {
        final sources = PublishedSourceRepository(db);
        await sources.upsert(PublishedSource(id: 's1', title: 'Zesty Contras'));
        await sources.upsert(PublishedSource(id: 's2', title: 'Give-and-Take'));
        await dances.create(
          _dance(
            id: 'cited',
            title: 'Cited',
          ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
        );
        await dances.create(
          _dance(
            id: 'other',
            title: 'Other',
          ).copyWith(sourceCitations: [SourceCitation(sourceId: 's2')]),
        );
        await dances.create(_dance(id: 'uncited', title: 'Uncited'));

        // Identity match: the dance citing s1 is returned by SourceIdFilter(s1)
        // and not by a different source's id.
        expect(await dances.search(const SourceIdFilter('s1')), ['cited']);
        expect(await dances.search(const SourceIdFilter('s2')), ['other']);
        expect(
          await dances.search(const SourceIdFilter('s1')),
          isNot(contains('uncited')),
        );
      },
    );

    test('FullText also searches cited source text', () async {
      final sources = PublishedSourceRepository(db);
      await sources.upsert(
        PublishedSource(id: 's1', title: 'Shadrach', author: 'Carol Ormand'),
      );
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
        ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
      );
      await dances.create(_dance(id: 'b', title: 'B'));
      // The source title and author feed the `dance_fts.sources` column.
      expect(await dances.search(const FullTextFilter('Shadrach')), ['a']);
      expect(await dances.search(const FullTextFilter('Ormand')), ['a']);
    });
  });

  group('combinators', () {
    test('empty And matches everything (non-deleted)', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      await dances.create(_dance(id: 'b', title: 'B'));
      expect(await dances.search(const AndFilter([])), ['a', 'b']);
    });

    test('empty Or matches nothing', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      expect(await dances.search(const OrFilter([])), isEmpty);
    });

    test('And of two facets', () async {
      // ignore: unused_result
      await tags.upsert(Tag(id: 't1', name: 'chestnut'));
      await dances.create(
        _dance(id: 'a', title: 'A', form: DanceForm.contra, tagIds: ['t1']),
      );
      await dances.create(_dance(id: 'b', title: 'B', form: DanceForm.contra));
      expect(
        await dances.search(
          const AndFilter([FormFilter(DanceForm.contra), TagFilter('t1')]),
        ),
        ['a'],
      );
    });

    test('Or of two forms', () async {
      await dances.create(_dance(id: 'a', title: 'A', form: DanceForm.ecd));
      await dances.create(_dance(id: 'b', title: 'B', form: DanceForm.square));
      await dances.create(_dance(id: 'c', title: 'C', form: DanceForm.contra));
      expect(
        await dances.search(
          const OrFilter([
            FormFilter(DanceForm.ecd),
            FormFilter(DanceForm.square),
          ]),
        ),
        ['a', 'b'],
      );
    });

    test('Not negates a metadata leaf', () async {
      await dances.create(_dance(id: 'a', title: 'A', form: DanceForm.ecd));
      await dances.create(_dance(id: 'b', title: 'B', form: DanceForm.contra));
      expect(await dances.search(const NotFilter(FormFilter(DanceForm.ecd))), [
        'b',
      ]);
    });
  });

  group('structural: figures & sections', () {
    test('Figure leaf by move', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      await dances.create(
        _dance(
          id: 'b',
          title: 'B',
          figures: [
            Figure(move: 'do_si_do', params: const {'beats': 8}),
          ],
        ),
      );
      expect(await dances.search(FigureFilter.leaf('petronella')), ['a']);
    });

    test('Figure leaf by move + section', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // balance starts at beat 32 -> B1 in dance 'a'.
      expect(await dances.search(FigureFilter.leaf('balance', section: 'B1')), [
        'a',
      ]);
      // No balance in A1.
      expect(
        await dances.search(FigureFilter.leaf('balance', section: 'A1')),
        isEmpty,
      );
    });

    test('Figure leaf by move + param (json natural typing)', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      expect(
        await dances.search(
          FigureFilter.leaf('swing', params: const {'who': 'partners'}),
        ),
        ['a'],
      );
      expect(
        await dances.search(
          FigureFilter.leaf('swing', params: const {'who': 'neighbors'}),
        ),
        isEmpty,
      );
      expect(
        await dances.search(
          FigureFilter.leaf('swing', params: const {'beats': 16}),
        ),
        ['a'],
      );
    });

    group('a leaf naming an alias\'s pins reaches it (#2809)', () {
      // A balance of everyone in a ring is indexed under the alias's id, as
      // `stated` shows, so only the alias reaches it.
      Future<void> seed() async {
        await dances.create(
          _dance(
            id: 'ring',
            title: 'Ring',
            figures: [
              Figure(move: 'balance_the_ring', params: const {'beats': 4}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'diamond',
            title: 'Diamond',
            figures: [
              Figure(
                move: 'balance',
                params: const {
                  'who': 'everyone',
                  'formation': 'diamond',
                  'beats': 4,
                },
              ),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'stated',
            title: 'Stated',
            figures: [
              Figure(
                move: 'balance',
                params: const {'who': 'everyone', 'formation': 'ring'},
              ),
            ],
          ),
        );
      }

      test('balance in a ring finds a stored balance the ring', () async {
        await seed();
        expect(
          await dances.search(
            FigureFilter.leaf('balance', params: const {'formation': 'ring'}),
          ),
          unorderedEquals(['ring', 'stated']),
        );
      });

      test('with a pinned who the alias states', () async {
        await seed();
        expect(
          await dances.search(
            FigureFilter.leaf(
              'balance',
              params: const {'formation': 'ring', 'who': 'everyone'},
            ),
          ),
          unorderedEquals(['ring', 'stated']),
        );
      });

      test('not with a pin of another value', () async {
        await seed();
        expect(
          await dances.search(
            FigureFilter.leaf(
              'balance',
              params: const {'formation': 'ring', 'hand': 'right'},
            ),
          ),
          isEmpty,
        );
        expect(
          await dances.search(
            FigureFilter.leaf(
              'balance',
              params: const {'formation': 'diamond'},
            ),
          ),
          ['diamond'],
        );
      });

      test('nor from a leaf naming none of its pins', () async {
        await seed();
        expect(await dances.search(FigureFilter.leaf('balance')), ['diamond']);
        await dances.create(
          _dance(
            id: 'seesaw',
            title: 'See saw',
            figures: [
              Figure(
                move: 'do_si_do',
                params: const {'who': 'partners', 'shoulder': 'left'},
              ),
            ],
          ),
        );
        expect(
          await dances.search(
            FigureFilter.leaf('do_si_do', params: const {'who': 'partners'}),
          ),
          isEmpty,
        );
      });

      test("nor an alias's row that states another value for a pin", () async {
        await dances.create(
          _dance(
            id: 'melt',
            title: 'Melt',
            figures: [
              Figure(move: 'meltdown_swing', params: const {'who': 'partners'}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'stated',
            title: 'Stated',
            figures: [
              Figure(
                move: 'meltdown_swing',
                params: const {'who': 'partners', 'prefix': 'balance'},
              ),
            ],
          ),
        );
        expect(
          await dances.search(
            FigureFilter.leaf('swing', params: const {'prefix': 'meltdown'}),
          ),
          ['melt'],
        );
      });

      test('but not a single-pin listed alias, picked by its own id', () async {
        await dances.create(_dance(id: 'b2', title: 'B2'));
        expect(
          await dances.search(
            FigureFilter.leaf(
              'forward_and_back',
              params: const {'formation': 'longLines'},
            ),
          ),
          isEmpty,
        );
      });

      test('the same for see saw and swat the flea', () async {
        await dances.create(
          _dance(
            id: 'seesaw',
            title: 'See saw',
            figures: [
              Figure(
                move: 'do_si_do',
                params: const {'who': 'partners', 'shoulder': 'left'},
              ),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'flea',
            title: 'Flea',
            figures: [
              Figure(
                move: 'box_the_gnat',
                params: const {'who': 'neighbors', 'hand': 'left'},
              ),
            ],
          ),
        );
        expect(
          await dances.search(
            FigureFilter.leaf('do_si_do', params: const {'shoulder': 'left'}),
          ),
          ['seesaw'],
        );
        expect(
          await dances.search(
            FigureFilter.leaf(
              'box_the_gnat',
              params: const {'hand': 'left', 'who': 'neighbors'},
            ),
          ),
          ['flea'],
        );
        expect(
          await dances.search(
            FigureFilter.leaf('box_the_gnat', params: const {'hand': 'right'}),
          ),
          isEmpty,
        );
      });

      test('the alias by its own id is unchanged', () async {
        await seed();
        expect(
          await dances.search(FigureFilter.leaf('balance_the_ring')),
          unorderedEquals(['ring', 'stated']),
        );
      });
    });

    test('FigureAnd constrains a single row', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // swing is in A2, not B1: an AND on the same row must fail.
      expect(
        await dances.search(
          FigureFilter(FigureAnd([FigureLeaf('swing', section: 'B1')])),
        ),
        isEmpty,
      );
      expect(
        await dances.search(
          FigureFilter(FigureAnd([FigureLeaf('swing', section: 'A2')])),
        ),
        ['a'],
      );
    });

    test('FigureOr matches any', () async {
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
          figures: [
            Figure(move: 'do_si_do', params: const {'beats': 8}),
          ],
        ),
      );
      expect(
        await dances.search(
          FigureFilter(FigureOr([FigureLeaf('swing'), FigureLeaf('do_si_do')])),
        ),
        ['a'],
      );
    });

    test('top-level FigureNot = dance has no such figure', () async {
      await dances.create(_dance(id: 'a', title: 'A')); // has swing
      await dances.create(
        _dance(
          id: 'b',
          title: 'B',
          figures: [
            Figure(move: 'do_si_do', params: const {'beats': 8}),
          ],
        ),
      );
      expect(
        await dances.search(FigureFilter(FigureNot(FigureLeaf('swing')))),
        ['b'],
      );
    });

    test(
      'nested FigureNot matches a row with an absent param (NULL-safe)',
      () async {
        // A swing with no `who` param: json_extract(who) is NULL.
        await dances.create(
          _dance(
            id: 'a',
            title: 'A',
            figures: [
              Figure(move: 'swing', params: const {'beats': 8}),
            ],
          ),
        );
        // "a swing that is NOT a who=partners swing" — the absent param must
        // negate to TRUE, not NULL, so the dance matches.
        expect(
          await dances.search(
            FigureFilter(
              FigureAnd([
                FigureLeaf('swing'),
                FigureNot(
                  FigureLeaf('swing', params: const {'who': 'partners'}),
                ),
              ]),
            ),
          ),
          ['a'],
        );
      },
    );
  });

  group('by-phrase composition (sectioned match / dance-level negation)', () {
    // These mirror exactly what the app's By-Phrase panel compiles to:
    //   match      -> FigureFilter(FigureLeaf(move, section))
    //   do-not-match -> NotFilter(FigureFilter(FigureLeaf(move, section)))
    // all AND-ed together at the dance level. Under the standard 4x16 structure
    // _dance() lays petronella@A1, swing@A2, balance@B1, long_lines@B2.

    test('sectioned positive match includes only dances with move in that '
        'phrase', () async {
      await dances.create(_dance(id: 'a', title: 'A')); // balance in B1
      await dances.create(
        _dance(
          id: 'b',
          title: 'B',
          figures: [
            Figure(move: 'balance', params: const {'beats': 16}), // A1
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
            ),
            Figure(move: 'petronella', params: const {'beats': 16}), // B1
            Figure(move: 'long_lines', params: const {'beats': 16}), // B2
          ],
        ),
      );
      // balance in B1: only 'a' qualifies.
      expect(
        await dances.search(FigureFilter(FigureLeaf('balance', section: 'B1'))),
        ['a'],
      );
      // balance in A1: only 'b' qualifies.
      expect(
        await dances.search(FigureFilter(FigureLeaf('balance', section: 'A1'))),
        ['b'],
      );
    });

    test('dance-level NotFilter over a sectioned leaf excludes dances with '
        'that move in that phrase', () async {
      await dances.create(_dance(id: 'a', title: 'A')); // balance in B1
      await dances.create(
        _dance(
          id: 'b',
          title: 'B',
          figures: [
            Figure(move: 'balance', params: const {'beats': 16}), // A1
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
            ),
            Figure(move: 'petronella', params: const {'beats': 16}), // B1
            Figure(move: 'long_lines', params: const {'beats': 16}), // B2
          ],
        ),
      );
      // "do not match balance in B1": 'a' has balance in B1 and is excluded,
      // 'b' has balance in A1 (not B1) so it survives.
      expect(
        await dances.search(
          NotFilter(FigureFilter(FigureLeaf('balance', section: 'B1'))),
        ),
        ['b'],
      );
      // "do not match balance in A1": excludes 'b', keeps 'a'.
      expect(
        await dances.search(
          NotFilter(FigureFilter(FigureLeaf('balance', section: 'A1'))),
        ),
        ['a'],
      );
    });

    test('combined match + negation across phrases ANDs correctly', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      await dances.create(
        _dance(
          id: 'b',
          title: 'B',
          figures: [
            Figure(move: 'petronella', params: const {'beats': 16}), // A1
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
            ),
            Figure(
              move: 'swing',
              params: const {'who': 'partners', 'beats': 16},
            ), // B1
            Figure(move: 'long_lines', params: const {'beats': 16}), // B2
          ],
        ),
      );
      // "petronella in A1 AND NOT balance in B1": 'a' has balance in B1 (out),
      // 'b' has petronella in A1 and no balance in B1 (in).
      expect(
        await dances.search(
          AndFilter([
            FigureFilter(FigureLeaf('petronella', section: 'A1')),
            NotFilter(FigureFilter(FigureLeaf('balance', section: 'B1'))),
          ]),
        ),
        ['b'],
      );
    });

    test(
      'prefix and substring searches use their FTS virtual tables',
      () async {
        Future<List<String>> planFor(String sql, String query) async {
          final rows = await db
              .customSelect(sql, variables: [Variable.withString(query)])
              .get();
          return [for (final row in rows) row.read<String>('detail')];
        }

        final prefixPlan = await planFor(
          'EXPLAIN QUERY PLAN '
              'SELECT id FROM dances WHERE id IN ('
              'SELECT dance_id FROM dance_fts WHERE title MATCH ?)',
          '"Al"*',
        );
        expect(prefixPlan.join(' '), contains('dance_fts'));
        expect(prefixPlan.join(' '), contains('VIRTUAL TABLE INDEX'));

        final substringPlan = await planFor(
          'EXPLAIN QUERY PLAN '
              'SELECT id FROM dances WHERE id IN ('
              'SELECT dance_id FROM dance_substring_fts WHERE title MATCH ?)',
          '"alter"',
        );
        expect(substringPlan.join(' '), contains('dance_substring_fts'));
        expect(substringPlan.join(' '), contains('VIRTUAL TABLE INDEX'));
      },
    );
  });

  group('sequence: Then', () {
    test('positive: after immediately follows before', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // petronella (idx0) then swing (idx1)
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('swing')),
        ),
        ['a'],
      );
    });

    test('negative: reversed order does not match', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // swing occurs after petronella, so swing-then-petronella is false.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing'), FigureLeaf('petronella')),
        ),
        isEmpty,
      );
    });

    test('Then with section constraint on the before clause', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // swing is in A2 and balance (B1) follows it directly.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing', section: 'A2'), FigureLeaf('balance')),
        ),
        ['a'],
      );
      // The section is a constraint, not a wildcard.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing', section: 'A1'), FigureLeaf('balance')),
        ),
        isEmpty,
      );
    });

    test('a figure in between stops a match: later is not immediately '
        'after', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // petronella, swing, balance, long_lines: swing sits between petronella
      // and balance, though balance does come later in the dance.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('balance')),
        ),
        isEmpty,
      );
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('long_lines')),
        ),
        isEmpty,
      );
    });

    test('wraps: the first figure follows the last, as in ContraDB', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      // long_lines is last and petronella first, so they abut across the end.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('long_lines'), FigureLeaf('petronella')),
        ),
        ['a'],
      );
      // The wrap joins only the last figure to the first: balance is not last.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('balance'), FigureLeaf('petronella')),
        ),
        isEmpty,
      );
    });

    test('a two-figure dance matches in both orders (one is a wrap)', () async {
      await dances.create(
        _dance(
          id: 'two',
          title: 'Two',
          figures: [
            Figure(move: 'petronella', params: const {'beats': 32}),
            Figure(move: 'swing', params: const {'who': 'partners'}),
          ],
        ),
      );
      for (final filter in [
        ThenFilter(FigureLeaf('petronella'), FigureLeaf('swing')),
        ThenFilter(FigureLeaf('swing'), FigureLeaf('petronella')),
      ]) {
        expect(await dances.search(filter), ['two']);
      }
    });

    test('a dance that opens and closes with the same move matches it then '
        'itself, through the wrap', () async {
      await dances.create(
        _dance(
          id: 'loop',
          title: 'Loop',
          figures: [
            Figure(move: 'petronella', params: const {'beats': 16}),
            Figure(move: 'swing', params: const {'who': 'partners'}),
            Figure(move: 'petronella', params: const {'beats': 16}),
          ],
        ),
      );
      // petronella comes again later, but neither next to itself nor across
      // the wrap (the dance ends on balance): "later" is not "immediately".
      await dances.create(
        _dance(
          id: 'spread',
          title: 'Spread',
          figures: [
            Figure(move: 'petronella', params: const {'beats': 16}),
            Figure(move: 'swing', params: const {'who': 'partners'}),
            Figure(move: 'petronella', params: const {'beats': 16}),
            Figure(move: 'balance', params: const {'beats': 16}),
          ],
        ),
      );
      // The default dance has petronella once, first: no second one to abut.
      await dances.create(_dance(id: 'once', title: 'Once'));
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('petronella')),
        ),
        ['loop'],
      );
    });

    test('a figure before a container abuts each of its concurrent sides, and '
        'the sides do not abut each other', () async {
      // swing, then petronella while balance, then long_lines.
      await dances.create(
        _dance(
          id: 'mw',
          title: 'MW',
          figures: [
            Figure(move: 'swing', params: const {'who': 'partners'}),
            Figure.meanwhile(
              figures: [
                Figure(move: 'petronella'),
                Figure(move: 'balance'),
              ],
              beats: 8,
            ),
            Figure(move: 'long_lines', params: const {'beats': 16}),
          ],
        ),
      );
      Future<List<String>> then(String a, String b) =>
          dances.search(ThenFilter(FigureLeaf(a), FigureLeaf(b)));

      expect(await then('swing', 'petronella'), ['mw']);
      expect(await then('swing', 'balance'), ['mw']);
      expect(await then('petronella', 'long_lines'), ['mw']);
      expect(await then('balance', 'long_lines'), ['mw']);
      // The wrap: long_lines is last, swing first.
      expect(await then('long_lines', 'swing'), ['mw']);
      // Concurrent sides, in both directions.
      expect(await then('petronella', 'balance'), isEmpty);
      expect(await then('balance', 'petronella'), isEmpty);
      // A container sits between swing and long_lines.
      expect(await then('swing', 'long_lines'), isEmpty);
    });

    test('a one-figure dance pairs its figure with itself, as ContraDB '
        'does', () async {
      await dances.create(
        _dance(
          id: 'lone',
          title: 'Lone',
          figures: [
            Figure(move: 'swing', params: const {'beats': 64}),
          ],
        ),
      );
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing'), FigureLeaf('swing')),
        ),
        ['lone'],
      );
      // The figure must satisfy BOTH sides: there is no other figure.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing'), FigureLeaf('chain')),
        ),
        isEmpty,
      );
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('chain'), FigureLeaf('swing')),
        ),
        isEmpty,
      );
    });

    test('a lone row pairs only with itself: two sides of one container '
        'still do not pair (#748)', () async {
      await dances.create(
        _dance(
          id: 'mw-only',
          title: 'MW only',
          figures: [
            Figure.meanwhile(
              figures: [
                Figure(move: 'petronella'),
                Figure(move: 'balance'),
              ],
              beats: 8,
            ),
          ],
        ),
      );
      for (final filter in [
        ThenFilter(FigureLeaf('petronella'), FigureLeaf('balance')),
        ThenFilter(FigureLeaf('balance'), FigureLeaf('petronella')),
      ]) {
        expect(await dances.search(filter), isEmpty);
      }
    });

    test('a dance with no figures never matches', () async {
      await dances.create(_dance(id: 'none', title: 'None', figures: []));
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing'), FigureLeaf('swing')),
        ),
        isEmpty,
      );
    });
  });

  group('sequence: any figure', () {
    Future<void> seed() async {
      await dances.create(
        _dance(
          id: 'two',
          title: 'Two',
          figures: [
            Figure(move: 'swing', params: const {'who': 'partners'}),
            Figure(move: 'petronella', params: const {'beats': 16}),
          ],
        ),
      );
      await dances.create(
        _dance(
          id: 'plain',
          title: 'Plain',
          figures: [
            Figure(move: 'chain', params: const {'beats': 8}),
            Figure(move: 'balance', params: const {'beats': 16}),
          ],
        ),
      );
      await dances.create(
        _dance(
          id: 'solo',
          title: 'Solo',
          figures: [
            Figure(move: 'swing', params: const {'who': 'partners'}),
          ],
        ),
      );
      await dances.create(_dance(id: 'empty', title: 'Empty', figures: []));
    }

    test('a dance matches any figure when it has at least one', () async {
      await seed();
      expect(
        await dances.search(FigureFilter(anyFigure)),
        unorderedEquals(['two', 'plain', 'solo']),
      );
      // "No figure at all": only the dance without any.
      expect(await dances.search(FigureFilter(FigureNot(anyFigure))), [
        'empty',
      ]);
    });

    test('Then(any, x): x, after whatever figure comes before it', () async {
      await seed();
      Future<List<String>> then(FigureQuery a, FigureQuery b) =>
          dances.search(ThenFilter(a, b));

      // petronella follows swing; swing follows petronella across the wrap.
      expect(
        await then(anyFigure, FigureLeaf('petronella')),
        unorderedEquals(['two']),
      );
      expect(
        await then(anyFigure, FigureLeaf('swing')),
        unorderedEquals(['two', 'solo']),
      );
      expect(await then(anyFigure, FigureLeaf('allemande')), isEmpty);
    });

    test('Then(x, any): x, then whatever figure follows it', () async {
      await seed();
      Future<List<String>> then(FigureQuery a, FigureQuery b) =>
          dances.search(ThenFilter(a, b));

      expect(
        await then(FigureLeaf('swing'), anyFigure),
        unorderedEquals(['two', 'solo']),
      );
      expect(
        await then(FigureLeaf('petronella'), anyFigure),
        unorderedEquals(['two']),
      );
      expect(await then(FigureLeaf('allemande'), anyFigure), isEmpty);
    });

    test('a lone figure is its own neighbour, as in ContraDB, and Then(any, '
        'any) needs only one figure', () async {
      await seed();
      expect(
        await dances.search(ThenFilter(anyFigure, anyFigure)),
        unorderedEquals(['two', 'plain', 'solo']),
      );
      // `solo` has one figure, so swing abuts itself either way round.
      expect(
        await dances.search(ThenFilter(FigureLeaf('swing'), anyFigure)),
        contains('solo'),
      );
      expect(
        await dances.search(ThenFilter(anyFigure, FigureLeaf('swing'))),
        contains('solo'),
      );
    });
  });

  group('sequence: Then vs concurrent meanwhile (#748)', () {
    // A `meanwhile` container is flattened per side (#590) onto consecutive
    // `idx`, but its sides share one `group_idx`. `Then` correlates on
    // `group_idx`, so two *concurrent* sides are never read as sequential — in
    // EITHER direction — while a genuine sequence still matches.

    test('concurrent sides do not match Then in either direction', () async {
      final container = Figure.meanwhile(
        figures: [
          Figure(move: 'petronella'),
          Figure(move: 'swing', params: const {'who': 'partners'}),
        ],
        beats: 8,
      );
      await dances.create(_dance(id: 'mw', title: 'MW', figures: [container]));

      // petronella and swing are simultaneous sides of one container, so
      // neither happens before the other.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('swing')),
        ),
        isEmpty,
      );
      // Symmetric: the reverse direction must not match either.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('swing'), FigureLeaf('petronella')),
        ),
        isEmpty,
      );
    });

    test(
      'nested modifier leaves remain concurrent in either Then direction',
      () async {
        final nested = Figure.meanwhile(
          figures: [
            Figure(move: 'do_si_do'),
            Figure(move: 'petronella'),
          ],
          beats: 8,
        );
        final container = Figure.modifier(
          figures: [
            Figure(move: 'swing'),
            nested,
          ],
          beats: 8,
        );
        await dances.create(
          _dance(id: 'nested-modifier', title: 'Nested', figures: [container]),
        );

        for (final filter in [
          ThenFilter(FigureLeaf('swing'), FigureLeaf('petronella')),
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('swing')),
        ]) {
          expect(await dances.search(filter), isEmpty);
        }
        expect(await dances.search(FigureFilter.leaf('petronella')), [
          'nested-modifier',
        ]);
        expect(await dances.search(FigureFilter.leaf('swing')), [
          'nested-modifier',
        ]);
      },
    );

    test('a genuine sequence still matches, and only it', () async {
      // Concurrent container: petronella while swing.
      await dances.create(
        _dance(
          id: 'mw',
          title: 'MW',
          figures: [
            Figure.meanwhile(
              figures: [
                Figure(move: 'petronella'),
                Figure(move: 'swing', params: const {'who': 'partners'}),
              ],
              beats: 8,
            ),
          ],
        ),
      );
      // Real sequence: petronella, then swing.
      await dances.create(
        _dance(
          id: 'seq',
          title: 'Seq',
          figures: [
            Figure(move: 'petronella'),
            Figure(move: 'swing', params: const {'who': 'partners'}),
          ],
        ),
      );

      // Only the true sequence matches; the concurrent container is excluded.
      expect(
        await dances.search(
          ThenFilter(FigureLeaf('petronella'), FigureLeaf('swing')),
        ),
        ['seq'],
      );
    });

    test(
      'a side of a container is sequenced against a later top-level figure',
      () async {
        // group 0: [petronella, balance] concurrent; group 1: swing.
        await dances.create(
          _dance(
            id: 'mix',
            title: 'Mix',
            figures: [
              Figure.meanwhile(
                figures: [
                  Figure(move: 'petronella'),
                  Figure(move: 'balance'),
                ],
                beats: 8,
              ),
              Figure(move: 'swing', params: const {'who': 'partners'}),
            ],
          ),
        );

        // A concurrent side (petronella, group 0) genuinely precedes a later
        // top-level figure (swing, group 1): this must still match.
        expect(
          await dances.search(
            ThenFilter(FigureLeaf('petronella'), FigureLeaf('swing')),
          ),
          ['mix'],
        );
        // ...but the two sides of that same container (petronella, balance)
        // are concurrent and must not match, even though a later figure exists.
        expect(
          await dances.search(
            ThenFilter(FigureLeaf('petronella'), FigureLeaf('balance')),
          ),
          isEmpty,
        );
      },
    );
  });

  group('custom fields', () {
    Future<void> seed(
      CustomFieldDef def,
      Object value, {
      String id = 'a',
    }) async {
      // ignore: unused_result
      await customFieldDefs.upsert(def);
      await dances.create(
        _dance(
          id: id,
          title: id.toUpperCase(),
          customFields: [CustomFieldValue(fieldId: def.id, value: value)],
        ),
      );
    }

    test('text contains and equals', () async {
      final def = CustomFieldDef(
        id: 'f',
        key: 'origin',
        label: 'Origin',
        type: CustomFieldType.text,
      );
      await seed(def, 'New England reel');
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, 'England'),
        ),
        ['a'],
      );
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.equals, 'New England reel'),
        ),
        ['a'],
      );
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.equals, 'nope'),
        ),
        isEmpty,
      );
    });

    test('text contains treats %, _ and \\ in the query as literals', () async {
      final def = CustomFieldDef(
        id: 'f',
        key: 'origin',
        label: 'Origin',
        type: CustomFieldType.text,
      );
      await seed(def, 'Save 100% Effort');
      await seed(def, r'Path\To Tune', id: 'b');
      // Literal '%' in the query must not wildcard-match every row.
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, '100%'),
        ),
        ['a'],
      );
      // '_' must match a literal underscore, not any single character — an
      // unescaped '_' would wildcard-match "Save" (S-a-<any>-e).
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, 'Sa_e'),
        ),
        isEmpty,
      );
      // A literal '\' query matches the value that actually contains a
      // backslash.
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, r'Path\To'),
        ),
        ['b'],
      );
      // The same query with the backslash removed must NOT match — proving
      // the backslash is a required literal character, not dropped or
      // treated as a wildcard/escape.
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, 'PathTo'),
        ),
        isEmpty,
      );
    });

    test('number eq/lt/gt/between', () async {
      final def = CustomFieldDef(
        id: 'f',
        key: 'diff',
        label: 'Difficulty',
        type: CustomFieldType.number,
      );
      await seed(def, 3);
      expect(await dances.search(CustomFieldFilter(def, CustomFieldOp.eq, 3)), [
        'a',
      ]);
      expect(await dances.search(CustomFieldFilter(def, CustomFieldOp.lt, 5)), [
        'a',
      ]);
      expect(
        await dances.search(CustomFieldFilter(def, CustomFieldOp.gt, 5)),
        isEmpty,
      );
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.between, [1, 4]),
        ),
        ['a'],
      );
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.between, [4, 9]),
        ),
        isEmpty,
      );
    });

    test('boolean is', () async {
      final def = CustomFieldDef(
        id: 'f',
        key: 'fav',
        label: 'Favourite',
        type: CustomFieldType.boolean,
      );
      await seed(def, true);
      expect(
        await dances.search(CustomFieldFilter(def, CustomFieldOp.is_, true)),
        ['a'],
      );
      expect(
        await dances.search(CustomFieldFilter(def, CustomFieldOp.is_, false)),
        isEmpty,
      );
    });

    test('choice is and in', () async {
      final def = CustomFieldDef(
        id: 'f',
        key: 'mood',
        label: 'Mood',
        type: CustomFieldType.choice,
        choices: ['smooth', 'fiery', 'silly'],
      );
      await seed(def, 'fiery');
      expect(
        await dances.search(CustomFieldFilter(def, CustomFieldOp.is_, 'fiery')),
        ['a'],
      );
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.in_, ['smooth', 'fiery']),
        ),
        ['a'],
      );
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.in_, ['smooth', 'silly']),
        ),
        isEmpty,
      );
    });
  });

  group('dialect-canonicalized input', () {
    test(
      'a robins full-text term matches the canonical stored token',
      () async {
        await dances.create(
          _dance(
            id: 'a',
            title: 'Roles Dance',
            figures: [
              Figure(
                move: 'swing',
                params: const {'who': 'role2s', 'beats': 8},
              ),
            ],
          ),
        );
        // Canonical FTS stores 'role2s'; a Larks/Robins user typing 'robins'
        // must match.
        expect(
          await dances.search(
            const FullTextFilter('robins'),
            dialect: Dialect.larksRobins,
          ),
          ['a'],
        );
      },
    );

    test(
      'a larks full-text term matches canonical custom figure text (DIA-02)',
      () async {
        await dances.create(
          _dance(
            id: 'a',
            title: 'Custom Dance',
            figures: [
              Figure(move: 'custom', params: const {'text': 'role1s chain'}),
            ],
          ),
        );
        expect(
          await dances.search(
            const FullTextFilter('larks'),
            dialect: Dialect.larksRobins,
          ),
          ['a'],
        );
      },
    );

    group('omni search and the internal role tokens (FIND-16)', () {
      Future<void> seed() async {
        await dances.create(_dance(id: 'log', title: 'Rolling Off a Log'));
        await dances.create(
          _dance(
            id: 'plain',
            title: 'Plain Jane',
            figures: [
              Figure(
                move: 'swing',
                params: const {'who': 'role1s', 'beats': 8},
              ),
            ],
          ),
        );
      }

      test(
        'a fragment of a role token finds only the verbatim-text match',
        () async {
          await seed();
          // 1-2 characters use the prefix index; longer ones the trigram index.
          const matchesTitle = {'r', 'ro', 'rol'}; // "Rolling": not "role"
          for (final q in ['r', 'ro', 'rol', 'role', 'ole']) {
            expect(
              await dances.search(
                FullTextFilter(q),
                dialect: Dialect.larksRobins,
              ),
              matchesTitle.contains(q) ? ['log'] : isEmpty,
              reason: 'omni "$q"',
            );
          }
        },
      );

      test(
        'a fragment still finds a real move whose name starts with it',
        () async {
          await dances.create(
            _dance(
              id: 'roll',
              title: 'Plain Two',
              figures: [
                Figure(
                  move: 'custom',
                  params: const {'text': 'roll away with a half sashay'},
                ),
              ],
            ),
          );
          await seed();
          for (final q in ['r', 'ro', 'rol', 'roll']) {
            for (final sort in [SearchSort.title, SearchSort.relevance]) {
              expect(
                await dances.search(
                  FullTextFilter(q),
                  dialect: Dialect.larksRobins,
                  sort: sort,
                ),
                contains('roll'),
                reason: 'omni "$q" ($sort)',
              );
              expect(
                await dances.search(
                  FullTextFilter(q),
                  dialect: Dialect.larksRobins,
                  sort: sort,
                ),
                isNot(contains('plain')),
                reason: 'omni "$q" ($sort) must not reach the role token',
              );
            }
          }
        },
      );

      test(
        'a multi-word query ending in a short word still finds the figure',
        () async {
          await dances.create(
            _dance(
              id: 'circ',
              title: 'Plain Three',
              figures: [
                Figure(
                  move: 'custom',
                  params: const {'text': 'circle left 3 places'},
                ),
              ],
            ),
          );
          await seed();
          expect(
            await dances.search(
              const FullTextFilter('circle le'),
              dialect: Dialect.larksRobins,
            ),
            ['circ'],
          );
        },
      );

      test(
        'the relevance sort direction still flips a fragment query',
        () async {
          await dances.create(
            _dance(id: 'many', title: 'Rosy Rogue Robin Rover Rowan Roy'),
          );
          await dances.create(_dance(id: 'one', title: 'Roman Holiday Jig'));
          await dances.create(
            _dance(
              id: 'roll',
              title: 'Plain Two',
              figures: [
                Figure(move: 'custom', params: const {'text': 'roll away'}),
              ],
            ),
          );
          final asc = await dances.search(
            const FullTextFilter('ro'),
            dialect: Dialect.larksRobins,
            sort: SearchSort.relevance,
            direction: SortDirection.ascending,
          );
          final desc = await dances.search(
            const FullTextFilter('ro'),
            dialect: Dialect.larksRobins,
            sort: SearchSort.relevance,
            direction: SortDirection.descending,
          );
          expect(asc.toSet(), {'many', 'one', 'roll'});
          expect(desc, asc.reversed.toList());
        },
      );

      test('the relevance sort leaves the token out too', () async {
        await seed();
        expect(
          await dances.search(
            const FullTextFilter('ro'),
            dialect: Dialect.larksRobins,
            sort: SearchSort.relevance,
          ),
          ['log'],
        );
      });

      test('a whole role word still finds the figure', () async {
        await seed();
        expect(
          await dances.search(
            const FullTextFilter('larks'),
            dialect: Dialect.larksRobins,
          ),
          ['plain'],
        );
      });
    });

    group('omni raw branch (role words in verbatim columns)', () {
      Future<void> seedAuthored() async {
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'c1', name: 'Robin Hayden'),
        );
        await dances.create(_dance(id: 'a', title: 'Plain', authorIds: ['c1']));
      }

      test(
        'omni "Robin Hayden" finds the dance by author under the default sort',
        () async {
          await seedAuthored();
          expect(await dances.search(const FullTextFilter('Robin Hayden')), [
            'a',
          ]);
          // A partial trailing term still matches (substring table).
          expect(await dances.search(const FullTextFilter('Robin Hay')), ['a']);
        },
      );

      test(
        'omni "Robin Hayden" finds the dance by author under relevance sort',
        () async {
          await seedAuthored();
          expect(
            await dances.search(
              const FullTextFilter('Robin Hayden'),
              sort: SearchSort.relevance,
            ),
            ['a'],
          );
        },
      );

      test(
        'omni "ladies" finds a calling note containing the word verbatim',
        () async {
          await dances.create(
            _dance(
              id: 'n',
              title: 'Noted',
              callingNotes: 'Ladies chain across, then ladies roll away',
            ),
          );
          await dances.create(_dance(id: 'x', title: 'Other'));
          expect(await dances.search(const FullTextFilter('ladies')), ['n']);
          expect(
            await dances.search(
              const FullTextFilter('ladies'),
              sort: SearchSort.relevance,
            ),
            ['n'],
          );
        },
      );

      test('omni finds a source name and a custom value verbatim', () async {
        final def = CustomFieldDef(
          id: 'f',
          key: 'origin',
          label: 'Origin',
          type: CustomFieldType.text,
        );
        // ignore: unused_result
        await customFieldDefs.upsert(def);
        final sources = PublishedSourceRepository(db);
        await sources.upsert(PublishedSource(id: 's1', title: 'Robin Book'));
        await dances.create(
          _dance(
            id: 'src',
            title: 'Sourced',
          ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
        );
        await dances.create(
          _dance(
            id: 'cv',
            title: 'Valued',
            customFields: [
              CustomFieldValue(fieldId: 'f', value: 'Robin Hayden camp'),
            ],
          ),
        );
        expect(await dances.search(const FullTextFilter('Robin Book')), [
          'src',
        ]);
        expect(await dances.search(const FullTextFilter('Robin Hayden')), [
          'cv',
        ]);
      });

      test('figures_text stays canonical-only', () async {
        await dances.create(
          _dance(
            id: 'fig',
            title: 'Roles',
            figures: [
              Figure(
                move: 'swing',
                params: const {'who': 'role2s', 'beats': 8},
              ),
            ],
          ),
        );
        // The raw branch must not look at figures_text: the stored token is
        // the canonical role2s, matched only through the canonical branch.
        expect(await dances.search(const FullTextFilter('role2s')), ['fig']);
        // The column allowlist lives in the bound MATCH expression (not the
        // SQL text), so assert on the raw bind for both compile paths.
        final omni = FilterCompiler().compile(const FullTextFilter('abc'));
        expect(omni.binds[1], contains('{title authors'));
        expect(omni.binds[1], isNot(contains('figures_text')));
        // Relevance is only bm25-ranked for short (prefix) queries.
        final relevance = FilterCompiler().compile(
          const FullTextFilter('ab'),
          sort: SearchSort.relevance,
        );
        expect(relevance.binds.first, contains('{title authors'));
        expect(relevance.binds.first, isNot(contains('figures_text')));
      });
    });

    test('a gents move-param term matches canonical role in params', () async {
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
          figures: [
            Figure(move: 'swing', params: const {'who': 'role1s', 'beats': 8}),
          ],
        ),
      );
      expect(
        await dances.search(
          FigureFilter.leaf('swing', params: const {'who': 'gents'}),
          dialect: Dialect(
            name: 'Gents/Ladies',
            roles: const {'role1': RoleTerm('Gent'), 'role2': RoleTerm('Lady')},
          ),
        ),
        ['a'],
      );
    });
  });

  group('union search enrichment (all saved dialects, always-on)', () {
    // Regression for the reported bug: search resolved known-canonical/legacy
    // terms (e.g. "ladies") regardless of the active dialect, but NOT terms
    // from a user's OWN saved dialect overrides unless that dialect happened to
    // be active. Enrichment now unions every saved dialect's role/move terms,
    // always-on, exactly like the legacy synonyms.
    late SearchEnrichment enrichment;
    setUp(() async {
      // A saved dialect the user is NOT actively using: follows → role2.
      final follows = Dialect(
        name: 'Leads/Follows (saved)',
        roles: const {'role1': RoleTerm('lead'), 'role2': RoleTerm('follow')},
      );
      enrichment = SearchEnrichment.fromDialects([follows]);
      await dances.create(
        _dance(
          id: 'chain',
          title: 'Chain Dance',
          figures: [
            Figure(move: 'swing', params: const {'who': 'role2s', 'beats': 8}),
          ],
        ),
      );
    });

    test(
      '"follows" hits the same dance as "ladies" / "role2s" (active: Larks/Robins)',
      () async {
        final byCanonical = await dances.search(
          const FullTextFilter('role2s'),
          dialect: Dialect.larksRobins,
          enrichment: enrichment,
        );
        final byLegacy = await dances.search(
          const FullTextFilter('ladies'),
          dialect: Dialect.larksRobins,
          enrichment: enrichment,
        );
        final byOwnDialect = await dances.search(
          const FullTextFilter('follows'),
          dialect: Dialect.larksRobins,
          enrichment: enrichment,
        );
        expect(byCanonical, ['chain']);
        expect(byLegacy, ['chain']);
        expect(byOwnDialect, ['chain']);
      },
    );

    test(
      'without enrichment, "follows" does NOT resolve (the old bug)',
      () async {
        // Same active dialect, no union enrichment: "follows" is neither a
        // Larks/Robins term nor a legacy synonym, so it must not match.
        expect(
          await dances.search(
            const FullTextFilter('follows'),
            dialect: Dialect.larksRobins,
          ),
          isEmpty,
        );
        // "ladies" still resolves via the always-on legacy synonyms.
        expect(
          await dances.search(
            const FullTextFilter('ladies'),
            dialect: Dialect.larksRobins,
          ),
          ['chain'],
        );
      },
    );
  });

  group('sort options', () {
    test('title (default) case-insensitive', () async {
      await dances.create(_dance(id: 'b', title: 'banana'));
      await dances.create(_dance(id: 'a', title: 'Apple'));
      await dances.create(_dance(id: 'c', title: 'cherry'));
      expect(await dances.search(const AndFilter([])), ['a', 'b', 'c']);
    });

    test('recentlyAdded by created_at DESC', () async {
      await dances.create(
        _dance(id: 'old', title: 'Old', createdAt: DateTime.utc(2020)),
      );
      await dances.create(
        _dance(id: 'new', title: 'New', createdAt: DateTime.utc(2026)),
      );
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.recentlyAdded,
        ),
        ['new', 'old'],
      );
    });

    test('recentlyEdited by updated_at DESC', () async {
      await dances.create(
        _dance(id: 'old', title: 'Old', updatedAt: DateTime.utc(2020)),
      );
      await dances.create(
        _dance(id: 'new', title: 'New', updatedAt: DateTime.utc(2026)),
      );
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.recentlyEdited,
        ),
        ['new', 'old'],
      );
    });

    test('composedOn chronological, year-only before same-year month, '
        'NULLs last', () async {
      await dances.create(
        _dance(id: 'y1990', title: 'later', composedOn: PartialDate(1990)),
      );
      await dances.create(
        _dance(id: 'y1989', title: 'yearOnly', composedOn: PartialDate(1989)),
      );
      await dances.create(
        _dance(
          id: 'y1989m03',
          title: 'sameYearMonth',
          composedOn: PartialDate(1989, 3),
        ),
      );
      await dances.create(_dance(id: 'none', title: 'noDate'));
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.composedOn),
        ['y1989', 'y1989m03', 'y1990', 'none'],
      );
    });

    test('rating highest-first, unrated last, title tiebreak', () async {
      await dances.create(_dance(id: 'r5b', title: 'Beta', rating: 5));
      await dances.create(_dance(id: 'r5a', title: 'Alpha', rating: 5));
      await dances.create(_dance(id: 'r3', title: 'Gamma', rating: 3));
      await dances.create(_dance(id: 'u2', title: 'Zeta'));
      await dances.create(_dance(id: 'u1', title: 'Delta'));
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.rating),
        // 5s first (title tiebreak Alpha<Beta), then 3, then unrated last
        // (title tiebreak Delta<Zeta).
        ['r5a', 'r5b', 'r3', 'u1', 'u2'],
      );
    });

    test('author by first author name', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'z', name: 'Zoe'));
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'am', name: 'Amy'));
      await dances.create(_dance(id: 'z', title: 'Z dance', authorIds: ['z']));
      await dances.create(_dance(id: 'a', title: 'A dance', authorIds: ['am']));
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.author),
        ['a', 'z'],
      );
    });

    test('author sort breaks ties by title (stable)', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'amy', name: 'Amy'));
      await dances.create(_dance(id: 'b', title: 'Banana', authorIds: ['amy']));
      await dances.create(_dance(id: 'a', title: 'Apple', authorIds: ['amy']));
      await dances.create(_dance(id: 'c', title: 'Cherry', authorIds: ['amy']));
      // Same author for all three: fall back to title order.
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.author),
        ['a', 'b', 'c'],
      );
    });

    test('lastCalled, never-called sort last', () async {
      await dances.create(_dance(id: 'called', title: 'Called'));
      await dances.create(_dance(id: 'never', title: 'Never'));
      await programs.create(
        Program(
          id: 'p1',
          title: 'Event',
          slots: [
            ProgramSlot(
              id: 's1',
              position: 0,
              danceId: 'called',
              performedAt: DateTime.utc(2026, 5),
            ),
          ],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.lastCalled),
        ['called', 'never'],
      );
    });

    test('relevance orders a bare full-text search by bm25', () async {
      await dances.create(_dance(id: 'strong', title: 'swing swing swing'));
      await dances.create(_dance(id: 'weak', title: 'swing once'));
      final result = await dances.search(
        const FullTextFilter('sw'),
        sort: SearchSort.relevance,
      );
      expect(result, containsAll(['strong', 'weak']));
      expect(result.first, 'strong');
    });

    test('long relevance keeps the substring result set', () async {
      await dances.create(_dance(id: 'infix', title: 'Northwing Special'));
      await dances.create(_dance(id: 'other', title: 'Swing Special'));
      final result = await dances.search(
        const FullTextFilter('thwin'),
        sort: SearchSort.relevance,
      );
      expect(result, ['infix']);
    });

    test(
      'title ignoring leading articles files under first real word',
      () async {
        await dances.create(
          _dance(
            id: 'nice',
            title: 'The Nice Combination',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(_dance(id: 'apple', title: 'Apple Blossom'));
        await dances.create(_dance(id: 'zesty', title: 'A Zesty Reel'));
        await dances.create(_dance(id: 'mid', title: 'Midtown'));
        expect(
          await dances.search(
            const AndFilter([]),
            sort: SearchSort.title,
            ignoreLeadingArticles: true,
          ),
          // Keys: apple blossom, midtown, nice combination, zesty reel.
          ['apple', 'mid', 'nice', 'zesty'],
        );
      },
    );

    test(
      'title sort folds accents with or without the articles flag',
      () async {
        await dances.create(_dance(id: 'ecole', title: 'École Reel'));
        await dances.create(_dance(id: 'dog', title: 'Dog Days'));
        await dances.create(_dance(id: 'fox', title: 'Fox Trot'));
        // SQL COLLATE NOCASE alone would file É after Z.
        for (final articles in [false, true]) {
          expect(
            await dances.search(
              const AndFilter([]),
              sort: SearchSort.title,
              ignoreLeadingArticles: articles,
            ),
            ['dog', 'ecole', 'fox'],
            reason: 'ignoreLeadingArticles: $articles',
          );
          expect(
            await dances.search(
              const AndFilter([]),
              sort: SearchSort.title,
              direction: SortDirection.descending,
              ignoreLeadingArticles: articles,
            ),
            ['fox', 'ecole', 'dog'],
            reason: 'descending, ignoreLeadingArticles: $articles',
          );
        }
      },
    );

    test('ASCII-only titles keep the SQL order; an accented title joins '
        'without reordering them', () async {
      // Case, punctuation and surrounding whitespace all differ. The ASCII
      // shortcut returns the SQL order, so the Dart pass must agree with it.
      final titles = {
        'sp': ' Zed',
        'up': 'apple',
        'ca': 'Apple Core',
        'us': 'Apple_Core',
        'pu': 'Apple-Core',
        'tr': 'Banana ',
        'ba': 'Banana',
      };
      for (final e in titles.entries) {
        await dances.create(_dance(id: e.key, title: e.value));
      }
      Future<List<String>> order() =>
          dances.search(const AndFilter([]), sort: SearchSort.title);
      final ascii = await order();
      expect(ascii.first, 'sp', reason: 'leading space sorts first in SQL');
      await dances.create(_dance(id: 'ez', title: 'Éclair'));
      final mixed = await order();
      expect(mixed.where((id) => id != 'ez').toList(), ascii);
    });

    test('author sort folds accents', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'e', name: 'Émile'));
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'd', name: 'Dana'));
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'f', name: 'Fay'));
      await dances.create(_dance(id: 'fd', title: 'One', authorIds: ['f']));
      await dances.create(_dance(id: 'ed', title: 'Two', authorIds: ['e']));
      await dances.create(_dance(id: 'dd', title: 'Three', authorIds: ['d']));
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.author),
        ['dd', 'ed', 'fd'],
      );
    });

    test('title without the flag sorts by literal text', () async {
      await dances.create(_dance(id: 'apple', title: 'The Apple'));
      await dances.create(_dance(id: 'banana', title: 'Banana'));
      // Literal: 'Banana' (B) < 'The Apple' (T).
      expect(await dances.search(const AndFilter([]), sort: SearchSort.title), [
        'banana',
        'apple',
      ]);
      // Ignoring articles: 'apple' < 'banana'.
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.title,
          ignoreLeadingArticles: true,
        ),
        ['apple', 'banana'],
      );
    });

    test(
      'article-ignoring title sort breaks ties by base title order',
      () async {
        await dances.create(_dance(id: 'the', title: 'The Rose'));
        await dances.create(_dance(id: 'bare', title: 'Rose'));
        // Both key to 'rose'; base (literal) title order is 'Rose' < 'The Rose'.
        expect(
          await dances.search(
            const AndFilter([]),
            sort: SearchSort.title,
            ignoreLeadingArticles: true,
          ),
          ['bare', 'the'],
        );
      },
    );

    test("ignoreLeadingArticles sort does not throw above SQLite's "
        'bind-variable limit', () async {
      // 32,767 is the default SQLITE_MAX_VARIABLE_NUMBER (3.32+); go past it.
      const count = 33000;
      // Minimal rows via one recursive-CTE insert. Odd rows carry a leading
      // "The " so the article-ignoring key (the zero-padded number) differs
      // from the literal title order.
      await db.customStatement('''
WITH RECURSIVE seq(n) AS (
  SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < $count
)
INSERT INTO dances (id, title, form, formation_shape, progression, status,
                    created_at, updated_at)
SELECT printf('d%06d', n),
       CASE WHEN n % 2 = 1 THEN 'The ' ELSE '' END || printf('Dance %06d', n),
       'contra', 'dupleImproper', 'single', 'active', 0, 0
FROM seq
''');

      final result = await dances.search(
        const AndFilter([]),
        sort: SearchSort.title,
        ignoreLeadingArticles: true,
      );

      expect(result, [for (var n = 1; n <= count; n++) 'd${_pad6(n)}']);
    });
  });

  group('sort direction (ascending/descending toggle)', () {
    test('title descending reverses A→Z to Z→A', () async {
      await dances.create(_dance(id: 'b', title: 'banana'));
      await dances.create(_dance(id: 'a', title: 'Apple'));
      await dances.create(_dance(id: 'c', title: 'cherry'));
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.title,
          direction: SortDirection.descending,
        ),
        ['c', 'b', 'a'],
      );
    });

    test(
      'recentlyAdded / recentlyEdited break timestamp ties by title',
      () async {
        // Timestamps are stored at one-second precision, so every import batch
        // or restore stamps a whole group with one instant. Without a tiebreak
        // the group's order is whatever SQLite's plan yields; the documented
        // contract is a title tiebreak in both directions.
        final stamp = DateTime.utc(2024, 5, 1, 12, 0, 0);
        for (final t in ['cherry', 'Apple', 'banana']) {
          await dances.create(
            _dance(id: t, title: t, createdAt: stamp, updatedAt: stamp),
          );
        }
        for (final sort in [
          SearchSort.recentlyAdded,
          SearchSort.recentlyEdited,
        ]) {
          for (final dir in SortDirection.values) {
            expect(
              await dances.search(
                const AndFilter([]),
                sort: sort,
                direction: dir,
              ),
              ['Apple', 'banana', 'cherry'],
              reason: '$sort $dir',
            );
          }
        }
      },
    );

    test('recentlyAdded ascending is oldest-first', () async {
      await dances.create(
        _dance(id: 'old', title: 'Old', createdAt: DateTime.utc(2020)),
      );
      await dances.create(
        _dance(id: 'new', title: 'New', createdAt: DateTime.utc(2026)),
      );
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.recentlyAdded,
          direction: SortDirection.ascending,
        ),
        ['old', 'new'],
      );
    });

    test('composedOn descending keeps NULLs last', () async {
      await dances.create(
        _dance(id: 'y1990', title: 'later', composedOn: PartialDate(1990)),
      );
      await dances.create(
        _dance(id: 'y1989', title: 'earlier', composedOn: PartialDate(1989)),
      );
      await dances.create(_dance(id: 'none', title: 'noDate'));
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.composedOn,
          direction: SortDirection.descending,
        ),
        ['y1990', 'y1989', 'none'],
      );
    });

    test('rating ascending keeps unrated last', () async {
      await dances.create(_dance(id: 'r3', title: 'Gamma', rating: 3));
      await dances.create(_dance(id: 'r5', title: 'Alpha', rating: 5));
      await dances.create(_dance(id: 'u', title: 'Zeta'));
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.rating,
          direction: SortDirection.ascending,
        ),
        // Lowest-first among rated, unrated still last.
        ['r3', 'r5', 'u'],
      );
    });

    test('author descending reverses name order (no-author last)', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'z', name: 'Zoe'));
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'am', name: 'Amy'));
      await dances.create(_dance(id: 'z', title: 'Z dance', authorIds: ['z']));
      await dances.create(_dance(id: 'a', title: 'A dance', authorIds: ['am']));
      await dances.create(_dance(id: 'none', title: 'No author'));
      expect(
        await dances.search(
          const AndFilter([]),
          sort: SearchSort.author,
          direction: SortDirection.descending,
        ),
        // Zoe, Amy, then empty-name (no author) last.
        ['z', 'a', 'none'],
      );
    });

    test(
      'lastCalled ascending is oldest-call-first, never-called last',
      () async {
        await dances.create(_dance(id: 'recent', title: 'Recent'));
        await dances.create(_dance(id: 'old', title: 'Old'));
        await dances.create(_dance(id: 'never', title: 'Never'));
        await programs.create(
          Program(
            id: 'p1',
            title: 'Event',
            slots: [
              ProgramSlot(
                id: 's1',
                position: 0,
                danceId: 'recent',
                performedAt: DateTime.utc(2026, 5),
              ),
              ProgramSlot(
                id: 's2',
                position: 1,
                danceId: 'old',
                performedAt: DateTime.utc(2020, 5),
              ),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        expect(
          await dances.search(
            const AndFilter([]),
            sort: SearchSort.lastCalled,
            direction: SortDirection.ascending,
          ),
          ['old', 'recent', 'never'],
        );
      },
    );

    test(
      'title-ignoring-articles descending reverses the keyed order',
      () async {
        await dances.create(_dance(id: 'apple', title: 'Apple Blossom'));
        await dances.create(_dance(id: 'zesty', title: 'A Zesty Reel'));
        await dances.create(_dance(id: 'mid', title: 'Midtown'));
        expect(
          await dances.search(
            const AndFilter([]),
            sort: SearchSort.title,
            direction: SortDirection.descending,
            ignoreLeadingArticles: true,
          ),
          // Keys: apple blossom, midtown, zesty reel → reversed.
          ['zesty', 'mid', 'apple'],
        );
      },
    );
  });

  group('soft-delete exclusion', () {
    test('deleted dances never appear', () async {
      await dances.create(_dance(id: 'a', title: 'A'));
      await dances.create(_dance(id: 'b', title: 'B'));
      await dances.softDelete('b', at: DateTime.utc(2026, 2));
      expect(await dances.search(const AndFilter([])), ['a']);
      expect(await dances.search(FigureFilter.leaf('petronella')), ['a']);
    });
  });

  // #465: the author / last-called post-sorts restrict their aggregate reads to
  // the incoming result ids (chunked `dance_id IN (…)`) instead of scanning the
  // whole collection. These prove the narrowed sort output is byte-for-byte the
  // same order as the whole-collection sort restricted to the same ids, that
  // the chunked merge is correct across a chunk boundary, and (via arg capture)
  // that the aggregate no longer touches ids outside the result set.
  group('result-scoped sort aggregates (#465)', () {
    test(
      'author: narrowed order == whole-collection order for same ids',
      () async {
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'bob', name: 'Bob'));
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'ann', name: 'Ann'));
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'zed', name: 'Zed'));
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'amy', name: 'Amy'));
        // Subset = ECD; decoys = contra. Two subset dances share an author (Ann)
        // to exercise the title tiebreak, and one subset dance has no author.
        await dances.create(
          _dance(
            id: 'e_bob',
            title: 'Beta',
            form: DanceForm.ecd,
            authorIds: ['bob'],
          ),
        );
        await dances.create(
          _dance(
            id: 'e_ann1',
            title: 'Delta',
            form: DanceForm.ecd,
            authorIds: ['ann'],
          ),
        );
        await dances.create(
          _dance(
            id: 'e_ann2',
            title: 'Charlie',
            form: DanceForm.ecd,
            authorIds: ['ann'],
          ),
        );
        await dances.create(
          _dance(id: 'e_none', title: 'Alpha', form: DanceForm.ecd),
        );
        await dances.create(
          _dance(
            id: 'c_zed',
            title: 'Zoo',
            form: DanceForm.contra,
            authorIds: ['zed'],
          ),
        );
        await dances.create(
          _dance(
            id: 'c_amy',
            title: 'Amble',
            form: DanceForm.contra,
            authorIds: ['amy'],
          ),
        );
        const subset = {'e_bob', 'e_ann1', 'e_ann2', 'e_none'};

        for (final dir in SortDirection.values) {
          final full = await dances.search(
            const AndFilter([]),
            sort: SearchSort.author,
            direction: dir,
          );
          final reference = full.where(subset.contains).toList();
          final narrowed = await dances.search(
            const FormFilter(DanceForm.ecd),
            sort: SearchSort.author,
            direction: dir,
          );
          expect(narrowed, reference, reason: 'author $dir');
        }
        // Author-less dance is first ascending, last descending (empty key).
        expect(
          (await dances.search(
            const FormFilter(DanceForm.ecd),
            sort: SearchSort.author,
            direction: SortDirection.ascending,
          )).first,
          'e_none',
        );
        expect(
          (await dances.search(
            const FormFilter(DanceForm.ecd),
            sort: SearchSort.author,
            direction: SortDirection.descending,
          )).last,
          'e_none',
        );
      },
    );

    test(
      'lastCalled: narrowed order == whole-collection order for same ids',
      () async {
        await dances.create(
          _dance(id: 'e_recent', title: 'Recent', form: DanceForm.ecd),
        );
        await dances.create(
          _dance(id: 'e_old', title: 'Old', form: DanceForm.ecd),
        );
        await dances.create(
          _dance(id: 'e_never', title: 'Never', form: DanceForm.ecd),
        );
        await dances.create(
          _dance(id: 'c_mid', title: 'Mid', form: DanceForm.contra),
        );
        await programs.create(
          Program(
            id: 'p1',
            title: 'Event',
            slots: [
              ProgramSlot(
                id: 's1',
                position: 0,
                danceId: 'e_recent',
                performedAt: DateTime.utc(2026, 5),
              ),
              ProgramSlot(
                id: 's2',
                position: 1,
                danceId: 'e_old',
                performedAt: DateTime.utc(2020, 5),
              ),
              ProgramSlot(
                id: 's3',
                position: 2,
                danceId: 'c_mid',
                performedAt: DateTime.utc(2023, 5),
              ),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        const subset = {'e_recent', 'e_old', 'e_never'};

        for (final dir in SortDirection.values) {
          final full = await dances.search(
            const AndFilter([]),
            sort: SearchSort.lastCalled,
            direction: dir,
          );
          final reference = full.where(subset.contains).toList();
          final narrowed = await dances.search(
            const FormFilter(DanceForm.ecd),
            sort: SearchSort.lastCalled,
            direction: dir,
          );
          expect(narrowed, reference, reason: 'lastCalled $dir');
        }
        // Never-called dance is last in both directions.
        for (final dir in SortDirection.values) {
          expect(
            (await dances.search(
              const FormFilter(DanceForm.ecd),
              sort: SearchSort.lastCalled,
              direction: dir,
            )).last,
            'e_never',
            reason: 'never-called last ($dir)',
          );
        }
      },
    );

    test('author sort merges correctly across an id-chunk boundary', () async {
      // 501 dances => two id-chunks (500 + 1). Each dance gets a unique author
      // whose name is the reverse of its title index, so the correct author
      // order is the reverse of the title (base) order — a merge bug that drops
      // the trailing chunk's names would mis-sort those ids to the front.
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'noop', name: 'noop'));
      const total = 501;
      for (var i = 0; i < total; i++) {
        final idx = i.toString().padLeft(3, '0');
        final rev = (total - 1 - i).toString().padLeft(3, '0');
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'a$idx', name: 'A$rev'));
        await dances.create(
          _dance(id: 'd$idx', title: 'D $idx', authorIds: ['a$idx']),
        );
      }
      final expected = [
        for (var i = total - 1; i >= 0; i--) 'd${i.toString().padLeft(3, '0')}',
      ];
      expect(
        await dances.search(const AndFilter([]), sort: SearchSort.author),
        expected,
      );
    });

    test(
      'lastCalled sort merges correctly across an id-chunk boundary',
      () async {
        // 501 dances => two id-chunks; performed_at increases with the title
        // index, so most-recent-first (default) order is the reverse of the base
        // order and spans the chunk boundary.
        const total = 501;
        final slots = <ProgramSlot>[];
        for (var i = 0; i < total; i++) {
          final idx = i.toString().padLeft(3, '0');
          await dances.create(_dance(id: 'd$idx', title: 'D $idx'));
          slots.add(
            ProgramSlot(
              id: 's$idx',
              position: i,
              danceId: 'd$idx',
              performedAt: DateTime.utc(2000).add(Duration(days: i)),
            ),
          );
        }
        await programs.create(
          Program(
            id: 'p1',
            title: 'Event',
            slots: slots,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        final expected = [
          for (var i = total - 1; i >= 0; i--)
            'd${i.toString().padLeft(3, '0')}',
        ];
        expect(
          await dances.search(const AndFilter([]), sort: SearchSort.lastCalled),
          expected,
        );
      },
    );

    test(
      'author aggregate binds only the result ids, not the whole collection',
      () async {
        final capture = AuthorSortArgCapture();
        final countingDb = openCountingTestDatabase(capture);
        addTearDown(countingDb.close);
        final countingDances = DanceRepository(countingDb, contraTaxonomy);
        final countingChoreographers = ChoreographerRepository(countingDb);

        // ignore: unused_result
        await countingChoreographers.upsert(
          Choreographer(id: 'k', name: 'Kay'),
        );
        // Subset (ECD) is what we search; contra decoys must never be scanned.
        await countingDances.create(
          _dance(
            id: 'keep1',
            title: 'K1',
            form: DanceForm.ecd,
            authorIds: ['k'],
          ),
        );
        await countingDances.create(
          _dance(id: 'keep2', title: 'K2', form: DanceForm.ecd),
        );
        await countingDances.create(
          _dance(
            id: 'decoy1',
            title: 'X1',
            form: DanceForm.contra,
            authorIds: ['k'],
          ),
        );
        await countingDances.create(
          _dance(
            id: 'decoy2',
            title: 'X2',
            form: DanceForm.contra,
            authorIds: ['k'],
          ),
        );

        capture.reset();
        final result = await countingDances.search(
          const FormFilter(DanceForm.ecd),
          sort: SearchSort.author,
        );
        expect(result, ['keep2', 'keep1']); // author-less (K2) first, then Kay.
        expect(
          capture.selectCount,
          1,
          reason: 'single chunk for a small subset',
        );
        expect(capture.boundArgs.toSet(), {'keep1', 'keep2'});
        expect(capture.boundArgs, isNot(contains('decoy1')));
        expect(capture.boundArgs, isNot(contains('decoy2')));
      },
    );

    test(
      'lastCalled aggregate binds only the result ids, not the whole collection',
      () async {
        final capture = LastCalledSortArgCapture();
        final countingDb = openCountingTestDatabase(capture);
        addTearDown(countingDb.close);
        final countingDances = DanceRepository(countingDb, contraTaxonomy);
        final countingPrograms = ProgramRepository(countingDb);

        await countingDances.create(
          _dance(id: 'keep_called', title: 'K1', form: DanceForm.ecd),
        );
        await countingDances.create(
          _dance(id: 'keep_never', title: 'K2', form: DanceForm.ecd),
        );
        await countingDances.create(
          _dance(id: 'decoy', title: 'X1', form: DanceForm.contra),
        );
        await countingPrograms.create(
          Program(
            id: 'p1',
            title: 'Event',
            slots: [
              ProgramSlot(
                id: 's1',
                position: 0,
                danceId: 'keep_called',
                performedAt: DateTime.utc(2026, 5),
              ),
              ProgramSlot(
                id: 's2',
                position: 1,
                danceId: 'decoy',
                performedAt: DateTime.utc(2026, 6),
              ),
            ],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );

        capture.reset();
        final result = await countingDances.search(
          const FormFilter(DanceForm.ecd),
          sort: SearchSort.lastCalled,
        );
        expect(result, ['keep_called', 'keep_never']); // never-called last.
        expect(
          capture.selectCount,
          1,
          reason: 'single chunk for a small subset',
        );
        // Both subset ids are bound (the IN clause lists every result id, even
        // the never-called one); the contra decoy is never scanned.
        expect(capture.boundArgs.toSet(), {'keep_called', 'keep_never'});
        expect(capture.boundArgs, isNot(contains('decoy')));
      },
    );
  });

  // Since #1328 a custom-field definition, choreographer or published source
  // may be deleted while the only dance citing it is itself soft-deleted, and
  // that dance may then be restored. Search must not keep matching text the
  // restored dance no longer shows (#1358).
  group('soft-deleted parents contribute nothing to search', () {
    late PublishedSourceRepository sources;
    final t0 = DateTime.utc(2026, 2, 1);
    final t1 = DateTime.utc(2026, 2, 1, 0, 0, 1);
    final t2 = DateTime.utc(2026, 2, 1, 0, 0, 2);

    setUp(() => sources = PublishedSourceRepository(db));

    CustomFieldDef originField() => CustomFieldDef(
      id: 'f',
      key: 'origin',
      label: 'Origin',
      type: CustomFieldType.text,
    );

    /// Creates dance `a` citing a live definition, choreographer and source,
    /// then reaches the state #1328 made possible: the dance is soft-deleted,
    /// all three parents are deleted (each guard counts live dances only), and
    /// the dance is restored.
    Future<CustomFieldDef> seedRestoredWithTombstonedParents() async {
      final def = originField();
      // ignore: unused_result
      await customFieldDefs.upsert(def);
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'c1', name: 'Quillsworth'));
      await sources.upsert(PublishedSource(id: 's1', title: 'Brambleton'));
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
          authorIds: ['c1'],
          customFields: [CustomFieldValue(fieldId: 'f', value: 'Zanzibarreel')],
        ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
      );
      await dances.softDelete('a', at: t0);
      await customFieldDefs.delete('f', at: t0);
      await choreographers.delete('c1', at: t0);
      await sources.delete('s1', at: t0);
      // Without the revival a trash restore now does (B9), so the dance is
      // live under tombstoned parents, as an archive merge or a peer can
      // still leave it.
      await dances.restore('a', at: t1, reviveReferences: false);
      return def;
    }

    test('structured filter ignores a tombstoned definition', () async {
      final def = await seedRestoredWithTombstonedParents();
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, 'Zanzi'),
        ),
        isEmpty,
        reason:
            'the value row survives the tombstone (no FK cascade fires), but '
            'the definition is deleted, so the filter must match nothing — '
            'exactly as getById hides the value',
      );
      expect(
        (await dances.getById('a'))!.customFields,
        isEmpty,
        reason: 'the record and search must agree',
      );

      // Restoring the definition makes it match again: the filter reads
      // liveness, it does not remember the tombstone.
      // ignore: unused_result
      await customFieldDefs.restore('f', at: t2);
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, 'Zanzi'),
        ),
        ['a'],
      );
    });

    test(
      "free text drops a tombstoned definition's value on restore",
      () async {
        await seedRestoredWithTombstonedParents();
        expect(
          await dances.search(const FullTextFilter('Zanzibarreel')),
          isEmpty,
        );
        expect(
          await dances.search(const FullTextFilter('anzibarr')),
          isEmpty,
          reason: 'dance_substring_fts must behave like dance_fts',
        );

        // Restoring the parent and re-saving the dance makes it searchable
        // again — the index follows the write path, it is not a tombstone log.
        // ignore: unused_result
        await customFieldDefs.restore('f', at: t2);
        await dances.update((await dances.getById('a'))!);
        expect(await dances.search(const FullTextFilter('Zanzibarreel')), [
          'a',
        ]);
        expect(await dances.search(const FullTextFilter('anzibarr')), ['a']);
      },
    );

    test("free text drops a tombstoned author's name on restore", () async {
      await seedRestoredWithTombstonedParents();
      expect(await dances.search(const FullTextFilter('Quillsworth')), isEmpty);
      expect(await dances.search(const FullTextFilter('uillswort')), isEmpty);

      // ignore: unused_result
      await choreographers.restore('c1', at: t2);
      await dances.update((await dances.getById('a'))!);
      expect(await dances.search(const FullTextFilter('Quillsworth')), ['a']);
      expect(await dances.search(const FullTextFilter('uillswort')), ['a']);
    });

    test("free text drops a tombstoned source's title on restore", () async {
      await seedRestoredWithTombstonedParents();
      expect(await dances.search(const FullTextFilter('Brambleton')), isEmpty);
      expect(await dances.search(const FullTextFilter('rambleto')), isEmpty);

      await sources.restore('s1', at: t2);
      await dances.update((await dances.getById('a'))!);
      expect(await dances.search(const FullTextFilter('Brambleton')), ['a']);
      expect(await dances.search(const FullTextFilter('rambleto')), ['a']);
    });

    // The three tests above exercise the restore path. These three exercise
    // the *write* path, with no restore involved, and they deliberately build
    // the Dance directly rather than round-tripping it through getById:
    // hydration already drops tombstoned parents, so a dance read back from
    // the database can no longer name one. Routing them through
    // rebuildAllDerived would be worse still — it feeds the assembler a
    // hydrated dance AND live-only prefetch maps, so it is guarded twice and
    // could not fail however the single-write path behaved. On unfixed code a
    // direct save writes all three texts into the index.
    test(
      'a save naming a tombstoned definition writes no custom text',
      () async {
        // ignore: unused_result
        await customFieldDefs.upsert(originField());
        await customFieldDefs.delete('f', at: t0);
        await dances.create(
          _dance(
            id: 'a',
            title: 'A',
            customFields: [
              CustomFieldValue(fieldId: 'f', value: 'Zanzibarreel'),
            ],
          ),
        );
        expect(
          await dances.search(const FullTextFilter('Zanzibarreel')),
          isEmpty,
        );
        expect(await dances.search(const FullTextFilter('anzibarr')), isEmpty);
      },
    );

    test('a save naming a tombstoned author writes no author text', () async {
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'c1', name: 'Quillsworth'));
      await choreographers.delete('c1', at: t0);
      await dances.create(_dance(id: 'a', title: 'A', authorIds: ['c1']));
      expect(await dances.search(const FullTextFilter('Quillsworth')), isEmpty);
      expect(await dances.search(const FullTextFilter('uillswort')), isEmpty);
    });

    test('a save naming a tombstoned source writes no source text', () async {
      await sources.upsert(PublishedSource(id: 's1', title: 'Brambleton'));
      await sources.delete('s1', at: t0);
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
        ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
      );
      expect(await dances.search(const FullTextFilter('Brambleton')), isEmpty);
      expect(await dances.search(const FullTextFilter('rambleto')), isEmpty);
    });

    test('rebuildAllDerived output is unchanged for live parents', () async {
      final def = originField();
      // ignore: unused_result
      await customFieldDefs.upsert(def);
      // ignore: unused_result
      await choreographers.upsert(Choreographer(id: 'c1', name: 'Quillsworth'));
      await sources.upsert(PublishedSource(id: 's1', title: 'Brambleton'));
      await dances.create(
        _dance(
          id: 'a',
          title: 'A',
          authorIds: ['c1'],
          customFields: [CustomFieldValue(fieldId: 'f', value: 'Zanzibarreel')],
        ).copyWith(sourceCitations: [SourceCitation(sourceId: 's1')]),
      );
      const queries = ['Zanzibarreel', 'Quillsworth', 'Brambleton', 'anzibarr'];
      for (final q in queries) {
        expect(await dances.search(FullTextFilter(q)), [
          'a',
        ], reason: 'pre: $q');
      }

      await dances.rebuildAllDerived();

      for (final q in queries) {
        expect(
          await dances.search(FullTextFilter(q)),
          ['a'],
          reason: 'the live-definition prefetch must not change rebuild output',
        );
      }
      expect(
        await dances.search(
          CustomFieldFilter(def, CustomFieldOp.contains, 'Zanzi'),
        ),
        ['a'],
      );
    });
  });

  // parser-6: the query "mad robin" was canonicalised to "mad role2", which
  // never matches a structured mad robin (canonical text "role2s mad robin
  // once"). And a verb "lead" typed under Leads/Follows was canonicalised to
  // "role1", so "lead down" missed the stored custom text that keeps it.
  group('move words that are also role words', () {
    for (final dialect in [null, Dialect.larksRobins, Dialect.leadsFollows]) {
      for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
        test('"mad robin" finds a structured mad robin '
            '(${dialect?.name ?? 'no dialect'}, ${scope.name})', () async {
          await dances.create(
            _dance(
              id: 'a',
              title: 'Robinless',
              figures: [Figure(move: 'mad_robin')],
            ),
          );
          await dances.create(_dance(id: 'b', title: 'Other'));
          expect(
            await dances.search(
              FullTextFilter('mad robin', scope: scope),
              dialect: dialect,
            ),
            ['a'],
          );
        });
      }
    }

    test('"lead down" finds custom text with the verb lead '
        '(Leads/Follows)', () async {
      await dances.create(
        _dance(
          id: 'a',
          title: 'Hall',
          figures: [
            Figure(
              move: 'custom',
              params: const {'text': 'Ones lead down the hall four abreast'},
            ),
          ],
        ),
      );
      await dances.create(_dance(id: 'b', title: 'Other'));
      expect(
        await dances.search(
          const FullTextFilter('lead down', scope: FullTextScope.figure),
          dialect: Dialect.leadsFollows,
        ),
        ['a'],
      );
    });
  });

  group(
    'several words find a dance with them in different fields (FIND-5)',
    () {
      Future<void> seed() async {
        // ignore: unused_result
        await choreographers.upsert(Choreographer(id: 'k', name: 'Bob Kaynor'));
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'r', name: 'Robin Hayden'),
        );
        await dances.create(
          _dance(
            id: 'kaynor-pet',
            title: 'Fiddleheads',
            authorIds: ['k'],
            figures: [
              Figure(move: 'petronella', params: const {'beats': 8}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'kaynor-only',
            title: 'Plainsong',
            authorIds: ['k'],
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'hayden-swing',
            title: 'Quiet Morning',
            authorIds: ['r'],
            figures: [
              Figure(move: 'swing', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'dosido',
            title: 'Neighbourly',
            figures: [
              Figure(move: 'do_si_do', params: const {'beats': 8}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'nice',
            title: 'The Nice Combination',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
      }

      test('an author word and a figure word', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('Kaynor petronella')), [
          'kaynor-pet',
        ]);
      });

      test('word order does not matter', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('combination nice')), [
          'nice',
        ]);
        expect(
          await dances.search(
            const FullTextFilter(
              'combination nice',
              scope: FullTextScope.title,
            ),
          ),
          ['nice'],
        );
      });

      test(
        'a role word and a figure word: the raw branch is per word',
        () async {
          await seed();
          // "Robin" is a role word; only its raw form finds the author, while
          // "swing" is found in the figures.
          expect(
            await dances.search(
              const FullTextFilter('Robin Hayden swing'),
              dialect: Dialect.larksRobins,
            ),
            ['hayden-swing'],
          );
        },
      );

      test('a short word uses the prefix index alongside a long one', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('Kaynor pe')), [
          'kaynor-pet',
        ]);
      });

      test('a move name of several words is matched as that move', () async {
        await seed();
        // "do si do" is a keyword of the move stored as "dosido"; split into
        // words first, "si" would match nothing.
        expect(await dances.search(const FullTextFilter('do si do')), [
          'dosido',
        ]);
      });

      test('a short word of punctuation alone constrains nothing', () async {
        await seed();
        await dances.create(
          _dance(
            id: 'rock',
            title: 'Rock & Roll Reel',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        // "&" has no token for the prefix index, so as a word of its own it
        // would match no row and empty the whole AND.
        expect(await dances.search(const FullTextFilter('Rock & Roll')), [
          'rock',
        ]);
        expect(
          await dances.search(
            const FullTextFilter('Rock - Roll', scope: FullTextScope.title),
          ),
          ['rock'],
        );
        // Alone it still matches nothing, as before.
        expect(await dances.search(const FullTextFilter('&')), isEmpty);
      });

      test('every word must match', () async {
        await seed();
        expect(
          await dances.search(const FullTextFilter('Kaynor swing')),
          isEmpty,
        );
      });
    },
  );

  group(
    "the search bar finds a move by the dialect's name for it (FIND-4)",
    () {
      final buzz = Dialect(name: 'Buzz', moves: const {'swing': 'buzz'});

      Future<void> seed() async {
        await dances.create(
          _dance(
            id: 'swing',
            title: 'Whirl',
            figures: [
              Figure(move: 'swing', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'other',
            title: 'Stillness',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'titled',
            title: 'Buzz Off',
            figures: [
              Figure(move: 'balance', params: const {'beats': 16}),
            ],
          ),
        );
      }

      test('All fields finds the figure and a title with the word', () async {
        await seed();
        expect(
          await dances.search(const FullTextFilter('buzz'), dialect: buzz),
          unorderedEquals(['swing', 'titled']),
        );
      });

      test('Figure finds the figure', () async {
        await seed();
        expect(
          await dances.search(
            const FullTextFilter('buzz', scope: FullTextScope.figure),
            dialect: buzz,
          ),
          ['swing'],
        );
      });

      test('a dialect name that is also a word of other moves still finds '
          'them', () async {
        await dances.create(
          _dance(
            id: 'ring',
            title: 'Circle',
            figures: [
              Figure(move: 'balance_the_ring', params: const {'beats': 4}),
            ],
          ),
        );
        await dances.create(
          _dance(
            id: 'plain-balance',
            title: 'Lines',
            figures: [
              Figure(move: 'balance', params: const {'beats': 4}),
            ],
          ),
        );
        final ringIsBalance = Dialect(
          name: 'Ring',
          moves: const {'balance_the_ring': 'balance'},
        );
        for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
          expect(
            await dances.search(
              FullTextFilter('balance', scope: scope),
              dialect: ringIsBalance,
            ),
            containsAll(['ring', 'plain-balance']),
          );
        }
      });

      test('without the dialect the word is only a word', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('buzz')), ['titled']);
      });
    },
  );

  group(
    'All fields finds the meter, key and interpreters (ADR-006 F3, §9.2)',
    () {
      Future<void> seed() async {
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'sharp', name: 'Cecil Sharp'),
        );
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'playford', name: 'John Playford'),
        );
        await dances.create(
          _dance(
            id: 'hole',
            title: 'Hole in the Wall',
            authorIds: ['playford'],
            form: DanceForm.ecd,
          ).copyWith(
            meter: '3/2',
            musicalKey: 'D minor',
            interpreterIds: ['sharp'],
          ),
        );
        await dances.create(
          _dance(
            id: 'other',
            title: 'Other',
            form: DanceForm.ecd,
          ).copyWith(meter: '6/8', musicalKey: 'G'),
        );
        await dances.create(_dance(id: 'plain', title: 'Plain'));
      }

      test('a meter, a key and an interpreter each find the dance', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('3/2')), ['hole']);
        expect(await dances.search(const FullTextFilter('d minor')), ['hole']);
        expect(await dances.search(const FullTextFilter('Sharp')), ['hole']);
        // Every word must still match somewhere (FIND-5).
        expect(await dances.search(const FullTextFilter('Cecil minor')), [
          'hole',
        ]);
        expect(await dances.search(const FullTextFilter('Sharp 6/8')), isEmpty);
      });

      test('a short word must start a word of the value', () async {
        await seed();
        // "D" starts "D minor"; "8" starts the 8 of "6/8"; "G" is the key.
        expect(
          await dances.search(const FullTextFilter('D')),
          contains('hole'),
        );
        expect(await dances.search(const FullTextFilter('8')), ['other']);
        expect(await dances.search(const FullTextFilter('G')), ['other']);
        // "in" sits inside "minor" but starts no word of it, so it finds only
        // the title with the word "in".
        expect(await dances.search(const FullTextFilter('in')), ['hole']);
        expect(await dances.search(const FullTextFilter('nor')), ['hole']);
        expect(await dances.search(const FullTextFilter('no')), isEmpty);
      });

      test('accents and capitals fold on both sides', () async {
        await seed();
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'emile', name: 'Émile Dupont'),
        );
        await dances.create(
          _dance(
            id: 'emile-dance',
            title: 'Interpreted',
            form: DanceForm.ecd,
          ).copyWith(interpreterIds: ['emile'], musicalKey: 'Ré mineur'),
        );
        await dances.create(
          _dance(
            id: 'plain-emile',
            title: 'Plain name',
            form: DanceForm.ecd,
          ).copyWith(musicalKey: 'Emile key'),
        );
        for (final typed in ['Émile', 'émile', 'Emile', 'emile', 'EMILE']) {
          expect(
            await dances.search(FullTextFilter(typed)),
            unorderedEquals(['emile-dance', 'plain-emile']),
            reason: typed,
          );
        }
        // A short word folds too, and must still start a word.
        expect(await dances.search(const FullTextFilter('em')), [
          'emile-dance',
          'plain-emile',
        ]);
        expect(await dances.search(const FullTextFilter('re')), [
          'emile-dance',
        ]);
        expect(await dances.search(const FullTextFilter('MINEUR')), [
          'emile-dance',
        ]);
        // A decomposed accent (e + U+0301) folds as the composed one does.
        expect(await dances.search(const FullTextFilter('E\u0301mile')), [
          'emile-dance',
          'plain-emile',
        ]);
      });

      test('a meter is found while it is typed', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('3/')), ['hole']);
        expect(await dances.search(const FullTextFilter('6/')), ['other']);
      });

      test('a short word may start with a separator', () async {
        await seed();
        // "/8" names the 8 of "6/8"; "(D" the D of "D minor".
        expect(await dances.search(const FullTextFilter('/8')), ['other']);
        expect(
          await dances.search(const FullTextFilter('(D')),
          contains('hole'),
        );
      });

      test('a word of punctuation alone matches no meter', () async {
        await seed();
        expect(await dances.search(const FullTextFilter('/')), isEmpty);
      });

      test('a deleted interpreter matches nothing', () async {
        await seed();
        await db.customStatement(
          "UPDATE choreographers SET deleted_at = 1 WHERE id = 'sharp'",
        );
        expect(await dances.search(const FullTextFilter('Sharp')), isEmpty);
      });

      test('the Author scope finds authors and interpreters', () async {
        await seed();
        // ignore: unused_result
        await choreographers.upsert(
          Choreographer(id: 'emile', name: 'Émile Dupont'),
        );
        await dances.create(
          _dance(
            id: 'emile-dance',
            title: 'Interpreted',
            form: DanceForm.ecd,
          ).copyWith(interpreterIds: ['emile']),
        );
        Future<List<String>> author(String q) =>
            dances.search(FullTextFilter(q, scope: FullTextScope.author));
        expect(await author('Sharp'), ['hole']);
        expect(await author('Playford'), ['hole']);
        expect(await author('emile'), ['emile-dance']);
        expect(await author('Ce'), ['hole']);
        // A meter or a key is not an author.
        expect(await author('3/2'), isEmpty);
        expect(await author('minor'), isEmpty);
      });

      test('the Meter and Key filters match a whole value, folded', () async {
        await seed();
        await dances.create(
          _dance(
            id: 'spaced',
            title: 'Spaced',
            form: DanceForm.ecd,
          ).copyWith(meter: ' 6/8 ', musicalKey: 'Ré mineur'),
        );
        await dances.create(
          _dance(
            id: 'two-meters',
            title: 'Two meters',
            form: DanceForm.ecd,
          ).copyWith(meter: '6/8 and 9/8'),
        );
        expect(await dances.search(const MeterFilter('6/8')), [
          'other',
          'spaced',
        ]);
        expect(await dances.search(const MeterFilter('3/2')), ['hole']);
        expect(await dances.search(const MeterFilter('3')), isEmpty);
        expect(await dances.search(const MeterFilter('  ')), isEmpty);
        expect(await dances.search(const MusicalKeyFilter('d MINOR')), [
          'hole',
        ]);
        expect(await dances.search(const MusicalKeyFilter('re mineur')), [
          'spaced',
        ]);
        expect(await dances.search(const MusicalKeyFilter('D')), isEmpty);
        // A dance with no meter is never matched, whatever is asked.
        expect(await dances.search(const MeterFilter('')), isEmpty);
        // Whitespace other than a space is trimmed as the chip trims it.
        await dances.create(
          _dance(
            id: 'tabbed',
            title: 'Tabbed',
            form: DanceForm.ecd,
          ).copyWith(meter: '9/8\t', musicalKey: '\u00a0E minor'),
        );
        expect(await dances.search(const MeterFilter('9/8')), ['tabbed']);
        expect(await dances.search(const MusicalKeyFilter('e minor')), [
          'tabbed',
        ]);
        expect(await dances.search(const FullTextFilter('9/8')), [
          'tabbed',
          'two-meters',
        ]);
      });

      test('relevance finds a key and ranks it after scored matches', () async {
        await seed();
        await dances.create(_dance(id: 'g-title', title: 'G Whiz'));
        expect(
          await dances.search(
            const FullTextFilter('G'),
            sort: SearchSort.relevance,
          ),
          ['g-title', 'other'],
        );
      });
    },
  );

  group('an English sequence with untimed steps (ADR-006 §5.5)', () {
    // One span of 32 beats, A1 and A2, holding three steps with no timing of
    // their own: they share it evenly, so the last starts in A2.
    Dance spanDance(DanceForm form) => _dance(
      id: 'span',
      title: 'Span',
      form: form,
      figures: [
        Figure.sequence(
          beats: 32,
          figures: [
            Figure(move: 'ecd_siding'),
            Figure(move: 'ecd_turn_single'),
            Figure(move: 'ecd_cast'),
          ],
        ),
        Figure(move: 'ecd_circle', params: const {'beats': 32}),
      ],
    );

    Future<List<String>> inSection(String move, String section) =>
        dances.search(FigureFilter.leaf(move, section: section));

    test('each step is placed by its share of the span', () async {
      await dances.create(spanDance(DanceForm.ecd));
      expect(await inSection('ecd_siding', 'A1'), ['span']);
      expect(await inSection('ecd_turn_single', 'A1'), ['span']);
      expect(await inSection('ecd_cast', 'A2'), ['span']);
      expect(await inSection('ecd_cast', 'A1'), isEmpty);
    });

    test('a timed step keeps its own count', () async {
      await dances.create(
        _dance(
          id: 'mixed',
          title: 'Mixed',
          form: DanceForm.ecd,
          figures: [
            Figure.sequence(
              beats: 32,
              figures: [
                Figure(move: 'ecd_siding', params: const {'beats': 24}),
                Figure(move: 'ecd_turn_single'),
                Figure(move: 'ecd_cast'),
              ],
            ),
            Figure(move: 'ecd_circle', params: const {'beats': 32}),
          ],
        ),
      );
      // Siding takes 0–24; the others share the last 8 beats, in A2.
      expect(await inSection('ecd_turn_single', 'A2'), ['mixed']);
      expect(await inSection('ecd_cast', 'A2'), ['mixed']);
    });

    test('a contra sequence is placed by its steps as stored', () async {
      await dances.create(spanDance(DanceForm.contra));
      expect(await inSection('ecd_cast', 'A1'), ['span']);
    });

    test("a square's steps share its span as an English dance's do "
        '(ADR-007 Q10)', () async {
      await dances.create(
        _dance(
          id: 'square',
          title: 'Square',
          form: DanceForm.square,
          figures: [
            Figure.sequence(
              beats: 32,
              figures: [
                Figure(move: 'sq_forward_and_back'),
                Figure(move: 'sq_swing'),
                Figure(move: 'sq_promenade'),
              ],
            ),
            Figure(move: 'sq_circle', params: const {'beats': 32}),
          ],
        ),
      );
      expect(await inSection('sq_swing', 'A1'), ['square']);
      expect(await inSection('sq_promenade', 'A2'), ['square']);
      expect(await inSection('sq_promenade', 'A1'), isEmpty);
    });
  });

  // A move keyword rewrites the query to the move's name, so a search finds
  // the structured move. The text a caller typed (a custom line, an
  // unrecognized imported line) is stored as written, so the words as typed
  // must still find it, in a dance of any form: the square calls' keywords
  // ("right and left thru", "docey doe") reach a search over every form, as
  // the app runs it (pre-release audit B-04, B-03).
  group('a move keyword still finds the words as typed', () {
    late DanceRepository everyForm;

    setUp(() async {
      everyForm = DanceRepository(db, shippedTaxonomies.anyForm);
      await everyForm.create(
        _dance(
          id: 'contra-typed',
          title: 'Contra with typed lines',
          figures: [
            Figure(
              move: 'custom',
              params: const {'text': 'Right and left thru with a twist'},
            ),
            Figure(
              move: 'custom',
              params: const {'text': 'Turn by the hand you were given'},
            ),
          ],
        ),
      );
      await everyForm.create(
        _dance(
          id: 'english-typed',
          title: 'English with typed lines',
          form: DanceForm.ecd,
          figures: [
            Figure(
              move: 'custom',
              params: const {'text': 'Docey doe your corner, u turn back'},
            ),
          ],
        ),
      );
      await everyForm.create(
        _dance(
          id: 'square',
          title: 'Square',
          form: DanceForm.square,
          figures: [
            Figure(
              move: 'sq_balance',
              params: const {'who': 'everyone', 'where': 'inTheRing'},
            ),
            Figure(
              move: 'sq_right_left_through',
              params: const {'who': 'heads'},
            ),
          ],
        ),
      );
      await everyForm.create(_dance(id: 'other', title: 'Other'));
    });

    for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
      test('typed contra and English lines (${scope.name})', () async {
        Future<List<String>> find(String q) async =>
            (await everyForm.search(FullTextFilter(q, scope: scope)))..sort();
        expect(await find('turn by the hand'), ['contra-typed']);
        expect(await find('docey doe'), ['english-typed']);
        expect(await find('u turn back'), ['english-typed']);
        // The keyword still finds the structured call as well.
        expect(await find('right and left thru'), ['contra-typed', 'square']);
      });

      test("a square's balance in the ring, by its own words "
          '(${scope.name})', () async {
        Future<List<String>> find(String q) =>
            everyForm.search(FullTextFilter(q, scope: scope));
        expect(await find('in the ring'), ['square']);
        expect(await find('balance in the ring'), ['square']);
      });
    }

    // A phrase kept whole only by an English or square move's name or
    // keyword still matches word by word, as v0.10.0-beta (contra's taxonomy
    // alone) read it; a contra move's name or keyword stays one phrase.
    group('an English or square phrase of several words', () {
      setUp(() async {
        await everyForm.create(
          _dance(
            id: 'apart',
            title: 'Words apart',
            figures: [
              Figure(
                move: 'custom',
                params: const {'text': 'Turn by the right hand'},
              ),
            ],
          ),
        );
        await everyForm.create(
          _dance(
            id: 'spread',
            title: 'Spread out',
            callingNotes: 'Turn as a couple.',
            figures: [
              Figure(
                move: 'custom',
                params: const {'text': 'Pull by the left hand'},
              ),
            ],
          ),
        );
        await everyForm.create(
          _dance(
            id: 'neighbors-turn',
            title: 'Neighbors turn',
            figures: [
              Figure(
                move: 'custom',
                params: const {'text': 'Neighbors turn by the right hand'},
              ),
            ],
          ),
        );
        await everyForm.create(
          _dance(
            id: 'cast-aside',
            title: 'Aside',
            figures: [
              Figure(
                move: 'custom',
                params: const {'text': 'Hand them back, then cast'},
              ),
            ],
          ),
        );
        await everyForm.create(
          _dance(
            id: 'do-a-si',
            title: 'Steps',
            figures: [
              Figure(
                move: 'custom',
                params: const {'text': 'Do a si step and stop'},
              ),
            ],
          ),
        );
      });

      Future<List<String>> find(String q, FullTextScope scope) async =>
          (await everyForm.search(FullTextFilter(q, scope: scope)))..sort();

      test('matches its words apart in the figures', () async {
        for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
          expect(await find('turn by the hand', scope), [
            'apart',
            'contra-typed',
            'neighbors-turn',
            if (scope == FullTextScope.omni) 'spread',
          ], reason: scope.name);
        }
      });

      test('matches its words spread across notes and figures', () async {
        expect(
          await find('turn by the hand', FullTextScope.omni),
          contains('spread'),
        );
      });

      test('"hand turn", a name only English and square moves have, finds '
          'its words apart', () async {
        for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
          expect(
            await find('hand turn', scope),
            contains('neighbors-turn'),
            reason: scope.name,
          );
        }
      });

      test('"hand cast", a contra name added since v0.10.0-beta, still '
          'counts as one phrase', () async {
        for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
          expect(
            await find('hand cast', scope),
            isNot(contains('cast-aside')),
            reason: scope.name,
          );
        }
      });

      test('"do si do", a contra keyword, still counts as one word', () async {
        for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
          expect(await find('do si do', scope), isEmpty, reason: scope.name);
        }
      });
    });

    // The English and square moves add meanings to a search over every form;
    // they take none away. Over the same library, every dance contra's
    // taxonomy alone finds (as v0.10.0-beta searched), a search over every
    // form finds too.
    test('finds every dance a contra-only search finds', () async {
      await everyForm.create(
        _dance(
          id: 'typed-u-turn',
          title: 'Typed',
          callingNotes: 'U turn back to place and back up.',
        ),
      );
      final contraOnly = DanceRepository(db, contraTaxonomy);
      for (final q in [
        'u turn back to back',
        'turn by the hand',
        'right and left thru',
        'docey doe',
        'balance in the ring',
        'hand turn',
        'turn by the right hand',
        'back to back',
      ]) {
        for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
          final before = await contraOnly.search(
            FullTextFilter(q, scope: scope),
          );
          // Each query finds something with contra alone, so the check
          // below can fail.
          if (scope == FullTextScope.omni) {
            expect(before, isNotEmpty, reason: '"$q" with contra alone');
          }
          final now = await everyForm.search(FullTextFilter(q, scope: scope));
          expect(now, containsAll(before), reason: '"$q" (${scope.name})');
        }
      }
    });

    // "allemande right" is a square call's name and "right left through" is
    // contra's, so they cross. The stretch matches as it reads now or as
    // contra alone split it ("allemande", "right left through"), and no
    // looser: a line with all four words but neither phrase, which contra
    // alone does not find, matches neither.
    test('a square name that crosses a contra phrase matches either split, '
        'and no looser', () async {
      await everyForm.create(
        _dance(
          id: 'crossing',
          title: 'Crossing',
          figures: [
            Figure(
              move: 'custom',
              params: const {'text': 'Allemande left, then right left through'},
            ),
          ],
        ),
      );
      await everyForm.create(
        _dance(
          id: 'neither',
          title: 'Neither',
          figures: [
            Figure(
              move: 'custom',
              params: const {'text': 'Allemande left, go right, then through'},
            ),
          ],
        ),
      );
      for (final scope in [FullTextScope.omni, FullTextScope.figure]) {
        expect(
          await everyForm.search(
            FullTextFilter('allemande right left through', scope: scope),
          ),
          ['crossing'],
          reason: scope.name,
        );
      }
    });

    test('searchText finds the words as typed', () async {
      expect(await everyForm.searchText('docey doe'), ['english-typed']);
      expect(await everyForm.searchText('balance in the ring'), ['square']);
    });
  });
}
