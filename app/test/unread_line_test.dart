import 'package:compendium_app/src/editor/line_reading.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a long line is cut short where no space is left at its end', () {
    final short = 'x' * 60;
    expect(shortenedLine(short), short);
    expect(shortenedLine('$short y'), '$short…');
    expect(shortenedLine('${'x' * 57}   y'), '${'x' * 57}…');
  });

  test('a lesson holds no text, nor a side of figures danced at once', () {
    final swing = Figure(
      move: 'swing',
      params: const {'who': 'partners', 'beats': 8},
    );
    final text = testFigure(
      move: customMove,
      params: const {'text': 'zork', 'beats': 8},
    );
    bool holds(Figure figure) => isForLesson(figure, contraTaxonomy);
    expect(holds(swing), isTrue);
    expect(holds(text), isFalse);
    expect(holds(Figure.meanwhile(figures: [swing, swing], beats: 8)), isTrue);
    expect(holds(Figure.meanwhile(figures: [swing, text], beats: 8)), isFalse);
  });
}
