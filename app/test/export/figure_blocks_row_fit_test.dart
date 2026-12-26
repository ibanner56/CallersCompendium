import 'package:compendium_app/src/export/program_figure_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

/// A move is laid out as a row (its text, then its count to the right) unless
/// the row does not fit on a page; then as its text, which can run on to the
/// next page, with its count under it (`pdf_long_text_test.dart`).
void main() {
  test('only a move whose row does not fit loses its count column', () {
    const row = (
      titles: <PartHeading>[],
      heading: null,
      phrase: null,
      line: null,
      text: 'circle left',
      drawing: <String>[],
      count: '8',
      note: null,
    );
    bool hasRow(List<pw.Widget> block) =>
        block.any((w) => w is pw.Padding && w.child is pw.Row);
    expect(hasRow(figureBlocks([row]).single), isTrue, reason: 'no fitter');
    expect(
      hasRow(figureBlocks([row], rowFits: (_) => true).single),
      isTrue,
      reason: 'fits',
    );
    final tall = figureBlocks([row], rowFits: (_) => false).single;
    expect(hasRow(tall), isFalse, reason: 'too tall');
    final texts = [
      for (final w in tall)
        if (w is pw.Padding && w.child is pw.Text) w.child! as pw.Text,
    ];
    expect(texts.single.overflow, pw.TextOverflow.span);
  });
}
