import 'dart:convert';
import 'dart:io';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart' show testFigure;
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/editor/editor_draft_codec.dart';
import 'package:compendium_app/src/editor/editor_snapshot.dart';
import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/editor/line_reading.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

EditorSnapshot _minimalSnapshot({
  List<LinkSnapshot> links = const [],
  List<SourceCitation> sourceCitations = const [],
  List<FigureDraftSnapshot> figureDrafts = const [],
  List<Tag> stagedTags = const [],
  FormationShape formationShape = FormationShape.dupleImproper,
  ({int? beatsPerBar})? meterBeatsApplied,
}) => EditorSnapshot(
  title: 'Test',
  hook: '',
  notes: '',
  phrase: '',
  formationDetail: '',
  form: DanceForm.contra,
  formationShape: formationShape,
  progression: Progression.single,
  status: DanceStatus.active,
  authorIds: const [],
  tagIds: const [],
  tunes: const [],
  links: links,
  sourceCitations: sourceCitations,
  customValues: const {},
  figureDrafts: figureDrafts,
  stagedTags: stagedTags,
  meterBeatsApplied: meterBeatsApplied,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  group('roll away draft recovery', () {
    EditorSnapshot legacy({int version = 13}) {
      final raw =
          jsonDecode(
                File(
                  'test/fixtures/draft_0_11_2_roll_away.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>;
      raw['v'] = version;
      return decodeDraft(raw);
    }

    for (final version in [13, 14]) {
      test(
        'v$version preserves uncertainty through copying and re-encoding',
        () {
          final draft = legacy(version: version);
          expect(draft.unconfirmedRollAwayPaths, {'1', '2.1', '2.2'});
          expect(draft.figureDrafts.first.params['halfSashay'], isFalse);
          expect(
            decodeDraft(
              encodeDraft(draft.copyWith(authorIds: ['author'])),
            ).unconfirmedRollAwayPaths,
            draft.unconfirmedRollAwayPaths,
          );
          expect(
            () => confirmDraftRollAways(draft, {'1': true}),
            throwsStateError,
          );
        },
      );
    }

    test('independent choices survive save and two ordinary reopens', () {
      final draft = confirmDraftRollAways(legacy(), {
        '1': true,
        '2.1': false,
        '2.2': true,
      });
      expect(draft.unconfirmedRollAwayPaths, isEmpty);
      final recovered = decodeDraft(encodeDraft(draft));
      expect(recovered.unconfirmedRollAwayPaths, isEmpty);
      var figures = recovered.figureDrafts
          .map((s) => s.toDraft().toFigure()!)
          .toList();
      for (var reopen = 0; reopen < 2; reopen++) {
        figures = figures.map((f) => figureFromJson(figureToJson(f))).toList();
        final children = figures[1].subFigures;
        expect(figures.first.params['halfSashay'], isTrue);
        expect(children[0].params['halfSashay'], isFalse);
        expect(children[1].params['halfSashay'], isTrue);
        expect(children[0].params.containsKey(rollAwayStaysPutMarker), isFalse);
        final renderer = FigureRenderer(shippedTaxonomies.anyForm);
        expect(
          renderer.render(figures.first, Dialect.larksRobins),
          isNot(contains('stay put')),
        );
        expect(
          renderer.render(children[0], Dialect.larksRobins),
          contains('stay put'),
        );
      }
    });

    test(
      'new ordinary, stay-put, and unstated drafts need no confirmation',
      () {
        final draft = _minimalSnapshot(
          figureDrafts: [
            for (final halfSashay in [true, false, null])
              FigureDraftSnapshot.fromDraft(
                FigureDraft.fromFigure(
                  testFigure(
                    move: 'roll_away',
                    params: {'halfSashay': ?halfSashay, 'beats': 4},
                  ),
                ),
              ),
          ],
        );
        final restored = decodeDraft(encodeDraft(draft));
        expect(restored.unconfirmedRollAwayPaths, isEmpty);
        expect(restored.figureDrafts.map((s) => s.params['halfSashay']), [
          true,
          false,
          null,
        ]);
      },
    );

    for (final kind in [modifierMove, sequenceMove]) {
      test('$kind nested unmarked false is ambiguous regardless of where', () {
        final raw = jsonDecode(encodeDraft(_minimalSnapshot())) as Map;
        raw['figureDrafts'] = [
          {
            'id': 'group',
            'move': null,
            'params': {'beats': 4},
            'note': '',
            'progression': false,
            'containerKind': kind,
            'children': [
              {
                'id': 'roll',
                'move': 'roll_away',
                'params': {'halfSashay': false, 'where': 'across'},
                'note': '',
                'progression': false,
              },
            ],
          },
        ];
        final draft = decodeDraft(raw);
        expect(draft.unconfirmedRollAwayPaths, {'1.1'});
        expect(decodeDraft(encodeDraft(draft)).unconfirmedRollAwayPaths, {
          '1.1',
        });
      });
    }
  });

  test('autosave marks an intentional stay-put roll away recursively', () {
    final figure = FigureDraftSnapshot.fromDraft(
      FigureDraft.fromFigure(
        Figure.meanwhile(
          figures: [
            Figure(
              move: 'roll_away',
              params: const {'halfSashay': false, 'beats': 4},
            ),
            Figure(move: 'swing', params: const {'beats': 4}),
          ],
          beats: 4,
        ),
      ),
    );
    final raw =
        jsonDecode(encodeDraft(_minimalSnapshot(figureDrafts: [figure])))
            as Map<String, Object?>;
    final parent = (raw['figureDrafts'] as List).single as Map;
    final child = (parent['children'] as List).first as Map;
    expect((child['params'] as Map)[rollAwayStaysPutMarker], isTrue);
  });

  group('draft codec v6 —', () {
    test('rejects same-kind nested containers in autosave drafts', () {
      final raw =
          jsonDecode(
                encodeDraft(
                  _minimalSnapshot(
                    figureDrafts: [
                      FigureDraftSnapshot(
                        id: 'root',
                        move: null,
                        params: const {},
                        note: '',
                        progression: false,
                        schemaVersion: figureSchemaVersion,
                        modifierFigures: [
                          FigureDraftSnapshot(
                            id: 'child',
                            move: null,
                            params: const {},
                            note: '',
                            progression: false,
                            schemaVersion: figureSchemaVersion,
                            modifierFigures: const [],
                          ),
                          FigureDraftSnapshot(
                            id: 'plain',
                            move: 'swing',
                            params: const {},
                            note: '',
                            progression: false,
                            schemaVersion: figureSchemaVersion,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
              as Map<String, Object?>;

      expect(() => decodeDraft(raw), throwsA(isA<FormatException>()));
    });

    test('rejects container nesting deeper than two levels', () {
      final raw =
          jsonDecode(
                encodeDraft(
                  _minimalSnapshot(
                    figureDrafts: [
                      FigureDraftSnapshot(
                        id: 'root',
                        move: null,
                        params: const {},
                        note: '',
                        progression: false,
                        schemaVersion: figureSchemaVersion,
                        modifierFigures: [
                          FigureDraftSnapshot(
                            id: 'middle',
                            move: null,
                            params: const {},
                            note: '',
                            progression: false,
                            schemaVersion: figureSchemaVersion,
                            meanwhileSides: [
                              FigureDraftSnapshot(
                                id: 'deep',
                                move: null,
                                params: const {},
                                note: '',
                                progression: false,
                                schemaVersion: figureSchemaVersion,
                                modifierFigures: const [],
                              ),
                              FigureDraftSnapshot(
                                id: 'plain',
                                move: 'swing',
                                params: const {},
                                note: '',
                                progression: false,
                                schemaVersion: figureSchemaVersion,
                              ),
                            ],
                          ),
                          FigureDraftSnapshot(
                            id: 'plain',
                            move: 'swing',
                            params: const {},
                            note: '',
                            progression: false,
                            schemaVersion: figureSchemaVersion,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
              as Map<String, Object?>;

      expect(() => decodeDraft(raw), throwsA(isA<FormatException>()));
    });

    test('rejects structural containers with more than six children', () {
      final raw =
          jsonDecode(
                encodeDraft(
                  _minimalSnapshot(
                    figureDrafts: [
                      FigureDraftSnapshot(
                        id: 'root',
                        move: null,
                        params: const {},
                        note: '',
                        progression: false,
                        schemaVersion: figureSchemaVersion,
                        modifierFigures: [
                          for (var i = 0; i < kMaxMeanwhileSides + 1; i++)
                            FigureDraftSnapshot(
                              id: 'child-$i',
                              move: 'swing',
                              params: const {},
                              note: '',
                              progression: false,
                              schemaVersion: figureSchemaVersion,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              )
              as Map<String, Object?>;

      expect(() => decodeDraft(raw), throwsA(isA<FormatException>()));
    });

    test('preserves figures params on non-structural drafts', () {
      const snapshot = FigureDraftSnapshot(
        id: 'future',
        move: 'future_move',
        params: {
          'figures': ['opaque-child'],
          'futureFlag': true,
        },
        note: '',
        progression: false,
        schemaVersion: figureSchemaVersion,
      );

      final encoded = encodeDraft(_minimalSnapshot(figureDrafts: [snapshot]));
      final raw = jsonDecode(encoded) as Map<String, Object?>;
      final figure = (raw['figureDrafts'] as List).single as Map;
      final params = figure['params'] as Map;

      expect(params['figures'], ['opaque-child']);
      expect(params['futureFlag'], isTrue);
    });

    test('encodes and decodes reverse progression improper formation', () {
      final reverse = _minimalSnapshot(
        formationShape: FormationShape.reverseProgressionImproper,
      );

      final decoded = decodeDraft(encodeDraft(reverse));

      expect(decoded.formationShape, FormationShape.reverseProgressionImproper);
    });

    test('encodes and decodes a URL-kind link', () {
      final snapshot = _minimalSnapshot(
        links: [
          const LinkSnapshot(
            id: 'l1',
            kind: LinkKind.source,
            url: 'https://example.com',
            label: 'My source',
          ),
        ],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));

      expect(decoded.links, hasLength(1));
      final l = decoded.links.single;
      expect(l.id, 'l1');
      expect(l.kind, LinkKind.source);
      expect(l.url, 'https://example.com');
      expect(l.label, 'My source');
      expect(l.targetDanceId, isNull);
    });

    test('encodes and decodes a relatedDance link', () {
      final snapshot = _minimalSnapshot(
        links: [
          const LinkSnapshot(
            id: 'l2',
            kind: LinkKind.relatedDance,
            url: '',
            label: 'See also',
            targetDanceId: 'd99',
          ),
        ],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));

      expect(decoded.links, hasLength(1));
      final l = decoded.links.single;
      expect(l.id, 'l2');
      expect(l.kind, LinkKind.relatedDance);
      expect(l.targetDanceId, 'd99');
      expect(l.label, 'See also');
      expect(l.url, '');
    });

    test('encodes and decodes a transitive relatedDance link', () {
      final snapshot = _minimalSnapshot(
        links: [
          const LinkSnapshot(
            id: 'l-transitive',
            kind: LinkKind.relatedDance,
            url: '',
            label: 'Group member',
            targetDanceId: 'd99',
            transitive: true,
          ),
        ],
      );

      final encoded = encodeDraft(snapshot);
      expect(encoded, contains('"transitive":true'));
      final link = decodeDraft(encoded).links.single;
      expect(link.transitive, isTrue);
    });

    test('encodes and decodes a mix of URL and relatedDance links', () {
      final snapshot = _minimalSnapshot(
        links: [
          const LinkSnapshot(
            id: 'l1',
            kind: LinkKind.video,
            url: 'https://v',
            label: '',
          ),
          const LinkSnapshot(
            id: 'l2',
            kind: LinkKind.relatedDance,
            url: '',
            label: '',
            targetDanceId: 'd-target',
          ),
          const LinkSnapshot(
            id: 'l3',
            kind: LinkKind.other,
            url: 'https://o',
            label: 'misc',
          ),
        ],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));

      expect(decoded.links, hasLength(3));
      final rd = decoded.links.firstWhere(
        (l) => l.kind == LinkKind.relatedDance,
      );
      expect(rd.targetDanceId, 'd-target');
    });

    test('the beats the Meter last gave the phrases round-trip, and a draft '
        'without them reads them as unknown', () {
      ({int? beatsPerBar})? roundTrip(({int? beatsPerBar})? applied) =>
          decodeDraft(
            encodeDraft(_minimalSnapshot(meterBeatsApplied: applied)),
          ).meterBeatsApplied;
      expect(roundTrip((beatsPerBar: 3)), (beatsPerBar: 3));
      expect(roundTrip((beatsPerBar: null)), (beatsPerBar: null));
      expect(roundTrip(null), isNull);
      expect(
        jsonDecode(encodeDraft(_minimalSnapshot())) as Map,
        isNot(contains('meterBeatsApplied')),
      );

      ({int? beatsPerBar})? decodeWith(Object? value) {
        final json =
            jsonDecode(encodeDraft(_minimalSnapshot())) as Map<String, Object?>
              ..['meterBeatsApplied'] = value;
        return decodeDraft(jsonEncode(json)).meterBeatsApplied;
      }

      expect(decodeWith(6), (beatsPerBar: 6));
      expect(decodeWith(null), (beatsPerBar: null));
      expect(decodeWith(0), isNull);
      expect(decodeWith(-2), isNull);
      expect(decodeWith('3'), isNull);
      expect(decodeWith(2.5), isNull);
    });

    test('snapshot with no links round-trips cleanly', () {
      final decoded = decodeDraft(encodeDraft(_minimalSnapshot()));
      expect(decoded.links, isEmpty);
    });

    test('staged tags round-trip through autosave drafts', () {
      final snapshot = _minimalSnapshot(
        stagedTags: [
          Tag(id: 'provisional', name: 'New tag', color: 0xFFFF0000),
        ],
      );

      final encoded = encodeDraft(snapshot);
      expect(encoded, contains('"stagedTags"'));

      final decoded = decodeDraft(encoded);
      expect(decoded.stagedTags, [
        Tag(id: 'provisional', name: 'New tag', color: 0xFFFF0000),
      ]);
    });

    test('figure draft assumedSubject round-trips (#460)', () {
      final snapshot = _minimalSnapshot();
      final withDrafts = EditorSnapshot(
        title: snapshot.title,
        hook: snapshot.hook,
        notes: snapshot.notes,
        phrase: snapshot.phrase,
        formationDetail: snapshot.formationDetail,
        form: snapshot.form,
        formationShape: snapshot.formationShape,
        progression: snapshot.progression,
        status: snapshot.status,
        authorIds: snapshot.authorIds,
        tagIds: snapshot.tagIds,
        tunes: snapshot.tunes,
        links: snapshot.links,
        sourceCitations: snapshot.sourceCitations,
        customValues: snapshot.customValues,
        figureDrafts: const [
          FigureDraftSnapshot(
            id: 'f-assumed',
            move: 'allemande',
            params: {'who': 'neighbors', 'hand': 'left'},
            note: '',
            progression: false,
            schemaVersion: figureSchemaVersion,
            assumedSubject: true,
          ),
          FigureDraftSnapshot(
            id: 'f-stated',
            move: 'swing',
            params: {'who': 'partners'},
            note: '',
            progression: false,
            schemaVersion: figureSchemaVersion,
          ),
        ],
      );

      final encoded = encodeDraft(withDrafts);
      // Additive shape: written only for the assumed draft.
      expect(encoded, contains('"assumedSubject":true'));

      final decoded = decodeDraft(encoded);
      final assumed = decoded.figureDrafts.firstWhere(
        (d) => d.id == 'f-assumed',
      );
      final stated = decoded.figureDrafts.firstWhere((d) => d.id == 'f-stated');
      expect(assumed.assumedSubject, isTrue);
      expect(stated.assumedSubject, isFalse);
    });

    test('figure draft enteredNew round-trips through autosave and undo '
        '(taxonomy v40)', () {
      final entered = FigureDraft(
        move: 'pass_by',
        params: {'who': ParamVocab.unspecified},
      )..enteredNew = true;
      final loaded = FigureDraft(move: 'pass_through');
      final snapshot = _minimalSnapshot(
        figureDrafts: [
          FigureDraftSnapshot.fromDraft(entered),
          FigureDraftSnapshot.fromDraft(loaded),
        ],
      );

      final encoded = encodeDraft(snapshot);
      // Additive shape: written only for the entered draft.
      expect('"enteredNew":true'.allMatches(encoded), hasLength(1));

      final decoded = decodeDraft(encoded);
      expect(decoded.figureDrafts[0].enteredNew, isTrue);
      expect(decoded.figureDrafts[1].enteredNew, isFalse);
      // Undo restores a draft from its snapshot.
      expect(decoded.figureDrafts[0].toDraft().enteredNew, isTrue);
      expect(entered.clone().enteredNew, isTrue);
    });

    test('what a row was read from is kept across undo and not stored '
        '(ADR-015)', () {
      final reading = LineReading(
        typed: 'Gents zork',
        line: 'role1s zork',
        figures: const [],
        hasReason: true,
      );
      final draft = FigureDraft(move: 'swing')..markReadFrom(reading);
      final snapshot = _minimalSnapshot(
        figureDrafts: [FigureDraftSnapshot.fromDraft(draft)],
      );
      final undone = snapshot.figureDrafts.single.toDraft();
      expect(undone.readFrom?.reading, same(reading));
      final encoded = encodeDraft(snapshot);
      expect(encoded, isNot(contains('zork')));
      expect(decodeDraft(encoded).figureDrafts.single.readFrom, isNull);
      // A duplicate wasn't typed.
      expect(draft.clone().readFrom, isNull);
    });

    test('decoding a draft normalizes legacy figure identifiers', () {
      final snapshot = _minimalSnapshot(
        figureDrafts: const [
          FigureDraftSnapshot(
            id: 'f-legacy',
            move: 'circle',
            params: {'turn': 'right', 'places': 3},
            note: '',
            progression: false,
            schemaVersion: figureSchemaVersion,
          ),
        ],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));
      final figure = decoded.figureDrafts.single;
      expect(figure.move, 'circle');
      expect(figure.params['direction'], 'right');
      expect(figure.params, isNot(contains('turn')));
    });

    test('figure draft customOrigin round-trips (#419)', () {
      final snapshot = _minimalSnapshot();
      final withDrafts = EditorSnapshot(
        title: snapshot.title,
        hook: snapshot.hook,
        notes: snapshot.notes,
        phrase: snapshot.phrase,
        formationDetail: snapshot.formationDetail,
        form: snapshot.form,
        formationShape: snapshot.formationShape,
        progression: snapshot.progression,
        status: snapshot.status,
        authorIds: snapshot.authorIds,
        tagIds: snapshot.tagIds,
        tunes: snapshot.tunes,
        links: snapshot.links,
        sourceCitations: snapshot.sourceCitations,
        customValues: snapshot.customValues,
        figureDrafts: const [
          FigureDraftSnapshot(
            id: 'f-gap',
            move: customMove,
            params: {'text': 'kept verbatim'},
            note: '',
            progression: false,
            schemaVersion: figureSchemaVersion,
            customOrigin: CustomOrigin.importGap,
          ),
          FigureDraftSnapshot(
            id: 'f-user',
            move: customMove,
            params: {'text': 'my own call'},
            note: '',
            progression: false,
            schemaVersion: figureSchemaVersion,
          ),
        ],
      );

      final encoded = encodeDraft(withDrafts);
      // Additive shape: written only for the parser-gap custom.
      expect(encoded, contains('"customOrigin":"importGap"'));

      final decoded = decodeDraft(encoded);
      final gap = decoded.figureDrafts.firstWhere((d) => d.id == 'f-gap');
      final user = decoded.figureDrafts.firstWhere((d) => d.id == 'f-user');
      expect(gap.customOrigin, CustomOrigin.importGap);
      expect(user.customOrigin, CustomOrigin.userEntered);
    });

    test('figure draft wordingOverride round-trips (#822)', () {
      final snapshot = _minimalSnapshot(
        figureDrafts: const [
          FigureDraftSnapshot(
            id: 'f-wording',
            move: 'swing',
            params: {'who': 'partners'},
            note: '',
            progression: false,
            schemaVersion: figureSchemaVersion,
            wordingOverride: 'A custom line.',
          ),
        ],
      );

      final encoded = encodeDraft(snapshot);
      expect(encoded, contains('"wordingOverride":"A custom line."'));
      expect(
        decodeDraft(encoded).figureDrafts.single.wordingOverride,
        'A custom line.',
      );
    });

    test('a legacy/garbage customOrigin decodes to userEntered', () {
      const legacy =
          '{"v":6,"title":"T","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":'
          '"dupleImproper","progression":"single","status":"active",'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[{"id":"f1","move":"custom",'
          '"params":{"text":"x"},"note":"","progression":false,'
          '"sv":1,"customOrigin":"bogus"}]}';
      final decoded = decodeDraft(legacy);
      expect(
        decoded.figureDrafts.single.customOrigin,
        CustomOrigin.userEntered,
      );
    });

    test('a legacy figure draft without assumedSubject decodes to false', () {
      const legacy =
          '{"v":6,"title":"T","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":'
          '"dupleImproper","progression":"single","status":"active",'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[{"id":"f1","move":"swing",'
          '"params":{"who":"partners"},"note":"","progression":false,'
          '"sv":1}]}';
      final decoded = decodeDraft(legacy);
      expect(decoded.figureDrafts.single.assumedSubject, isFalse);
    });

    test('level and mixedLevel round-trip', () {
      final snapshot = EditorSnapshot(
        title: 'Test',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        form: DanceForm.contra,
        formationShape: FormationShape.dupleImproper,
        progression: Progression.single,
        status: DanceStatus.active,
        level: DanceLevel.advanced,
        mixedLevel: true,
        authorIds: const [],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.level, DanceLevel.advanced);
      expect(decoded.mixedLevel, isTrue);
    });

    test('mixer round-trips (issue #732)', () {
      final snapshot = EditorSnapshot(
        title: 'Test',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        form: DanceForm.contra,
        formationShape: FormationShape.circleMixer,
        progression: Progression.single,
        status: DanceStatus.active,
        mixer: true,
        authorIds: const [],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );

      final encoded = encodeDraft(snapshot);
      expect(encoded, contains('"mixer":true'));
      expect(decodeDraft(encoded).mixer, isTrue);
    });

    test('an older draft with no mixer key decodes to false (issue #732)', () {
      // A v8 draft predates the mixer field entirely; the key is absent and
      // must default to false (why the additive change needs no data upgrade).
      const v8Json =
          '{"v":8,"title":"Old","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","mixedLevel":false,'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"sourceCitations":[],"customValues":{},"figureDrafts":[]}';
      final decoded = decodeDraft(v8Json);
      expect(decoded.mixer, isFalse);
    });

    test('unspecified level is omitted and decodes back to null', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"level"')));
      final decoded = decodeDraft(encoded);
      expect(decoded.level, isNull);
      expect(decoded.mixedLevel, isFalse);
    });

    test('v2 draft (no level/mixedLevel) decodes to null/false', () {
      const v2Json =
          '{"v":2,"title":"Old","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","authorIds":[],"tagIds":[],'
          '"tunes":[],"links":[],"customValues":{},"figureDrafts":[]}';
      final decoded = decodeDraft(v2Json);
      expect(decoded.level, isNull);
      expect(decoded.mixedLevel, isFalse);
    });

    test('rejects a future version (v > _kDraftVersion)', () {
      // A draft written by a newer version of the app must be rejected so we
      // never silently mangle data from a schema we don't understand.
      const futureJson =
          '{"v":99,"title":"Future","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","authorIds":[],"tagIds":[],'
          '"tunes":[],"links":[],"customValues":{},"figureDrafts":[]}';

      expect(() => decodeDraft(futureJson), throwsA(isA<FormatException>()));
    });

    test('v1 draft is forward-compatible: URL-kind links are preserved', () {
      // v1→v2 only added an optional targetDanceId to links.  A v1 autosave
      // draft (URL-only links, no relatedDance) must survive an app upgrade
      // so the user does not lose in-progress work.
      const v1Json =
          '{"v":1,"title":"Old Draft","hook":"A hook","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","authorIds":["a1"],'
          '"tagIds":[],"tunes":[],'
          '"links":[{"id":"l1","kind":"source","url":"https://example.com","label":"src"}],'
          '"preservedLinks":[],"customValues":{},"figureDrafts":[]}';

      final decoded = decodeDraft(v1Json);

      expect(decoded.title, 'Old Draft');
      expect(decoded.hook, 'A hook');
      expect(decoded.authorIds, ['a1']);
      expect(decoded.links, hasLength(1));
      expect(decoded.links.single.kind, LinkKind.source);
      expect(decoded.links.single.url, 'https://example.com');
      expect(decoded.links.single.label, 'src');
      expect(decoded.links.single.targetDanceId, isNull);
    });

    test('unknown top-level keys are silently ignored', () {
      // Insert a future key the current codec doesn't know about.
      final encoded = encodeDraft(
        _minimalSnapshot(),
      ).replaceFirst('"v":6', '"v":6,"futureKey":"ignored"');
      final decoded = decodeDraft(encoded);
      expect(decoded.title, 'Test');
    });

    test('composedOn / revisedOn round-trip partial precisions', () {
      final snapshot = EditorSnapshot(
        title: 'Test',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        form: DanceForm.contra,
        formationShape: FormationShape.dupleImproper,
        progression: Progression.single,
        status: DanceStatus.active,
        composedOn: PartialDate(1989),
        revisedOn: PartialDate(2004, 3, 15),
        authorIds: const [],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.composedOn, PartialDate(1989));
      expect(decoded.revisedOn, PartialDate(2004, 3, 15));
    });

    test('unspecified dates are omitted and decode back to null', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"composedOn"')));
      expect(encoded, isNot(contains('"revisedOn"')));
      final decoded = decodeDraft(encoded);
      expect(decoded.composedOn, isNull);
      expect(decoded.revisedOn, isNull);
    });

    test('v3 draft (no composed/revised dates) decodes to null', () {
      const v3Json =
          '{"v":3,"title":"Old","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","mixedLevel":false,'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[]}';
      final decoded = decodeDraft(v3Json);
      expect(decoded.composedOn, isNull);
      expect(decoded.revisedOn, isNull);
    });

    test('ECD fields round-trip: meter, key, improper and interpretation '
        '(ADR-006 §12.1 F2, F3; §9.2 point 7)', () {
      final snapshot = EditorSnapshot(
        title: 'Test',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        meter: '3/2',
        musicalKey: 'G minor',
        form: DanceForm.ecd,
        formationShape: FormationShape.dupleMinor,
        improper: true,
        progression: Progression.single,
        status: DanceStatus.active,
        interpretedOn: PartialDate(1975),
        authorIds: const ['playford'],
        interpreterIds: const ['pat', 'other'],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.meter, '3/2');
      expect(decoded.musicalKey, 'G minor');
      expect(decoded.improper, isTrue);
      expect(decoded.interpretedOn, PartialDate(1975));
      expect(decoded.interpreterIds, ['pat', 'other']);
      expect(decoded.authorIds, ['playford']);
    });

    test('ECD fields are omitted when unset and decode to their defaults', () {
      final encoded = encodeDraft(_minimalSnapshot());
      for (final key in [
        'meter',
        'musicalKey',
        'improper',
        'interpretedOn',
        'interpreterIds',
      ]) {
        expect(encoded, isNot(contains('"$key"')), reason: key);
      }
      final decoded = decodeDraft(encoded);
      expect(decoded.meter, '');
      expect(decoded.musicalKey, '');
      expect(decoded.improper, isFalse);
      expect(decoded.interpretedOn, isNull);
      expect(decoded.interpreterIds, isEmpty);
    });

    test('the square fields round-trip, texts as typed, and are omitted at '
        'their defaults (ADR-007 §8.1)', () {
      final encoded = encodeDraft(_minimalSnapshot());
      for (final key in [
        'squareKind',
        'repeatOrder',
        'repeatOrderText',
        'newPartner',
        'newPartnerText',
        'singing',
        'freeForm',
      ]) {
        expect(encoded, isNot(contains('"$key"')), reason: key);
      }
      final empty = decodeDraft(encoded);
      expect(empty.squareKind, SquareKind.main);
      expect(empty.repeatOrder, SquareRepeatOrder.unstated);
      expect(empty.newPartner, SquareNewPartner.unstated);
      expect(empty.singing, isFalse);
      expect(empty.freeForm, isNull);

      final snapshot = EditorSnapshot(
        title: 'Circle Three Quarters',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        squareKind: SquareKind.breakPart,
        repeatOrder: SquareRepeatOrder.allFour,
        // Kept as typed even off `other`, so moving the dropdown back
        // restores it.
        repeatOrderText: 'half typed ',
        newPartner: SquareNewPartner.other,
        newPartnerText: 'The original corner',
        singing: true,
        // Off for a break, which the kind would leave phrased anyway: a
        // stated false still round-trips.
        freeForm: false,
        form: DanceForm.square,
        formationShape: FormationShape.square,
        progression: Progression.none,
        status: DanceStatus.active,
        authorIds: const [],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );
      final encodedSquare = encodeDraft(snapshot);
      expect(encodedSquare, contains('"squareKind":"break"'));
      expect(encodedSquare, contains('"repeatOrder":"allFour"'));
      final decoded = decodeDraft(encodedSquare);
      expect(decoded.squareKind, SquareKind.breakPart);
      expect(decoded.repeatOrder, SquareRepeatOrder.allFour);
      expect(decoded.repeatOrderText, 'half typed ');
      expect(decoded.newPartner, SquareNewPartner.other);
      expect(decoded.newPartnerText, 'The original corner');
      expect(decoded.singing, isTrue);
      expect(decoded.freeForm, isFalse);
    });

    test('an unknown square value decodes as the default', () {
      final json = jsonDecode(encodeDraft(_minimalSnapshot())) as Map;
      json['squareKind'] = 'medley';
      json['newPartner'] = 'nextButOne';
      final decoded = decodeDraft(jsonEncode(json));
      expect(decoded.squareKind, SquareKind.main);
      expect(decoded.newPartner, SquareNewPartner.unstated);
    });

    test('other titles and the Barnes reference round-trip as typed, and '
        'are omitted when empty', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"alternateTitles"')));
      expect(encoded, isNot(contains('"barnesReference"')));
      final empty = decodeDraft(encoded);
      expect(empty.alternateTitles, '');
      expect(empty.barnesReference, '');

      final snapshot = EditorSnapshot(
        title: 'Money Musk',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        alternateTitles: 'Monymusk\n  half typed',
        barnesReference: 'BIII p. 92',
        form: DanceForm.ecd,
        formationShape: FormationShape.tripleMinor,
        progression: Progression.single,
        status: DanceStatus.active,
        authorIds: const [],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );
      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.alternateTitles, 'Monymusk\n  half typed');
      expect(decoded.barnesReference, 'BIII p. 92');
    });

    test('the tempo round-trips as typed, and is omitted when empty '
        '(#2969)', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"tempo"')));
      expect(decodeDraft(encoded).tempo, '');

      final json = jsonDecode(encoded) as Map;
      json['tempo'] = '112';
      expect(
        jsonDecode(encodeDraft(decodeDraft(jsonEncode(json))))['tempo'],
        '112',
      );
    });

    test('the stated beats per bar round-trips as typed, and is omitted '
        'when empty (#2970)', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"beatsPerBar"')));
      expect(decodeDraft(encoded).beatsPerBar, '');

      final json = jsonDecode(encoded) as Map;
      json['beatsPerBar'] = '2';
      expect(
        jsonDecode(encodeDraft(decodeDraft(jsonEncode(json))))['beatsPerBar'],
        '2',
      );
    });

    test('rating round-trips', () {
      final snapshot = EditorSnapshot(
        title: 'Test',
        hook: '',
        notes: '',
        phrase: '',
        formationDetail: '',
        form: DanceForm.contra,
        formationShape: FormationShape.dupleImproper,
        progression: Progression.single,
        status: DanceStatus.active,
        rating: 4,
        authorIds: const [],
        tagIds: const [],
        tunes: const [],
        links: const [],
        sourceCitations: const [],
        customValues: const {},
        figureDrafts: const [],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.rating, 4);
    });

    test('unrated is omitted and decodes back to null', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"rating"')));
      final decoded = decodeDraft(encoded);
      expect(decoded.rating, isNull);
    });

    test('v4 draft (no rating) decodes to null', () {
      const v4Json =
          '{"v":4,"title":"Old","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","mixedLevel":false,'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[]}';
      final decoded = decodeDraft(v4Json);
      expect(decoded.rating, isNull);
    });

    test('rejects an out-of-range rating', () {
      const badJson =
          '{"v":5,"title":"Bad","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","rating":6,'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[]}';
      expect(() => decodeDraft(badJson), throwsA(isA<FormatException>()));
    });

    test('sourceCitations round-trip with page and number', () {
      final snapshot = _minimalSnapshot(
        sourceCitations: [
          SourceCitation(sourceId: 's1', page: '12-14', number: 'A1'),
          SourceCitation(sourceId: 's2'),
        ],
      );

      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.sourceCitations, hasLength(2));
      final first = decoded.sourceCitations.first;
      expect(first.sourceId, 's1');
      expect(first.page, '12-14');
      expect(first.number, 'A1');
      final second = decoded.sourceCitations[1];
      expect(second.sourceId, 's2');
      expect(second.page, isNull);
      expect(second.number, isNull);
    });

    test('no sourceCitations is omitted and decodes back to empty', () {
      final encoded = encodeDraft(_minimalSnapshot());
      expect(encoded, isNot(contains('"sourceCitations"')));
      final decoded = decodeDraft(encoded);
      expect(decoded.sourceCitations, isEmpty);
    });

    test('v5 draft (no sourceCitations) decodes to empty list', () {
      const v5Json =
          '{"v":5,"title":"Old","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active","mixedLevel":false,'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[]}';
      final decoded = decodeDraft(v5Json);
      expect(decoded.sourceCitations, isEmpty);
    });

    test('rejects a malformed sourceCitation (missing sourceId)', () {
      const badJson =
          '{"v":6,"title":"Bad","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active",'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"sourceCitations":[{"page":"12"}],'
          '"customValues":{},"figureDrafts":[]}';
      expect(() => decodeDraft(badJson), throwsA(isA<FormatException>()));
    });

    test('rejects sourceCitations that is not an array', () {
      const badJson =
          '{"v":6,"title":"Bad","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active",'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"sourceCitations":"nope",'
          '"customValues":{},"figureDrafts":[]}';
      expect(() => decodeDraft(badJson), throwsA(isA<FormatException>()));
    });

    test('walkthrough round-trips (v7)', () {
      final snapshot = _minimalSnapshotWith(
        walkthrough: 'A1: balance and swing.\nB1: circle left.',
      );
      final decoded = decodeDraft(encodeDraft(snapshot));
      expect(decoded.walkthrough, 'A1: balance and swing.\nB1: circle left.');
    });

    test('an empty walkthrough is omitted from the encoded JSON', () {
      final json = encodeDraft(_minimalSnapshotWith(walkthrough: ''));
      expect(json.contains('walkthrough'), isFalse);
    });

    test('a pre-walkthrough (v6) draft decodes with an empty walkthrough', () {
      const v6Json =
          '{"v":6,"title":"Old","hook":"","notes":"","phrase":"",'
          '"formationDetail":"","form":"contra","formationShape":"dupleImproper",'
          '"progression":"single","status":"active",'
          '"authorIds":[],"tagIds":[],"tunes":[],"links":[],'
          '"customValues":{},"figureDrafts":[]}';
      expect(decodeDraft(v6Json).walkthrough, '');
    });
  });
}

EditorSnapshot _minimalSnapshotWith({required String walkthrough}) =>
    EditorSnapshot(
      title: 'Test',
      hook: '',
      notes: '',
      walkthrough: walkthrough,
      phrase: '',
      formationDetail: '',
      form: DanceForm.contra,
      formationShape: FormationShape.dupleImproper,
      progression: Progression.single,
      status: DanceStatus.active,
      authorIds: const [],
      tagIds: const [],
      tunes: const [],
      links: const [],
      sourceCitations: const [],
      customValues: const {},
      figureDrafts: const [],
    );
