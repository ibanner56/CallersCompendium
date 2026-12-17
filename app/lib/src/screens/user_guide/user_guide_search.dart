import 'dart:convert' show LineSplitter;

import 'package:compendium_core/compendium_core.dart' show foldForSearch;
import 'package:markdown/markdown.dart' as md;

import 'user_guide_docs.dart';

/// The in-memory search behind the guide's **Find** (#3086): the sections and
/// headings of a bundled guide, read from its Markdown and searched with case
/// and accents ignored.
///
/// Nothing here is stored or fetched. A guide is parsed the way
/// `flutter_markdown_plus` parses it for display (the same `markdown` package,
/// the same GitHub-flavoured extension set), so a heading's text and anchor
/// slug are the ones the doc view tags it with, and choosing a result scrolls
/// to the heading the reader sees.

/// One heading of a guide and the text under it, up to the next heading of any
/// level. Text before a guide's first heading belongs to no section and is not
/// searched; every bundled guide opens with its title heading.
class GuideSection {
  const GuideSection({
    required this.heading,
    required this.slug,
    required this.level,
    required this.text,
  });

  /// The heading's text as the guide shows it.
  final String heading;

  /// The anchor slug the doc view gives this heading, including the `-1`,
  /// `-2`, … suffix of a repeated heading.
  final String slug;

  /// 1 for `#`, 2 for `##`, …
  final int level;

  /// The section's plain text: the heading, then each block under it, one
  /// block per line, with Markdown syntax removed.
  final String text;
}

/// A guide split into [sections], in document order.
class GuideOutline {
  const GuideOutline(this.sections);

  final List<GuideSection> sections;

  /// Reads the sections of a guide's Markdown [data].
  factory GuideOutline.parse(String data) {
    final document = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    );
    final nodes = document.parseLines(const LineSplitter().convert(data));
    final sections = <GuideSection>[];
    final slugUses = <String, int>{};
    String? heading;
    String? slug;
    var level = 0;
    final body = StringBuffer();

    void close() {
      if (heading != null) {
        sections.add(
          GuideSection(
            heading: heading!,
            slug: slug!,
            level: level,
            text: '$heading\n$body',
          ),
        );
      }
      body.clear();
    }

    void visit(md.Node node) {
      if (node is md.Element) {
        final headingLevel = _headingLevel(node.tag);
        if (headingLevel != null) {
          close();
          heading = node.textContent;
          // The doc view's heading builder numbers repeats per slug in render
          // order; this walk visits headings in the same order.
          final base = UserGuideDocs.slugify(heading!);
          final uses = slugUses.update(base, (n) => n + 1, ifAbsent: () => 0);
          slug = uses == 0 ? base : '$base-$uses';
          level = headingLevel;
          return;
        }
        // A container (a list, a quote, a table) may hold a heading of its
        // own, so walk into it rather than taking its text whole.
        if (_containers.contains(node.tag)) {
          for (final child in node.children ?? const <md.Node>[]) {
            visit(child);
          }
          return;
        }
        body.writeln(node.textContent);
        return;
      }
      // A top-level text node is raw block HTML (a comment, a generated-file
      // marker), which the guide does not show as prose.
      if (node is md.Text && node.text.trimLeft().startsWith('<')) return;
      body.writeln(node.textContent);
    }

    for (final node in nodes) {
      visit(node);
    }
    close();
    return GuideOutline(sections);
  }

  static int? _headingLevel(String tag) => switch (tag) {
    'h1' => 1,
    'h2' => 2,
    'h3' => 3,
    'h4' => 4,
    'h5' => 5,
    'h6' => 6,
    _ => null,
  };

  static const Set<String> _containers = {
    'ul',
    'ol',
    'li',
    'blockquote',
    'table',
    'thead',
    'tbody',
    'tr',
  };
}

/// A span of the original text, as `[start, end)` UTF-16 offsets.
typedef GuideTextRange = ({int start, int end});

/// [text] folded for matching (lower case, accents removed, every run of
/// whitespace one space), with a map from each folded code unit back to the
/// span of [text] it came from, so a match found in the folded text can be
/// marked in the original.
class FoldedText {
  FoldedText._(this.text, this.folded, this._starts, this._ends);

  factory FoldedText(String text) {
    final folded = StringBuffer();
    final starts = <int>[];
    final ends = <int>[];
    var index = 0;
    var pendingSpace = false;
    var pendingSpaceAt = 0;
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final end = index + char.length;
      if (_isSpace(rune)) {
        if (!pendingSpace) pendingSpaceAt = index;
        pendingSpace = true;
      } else {
        final fold = foldForSearch(char);
        if (fold.isEmpty) {
          // A combining mark: it belongs to the character before it, so a
          // marked match covers the whole accented letter.
          if (ends.isNotEmpty && !pendingSpace) ends[ends.length - 1] = end;
        } else {
          if (pendingSpace && folded.isNotEmpty) {
            folded.write(' ');
            starts.add(pendingSpaceAt);
            ends.add(index);
          }
          pendingSpace = false;
          for (var i = 0; i < fold.length; i++) {
            starts.add(index);
            ends.add(end);
          }
          folded.write(fold);
        }
      }
      index = end;
    }
    return FoldedText._(text, folded.toString(), starts, ends);
  }

  /// The original text.
  final String text;

  /// The folded text matching runs against.
  final String folded;

  final List<int> _starts;
  final List<int> _ends;

  /// Every non-overlapping place [query] (already folded with [foldQuery])
  /// occurs, as spans of the original [text].
  List<GuideTextRange> matches(String query) {
    if (query.isEmpty) return const [];
    final found = <GuideTextRange>[];
    var from = 0;
    while (true) {
      final at = folded.indexOf(query, from);
      if (at < 0) break;
      final last = at + query.length - 1;
      found.add((start: _starts[at], end: _ends[last]));
      from = at + query.length;
    }
    return found;
  }

  static bool _isSpace(int rune) =>
      rune == 0x20 ||
      rune == 0x09 ||
      rune == 0x0A ||
      rune == 0x0D ||
      rune == 0xA0 ||
      rune == 0x202F;
}

/// Folds what the reader typed the way [FoldedText] folds the guide: case and
/// accents ignored, surrounding space dropped and inner runs of space made
/// one. Empty when there is nothing to search for.
String foldQuery(String query) => FoldedText(query.trim()).folded;

/// A section of the open guide that contains the query.
class GuideSectionHit {
  const GuideSectionHit({
    required this.section,
    required this.count,
    required this.snippet,
    required this.mark,
  });

  final GuideSection section;

  /// How many times the query occurs in the section, heading included.
  final int count;

  /// A short excerpt around the first occurrence, with an ellipsis where it
  /// was cut, on one line.
  final String snippet;

  /// The first occurrence within [snippet].
  final GuideTextRange mark;
}

/// Every section of [outline] that contains [query], in document order. Case
/// and accents are ignored.
List<GuideSectionHit> findInGuide(GuideOutline outline, String query) {
  final q = foldQuery(query);
  if (q.isEmpty) return const [];
  final hits = <GuideSectionHit>[];
  for (final section in outline.sections) {
    final folded = FoldedText(section.text);
    final found = folded.matches(q);
    if (found.isEmpty) continue;
    final (snippet, mark) = _snippet(section.text, found.first);
    hits.add(
      GuideSectionHit(
        section: section,
        count: found.length,
        snippet: snippet,
        mark: mark,
      ),
    );
  }
  return hits;
}

/// How much text a snippet keeps before the match. Short, so the match comes
/// early in the line.
const int _snippetLead = 16;

/// How much text a snippet keeps after the match.
const int _snippetTail = 64;

(String, GuideTextRange) _snippet(String text, GuideTextRange match) {
  var start = match.start - _snippetLead;
  var lead = '';
  if (start <= 0) {
    start = 0;
  } else {
    // Start on a word, not mid-word.
    final space = text.indexOf(RegExp(r'\s'), start);
    if (space >= 0 && space < match.start) start = space + 1;
    lead = '…';
  }
  var end = match.end + _snippetTail;
  var tail = '';
  if (end >= text.length) {
    end = text.length;
  } else {
    final space = text.lastIndexOf(RegExp(r'\s'), end);
    if (space > match.end) end = space;
    tail = '…';
  }
  // One line: every run of space and line breaks between blocks becomes one
  // space, keeping the match's place.
  final flat = StringBuffer(lead);
  var markStart = 0;
  var markEnd = 0;
  var inSpace = false;
  for (var i = start; i < end; i++) {
    if (i == match.start) markStart = flat.length;
    if (i == match.end) markEnd = flat.length;
    final unit = text.codeUnitAt(i);
    final space = unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D;
    if (space) {
      if (!inSpace) flat.write(' ');
      inSpace = true;
    } else {
      flat.writeCharCode(unit);
      inSpace = false;
    }
  }
  if (match.end >= end) markEnd = flat.length;
  // No stray space where the snippet reaches the end of its section.
  var shown = flat.toString().trimRight();
  if (markEnd > shown.length) markEnd = shown.length;
  shown += tail;
  return (shown, (start: markStart, end: markEnd));
}

/// A heading of a bundled guide that contains the query.
class GuideHeadingHit {
  const GuideHeadingHit({
    required this.docId,
    required this.guideTitle,
    required this.section,
    required this.mark,
  });

  final String docId;

  /// The guide's name, shown under the heading.
  final String guideTitle;

  final GuideSection section;

  /// The first occurrence within the heading.
  final GuideTextRange mark;
}

/// A bundled guide's [outline] and the name it is shown under.
typedef GuideIndexEntry = ({String docId, String title, GuideOutline outline});

/// The headings of every guide in [index] that contain [query]: the guide the
/// reader has open ([currentDocId]) first, then the others by name, each in
/// document order. Only headings are searched, never the guides' text; a
/// guide's own title is a heading like any other.
List<GuideHeadingHit> findHeadings(
  List<GuideIndexEntry> index,
  String query, {
  required String currentDocId,
}) {
  final q = foldQuery(query);
  if (q.isEmpty) return const [];
  final ordered = [...index]
    ..sort((a, b) {
      if (a.docId == currentDocId) return b.docId == currentDocId ? 0 : -1;
      if (b.docId == currentDocId) return 1;
      return foldForSearch(a.title).compareTo(foldForSearch(b.title));
    });
  final hits = <GuideHeadingHit>[];
  for (final entry in ordered) {
    for (final section in entry.outline.sections) {
      final found = FoldedText(section.heading).matches(q);
      if (found.isEmpty) continue;
      hits.add(
        GuideHeadingHit(
          docId: entry.docId,
          guideTitle: entry.title,
          section: section,
          mark: found.first,
        ),
      );
    }
  }
  return hits;
}
