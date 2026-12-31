import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every place that shows a dance's figures renders a use of one of the
/// user's own figures live (#1023), so it builds its renderer with the user's
/// figures: `UserFiguresScope.rendererOf(context)`, or a `FigureRenderer(…)`
/// given `userFigures:`. A renderer built without them shows such a use's
/// stored line, which may predate an edit to the figure.
///
/// The sites below build one without them, each for a reason it never shows a
/// dance's figures. A new one fails this test until it is justified here, so a
/// new display of a dance cannot quietly show stale wording.
const Map<String, int> _allowed = {
  // The words of a line that the user typed, not a figure (ADR-015).
  'lib/src/editor/line_reading.dart': 1,
  'lib/src/screens/explain_line_screen.dart': 2,
  // Such a line, and the figures it means, which are never the user's own
  // (`canBeTaught`).
  'lib/src/screens/explained_lines_screen.dart': 1,
  'lib/src/widgets/line_reading_dialog.dart': 1,
  // A fallback for a caller that passes no renderer; every caller passes the
  // live one (`DanceExportActions`, `ProgramExportMenu`; for calling cards,
  // through `printCallingCards`).
  'lib/src/export/calling_card_pdf.dart': 1,
  'lib/src/export/dance_pdf.dart': 1,
  'lib/src/export/program_pdf.dart': 1,
  // Built-in moves' names and examples, the user's glossary text.
  'lib/src/glossary/figure_titles.dart': 1,
  'lib/src/screens/glossary/custom_figures_screen.dart': 1,
  'lib/src/screens/glossary/custom_figure_detail.dart': 1,
  // The app's figure's name and the user's option labels, on the screen
  // that maps one of the user's figures onto it.
  'lib/src/screens/glossary/user_figure_switch_screen.dart': 1,
  'lib/src/screens/compound_shorthand_editor_screen.dart': 1,
  // Built-in move names on the Repertoire page's figure frequency, in each
  // type's own taxonomy; the core leaves figures of the user's own out.
  'lib/src/screens/repertoire_screen.dart': 1,
  // Free text, formation labels and link labels, and which of two dialects'
  // wordings are the caller's own (#2996); the figures go to the live
  // renderer.
  'lib/src/screens/dance_detail_screen.dart': 3,
  'lib/src/screens/program_summary_screen.dart': 2,
  'lib/src/screens/program_editor_screen.dart': 2,
  // Formation labels in the combined matrix and its PDF (#2349).
  'lib/src/screens/combined_programs_screen.dart': 1,
  'lib/src/screens/perform_adjust_sheet.dart': 1,
  'lib/src/screens/import_review_screen.dart': 1,
  'lib/src/widgets/dance_list_tile.dart': 1,
  'lib/src/widgets/program_slot_list_editor.dart': 3,
  'lib/src/widgets/program_export_menu.dart': 1,
  // Free text, and a combination's or a shorthand's own figures, which are
  // built-in moves only; a dance's figures go to the live renderer.
  'lib/src/screens/sync_conflict_details.dart': 1,
  // The editor's own text round trip, move names, parameter editors, the words
  // of a heading, a comment or a diagram, and previews of a built-in move or its
  // wording; a row's summary is live.
  'lib/src/screens/dance_editor/dance_editor_controller.dart': 1,
  'lib/src/widgets/figure_list_editor.dart': 11,
  // Built-in moves' names in the picker: the dance's own form's, and those
  // borrowed from another form (ADR-010 §4.3), which need that form's
  // taxonomy to be named.
  'lib/src/widgets/move_autocomplete.dart': 2,
  // A built-in move's name in the active dialect (the Advanced row's resting
  // text, a By phrase chip); never a dance's figures.
  'lib/src/widgets/advanced_query_builder.dart': 1,
  'lib/src/widgets/by_phrase_panel.dart': 1,
  // The dancers a hey's ricochet switch names (#3199); never a figure's line.
  'lib/src/search/facet_labels.dart': 1,
  // A built-in move's name on a swap sheet Keep chip (#2346), as a search
  // criterion like the Advanced row's; never a dance's figure lines.
  'lib/src/screens/perform_swap_sheet.dart': 1,
  'lib/src/widgets/compound_argument_editor.dart': 1,
  'lib/src/widgets/user_figure_argument_editor.dart': 1,
  'lib/src/screens/settings/defaults_section.dart': 1,
  // Dialect templates (one renderer for the dialect's own form), walkthrough
  // snippet signatures and figure shorthands: built-in moves, not a dance.
  'lib/src/screens/dialect_editor_screen.dart': 1,
  'lib/src/screens/walkthrough_snippets_screen.dart': 1,
  'lib/src/screens/shorthand_mappings_screen.dart': 2,
  'lib/src/screens/import_shorthand_seed_screen.dart': 1,
};

/// [source] with every comment blanked out, positions kept.
String _withoutComments(String source) => source
    .replaceAllMapped(
      RegExp(r'/\*.*?\*/', dotAll: true),
      (m) => m[0]!.replaceAll(RegExp(r'[^\n]'), ' '),
    )
    .replaceAllMapped(RegExp(r'//[^\n]*'), (m) => ' ' * m[0]!.length);

/// How many `FigureRenderer(…)` constructions in [source] pass no
/// `userFigures:`, found by walking each one's parentheses to its close, so a
/// construction spread over several lines is read whole.
int bareConstructions(String source) {
  final text = _withoutComments(source);
  var count = 0;
  for (final match in RegExp(r'\bFigureRenderer\(').allMatches(text)) {
    var depth = 1;
    var i = match.end;
    while (depth > 0 && i < text.length) {
      final char = text[i];
      if (char == '(') depth++;
      if (char == ')') depth--;
      i++;
    }
    if (!text.substring(match.end, i).contains('userFigures:')) count++;
  }
  return count;
}

/// The name of the call whose argument list holds [index] in [text], or
/// null when [index] is not inside one.
String? _enclosingCall(String text, int index) {
  var depth = 0;
  for (var i = index - 1; i >= 0; i--) {
    final char = text[i];
    if (char == ')') depth++;
    if (char == '(') {
      if (depth == 0) {
        return RegExp(r'(\w+)\s*$').firstMatch(text.substring(0, i))?[1];
      }
      depth--;
    }
  }
  return null;
}

/// Each use of a renderer named `…proseRenderer` in [source] that is neither
/// a free-text call nor an argument to `formationDisplayLabel`: a screen keeps
/// one for prose beside the live renderer it gives a dance's figures, and
/// this is what finds the prose one handed to them instead.
List<String> proseRendererMisuses(String source) {
  final text = _withoutComments(source);
  final misuses = <String>[];
  for (final match in RegExp(r'\b_?proseRenderer\b').allMatches(text)) {
    final after = text.substring(match.end);
    final before = text.substring(0, match.start);
    if (RegExp(r'FigureRenderer\s+$').hasMatch(before)) continue;
    if (RegExp(
      r'^\s*\.\s*(renderFreeText|renderFreeTextWithCanonicalDiscouragedTerms|'
      r'renderDiscouragedTerms)\b',
    ).hasMatch(after)) {
      continue;
    }
    if (_enclosingCall(text, match.start) == 'formationDisplayLabel') continue;
    final line = '\n'.allMatches(before).length + 1;
    misuses.add('line $line');
  }
  return misuses;
}

void main() {
  test('the scanner reads a construction whole, and ignores comments', () {
    expect(bareConstructions('final r = FigureRenderer(contraTaxonomy);'), 1);
    expect(
      bareConstructions(
        'final r = FigureRenderer(\n  contraTaxonomy,\n  userFigures: c,\n);',
      ),
      0,
    );
    expect(
      bareConstructions('final r = FigureRenderer(f(x), userFigures: c);'),
      0,
    );
    expect(bareConstructions('// FigureRenderer(contraTaxonomy)'), 0);
  });

  test('the prose scanner allows free text and formation labels only', () {
    expect(
      proseRendererMisuses(
        'static final FigureRenderer _proseRenderer = FigureRenderer(t);\n'
        'a = _proseRenderer.renderFreeText(x, d);\n'
        'b = formationDisplayLabel(l10n, f, _proseRenderer, d);',
      ),
      isEmpty,
    );
    expect(proseRendererMisuses('Perform(renderer: _proseRenderer)'), [
      'line 1',
    ]);
    expect(proseRendererMisuses('_proseRenderer.renderSummary(f, d)'), [
      'line 1',
    ]);
  });

  test('a screen\'s prose renderer never shows a dance\'s figures (#1023)', () {
    final found = <String, List<String>>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final misuses = proseRendererMisuses(entity.readAsStringSync());
      if (misuses.isNotEmpty) found[entity.path] = misuses;
    }
    expect(
      found,
      isEmpty,
      reason:
          'A renderer named …proseRenderer is built without userFigures; '
          "give a dance's figures UserFiguresScope.rendererOf(context).",
    );
  });

  test('every renderer built without the user\'s figures is one that never '
      'shows a dance\'s figures (#1023)', () {
    final found = <String, int>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.startsWith('lib/l10n/')) continue;
      final count = bareConstructions(entity.readAsStringSync());
      if (count > 0) found[path] = count;
    }
    expect(
      found,
      _allowed,
      reason:
          'A FigureRenderer built without userFigures shows a use of the '
          "user's own figure as its stored line. Use "
          'UserFiguresScope.rendererOf(context) where a dance\'s figures are '
          'shown; otherwise add the site to _allowed with why it never shows '
          "a dance's figures.",
    );
  });
}
