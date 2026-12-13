import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:test/test.dart';

import '../figures_support.dart';
import '../storage/test_database.dart';

/// ECD taxonomy v2 (#2861, ADR-006 §6.1, §9.7): an end facing built from a
/// selector (`facingDancer` with `endFacingWhom`), a `custom` facing with its
/// own words, `endFacing` on every movement that takes a destination, a
/// `face` step of its own, and the turn single's old facing note moved into
/// the params.

final Taxonomy _ecd = shippedTaxonomies.forForm(DanceForm.ecd);
final FigureRenderer _renderer = FigureRenderer(shippedTaxonomies.anyForm);

String _show(Figure f, [Dialect? dialect]) =>
    _renderer.render(f, dialect ?? Dialect.canonical);

Figure _fig(String move, Map<String, Object?> params) =>
    testFigure(move: move, params: params);

List<Figure> _typed(String line) => parseFreeTextFigureEntry(
  line,
  taxonomy: _ecd,
  formationShape: FormationShape.dupleMinor,
);

Figure _one(String line) {
  final figures = _typed(line);
  expect(figures, hasLength(1), reason: line);
  return figures.single;
}

/// [params] after the editor changes [key] to [value] on an ECD [move].
Map<String, Object?> _change(
  String move,
  Map<String, Object?> params,
  String key,
  Object? value,
) {
  final out = Map<String, Object?>.of(params);
  applyParamChange(
    _ecd,
    move: move,
    params: out,
    key: key,
    value: value,
    beatsTouched: false,
    aggressiveBeats: false,
  );
  return out..remove('beats');
}

/// The ECD movements that take a destination, without the `ecd_` prefix.
Iterable<MoveDef> get _travelling => _ecd.moves.values.where(
  (d) => d.id.startsWith('ecd_') && d.params.containsKey('destination'),
);

void main() {
  group('the registry', () {
    test('every movement that takes a destination takes an end facing', () {
      final travelling = _travelling.toList();
      // 46 movements in v2: the 7 that held endFacing in v1 and 39 more,
      // the hey for five (#2873) among them.
      expect(travelling, hasLength(46));
      for (final def in travelling) {
        for (final key in [
          'endFacing',
          ecdEndFacingWhomParam,
          ecdEndFacingTextParam,
        ]) {
          expect(def.params.containsKey(key), isTrue, reason: '${def.id} $key');
        }
        expect(def.params['endFacing']!.choices, ecdEndFacings);
        expect(def.renderTemplate, contains('{endFacing}'), reason: def.id);
      }
      expect(ecdEndFacingV1Moves.every(_ecd.moves.containsKey), isTrue);
    });

    test('the values: four directions, a dancer faced, custom', () {
      expect(ecdEndFacings, [
        'up',
        'down',
        'in',
        'out',
        'facingDancer',
        'custom',
        ParamVocab.unspecified,
      ]);
      final whom = _ecd.resolve('ecd_cross')!.params[ecdEndFacingWhomParam]!;
      expect(whom.kind, ParamKind.dancerSet);
      expect(whom.choices, ecdSelectors);
    });

    test('a face step: who, the facing, two beats, `up` on entry', () {
      final def = _ecd.resolve('ecd_face')!;
      expect(def.params.keys, [
        'who',
        'endFacing',
        ecdEndFacingWhomParam,
        ecdEndFacingTextParam,
        'beats',
      ]);
      expect(def.params['beats']!.defaultValue, 2);
      expect(def.params['endFacing']!.defaultValue, ParamVocab.unspecified);
      expect(_ecd.entryParams('ecd_face')['endFacing'], 'up');
      expect(def.params.containsKey('destination'), isFalse);
    });
  });

  group('display', () {
    test('a dancer faced reads as the dialect names them', () {
      expect(
        _show(
          _fig('ecd_two_hand_turn', {
            'who': ['partners'],
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'firstCorners',
          }),
        ),
        'partner two-hand turn and face first corners',
      );
      expect(
        _show(
          _fig('ecd_dolphin_hey', {
            'who': ['ones'],
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'partners',
          }),
        ),
        'dolphin hey: ones, end facing partner',
      );
      expect(
        _show(
          _fig('ecd_gate', {
            'who': ['ones'],
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'neighbors',
          }),
        ),
        'ones gate to face neighbor',
      );
    });

    test('a custom facing reads as its words, trimmed', () {
      expect(
        _show(
          _fig('ecd_lead', {
            'who': ['ones'],
            'where': 'up',
            'endFacing': ecdEndFacingCustom,
            ecdEndFacingTextParam: '  the music ',
          }),
        ),
        'ones lead up and face the music',
      );
    });

    // Mutation caught: a renderer that shows the value's own name
    // ("facing dancer", "custom") until it says whom or what.
    test('a dancer or words not yet given read as nothing', () {
      for (final params in <Map<String, Object?>>[
        {'endFacing': ecdEndFacingDancer},
        {'endFacing': ecdEndFacingCustom},
        {'endFacing': ecdEndFacingCustom, ecdEndFacingTextParam: '  '},
      ]) {
        expect(
          _show(
            _fig('ecd_cross', {
              'who': ['partners'],
              ...params,
            }),
          ),
          'partner cross',
          reason: '$params',
        );
      }
    });

    test('a movement that gained endFacing in v2 shows it', () {
      expect(
        _show(
          _fig('ecd_cast', {
            'who': ['ones'],
            'direction': 'down',
            'destination': 'secondPlace',
            'endFacing': 'out',
          }),
        ),
        'ones cast down to second place and face out',
      );
      expect(
        _show(
          _fig('ecd_turn_single', {
            'who': ['partners'],
            'shoulder': 'right',
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'partners',
          }),
        ),
        'partner turn single right and face partner',
      );
      expect(
        _show(
          _fig('ecd_back_to_back', {
            'who': ['ones'],
            'endFacing': 'up',
            'destination': 'lineOfFour',
          }),
        ),
        'ones back-to-back and face up, into a line of four',
      );
      // A turn single's facing follows its destination, as a cast's does.
      final single = _fig('ecd_turn_single', {
        'who': ['partners'],
        'shoulder': 'right',
        'destination': 'place',
        'endFacing': 'in',
      });
      expect(
        _show(single),
        'partner turn single right back to place and face in',
      );
      final back = _one(_show(single));
      expect(back.move, 'ecd_turn_single');
      expect(back.params['destination'], 'place');
      expect(back.params['endFacing'], 'in');
    });

    test('a face step', () {
      expect(
        _show(
          _fig('ecd_face', {
            'who': ['everyone'],
            'endFacing': 'up',
          }),
        ),
        'everyone face up',
      );
      expect(
        _show(
          _fig('ecd_face', {
            'who': ['partners'],
            'endFacing': ecdEndFacingDancer,
            ecdEndFacingWhomParam: 'firstCorners',
          }),
        ),
        'partner face first corners',
      );
    });

    // Byte stability: a figure stored before v2 states no end facing on
    // the 35 movements that gained one, and the slot reads as nothing, so
    // its line, its canonical text and its snippet key are what they were.
    // Each triple is what `origin/main` gave before the change (ca9da661).
    test('a figure stating no end facing reads and keys as before', () {
      for (final (move, params, canonical, display, key)
          in <(String, Map<String, Object?>, String, String, String)>[
            (
              'ecd_back_to_back',
              {
                'who': ['ones'],
              },
              'ones back-to-back',
              'ones back-to-back',
              'ecd_back_to_back(destination=unspecified,shoulder=unspecified,'
                  'travel=unspecified,where=unspecified,who=ones)',
            ),
            (
              'ecd_box_the_gnat',
              {
                'who': ['ones'],
                'destination': 'lineOfFour',
              },
              'ones box the gnat, into a line of four',
              'ones box the gnat, into a line of four',
              'ecd_box_the_gnat(balance=false,destination=lineoffour,who=ones)',
            ),
            (
              'ecd_cast',
              {
                'who': ['partners'],
                'destination': 'place',
              },
              'partners cast back to place',
              'partner cast back to place',
              'ecd_cast(destination=place,direction=unspecified,'
                  'places=unspecified,who=partners,whom=unspecified)',
            ),
            (
              'ecd_turn_single',
              {
                'who': ['partners'],
                'destination': 'place',
              },
              'partners turn single back to place',
              'partner turn single back to place',
              'ecd_turn_single(destination=place,shoulder=unspecified,'
                  'who=partners)',
            ),
          ]) {
        final f = _fig(move, params);
        expect(_renderer.renderCanonical(f), canonical, reason: move);
        expect(_show(f), display, reason: move);
        expect(figureSnippetSignature(f, _ecd), key, reason: move);
      }
    });
  });

  group('editing', () {
    test('leaving facingDancer drops the dancer; leaving custom the words', () {
      var params = _change(
        'ecd_cross',
        {
          'who': ['partners'],
        },
        'endFacing',
        ecdEndFacingDancer,
      );
      params = _change('ecd_cross', params, ecdEndFacingWhomParam, 'partners');
      expect(params[ecdEndFacingWhomParam], 'partners');
      params = _change('ecd_cross', params, 'endFacing', 'up');
      expect(params.containsKey(ecdEndFacingWhomParam), isFalse);
      expect(params['endFacing'], 'up');

      params = _change('ecd_cross', params, 'endFacing', ecdEndFacingCustom);
      params = _change('ecd_cross', params, ecdEndFacingTextParam, 'the band');
      expect(params[ecdEndFacingTextParam], 'the band');
      params = _change('ecd_cross', params, ecdEndFacingTextParam, '  ');
      expect(params.containsKey(ecdEndFacingTextParam), isFalse);
      params = _change('ecd_cross', params, ecdEndFacingTextParam, 'the band');
      params = _change('ecd_cross', params, 'endFacing', 'down');
      expect(params.containsKey(ecdEndFacingTextParam), isFalse);
    });

    // Mutation caught: an end-facing rule that also takes contra's
    // `endFacing`, which has its own values and rules.
    test('contra endFacing is left to the ordinary path', () {
      final params = <String, Object?>{'who': 'partners'};
      expect(
        applyEcdEndFacingChange(
          contraTaxonomy,
          move: 'swing',
          params: params,
          key: 'endFacing',
          value: 'up',
        ),
        isFalse,
      );
      expect(params.containsKey('endFacing'), isFalse);
    });

    test('the editor shows the dancer or the words only for their value', () {
      expect(
        hidesDependentParam(ecdEndFacingWhomParam, {'endFacing': 'up'}),
        isTrue,
      );
      expect(
        hidesDependentParam(ecdEndFacingWhomParam, {
          'endFacing': ecdEndFacingDancer,
        }),
        isFalse,
      );
      expect(
        hidesDependentParam(ecdEndFacingTextParam, {
          'endFacing': ecdEndFacingDancer,
        }),
        isTrue,
      );
      expect(
        hidesDependentParam(ecdEndFacingTextParam, {
          'endFacing': ecdEndFacingCustom,
        }),
        isFalse,
      );
    });

    // Mutation caught: storing an unstated `endFacing` on a movement that
    // gained it in v2, which an ECD v1 build's `validateFigure` refuses as an
    // unknown param on a figure that states nothing new.
    test('an unstated facing is not stored where v1 had none', () {
      for (final move in _ecd.moves.values) {
        if (!move.params.containsKey(ecdEndFacingWhomParam)) continue;
        final v1 = ecdEndFacingV1Moves.contains(move.id);
        if (move.id == 'ecd_face') continue; // new in v2; seeds `up`
        expect(
          _ecd.entryParams(move.id).containsKey('endFacing'),
          v1,
          reason: move.id,
        );
        final params = <String, Object?>{'endFacing': ParamVocab.unspecified};
        _ecd.dropUnstatedParams(move.id, params);
        expect(params.containsKey('endFacing'), v1, reason: move.id);
      }
    });

    // Mutation caught: the editor's change path keeping a facing set back
    // to not stated, which no save path strips.
    test('a facing cleared in the editor is not stored where v1 had none', () {
      final cast = _change(
        'ecd_cast',
        {
          'who': ['ones'],
          'endFacing': 'up',
        },
        'endFacing',
        ParamVocab.unspecified,
      );
      expect(cast.containsKey('endFacing'), isFalse);
      final cross = _change(
        'ecd_cross',
        {
          'who': ['partners'],
          'endFacing': 'up',
        },
        'endFacing',
        ParamVocab.unspecified,
      );
      expect(cross['endFacing'], ParamVocab.unspecified);
    });

    test('a stale dancer or words are not stored', () {
      final params = <String, Object?>{
        'endFacing': 'up',
        ecdEndFacingWhomParam: 'partners',
        ecdEndFacingTextParam: 'the band',
      };
      _ecd.dropUnstatedParams('ecd_cross', params);
      expect(params, {'endFacing': 'up'});
    });
  });

  group('reading lines', () {
    test('a dancer faced, after `face`, `facing` or `end facing`', () {
      for (final (line, move, whom) in const [
        (
          'Partners two-hand turn and end facing your corner',
          'ecd_two_hand_turn',
          'corners',
        ),
        (
          'Partners two-hand turn, end facing first corner',
          'ecd_two_hand_turn',
          'firstCorners',
        ),
        (
          'First corners cross, end facing second corner',
          'ecd_cross',
          'secondCorners',
        ),
        ('Partners cross and face partner', 'ecd_cross', 'partners'),
        ('Partners swing and face neighbor', 'ecd_swing', 'neighbors'),
        ('Ones grand chain and face partner', 'ecd_grand_chain', 'partners'),
      ]) {
        final f = _one(line);
        expect(f.move, move, reason: line);
        expect(f.params['endFacing'], ecdEndFacingDancer, reason: line);
        expect(f.params[ecdEndFacingWhomParam], whom, reason: line);
      }
    });

    // Mutation caught: `turn and face` read as a face step after a hand
    // already read before `turn`, which leaves the line unread (PR review B1).
    test('a one-hand turn keeps `and face …` as its end facing', () {
      for (final (line, hand, facing, whom) in const [
        ('Partners right-hand turn and face up', 'right', 'up', null),
        ('Partners RH turn and face out', 'right', 'out', null),
        (
          'Partners left hand turn and face partner',
          'left',
          ecdEndFacingDancer,
          'partners',
        ),
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_hand_turn', reason: line);
        expect(f.params['hand'], hand, reason: line);
        expect(f.params['endFacing'], facing, reason: line);
        expect(f.params[ecdEndFacingWhomParam], whom, reason: line);
      }
      // And its own display reads back (a hand turn needs its hand to).
      final turn = _fig('ecd_hand_turn', {
        'who': ['ones'],
        'hand': 'right',
        'endFacing': ecdEndFacingDancer,
        ecdEndFacingWhomParam: 'firstCorners',
      });
      final back = _one(_show(turn));
      expect(back.move, 'ecd_hand_turn', reason: _show(turn));
      expect(back.params[ecdEndFacingWhomParam], 'firstCorners');
    });

    test('`end facing up` reads as a direction', () {
      final f = _one('Partners two-hand turn, end facing up');
      expect(f.move, 'ecd_two_hand_turn');
      expect(f.params['endFacing'], 'up');
      expect(f.params.containsKey(ecdEndFacingWhomParam), isFalse);
    });

    test('a movement that gained endFacing in v2 reads one', () {
      for (final (line, move, facing) in const [
        ('Ones cast to second place and face out', 'ecd_cast', 'out'),
        ('Ones lead down and face up', 'ecd_lead', 'up'),
        ('Partners back to back and face up', 'ecd_back_to_back', 'up'),
        ('Ones hey for three and face up', 'ecd_hey_for_three', 'up'),
      ]) {
        final f = _one(line);
        expect(f.move, move, reason: line);
        expect(f.params['endFacing'], facing, reason: line);
      }
    });

    test('a facing with no movement before it is a face step', () {
      for (final (line, who, facing, whom) in const [
        ('All face up', ['everyone'], 'up', null),
        ('Face up', null, 'up', null),
        ('All face partner', ['everyone'], ecdEndFacingDancer, 'partners'),
        ('Turn to face partner', null, ecdEndFacingDancer, 'partners'),
        ('Ones turn to face up', ['ones'], 'up', null),
      ]) {
        final f = _one(line);
        expect(f.move, 'ecd_face', reason: line);
        expect(f.params['who'], who, reason: line);
        expect(f.params['endFacing'], facing, reason: line);
        expect(f.params[ecdEndFacingWhomParam], whom, reason: line);
      }
    });

    // Mutation caught: a reader that lets a movement with no end facing
    // swallow `and face …`, which keeps the line as source text.
    test('`and face …` after a movement with no facing is its own step', () {
      final f = _one('Partners set and face partner');
      expect(f.move, sequenceMove);
      expect(f.subFigures.map((s) => s.move), ['ecd_set', 'ecd_face']);
      expect(f.subFigures.last.params[ecdEndFacingWhomParam], 'partners');
    });

    test('`ending facing`, `turn and face`, and custom words', () {
      final ending = _one('Ones cast to second place, ending facing out');
      expect(ending.move, 'ecd_cast');
      expect(ending.params['endFacing'], 'out');
      final turnAndFace = _one('All turn and face partner');
      expect(turnAndFace.move, 'ecd_face');
      expect(turnAndFace.params[ecdEndFacingWhomParam], 'partners');
      // Custom facing words are not read: the line stays as typed.
      expect(_one('Ones lead up and face the music').isCustom, isTrue);
    });

    test('`face` that says no way is not read', () {
      expect(_one('Partners set and face').isCustom, isTrue);
    });

    // A display that reads back as itself, so a re-check of a stored line
    // keeps its facing (the movements whose bare display reads back).
    test('the display of a dancer faced reads back', () {
      for (final move in [
        'ecd_cross',
        'ecd_swing',
        'ecd_two_hand_turn',
        'ecd_turn_single',
        'ecd_lead',
        'ecd_cast',
        'ecd_circle',
        'ecd_face',
      ]) {
        final f = _fig(move, {
          'who': ['ones'],
          'endFacing': ecdEndFacingDancer,
          ecdEndFacingWhomParam: 'firstCorners',
        });
        final back = _one(_show(f));
        expect(back.move, move, reason: _show(f));
        expect(back.params['endFacing'], ecdEndFacingDancer, reason: move);
        expect(
          back.params[ecdEndFacingWhomParam],
          'firstCorners',
          reason: move,
        );
      }
    });
  });

  group('keys', () {
    // Mutation caught: a key that lets `endFacing=unspecified` in on a
    // movement that gained the slot in v2, which changes the stored key of
    // every such figure stored before.
    test('an unstated facing keeps the key a figure had before v2', () {
      expect(
        figureSnippetSignature(
          _fig('ecd_back_to_back', {
            'who': ['ones'],
          }),
          _ecd,
        ),
        'ecd_back_to_back(destination=unspecified,shoulder=unspecified,'
        'travel=unspecified,where=unspecified,who=ones)',
      );
      for (final def in _travelling) {
        final key = figureSnippetSignature(
          _fig(def.id, {
            'who': ['ones'],
          }),
          _ecd,
        )!;
        expect(
          key.contains('endFacing'),
          ecdEndFacingV1Moves.contains(def.id),
          reason: key,
        );
      }
    });

    test('the dancer faced and the words join the key', () {
      String? key(Map<String, Object?> params) => figureSnippetSignature(
        _fig('ecd_cross', {
          'who': ['partners'],
          ...params,
        }),
        _ecd,
      );
      final first = key({
        'endFacing': ecdEndFacingDancer,
        ecdEndFacingWhomParam: 'firstCorners',
      });
      final second = key({
        'endFacing': ecdEndFacingDancer,
        ecdEndFacingWhomParam: 'secondCorners',
      });
      expect(first, contains('endFacingWhom=firstcorners'));
      expect(first, isNot(second));
      expect(
        key({
          'endFacing': ecdEndFacingCustom,
          ecdEndFacingTextParam: ' the   band ',
        }),
        key({
          'endFacing': ecdEndFacingCustom,
          ecdEndFacingTextParam: 'the band',
        }),
      );
    });

    test('a stale dancer does not change the diff key', () {
      final plain = _fig('ecd_cross', {
        'who': ['partners'],
        'endFacing': 'up',
      });
      // invalid-fixture: a dependent param its value doesn't read, as an
      // older peer or a hand-edited file could hold, which no editor stores.
      final stale = Figure(
        move: 'ecd_cross',
        params: {...plain.params, ecdEndFacingWhomParam: 'partners'},
      );
      expect(figureCanonicalKey(stale, _ecd), figureCanonicalKey(plain, _ecd));
    });
  });

  group('the turn-single facing-note pass', () {
    final repos = CompendiumRepositories(openTestDatabase(), _ecd);
    tearDownAll(() => repos.db.close());

    Figure single(String? note, [Map<String, Object?> params = const {}]) =>
        testFigure(
          move: 'ecd_turn_single',
          params: {
            'who': ['partners'],
            'shoulder': 'right',
            'beats': 4,
            ...params,
          },
          note: note,
        );

    List<Figure> migrate(List<Figure> figures) =>
        repos.dances.migrateEcdTurnSingleFacingNoteFigures(figures);

    test('the note an older reader wrote moves into the params', () {
      for (final (note, whom, rest) in const [
        ('end facing partners', 'partners', null),
        ('end facing neighbors', 'neighbors', null),
        ('forward; end facing partners', 'partners', 'forward'),
      ]) {
        final out = migrate([single(note)]).single;
        expect(out.params['endFacing'], ecdEndFacingDancer, reason: note);
        expect(out.params[ecdEndFacingWhomParam], whom, reason: note);
        expect(out.note, rest, reason: note);
        expect(out.params['shoulder'], 'right');
      }
    });

    test('inside a container too', () {
      final out = migrate([
        Figure.sequence(
          figures: [
            _fig('ecd_set', {
              'who': ['partners'],
            }),
            single('end facing partners'),
          ],
          beats: 8,
        ),
      ]);
      expect(
        out.single.subFigures.last.params[ecdEndFacingWhomParam],
        'partners',
      );
      expect(out.single.subFigures.last.note, isNull);
    });

    // Mutation caught: a pass that matches the phrase inside a longer note
    // part, rewrites a turn single that already states a facing, or touches
    // another movement.
    test('every other note, and a stated facing, is left alone', () {
      final untouched = [
        single('end facing partners at the end'),
        single('End facing partners'),
        single('end facing first corners'),
        single('end facing partners; end facing neighbors'),
        single('end facing partners', {'endFacing': 'up'}),
        single(null),
        _fig('ecd_turn_alone', {
          'who': ['partners'],
        }).copyWith(note: 'end facing partners'),
      ];
      final out = migrate(untouched);
      expect(identical(out, untouched), isTrue);
    });

    test('a restored dance is migrated too', () {
      final dance = Dance(
        id: 'd',
        title: 'Restored',
        figures: [single('end facing neighbors')],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final out = repos.dances.migrateEcdTurnSingleFacingNotesPublic(dance);
      expect(figuresOf(out).single.params[ecdEndFacingWhomParam], 'neighbors');
      final clean = repos.dances.migrateEcdTurnSingleFacingNotesPublic(out);
      expect(identical(clean, out), isTrue);
    });
  });

  group('the sweep on open', () {
    late Directory dir;
    late String dbPath;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('ecd-facing-');
      dbPath = '${dir.path}/db.sqlite';
    });

    tearDown(() => dir.delete(recursive: true));

    Future<void> seed(List<Figure> figures) async {
      final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
      final repos = CompendiumRepositories(db, _ecd);
      await repos.ensureMigrated();
      await repos.dances.create(
        Dance(
          id: 'd1',
          title: 'Seeded',
          form: DanceForm.ecd,
          figures: figures,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await db.customStatement('DELETE FROM settings WHERE key = ?', [
        ecdTurnSingleFacingNoteMigrationDoneKey,
      ]);
      await db.close();
    }

    Figure single(String note) => testFigure(
      move: 'ecd_turn_single',
      params: {
        'who': ['partners'],
        'shoulder': 'right',
        'beats': 4,
      },
      note: note,
    );

    test(
      'rewrites the row, rebuilds the derived rows, writes the marker',
      () async {
        await seed([single('end facing partners')]);
        final db = CompendiumDatabase(NativeDatabase(File(dbPath)));
        addTearDown(db.close);
        Future<Map<String, Object?>> derivedParams() async {
          final row = await db
              .customSelect(
                'SELECT params_json FROM dance_figures WHERE dance_id = ?',
                variables: [Variable.withString('d1')],
              )
              .getSingle();
          return jsonDecode(row.data['params_json'] as String)
              as Map<String, Object?>;
        }

        expect((await derivedParams()).containsKey('endFacing'), isFalse);
        final repos = CompendiumRepositories(db, _ecd);
        await repos.ensureMigrated();
        final figure = figuresOf((await repos.dances.getById('d1'))!).single;
        expect(figure.params['endFacing'], ecdEndFacingDancer);
        expect(figure.params[ecdEndFacingWhomParam], 'partners');
        expect(figure.note, isNull);
        expect((await derivedParams())[ecdEndFacingWhomParam], 'partners');
        final marker = await db
            .customSelect(
              'SELECT value_json FROM settings WHERE key = ?',
              variables: [
                Variable.withString(ecdTurnSingleFacingNoteMigrationDoneKey),
              ],
            )
            .get();
        expect(marker.single.data['value_json'], '"done"');
        expect(
          repos.oneTimeRepairMarkers,
          contains(ecdTurnSingleFacingNoteMigrationDoneKey),
        );
      },
    );
  });
}
