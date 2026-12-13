import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// A container's destination (ECD taxonomy v2, #2875): where the whole group
/// ends, read ", " and the destination's words after the group's line, on
/// every render path, canonical included, and only when one is stated.
void main() {
  final ecd = shippedTaxonomies.forForm(DanceForm.ecd);
  final renderer = FigureRenderer(ecd);
  final dialect = Dialect.larksRobins;

  final cast = Figure(
    move: 'ecd_cast',
    params: const {
      'who': ['ones'],
      'direction': 'down',
    },
  );
  final lead = Figure(
    move: 'ecd_lead',
    params: const {
      'who': ['twos'],
      'where': 'up',
    },
  );
  final leadToSecond = Figure(
    move: 'ecd_lead',
    params: const {
      'who': ['twos'],
      'where': 'up',
      'destination': 'firstPlace',
    },
  );

  Figure build(String kind, Map<String, Object?> destination) => switch (kind) {
    meanwhileMove => Figure.meanwhile(
      figures: [cast, lead],
      beats: 8,
      extraParams: destination,
    ),
    modifierMove => Figure.modifier(
      figures: [cast, lead],
      beats: 8,
      extraParams: destination,
    ),
    _ => Figure.sequence(
      figures: [cast, lead],
      beats: 8,
      extraParams: destination,
    ),
  };

  final renders = <String, String Function(FigureRenderer, Figure)>{
    'render': (r, f) => r.render(f, dialect),
    'render with decimals': (r, f) => r.render(f, dialect, decimals: true),
    'renderVerbose': (r, f) => r.renderVerbose(f, dialect),
    'renderSummary': (r, f) => r.renderSummary(f, dialect),
    'renderSummary verbose': (r, f) =>
        r.renderSummary(f, dialect, verbose: true),
    'renderSummaryWithCanonicalDiscouragedTerms': (r, f) =>
        r.renderSummaryWithCanonicalDiscouragedTerms(f, dialect),
    'renderCanonical': (r, f) => r.renderCanonical(f),
  };

  group('every render path adds the destination after the whole line', () {
    for (final kind in containerMoves) {
      for (final MapEntry(key: name, value: render) in renders.entries) {
        test('$kind, $name', () {
          final plain = render(renderer, build(kind, const {}));
          final ended = render(
            renderer,
            build(kind, const {'destination': 'allImproper'}),
          );
          expect(ended, '$plain, ending improper');
        });
      }
    }
  });

  test('the display reads as the maintainer approved', () {
    expect(
      renderer.render(
        build(meanwhileMove, const {'destination': 'allImproper'}),
        dialect,
      ),
      'ones cast down while twos lead up, ending improper',
    );
    expect(
      renderer.renderCanonical(
        build(meanwhileMove, const {'destination': 'lineOfFour'}),
      ),
      'ones cast down meanwhile twos lead up, into a line of four',
    );
  });

  test('a container with no destination reads exactly as before', () {
    for (final kind in containerMoves) {
      final before = build(kind, const {});
      for (final unstated in [
        const <String, Object?>{'destination': ParamVocab.unspecified},
        // A value no build offers (a newer build's, or a hand-edited file)
        // is kept but read as none.
        const <String, Object?>{'destination': 'top'},
        const <String, Object?>{'destination': 'somewhereNew'},
        const <String, Object?>{'destination': 3},
      ]) {
        for (final render in renders.values) {
          expect(
            render(renderer, build(kind, unstated)),
            render(renderer, before),
            reason: '$kind $unstated',
          );
        }
      }
    }
  });

  test('a child keeps its own destination beside the group\'s', () {
    final figure = Figure.sequence(
      figures: [cast, leadToSecond],
      beats: 8,
      extraParams: const {'destination': 'allImproper'},
    );
    expect(
      renderer.render(figure, dialect),
      'ones cast down and twos lead up, to first place, ending improper',
    );
  });

  test('placeOf names its dancers in the dialect; custom reads its words', () {
    final placeOf = build(sequenceMove, const {
      'destination': 'placeOf',
      ecdDestinationOfParam: 'firstCorners',
    });
    expect(
      renderer.render(placeOf, dialect),
      endsWith(", to first corners' place"),
    );
    expect(
      renderer.renderCanonical(placeOf),
      endsWith(", to first corners' place"),
    );
    final custom = build(sequenceMove, const {
      'destination': 'custom',
      ecdDestinationTextParam: 'the middle of the set',
    });
    expect(
      renderer.render(custom, dialect),
      endsWith(', to the middle of the set'),
    );
    // Without its words, each reads as nothing, as on a movement.
    expect(
      renderer.render(
        build(sequenceMove, const {'destination': 'custom'}),
        dialect,
      ),
      renderer.render(build(sequenceMove, const {}), dialect),
    );
    expect(
      renderer.render(
        build(sequenceMove, const {'destination': 'placeOf'}),
        dialect,
      ),
      renderer.render(build(sequenceMove, const {}), dialect),
    );
  });

  test('a nested container reads its own destination inside the line', () {
    final inner = Figure.sequence(
      figures: [cast, lead],
      beats: 8,
      extraParams: const {'destination': 'secondPlace'},
    );
    final outer = Figure.meanwhile(
      figures: [
        inner,
        Figure(
          move: 'ecd_set',
          params: const {
            'who': ['threes'],
          },
        ),
      ],
      beats: 8,
      extraParams: const {'destination': 'allProper'},
    );
    final line = renderer.render(outer, dialect);
    expect(line, contains(', to second place while '));
    expect(line, endsWith(', ending proper'));
    expect(
      renderer.renderCanonical(outer),
      allOf(
        contains(', to second place meanwhile '),
        endsWith(', ending proper'),
      ),
    );
  });

  test('a title opens the line and the destination closes it', () {
    final figure = Figure.sequence(
      figures: [cast, lead],
      beats: 8,
      title: 'Hole in the wall',
      extraParams: const {'destination': 'allImproper'},
    );
    final line = renderer.render(figure, dialect);
    expect(line, startsWith('Hole in the wall - '));
    expect(line, endsWith(', ending improper'));
  });

  test('a wording override replaces the line, destination and all', () {
    final figure = Figure.sequence(
      figures: [cast, lead],
      beats: 8,
      wordingOverride: 'cast and lead',
      extraParams: const {'destination': 'allImproper'},
    );
    expect(renderer.render(figure, dialect), 'cast and lead');
    expect(renderer.renderSummary(figure, dialect), 'cast and lead');
    // Canonical text never reads a wording override, so it keeps the end.
    expect(renderer.renderCanonical(figure), endsWith(', ending improper'));
  });

  test('a renderer of any form reads a stored destination', () {
    // The repository, sync and export render with `anyForm`, whose form is
    // contra's: gating on the form would leave it out of the search index.
    final figure = build(meanwhileMove, const {'destination': 'allImproper'});
    expect(shippedTaxonomies.anyForm.form, DanceForm.contra);
    expect(
      FigureRenderer(shippedTaxonomies.anyForm).renderCanonical(figure),
      'ones cast down meanwhile twos lead up, ending improper',
    );
  });

  test('the codec carries a container destination through', () {
    final figure = build(sequenceMove, const {
      'destination': 'custom',
      ecdDestinationTextParam: 'the middle of the set',
    });
    expect(figureFromJson(figureToJson(figure)), figure);
  });
}
