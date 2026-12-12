// ContraDbAdapter is intentionally @Deprecated (the live ContraDB path is
// ContraDbHtmlAdapter). These tests are deliberately retained to keep the dead
// JSON adapter's positional→named mapping exercised, so the same-package
// deprecation hint is expected here and suppressed file-wide.
// ignore_for_file: deprecated_member_use_from_same_package

import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';
import '../figures_support.dart';

/// Fixtures + tests for [ContraDbAdapter].
///
/// ContraDB is grey-code with **no committed real export**, so these fixtures
/// are **synthetic** — hand-built to the documented schema
/// (`docs/research/contradb.md`, `docs/design/imports.md` §ContraDB) and the
/// adapter's assumed positional `parameter_values` orders. They should be
/// revisited against a real dump when one becomes available.

/// Builds a ContraDB dance map. Any field left null is omitted.
Map<String, Object?> _dance({
  Object? id,
  String? title = 'Test Dance',
  Object? choreographer,
  String? startType,
  String? hook,
  String? preamble,
  String? notes,
  List<Map<String, Object?>>? figures,
}) {
  final map = <String, Object?>{'figures_json': figures ?? const []};
  if (id != null) map['id'] = id;
  if (title != null) map['title'] = title;
  if (choreographer != null) map['choreographer'] = choreographer;
  if (startType != null) map['start_type'] = startType;
  if (hook != null) map['hook'] = hook;
  if (preamble != null) map['preamble'] = preamble;
  if (notes != null) map['notes'] = notes;
  return map;
}

Map<String, Object?> _fig(
  String move,
  List<Object?> params, {
  String? note,
  Object? progression,
  String? customFigure,
  Object? beats,
}) {
  final map = <String, Object?>{'move': move, 'parameter_values': params};
  if (note != null) map['note'] = note;
  if (progression != null) map['progression'] = progression;
  if (customFigure != null) map['custom_figure'] = customFigure;
  if (beats != null) map['beats'] = beats;
  return map;
}

Future<StructuredDraft> _importOne(String payload) async {
  final adapter = ContraDbAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return adapter.parse(raw);
}

Figure _figureFor(StructuredDraft d, String move) =>
    figuresOf(d.dance).firstWhere((f) => f.move == move);

void main() {
  group('ContraDbAdapter', () {
    test('source is ProvenanceSource.contradb', () {
      expect(ContraDbAdapter().source, ProvenanceSource.contradb);
    });

    // Issue #444: imported text must be scrubbed of control/bidi/format
    // spoofing characters at ingress, before it is stored.
    group('import text sanitization (issue #444)', () {
      const rlo = '\u202E'; // RIGHT-TO-LEFT OVERRIDE
      const zwsp = '\u200B'; // ZERO WIDTH SPACE
      const bel = '\u0007'; // BEL (C0 control)

      test('strips bidi/control/format chars from the stored title', () async {
        final draft = await _importOne(
          jsonEncode(_dance(title: 'Good${rlo}Title$bel$zwsp!')),
        );
        expect(draft.dance.title, 'GoodTitle!');
      });

      test('strips embedded newline from the title (single-line)', () async {
        final draft = await _importOne(jsonEncode(_dance(title: 'Foo\nBar')));
        expect(draft.dance.title, 'FooBar');
        expect(draft.dance.title, isNot(contains('\n')));
      });

      test(
        'newline in title yields a stable external id at discover',
        () async {
          final adapter = ContraDbAdapter();
          final discovered = await adapter.discover(
            // No id → external id derives from the (sanitized) title.
            ImportRequest(
              payload: jsonEncode(_dance(id: null, title: 'Foo\nBar')),
            ),
          );
          expect(discovered.single.externalId, 'title:foobar');
        },
      );

      test('strips spoofing chars from choreographer/author', () async {
        final draft = await _importOne(
          jsonEncode(_dance(choreographer: {'name': 'Bob${rlo}Isaacs'})),
        );
        expect(draft.authorNames, ['BobIsaacs']);
      });

      // Issue #685: multi-author choreographer strings must be split via the
      // one shared tokenizer, not left as a single opaque blob.
      test('splits a multi-author choreographer string via the shared '
          'tokenizer (issue #685)', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(choreographer: {'name': 'Alice Smith and Bob Jones'}),
          ),
        );
        expect(draft.authorNames, ['Alice Smith', 'Bob Jones']);
      });

      test('strips spoofing chars from formation detail', () async {
        final draft = await _importOne(
          jsonEncode(_dance(startType: 'spiral$zwsp galaxy$bel')),
        );
        expect(draft.dance.formation.shape, FormationShape.other);
        expect(draft.dance.formation.detail, 'spiral galaxy');
      });

      test('strips spoofing chars from notes and hook', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              hook: 'A joyful$rlo chestnut',
              notes: 'Careful$zwsp of the ends.$bel',
            ),
          ),
        );
        expect(draft.dance.hook, 'A joyful chestnut');
        expect(draft.dance.callingNotes, isNot(contains(rlo)));
        expect(draft.dance.callingNotes, isNot(contains(zwsp)));
        expect(draft.dance.callingNotes, isNot(contains(bel)));
        expect(draft.dance.callingNotes, contains('Careful of the ends.'));
      });

      test('strips embedded newline/tab from the hook (single-line)', () async {
        // Dance.hook is a one-line description, so an imported hook must not
        // keep embedded line breaks.
        final draft = await _importOne(
          jsonEncode(_dance(hook: 'Line one\nLine\ttwo')),
        );
        expect(draft.dance.hook, 'Line oneLinetwo');
        expect(draft.dance.hook, isNot(contains('\n')));
        expect(draft.dance.hook, isNot(contains('\t')));
      });

      test('strips spoofing chars from custom figure text', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [_fig('custom', [], customFigure: 'twirl$rlo!$zwsp')],
            ),
          ),
        );
        final custom = figuresOf(draft.dance).single;
        expect(custom.isCustom, isTrue);
        expect(custom.params['text'], 'twirl!');
      });
    });

    group('structured mapping', () {
      test('mapped moves round-trip to named params', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              id: 'd1',
              title: 'Structured',
              startType: 'improper',
              figures: [
                _fig('swing', ['partners', 16]),
                _fig('allemande', ['neighbors', 'right', 360, 8]),
                _fig('circle', ['left', 4, 8]),
                _fig('right left through', ['across', 8]),
              ],
            ),
          ),
        );

        expect(draft.dance.title, 'Structured');
        expect(draft.dance.formation.shape, FormationShape.dupleImproper);

        final swing = _figureFor(draft, 'swing');
        expect(swing.params['who'], 'partners');
        expect(swing.params['beats'], 16);

        final allemande = _figureFor(draft, 'allemande');
        expect(allemande.params['who'], 'neighbors');
        expect(allemande.params['hand'], 'right');
        expect(allemande.params['travel'], 1.0); // 360° → 1 turn
        expect(allemande.params['beats'], 8);

        final circle = _figureFor(draft, 'circle');
        expect(circle.params['direction'], 'left');
        expect(circle.params['places'], 4);

        // Nothing fell back to custom.
        expect(draft.quality.isFullyCustom, isFalse);
        expect(draft.quality.customFigures, 0);
        expect(draft.quality.structuredFigures, 4);
      });

      test(
        'role vocabulary migrates gentlespoons/ladles → role1s/role2s',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                figures: [
                  _fig('chain', ['ladles', 'across', 8]),
                  _fig('star promenade', ['gentlespoons', 'right', 540, 4]),
                ],
              ),
            ),
          );
          expect(_figureFor(draft, 'chain').params['who'], 'role2s');
          // Taxonomy v41 (#2789): ContraDB's star promenade `who` names the
          // CENTER, so the migrated role lands in `center`, never in our
          // `who` (whom the dancers pick up, #843), which ContraDB does not
          // state.
          final star = _figureFor(draft, 'star_promenade');
          expect(star.params['center'], 'role1s');
          expect(star.params['who'], ParamVocab.unspecified);
        },
      );

      group('star promenade (taxonomy v41, #2789)', () {
        Future<Figure> importStar(List<Object?> params) async {
          final draft = await _importOne(
            jsonEncode(_dance(figures: [_fig('star promenade', params)])),
          );
          return figuresOf(draft.dance).single;
        }

        // Mutation caught: mapping ContraDB's `who` onto our `who` (the
        // v25 reading #843 removed), or leaving `who` to its `role1s`
        // default, which would claim the dancers pick up role1s.
        test('ContraDB\'s who fills center, never who', () async {
          for (final (raw, token) in [
            ('gentlespoons', 'role1s'),
            ('ladles', 'role2s'),
            ('ones', 'ones'),
            ('twos', 'twos'),
            ('first corners', 'firstCorners'),
            ('second corners', 'secondCorners'),
          ]) {
            final f = await importStar([raw, 'left', 180, 4]);
            expect(f.move, 'star_promenade', reason: raw);
            expect(f.params['center'], token, reason: raw);
            expect(f.params['who'], ParamVocab.unspecified, reason: raw);
            expect(f.params['centerHand'], 'left', reason: raw);
            expect(f.params['travel'], 0.5, reason: raw);
            expect(f.params['beats'], 4, reason: raw);
          }
        });

        // Unstated, and not stored: a peer on taxonomy v40 rejects a param
        // it does not know (`starPromenadeCenterParams`).
        test('`*` and a missing hand leave centerHand unstored', () async {
          for (final hand in ['*', null]) {
            final f = await importStar(['ladles', hand, 180, 4]);
            expect(f.move, 'star_promenade', reason: '$hand');
            expect(f.params['center'], 'role2s', reason: '$hand');
            expect(
              f.params.containsKey('centerHand'),
              isFalse,
              reason: '$hand',
            );
            expect(
              contraTaxonomy.effectiveParams(f)['centerHand'],
              ParamVocab.unspecified,
            );
          }
        });

        // Mutation caught: dropping `strict`, which would keep a center
        // ContraDB's chooser does not offer as the `unspecified` default and
        // structure a figure that lost what its source said.
        test('a value the mapping cannot express declines to custom', () async {
          for (final params in [
            ['partners', 'right', 180, 4],
            ['ladles', 'sideways', 180, 4],
            ['ladles', 'right', 'lots', 4],
          ]) {
            final f = await importStar(params);
            expect(f.isCustom, isTrue, reason: '$params');
            expect(f.params['text'], contains('star promenade'));
          }
        });
      });

      test(
        'issue #290 — "form an ocean wave" maps to pass_the_ocean '
        '(ContraDB pass_through default; legacy move removed at v14)',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                figures: [
                  _fig('form an ocean wave', [8]),
                ],
              ),
            ),
          );
          final wave = _figureFor(draft, 'pass_the_ocean');
          expect(wave.move, 'pass_the_ocean');
          expect(wave.params['beats'], 8);
          expect(draft.quality.customFigures, 0);
        },
      );

      test('figure note and progression flag are preserved', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig(
                  'swing',
                  ['partners', 16],
                  note: 'scoop them up',
                  progression: 1,
                ),
              ],
            ),
          ),
        );
        final swing = _figureFor(draft, 'swing');
        expect(swing.note, 'scoop them up');
        expect(swing.progression, isTrue);
      });

      test('choice params match separator-insensitively', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('down the hall', [
                  'everyone',
                  'forward_then_backward',
                  'turn_couple',
                  8,
                ]),
              ],
            ),
          ),
        );
        final dth = _figureFor(draft, 'down_the_hall');
        expect(dth.params['facing'], 'forwardThenBackward');
        expect(dth.params['ender'], 'turnCouple');
      });
    });

    group('term migration & aliases', () {
      test('gyre → shoulder_round', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('gyre', ['neighbors', 'right', 360, 8]),
              ],
            ),
          ),
        );
        final sr = _figureFor(draft, 'shoulder_round');
        expect(sr.params['who'], 'neighbors');
        expect(sr.params['shoulder'], 'right');
        expect(sr.params['travel'], 1.0);
        expect(draft.quality.customFigures, 0);
      });

      test('see saw → do si do with pinned left shoulder', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('see saw', ['neighbors', 360, 8]),
              ],
            ),
          ),
        );
        final dsd = _figureFor(draft, 'do_si_do');
        expect(dsd.params['who'], 'neighbors');
        expect(dsd.params['shoulder'], 'left');
      });

      test('swat the flea → box the gnat with pinned left hand', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('swat the flea', ['partners', 4]),
              ],
            ),
          ),
        );
        final btg = _figureFor(draft, 'box_the_gnat');
        expect(btg.params['who'], 'partners');
        expect(btg.params['hand'], 'left');
      });

      test('meltdown swing → swing with pinned prefix', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('meltdown swing', ['partners', 8]),
              ],
            ),
          ),
        );
        expect(_figureFor(draft, 'swing').params['prefix'], 'meltdown');
      });
    });

    group('parse-never-fails', () {
      test('unknown move falls back to custom with an issue', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('floop de doo', ['partners'], note: 'wat', beats: 8),
              ],
            ),
          ),
        );
        final fig = figuresOf(draft.dance).single;
        expect(fig.isCustom, isTrue);
        expect(fig.params['text'], contains('floop de doo'));
        expect(fig.params['beats'], 8);
        expect(
          draft.issues.any((i) => i.code == 'contradb_move_fallback'),
          isTrue,
        );
      });

      test(
        'ContraDB custom move preserves custom_figure text + beats',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                figures: [
                  _fig(
                    'custom',
                    const [],
                    customFigure: 'do a thing',
                    beats: 6,
                  ),
                ],
              ),
            ),
          );
          final fig = figuresOf(draft.dance).single;
          expect(fig.isCustom, isTrue);
          expect(fig.params['text'], 'do a thing');
          expect(fig.params['beats'], 6);
        },
      );

      test(
        'custom move takes beats from a trailing positional value',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                figures: [
                  _fig('custom', const [8], customFigure: 'do a thing'),
                ],
              ),
            ),
          );
          final fig = figuresOf(draft.dance).single;
          expect(fig.params['text'], 'do a thing');
          expect(fig.params['beats'], 8);
        },
      );

      test('provenance: explicit custom move is userEntered; missing/unknown '
          'move is importGap', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                // Explicit ContraDB `custom` move → source-authored intent.
                _fig('custom', const [8], customFigure: 'do a thing'),
                // Missing move data → genuine gap.
                _fig('', const [8]),
                // Unknown move with no taxonomy mapping → genuine gap.
                _fig('flibber', const ['x'], beats: 8),
              ],
            ),
          ),
        );
        final figs = figuresOf(draft.dance);
        expect(figs[0].customOrigin, CustomOrigin.userEntered);
        expect(figs[1].customOrigin, CustomOrigin.importGap);
        expect(figs[2].customOrigin, CustomOrigin.importGap);
      });

      test('an unreadable (non-map) figure entry is importGap', () async {
        final adapter = ContraDbAdapter();
        final payload = jsonEncode(
          _dance(figures: null)..['figures_json'] = ['not a figure object'],
        );
        final discovered = await adapter.discover(
          ImportRequest(payload: payload),
        );
        final draft = adapter.parse(await adapter.fetch(discovered.single));
        final fig = figuresOf(draft.dance).single;
        expect(fig.params['text'], '(unreadable figure)');
        expect(fig.customOrigin, CustomOrigin.importGap);
      });

      test('a fully-unmapped dance is a valid, committable draft', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              title: 'All Custom',
              figures: [
                _fig('flibber', ['x'], beats: 8),
                _fig('flubber', ['y'], beats: 8),
              ],
            ),
          ),
        );
        expect(draft.quality.isFullyCustom, isTrue);
        expect(figuresOf(draft.dance).every((f) => f.isCustom), isTrue);
        expect(draft.dance.title, 'All Custom');
      });

      test(
        'contra corners custom_figure sub-field maps to custom param',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                figures: [
                  _fig(
                    'contra corners',
                    ['ones'],
                    customFigure: 'allemande left the corners',
                    beats: 16,
                  ),
                ],
              ),
            ),
          );
          final cc = _figureFor(draft, 'contra_corners');
          expect(cc.params['who'], 'ones');
          expect(cc.params['custom'], 'allemande left the corners');
        },
      );
    });

    group('positional param edge cases', () {
      test('too-few parameter_values are tolerated (defaults apply)', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('swing', ['partners']), // no beats
              ],
            ),
          ),
        );
        final swing = _figureFor(draft, 'swing');
        expect(swing.params['who'], 'partners');
        expect(swing.params.containsKey('beats'), isFalse);
      });

      test('extra parameter_values are ignored with an issue', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('swing', ['partners', 16, 'extra', 'more']),
              ],
            ),
          ),
        );
        final swing = _figureFor(draft, 'swing');
        expect(swing.params['who'], 'partners');
        expect(swing.params['beats'], 16);
        expect(
          draft.issues.any((i) => i.code == 'contradb_param_unmapped'),
          isTrue,
        );
      });

      test(
        'an unconvertible param is dropped with an issue, not a crash',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                figures: [
                  _fig('allemande', ['neighbors', 'sideways', 360, 8]),
                ],
              ),
            ),
          );
          final allemande = _figureFor(draft, 'allemande');
          expect(allemande.params.containsKey('hand'), isFalse);
          expect(allemande.params['who'], 'neighbors');
          expect(
            draft.issues.any((i) => i.code == 'contradb_param_unmapped'),
            isTrue,
          );
        },
      );

      test('a (0)-beat figure is preserved', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              figures: [
                _fig('form long waves', ['role1s', 0]),
              ],
            ),
          ),
        );
        final flw = _figureFor(draft, 'form_long_waves');
        expect(flw.params['beats'], 0);
        expect(flw.beats, 0);
      });
    });

    group('start_type classification', () {
      Future<Formation> formationFor(String startType) async {
        final draft = await _importOne(
          jsonEncode(_dance(startType: startType)),
        );
        return draft.dance.formation;
      }

      test('improper', () async {
        expect(
          (await formationFor('improper')).shape,
          FormationShape.dupleImproper,
        );
      });

      test('Becket ccw and cw', () async {
        expect(
          (await formationFor('Becket ccw')).shape,
          FormationShape.becketCcw,
        );
        expect((await formationFor('Becket')).shape, FormationShape.becketCw);
      });

      test('proper', () async {
        expect(
          (await formationFor('proper')).shape,
          FormationShape.dupleProper,
        );
      });

      test('quadruplet', () async {
        expect(
          (await formationFor('Quadruplet')).shape,
          FormationShape.quadruplet,
        );
      });

      test(
        'an odd string plus preamble preserves normalized detail with a warning',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                startType: 'spiral galaxy',
                preamble: 'Ladies\u200B gypsy\nvariant',
              ),
            ),
          );
          expect(draft.dance.formation.shape, FormationShape.other);
          expect(
            draft.dance.formation.detail,
            'role2s shoulder round variant\n\nspiral galaxy',
          );
          expect(
            draft.issues.any(
              (i) => i.code == 'contradb_formation_unclassified',
            ),
            isTrue,
          );
        },
      );
    });

    group('metadata', () {
      test(
        'hook maps to hook; preamble is formation detail and notes stay notes',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                startType: 'improper',
                hook: 'A joyful chestnut',
                preamble: 'Careful of the ladies\u200B gypsy.',
                notes: 'First published 1990.',
                choreographer: 'Cary Ravitz',
              ),
            ),
          );
          expect(draft.dance.hook, 'A joyful chestnut');
          expect(draft.dance.formation.shape, FormationShape.dupleImproper);
          expect(
            draft.dance.formation.detail,
            'Careful of the role2s shoulder round.',
          );
          expect(draft.dance.callingNotes, isNot(contains('Cary Ravitz')));
          expect(draft.dance.callingNotes, 'First published 1990.');
          expect(draft.dance.callingNotes, isNot(contains('Careful of the')));
          expect(draft.dance.authorIds, isEmpty);
          expect(draft.authorNames, ['Cary Ravitz']);
          expect(
            draft.issues.any(
              (i) => i.code == 'contradb_choreographer_unresolved',
            ),
            isFalse,
          );
        },
      );

      test('choreographer object with a name → authorNames', () async {
        final draft = await _importOne(
          jsonEncode(_dance(choreographer: {'id': 7, 'name': 'Bob Isaacs'})),
        );
        expect(draft.authorNames, ['Bob Isaacs']);
        expect(draft.dance.callingNotes, isNot(contains('Bob Isaacs')));
      });
    });

    group('discovery & batch shapes', () {
      test('object with a dances array → N records', () async {
        final adapter = ContraDbAdapter();
        final discovered = await adapter.discover(
          ImportRequest(
            payload: jsonEncode({
              'dances': [
                _dance(id: 'a', title: 'Alpha'),
                _dance(id: 'b', title: 'Beta'),
              ],
            }),
          ),
        );
        expect(discovered.map((r) => r.label), ['Alpha', 'Beta']);
        expect(discovered.map((r) => r.externalId), ['a', 'b']);
        expect(
          discovered.every((r) => r.source == ProvenanceSource.contradb),
          isTrue,
        );
      });

      test('a bare array of dances → N records', () async {
        final adapter = ContraDbAdapter();
        final discovered = await adapter.discover(
          ImportRequest(
            payload: jsonEncode([_dance(title: 'One'), _dance(title: 'Two')]),
          ),
        );
        expect(discovered.map((r) => r.label), ['One', 'Two']);
      });

      test('a single bare dance object → one record', () async {
        final adapter = ContraDbAdapter();
        final discovered = await adapter.discover(
          ImportRequest(payload: jsonEncode(_dance(title: 'Solo'))),
        );
        expect(discovered.single.label, 'Solo');
      });

      test('externalId derives from title when id is absent', () async {
        final adapter = ContraDbAdapter();
        final discovered = await adapter.discover(
          ImportRequest(payload: jsonEncode(_dance(title: 'No Id Dance'))),
        );
        expect(discovered.single.externalId, 'title:no id dance');
      });
    });

    group('pipeline integration', () {
      ImportPipeline buildPipeline(CompendiumDatabase db) => ImportPipeline(
        DanceRepository(db, contraTaxonomy),
        ChoreographerRepository(db),
      );

      test('malformed top-level JSON → structured discover failure', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final result = await buildPipeline(
          db,
        ).plan(ContraDbAdapter(), const ImportRequest(payload: 'not json {'));
        expect(result.errors, hasLength(1));
        expect(result.errors.single.stage, ImportStage.discover);
        expect(result.plannedCount, 0);
      });

      test('missing payload fails discover', () async {
        expect(
          () => ContraDbAdapter().discover(const ImportRequest()),
          throwsA(isA<ImportError>()),
        );
      });

      test(
        'one bad record among good ones is tolerated (partial batch)',
        () async {
          final db = openTestDatabase();
          addTearDown(db.close);
          final result = await buildPipeline(db).plan(
            ContraDbAdapter(),
            ImportRequest(
              payload: jsonEncode([
                _dance(id: 'good1', title: 'Good One'),
                42, // not a dance object
                _dance(id: 'good2', title: 'Good Two'),
              ]),
            ),
          );
          expect(result.plannedCount, 2);
          expect(result.errors, hasLength(1));
          expect(result.errors.single.stage, ImportStage.parse);
        },
      );

      test('a record with no title fails parse but not the batch', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final result = await buildPipeline(db).plan(
          ContraDbAdapter(),
          ImportRequest(
            payload: jsonEncode([
              _dance(id: 'ok', title: 'Has Title'),
              _dance(id: 'notitle', title: null),
            ]),
          ),
        );
        expect(result.plannedCount, 1);
        expect(result.errors, hasLength(1));
        expect(result.errors.single.stage, ImportStage.parse);
      });
    });

    group('dedupe', () {
      test(
        'exact (contradb, externalId) re-import resolves to reimport',
        () async {
          final adapter = ContraDbAdapter();
          final discovered = await adapter.discover(
            ImportRequest(
              payload: jsonEncode(_dance(id: 'cdb-1', title: 'X')),
            ),
          );
          final record = discovered.single;

          final index = DedupeIndex([
            DedupeEntry(
              danceId: 'existing',
              title: 'X',
              source: ProvenanceSource.contradb,
              externalId: 'cdb-1',
            ),
          ]);
          final verdict = index.verdictFor(
            source: record.source,
            externalId: record.externalId,
            title: 'X',
          );
          expect(verdict.kind, DedupeKind.reimport);
          expect(verdict.targetDanceId, 'existing');
        },
      );
    });
  });

  // FODA vol. 2: Thatcher Pass is "Proper Triplet (231)", Chris' Crossing
  // is "Improper Quadruplet (2341)". The set shape wins over the
  // proper/improper word, which is kept as the formation detail.
  group('formation names that carry a set shape and a start word', () {
    Future<Formation> read(String startType) async {
      final draft = await _importOne(jsonEncode(_dance(startType: startType)));
      return draft.dance.formation;
    }

    const cases = <(String, FormationShape, String?)>[
      ('Proper Triplet (231)', FormationShape.triplet, 'Proper (231)'),
      ('Improper Triplet', FormationShape.triplet, 'Improper'),
      ('Indecent Triplet', FormationShape.triplet, 'Indecent'),
      ('Improper (triple progression)', FormationShape.dupleImproper, null),
      ('Triplet', FormationShape.triplet, null),
      (
        'Improper Quadruplet (2341)',
        FormationShape.quadruplet,
        'Improper (2341)',
      ),
      ('Quadruplet', FormationShape.quadruplet, null),
      ('Triple Minor', FormationShape.tripleMinor, null),
      ('Triple Minor - Improper', FormationShape.tripleMinor, 'Improper'),
      ('Triple Minor - Proper', FormationShape.tripleMinor, 'Proper'),
      ('Duple Minor - Proper', FormationShape.dupleProper, null),
      ('Improper', FormationShape.dupleImproper, null),
    ];
    for (final (name, shape, detail) in cases) {
      test('"$name"', () async {
        final f = await read(name);
        expect(f.shape, shape);
        expect(f.detail, detail);
      });
    }

    test('keeps the start word ahead of the preamble detail', () async {
      final draft = await _importOne(
        jsonEncode(_dance(startType: 'Proper Triplet', preamble: 'chestnut')),
      );
      expect(draft.dance.formation.shape, FormationShape.triplet);
      expect(draft.dance.formation.detail, 'Proper; chestnut');
    });
  });
}
