import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';
import '../figures_support.dart';
import '../storage/test_database.dart';

/// Fixtures + tests for [CallersBoxAdapter].
///
/// Most fixtures are **synthetic** — hand-built to the documented TCB schema
/// (`docs/research/callersbox.md`) — plus one **real** id=1 example
/// ("The Nice Combination", Gene Hubert) captured verbatim from
/// `dance.php?id=1&format=JSON` (trimmed to the fields the adapter reads).

/// Builds a TCB dance map. Any field left null is omitted.
Map<String, Object?> _dance({
  Object? id = '42',
  String? name = 'Test Dance',
  List<String>? authors,
  List<String>? interpretedBy,
  String? permission = 'full',
  String? formationBase,
  String? formationDetail,
  String? direction,
  String? mixer,
  String? progression,
  String? phraseStructure,
  List<String>? callingNotes,
  List<String>? otherNames,
  List<String>? music,
  List<String>? tunes,
  List<Map<String, Object?>>? appearances,
  List<Map<String, Object?>>? phrases,
}) {
  final map = <String, Object?>{};
  if (id != null) map['ID'] = id;
  if (name != null) map['Name'] = name;
  if (authors != null) map['Authors'] = authors;
  if (interpretedBy != null) map['InterpretedBy'] = interpretedBy;
  if (permission != null) map['Permission'] = permission;
  if (formationBase != null) map['FormationBase'] = formationBase;
  if (formationDetail != null) map['FormationDetail'] = formationDetail;
  if (direction != null) map['Direction'] = direction;
  if (mixer != null) map['Mixer?'] = mixer;
  if (progression != null) map['Progression'] = progression;
  if (phraseStructure != null) map['PhraseStructure'] = phraseStructure;
  if (callingNotes != null) map['CallingNotes'] = callingNotes;
  if (otherNames != null) map['OtherNames'] = otherNames;
  if (music != null) map['Music'] = music;
  if (tunes != null) map['Tunes'] = tunes;
  if (appearances != null) map['Appearances'] = appearances;
  if (phrases != null) map['phrases'] = phrases;
  return map;
}

Map<String, Object?> _phrase(String name, List<String> figures) => {
  'name': name,
  'figures': figures,
};

Future<StructuredDraft> _importOne(String payload) async {
  final adapter = CallersBoxAdapter();
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  final raw = await adapter.fetch(discovered.single);
  return adapter.parse(raw);
}

/// The custom-figure text ([customFigure] stores it in `params['text']`).
String _text(Figure f) => f.params['text'] as String;

/// The real id=1 record, trimmed to the fields the adapter reads.
const String _realId1 = '''
{
  "request": "http://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1&format=JSON",
  "download_date": "2026-07-16T05:47:04+00:00",
  "ID": "1",
  "Name": "The Nice Combination",
  "Authors": ["Gene Hubert"],
  "InterpretedBy": [],
  "Permission": "full",
  "Status": "",
  "BasedOn": [],
  "FormationBase": "Duple Minor - Improper",
  "FormationDetail": "",
  "Progression": "Single",
  "Direction": "",
  "PhraseStructure": "",
  "Music": [],
  "Tunes": [],
  "phrases": [
    {"name": "A1", "figures": ["(4) Neighbor balance", "(12) Neighbor swing"]},
    {"name": "A2", "figures": ["(6) In a line of four, go down the hall (M1-W2-M2-W1)", "(2) Neighbor turn as couples", "(6) In a line of four, go up the hall (W2-M1-W1-M2)", "(2) Bend the line"]},
    {"name": "B1", "figures": ["(6) Circle left 3/4", "(10) Partner swing"]},
    {"name": "B2", "figures": ["(8) Ladies chain to neighbor", "(8) Star left 1"]}
  ],
  "CallingNotes": [],
  "Appearances": [{"source": "Dizzy Dances, Volume II", "p": "6"}],
  "OtherNames": []
}
''';

/// The real id=1006 record ("Pass Thru Two {variant}", Gene Hubert), captured
/// verbatim from `dance.php?id=1006&format=JSON` (trimmed to the fields the
/// adapter reads). Its B2 hey `(16) Hey (WR;PL;MR;N1L;WR;PL;MR;N1L~)` is the
/// #308 regression case: the `N1L` pass (current neighbor) must decode rather
/// than fall to custom.
const String _realId1006 = '''
{
  "request": "http://www.ibiblio.org/contradance/thecallersbox/dance.php?id=1006&format=JSON",
  "download_date": "2026-03-06T23:51:44+00:00",
  "ID": "1006",
  "Name": "Pass Thru Two {variant}",
  "Authors": ["Gene Hubert"],
  "InterpretedBy": [],
  "Permission": "full",
  "Status": "",
  "BasedOn": [],
  "FormationBase": "Duple Minor - Improper",
  "FormationDetail": "",
  "Progression": "Single",
  "Direction": "",
  "PhraseStructure": "",
  "Music": [],
  "Tunes": [],
  "phrases": [
    {"name": "A1", "figures": ["(8) Circle left 1", "(8) Neighbor do-si-do"]},
    {"name": "A2", "figures": ["(2) Pass through along (N1R)", "(2) Pass through along (N2R)", "(4) N3 neighbor balance (RH)", "(4) N3 neighbor box the gnat", "(2) Pass through along (N3R)", "(2) Pass through along (N2R)"]},
    {"name": "B1", "figures": ["(16) N1 neighbor swing"]},
    {"name": "B2", "figures": ["(16) Hey (WR;PL;MR;N1L;WR;PL;MR;N1L~)"]}
  ],
  "CallingNotes": [],
  "Appearances": [{"source": "Dizzy Dances, Volume II", "p": "9"}],
  "OtherNames": []
}
''';

/// The real id=10882 record ("Winter in Summerland", Jeff Spero & James Hutson),
/// captured verbatim from `dance.php?id=10882&format=JSON` (trimmed to the fields
/// the adapter reads). Its A2 `(4) Pass the ocean` / `(4) Balance wave of four
/// (NR,WL)` is the #577 regression case: the trailing balance-wave must fold into
/// the ocean's `balance: true` (beats 4 + 4 = 8) rather than emit as its own
/// custom figure. B2's `(4) Partner balance` / `(12) Partner swing` must still
/// fold the leading balance into the swing (Fold 1, unaffected).
const String _realId10882 = '''
{
  "request": "http://www.ibiblio.org/contradance/thecallersbox/dance.php?id=10882&format=JSON",
  "download_date": "2026-07-30T08:00:59+00:00",
  "ID": "10882",
  "Name": "Winter in Summerland",
  "Authors": ["Jeff Spero", "James Hutson"],
  "InterpretedBy": [],
  "Permission": "full",
  "Status": "",
  "BasedOn": [],
  "FormationBase": "Duple Minor - Becket",
  "FormationDetail": "",
  "Progression": "Single",
  "Direction": "CW",
  "PhraseStructure": "",
  "Music": [],
  "Tunes": [],
  "phrases": [
    {"name": "A1", "figures": ["(8) Men allemande left 1 & 1/2", "(8) Neighbor swing"]},
    {"name": "A2", "figures": ["(8) In long lines, go forward and back", "(4) Pass the ocean", "(4) Balance wave of four (NR,WL)"]},
    {"name": "B1", "figures": ["(4) Walk forward to N2", "(12) Hey 3/4 (N2R;ML;PR;WL;N2R;ML)"]},
    {"name": "B2", "figures": ["(4) Partner balance", "(12) Partner swing"]}
  ],
  "CallingNotes": [],
  "Appearances": [{"source": "2012 RPDLW syllabus", "lo": "#page=31", "p": "29"}],
  "OtherNames": []
}
''';

void main() {
  group('CallersBoxAdapter', () {
    test('source is ProvenanceSource.callersbox', () {
      expect(CallersBoxAdapter().source, ProvenanceSource.callersbox);
    });

    // Issue #444: imported text must be scrubbed of control/bidi/format
    // spoofing characters at ingress, before it is stored.
    group('import text sanitization (issue #444)', () {
      // U+202E RIGHT-TO-LEFT OVERRIDE, U+200B ZERO WIDTH SPACE,
      // U+0007 BEL (C0 control), U+200F RIGHT-TO-LEFT MARK.
      const rlo = '\u202E';
      const zwsp = '\u200B';
      const bel = '\u0007';
      const rlm = '\u200F';

      test('strips bidi/control/format chars from the stored title', () async {
        final draft = await _importOne(
          jsonEncode(_dance(id: '1', name: 'Good${rlo}Title$bel$zwsp!')),
        );
        expect(draft.dance.title, 'GoodTitle!');
      });

      test(
        'strips embedded newline/tab from the title (single-line)',
        () async {
          final draft = await _importOne(
            jsonEncode(_dance(id: '1', name: 'Foo\nBar\tBaz')),
          );
          expect(draft.dance.title, 'FooBarBaz');
          expect(draft.dance.title, isNot(contains('\n')));
          expect(draft.dance.title, isNot(contains('\t')));
        },
      );

      test('newline in name yields a stable external id at discover', () async {
        final adapter = CallersBoxAdapter();
        final records = await adapter.discover(
          // No ID → external id is derived from the (sanitized) name.
          ImportRequest(
            payload: jsonEncode(_dance(id: null, name: 'Foo\nBar')),
          ),
        );
        expect(records.single.externalId, 'name:foobar');
        expect(records.single.label, 'FooBar');
      });

      test('strips spoofing chars from author names', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              id: '1',
              authors: ['Folk${rlo}Process', '${rlm}Roast Chestnut'],
            ),
          ),
        );
        expect(draft.authorNames, ['FolkProcess', 'Roast Chestnut']);
      });

      test('strips spoofing chars from formation detail', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              id: '1',
              formationBase: 'Improper$bel',
              formationDetail: 'chestnut$zwsp',
            ),
          ),
        );
        expect(draft.dance.formation.detail, isNot(contains(bel)));
        expect(draft.dance.formation.detail, isNot(contains(zwsp)));
        expect(draft.dance.formation.detail, 'chestnut');
      });

      test('strips spoofing chars from calling notes', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(id: '1', callingNotes: ['A note$rlo with$zwsp overrides']),
          ),
        );
        expect(draft.dance.callingNotes, isNot(contains(rlo)));
        expect(draft.dance.callingNotes, isNot(contains(zwsp)));
        expect(draft.dance.callingNotes, contains('A note with overrides'));
      });
    });

    group('discover', () {
      test('throws on null payload', () {
        expect(
          () => CallersBoxAdapter().discover(const ImportRequest()),
          throwsA(
            isA<ImportError>().having(
              (e) => e.stage,
              'stage',
              ImportStage.discover,
            ),
          ),
        );
      });

      test('throws on blank payload', () {
        expect(
          () =>
              CallersBoxAdapter().discover(const ImportRequest(payload: '  ')),
          throwsA(isA<ImportError>()),
        );
      });

      test('throws on undecodable JSON', () {
        expect(
          () => CallersBoxAdapter().discover(
            const ImportRequest(payload: '{not json'),
          ),
          throwsA(
            isA<ImportError>().having(
              (e) => e.stage,
              'stage',
              ImportStage.discover,
            ),
          ),
        );
      });

      test('throws when payload is not a TCB dance', () {
        expect(
          () => CallersBoxAdapter().discover(
            const ImportRequest(payload: '{"foo": "bar"}'),
          ),
          throwsA(isA<ImportError>()),
        );
      });

      test('throws on an empty array', () {
        expect(
          () =>
              CallersBoxAdapter().discover(const ImportRequest(payload: '[]')),
          throwsA(isA<ImportError>()),
        );
      });

      test('discovers a single dance (externalId=ID, label=Name)', () async {
        final adapter = CallersBoxAdapter();
        final records = await adapter.discover(
          ImportRequest(
            payload: jsonEncode(_dance(id: '7', name: 'Solo')),
          ),
        );
        expect(records, hasLength(1));
        expect(records.single.externalId, '7');
        expect(records.single.label, 'Solo');
      });

      test('discovers an array of dances', () async {
        final adapter = CallersBoxAdapter();
        final records = await adapter.discover(
          ImportRequest(
            payload: jsonEncode([
              _dance(id: '1', name: 'One'),
              _dance(id: '2', name: 'Two'),
            ]),
          ),
        );
        expect(records.map((r) => r.externalId), ['1', '2']);
        expect(records.map((r) => r.label), ['One', 'Two']);
      });

      test('discovers a {dances:[...]} wrapper', () async {
        final adapter = CallersBoxAdapter();
        final records = await adapter.discover(
          ImportRequest(
            payload: jsonEncode({
              'dances': [_dance(id: '9', name: 'Wrapped')],
            }),
          ),
        );
        expect(records.single.externalId, '9');
      });

      test('filters non-dance elements out of a mixed array', () async {
        final adapter = CallersBoxAdapter();
        final records = await adapter.discover(
          ImportRequest(
            payload: jsonEncode([
              {'not': 'a dance'},
              _dance(id: '5', name: 'Real'),
              'junk',
            ]),
          ),
        );
        expect(records, hasLength(1));
        expect(records.single.externalId, '5');
        expect(records.single.label, 'Real');
      });

      test('throws when an array has no dance-like elements', () {
        expect(
          () => CallersBoxAdapter().discover(
            ImportRequest(
              payload: jsonEncode([
                {'not': 'a dance'},
                'junk',
              ]),
            ),
          ),
          throwsA(isA<ImportError>()),
        );
      });

      test('a failed discover clears prior state', () async {
        final adapter = CallersBoxAdapter();
        await adapter.discover(
          ImportRequest(payload: jsonEncode(_dance(id: '1'))),
        );
        await expectLater(
          adapter.discover(const ImportRequest(payload: '{bad')),
          throwsA(isA<ImportError>()),
        );
        // The stale record must not be fetchable after a failed discover.
        await expectLater(
          adapter.fetch(
            const DiscoveredRecord(
              source: ProvenanceSource.callersbox,
              locator: {'index': 0},
            ),
          ),
          throwsA(isA<ImportError>()),
        );
      });
    });

    group('fetch', () {
      test('re-serializes a self-contained record with permission', () async {
        final adapter = CallersBoxAdapter();
        final discovered = await adapter.discover(
          ImportRequest(
            payload: jsonEncode(_dance(id: '3', permission: 'search')),
          ),
        );
        final raw = await adapter.fetch(discovered.single);
        expect(raw.source, ProvenanceSource.callersbox);
        expect(raw.externalId, '3');
        expect(raw.permission, 'search');
        expect(raw.contentType, 'application/json');
        expect(jsonDecode(raw.payload), isA<Map<String, dynamic>>());
      });

      test('throws on a bad locator', () {
        expect(
          () => CallersBoxAdapter().fetch(
            const DiscoveredRecord(source: ProvenanceSource.callersbox),
          ),
          throwsA(
            isA<ImportError>().having(
              (e) => e.stage,
              'stage',
              ImportStage.fetch,
            ),
          ),
        );
      });
    });

    group('parse — metadata', () {
      test('maps Name → title', () async {
        final draft = await _importOne(
          jsonEncode(_dance(name: 'The Nice Combination')),
        );
        expect(draft.dance.title, 'The Nice Combination');
      });

      test(
        'stores only separate FormationDetail for a recognized shape',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                formationBase: 'Duple Minor - Improper',
                formationDetail: 'chestnut\nvariant',
              ),
            ),
          );
          expect(draft.dance.formation.shape, FormationShape.dupleImproper);
          expect(draft.dance.formation.detail, 'chestnut variant');
        },
      );

      test('classifies progressed improper exactly', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              formationBase: 'Duple Minor - Progressed improper',
              formationDetail: 'chestnut',
            ),
          ),
        );
        expect(draft.dance.formation.shape, FormationShape.progressedImproper);
        expect(draft.dance.formation.detail, 'chestnut');
      });

      test('does not broaden progressed improper matching', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(formationBase: 'Duple Minor - Progressed improper variant'),
          ),
        );
        expect(draft.dance.formation.shape, FormationShape.dupleImproper);
      });

      test('classifies reverse progression improper exactly', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              formationBase: 'Duple Minor - Reverse progression improper',
              formationDetail: 'chestnut',
            ),
          ),
        );
        expect(
          draft.dance.formation.shape,
          FormationShape.reverseProgressionImproper,
        );
        expect(draft.dance.formation.detail, 'chestnut');
      });

      test('does not broaden reverse progression matching', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              formationBase:
                  'Duple Minor - Reverse progression improper variant',
            ),
          ),
        );
        expect(draft.dance.formation.shape, FormationShape.dupleImproper);
      });

      test('normalizes unclassified formation source and detail', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(formationBase: 'Zia', formationDetail: 'Ladies\u200B gypsy'),
          ),
        );
        expect(draft.dance.formation.shape, FormationShape.other);
        expect(draft.dance.formation.detail, 'Zia — role2s shoulder round');
      });

      test(
        'does not let FormationDetail classify an unknown FormationBase',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(formationBase: 'Zia', formationDetail: 'Improper'),
            ),
          );
          expect(draft.dance.formation.shape, FormationShape.other);
          expect(draft.dance.formation.detail, 'Zia — Improper');
          expect(
            draft.issues.any(
              (issue) => issue.code == 'callersbox_formation_unclassified',
            ),
            isTrue,
          );
        },
      );

      test('classifies Becket, and unknown → other + warning', () async {
        final becket = await _importOne(
          jsonEncode(_dance(formationBase: 'Duple Minor - Becket')),
        );
        expect(becket.dance.formation.shape, FormationShape.becketCw);

        final weird = await _importOne(
          jsonEncode(_dance(formationBase: 'Zia')),
        );
        expect(weird.dance.formation.shape, FormationShape.other);
        expect(
          weird.issues.any(
            (i) => i.code == 'callersbox_formation_unclassified',
          ),
          isTrue,
        );
      });

      test('classifies quadruplet formations', () async {
        final draft = await _importOne(
          jsonEncode(_dance(formationBase: 'Quadruplet')),
        );
        expect(draft.dance.formation.shape, FormationShape.quadruplet);
      });

      test('resolves Becket direction from the Direction field', () async {
        final ccw = await _importOne(
          jsonEncode(
            _dance(formationBase: 'Duple Minor - Becket', direction: 'CCW'),
          ),
        );
        expect(ccw.dance.formation.shape, FormationShape.becketCcw);

        final cw = await _importOne(
          jsonEncode(
            _dance(formationBase: 'Duple Minor - Becket', direction: 'CW'),
          ),
        );
        expect(cw.dance.formation.shape, FormationShape.becketCw);

        final blank = await _importOne(
          jsonEncode(
            _dance(formationBase: 'Duple Minor - Becket', direction: ''),
          ),
        );
        expect(blank.dance.formation.shape, FormationShape.becketCw);

        final weird = await _importOne(
          jsonEncode(
            _dance(
              formationBase: 'Duple Minor - Becket',
              direction: 'sideways',
            ),
          ),
        );
        expect(weird.dance.formation.shape, FormationShape.becketCw);
        expect(
          weird.issues.any((i) => i.code == 'callersbox_direction_unmapped'),
          isTrue,
        );
      });

      group('mixer inference (issue #732)', () {
        test('Mixer? == "Yes" sets mixer, regardless of formation', () async {
          // Explicit source flag on a non-mixer formation still counts.
          final d = await _importOne(
            jsonEncode(
              _dance(formationBase: 'Duple Minor - Improper', mixer: 'Yes'),
            ),
          );
          expect(d.dance.formation.shape, FormationShape.dupleImproper);
          expect(d.dance.mixer, isTrue);
        });

        test(
          'Mixer? is truthy case-insensitively and after trimming',
          () async {
            for (final raw in ['Yes', ' yes ', 'YES']) {
              final d = await _importOne(jsonEncode(_dance(mixer: raw)));
              expect(
                d.dance.mixer,
                isTrue,
                reason: 'Mixer? "$raw" should be true',
              );
            }
          },
        );

        test('blank Mixer? on a plain formation leaves mixer false', () async {
          final blank = await _importOne(
            jsonEncode(
              _dance(formationBase: 'Duple Minor - Improper', mixer: ''),
            ),
          );
          expect(blank.dance.mixer, isFalse);

          final absent = await _importOne(
            jsonEncode(_dance(formationBase: 'Duple Minor - Improper')),
          );
          expect(absent.dance.mixer, isFalse);
        });

        test(
          'does not widen truthiness beyond the source vocabulary',
          () async {
            // The corpus only ever has "" or "Yes"; "1"/"true" must NOT count.
            for (final raw in ['1', 'true', 'y']) {
              final d = await _importOne(jsonEncode(_dance(mixer: raw)));
              expect(
                d.dance.mixer,
                isFalse,
                reason: 'Mixer? "$raw" is outside the source vocabulary',
              );
            }
          },
        );

        test(
          'infers mixer for a blank-flag Circle Mixer (data-entry omission)',
          () async {
            // 21 Circle Mixers in the mirror have a blank Mixer? despite the
            // formation name. The formation-based inference corrects that.
            final d = await _importOne(
              jsonEncode(_dance(formationBase: 'Circle Mixer', mixer: '')),
            );
            expect(d.dance.formation.shape, FormationShape.circleMixer);
            expect(d.dance.mixer, isTrue);
          },
        );

        test(
          'infers mixer for a blank-flag Scatter Mixer (data-entry omission)',
          () async {
            final d = await _importOne(
              jsonEncode(_dance(formationBase: 'Scatter Mixer', mixer: '')),
            );
            expect(d.dance.formation.shape, FormationShape.scatterMixer);
            expect(d.dance.mixer, isTrue);
          },
        );

        test(
          'does NOT infer mixer for a Sicilian Circle (589 are non-mixers)',
          () async {
            // Inferring mixer from sicilianCircle would mislabel the corpus's
            // 589 correctly-non-mixer Sicilian Circles. Only an explicit
            // Mixer? == "Yes" flags a Sicilian Circle as a mixer.
            final blank = await _importOne(
              jsonEncode(_dance(formationBase: 'Sicilian Circle', mixer: '')),
            );
            expect(blank.dance.formation.shape, FormationShape.sicilianCircle);
            expect(blank.dance.mixer, isFalse);

            final flagged = await _importOne(
              jsonEncode(
                _dance(formationBase: 'Sicilian Circle', mixer: 'Yes'),
              ),
            );
            expect(flagged.dance.mixer, isTrue);
          },
        );
      });

      test('maps Progression best-effort', () async {
        final d = await _importOne(jsonEncode(_dance(progression: 'Double')));
        expect(d.dance.progression, Progression.double);

        final weird = await _importOne(
          jsonEncode(_dance(progression: 'Other-Weird')),
        );
        expect(weird.dance.progression, Progression.other);
        expect(
          weird.issues.any((i) => i.code == 'callersbox_progression_unmapped'),
          isTrue,
        );
      });

      test(
        'empty PhraseStructure → default; valid preserved; bad → warn',
        () async {
          final def = await _importOne(jsonEncode(_dance(phraseStructure: '')));
          expect(def.dance.phraseStructure.raw, '');

          final valid = await _importOne(
            jsonEncode(_dance(phraseStructure: '6*8*2')),
          );
          expect(valid.dance.phraseStructure.raw, '6*8*2');

          final bad = await _importOne(
            jsonEncode(_dance(phraseStructure: 'garbage')),
          );
          expect(bad.dance.phraseStructure.raw, '');
          expect(
            bad.issues.any(
              (i) => i.code == 'callersbox_phrase_structure_unreadable',
            ),
            isTrue,
          );

          // Syntactically valid but absurdly large: must not reach the
          // derived-index write as a 100M-label allocation.
          final huge = await _importOne(
            jsonEncode(_dance(phraseStructure: '100000000*1*1')),
          );
          expect(huge.dance.phraseStructure.raw, '');
          expect(
            huge.issues.any(
              (i) => i.code == 'callersbox_phrase_structure_unreadable',
            ),
            isTrue,
          );
        },
      );

      group('PhraseStructure with a trailing parenthesised note (#2366)', () {
        bool unreadable(StructuredDraft d) => d.issues.any(
          (i) => i.code == 'callersbox_phrase_structure_unreadable',
        );

        Future<StructuredDraft> importWith(String phraseStructure) =>
            _importOne(jsonEncode(_dance(phraseStructure: phraseStructure)));

        test(
          'Hardiman the Fiddler: "4*4*3 (slip jig)" imports as 4*4*3, labelled '
          'A1 A2 B1 B2 at beats 0/12/24/36, and the note is kept',
          () async {
            final draft = await _importOne(
              jsonEncode(
                _dance(
                  phraseStructure: '4*4*3 (slip jig)',
                  phrases: [
                    for (final name in ['A1', 'A2', 'B1', 'B2'])
                      _phrase(name, ['(12) Neighbor swing']),
                  ],
                ),
              ),
            );
            final structure = draft.dance.phraseStructure;
            // The stored value is the bare formula: no free text reaches the
            // persisted (synced, deduped) format.
            expect(structure.raw, '4*4*3');
            expect(unreadable(draft), isFalse);

            // The structure itself: four 12-beat phrases (the standard one is
            // four of 16, 64 beats).
            expect(structure.totalBeats, 48);
            expect(structure.beatsPerPhrase, 12);

            final figures = figuresOf(draft.dance);
            final sections = deriveSections(figures, structure);
            // `startBeat` is the running total of the figures' own beats, so it
            // does not depend on the structure; the labels below do.
            expect([for (final s in sections) s.startBeat], [0, 12, 24, 36]);
            expect(
              [for (final s in sections) s.label],
              ['A1', 'A2', 'B1', 'B2'],
            );

            expect(
              draft.dance.callingNotes,
              contains('Phrase structure note: slip jig'),
            );
          },
        );

        test(
          'an unreadable formula keeps the warning and drops the note',
          () async {
            for (final text in ['garbage (x)', '100000000*1*1 (x)']) {
              final draft = await importWith(text);
              expect(draft.dance.phraseStructure.raw, '', reason: text);
              expect(unreadable(draft), isTrue, reason: text);
              expect(
                draft.dance.callingNotes,
                isNot(contains('Phrase structure note')),
                reason: text,
              );
            }
          },
        );

        test('other shapes of formula + note', () async {
          for (final (text, formula) in [
            ('4*4*3(slip jig)', '4*4*3'),
            ('4*4*3\n(slip jig)', '4*4*3'),
            ('3*8*2 + 1*4*2 (x)', '3*8*2 + 1*4*2'),
            ('A:2*4*2 + B:1*8*2 (x)', 'A:2*4*2 + B:1*8*2'),
          ]) {
            final draft = await importWith(text);
            expect(draft.dance.phraseStructure.raw, formula, reason: text);
            expect(unreadable(draft), isFalse, reason: text);
            expect(
              draft.dance.callingNotes,
              contains('Phrase structure note: '),
              reason: text,
            );
          }
        });

        test(
          'a note that is empty or all invisible imports the formula without '
          'a note line',
          () async {
            for (final text in ['4*4*3 ()', '4*4*3 ( )', '4*4*3 (\u202E)']) {
              final draft = await importWith(text);
              expect(draft.dance.phraseStructure.raw, '4*4*3', reason: text);
              expect(unreadable(draft), isFalse, reason: text);
              expect(
                draft.dance.callingNotes,
                isNot(contains('Phrase structure note')),
                reason: text,
              );
            }
          },
        );

        test(
          'the note is one line of single-spaced text: a newline becomes a '
          'space and a stripped bidi character leaves no double space',
          () async {
            final newline = await importWith('4*4*3 (slip\njig)');
            expect(
              newline.dance.callingNotes,
              contains('Phrase structure note: slip jig\n'),
            );

            final bidi = await importWith('4*4*3 (slip \u202E jig)');
            expect(
              bidi.dance.callingNotes,
              contains('Phrase structure note: slip jig\n'),
            );
          },
        );

        test('nested or repeated note groups stay unreadable', () async {
          for (final text in ['4*4*3 (a (b))', '4*4*3 (a) + 1*2*3 (b)']) {
            final draft = await importWith(text);
            expect(draft.dance.phraseStructure.raw, '', reason: text);
            expect(unreadable(draft), isTrue, reason: text);
          }
        });
      });

      test(
        'Authors → authorNames; not folded into notes; no info issue',
        () async {
          final draft = await _importOne(
            jsonEncode(_dance(authors: ['Gene Hubert', 'Cary Ravitz'])),
          );
          expect(draft.dance.authorIds, isEmpty);
          expect(draft.authorNames, ['Gene Hubert', 'Cary Ravitz']);
          expect(draft.dance.callingNotes, isNot(contains('Gene Hubert')));
          expect(draft.dance.callingNotes, isNot(contains('Cary Ravitz')));
          expect(
            draft.issues.any((i) => i.code == 'callersbox_author_unresolved'),
            isFalse,
          );
        },
      );

      // Issue #685: a single Authors[] element can itself combine multiple
      // names (e.g. "Alice Smith & Bob Jones") — each array element must be
      // split via the shared tokenizer, not used verbatim.
      test('splits a multi-author Authors[] element via the shared '
          'tokenizer (issue #685)', () async {
        final draft = await _importOne(
          jsonEncode(_dance(authors: ['Alice Smith & Bob Jones'])),
        );
        expect(draft.authorNames, ['Alice Smith', 'Bob Jones']);
      });

      test('OtherNames, Music, Tunes, Appearances fold as expected', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              otherNames: ['Nice Combo'],
              music: ['reels'],
              tunes: ['Tune A', 'Tune B'],
              appearances: [
                {'source': 'Dizzy Dances', 'p': '6'},
              ],
            ),
          ),
        );
        expect(draft.dance.alternateTitles, ['Nice Combo']);
        expect(draft.dance.callingNotes, contains('reels'));
        expect(draft.dance.callingNotes, contains('Dizzy Dances (p. 6)'));
        expect(tunesOf(draft.dance), ['Tune A', 'Tune B']);
      });

      test('OtherNames become other titles, not notes', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              name: 'Test Dance',
              otherNames: [
                'Früh am Abend',
                'test  dance',
                'The Test-Dance',
                'Second\u202E Name',
                'Früh am Abend',
              ],
            ),
          ),
        );
        // The title's own repeat is left out; the Dance drops the other.
        expect(draft.dance.alternateTitles, ['Früh am Abend', 'Second Name']);
        expect(draft.dance.callingNotes, isNot(contains('Other names')));
        expect(draft.dance.callingNotes, isNot(contains('Früh am Abend')));
      });

      test('InterpretedBy becomes interpreter names, split like authors, '
          'not notes', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              authors: ['Traditional'],
              interpretedBy: ['Kate Van Winkle Keller and George Fogg'],
            ),
          ),
        );
        expect(draft.interpreterNames, [
          'Kate Van Winkle Keller',
          'George Fogg',
        ]);
        expect(draft.dance.callingNotes, isNot(contains('Interpreted by')));
        expect(draft.dance.callingNotes, isNot(contains('Fogg')));
      });

      test('interpreters and other titles survive the pipeline', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final dances = DanceRepository(db, contraTaxonomy);
        final choreographers = ChoreographerRepository(db);
        final pipeline = ImportPipeline(dances, choreographers);
        final batch = await pipeline.plan(
          CallersBoxAdapter(),
          ImportRequest(
            payload: jsonEncode(
              _dance(
                interpretedBy: ['Ralph Sweet'],
                otherNames: ['Nice Combo'],
              ),
            ),
          ),
        );
        var n = 0;
        final session = await pipeline.commit(
          batch,
          now: DateTime.utc(2026, 12, 4),
          newId: () => 'id-${++n}',
        );
        final stored = await dances.getById(session.insertedDanceIds.single);
        expect(stored!.alternateTitles, ['Nice Combo']);
        final names = [
          for (final id in stored.interpreterIds)
            (await choreographers.getById(id))!.name,
        ];
        expect(names, ['Ralph Sweet']);
      });

      test('BasedOn and the rest of each appearance reach the notes', () async {
        final draft = await _importOne(
          jsonEncode({
            ..._dance(
              appearances: [
                {
                  'source': 'American Dance Circle',
                  'vol': '1999',
                  'no': 'Mar',
                  'p': '35',
                  'lo': '199903nmi.pdf#page=46',
                },
                {
                  'source': 'Stockton Dance Camp Syllabus',
                  'p': '58',
                  'altnames': ['Northern Vermont Variant'],
                },
                {
                  'source': 'SharedWeight',
                  'date': '6/30/2025',
                  'notes': ['Garbled'],
                },
              ],
            ),
            'BasedOn': ['"Banjo Contra" by Jerry Helt'],
          }),
        );
        expect(
          draft.dance.callingNotes,
          contains('Based on: "Banjo Contra" by Jerry Helt'),
        );
        expect(
          draft.dance.callingNotes,
          contains(
            'Appears in: American Dance Circle 1999 Mar (p. 35); '
            'Stockton Dance Camp Syllabus (p. 58; as "Northern Vermont '
            'Variant"); SharedWeight (6/30/2025; Garbled)',
          ),
        );
      });

      test('id but no Name is still importable as a stub', () async {
        final draft = await _importOne(
          jsonEncode(_dance(id: '55', name: null)),
        );
        expect(draft.dance.title, contains('55'));
      });
    });

    group('parse — status', () {
      Future<Dance> withStatus(String status) async =>
          (await _importOne(jsonEncode({..._dance(), 'Status': status}))).dance;

      test('Deprecated and Broken map to the matching DanceStatus', () async {
        expect((await withStatus('deprecated')).status, DanceStatus.deprecated);
        expect((await withStatus('Broken')).status, DanceStatus.broken);
      });

      test('blank is active, with nothing added to the notes', () async {
        final dance = await withStatus('');
        expect(dance.status, DanceStatus.active);
        expect(dance.callingNotes, isNot(contains('Status:')));
      });

      test('an unknown value is active and kept in the notes', () async {
        final dance = await withStatus('Retired');
        expect(dance.status, DanceStatus.active);
        expect(dance.callingNotes, contains('Status: Retired'));
      });
    });

    group('parse — links', () {
      const page =
          'https://ibiblio.org/contradance/thecallersbox/dance.php?id=42';

      Future<List<DanceLink>> linksOf(Map<String, Object?> extra) async =>
          (await _importOne(jsonEncode({..._dance(), ...extra}))).dance.links;

      List<(LinkKind, String?, String?)> shape(List<DanceLink> links) => [
        for (final l in links) (l.kind, l.url, l.label),
      ];

      test('every dance links its Caller\'s Box page first', () async {
        expect(shape(await linksOf({})), [
          (LinkKind.source, page, "The Caller's Box"),
        ]);
      });

      test('an id that is not a number gives no page link', () async {
        final draft = await _importOne(jsonEncode(_dance(id: 'abc')));
        expect(draft.dance.links, isEmpty);
      });

      test('a metadata-only dance still carries its links', () async {
        final links = await linksOf({
          'Permission': 'search',
          'Videos': ['https://www.youtube.com/watch?v=a'],
        });
        expect(shape(links), [
          (LinkKind.source, page, "The Caller's Box"),
          (LinkKind.video, 'https://www.youtube.com/watch?v=a', null),
        ]);
      });

      test('the four video lists become labelled video links', () async {
        final links = await linksOf({
          'Videos': [
            'https://www.youtube.com/watch?v=a',
            'https://www.youtube.com/watch?v=b <note> with walkthrough',
            'http://www.youtube.com/watch?v=c <r> +',
            'https://www.youtube.com/watch?v=d <r> s <note> walkthrough',
          ],
          'VirtualVideos': ['https://www.youtube.com/watch?v=e'],
          'VariantVideos': [
            'https://www.youtube.com/watch?v=f {A2: Promenade}',
            'https://www.youtube.com/watch?v=g {B1 no cast} <note> with '
                'walkthrough',
          ],
          'VariantVirtualVideos': [
            'https://www.youtube.com/watch?v=h&t=6m4s {A1: No shift left}',
          ],
        });
        expect(shape(links).skip(1), [
          (LinkKind.video, 'https://www.youtube.com/watch?v=a', null),
          (
            LinkKind.video,
            'https://www.youtube.com/watch?v=b',
            'with walkthrough',
          ),
          (LinkKind.video, 'http://www.youtube.com/watch?v=c', null),
          (LinkKind.video, 'https://www.youtube.com/watch?v=d', 'walkthrough'),
          (LinkKind.video, 'https://www.youtube.com/watch?v=e', 'Virtual'),
          (
            LinkKind.video,
            'https://www.youtube.com/watch?v=f',
            'Variant: A2: Promenade',
          ),
          (
            LinkKind.video,
            'https://www.youtube.com/watch?v=g',
            'Variant: B1 no cast (with walkthrough)',
          ),
          (
            LinkKind.video,
            'https://www.youtube.com/watch?v=h&t=6m4s',
            'Virtual variant: A1: No shift left',
          ),
        ]);
      });

      test('appearances with an address the export carries are linked; '
          'relative ones stay in the notes only', () async {
        final draft = await _importOne(
          jsonEncode({
            ..._dance(
              appearances: [
                {'source': 'website contradb.com', 'lo': '2443'},
                {
                  'source': 'Free and Open Dancing for All Vol. 2',
                  'p': '32',
                  'lo': '#page=37',
                },
                {
                  'source': 'Facebook',
                  'link': 'http://www.facebook.com/someone/posts/1',
                },
                {
                  'source': 'website Example',
                  'p': '3',
                  'lo': 'https://example.org/dances.pdf#page=3',
                },
                {'source': 'website ACDOL', 'lo': 'dance/acd_267.html'},
                {'source': 'website contradb.com', 'lo': 'dances/12'},
              ],
            ),
          }),
        );
        expect(shape(draft.dance.links).skip(1), [
          (
            LinkKind.source,
            'https://contradb.com/dances/2443',
            'website contradb.com',
          ),
          (
            LinkKind.source,
            'http://www.facebook.com/someone/posts/1',
            'Facebook',
          ),
          (
            LinkKind.source,
            'https://example.org/dances.pdf#page=3',
            'website Example (p. 3)',
          ),
        ]);
        // Every appearance is still cited in the notes, linked or not.
        expect(
          draft.dance.callingNotes,
          contains(
            'Appears in: website contradb.com; Free and Open Dancing for All '
            'Vol. 2 (p. 32); Facebook; website Example (p. 3); website ACDOL; '
            'website contradb.com',
          ),
        );
      });

      test('a URL is linked once, at its first occurrence', () async {
        final links = await linksOf({
          'Videos': [
            'https://www.youtube.com/watch?v=a',
            'https://www.youtube.com/watch?v=a <note> again',
          ],
          'VariantVideos': ['https://www.youtube.com/watch?v=a {A1: x}'],
          'Appearances': [
            {'source': 'website YouTube', 'link': page},
          ],
        });
        expect(shape(links), [
          (LinkKind.source, page, "The Caller's Box"),
          (LinkKind.video, 'https://www.youtube.com/watch?v=a', null),
        ]);
      });

      test('http and https are one URL, and the video keeps it', () async {
        final links = await linksOf({
          'Appearances': [
            {
              'source': 'website YouTube',
              'link': 'http://www.youtube.com/watch?v=a',
            },
          ],
          'Videos': ['https://www.youtube.com/watch?v=a'],
        });
        expect(shape(links), [
          (LinkKind.source, page, "The Caller's Box"),
          (LinkKind.video, 'https://www.youtube.com/watch?v=a', null),
        ]);
      });

      test('an appearance\'s link wins over its lo', () async {
        final links = await linksOf({
          'Appearances': [
            {
              'source': 'website contradb.com',
              'link': 'https://example.org/a',
              'lo': '2443',
            },
          ],
        });
        expect(shape(links).skip(1), [
          (LinkKind.source, 'https://example.org/a', 'website contradb.com'),
        ]);
      });

      test('a numeric ID and lo still give links', () async {
        final draft = await _importOne(
          jsonEncode({
            ..._dance(id: 42),
            'Appearances': [
              {'source': 'website contradb.com', 'lo': 2443},
            ],
          }),
        );
        expect(shape(draft.dance.links), [
          (LinkKind.source, page, "The Caller's Box"),
          (
            LinkKind.source,
            'https://contradb.com/dances/2443',
            'website contradb.com',
          ),
        ]);
      });

      test('anything that is not a clean http(s) URL gives no link', () async {
        const rlo = '\u202E';
        final links = await linksOf({
          'Videos': [
            'javascript:alert(1)',
            'not a url',
            'https://www.you${rlo}tube.com/watch?v=x',
            'ftp://example.org/v.mp4',
            '',
          ],
          'Appearances': [
            {'source': 'X', 'link': 'mailto:someone@example.org'},
            {'source': 'website contradb.com', 'lo': '12$rlo'},
          ],
        });
        expect(shape(links), [(LinkKind.source, page, "The Caller's Box")]);
      });

      test('labels are stripped of control and bidi characters', () async {
        const rlo = '\u202E';
        final links = await linksOf({
          'VariantVideos': ['https://www.youtube.com/watch?v=a {A1:$rlo x}'],
        });
        expect(links.last.label, 'Variant: A1: x');
      });

      test('the links survive the pipeline into the stored dance', () async {
        final db = openTestDatabase();
        addTearDown(db.close);
        final dances = DanceRepository(db, contraTaxonomy);
        final pipeline = ImportPipeline(dances, ChoreographerRepository(db));
        final batch = await pipeline.plan(
          CallersBoxAdapter(),
          ImportRequest(
            payload: jsonEncode({
              ..._dance(),
              'Status': 'deprecated',
              'Videos': [
                'https://www.youtube.com/watch?v=a <note> walkthrough',
              ],
            }),
          ),
        );
        var n = 0;
        final session = await pipeline.commit(
          batch,
          now: DateTime.utc(2026, 12, 4),
          newId: () => 'id-${++n}',
        );
        final stored = await dances.getById(session.insertedDanceIds.single);
        expect(stored!.status, DanceStatus.deprecated);
        expect(shape(stored.links), [
          (LinkKind.source, page, "The Caller's Box"),
          (LinkKind.video, 'https://www.youtube.com/watch?v=a', 'walkthrough'),
        ]);
      });
    });

    group('parse — figures + dialect scrubbing', () {
      test(
        'full permission: a balance line folds into the following swing',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                phrases: [
                  _phrase('A1', [
                    '(4) Neighbor balance',
                    '(12) Neighbor swing',
                  ]),
                ],
              ),
            ),
          );
          // PR3b cross-line merge: the preceding balance line folds into the
          // swing as its `balance` prefix, so the two source lines become one
          // structured figure carrying the summed beats (4 + 12 = 16).
          expect(figuresOf(draft.dance), hasLength(1));
          expect(figuresOf(draft.dance).single.isCustom, isFalse);
          expect(figuresOf(draft.dance).single.move, 'swing');
          expect(figuresOf(draft.dance).single.params['who'], 'neighbors');
          expect(figuresOf(draft.dance).single.params['prefix'], 'balance');
          expect(figuresOf(draft.dance).single.params['beats'], 16);
        },
      );

      test('stores clean custom text with no phrase-label prefix on '
          'fallback', () async {
        // Unrecognised lines fall back to custom. The TCB phrase name is NOT
        // prefixed onto the text — section grouping derives from beats, so
        // embedding it would duplicate a structured field.
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('A2', ['(6) In a ring of 6, go forward and back']),
                _phrase('B2', ['(2) Bend the line', '(8) Star left 1']),
              ],
            ),
          ),
        );
        expect(figuresOf(draft.dance)[0].isCustom, isTrue);
        expect(
          _text(figuresOf(draft.dance)[0]),
          'In a ring of 6, go forward and back',
        );
        expect(figuresOf(draft.dance)[1].isCustom, isTrue);
        expect(_text(figuresOf(draft.dance)[1]), 'Bend the line');
        // "Star left 1" is recognised → structured.
        expect(figuresOf(draft.dance)[2].move, 'star');
      });

      test('stores clean custom text when a phrase has no name', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('', ['(2) Bend the line']),
              ],
            ),
          ),
        );
        expect(_text(figuresOf(draft.dance).single), 'Bend the line');
      });

      test('scrubs gendered role terms before parsing', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('B2', [
                  '(8) Ladies chain to neighbor',
                  '(8) Gents allemande left',
                ]),
              ],
            ),
          ),
        );
        // "Ladies chain to neighbor" now structures (PR2 D3): the chain is
        // recognised and the "to neighbor" target is preserved as a Figure
        // note. The scrub still ran (who is the canonical role token).
        expect(figuresOf(draft.dance)[0].isCustom, isFalse);
        expect(figuresOf(draft.dance)[0].move, 'chain');
        expect(figuresOf(draft.dance)[0].params['who'], 'role2s');
        expect(figuresOf(draft.dance)[0].note, 'to neighbor');
        // "Gents allemande left" structures; the scrub still ran, so who is the
        // canonical role token (proof scrub happens before parsing).
        expect(figuresOf(draft.dance)[1].move, 'allemande');
        expect(figuresOf(draft.dance)[1].params['who'], 'role1s');
        expect(figuresOf(draft.dance)[1].params['hand'], 'left');
      });

      test('structures compact seesaw from CallersBox', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('B1', ['(8) Men seesaw']),
              ],
            ),
          ),
        );
        expect(figuresOf(draft.dance), hasLength(1));
        expect(figuresOf(draft.dance).single.isCustom, isFalse);
        expect(figuresOf(draft.dance).single.move, 'see_saw');
        expect(figuresOf(draft.dance).single.params['who'], 'role1s');
      });

      test('substitutes gypsy → shoulder round (safety net)', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('A1', ['(8) Neighbor gypsy right', '(8) gypsies once']),
              ],
            ),
          ),
        );
        // "Neighbor gypsy right" → shoulder_round structured (gypsy scrubbed).
        expect(figuresOf(draft.dance)[0].move, 'shoulder_round');
        expect(figuresOf(draft.dance)[0].params['who'], 'neighbors');
        expect(figuresOf(draft.dance)[0].params['shoulder'], 'right');
        // "gypsies once" scrubs to "shoulder rounds once" but has no dancer set
        // and stays custom — the scrub is still visible in the text.
        expect(figuresOf(draft.dance)[1].isCustom, isTrue);
        expect(_text(figuresOf(draft.dance)[1]), 'shoulder rounds once');
      });

      test('parse never fails on odd figure lines', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('A1', [
                  '(0) Improper formation',
                  'No beats prefix here',
                  '',
                  '(4) Neighbor swing',
                ]),
              ],
            ),
          ),
        );
        // Empty line dropped; the other three kept.
        expect(figuresOf(draft.dance), hasLength(3));
        expect(
          figuresOf(draft.dance)[0].params['beats'],
          isNull,
        ); // (0) → no beats
        expect(_text(figuresOf(draft.dance)[0]), 'Improper formation');
        expect(_text(figuresOf(draft.dance)[1]), 'No beats prefix here');
        // "Neighbor swing" is recognised → structured with source beats.
        expect(figuresOf(draft.dance)[2].move, 'swing');
        expect(figuresOf(draft.dance)[2].params['beats'], 4);
      });
    });

    group('parse — cross-line balance + bend merge (PR3b)', () {
      Future<List<Figure>> figuresFor(List<String> lines) async {
        final draft = await _importOne(
          jsonEncode(_dance(phrases: [_phrase('A1', lines)])),
        );
        return figuresOf(draft.dance);
      }

      test("a named compound's ';' child stores 0 on its later clause "
          '(issue #2602)', () async {
        final figures = await figuresFor([
          '(16) Zorbulate:',
          '    (8) Partner swing; cast down',
          '    (8) Circle left',
        ]);
        final children = figures.single.subFigures;
        expect(children.map((f) => f.move), ['swing', 'cast', 'circle']);
        expect([for (final f in children) f.params['beats']], [8, 0, 8]);
      });

      test('a fold of two later clauses keeps their stored 0 '
          '(issue #2602)', () async {
        final figures = await figuresFor([
          '(16) Circle left 3/4; neighbor balance; neighbor swing',
          '(16) Partner swing',
        ]);
        // The two later clauses fold into one balance-prefixed swing, which
        // still shares the line's count rather than taking a swing's default.
        expect(figures.map((f) => f.move), ['circle', 'swing', 'swing']);
        expect(figures[1].params['prefix'], 'balance');
        expect([for (final f in figures) f.params['beats']], [16, 0, 16]);
      });

      test('balance → swing folds into a balance-prefixed swing', () async {
        final figures = await figuresFor([
          '(4) Neighbor balance',
          '(12) Neighbor swing',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'swing');
        expect(figures.single.params['prefix'], 'balance');
        expect(figures.single.params['who'], 'neighbors');
        expect(figures.single.params['beats'], 16); // 4 + 12
      });

      test('matching who folds (neighbor balance → neighbor swing)', () async {
        final figures = await figuresFor([
          '(4) Neighbor balance',
          '(12) Neighbor swing',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'swing');
        expect(figures.single.params['who'], 'neighbors');
        expect(figures.single.params['prefix'], 'balance');
      });

      test('a who conflict blocks the fold (neighbor balance / partner '
          'swing stay separate)', () async {
        final figures = await figuresFor([
          '(4) Neighbor balance',
          '(12) Partner swing',
        ]);
        // The balance names a different dancer than the swing, so folding would
        // drop the neighbor balance — leave both as their own figures.
        expect(figures, hasLength(2));
        expect(figures[0].move, 'balance');
        expect(figures[0].params['who'], 'neighbors');
        expect(figures[1].move, 'swing');
        expect(figures[1].params['who'], 'partners');
        expect(figures[1].params['prefix'], isNull);
      });

      test(
        'balance → petronella sets balance true with summed beats',
        () async {
          final figures = await figuresFor(['(4) Balance', '(4) Petronella']);
          expect(figures, hasLength(1));
          expect(figures.single.move, 'petronella');
          expect(figures.single.params['balance'], isTrue);
          expect(figures.single.params['beats'], 8); // 4 + 4
        },
      );

      test('balance → rory_o_more flips the neutral false to true', () async {
        final figures = await figuresFor(['(4) Balance', '(4) Rory O\'More']);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'rory_o_more');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      });

      test('balance → box_the_gnat sets the new balance flag', () async {
        final figures = await figuresFor([
          '(4) Partner balance',
          '(4) Box the gnat',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'box_the_gnat');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      });

      test('balance → swat_the_flea sets the inherited balance flag', () async {
        final figures = await figuresFor([
          '(4) Partner balance',
          '(4) Swat the flea',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'swat_the_flea');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      });

      test('balance → box_circulate sets the balance flag (v11)', () async {
        // The balance's stated subject (women) is the circulate's crossing
        // role (`who` defaults to role2s), so the fold keeps who balances.
        final figures = await figuresFor([
          '(4) Women balance',
          '(4) Box circulate',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'box_circulate');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8); // 4 + 4
      });

      test('a partner balance does not fold into a box circulate', () async {
        // box_circulate's subject is the crossing role (role2s by default),
        // not partners, so the stated partner balance stays its own figure.
        final figures = await figuresFor([
          '(4) Partner balance',
          '(4) Box circulate',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'balance');
        expect(figures[0].params['who'], 'partners');
        expect(figures[1].move, 'box_circulate');
        // A 4-beat box circulate is one without a balance (#1975).
        expect(figures[1].params['balance'], isFalse);
      });

      test(
        'balance + star_through do NOT fold (v12: no balance param)',
        () async {
          final figures = await figuresFor([
            '(4) Partner balance',
            '(4) Star through',
          ]);
          // star_through was removed from the balance-merge set to mirror
          // california_twirl, so the balance line stays a separate figure rather
          // than folding in, and star_through carries no balance param.
          expect(figures, hasLength(2));
          final star = figures.firstWhere((f) => f.move == 'star_through');
          expect(star.params.containsKey('balance'), isFalse);
        },
      );

      test(
        'a varied custom balance form (long wave) does NOT fold into a swing',
        () async {
          // Folding would render `partners balance & swing` and erase the
          // wave: the whole wave balanced, not just the swing pair.
          final figures = await figuresFor([
            '(4) Balance the long wave',
            '(12) Partner swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].isCustom, isTrue);
          expect(_text(figures[0]), 'Balance the long wave');
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], isNull);
          expect(figures[1].params['beats'], 12);
        },
      );

      test(
        'a "wave of four" custom balance does NOT fold into a swing',
        () async {
          final figures = await figuresFor([
            '(4) Balance the wave of four',
            '(12) Neighbor swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].isCustom, isTrue);
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], isNull);
        },
      );

      test('a balance ring does NOT fold into a swing', () async {
        // The ring's balance is all four dancers'; `partners balance & swing`
        // would make it the swing pair's.
        final figures = await figuresFor([
          '(4) Balance ring',
          '(12) Partner swing',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'balance_the_ring');
        expect(figures[1].move, 'swing');
        expect(figures[1].params['prefix'], isNull);
        expect(figures[1].params['beats'], 12);
      });

      test(
        'a balance in another shape does NOT fold into a petronella',
        () async {
          final figures = await figuresFor([
            '(4) Balance diamond',
            '(4) Petronella turn',
          ]);
          expect(figures, hasLength(2));
          // A balance in a diamond since taxonomy v41 (#2809), and still its
          // own figure: the petronella's balance is in a ring.
          expect(figures[0].move, 'balance');
          expect(figures[0].params['formation'], 'diamond');
          expect(figures[1].move, 'petronella');
          expect(figures[1].params['balance'], isFalse);
        },
      );

      test('a balance ring still folds into a petronella', () async {
        final figures = await figuresFor([
          '(4) Balance ring',
          '(4) Petronella turn',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'petronella');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      });

      test(
        'a bare balance (assumed subject) does NOT fold into a swing',
        () async {
          // `Balance` states no subject; the recognizer assumed one
          // (neighbors). Folding would render `neighbors balance & swing` — a
          // neighbor balance the source never stated. The assumed subject
          // coincides with the swing's here on purpose: a who comparison alone
          // would fold this pair.
          final figures = await figuresFor([
            '(4) Balance',
            '(12) Neighbor swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'balance');
          expect(figures[0].assumedSubject, isTrue);
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], isNull);
        },
      );

      test(
        'a stated balance subject does NOT fold into a petronella',
        () async {
          // A plain petronella is the whole ring's (its `who` defaults to
          // everyone, contra v41), so a pair's balance is not its balance.
          final figures = await figuresFor([
            '(4) Partner balance',
            '(4) Petronella',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'balance');
          expect(figures[1].move, 'petronella');
          expect(figures[1].params['balance'], isFalse);
        },
      );

      test('a pair balance folds into that pair\'s two-person petronella '
          '(contra v41)', () async {
        final figures = await figuresFor([
          '(4) Partner balance',
          '(4) Partner two-person petronella turn',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'petronella');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['who'], 'partners');
        expect(figures.single.params[petronellaTwoPersonParam], isTrue);
      });

      test('a bare balance or a ring balance does NOT fold into a petronella '
          'only some dancers turn (contra v41)', () async {
        for (final lines in [
          ['(4) Balance', '(4) Partner two-person petronella turn'],
          ['(4) Balance ring', '(4) Partner two-person petronella turn'],
          ['(4) Balance', '(4) Ones petronella turn'],
          ['(4) Balance the ring', '(4) Ones petronella turn'],
        ]) {
          final figures = await figuresFor(lines);
          expect(figures, hasLength(2), reason: '$lines');
          expect(figures[1].move, 'petronella', reason: '$lines');
          expect(figures[1].params['balance'], isFalse, reason: '$lines');
        }
      });

      test('a reverse petronella still takes a bare balance', () async {
        final figures = await figuresFor([
          '(4) Balance',
          '(4) Reverse petronella turn: Move cw one place around ring while '
              'spinning ccw',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'petronella');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['direction'], 'left');
      });

      group('a hall ender written as its own line', () {
        test('a cozy line after a down the hall is its cozy ender', () async {
          // Corpus wording (Cool and Cozy, TCB #10043).
          final figures = await figuresFor([
            '(6) In a line of four, go down the hall (M2-W1-M1-W2)',
            '(2) Form cozy line: Holding hands ones turn away from each other, '
                'bring hands over heads; twos join hands behind',
          ]);
          expect(figures, hasLength(1));
          expect(figures.single.move, 'down_the_hall');
          expect(figures.single.params['ender'], 'cozy');
          expect(figures.single.params['beats'], 8);
          expect(
            figures.single.note,
            contains('Holding hands ones turn away from each other'),
          );
        });

        test(
          'a cloverleaf after an up the hall is its cloverleaf ender',
          () async {
            final figures = await figuresFor([
              '(6) In a cozy line of four, go up the hall (M2-W1-M1-W2)',
              '(2) Form cloverleaf: Keeping hands joined, twos arch, ones dive '
                  '(ones backwards)',
            ]);
            expect(figures, hasLength(1));
            expect(figures.single.move, 'up_the_hall');
            expect(figures.single.params['ender'], 'cloverleaf');
            expect(figures.single.note, contains('twos arch, ones dive'));
          },
        );

        test('tagging the line is the sliding doors ender', () async {
          // The Wrong Star (TCB #10175), whose calling notes speak of `the B1
          // "tag the line" move`.
          final trade = await figuresFor([
            '(5) In a line of four, go down the hall (M2-W2-M1-W1)',
            '(4) "Tag the line": as couples, trade while facing down; '
                'individually, turn alone',
            '(5) In a line of four, go up the hall (M1-W1-M2-W2)',
            '(2) Bend the line',
          ]);
          expect(trade.map((f) => f.move), ['down_the_hall', 'up_the_hall']);
          expect(trade.first.params['ender'], 'slidingDoors');
          expect(trade.first.params['beats'], 9);
          expect(
            trade.first.note,
            'second role1, second role2, first role1, first role2; '
            'Tag the line',
          );

          // Line Mania (TCB #4367), which gets there another way.
          final through = await figuresFor([
            '(6) In a line of four, go down the hall (M2-M1-W1-W2) [with N2]',
            '(4) Tag the line (Face center; pass through two across); face up',
            '(6) In a line of four, go up the hall (W1-W2-M2-M1)',
          ]);
          expect(through.map((f) => f.move), ['down_the_hall', 'up_the_hall']);
          expect(through.first.params['ender'], 'slidingDoors');
          expect(through.first.params['beats'], 10);
          expect(
            through.first.note,
            'second role1, first role1, first role2, second role2; with N2; '
            'Tag the line (Face center; pass through two across)',
          );
        });

        test('a tag the line with no turn alone is not the sliding doors '
            'ender', () async {
          // Door to Door (TCB #18636): the couples turn on the next line.
          final figures = await figuresFor([
            '(5) In a line of four, go down the hall (M2-W1-M1-W2)',
            '(2) "Tag the line": as couples, trade while facing down',
            '(2) Neighbor turn as couples',
          ]);
          expect(figures, hasLength(3));
          expect(figures.first.params['ender'], 'none');
          expect(figures[1].isCustom, isTrue);
        });

        test(
          'a modified tag the line whose sides are text is one text',
          () async {
            // TCB #16172.
            const line =
                'Modified "tag the line": Left-end couple shift right; walk '
                'forward || Right-end couple shift left; walk backwards';
            final figures = await figuresFor([
              '(4) In a line of four, go down the hall (M1-W1-M2-W2)',
              '(4) $line',
            ]);
            expect(figures, hasLength(2));
            expect(figures.first.params['ender'], 'none');
            expect(figures.last.isCustom, isTrue);
            expect(figures.last.params['text'], line);
            expect(figures.last.beats, 4);
          },
        );

        test('a tag the line after anything but a walk stays text', () async {
          // The Wrong Star's line (TCB #10175) after a figure no corpus dance
          // has before one.
          final figures = await figuresFor([
            '(8) Circle left',
            '(4) "Tag the line": as couples, trade while facing down; '
                'individually, turn alone',
          ]);
          expect(figures, hasLength(2));
          expect(figures.last.isCustom, isTrue);
        });

        test(
          'a trade before the closing turn as couples is the note',
          () async {
            // Ease On Down the Road (TCB #16776).
            final figures = await figuresFor([
              '(4) In a line of four, go down the hall (M2-W1-M1-W2)',
              '(6) "Tag the line": as couples, trade while facing down; N3 '
                  'neighbor turn as couples',
            ]);
            expect(figures, hasLength(1));
            expect(figures.single.params['ender'], 'turnCouple');
            expect(figures.single.params['beats'], 10);
            expect(
              figures.single.note,
              'second role1, first role2, first role1, second role2; '
              '"Tag the line": as couples, trade while facing down',
            );
          },
        );

        // Corpus wordings: Heisenberg Swap (TCB #10211) and Quern of the
        // Century (#9721); the rest are spellings the record form allows.
        for (final (dancer, other, ender) in [
          ('Woman one', 'Woman two', 'rightHandHighRole2'),
          ('Robin two', 'Robin one', 'rightHandHighRole2'),
          ('Lady one', 'Lady two', 'rightHandHighRole2'),
          ('W1', 'W2', 'rightHandHighRole2'),
          ('Man one', 'Man two', 'rightHandHigh'),
          ('Lark two', 'Lark one', 'rightHandHigh'),
          ('Gent one', 'Gent two', 'rightHandHigh'),
          ('M1', 'M2', 'rightHandHigh'),
        ]) {
          test('$dancer right hand high, the other end turning alone, is '
              '$ender', () async {
            final figures = await figuresFor([
              '(5) In a line of four, go down the hall (M2-W1-M1-W2)',
              '(4) $dancer right hand high and left hand low || '
                  '$other turn alone',
            ]);
            expect(figures, hasLength(1));
            expect(figures.single.move, 'down_the_hall');
            expect(figures.single.params['ender'], ender);
            expect(figures.single.params['beats'], 9);
            expect(figures.single.note, contains('right hand high'));
          });
        }

        // Cross Current (TCB #19284) states whom the walk is with, which is
        // the note's first clause.
        for (final (dancer, other, ender) in [
          ('Man two', 'Man one', 'rightHandHigh'),
          ('Woman two', 'Woman one', 'rightHandHighRole2'),
        ]) {
          test('$dancer right hand high beside another clause is '
              '$ender', () async {
            final figures = await figuresFor([
              '(5) In a line of four, go down the hall (M1-W1-M2-W2) '
                  '[with N2]',
              '(4) $dancer right hand high and left hand low || '
                  '$other turn alone',
            ]);
            expect(figures, hasLength(1));
            expect(figures.single.params['ender'], ender);
            expect(
              figures.single.note,
              startsWith(
                'first role1, first role2, second role1, second role2; '
                'with N2; role',
              ),
            );
          });
        }

        // Hypothetical wordings: the plain ender is the default for a line
        // that names no role (the maintainer, 2026-12-24), and for one that
        // names both (agent's call).
        for (final (dancer, other) in [
          ('Twos', 'Ones'),
          ('Man one and woman one', 'Twos'),
        ]) {
          test('$dancer right hand high is rightHandHigh by default', () async {
            final figures = await figuresFor([
              '(5) In a line of four, go down the hall (M2-W1-M1-W2)',
              '(4) $dancer right hand high and left hand low || '
                  '$other turn alone',
            ]);
            expect(figures, hasLength(1));
            expect(figures.single.move, 'down_the_hall');
            expect(figures.single.params['ender'], 'rightHandHigh');
            expect(figures.single.params['beats'], 9);
            expect(figures.single.note, contains('right hand high'));
          });
        }

        test('left hand high is not the rightHandHigh ender', () async {
          final figures = await figuresFor([
            '(5) In a line of four, go down the hall (M2-W1-M1-W2)',
            '(4) Woman one left hand high and right hand low || '
                'Woman two turn alone',
          ]);
          expect(figures, hasLength(2));
          expect(figures.first.params['ender'], 'none');
        });
      });

      test('bend the line → down_the_hall upgrades the ender', () async {
        final figures = await figuresFor([
          '(8) Go down the hall',
          '(4) Bend the line',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'down_the_hall');
        expect(figures.single.params['ender'], 'bendTheLine');
        expect(figures.single.params['beats'], 12); // 8 + 4
      });

      test('bend the line → up_the_hall upgrades the ender', () async {
        final figures = await figuresFor([
          '(8) Go up the hall',
          '(4) Bend the line',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'up_the_hall');
        expect(figures.single.params['ender'], 'bendTheLine');
        expect(figures.single.params['beats'], 12);
      });

      test('a non-adjacent balance is NOT merged into a later swing', () async {
        final figures = await figuresFor([
          '(4) Neighbor balance',
          '(8) Circle left 3/4',
          '(12) Neighbor swing',
        ]);
        expect(figures, hasLength(3));
        expect(figures[0].move, 'balance');
        expect(figures[1].move, 'circle');
        expect(figures[2].move, 'swing');
        expect(figures[2].params['prefix'], isNull);
      });

      test(
        'right shoulder round → swing folds into a 16-beat meltdown swing',
        () async {
          final figures = await figuresFor([
            '(8) Neighbor right shoulder round',
            '(8) Neighbor swing',
          ]);
          expect(figures, hasLength(1));
          expect(figures.single.move, 'swing');
          expect(figures.single.params['prefix'], 'meltdown');
          expect(figures.single.params['beats'], 16);
        },
      );

      test(
        'the 19800 setup is consumed so the meltdown preserves 16 beats',
        () async {
          final figures = await figuresFor([
            '(2) Women cast back || Men go forward',
            '(6) N2 neighbor right shoulder round',
            '(8) N2 neighbor swing',
          ]);
          expect(figures, hasLength(1));
          expect(figures.single.move, 'swing');
          expect(figures.single.params['prefix'], 'meltdown');
          expect(figures.single.params['beats'], 16);
        },
      );

      test(
        'a setup cast that travels down the set is not the meltdown setup',
        () async {
          // v40 (#770): the setup is a cast BACK; a cast down is a figure of
          // its own and stays one.
          final figures = await figuresFor([
            '(2) Women cast down || Men go forward',
            '(6) N2 neighbor right shoulder round',
            '(8) N2 neighbor swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures.first.isMeanwhile, isTrue);
          expect(figures.last.params['beats'], 14);
        },
      );

      test(
        'a shoulder-round subject mismatch blocks the meltdown fold',
        () async {
          final figures = await figuresFor([
            '(8) Neighbor right shoulder round',
            '(8) Partner swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'shoulder_round');
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], isNull);
        },
      );

      test(
        'omitted shoulder-round and swing subjects with different defaults stay separate',
        () async {
          final figures = await figuresFor([
            '(8) Right shoulder round',
            '(8) Swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'shoulder_round');
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], isNull);
        },
      );

      test('promenade keeps the major-set annotation', () async {
        final figures = await figuresFor([
          '(8) Neighbor promenade clockwise around the major set',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'promenade');
        expect(figures.single.params['who'], 'neighbors');
        expect(figures.single.params['direction'], 'clockwise');
        expect(figures.single.note, contains('around the major set'));
      });

      test('balance wave → slide folds into a balanced Rory O\'More', () async {
        final figures = await figuresFor([
          '(4) Balance wave of four (NR,WL)',
          '(4) Slide right along set',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'rory_o_more');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['slide'], 'right');
        expect(figures.single.params['beats'], 8);
      });

      test('balance wave → longer slide folds into a Rory O\'More with '
          'twoPlaces (TCB #1797)', () async {
        final figures = await figuresFor([
          '(4) Balance wave of four (NL,MR)',
          '(4) Slide left, women slide two places (M past N, W past (N;W))',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'rory_o_more');
        expect(figures.single.params, {
          'balance': true,
          'slide': 'left',
          'twoPlaces': 'role2s',
          'beats': 8,
        });
        expect(figures.single.note, 'M past N, W past (N;W)');
      });

      test('the longer slide names ends and men too', () async {
        for (final (line, who) in [
          ('(4) Slide right, ends slide 2 places', 'ends'),
          ('(4) Slide left, men two places', 'role1s'),
        ]) {
          final figures = await figuresFor([
            '(4) Balance wave of four (NR,WL)',
            line,
          ]);
          expect(figures, hasLength(1), reason: line);
          expect(figures.single.move, 'rory_o_more', reason: line);
          expect(figures.single.params['twoPlaces'], who, reason: line);
          expect(figures.single.note, isNull, reason: line);
        }
      });

      test('balance wave → one role\'s slide is that role\'s Rory O\'More '
          '(TCB #10679, #6185)', () async {
        // The maintainer chose (2026-12-03): "Women slide right (past W)"
        // after a balanced wave is a Rory O'More danced by the women alone,
        // recorded with `who`. It replaces the 2026-11-24 `twoPlaces` reading.
        for (final (wave, line, who, slide, note) in [
          (
            '(4) Balance wave of four (NL,MR)',
            '(4) Men slide right (past M)',
            'role1s',
            'right',
            'past M',
          ),
          (
            '(4) Balance wave of four (NR,WL)',
            '(4) Women slide left (past W)',
            'role2s',
            'left',
            'past W',
          ),
          (
            '(4) Balance wave of four (N2L,MR)',
            '(4) Men slide right (past N2M)',
            'role1s',
            'right',
            'past N2M',
          ),
          (
            '(4) Balance wave of four (NL,WR)',
            '(4) Women slide right',
            'role2s',
            'right',
            null,
          ),
          (
            '(4) Balance wave of four (NL,WR)',
            '(4) Women slide right (past W1)',
            'role2s',
            'right',
            'past W1',
          ),
          (
            '(4) Balance wave of four (NL,WR)',
            '(4) Women slide right (past each other)',
            'role2s',
            'right',
            'past each other',
          ),
        ]) {
          final figures = await figuresFor([wave, line]);
          expect(figures, hasLength(1), reason: line);
          expect(figures.single.move, 'rory_o_more', reason: line);
          expect(figures.single.params, {
            'balance': true,
            'slide': slide,
            'who': who,
            'beats': 8,
          }, reason: line);
          expect(figures.single.note, note, reason: line);
        }
      });

      test('a group\'s slide that who cannot say keeps twoPlaces', () async {
        for (final (line, twoPlaces, note) in [
          // `who` has no `ends`.
          ('(4) Ends slide right (past E)', 'ends', 'past E'),
          // Passing a dancer of the other role is not the role's slide alone.
          ('(4) Women slide right (past N)', 'role2s', 'past N'),
        ]) {
          final figures = await figuresFor([
            '(4) Balance wave of four (NL,WR)',
            line,
          ]);
          expect(figures, hasLength(1), reason: line);
          expect(figures.single.params, {
            'balance': true,
            'slide': 'right',
            'twoPlaces': twoPlaces,
            'beats': 8,
          }, reason: line);
          expect(figures.single.note, note, reason: line);
        }
        // A balance naming another centre, or the centre joining the other
        // hand, disagrees with the role sliding alone (from review).
        for (final (wave, line, slide) in [
          (
            '(4) Balance wave of four (NL,MR)',
            '(4) Women slide right',
            'right',
          ),
          ('(4) Balance wave of four (NL,WR)', '(4) Women slide left', 'left'),
        ]) {
          final figures = await figuresFor([wave, line]);
          expect(figures, hasLength(1), reason: line);
          expect(figures.single.params, {
            'balance': true,
            'slide': slide,
            'twoPlaces': 'role2s',
            'beats': 8,
          }, reason: line);
        }
        for (final (line, twoPlaces, note) in [
          ('(4) Ends slide right (past E)', 'ends', 'past E'),
        ]) {
          final figures = await figuresFor([
            '(4) Balance wave of four (NL,WR)',
            line,
          ]);
          expect(figures, hasLength(1), reason: line);
          expect(figures.single.params, {
            'balance': true,
            'slide': 'right',
            'twoPlaces': twoPlaces,
            'beats': 8,
          }, reason: line);
          expect(figures.single.note, note, reason: line);
        }
      });

      test('one group\'s slide alone is its Rory O\'More, and stays custom '
          'when the group is not a twoPlaces choice', () async {
        // Alone: the maintainer's ruling, 2026-12-10, that a one-role slide
        // reads as that role's Rory O'More, with no balance.
        final alone = await figuresFor(['(4) Women slide right (past W)']);
        expect(alone.single.move, 'rory_o_more');
        expect(alone.single.params['balance'], isFalse);
        expect(alone.single.params['who'], 'role2s');
        // Ones are not one of twoPlaces' choices, and the wave's centre is
        // the role2s, not the ones.
        final ones = await figuresFor([
          '(4) Balance wave of four (NR,WL)',
          '(4) Ones slide left (past P)',
        ]);
        expect(ones, hasLength(2));
        expect(ones.last.isCustom, isTrue);
      });

      test('a formed wave, balanced and slid, is the wave then a Rory '
          'O\'More (TCB #1206, #18142)', () async {
        for (final (slide, twoPlaces, note) in [
          ('(4) Slide right (past N)', null, 'past N'),
          (
            '(4) Slide right, men slide two places (W past N, M past (N;M))',
            'role1s',
            'W past N, M past (N;M)',
          ),
        ]) {
          final figures = await figuresFor([
            '(8) Neighbor do-si-do 1 & 1/4; form wave of four',
            '(4) Balance wave of four (NR,WL)',
            slide,
          ]);
          expect(figures.map((f) => f.move), [
            'do_si_do',
            'form_short_waves',
            'rory_o_more',
          ], reason: slide);
          // The wave keeps what the balance line said about it, but not the
          // balance, which the Rory O'More dances.
          expect(figures[1].params, {
            'sides': 'neighbors',
            'center': 'role2s',
            'centerHand': 'left',
            // A later clause of its counted line: it shares the line's count.
            'beats': 0,
          }, reason: slide);
          expect(figures[2].params, {
            'balance': true,
            'slide': 'right',
            'twoPlaces': ?twoPlaces,
            'beats': 8,
          }, reason: slide);
          expect(figures[2].note, note, reason: slide);
        }
      });

      test('a wave formed at the end of one phrase takes the hands of the '
          'balance opening the next (TCB #7996)', () async {
        // Hudson (2026-12-03): the balance states the wave's hands, so they
        // are read across the phrase rather than lost.
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('A1', [
                  '(8) Circle right 3/4',
                  '(8) Partner seesaw 1 & 1/4; form wave of four',
                ]),
                _phrase('A2', [
                  '(4) Balance wave of four (PL,WR)',
                  '(4) Women slide right (past W)',
                  '(8) Neighbor swing',
                ]),
              ],
            ),
          ),
        );
        final figures = figuresOf(draft.dance);
        expect(figures.map((f) => f.move), [
          'circle',
          'see_saw',
          'form_short_waves',
          'rory_o_more',
          'swing',
        ]);
        // The forming figure keeps its own beats; the balance's stay with
        // the Rory O'More.
        expect(figures[2].params, {
          'sides': 'partners',
          'center': 'role2s',
          'centerHand': 'right',
          'beats': 0,
        });
        expect(figures[3].params, {
          'balance': true,
          'slide': 'right',
          'who': 'role2s',
          'beats': 8,
        });
      });

      test('a pass the ocean, balanced and slid, is the ocean then a Rory '
          'O\'More', () async {
        final figures = await figuresFor([
          '(4) Pass the ocean',
          '(4) Balance wave of four (NR,WL)',
          '(4) Slide right (past N)',
        ]);
        expect(figures.map((f) => f.move), ['pass_the_ocean', 'rory_o_more']);
        expect(figures.first.params['balance'], isNot(isTrue));
        expect(figures.first.params['beats'], 4);
        expect(figures.last.params['balance'], isTrue);
      });

      test('a formed wave keeps its balance when no slide follows, or the '
          'wave is long', () async {
        final noSlide = await figuresFor([
          '(8) Neighbor do-si-do 1 & 1/4; form wave of four',
          '(4) Balance wave of four (NR,WL)',
          '(8) Partner swing',
        ]);
        expect(noSlide.map((f) => f.move), [
          'do_si_do',
          'form_short_waves',
          'swing',
        ]);
        expect(noSlide[1].params['balance'], isTrue);
        // A long wave is not where a Rory O'More is read from, even when the
        // balance names a wave of four (mutation caught: dropping the move
        // check makes this a Rory O'More).
        final long = await figuresFor([
          '(4) Form long wave in center',
          '(4) Balance wave of four (NR,WL)',
          '(4) Slide right (past N)',
        ]);
        expect(long.map((f) => f.move), [
          'form_a_long_wave',
          'slide_along_set',
        ]);
      });

      test('a longer slide stays custom alone or with other dancers', () async {
        // Alone: nothing says the dancers are in a wave.
        final alone = await figuresFor([
          '(4) Slide left, women slide two places',
        ]);
        expect(alone.single.isCustom, isTrue);
        // Centers are not one of twoPlaces' choices.
        final centers = await figuresFor([
          '(4) Balance wave of four (NL,MR)',
          '(4) Slide left, centers slide two places',
        ]);
        expect(centers, hasLength(2));
        expect(centers.last.isCustom, isTrue);
        // Two brackets would read as one garbled note (`past N) (to P`).
        final twoBrackets = await figuresFor([
          '(4) Balance wave of four (NL,MR)',
          '(4) Slide left, women slide two places (past N) (to P)',
        ]);
        expect(twoBrackets, hasLength(2));
        expect(twoBrackets.last.isCustom, isTrue);
      });

      test('down the hall → turn alone folds into a hall ender', () async {
        final figures = await figuresFor([
          '(8) Go down the hall',
          '(4) Turn alone',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'down_the_hall');
        expect(figures.single.params['ender'], 'turnAlone');
        expect(figures.single.params['beats'], 12);
      });

      test('a stated turn-alone subject prevents the hall fold', () async {
        final figures = await figuresFor([
          '(8) Go down the hall',
          '(4) Ones turn alone',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'down_the_hall');
        expect(figures[0].params['ender'], 'none');
        expect(figures[1].move, 'turn_alone');
        expect(figures[1].params['who'], 'ones');
      });

      test('a non-adjacent hall and turn alone remain separate', () async {
        final figures = await figuresFor([
          '(8) Go down the hall',
          '(4) Circle left',
          '(4) Turn alone',
        ]);
        expect(figures, hasLength(3));
        expect(figures[0].move, 'down_the_hall');
        expect(figures[1].move, 'circle');
        expect(figures[2].move, 'turn_alone');
      });

      test(
        'a balance with no following mergeable move stays separate',
        () async {
          final figures = await figuresFor([
            '(4) Neighbor balance',
            '(8) Circle left 3/4',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'balance');
          expect(figures[0].params['beats'], 4);
          expect(figures[1].move, 'circle');
        },
      );

      test('a bend the line not adjacent to a hall stays custom', () async {
        final figures = await figuresFor([
          '(12) Neighbor swing',
          '(4) Bend the line',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'swing');
        expect(figures[1].isCustom, isTrue);
        expect(_text(figures[1]), 'Bend the line');
      });

      test('a bend never folds into a custom (unrecognised) hall', () async {
        final figures = await figuresFor([
          '(6) Go down the hall and back',
          '(2) Bend the line',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].isCustom, isTrue);
        expect(figures[1].isCustom, isTrue);
        expect(_text(figures[1]), 'Bend the line');
      });

      test('a fold never crosses a phrase (section) boundary', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              phrases: [
                _phrase('A1', ['(4) Neighbor balance']),
                _phrase('A2', ['(12) Neighbor swing']),
              ],
            ),
          ),
        );
        // Balance ends A1 and the swing opens A2 — different sections, so they
        // are left as two separate figures.
        expect(figuresOf(draft.dance), hasLength(2));
        expect(figuresOf(draft.dance)[0].move, 'balance');
        expect(figuresOf(draft.dance)[1].move, 'swing');
        expect(figuresOf(draft.dance)[1].params['prefix'], isNull);
      });

      test('a single-line "balance and swing" is not double-folded', () async {
        final figures = await figuresFor([
          '(4) Neighbor balance',
          '(16) Neighbor balance and swing',
        ]);
        // The second line already structures as a balance-prefixed swing; the
        // preceding standalone balance line has no *unbalanced* move to fold
        // into, so both survive (the swing keeps its own 16 beats).
        expect(figures, hasLength(2));
        expect(figures[0].move, 'balance');
        expect(figures[1].move, 'swing');
        expect(figures[1].params['prefix'], 'balance');
        expect(figures[1].params['beats'], 16);
      });

      // Fold 4 (#577): a trailing balance-WAVE line folds into a preceding
      // ocean/wave move, the REVERSE of the leading-balance folds above.
      test(
        'pass_the_ocean → trailing balance wave sets balance and sums beats',
        () async {
          final figures = await figuresFor([
            '(4) Pass the ocean',
            '(4) Balance wave of four (NR,WL) [with N2]',
          ]);
          expect(figures, hasLength(1));
          expect(figures.single.move, 'pass_the_ocean');
          expect(figures.single.params['balance'], isTrue);
          expect(figures.single.params['beats'], 8); // 4 + 4
          expect(figures.single.note, 'with N2');
        },
      );

      test(
        'balance-wave bracket note survives when it does not fold into a swing',
        () async {
          // The balance wave no longer folds into the swing (it would erase
          // the wave); it is promoted to its own wave-formation figure, and
          // the bracket note survives on that figure instead.
          final figures = await figuresFor([
            '(4) Balance wave of four (PR,WL) [with N2]',
            '(12) Neighbor swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'form_short_waves');
          expect(figures[0].params['balance'], isTrue);
          expect(figures[0].note, 'with N2');
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], isNull);
        },
      );

      test('form_short_waves → trailing balance wave folds', () async {
        final figures = await figuresFor([
          '(4) Form a wave',
          '(4) Balance the wave',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'form_short_waves');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      });

      test('form_a_long_wave → trailing balance wave folds', () async {
        final figures = await figuresFor([
          '(4) Form a long wave',
          '(4) Balance long wave',
        ]);
        expect(figures, hasLength(1));
        expect(figures.single.move, 'form_a_long_wave');
        expect(figures.single.params['balance'], isTrue);
        expect(figures.single.params['beats'], 8);
      });

      test(
        'a trailing dancer balance is NOT stolen from a following swing',
        () async {
          // The balance is a bare dancer balance (not a balance-WAVE), so it
          // belongs to the Partner swing via Fold 1 — the ocean must stay
          // unbalanced rather than swallow it.
          final figures = await figuresFor([
            '(4) Pass the ocean',
            '(4) Partner balance',
            '(12) Partner swing',
          ]);
          expect(figures, hasLength(2));
          expect(figures[0].move, 'pass_the_ocean');
          expect(figures[0].params['balance'], isNot(isTrue));
          expect(figures[1].move, 'swing');
          expect(figures[1].params['prefix'], 'balance');
          expect(figures[1].params['beats'], 16); // 4 + 12
        },
      );

      test(
        'form_long_waves folds a trailing balance wave (v21, #295)',
        () async {
          // Before taxonomy v21 `form_long_waves` had no `balance` param and was
          // excluded from the fold; it now carries one, so the trailing balance
          // folds in like every other wave move (beats summed).
          final figures = await figuresFor([
            '(0) Form long waves',
            '(4) Balance the wave',
          ]);
          expect(figures, hasLength(1));
          expect(figures.single.move, 'form_long_waves');
          expect(figures.single.params['balance'], isTrue);
          expect(figures.single.params['beats'], 4); // 0 + 4
        },
      );

      test('pass_the_ocean with no trailing balance is unchanged', () async {
        final figures = await figuresFor([
          '(4) Pass the ocean',
          '(4) Neighbor swing',
        ]);
        expect(figures, hasLength(2));
        expect(figures[0].move, 'pass_the_ocean');
        expect(figures[0].params.containsKey('balance'), isFalse);
        expect(figures[0].params['beats'], 4);
        expect(figures[1].move, 'swing');
      });

      test(
        'a balance wave folds into an ocean but never crosses a phrase',
        () async {
          final draft = await _importOne(
            jsonEncode(
              _dance(
                phrases: [
                  _phrase('A2', ['(4) Pass the ocean']),
                  _phrase('B1', ['(4) Balance wave of four']),
                ],
              ),
            ),
          );
          // The ocean ends A2 and the balance wave opens B1 — different
          // sections, so they stay two separate figures: the ocean keeps its
          // own 4 beats and no balance, and the balance line is promoted on its
          // own (#295) rather than folding backwards across the boundary.
          expect(figuresOf(draft.dance), hasLength(2));
          expect(figuresOf(draft.dance)[0].move, 'pass_the_ocean');
          expect(
            figuresOf(draft.dance)[0].params.containsKey('balance'),
            isFalse,
          );
          expect(figuresOf(draft.dance)[0].params['beats'], 4);
          expect(figuresOf(draft.dance)[1].move, 'form_short_waves');
          expect(figuresOf(draft.dance)[1].params['balance'], isTrue);
          expect(figuresOf(draft.dance)[1].params['beats'], 4);
        },
      );
    });

    group('parse — permission tiers', () {
      test('search tier → metadata-only, no figures + warning', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              permission: 'search',
              name: 'Hidden',
              phrases: [
                _phrase('A1', ['(4) Neighbor balance']),
              ],
            ),
          ),
        );
        expect(draft.dance.title, 'Hidden');
        expect(figuresOf(draft.dance), isEmpty);
        expect(
          draft.issues.any((i) => i.code == 'callersbox_search_tier'),
          isTrue,
        );
      });

      test('missing permission → metadata-only + warning', () async {
        final draft = await _importOne(
          jsonEncode(
            _dance(
              permission: null,
              phrases: [
                _phrase('A1', ['(4) Neighbor balance']),
              ],
            ),
          ),
        );
        expect(figuresOf(draft.dance), isEmpty);
        expect(
          draft.issues.any((i) => i.code == 'callersbox_search_tier'),
          isTrue,
        );
      });
    });

    group('real id=1 fixture', () {
      test('The Nice Combination parses end to end', () async {
        final draft = await _importOne(_realId1);
        expect(draft.dance.title, 'The Nice Combination');
        expect(draft.dance.formation.shape, FormationShape.dupleImproper);
        expect(draft.dance.progression, Progression.single);
        expect(draft.dance.authorIds, isEmpty);
        expect(draft.authorNames, ['Gene Hubert']);
        expect(draft.dance.callingNotes, isNot(contains('Gene Hubert')));
        // 7 figures: A1's balance folds into the following swing (PR3b), and in
        // A2 both "in a line of four" halls now structure (PR3). The trailing
        // "Bend the line" folds into the up-the-hall, and "Neighbor turn as
        // couples" now folds into the DOWN-the-hall as `ender: turnCouple`
        // (#553), so the 10 source lines across A1/A2/B1/B2 collapse to 7.
        expect(figuresOf(draft.dance), hasLength(7));
        // Every remaining line structures — A2's "Neighbor turn as couples" is
        // no longer a standalone custom (it rode into the down-hall's ender).
        expect(figuresOf(draft.dance).where((f) => f.isCustom), isEmpty);
        // The two A2 halls carry their folded enders.
        final down = figuresOf(
          draft.dance,
        ).firstWhere((f) => f.move == 'down_the_hall');
        expect(down.params['ender'], 'turnCouple');
        expect(down.params['beats'], 8); // hall 6 + turn as couples 2
        final up = figuresOf(
          draft.dance,
        ).firstWhere((f) => f.move == 'up_the_hall');
        expect(up.params['ender'], 'bendTheLine');
        // "Ladies chain to neighbor" (phrase B2) now structures as a chain with
        // the "to neighbor" target preserved as a Figure note.
        final chain = figuresOf(
          draft.dance,
        ).firstWhere((f) => f.move == 'chain');
        expect(chain.params['who'], 'role2s');
        expect(chain.note, 'to neighbor');
        // The first figure is A1's balance-and-swing: the balance line folded
        // into the swing as its prefix, carrying the summed beats (4 + 12).
        expect(figuresOf(draft.dance).first.move, 'swing');
        expect(figuresOf(draft.dance).first.params['prefix'], 'balance');
        expect(figuresOf(draft.dance).first.params['beats'], 16);
      });

      test('sourceVersion carries the download_date', () async {
        final adapter = CallersBoxAdapter();
        final discovered = await adapter.discover(
          ImportRequest(payload: _realId1),
        );
        final raw = await adapter.fetch(discovered.single);
        expect(raw.sourceVersion, '2026-07-16T05:47:04+00:00');
        expect(raw.permission, 'full');
      });
    });

    group('real id=1006 fixture (#308)', () {
      test('Pass Thru Two B2 hey decodes structured, not custom', () async {
        final draft = await _importOne(_realId1006);
        expect(draft.dance.title, 'Pass Thru Two {variant}');
        expect(draft.dance.formation.shape, FormationShape.dupleImproper);
        expect(draft.authorNames, ['Gene Hubert']);

        // The B2 hey `(16) Hey (WR;PL;MR;N1L;WR;PL;MR;N1L~)` is the regression:
        // the `N1L` pass (current neighbor) must decode onto the structured hey
        // rather than fall to custom. The bare "Hey" is TCB's full 16-beat
        // default; length is read from an explicit fraction when one is present,
        // never inferred from the pass count.
        final heys = figuresOf(
          draft.dance,
        ).where((f) => f.move == 'hey').toList();
        expect(heys, hasLength(1), reason: 'B2 hey should be structured');
        final hey = heys.single;
        expect(hey.isCustom, isFalse);
        expect(hey.params['length'], 'full');
        expect(hey.params['shoulder'], 'right'); // code1 WR -> R
        expect(hey.params['pass1'], 'role2s'); // code1 WR -> W
        expect(hey.params['pass2'], 'partners'); // code2 PL -> P
      });

      test('the decoded B2 hey survives a JSON round-trip', () async {
        final draft = await _importOne(_realId1006);
        final hey = figuresOf(draft.dance).firstWhere((f) => f.move == 'hey');
        expect(figureFromJson(figureToJson(hey)), hey);
      });
    });

    group('real id=10882 fixture (#577)', () {
      test('Winter in Summerland A2 folds the trailing balance wave', () async {
        final draft = await _importOne(_realId10882);
        expect(draft.dance.title, 'Winter in Summerland');
        expect(draft.dance.formation.shape, FormationShape.becketCw);
        expect(draft.authorNames, ['Jeff Spero', 'James Hutson']);

        // The #577 regression: A2's `(4) Pass the ocean` / `(4) Balance wave of
        // four (NR,WL)` must collapse to ONE balanced ocean (beats 4 + 4 = 8),
        // not an ocean plus a standalone custom balance-wave figure.
        final oceans = figuresOf(
          draft.dance,
        ).where((f) => f.move == 'pass_the_ocean').toList();
        expect(oceans, hasLength(1));
        final ocean = oceans.single;
        expect(ocean.isCustom, isFalse);
        expect(ocean.params['balance'], isTrue);
        expect(ocean.params['beats'], 8);

        // The balance-wave line was consumed — no leftover custom figure.
        final leftoverBalanceWave = figuresOf(draft.dance).where(
          (f) =>
              f.isCustom && _text(f).toLowerCase().startsWith('balance wave'),
        );
        expect(leftoverBalanceWave, isEmpty);
      });

      test('the leading-balance fold (B2) is unaffected', () async {
        final draft = await _importOne(_realId10882);
        // B2 `(4) Partner balance` / `(12) Partner swing` still folds via Fold 1
        // into a balance-prefixed partner swing — the new trailing fold does not
        // regress the existing behavior.
        final swings = figuresOf(
          draft.dance,
        ).where((f) => f.move == 'swing').toList();
        final partnerSwing = swings.firstWhere(
          (f) => f.params['prefix'] == 'balance',
        );
        expect(partnerSwing.params['who'], 'partners');
        expect(partnerSwing.params['beats'], 16); // 4 + 12
      });

      test('the folded ocean survives a JSON round-trip', () async {
        final draft = await _importOne(_realId10882);
        final ocean = figuresOf(
          draft.dance,
        ).firstWhere((f) => f.move == 'pass_the_ocean');
        expect(figureFromJson(figureToJson(ocean)), ocean);
      });
    });
  });

  group('weave slide and while-modifier through the adapter (#1415)', () {
    // Synthetic: hand-built from the lines quoted in the issue for dance 6026
    // (not a verbatim capture of `dance.php?id=6026`).
    final payload = jsonEncode(
      _dance(
        id: '6026',
        phrases: [
          _phrase('A1', [
            '(4) Weave the line with partner (R;L to N2)',
            '(4) Weave the line with partner (L;R to N2)',
          ]),
          _phrase('B2', [
            '(8) In long lines, go forward and back while N2 neighbor roll '
                'away (W roll L, M side-step R)',
          ]),
        ],
      ),
    );

    test('A1 weaves import with their own slide; B2 is a modifier', () async {
      final draft = await _importOne(payload);
      final figures = figuresOf(draft.dance);
      final weaves = figures.where((f) => f.move == 'zig_zag').toList();
      expect(weaves.map((f) => f.params['slide']), ['right', 'left']);
      expect(weaves.map((f) => f.params['who']), ['partners', 'partners']);
      final modifier = figures.singleWhere((f) => f.isModifier);
      expect(modifier.params['beats'], 8);
      expect(modifier.subFigures.map((s) => s.move), [
        'long_lines',
        'roll_away',
      ]);
      expect(figures.where((f) => f.isCustom), isEmpty);
    });

    test('the imported modifier survives a JSON round-trip', () async {
      final draft = await _importOne(payload);
      final modifier = figuresOf(draft.dance).singleWhere((f) => f.isModifier);
      expect(figureFromJson(figureToJson(modifier)), modifier);
    });
  });

  // FODA vol. 2: Thatcher Pass is "Proper Triplet (231)", Chris' Crossing
  // is "Improper Quadruplet (2341)". The set shape wins over the
  // proper/improper word, which is kept as the formation detail.
  group('formation names that carry a set shape and a start word', () {
    Future<Formation> read(String base, {String? detail}) async {
      final draft = await _importOne(
        jsonEncode(_dance(formationBase: base, formationDetail: detail)),
      );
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

    test('keeps the start word ahead of a separate FormationDetail', () async {
      final f = await read('Proper Triplet (231)', detail: 'chestnut');
      expect(f.shape, FormationShape.triplet);
      expect(f.detail, 'Proper (231); chestnut');
    });
  });
}
