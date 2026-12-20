import 'package:compendium_app/src/export/pdf_page_furniture.dart';
import 'package:flutter_test/flutter_test.dart';

/// [pdfHeaderTitle]: the title a page header's "(continued)" line repeats,
/// short enough that the header stays a few lines tall.
void main() {
  const max = pdfHeaderTitleMaxLength;

  test('a title within the limit is repeated whole', () {
    final title = 'a' * max;
    expect(pdfHeaderTitle(title), title);
    expect(pdfHeaderTitle('3. Petronella'), '3. Petronella');
  });

  test('a longer title is cut at its last space and ends with …', () {
    final title = '${'a' * 40} ${'b' * 30}';
    expect(pdfHeaderTitle(title), '${'a' * 40}…');
  });

  test('a space just past the limit keeps the whole last word', () {
    final title = '${'a' * 40} ${'b' * (max - 41)} tail';
    expect(pdfHeaderTitle(title), '${'a' * 40} ${'b' * (max - 41)}…');
  });

  test('a title with no space in its second half is cut at the limit', () {
    expect(pdfHeaderTitle('W' * (max + 1)), '${'W' * max}…');
    expect(pdfHeaderTitle('1. ${'W' * max}'), '1. ${'W' * (max - 3)}…');
  });

  test('a cut never splits a surrogate pair', () {
    // U+1F600 is two UTF-16 units; one starting at the last unit is dropped
    // whole.
    final title = '${'a' * (max - 1)}\u{1F600}more';
    expect(pdfHeaderTitle(title), '${'a' * (max - 1)}…');
  });

  test('line breaks and runs of whitespace fold to one space', () {
    expect(pdfHeaderTitle('Petronella\n\n  reel\r\nB'), 'Petronella reel B');
    // Folded first, so forty line breaks give a one-line title, not forty.
    final folded = pdfHeaderTitle('a\n' * 40);
    expect(folded, isNot(contains('\n')));
    expect(folded.length, lessThanOrEqualTo(max + 1));
  });
}
