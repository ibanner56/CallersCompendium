import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:test/test.dart';

import '../figure_lines_support.dart';

/// Headings, comments and diagrams in a dance's text export (ADR-014 §7): on
/// lines of their own, with no count and no phrase label.
void main() {
  final swing = testFigure(move: 'swing', params: const {'beats': 16});
  final circle = testFigure(move: 'circle', params: const {'beats': 8});
  final untimed = testFigure(move: 'cast', params: const {'beats': 0});

  List<String> lines(
    List<Figure> figures, {
    bool compact = false,
    Dialect? dialect,
  }) {
    final text = danceToPlainText(
      Dance(
        id: 'd1',
        title: 'The Paper Lantern',
        formation: const Formation(FormationShape.dupleImproper),
        figures: figures,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
      dialect: dialect ?? Dialect.canonical,
      authorNames: const [],
      formationLabel: 'Duple improper',
      statusLabel: 'Active',
      compactFigures: compact,
    ).split('\n');
    return text.sublist(text.indexOf('Figures:') + 1);
  }

  // The count an older build may have given a line is never printed either.
  for (final beats in [0, 8]) {
    final dance = [
      headingLine('Part 1', beats: beats),
      swing,
      commentLine('All home', beats: beats),
      circle,
      headingLine('Part 2', beats: beats),
      circle,
      diagramLine('x o', caption: 'The end', beats: beats),
    ];

    test('the card gives a line neither label nor count, stored with $beats '
        'beats', () {
      expect(lines(dance), [
        '— Part 1 —',
        'A1  partner swing (16 beats)',
        '» All home',
        'A2  circle left 3 places (8 beats)',
        '— Part 2 —',
        'A2  circle left 3 places (8 beats)',
        '┌ The end',
        '│ x o',
        '└',
      ]);
    });

    test('the set list prints a label again after a heading, stored with '
        '$beats beats', () {
      expect(lines(dance, compact: true), [
        '— Part 1 —',
        'A1',
        'partner swing',
        '» All home',
        'A2',
        'circle left 3 places',
        '— Part 2 —',
        'A2',
        'circle left 3 places',
        '┌ The end',
        '│ x o',
        '└',
      ]);
    });

    test('a step with no count of its own never joins a line, stored with '
        '$beats beats', () {
      expect(lines([swing, headingLine('Part 2', beats: beats), untimed]), [
        'A1  partner swing (16 beats)',
        '— Part 2 —',
        startsWith('A1  cast'),
      ]);
    });
  }

  test('a comment inside a phrase never prints its label again', () {
    expect(lines([circle, commentLine('All home'), circle], compact: true), [
      'A1',
      'circle left 3 places',
      '» All home',
      'circle left 3 places',
    ]);
  });

  test('role words follow the reader, but never in a picture', () {
    expect(
      lines([
        headingLine('role1s lead'),
        diagramLine('role1 x', caption: 'role2s up'),
      ], dialect: Dialect.larksRobins),
      ['— larks lead —', '┌ robins up', '│ role1 x', '└'],
    );
  });
}
