import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Expects the one text [finder] finds to be laid out whole: no line runs past
/// its box and none is dropped to a line limit.
void expectWhole(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  );
  final words = paragraph.text.toPlainText();
  expect(paragraph.didExceedMaxLines, isFalse, reason: words);
  final whole = TextPainter(
    text: paragraph.text,
    textDirection: paragraph.textDirection,
    textScaler: paragraph.textScaler,
  )..layout(maxWidth: paragraph.constraints.maxWidth);
  expect(
    paragraph.size.height,
    greaterThanOrEqualTo(whole.height - 0.5),
    reason: '"$words" is shown on fewer lines than it needs',
  );
  whole.dispose();
}
