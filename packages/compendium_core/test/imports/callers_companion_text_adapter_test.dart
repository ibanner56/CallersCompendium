import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

import '../storage/test_database.dart';
import '../figures_support.dart';

/// Fixtures + tests for [CallersCompanionTextAdapter]: Caller's Companion's
/// "copy formatted dance" clipboard/text export as a per-dance import source.
///
/// The text fixtures below are **synthetic**, faithful to the assumed format
/// documented on [CallersCompanionTextAdapter] and grounded in the CC schema
/// survey (`docs/research/callers-companion.md`: fields Name/Author/Type/
/// Formation/Level/Progression/Music/dates; free-text body sections
/// A1/A2/B1/B2 with `(beats) text` lines). No real CC clipboard sample exists.

const _fullDance = '''
Simplicity Swing
by Becky Hill
Type: Contra
Formation: Improper
Level: Intermediate
Progression: Single
Music: any good 32-bar reels
Composed: 2004

A1   (8) Neighbor balance and swing
     (8) Circle left 3/4
A2   (16) Partner balance and swing
B1   (8) Long lines forward and back
     (8) Ladies chain
B2   (16) Hey for four
''';

Future<StructuredDraft> _importOne(
  CallersCompanionTextAdapter adapter,
  DiscoveredRecord record,
) async {
  final raw = await adapter.fetch(record);
  return adapter.parse(raw);
}

Future<List<StructuredDraft>> _importAll(
  CallersCompanionTextAdapter adapter,
  String payload,
) async {
  final discovered = await adapter.discover(ImportRequest(payload: payload));
  return [for (final r in discovered) await _importOne(adapter, r)];
}

void main() {
  late CallersCompanionTextAdapter adapter;

  setUp(() => adapter = CallersCompanionTextAdapter());

  group('CallersCompanionTextAdapter', () {
    test("a ';' line's later figure stores 0, sharing the line's count "
        '(issue #2602)', () async {
      final drafts = await _importAll(adapter, '''
Compound Line
by Someone
Type: Contra

A1   (8) Partner swing; cast down
     (8) Circle left 3/4
''');
      final figures = figuresOf(drafts.single.dance);
      expect(figures.map((f) => f.move), ['swing', 'cast', 'circle']);
      expect([for (final f in figures) f.params['beats']], [8, 0, 8]);
    });

    test('source is ProvenanceSource.callersCompanion', () {
      expect(adapter.source, ProvenanceSource.callersCompanion);
    });

    test('discover throws on a missing/empty payload', () {
      expect(
        () => adapter.discover(const ImportRequest(payload: '   ')),
        throwsA(
          isA<ImportError>()
              .having((e) => e.stage, 'stage', ImportStage.discover)
              .having((e) => e.source, 'source', adapter.source),
        ),
      );
    });

    test('parses a full dance: header fields, dates, and figures', () async {
      final drafts = await _importAll(adapter, _fullDance);
      expect(drafts, hasLength(1));
      final dance = drafts.single.dance;

      expect(dance.title, 'Simplicity Swing');
      expect(dance.difficultyLevelId, DifficultyLevel.intermediateId);
      expect(dance.mixedLevel, isFalse);
      expect(dance.formation.shape, FormationShape.dupleImproper);
      expect(dance.progression, Progression.single);
      expect(dance.form, DanceForm.contra);
      expect(dance.composedOn, PartialDate(2004));
      expect(dance.callingNotes, contains('Music: any good 32-bar reels'));

      // Figures carry their beats + section; recognised moves now structure,
      // and the shared parser dialect-scrubs the text (design §2 fallback still
      // applies to anything unrecognised, e.g. the closing hey).
      expect(figuresOf(dance), hasLength(6));
      expect(figuresOf(dance).where((f) => f.isCustom), hasLength(1));
      expect(figuresOf(dance).first.beats, 8);
      // "Neighbor balance and swing" → structured swing (balance prefix).
      expect(figuresOf(dance).first.move, 'swing');
      expect(figuresOf(dance).first.params['who'], 'neighbors');
      expect(figuresOf(dance).first.params['prefix'], 'balance');
      final swing = figuresOf(dance)[2];
      expect(swing.beats, 16);
      expect(swing.move, 'swing');
      expect(swing.params['who'], 'partners');
      // "Hey for four" is out of the recognised cut → custom fallback. The
      // section label is no longer prefixed (it derives from beats), so the
      // stored text is the clean scrubbed line.
      expect(figuresOf(dance).last.isCustom, isTrue);
      expect(figuresOf(dance).last.params['text'], 'Hey for four');
    });

    test('quality reflects the mix of structured + custom figures', () async {
      final draft = (await _importAll(adapter, _fullDance)).single;
      // Most lines now structure, so the dance is no longer fully custom.
      expect(draft.quality.isFullyCustom, isFalse);
      expect(draft.quality.score, greaterThan(0.0));
    });

    test('maps shipped external difficulty labels to their fixed IDs', () {
      for (final (label, id) in [
        ('Beginner', DifficultyLevel.beginnerId),
        ('Intermediate', DifficultyLevel.intermediateId),
        ('Advanced', DifficultyLevel.advancedId),
      ]) {
        final mapped = mapCallersCompanionDance(
          CcDanceRecord(name: 'Mapped $label', level: label),
        );
        expect(mapped.dance.difficultyLevelId, id, reason: label);
        expect(mapped.issues, isEmpty, reason: label);
      }
    });

    test('author name surfaces on the draft authorNames', () async {
      final draft = (await _importAll(adapter, _fullDance)).single;
      // No fabricated author ids — the name is conveyed for the pipeline to
      // resolve (match-or-create) at commit.
      expect(draft.dance.authorIds, isEmpty);
      expect(draft.authorNames, contains('Becky Hill'));
      expect(
        draft.issues.any((i) => i.code == 'cc_unresolved_author'),
        isFalse,
      );
    });

    // Issue #685: a multi-author "by" line must split via the shared
    // tokenizer, not the adapter's own ad hoc split (now removed).
    test('splits a multi-author "by" line via the shared tokenizer (issue '
        '#685)', () async {
      const text = '''
Duet
by Alice Smith and Bob Jones
Type: Contra
Formation: Improper

A1   (8) Circle left
''';
      final draft = (await _importAll(adapter, text)).single;
      expect(draft.authorNames, ['Alice Smith', 'Bob Jones']);
    });

    test('a body line with no beats prefix imports with beats 0', () async {
      const text = '''
No Beats Dance
A1 Balance the ring
   (8) Petronella turn
''';
      final draft = (await _importAll(adapter, text)).single;
      expect(figuresOf(draft.dance), hasLength(2));
      // "Balance the ring" → structured balance_the_ring, no beats prefix → 0.
      expect(figuresOf(draft.dance)[0].beats, 0);
      expect(figuresOf(draft.dance)[0].move, 'balance_the_ring');
      expect(figuresOf(draft.dance)[1].beats, 8);
    });

    test(
      'a dance missing a title gets a placeholder + warning, not a throw',
      () async {
        // No recognizable header title, but real body content → still a dance.
        const text = '''
(16) Neighbor balance and swing
(8) Circle left 3/4
''';
        final draft = (await _importAll(adapter, text)).single;
        expect(draft.dance.title, ccUntitledDanceTitle);
        expect(
          draft.issues.where((i) => i.code == 'cc_missing_title'),
          hasLength(1),
        );
        expect(figuresOf(draft.dance), hasLength(2));
      },
    );

    test(
      'multi-dance paste (form-feed separated) yields one record each',
      () async {
        final payload =
            '$_fullDance\f${'''
Other Dance
by Cary Ravitz
Level: Advanced

A1 (16) Circle left and right
'''}';
        final drafts = await _importAll(adapter, payload);
        expect(drafts, hasLength(2));
        expect(drafts[0].dance.title, 'Simplicity Swing');
        expect(drafts[1].dance.title, 'Other Dance');
        expect(drafts[1].dance.difficultyLevelId, DifficultyLevel.advancedId);
      },
    );

    test('unmapped level and formation surface warnings', () async {
      const text = '''
Weird Dance
Level: Sizzling
Formation: Hexagon

A1 (8) Do the thing
''';
      final draft = (await _importAll(adapter, text)).single;
      expect(draft.dance.difficultyLevelId, isNull);
      expect(draft.dance.formation.shape, FormationShape.other);
      expect(draft.dance.formation.detail, 'Hexagon');
      expect(
        draft.issues.map((i) => i.code),
        containsAll(<String>['cc_unmapped_level', 'cc_unmapped_formation']),
      );
    });

    test('a "mixed" level sets mixedLevel rather than a scale point', () async {
      const text = '''
Mixed Level Medley
Level: Mixed

A1 (8) Do the thing
''';
      final draft = (await _importAll(adapter, text)).single;
      expect(draft.dance.difficultyLevelId, isNull);
      expect(draft.dance.mixedLevel, isTrue);
    });

    test('parse throws on an unrecognizable block', () async {
      final raw = RawRecord(
        source: adapter.source,
        payload: '   \n  \n',
        contentType: 'text/plain',
      );
      expect(
        () => adapter.parse(raw),
        throwsA(
          isA<ImportError>().having((e) => e.stage, 'stage', ImportStage.parse),
        ),
      );
    });
  });

  group('through ImportPipeline.plan', () {
    late CompendiumDatabase db;
    late ImportPipeline pipeline;

    setUp(() {
      db = openTestDatabase();
      pipeline = ImportPipeline(
        DanceRepository(db, contraTaxonomy),
        ChoreographerRepository(db),
      );
    });

    tearDown(() => db.close());

    test('a garbage block is skipped while good blocks still plan', () async {
      // Two blocks: a valid dance and a whitespace-only garbage block.
      final payload = '$_fullDance\f   \n  ';
      final result = await pipeline.plan(
        adapter,
        ImportRequest(payload: payload),
      );
      // The blank block is dropped at discover, so only the good dance plans.
      expect(result.plannedCount, 1);
      expect(result.records.single.draft.dance.title, 'Simplicity Swing');
    });

    test('an empty payload surfaces a structured discover error', () async {
      final result = await pipeline.plan(
        adapter,
        const ImportRequest(payload: ''),
      );
      expect(result.plannedCount, 0);
      expect(result.hasErrors, isTrue);
      expect(result.errors.single.stage, ImportStage.discover);
    });

    test('null externalId → re-pasting the same dance is a new-dance verdict '
        'against an empty collection, and fuzzy-matches once present', () async {
      final first = await pipeline.plan(
        adapter,
        ImportRequest(payload: _fullDance),
      );
      expect(first.records.single.verdict.isNewDance, isTrue);

      // Commit it, then re-plan the identical paste: with no stable externalId,
      // dedupe falls to fuzzy title+author and flags an ambiguous match rather
      // than a silent re-import.
      await pipeline.commit(
        first,
        now: DateTime.utc(2026, 7, 15),
        newId: () => 'cc-1',
      );
      final second = await pipeline.plan(
        adapter,
        ImportRequest(payload: _fullDance),
      );
      expect(second.records.single.verdict.isReimport, isFalse);
      expect(second.records.single.verdict.isAmbiguous, isTrue);
    });
  });

  // Issue #444: mapCallersCompanionDance must scrub control/bidi/format
  // spoofing characters from every user-controlled field before the Dance is
  // built. Tested at the mapping (the shared ingress for the CC text and
  // `.USR` adapters) so both sources are covered.
  group('mapCallersCompanionDance text sanitization (issue #444)', () {
    const rlo = '\u202E'; // RIGHT-TO-LEFT OVERRIDE
    const zwsp = '\u200B'; // ZERO WIDTH SPACE
    const bel = '\u0007'; // BEL (C0 control)

    test('strips bidi/control/format chars from the stored title', () {
      final mapping = mapCallersCompanionDance(
        CcDanceRecord(name: 'Good${rlo}Title$bel$zwsp!'),
      );
      expect(mapping.dance.title, 'GoodTitle!');
    });

    test('strips embedded newline/tab from the title (single-line)', () {
      final mapping = mapCallersCompanionDance(
        CcDanceRecord(name: 'Foo\nBar\tBaz'),
      );
      expect(mapping.dance.title, 'FooBarBaz');
      expect(mapping.dance.title, isNot(contains('\n')));
      expect(mapping.dance.title, isNot(contains('\t')));
    });

    test('strips spoofing chars from author names', () {
      final mapping = mapCallersCompanionDance(
        CcDanceRecord(
          name: 'Dance',
          authors: ['Folk${rlo}Process', '${zwsp}Roast Chestnut'],
        ),
      );
      expect(mapping.authorNames, ['FolkProcess', 'Roast Chestnut']);
    });

    test('strips spoofing chars from formation detail', () {
      final mapping = mapCallersCompanionDance(
        CcDanceRecord(name: 'Dance', formation: 'Hexagon$bel$zwsp'),
      );
      expect(mapping.dance.formation.shape, FormationShape.other);
      expect(mapping.dance.formation.detail, 'Hexagon');
    });

    test('strips spoofing chars from calling notes', () {
      final mapping = mapCallersCompanionDance(
        CcDanceRecord(
          name: 'Dance',
          notes: 'Careful$zwsp of the ends.$rlo',
          music: 'any good$bel reels',
        ),
      );
      expect(mapping.dance.callingNotes, isNot(contains(rlo)));
      expect(mapping.dance.callingNotes, isNot(contains(zwsp)));
      expect(mapping.dance.callingNotes, isNot(contains(bel)));
      expect(mapping.dance.callingNotes, contains('Careful of the ends.'));
      expect(mapping.dance.callingNotes, contains('Music: any good reels'));
    });
  });

  group('CallersCompanionTextAdapter — hand-prefixed lines (#1908)', () {
    late CallersCompanionTextAdapter adapter;

    setUp(() => adapter = CallersCompanionTextAdapter());

    Future<List<Figure>> figuresFor(String bodyLine) async {
      final drafts = await _importAll(
        adapter,
        'Hand Test\nType: Contra\n\nA1   $bodyLine\n',
      );
      return figuresOf(drafts.single.dance);
    }

    test('"Left-hand star" / "Right hand star 3/4" import as stars', () async {
      final left = (await figuresFor('(8) Left-hand star')).single;
      expect(left.move, 'star');
      expect(left.params, {'hand': 'left', 'beats': 8});
      final right = (await figuresFor('(6) Right hand star 3/4')).single;
      expect(right.move, 'star');
      expect(right.params, {'hand': 'right', 'places': 3, 'beats': 6});
    });

    test(
      'another move with a hyphenated hand reads as its bare side',
      () async {
        final cases = <String, ({String move, Map<String, Object?> params})>{
          '(8) Left-hand allemande': (
            move: 'allemande',
            params: {'who': 'neighbors', 'hand': 'left', 'beats': 8},
          ),
          '(8) Neighbors left-hand allemande 1 1/2': (
            move: 'allemande',
            params: {
              'who': 'neighbors',
              'hand': 'left',
              'travel': 1.5,
              'beats': 8,
            },
          ),
          '(2) Right-hand pull by': (
            move: 'pull_by',
            params: {'hand': 'right', 'beats': 2},
          ),
          '(8) Left-hand revolving door': (
            move: 'revolving_door',
            params: {'hand': 'left', 'beats': 8},
          ),
          // A compound prefix on a line that reads as one figure keeps its
          // total there, as for any other single-figure line.
          '(4,4) Left-hand allemande': (
            move: 'allemande',
            params: {'who': 'neighbors', 'hand': 'left', 'beats': 8},
          ),
        };
        for (final MapEntry(key: line, value: want) in cases.entries) {
          final f = (await figuresFor(line)).single;
          expect(f.move, want.move, reason: line);
          expect(f.params, want.params, reason: line);
          expect(f.note, isNull, reason: line);
        }
      },
    );

    test('a side the reading does not bind to a hand stays custom', () async {
      for (final line in [
        // Read as the circle's direction, not a hand.
        'Left-hand circle',
        // star promenade eats the side and carries no hand (taxonomy v26).
        'Left-hand star promenade',
        // A diagonal, not a hand; chain's own hand comes from its role.
        'On right-hand diagonal ladies chain',
        // A dancer named by position (square dance's "right-hand lady"), not
        // a hand: read with the bare side these become "role2s allemande
        // right", which names a role and a hand the line does not state.
        'Allemande your right-hand lady',
        'Right-hand lady allemande',
        'Pull by the left-hand man',
        'Allemande right-hand lark',
        'Allemande left-hand neighbor',
        // The parser drops the comma, so this reads as the line above.
        'Allemande your right-hand, lady',
        // Two hands. The retry's one-token rule does not decide this line:
        // whichever token is rewritten, the other is left over. No line was
        // found that the rule alone declines.
        'Left-hand allemande and right-hand star',
        // The retry reads "once" and leaves "and a half" as a note in
        // rewritten words.
        'Partners allemande right-hand once and a half',
      ]) {
        final f = (await figuresFor('(8) $line')).single;
        expect(f.isCustom, isTrue, reason: line);
        expect(f.customOrigin, CustomOrigin.importGap, reason: line);
      }
    });

    test('a retry that splits into several figures stays custom', () async {
      // Read with the bare side, the TCB attempt splits this on `;` into a
      // pull by and a swing; the retry keeps only a one-figure reading.
      final f = (await figuresFor('(4,4) Right-hand pull by; swing')).single;
      expect(f.isCustom, isTrue);
      expect(f.params['text'], 'Right-hand pull by; swing');
    });

    test('a line that already structures keeps its own reading', () async {
      // The fan-out reads this as a revolving door with "left-hand" as its
      // note. Read again with the bare side it would take the hand, but the
      // retry only re-reads lines the fan-out missed, so what a line imports
      // as today does not change.
      final f = (await figuresFor('(8) Revolving door left-hand')).single;
      expect(f.move, 'revolving_door');
      expect(f.params, {'beats': 8});
      expect(f.note, 'left-hand');
    });
  });

  // FODA vol. 2: Thatcher Pass is "Proper Triplet (231)", Chris' Crossing
  // is "Improper Quadruplet (2341)". The set shape wins over the
  // proper/improper word, which is kept as the formation detail.
  group('formation names that carry a set shape and a start word', () {
    Future<Formation> read(String name) async {
      final text = 'Dance\nFormation: $name\n\nA1 (8) Do the thing\n';
      return (await _importAll(adapter, text)).single.dance.formation;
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
  });
}
