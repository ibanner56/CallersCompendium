import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// Sync-spec §6.3 (amended 2026-12-13): an equal-`updatedAt` tie between
/// dances that are one dance once each is stored as a save on this build
/// stores it — a borrowed figure on one side, the twin it was upgraded to on
/// the other (ADR-010 §4.6) — is settled without the user, the same way on
/// every device; any other difference still goes to the user.
///
/// Other sessions edit the taxonomies and the twin tables, so the first test
/// checks the twin these rely on (the positive control).
void main() {
  const engine = SyncMergeEngine();
  final stamp = DateTime.utc(2026, 7, 15, 12);

  final circle = Figure(
    move: 'circle',
    params: const {'direction': 'left', 'places': 3, 'beats': 8},
    note: 'gently',
  );
  final star = Figure(
    move: 'star',
    params: const {'hand': 'right', 'places': 4, 'beats': 8},
  );

  test('controls: the twins these tests rely on', () {
    expect(
      shippedCounterparts.fullTwin(circle, DanceForm.ecd)?.move,
      'ecd_circle',
    );
    expect(shippedCounterparts.fullTwin(star, DanceForm.ecd), isNotNull);
  });

  Figure twin(Figure figure) =>
      shippedCounterparts.fullTwin(figure, DanceForm.ecd)!;

  SyncMergeCandidate dance(
    List<Figure> figures, {
    String walkthrough = '',
    String form = 'ecd',
    String title = 'Hey Day',
    String? peerId,
    List<Object?>? rawFigures,
    String? meter,
  }) => SyncMergeCandidate(
    blob: SyncRecordBlob(
      kind: SyncRecordKind.dance,
      id: 'd1',
      updatedAt: stamp,
      deletedAt: null,
      existenceAt: stamp,
      body: {
        'id': 'd1',
        'title': title,
        'form': form,
        'formation': {'shape': 'duple_minor'},
        'progression': 'single',
        'phraseStructure': '',
        'meter': ?meter,
        'figures': rawFigures ?? [for (final f in figures) figureToJson(f)],
        'hook': '',
        'callingNotes': '',
        'walkthrough': walkthrough,
        'authorIds': const <String>[],
        'tagIds': const <String>[],
        'createdAt': stamp.toIso8601String(),
      },
    ),
    peerId: peerId,
  );

  const address = (kind: SyncRecordKind.dance, recordId: 'd1');

  SyncMergeDecision decide(SyncMergeCandidate mine, SyncMergeCandidate theirs) {
    final plan = engine.plan(
      local: {address: mine},
      baseline: const {},
      peers: [
        {address: SyncMergeCandidate(blob: theirs.blob, peerId: 'p')},
      ],
    );
    return plan.decisions.single;
  }

  /// The wire hash each side keeps, deciding from each side.
  List<String?> keptFromBothSides(
    SyncMergeCandidate left,
    SyncMergeCandidate right,
  ) => [
    decide(left, right).winner?.wireHash,
    decide(right, left).winner?.wireHash,
  ];

  test('a borrowed figure against the twin it upgrades to is settled without '
      'asking, keeping the upgraded body on both devices', () {
    // Under several titles, so the upgraded body's content hash is not
    // always the lower: the pick must prefer it, not happen to land on it.
    for (final title in ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H']) {
      final borrowed = dance([star, circle], title: title);
      final partly = dance([star, twin(circle)], title: title);
      final full = dance([twin(star), twin(circle)], title: title);
      for (final (left, right) in [(borrowed, full), (partly, full)]) {
        expect(decide(left, right).action, isNot(SyncMergeAction.review));
        expect(decide(right, left).action, isNot(SyncMergeAction.review));
        expect(keptFromBothSides(left, right), [
          full.wireHash,
          full.wireHash,
        ], reason: title);
      }
    }
    final borrowed = dance([star, circle]);
    final full = dance([twin(star), twin(circle)]);
    // This device holds the upgraded body: it stands, and is published.
    expect(decide(full, borrowed).action, SyncMergeAction.upload);
    // This device holds the borrowed one: it takes the upgraded body.
    expect(decide(borrowed, full).action, SyncMergeAction.download);
  });

  test('copies upgraded differently, neither yet stored as this build stores '
      'it, settle on one of them, the same on both devices', () {
    // Each upgraded one figure: both are one dance once stored, and neither
    // is stored that way yet. The pick is by content hash, so the same on
    // every device; the upgrade after the pass then rewrites it.
    final left = dance([twin(star), circle]);
    final right = dance([star, twin(circle)]);
    expect(decide(left, right).action, isNot(SyncMergeAction.review));
    final kept = keptFromBothSides(left, right);
    expect(kept[0], isNotNull);
    expect(kept[0], kept[1]);
    expect([left.wireHash, right.wireHash], contains(kept[0]));
  });

  // A pass through that states no count keeps its one bar in a 3/4 dance
  // (the maintainer's decision, 13 December 2026): 3 beats.
  test('in a 3/4 dance a borrowed figure against the twin a save upgrades '
      'it to, its count in bars of the meter, is settled', () {
    final passThrough = Figure(move: 'pass_through', params: const {});
    final saved = upgradeBorrowedTwins(
      Dance(
        id: 'd1',
        title: 'Hey Day',
        form: DanceForm.ecd,
        meter: '3/4',
        figures: [passThrough],
        createdAt: stamp,
        updatedAt: stamp,
      ),
    ).dance;
    final twinFigure = switch (saved.figuresSource) {
      DecodedFigures(:final figures) => figures.single,
      UnreadableFigures() => fail('unreadable'),
    };
    // Control: the save path counts it in the meter's bars.
    expect(twinFigure.move, 'ecd_pass_through');
    expect(twinFigure.params['beats'], 3);
    final borrowed = dance([passThrough], meter: '3/4');
    final upgraded = dance([twinFigure], meter: '3/4');
    expect(keptFromBothSides(borrowed, upgraded), [
      upgraded.wireHash,
      upgraded.wireHash,
    ]);
    // The twin counted as contra counts it (2 beats, two-thirds of a bar) is
    // not what a save of the borrowed copy stores: that still asks.
    final contraCount = dance([
      twinFigure.copyWith(params: {...twinFigure.params, 'beats': 2}),
    ], meter: '3/4');
    expect(decide(borrowed, contraCount).action, SyncMergeAction.review);
    expect(decide(contraCount, borrowed).action, SyncMergeAction.review);
  });

  test('a legacy move ID against the ID a save stores is settled', () {
    final legacy = Figure(
      move: 'pull_by_dancers',
      params: const {'hand': 'right', 'beats': 2},
    );
    final asStored = figureMoveIdsAsStored(legacy, shippedTaxonomies.anyForm);
    // Control: a save does store it under another ID.
    expect(asStored.move, isNot(legacy.move));
    // In a contra dance, where the figure is the dance's own: in an English
    // one the twin upgrade would rewrite both.
    final old = dance([legacy], form: 'contra');
    final saved = dance([asStored], form: 'contra');
    expect(keptFromBothSides(old, saved), [saved.wireHash, saved.wireHash]);
  });

  test('an upgrade alongside a difference in another field still asks', () {
    final borrowed = dance([circle], walkthrough: 'mine');
    final upgraded = dance([twin(circle)], walkthrough: 'theirs');
    expect(decide(borrowed, upgraded).action, SyncMergeAction.review);
    expect(decide(upgraded, borrowed).action, SyncMergeAction.review);
  });

  test('two borrowed copies that differ in another field still ask', () {
    final left = dance([circle], walkthrough: 'mine');
    final right = dance([circle], walkthrough: 'theirs');
    expect(decide(left, right).action, SyncMergeAction.review);
  });

  test('a figure difference that is not the upgrade still asks', () {
    // The twin, but at other beats: no save makes the two the same.
    final other = twin(circle);
    final longer = other.copyWith(params: {...other.params, 'beats': 16});
    expect(
      decide(dance([circle]), dance([longer])).action,
      SyncMergeAction.review,
    );
    expect(
      decide(dance([longer]), dance([circle])).action,
      SyncMergeAction.review,
    );
  });

  test('a contra dance holding the circle is not an English one holding its '
      'twin', () {
    expect(
      decide(dance([circle], form: 'contra'), dance([twin(circle)])).action,
      SyncMergeAction.review,
    );
  });

  test('a figure list a save cannot read is compared as given, without '
      'throwing', () {
    // `{"move": ""}` fails in the Figure constructor (an ArgumentError, not
    // a FormatException); a save treats such a list as unreadable and
    // changes none of it, so neither copy is read as stored.
    expect(() => figureFromJson(const {'move': ''}), throwsArgumentError);
    final bad = <String, Object?>{'move': ''};
    for (final (left, right) in [
      (
        dance(const [], rawFigures: [bad, figureToJson(circle)]),
        dance(const [], rawFigures: [bad, figureToJson(twin(circle))]),
      ),
      (dance(const [], rawFigures: [bad]), dance([circle])),
    ]) {
      expect(decide(left, right).action, SyncMergeAction.review);
      expect(decide(right, left).action, SyncMergeAction.review);
    }
  });
}
