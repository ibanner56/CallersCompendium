import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/emphasis_text.dart';

/// A copy of part of a line with drawn emphasis writes the marks back around
/// what was selected (#3120 P9).
void main() {
  String copy(String raw, int start, int end) =>
      emphasisMarkup(parseInlineEmphasis(raw), start, end);

  String whole(String raw) {
    final spans = parseInlineEmphasis(raw);
    return emphasisMarkup(spans, 0, emphasisPlainText(spans).length);
  }

  test('a whole line comes back as written', () {
    for (final raw in [
      'swing *hard*',
      '_slowly_ forward',
      'a *b* c _d_ e',
      '*_both_*',
      'do_si_do and star * 2',
      'plain words',
    ]) {
      expect(whole(raw), raw, reason: raw);
    }
  });

  test('part of a line keeps the marks of what it covers', () {
    // Drawn: "swing hard".
    expect(copy('swing *hard*', 0, 5), 'swing');
    expect(copy('swing *hard*', 6, 10), '*hard*');
    expect(copy('swing *hard*', 7, 9), '*ar*');
    expect(copy('swing *hard*', 3, 8), 'ng *ha*');
  });

  test('offsets in either order, and past the end, are clamped', () {
    expect(copy('swing *hard*', 10, 6), '*hard*');
    expect(copy('swing *hard*', 0, 99), 'swing *hard*');
    expect(copy('swing *hard*', 4, 4), '');
  });

  test('nested and adjacent runs close innermost first', () {
    // Drawn: "ab" — "a" bold, "b" bold and underlined.
    final spans = [
      const EmphasisSpan(text: 'a', bold: true),
      const EmphasisSpan(text: 'b', bold: true, underline: true),
    ];
    expect(emphasisMarkup(spans, 0, 2), '*a_b_*');
    expect(emphasisPlainText(spans), 'ab');
  });

  test('each run is dialect-substituted on its own', () {
    final spans = substitutedEmphasisSpans(
      '*role1s* swing',
      (text) => text.replaceAll('role1s', 'larks'),
    );
    expect(emphasisPlainText(spans), 'larks swing');
    expect(spans.first.bold, isTrue);
  });
}
