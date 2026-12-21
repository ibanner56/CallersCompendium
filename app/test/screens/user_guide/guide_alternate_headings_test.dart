import 'dart:io';

import 'package:compendium_app/src/screens/user_guide/user_guide_docs.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_search.dart';
import 'package:flutter_test/flutter_test.dart';

/// All guides searches headings only (#3086, #3091), so a reader who types
/// "alternate" finds a place only if a heading says it. The glossary's entry
/// was just "Alt", and the programs guide's alternates text sat under no
/// heading of its own. Reads the real guides in `docs/user`.
final _guideDir = Directory('../docs/user');

List<GuideIndexEntry> _index() => [
  for (final name in const ['glossary.md', 'programs.md'])
    (
      docId: name,
      title: name,
      outline: GuideOutline.parse(
        File('${_guideDir.path}/$name').readAsStringSync(),
      ),
    ),
];

void main() {
  test('a heading search for "alternate" finds the glossary and programs', () {
    final hits = findHeadings(
      _index(),
      'alternate',
      currentDocId: 'programs.md',
    );
    expect(
      {for (final h in hits) h.docId},
      {'glossary.md', 'programs.md'},
      reason: hits.map((h) => '${h.docId}: ${h.section.heading}').join('; '),
    );
  });

  test('a heading search for "alternates" finds the programs guide', () {
    final hits = findHeadings(
      _index(),
      'alternates',
      currentDocId: 'glossary.md',
    );
    expect(
      {for (final h in hits) h.docId},
      {'programs.md'},
      reason: hits.map((h) => '${h.docId}: ${h.section.heading}').join('; '),
    );
  });

  test('every link into the glossary lands on a heading that exists', () {
    final slugs = {
      for (final s in GuideOutline.parse(
        File('${_guideDir.path}/glossary.md').readAsStringSync(),
      ).sections)
        s.slug,
    };
    final link = RegExp(r'\]\((?:\./)?(?:glossary\.md)?#([^)\s]+)\)');
    final dangling = <String>[];
    for (final file in _guideDir.listSync().whereType<File>()) {
      if (!file.path.endsWith('.md')) continue;
      final name = file.uri.pathSegments.last;
      final text = file.readAsStringSync();
      // A bare `#x` link points into its own guide, so only the glossary's own
      // count as glossary links there.
      final pattern = name == 'glossary.md'
          ? link
          : RegExp(r'\]\((?:\./)?glossary\.md#([^)\s]+)\)');
      for (final m in pattern.allMatches(text)) {
        if (!slugs.contains(m.group(1))) dangling.add('$name: #${m.group(1)}');
      }
    }
    expect(dangling, isEmpty);
    // Positive control: the alt entry's anchor is among those checked.
    expect(slugs, contains(UserGuideDocs.slugify('Alt (alternate)')));
  });
}
