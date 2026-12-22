import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figures_support.dart';
import '../storage/test_database.dart';

void main() {
  CompendiumRepositories openRepos() {
    final db = openTestDatabase();
    addTearDown(db.close);
    return CompendiumRepositories(db, contraTaxonomy);
  }

  test('a re-import that says no more than the shape keeps what the English '
      'formation states beyond it (ADR-009)', () {
    final stamp = DateTime.utc(2026);
    final fields = EcdFormationFields(
      shape: EcdSetShape.longways,
      setSize: EcdSetSize.of(3),
      unit: EcdSetUnit.couple,
      minorSet: EcdMinorSet.none,
      improperCouples: const [2],
    );
    Dance dance(Formation formation) => Dance(
      id: 'd',
      title: 'A Test Dance',
      form: DanceForm.ecd,
      formation: formation,
      createdAt: stamp,
      updatedAt: stamp,
    );
    Formation after(Formation incoming) => withReimportedChoreography(
      dance(fields.toFormation()),
      dance(incoming),
      updatedAt: stamp,
    ).formation;

    const same = Formation(FormationShape.threeCoupleLongways, improper: true);
    expect(after(same).ecdFields, fields);
    const square = Formation(FormationShape.square);
    expect(after(square), square);
  });

  test('a re-import does not cancel a peer\'s pending deletion', () async {
    // sync-spec 6.8 gates cancellation on the write's provenance, and
    // provenance is about where the content comes from rather than who asked
    // for it. A re-import is user-initiated but writes the *source's*
    // choreography, so it must not cancel a held tombstone: doing so would
    // resurrect a dance a peer deleted on the strength of imported content.
    // Copilot caught this opted in on #1374. The user still has a clean path -
    // editing the dance afterwards is authored, and does cancel.
    final repos = openRepos();
    final stamp = DateTime.utc(2026);
    final held = DateTime.utc(2026, 6, 15, 12);

    final original = Dance(
      id: 'saved',
      title: 'My edited title',
      figures: [
        testFigure(move: customMove, params: {'text': 'old'}),
      ],
      createdAt: stamp,
      updatedAt: stamp,
    );
    await repos.dances.create(original);
    // A program slot is a citation, so the peer's tombstone is held rather
    // than applied and the row stays live and re-importable.
    await repos.programs.create(
      Program(
        id: 'citing-program',
        title: 'Citing program',
        slots: [ProgramSlot(id: 'slot', position: 0, danceId: 'saved')],
        createdAt: stamp,
        updatedAt: stamp,
      ),
    );
    await const SyncApplyEngine().apply(
      candidates: [
        SyncMergeCandidate(
          blob: SyncRecordBlob(
            kind: SyncRecordKind.dance,
            id: 'saved',
            updatedAt: held,
            deletedAt: held,
            existenceAt: held,
            body: syncBodyForEntity(SyncRecordKind.dance, original),
          ),
        ),
      ],
      storage: CompendiumSyncStorage(repos),
    );
    expect(await repos.syncLocal.listPendingDeletions(), hasLength(1));

    expect(
      await replaceDanceChoreography(
        repos,
        targetDanceId: original.id,
        incoming: Dance(
          id: 'remote',
          title: 'Remote title',
          figures: [
            testFigure(move: customMove, params: {'text': 'new'}),
          ],
          createdAt: stamp,
          updatedAt: stamp,
        ),
        expectedUpdatedAt: original.updatedAt,
        now: DateTime.utc(2026, 7),
      ),
      DanceReimportResult.replaced,
    );

    expect(
      await repos.syncLocal.listPendingDeletions(),
      hasLength(1),
      reason:
          'the re-import writes imported content, so it must leave the hold '
          'for a later authored edit to cancel',
    );
  });

  test(
    're-import preserves collection metadata and replaces choreography',
    () async {
      final repos = openRepos();
      final original = Dance(
        id: 'saved',
        title: 'My edited title',
        formation: const Formation(FormationShape.dupleImproper),
        progression: Progression.single,
        figures: [
          testFigure(move: customMove, params: {'text': 'old'}),
        ],
        callingNotes: 'Keep this note',
        rating: 5,
        tagIds: const [],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      await repos.dances.create(original);
      final incoming = Dance(
        id: 'remote',
        title: 'Remote title',
        formation: const Formation(FormationShape.becketCw),
        progression: Progression.double,
        figures: [
          testFigure(move: customMove, params: {'text': 'new'}),
        ],
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );

      expect(
        await replaceDanceChoreography(
          repos,
          targetDanceId: original.id,
          incoming: incoming,
          expectedUpdatedAt: original.updatedAt,
          now: DateTime.utc(2026, 2),
        ),
        DanceReimportResult.replaced,
      );

      final saved = await repos.dances.getById(original.id);
      expect(saved!.title, original.title);
      expect(saved.callingNotes, original.callingNotes);
      expect(saved.rating, original.rating);
      expect(saved.formation, incoming.formation);
      expect(saved.progression, incoming.progression);
      expect(figuresOf(saved), figuresOf(incoming));
      expect(saved.updatedAt, DateTime.utc(2026, 2));
    },
  );

  test('re-import reports a target deleted while previewing', () async {
    final repos = openRepos();
    final incoming = Dance(
      id: 'remote',
      title: 'Remote',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    expect(
      await replaceDanceChoreography(
        repos,
        targetDanceId: 'missing',
        incoming: incoming,
        expectedUpdatedAt: DateTime.utc(2026),
      ),
      DanceReimportResult.targetMissing,
    );
  });

  test('re-import reports a target changed while previewing', () async {
    final repos = openRepos();
    final original = Dance(
      id: 'saved',
      title: 'Saved',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    await repos.dances.create(original);
    await repos.dances.update(
      original.copyWith(
        callingNotes: 'Changed while previewing',
        updatedAt: DateTime.utc(2026, 1, 2),
      ),
    );
    final incoming = original.copyWith(title: 'Incoming');

    expect(
      await replaceDanceChoreography(
        repos,
        targetDanceId: original.id,
        incoming: incoming,
        expectedUpdatedAt: original.updatedAt,
      ),
      DanceReimportResult.targetChanged,
    );
    expect(
      (await repos.dances.getById(original.id))!.callingNotes,
      'Changed while previewing',
    );
  });

  group('an incoming transcription with no usable figures keeps the saved '
      'one', () {
    final stamp = DateTime.utc(2026);
    final provenance = Provenance(
      source: ProvenanceSource.callersbox,
      externalId: '457',
      importedAt: stamp,
    );
    Dance saved(FigureSource figures) => Dance(
      id: 'saved',
      title: 'Saved',
      figuresSource: figures,
      provenance: provenance,
      createdAt: stamp,
      updatedAt: stamp,
    );
    Dance incoming(FigureSource figures) => Dance(
      id: 'remote',
      title: 'Remote',
      figuresSource: figures,
      formation: const Formation(FormationShape.becketCw),
      createdAt: stamp,
      updatedAt: stamp,
    );
    final decoded = DecodedFigures([
      testFigure(move: customMove, params: {'text': 'kept'}),
    ]);
    const unreadable = UnreadableFigures('{"saved": "bytes"}');
    const incomingUnreadable = UnreadableFigures('{"other": "bytes"}');

    for (final (name, existingFigures, incomingFigures)
        in <(String, FigureSource, FigureSource)>[
          ('unreadable over decoded', decoded, incomingUnreadable),
          ('unreadable over unreadable', unreadable, incomingUnreadable),
          ('empty over decoded', decoded, DecodedFigures(const [])),
          ('empty over unreadable', unreadable, DecodedFigures(const [])),
        ]) {
      test(name, () {
        final existing = saved(existingFigures);
        final result = withReimportedChoreography(
          existing,
          incoming(incomingFigures),
          updatedAt: DateTime.utc(2026, 2),
        );

        expect(result.figuresSource, existing.figuresSource);
        expect(result.formation, const Formation(FormationShape.becketCw));
        expect(result.provenance, provenance);
      });
    }
  });

  group('dance form', () {
    final stamp = DateTime.utc(2026);
    final contraFigures = DecodedFigures([
      testFigure(move: customMove, params: {'text': 'contra line'}),
    ]);
    final ecdFigures = DecodedFigures([
      testFigure(move: customMove, params: {'text': 'English line'}),
    ]);
    final existing = Dance(
      id: 'saved',
      title: 'Saved',
      figuresSource: contraFigures,
      formation: const Formation(FormationShape.dupleImproper),
      createdAt: stamp,
      updatedAt: stamp,
    );
    Dance english(FigureSource figures) => Dance(
      id: 'remote',
      title: 'Remote',
      form: DanceForm.ecd,
      figuresSource: figures,
      formation: const Formation(FormationShape.dupleMinor),
      createdAt: stamp,
      updatedAt: stamp,
    );

    test('travels with the figures taken', () {
      final result = withReimportedChoreography(
        existing,
        english(ecdFigures),
        updatedAt: DateTime.utc(2026, 2),
      );
      expect(result.form, DanceForm.ecd);
      expect(result.figuresSource, ecdFigures);
      expect(result.formation, const Formation(FormationShape.dupleMinor));
    });

    test(
      'fills an empty meter and key with the figures, and keeps a set one',
      () {
        final englishWithMusic = english(
          ecdFigures,
        ).copyWith(meter: '3/2', musicalKey: 'G');
        final filled = withReimportedChoreography(
          existing,
          englishWithMusic,
          updatedAt: DateTime.utc(2026, 2),
        );
        expect(filled.meter, '3/2');
        expect(filled.musicalKey, 'G');

        final kept = withReimportedChoreography(
          existing.copyWith(meter: '6/8', musicalKey: 'Dm'),
          englishWithMusic,
          updatedAt: DateTime.utc(2026, 2),
        );
        expect(kept.meter, '6/8');
        expect(kept.musicalKey, 'Dm');

        final noFigures = withReimportedChoreography(
          existing,
          english(DecodedFigures(const [])).copyWith(meter: '3/2'),
          updatedAt: DateTime.utc(2026, 2),
        );
        expect(noFigures.meter, '');
      },
    );

    // Pre-release audit finding C-01: a dance imported as contra and
    // re-imported as English took figures counted in 3-beat bars but kept the
    // standard structure of four 16-beat phrases, so its phrase labels cut
    // figures mid-phrase.
    test('takes the phrase structure with the figures over the standard '
        'one, and keeps one the person set', () {
      final triple = DecodedFigures([
        for (var i = 0; i < 8; i++)
          testFigure(move: customMove, params: {'text': '4 bars', 'beats': 12}),
      ]);
      final incoming = english(
        triple,
      ).copyWith(meter: '3/2', phraseStructure: '4*8*3');
      final taken = withReimportedChoreography(
        existing,
        incoming,
        updatedAt: DateTime.utc(2026, 2),
      );
      expect(taken.phraseStructure.raw, '4*8*3');
      expect(
        [for (final f in taken.sectionedFigures) f.label],
        ['A1', 'A1', 'A2', 'A2', 'B1', 'B1', 'B2', 'B2'],
      );

      final kept = withReimportedChoreography(
        existing.copyWith(phraseStructure: '3*8*2 + 1*4*2'),
        incoming,
        updatedAt: DateTime.utc(2026, 2),
      );
      expect(kept.phraseStructure.raw, '3*8*2 + 1*4*2');

      final noFigures = withReimportedChoreography(
        existing,
        english(DecodedFigures(const [])).copyWith(phraseStructure: '4*8*3'),
        updatedAt: DateTime.utc(2026, 2),
      );
      expect(noFigures.phraseStructure.raw, '');
    });

    test('stays, with its formation, when no figures are taken', () {
      final result = withReimportedChoreography(
        existing,
        english(DecodedFigures(const [])),
        updatedAt: DateTime.utc(2026, 2),
      );
      expect(result.form, DanceForm.contra);
      expect(result.figuresSource, contraFigures);
      expect(result.formation, const Formation(FormationShape.dupleImproper));
    });
  });

  group('title and credit', () {
    final stamp = DateTime.utc(2026);
    final existing = Dance(
      id: 'saved',
      title: 'Saved title',
      authorIds: const ['mine'],
      callingNotes: 'My notes',
      rating: 4,
      tagIds: const ['tag'],
      createdAt: stamp,
      updatedAt: stamp,
    );
    Dance incoming({List<String>? authors}) => Dance(
      id: 'remote',
      title: 'Corrected title',
      authorIds: authors ?? const ['theirs'],
      callingNotes: 'Their notes',
      createdAt: stamp,
      updatedAt: stamp,
    );

    test('stay unless asked for', () {
      final result = withReimportedChoreography(
        existing,
        incoming(),
        updatedAt: DateTime.utc(2026, 2),
      );
      expect(result.title, 'Saved title');
      expect(result.authorIds, ['mine']);
    });

    test('are taken when asked for, and nothing else is', () {
      final result = withReimportedChoreography(
        existing,
        incoming(),
        updatedAt: DateTime.utc(2026, 2),
        alsoTitleAndCredit: true,
      );
      expect(result.title, 'Corrected title');
      expect(result.authorIds, ['theirs']);
      expect(result.callingNotes, 'My notes');
      expect(result.rating, 4);
      expect(result.tagIds, ['tag']);
    });

    test('an empty incoming credit keeps the saved one', () {
      final result = withReimportedChoreography(
        existing,
        incoming(authors: const []),
        updatedAt: DateTime.utc(2026, 2),
        alsoTitleAndCredit: true,
      );
      expect(result.title, 'Corrected title');
      expect(result.authorIds, ['mine']);
    });
  });
}
