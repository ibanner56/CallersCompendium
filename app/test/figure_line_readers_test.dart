import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/source_scan.dart';

/// A dance's figure list holds lines that aren't steps: headings, comments and
/// diagrams (ADR-014 §3.1). Whatever counts, times, searches or compares a
/// dance has to leave them out, through `figure.isStep` or a list already
/// filtered (`DecodedFigures.steps`), and whatever stores, copies or shows one
/// has to keep them. Code that forgets still compiles, and is right for every
/// dance without such a line.
///
/// So every read of a dance's whole list in the app, the core library and the
/// choreography check is listed below with what it does about those lines. A
/// new one fails this test until it says. Reading `DecodedFigures.steps`
/// alone needs no entry: it cannot forget.
///
/// Not seen here: a list handed on as a parameter, which its giver answers
/// for; the raw JSON of a stored list, which is read to copy, clean or show it;
/// the dance editor's rows, which count through `FigureDraft.countedBeats`; and
/// one read of a file swapped for another, since they are only counted.
const Map<String, ({int reads, String because})> _known = {
  // Text the app stores, sends or shows whole.
  'app/lib/src/data/display_defaults.dart': (
    reads: 3,
    because: 'the figures a new dance or group starts with, from Settings',
  ),
  'app/lib/src/diagnostics/sensitive_terms.dart': (
    reads: 1,
    because: 'words to take out of a crash log: every line, and a drawing',
  ),
  'app/lib/src/export/share_sanitization.dart': (
    reads: 1,
    because: "finds uses of the user's own figures, in every line",
  ),
  'app/lib/src/screens/dance_editor/dance_editor_controller.dart': (
    reads: 3,
    because:
        'opens every line as a row, builds them all, and checks timing by '
        'deriveSections',
  ),
  'packages/compendium_core/lib/src/serialization/archive_codec.dart': (
    reads: 1,
    because: "finds uses of the user's own figures, in every line",
  ),
  'packages/compendium_core/lib/src/serialization/archive_entity_codec.dart': (
    reads: 1,
    because: 'writes every line to a file or to Device Sync',
  ),
  'packages/compendium_core/lib/src/serialization/figure_codec.dart': (
    reads: 1,
    because: 'decodes the stored list, every line',
  ),
  'packages/compendium_core/lib/src/storage/repositories/repositories.dart': (
    reads: 6,
    because: 'one-time repairs, which rewrite named moves and keep the rest',
  ),
  'packages/compendium_core/lib/src/storage/repositories/dance_repository.dart':
      (
        reads: 24,
        because:
            'saves and repairs every line; the search index '
            '(_insertDerivedRows) and Re-check, which makes headings too, ask '
            'isStep',
      ),
  'packages/compendium_core/lib/src/taxonomy/borrowed_twin_upgrade.dart': (
    reads: 1,
    because: 'rewrites borrowed figures and keeps every other line',
  ),

  // Displays: every line is shown, in its place.
  'app/lib/src/export/calling_card_pdf.dart': (
    reads: 1,
    because: 'shows every line',
  ),
  'app/lib/src/export/program_figure_widgets.dart': (
    reads: 2,
    because: 'shows every line, and prints phrase labels by phraseHeadings',
  ),
  'app/lib/src/export/program_pdf.dart': (
    reads: 1,
    because: 'whether there is any line to show',
  ),
  'app/lib/src/screens/dance_detail_screen.dart': (
    reads: 2,
    because: "shows every line, and whether a term's wording changes one",
  ),
  'app/lib/src/screens/perform_card.dart': (
    reads: 3,
    because: 'shows every line, and whether there is any',
  ),
  'app/lib/src/screens/program_summary_screen.dart': (
    reads: 1,
    because: 'whether there is any line to call from',
  ),
  'app/lib/src/screens/sync_conflict_details.dart': (
    reads: 1,
    because: 'shows how two copies differ, every line',
  ),
  'app/lib/src/widgets/choreography_check_chip.dart': (
    reads: 1,
    because:
        'names the figure the check stopped at, found by its place in the '
        'list and numbered among the steps',
  ),
  'app/lib/src/widgets/figure_table.dart': (
    reads: 1,
    because: 'shows every line',
  ),
  'packages/compendium_core/lib/src/export/dance_card_content.dart': (
    reads: 2,
    because: 'shows every line, and whether there is any',
  ),
  'packages/compendium_core/lib/src/export/dance_text.dart': (
    reads: 1,
    because: 'writes every line as text',
  ),

  // Steps alone.
  'app/lib/src/data/online_search.dart': (
    reads: 2,
    because: 'figuresCanonicallyIdentical compares steps',
  ),
  'app/lib/src/data/program_import_online_resolver.dart': (
    reads: 2,
    because: 'figuresCanonicallyIdentical compares steps',
  ),
  'app/lib/src/screens/import_lessons.dart': (
    reads: 1,
    because: 'unreadLineOf asks isStep',
  ),
  'app/lib/src/screens/import_review_screen.dart': (
    reads: 2,
    because: 'diffFigures compares steps',
  ),
  'packages/compendium_core/lib/src/analysis/program_matrix.dart': (
    reads: 2,
    because: '_routeFigures routes steps',
  ),
  'packages/compendium_core/lib/src/imports/dance_choreography_reimport.dart': (
    reads: 1,
    because: 'takes every line, of a list that has steps',
  ),
  'packages/compendium_core/lib/src/imports/figure_diff.dart': (
    reads: 1,
    because: 'diffFigures and figuresCanonicallyIdentical compare steps',
  ),
  'packages/compendium_core/lib/src/imports/structured_draft.dart': (
    reads: 3,
    because:
        'counts steps, drops a line that holds nothing, and hands every line '
        'to the re-parse, which keeps those that are not steps',
  ),
  'packages/compendium_core/lib/src/search/swap_keep.dart': (
    reads: 2,
    because: '_figures asks isStep',
  ),
  'packages/compendium_rubric/lib/src/io/callersbox_source.dart': (
    reads: 4,
    because: 'decodes every line; dancedFigures dances steps',
  ),
  'packages/compendium_rubric/lib/src/io/verification.dart': (
    reads: 3,
    because: 'asks isStep for the last figure and for the line of a figure',
  ),

  // The model.
  'packages/compendium_core/lib/src/model/dance.dart': (
    reads: 6,
    because: 'holds every line; deriveSections gives one no time',
  ),
  'packages/compendium_core/lib/src/model/figure_source.dart': (
    reads: 2,
    because: 'holds and compares every line, and gives steps',
  ),
  'packages/compendium_core/lib/src/model/part_headings.dart': (
    reads: 1,
    because: 'rewords headings to show, and gives every line back in its place',
  ),
  'packages/compendium_core/lib/src/model/phrase_structure.dart': (
    reads: 1,
    because: 'deriveSections places every line and gives one no time',
  ),
};

/// The ways [source] gets hold of a dance's whole list: how many of each, by
/// name.
Map<String, int> wholeListReads(String source) {
  final code = codeOnly(source);
  final reads = <String, int>{};
  void add(String name) => reads.update(name, (n) => n + 1, ifAbsent: () => 1);

  // A pattern or a constructor naming `figures`; one naming `steps` alone is
  // the filtered list.
  for (final match in RegExp(r'\bDecodedFigures\(').allMatches(code)) {
    var depth = 1;
    var i = match.end;
    while (depth > 0 && i < code.length) {
      if (code[i] == '(') depth++;
      if (code[i] == ')') depth--;
      i++;
    }
    if (RegExp(r'\bfigures\b').hasMatch(code.substring(match.end, i))) {
      add('DecodedFigures');
    }
  }
  // The type named without a pattern: a test, a cast or a typed variable, any
  // of which reads `.figures` later. A class naming itself is the model.
  for (final match in RegExp(
    r'(\bclass\s+|\bis!?\s+|\bas\s+)?(?:\bcore\.)?\bDecodedFigures\b(?!\()',
  ).allMatches(code)) {
    if (match.group(1)?.startsWith('class') ?? false) continue;
    add('DecodedFigures as a type');
  }
  // The dance editor's built list, unless filtered on the spot.
  for (final _ in RegExp(
    r'\bbuiltFigures\b(?!\s*\.\s*steps\b)',
  ).allMatches(code)) {
    add('builtFigures');
  }
  for (final name in [
    'sectionedFigures',
    'deriveSections',
    'decodeFigures',
    'decodedFigures',
  ]) {
    for (final _ in RegExp('\\b$name\\b').allMatches(code)) {
      add(name);
    }
  }
  return reads;
}

/// Every `.dart` file of the three libraries that reads a whole list, by its
/// path from the repository root, with how many reads it has.
Map<String, int> _readers() {
  final readers = <String, int>{};
  for (final lib in [
    'app/lib',
    'packages/compendium_core/lib',
    'packages/compendium_rubric/lib',
  ]) {
    for (final file in Directory('../$lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final reads = wholeListReads(
        file.readAsStringSync(),
      ).values.fold(0, (a, b) => a + b);
      if (reads == 0) continue;
      readers[file.path.replaceAll(r'\', '/').substring('../'.length)] = reads;
    }
  }
  return readers;
}

void main() {
  test('the scan sees each way of reading a whole list, and not the steps', () {
    expect(
      wholeListReads('''
        final a = switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          UnreadableFigures() => const [],
        };
        if (source case DecodedFigures(
          figures: final list,
        )) {}
        for (final row in dance.sectionedFigures) {}
        deriveSections(a, structure);
        decodeFigures(json);
        decodedFigures(dance);
        if (source is DecodedFigures && source.figures.isEmpty) {}
        (dance.figuresSource as core.DecodedFigures).figures;
        if (source case final DecodedFigures d) d.figures;
        controller.builtFigures.length;
      '''),
      {
        'DecodedFigures': 2,
        'DecodedFigures as a type': 3,
        'builtFigures': 1,
        'sectionedFigures': 1,
        'deriveSections': 1,
        'decodeFigures': 1,
        'decodedFigures': 1,
      },
    );
    expect(
      wholeListReads('''
        // DecodedFigures(:final figures) in a comment
        final a = switch (dance.figuresSource) {
          DecodedFigures(:final steps) => steps,
          UnreadableFigures() => const [],
        };
        final class DecodedFigures extends FigureSource {}
        controller.builtFigures.steps;
        final b = 'dance.sectionedFigures';
      '''),
      isEmpty,
    );
  });

  test('every reader of a dance\'s whole figure list says what it does about '
      'its headings, comments and diagrams', () {
    final readers = _readers();
    // The scan found the libraries at all.
    expect(readers, isNotEmpty);
    final problems = [
      for (final path in {...readers.keys, ..._known.keys}.toList()..sort())
        if ((readers[path] ?? 0, _known[path]?.reads ?? 0) case (
          final found,
          final listed,
        ) when found != listed)
          '$path: $found reads, $listed listed',
    ];
    expect(_known.values.where((e) => e.because.isEmpty), isEmpty);
    expect(
      problems,
      isEmpty,
      reason:
          'A line in the list that isn\'t a step (`isStep`) must not count, '
          'take time, be searched as a figure or make two versions differ. '
          'Read `DecodedFigures.steps` where only steps matter; otherwise say '
          'in `_known` what this reader does with the others.\n'
          '${problems.join('\n')}',
    );
  });
}
