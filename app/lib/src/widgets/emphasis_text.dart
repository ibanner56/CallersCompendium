import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/capitalize_figures_scope.dart';

/// Inline emphasis (asterisks for bold, underscores for underline) in user-authored figure text, as
/// read-only rows draw it: Perform and the dance page's figure table
/// (`parseInlineEmphasis` in `compendium_core` has the syntax).
///
/// The marks are a visual cue. The page draws them as bold and underline,
/// a screen reader hears the words alone, and a selection copy and every
/// export keep the marks as written (#3120 P9).

/// [raw] parsed into emphasis runs, each run's words passed through
/// [substitute] (the dialect) on its own. Substituting after the marks are
/// gone keeps a role term next to a mark from being missed (#619).
List<EmphasisSpan> substitutedEmphasisSpans(
  String raw,
  String Function(String text) substitute,
) => [
  for (final span in parseInlineEmphasis(raw))
    EmphasisSpan(
      text: substitute(span.text),
      bold: span.bold,
      underline: span.underline,
    ),
];

/// [spans] with the first letter capitalized when [capitalize] is set (the
/// "Capitalize figures" setting).
List<EmphasisSpan> capitalizedEmphasisLead(
  List<EmphasisSpan> spans,
  bool capitalize,
) {
  if (!capitalize || spans.isEmpty) return spans;
  final lead = spans.first;
  return [
    EmphasisSpan(
      text: capitalizeFirstLetter(lead.text, capitalize: true),
      bold: lead.bold,
      underline: lead.underline,
    ),
    ...spans.skip(1),
  ];
}

/// A [TextSpan] tree drawing [spans] bold and/or underlined. Base styling
/// comes from the enclosing `Text.rich(style: ...)`.
TextSpan emphasisTextSpan(List<EmphasisSpan> spans) => TextSpan(
  children: [
    for (final span in spans)
      TextSpan(
        text: span.text,
        style: TextStyle(
          fontWeight: span.bold ? FontWeight.bold : null,
          decoration: span.underline ? TextDecoration.underline : null,
        ),
      ),
  ],
);

/// The words of [spans], marks dropped: what a screen reader hears.
String emphasisPlainText(List<EmphasisSpan> spans) =>
    spans.map((s) => s.text).join();

/// The characters [start] to [end] of the text [spans] draw, written back
/// with their marks: what a copy of that stretch carries. A whole line comes
/// back as it was written, except that a backslash escape (`\*`) comes back as
/// the character it stood for; part of a bold word comes back bold.
///
/// Offsets count the drawn text ([emphasisPlainText]); they are clamped to it
/// and may be given in either order.
String emphasisMarkup(List<EmphasisSpan> spans, int start, int end) {
  final from = start < end ? start : end;
  final to = start < end ? end : start;
  final out = StringBuffer();
  final open = <String>[];
  var position = 0;
  for (final span in spans) {
    final spanStart = position;
    final spanEnd = position + span.text.length;
    position = spanEnd;
    final a = from > spanStart ? from : spanStart;
    final b = to < spanEnd ? to : spanEnd;
    if (a >= b) continue;
    final wanted = [if (span.bold) '*', if (span.underline) '_'];
    // Close back to a run of marks this span still wants, innermost first, so
    // the marks nest as they were written.
    while (open.any((mark) => !wanted.contains(mark))) {
      out.write(open.removeLast());
    }
    for (final mark in wanted) {
      if (!open.contains(mark)) {
        out.write(mark);
        open.add(mark);
      }
    }
    out.write(span.text.substring(a - spanStart, b - spanStart));
  }
  while (open.isNotEmpty) {
    out.write(open.removeLast());
  }
  return out.toString();
}
