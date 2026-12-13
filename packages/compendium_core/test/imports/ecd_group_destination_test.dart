import 'package:compendium_core/compendium_core.dart';
import 'package:test/test.dart';

/// The ECD line reader gives a `meanwhile` or `sequence` the group-wide
/// destination its last step ends with (ECD taxonomy v2, #2875; the
/// maintainer, 13 December 2026), and leaves every other destination on its
/// step.
void main() {
  final renderer = FigureRenderer(shippedTaxonomies.forForm(DanceForm.ecd));

  Figure read(String line) {
    final figure = parseEcdFigureLine(line);
    expect(figure, isNotNull, reason: line);
    expect(figure!.isCustom, isFalse, reason: line);
    return figure;
  }

  /// Every destination anywhere below [figure], the container's own left out.
  List<Object?> childDestinations(Figure figure) => [
    for (final child in figure.subFigures) ...[
      if (child.params.containsKey('destination')) child.params['destination'],
      ...childDestinations(child),
    ],
  ];

  group('a group-wide destination goes on the group', () {
    for (final (line, kind, destination) in [
      (
        '1s cast down as 2s lead up, ending improper',
        meanwhileMove,
        'allImproper',
      ),
      (
        'partners set and turn single, ending improper',
        sequenceMove,
        'allImproper',
      ),
      ('1s cross and go below, ending improper', sequenceMove, 'allImproper'),
      (
        'all set and turn single into a line of four',
        sequenceMove,
        'lineOfFour',
      ),
      // A last side that is a sequence gives it to the outer meanwhile.
      (
        '2s lead up as 1s set and cast down, ending proper',
        meanwhileMove,
        'allProper',
      ),
      // Sentences read as one sequence.
      (
        'Partners set. Turn single, ending improper.',
        sequenceMove,
        'allImproper',
      ),
    ]) {
      test(line, () {
        final figure = read(line);
        expect(figure.move, kind);
        expect(containerDestinationOf(figure), destination);
        expect(childDestinations(figure), isEmpty);
        // And the line it displays reads back the same, except for the
        // sentences, whose second step states no subject: the display gives
        // it the first step's, with or without a destination.
        if (line.contains('.')) return;
        expect(
          parseEcdFigureLine(renderer.render(figure, Dialect.canonical)),
          figure,
        );
      });
    }
  });

  group("a step's own destination stays on the step", () {
    for (final (line, destination) in [
      ('1s cast down and lead up to second place', 'secondPlace'),
      ('partners set and turn single back to place', 'place'),
      ('1s cast down as 2s lead up to second place', 'secondPlace'),
    ]) {
      test(line, () {
        final figure = read(line);
        expect(figure.isContainer, isTrue);
        expect(figure.params.containsKey('destination'), isFalse);
        expect(childDestinations(figure), [destination]);
      });
    }
  });

  test('a single movement keeps its group-wide destination', () {
    final figure = read('partners lead up, ending improper');
    expect(figure.move, 'ecd_lead');
    expect(figure.params['destination'], 'allImproper');
  });

  test("a double figure eight's closing ending stays the figure eight's", () {
    final figure = read(
      '1s and 2s double figure eight, 1s cross and 2s cast to start, '
      'ending improper',
    );
    expect(figure.move, ecdFigureEightMoveId);
    expect(figure.params['destination'], 'allImproper');
  });

  test("a modifier keeps its core's destination on the core", () {
    final figure = read('1s cast down, ending improper, bending the line');
    expect(figure.isModifier, isTrue);
    expect(figure.params.containsKey('destination'), isFalse);
    expect(figure.subFigures.first.params['destination'], 'allImproper');
  });
}
