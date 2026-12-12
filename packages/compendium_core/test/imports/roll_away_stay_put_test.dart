import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';
import '../storage/test_database.dart';

/// #2736 (taxonomy v41): a roll away says whether the guiding dancer
/// sidesteps across (`halfSashay`, now on by default) or stays put, and where
/// the rolled dancer goes (`where`).
void main() {
  final renderer = FigureRenderer(contraTaxonomy);
  final larks = Dialect.larksRobins;

  Figure rollAway([Map<String, Object?> params = const {}]) =>
      testFigure(move: 'roll_away', params: params);

  group('taxonomy', () {
    final def = contraTaxonomy.resolve('roll_away')!;

    test('halfSashay defaults on (decision 1)', () {
      expect(def.params['halfSashay']!.defaultValue, isTrue);
      expect(
        contraTaxonomy.effectiveParams(Figure(move: 'roll_away')),
        containsPair('halfSashay', true),
      );
    });

    test('where is across, along or diagonally, unstated by default', () {
      final where = def.params['where']!;
      expect(where.defaultValue, ParamVocab.unspecified);
      expect(where.choices, [
        'across',
        'along',
        'diagonally',
        ParamVocab.unspecified,
      ]);
    });
  });

  group('canonical text', () {
    test('a figure that states no where keeps the text it had before v41', () {
      // Before v41 the template was `{who} {move} {whom}` and halfSashay was
      // in no template, so this is the text every stored row was indexed
      // with: no rebuild is needed.
      for (final who in ['role1s', 'role2s', 'neighbors', 'ones']) {
        for (final whom in ['partners', 'neighbors', 'role2s']) {
          for (final half in [null, true, false]) {
            final f = rollAway({'who': who, 'whom': whom, 'halfSashay': ?half});
            expect(renderer.renderCanonical(f), '$who roll away $whom');
            expect(
              renderer.renderCanonical(
                rollAway({...f.params, 'where': ParamVocab.unspecified}),
              ),
              '$who roll away $whom',
            );
          }
        }
      }
    });

    test('a stated where reaches canonical text as its raw token', () {
      for (final where in ['across', 'along', 'diagonally']) {
        expect(
          renderer.renderCanonical(rollAway({'where': where})),
          'role1s roll away partners $where',
        );
      }
    });
  });

  group('display', () {
    test('a half sashay says so, as ContraDB does', () {
      expect(
        renderer.render(rollAway(), larks),
        'larks roll away partner with a half sashay',
      );
      expect(
        renderer.render(rollAway({'where': 'along'}), larks),
        'larks roll away partner along with a half sashay',
      );
    });

    test("the maintainer's stay-put example", () {
      expect(
        renderer.render(
          rollAway({'halfSashay': false, 'where': 'diagonally'}),
          larks,
        ),
        'larks roll away partner diagonally across, larks stay put',
      );
      expect(
        renderer.render(
          rollAway({'who': 'role2s', 'halfSashay': false}),
          larks,
        ),
        'robins roll away partner, robins stay put',
      );
    });

    test('an unstated where reads nothing', () {
      expect(
        renderer.render(rollAway({'halfSashay': false}), larks),
        'larks roll away partner, larks stay put',
      );
    });

    test('the verbose (modifier) form reads "rolling away … staying put"', () {
      Figure modifier(Figure roll) => Figure.modifier(
        figures: [
          Figure(move: 'swing'),
          roll,
        ],
        beats: 8,
      );
      expect(
        renderer.renderSummary(
          modifier(rollAway({'halfSashay': false, 'where': 'across'})),
          larks,
        ),
        'partner swing, larks rolling away partner across, larks staying put',
      );
      expect(
        renderer.renderSummary(modifier(rollAway()), larks),
        'partner swing, larks rolling away partner with a half sashay',
      );
    });
  });

  group('free-text read-back', () {
    Figure single(String line) {
      final figures = parseFreeTextFigureEntry(line, dialect: larks);
      expect(figures, hasLength(1), reason: line);
      return figures.single;
    }

    test('every where and both flag values read back from the display', () {
      for (final where in [...rollAwayWheres]) {
        for (final half in [true, false]) {
          for (final who in ['role1s', 'role2s']) {
            final figure = rollAway({
              'who': who,
              'where': where,
              'halfSashay': half,
            });
            final text = renderer.render(figure, larks);
            final read = single(text);
            expect(read.move, 'roll_away', reason: text);
            expect(renderer.render(read, larks), text, reason: text);
            expect(
              contraTaxonomy.effectiveParams(read)['halfSashay'],
              half,
              reason: text,
            );
          }
        }
      }
    });

    test('the canonical text reads back too', () {
      final f = single('role1s roll away partners diagonally');
      expect(f.params['where'], 'diagonally');
      expect(f.params.containsKey('halfSashay'), isFalse);
    });

    test('"stay put" names who when the line does not', () {
      final f = single('Neighbor roll away, robins stay put');
      expect(f.params['who'], 'role2s');
      expect(f.params['whom'], 'neighbors');
      expect(f.params['halfSashay'], isFalse);
      expect(f.assumedSubject, isFalse);
    });

    test('a stayer that is not the roller is not read as stay put', () {
      // The words are kept as a note on the roll away, as any trailing words
      // the reader cannot place are.
      final f = single('larks roll away partner, robins stay put');
      expect(f.move, 'roll_away');
      expect(f.params.containsKey('halfSashay'), isFalse);
      expect(f.note, contains('stay put'));
    });

    test('a stayer that is whom it rolls away is not read as stay put', () {
      // #1975: neighbors do not roll one another away.
      // The line is kept whole as custom text rather than read wrongly.
      final f = single('neighbor roll away, neighbors stay put');
      expect(f.isCustom, isTrue);
    });

    test('the modifier line\'s "staying put" reads as stay put', () {
      final f = single('larks roll away partner across, larks staying put');
      expect(f.params['halfSashay'], isFalse);
      expect(f.params['where'], 'across');
    });
  });

  group("Caller's Box (decision 3)", () {
    Future<List<Figure>> import(List<String> lines) async {
      final adapter = CallersBoxAdapter();
      final payload = jsonEncode({
        'ID': '1',
        'Name': 'Test Dance',
        'Permission': 'full',
        'phrases': [
          {'name': 'A1', 'figures': lines},
        ],
      });
      final discovered = await adapter.discover(
        ImportRequest(payload: payload),
      );
      final raw = await adapter.fetch(discovered.single);
      return figuresOf(adapter.parse(raw).dance);
    }

    test("La Grande Voyage's B1 and B2, verbatim", () async {
      final figures = await import([
        '(4) Balance ring [with N3]',
        '(4) Partner roll away (W roll R, M stay put)',
        '(4) Balance ring [with N3]',
        '(4) Partner roll away (M roll R, W stay put)',
        '(4) Balance ring [with N3]',
        '(4) Partner roll away (W roll R, M stay put)',
        '(8) Partner swing',
      ]);
      final rolls = figures.where((f) => f.move == 'roll_away').toList();
      expect(rolls.map((f) => f.params['who']), ['role1s', 'role2s', 'role1s']);
      expect(rolls.map((f) => f.params['whom']), [
        'partners',
        'partners',
        'partners',
      ]);
      expect(rolls.map((f) => f.params['halfSashay']), [false, false, false]);
      expect(rolls.map((f) => f.assumedSubject), [false, false, false]);
      expect(figures.where((f) => f.isCustom), isEmpty);
    });

    test(
      "Roiling Rolls' A2 and B2, verbatim: both kinds in one dance",
      () async {
        final figures = await import([
          '(4) Partner roll away (W roll R, M stay put)',
          '(4) Partner roll away (M roll R, W side-step L)',
          '(4) Partner roll away (M roll R, W stay put)',
        ]);
        expect(figures.map((f) => f.move), everyElement('roll_away'));
        expect(figures.map((f) => f.params['who']), [
          'role1s',
          'role2s',
          'role2s',
        ]);
        expect(
          figures.map((f) => contraTaxonomy.effectiveParams(f)['halfSashay']),
          [false, true, false],
        );
        // A side-step clause keeps today's reading: no flag is stored.
        expect(figures[1].params.containsKey('halfSashay'), isFalse);
      },
    );

    test('"stays put" reads as "stay put"', () async {
      final figures = await import([
        '(4) Partner roll away (W roll R, M stays put)',
      ]);
      expect(figures.single.params['who'], 'role1s');
      expect(figures.single.params['halfSashay'], isFalse);
    });

    test('an imported stay-put roll away survives a save and a load', () async {
      final figures = await import([
        '(4) Partner roll away (M roll R, W stay put)',
      ]);
      expect(figureFromJson(figureToJson(figures.single)), figures.single);
    });

    test("Cascade Rollaway's A1 and the fourth sibling", () async {
      final figures = await import([
        '(4) Partner roll away (W roll L, M stay put)',
        '(4) Partner roll away (M roll L, W stay put)',
      ]);
      expect(figures.map((f) => f.params['who']), ['role1s', 'role2s']);
      expect(figures.map((f) => f.params['halfSashay']), [false, false]);
    });
  });

  group('ContraDB never imports halfSashay false (decision 2)', () {
    Future<StructuredDraft> import(List<Object?> params) async {
      final adapter = ContraDbAdapter();
      final payload = jsonEncode({
        'id': 1,
        'title': 'Test Dance',
        'figures_json': [
          {'move': 'roll away', 'parameter_values': params},
        ],
      });
      final discovered = await adapter.discover(
        ImportRequest(payload: payload),
      );
      final raw = await adapter.fetch(discovered.single);
      return adapter.parse(raw);
    }

    test('half_sashay false reads as the default half sashay', () async {
      final draft = await import(['gentlespoons', 'partners', false, 4]);
      final f = figuresOf(draft.dance).single;
      expect(f.move, 'roll_away');
      expect(f.params.containsKey('halfSashay'), isFalse);
      expect(contraTaxonomy.effectiveParams(f)['halfSashay'], isTrue);
      expect(
        draft.issues.where((i) => i.code == 'contradb_param_unmapped'),
        isEmpty,
      );
    });

    test('half_sashay true stays true', () async {
      final draft = await import(['gentlespoons', 'partners', true, 4]);
      expect(figuresOf(draft.dance).single.params['halfSashay'], isTrue);
    });

    test('the rendered "with a half sashay" is read, not kept as a note', () {
      final f = parseFigureLine(
        'gentlespoons roll away ladles with a half sashay',
        frontEnd: contraDbHtmlFigureFrontEnd,
      )!;
      expect(f.move, 'roll_away');
      expect(f.params['halfSashay'], isTrue);
      expect(f.note, isNull);
    });
  });

  group('the ECD twin keeps the meaning', () {
    test('an unstated flag is a half sashay there too', () {
      final twin = ecdTwinOfContraMove(rollAway({'who': 'role1s'}))!;
      expect(twin.move, 'ecd_rollaway');
      expect(twin.params['halfSashay'], isTrue);
    });

    test('a stated along or across carries', () {
      final twin = ecdTwinOfContraMove(rollAway({'where': 'along'}))!;
      expect(twin.params['where'], 'along');
    });

    test('stay put and diagonally have no twin of the same meaning', () {
      expect(ecdTwinOfContraMove(rollAway({'halfSashay': false})), isNull);
      expect(ecdTwinOfContraMove(rollAway({'where': 'diagonally'})), isNull);
    });
  });

  group('stored before v41 (decision 1; the maintainer chose a rewrite)', () {
    const v40Bytes =
        '[{"schemaVersion":1,"move":"roll_away","params":{"who":"role1s",'
        '"whom":"partners","halfSashay":false,"beats":4}}]';

    test('a false written before v41 decodes as a half sashay', () {
      // Every roll away the v40 editor or ContraDB importer stored.
      final f = decodeFigures(v40Bytes).single;
      expect(f.params.containsKey('halfSashay'), isFalse);
      expect(
        renderer.render(f, larks),
        'larks roll away partner with a half sashay',
      );
    });

    test('a v41 stay-put roll away is written with its marker', () {
      for (final where in [null, 'along']) {
        final f = rollAway({'halfSashay': false, 'where': ?where});
        final json = figureToJson(f);
        expect(json['params'], containsPair(rollAwayStaysPutMarker, true));
        final back = figureFromJson(json);
        expect(back, f, reason: 'the marker never reaches memory');
        expect(renderer.render(back, larks), renderer.render(f, larks));
      }
      // Only a stay put carries it, whatever a figure in memory holds.
      final stray = invalidTestFigure(
        move: 'roll_away',
        params: {'halfSashay': true, rollAwayStaysPutMarker: true},
        reason: 'a stray marker in memory, which encoding must not write',
      );
      expect(
        (figureToJson(stray)['params'] as Map).containsKey(
          rollAwayStaysPutMarker,
        ),
        isFalse,
      );
    });

    test('a roll away that states no where stores none, as v40 needs', () {
      // A build before v41 knows no `where`, and its validateFigure rejects
      // the key: a synced shorthand holding the figure would be dropped.
      final entry = contraTaxonomy.entryParams('roll_away');
      expect(entry.containsKey('where'), isFalse);
      for (final flag in [true, null]) {
        final json = figureToJson(
          rollAway({'halfSashay': ?flag, 'where': ParamVocab.unspecified}),
        );
        expect(
          (json['params'] as Map?)?.containsKey('where') ?? false,
          isFalse,
        );
      }
      expect(
        figureToJson(rollAway({'where': 'along'}))['params'],
        containsPair('where', 'along'),
      );
    });

    test('a v40 peer turning the flag off reads back as the old default', () {
      // A v41 half sashay, edited on v40 (where `false` is the ordinary roll
      // away, and an unknown param such as `where` is saved untouched), comes
      // back without the stay-put marker and decodes as a half sashay.
      for (final where in [null, 'along', 'diagonally']) {
        final v41 = figureToJson(
          rollAway({
            ...contraTaxonomy.entryParams('roll_away'),
            'where': ?where,
          }),
        );
        final edited = {
          ...v41,
          'params': {...(v41['params'] as Map), 'halfSashay': false},
        };
        final back = decodeFigures(jsonEncode([edited])).single;
        expect(back.params.containsKey('halfSashay'), isFalse, reason: where);
        expect(back.params['where'], where ?? isNull);
      }
    });

    test('a v40 peer saving a v41 stay put untouched keeps it', () {
      final v41 = figureToJson(
        rollAway({'halfSashay': false, 'where': 'along'}),
      );
      final back = decodeFigures(jsonEncode([v41])).single;
      expect(back.params['halfSashay'], isFalse);
    });

    test('inside a container too', () {
      final modifier = Figure.modifier(
        figures: [
          testFigure(move: 'swing'),
          rollAway({'halfSashay': false}),
        ],
        beats: 8,
      );
      final back = decodeFigures(encodeFigures([modifier])).single;
      expect(back.subFigures.last.params['halfSashay'], isFalse);
      final v40 = jsonDecode(encodeFigures([modifier])) as List;
      (((((v40.single as Map)['params'] as Map)['figures'] as List).last
                  as Map)['params']
              as Map)
          .remove(rollAwayStaysPutMarker);
      expect(hasPreV41RollAwayHalfSashay(v40), isTrue);
      expect(
        decodeFigures(
          jsonEncode(v40),
        ).single.subFigures.last.params.containsKey('halfSashay'),
        isFalse,
      );
    });
  });

  group('a dialect wording written for the plain roll away', () {
    final dialect = Dialect(
      name: 'Custom',
      roles: Dialect.larksRobins.roles,
      moveWordings: const {'roll_away': '{who} roll {whom} away'},
    );

    test('is used for a half sashay', () {
      expect(renderer.render(rollAway(), dialect), 'larks roll partner away');
    });

    test('gives way to the default line when the guide stays put', () {
      expect(
        renderer.render(rollAway({'halfSashay': false}), dialect),
        'larks roll away partner, larks stay put',
      );
    });

    test('is used when it says who stays put', () {
      final saysIt = Dialect(
        name: 'Custom',
        roles: Dialect.larksRobins.roles,
        moveWordings: const {
          'roll_away': '{who} roll {whom} away[, {stayPut}]',
        },
      );
      expect(
        renderer.render(rollAway({'halfSashay': false}), saysIt),
        'larks roll partner away, larks stay put',
      );
    });
  });

  group('search', () {
    late CompendiumDatabase db;
    late DanceRepository dances;

    setUp(() {
      db = openTestDatabase();
      dances = DanceRepository(db, contraTaxonomy);
    });
    tearDown(() => db.close());

    Dance dance(String id, Map<String, Object?> params) {
      final now = DateTime.utc(2026, 1, 1);
      return Dance(
        id: id,
        // A title of its own: no word of it may match the search.
        title: 'Dance ${id.length}',
        formation: const Formation(FormationShape.dupleImproper),
        figures: [testFigure(move: 'roll_away', params: params)],
        createdAt: now,
        updatedAt: now,
      );
    }

    test('"roll away along" finds a roll away along the set', () async {
      await dances.create(dance('a', {'where': 'along'}));
      await dances.create(dance('bb', {'where': 'across'}));
      await dances.create(dance('ccc', const {}));
      expect(await dances.searchText('roll away along'), ['a']);
      expect(await dances.searchText('roll away diagonally'), isEmpty);
    });

    test(
      'a half sashay search finds a roll away that leaves the flag out',
      () async {
        // The index stores only what a figure states; a roll away that leaves
        // `halfSashay` out means the default, a half sashay.
        await dances.create(dance('a', const {}));
        await dances.create(dance('bb', {'halfSashay': true}));
        await dances.create(dance('ccc', {'halfSashay': false}));
        Future<List<String>> find(bool flag) async => (await dances.search(
          FigureFilter(FigureLeaf('roll_away', params: {'halfSashay': flag})),
        ))..sort();
        expect(await find(true), ['a', 'bb']);
        expect(await find(false), ['ccc']);
        expect(
          await dances.search(
            FigureFilter(
              FigureNot(FigureLeaf('roll_away', params: {'halfSashay': true})),
            ),
          ),
          ['ccc'],
        );
      },
    );

    test('an unset flag searches as the line reads it', () async {
      // A box circulate shows "balance &" while its balance is unset (a
      // ratified exception to the flag's false default), so a search for a
      // balanced one finds it.
      Dance box(String id, Map<String, Object?> params) => Dance(
        id: id,
        title: 'Dance ${id.length}',
        formation: const Formation(FormationShape.dupleImproper),
        figures: [testFigure(move: 'box_circulate', params: params)],
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      await dances.create(box('a', const {'beats': 8}));
      await dances.create(box('bb', const {'balance': false, 'beats': 4}));
      Future<List<String>> find(bool flag) => dances.search(
        FigureFilter(FigureLeaf('box_circulate', params: {'balance': flag})),
      );
      expect(await find(true), ['a']);
      expect(await find(false), ['bb']);
      expect(
        renderer.renderSummary(
          testFigure(move: 'box_circulate', params: const {'beats': 8}),
          larks,
        ),
        startsWith('balance'),
      );
    });
  });
}
