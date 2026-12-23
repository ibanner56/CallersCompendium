import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

/// A dialect's wording that is still the text the editor started it from says
/// nothing of the caller's own, so every line reads as if there were none
/// (#2996, the maintainer's ruling of 23 December 2026).
void main() {
  final lr = Dialect.larksRobins;

  FigureRenderer rendererFor(DanceForm form) =>
      FigureRenderer(shippedTaxonomies.forForm(form));

  /// The text the editor saves for [id] (and [branch]) when nothing is edited.
  String starting(FigureRenderer r, String id, [String? branch]) =>
      checkWording(
        branch == null
            ? r.moveWordingTemplate(id)!
            : r.moveWordingBranchTemplate(id, branch)!,
        r.moveWordingVocabulary(id, lr),
      ).stored!;

  /// [lr] with the starting text of [id] saved, plus [added].
  Dialect saved(FigureRenderer r, String id, {String added = ''}) {
    final branches = r.moveWordingBranchIds(id);
    return branches.isEmpty
        ? lr.copyWith(moveWordings: {id: '${starting(r, id)}$added'})
        : lr.copyWith(
            moveWordingBranches: {
              id: {for (final b in branches) b: '${starting(r, id, b)}$added'},
            },
          );
  }

  List<String> wordableIds(DanceForm form) {
    final tx = shippedTaxonomies.forForm(form);
    return [
      for (final id in [
        ...tx.moves.keys,
        for (final alias in tx.aliases.values)
          if (alias.listedAsMove) alias.id,
      ])
        if (id != customMoveId && shippedTaxonomies.formOfMoveId(id) == form)
          id,
    ];
  }

  final cores = {
    DanceForm.contra: testFigure(move: 'swing', params: {'who': 'partners'}),
    DanceForm.ecd: testFigure(
      move: 'ecd_lead',
      params: {
        'who': ['ones'],
        'where': 'up',
      },
    ),
    DanceForm.square: testFigure(move: 'sq_promenade'),
  };

  for (final form in DanceForm.values) {
    test('${form.name}: a starting text saved untouched changes no line', () {
      final r = rendererFor(form);
      final tx = shippedTaxonomies.forForm(form);
      final mismatches = <String>[];
      var compared = 0;
      var edited = 0;
      for (final id in wordableIds(form)) {
        if (r.moveWordingTemplate(id) == null) continue;
        final untouched = saved(r, id);
        final changed = saved(r, id, added: ' indeed');
        for (final params in <Map<String, Object?>>[
          {},
          for (final MapEntry(key: name, value: spec)
              in tx.resolve(id)!.params.entries)
            for (final value in _sampleValues(spec)) {name: value},
        ]) {
          final Figure figure;
          try {
            figure = testFigure(move: id, params: params);
          } on StateError {
            continue; // Not a figure the editor would save.
          }
          compared++;
          final modifier = Figure.modifier(
            figures: [cores[form]!, figure],
            beats: 8,
          );
          for (final (what, line) in <(String, String Function(Dialect))>[
            ('line', (d) => r.render(figure, d)),
            ('summary', (d) => r.renderSummary(figure, d)),
            ('spoken', (d) => r.renderSummary(figure, d, verbose: true)),
            ('modifier', (d) => r.render(modifier, d)),
            ('modifier summary', (d) => r.renderSummary(modifier, d)),
          ]) {
            if (line(untouched) != line(lr)) {
              mismatches.add(
                '$id $params $what: "${line(untouched)}", not "${line(lr)}"',
              );
            }
          }
          // A control: the same text with a word added is a wording.
          if (r.render(figure, changed).endsWith(' indeed')) edited++;
        }
      }
      expect(compared, greaterThan(100));
      expect(edited, greaterThan(compared * 0.9));
      expect(mismatches, isEmpty);
    });
  }

  test('the lines #2996 names', () {
    final ecd = rendererFor(DanceForm.ecd);
    final contra = rendererFor(DanceForm.contra);
    String child(FigureRenderer r, DanceForm form, String id) => r.render(
      Figure.modifier(
        figures: [
          cores[form]!,
          testFigure(move: id),
        ],
        beats: 8,
      ),
      saved(r, id),
    );
    expect(
      child(ecd, DanceForm.ecd, 'ecd_mad_robin'),
      'ones lead up, with a mad robin',
    );
    expect(
      child(contra, DanceForm.contra, 'petronella'),
      'partner swing, balance & doing a petronella',
    );
    expect(
      contra.renderSummary(
        testFigure(move: 'petronella'),
        saved(contra, 'petronella'),
      ),
      'balance & petronella',
    );
  });

  group('withoutStartingMoveWordings', () {
    final r = rendererFor(DanceForm.contra);
    Map<String, String> branches(String added) => {
      'ordinary': '${starting(r, 'promenade', 'ordinary')}$added',
      'singleFile': starting(r, 'promenade', 'singleFile'),
    };

    test('drops untouched wordings and keeps the rest', () {
      final dialect = lr.copyWith(
        moveWordings: {
          'petronella': starting(r, 'petronella'),
          'swing': '{who} twirl',
          'userFigure:1': '{who} zoom',
        },
        moveWordingBranches: {'promenade': branches('')},
      );
      final kept = r.withoutStartingMoveWordings(dialect);
      expect(kept.moveWordings.keys, ['swing', 'userFigure:1']);
      expect(kept.moveWordingBranches, isEmpty);
    });

    test('keeps every branch beside an edited one', () {
      final dialect = lr.copyWith(
        moveWordingBranches: {'promenade': branches(' grandly')},
      );
      expect(r.withoutStartingMoveWordings(dialect), same(dialect));
    });

    test('an untouched branch never gives way to an older whole wording', () {
      final dialect = lr.copyWith(
        moveWordings: {'promenade': '{who} parade'},
        moveWordingBranches: {'promenade': branches('')},
      );
      final figure = testFigure(move: 'promenade');
      expect(r.render(figure, dialect), r.render(figure, lr));
      final kept = r.withoutStartingMoveWordings(dialect);
      expect(r.render(figure, kept), r.render(figure, lr));
    });
  });

  test('a wording with anything changed is still used', () {
    final r = rendererFor(DanceForm.contra);
    final figure = testFigure(move: 'petronella');
    expect(
      r.renderSummary(figure, saved(r, 'petronella', added: ' indeed')),
      'petronella indeed',
    );
    expect(
      r.renderSummary(
        figure,
        lr.copyWith(moveWordings: {'petronella': '{move}'}),
      ),
      'petronella',
    );
  });
}

/// Values of [spec] to try: each choice, both sides of a switch, a number,
/// and one named dancer.
List<Object?> _sampleValues(ParamSpec spec) => switch (spec.kind) {
  ParamKind.flag => [true, false],
  ParamKind.number => [3],
  ParamKind.dancerList => [
    [_firstNamed(spec)],
  ],
  ParamKind.dancerSet || ParamKind.dancerPair => [_firstNamed(spec)],
  ParamKind.text || ParamKind.beats => const [],
  _ => [...?spec.choices],
};

String _firstNamed(ParamSpec spec) => (spec.choices ?? ParamVocab.dancerSets)
    .firstWhere((c) => c != ParamVocab.unspecified);
