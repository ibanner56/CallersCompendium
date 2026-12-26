import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';
import '../storage/fixtures.dart';
import '../storage/test_database.dart';

/// A heading, a comment and a diagram come back from storage, a backup or
/// share file, and Device Sync exactly as they went in (ADR-014 §3.1, §3.4),
/// the picture's spacing, line breaks and role letters included. So do a step
/// left out of the count and an author's phrase label (§5, §6).
void main() {
  final lines = [
    headingLine('Part 2: role1s active'),
    Figure(move: 'swing', params: const {'who': 'partners', 'beats': 8}),
    commentLine('All home'),
    testFigure(
      move: 'circle',
      params: const {'beats': 8},
    ).withStepMarks(uncounted: true, phraseLabel: '2nd A1'),
    diagramLine(sampleDrawing, caption: 'Where role2s stand'),
    diagramLine(sampleDrawing),
    // One that holds nothing, which only an import or the editor drops.
    diagramLine(''),
    // A kind from a newer build, which this one shows as plain free text.
    testFigure(
      move: customMove,
      params: const {'text': 'Encore', 'beats': 0, lineKindParam: 'chorus'},
    ),
  ];

  List<Figure> figuresOf(Dance? dance) =>
      (dance!.figuresSource as DecodedFigures).figures;

  test('saving and reading a dance', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repos = CompendiumRepositories(db, contraTaxonomy);
    await repos.dances.create(sampleDance(id: 'd1', figures: lines));
    expect(figuresOf(await repos.dances.getById('d1')), lines);
    // Nor does a repair that rewrites stored figures touch one.
    await repos.ensureMigrated();
    expect(figuresOf(await repos.dances.getById('d1')), lines);
  });

  test('a backup or share file', () {
    final encoded = encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026),
        dances: [sampleDance(id: 'd1', figures: lines)],
      ),
    );
    final decoded = decodeArchive(encoded);
    expect(decoded.errors, isEmpty);
    expect(decoded.warnings, isEmpty);
    expect(figuresOf(decoded.archive.dances.single), lines);
    // The lines need no newer schema version: an older build reads the file.
    final plain = encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026),
        dances: [sampleDance(id: 'd1')],
      ),
    );
    Object? versionOf(String json) =>
        (jsonDecode(json) as Map<String, Object?>)['schemaVersion'];
    expect(versionOf(plain), isNotNull);
    expect(versionOf(encoded), versionOf(plain));
  });

  test('a file nobody vouches for loses control characters, and nothing '
      'else', () {
    final encoded = encodeArchive(
      CompendiumArchive(
        exportedAt: DateTime.utc(2026),
        dances: [
          sampleDance(
            id: 'd1',
            figures: [diagramLine('\u202E$sampleDrawing\u0007')],
          ),
        ],
      ),
    );
    final figure = figuresOf(decodeArchive(encoded).archive.dances.single);
    expect(figure.single.drawing, sampleDrawing);
  });

  test('Device Sync', () {
    final dance = sampleDance(id: 'd1', figures: lines);
    final body = syncBodyForEntity(SyncRecordKind.dance, dance);
    final admission = admitSyncInboundCandidate(
      SyncMergeCandidate(
        blob: SyncRecordBlob(
          kind: SyncRecordKind.dance,
          id: 'd1',
          updatedAt: dance.updatedAt,
          deletedAt: null,
          existenceAt: dance.updatedAt,
          body: body,
        ),
        peerId: 'peer-a',
      ),
    );
    expect(admission.report, isNull);
    final figures = admission.candidate!.blob.body['figures']! as List<Object?>;
    expect([
      for (final figure in figures)
        figureFromJson((figure as Map).cast<String, Object?>()),
    ], lines);
  });
}
