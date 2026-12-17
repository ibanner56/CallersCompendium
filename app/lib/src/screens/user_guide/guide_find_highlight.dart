// SPIKE (B03): word-by-word match highlighting in the rendered user guide.
// Throwaway code on branch claude/b03-spike-find-highlight; not for merge.
//
// The pieces:
//  * [FoldedText] / [foldForFind]: case- and accent-insensitive folding with a
//    map from every folded code unit back to the original range it came from.
//  * [highlightMatches]: an AST transform over the `markdown` package's nodes
//    that wraps every match in an `<mark>` element (and splits a match that
//    spans inline boundaries such as `**bold**` into one `<mark>` per piece).
//  * [GuideMarkBuilder]: renders `<mark>` as a highlighted [TextSpan] that
//    merges into the paragraph's own rich text, re-creating the link tap when
//    the mark sits inside a link.
//  * [HighlightingMarkdownBody]: a [MarkdownBuilderDelegate] that parses the
//    guide itself so the transform can run between parse and build. The stock
//    `Markdown` widget has no hook between the two.
//
// ignore_for_file: depend_on_referenced_packages, deprecated_member_use
import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderEditable;
// The markdown package's stylesheet is built from the SDK Material theme,
// which the view's MaterialUiCompatibilityBridge provides for this subtree.
import 'package:flutter/material.dart' as sdk show Theme;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// Folding
// ---------------------------------------------------------------------------

/// Text folded for Find, with each folded UTF-16 unit mapped back to the
/// original range `[start[i], end[i])` that produced it.
class FoldedText {
  FoldedText._(this.folded, this.start, this.end);

  final String folded;
  final List<int> start;
  final List<int> end;

  /// The original range covered by folded range `[a, b)`.
  (int, int) originalRange(int a, int b) => (start[a], end[b - 1]);
}

/// Precomposed Latin letters folded to their base letters (already
/// lowercased). Covers Latin-1 Supplement and Latin Extended-A, which is every
/// accented letter the bundled guides use today.
const Map<String, String> _latinFold = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a',
  'ă': 'a', 'ą': 'a', 'æ': 'ae', 'ç': 'c', 'ć': 'c', 'ĉ': 'c', 'ċ': 'c',
  'č': 'c', 'ď': 'd', 'đ': 'd', 'ð': 'd', 'è': 'e', 'é': 'e', 'ê': 'e',
  'ë': 'e', 'ē': 'e', 'ĕ': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e', 'ĝ': 'g',
  'ğ': 'g', 'ġ': 'g', 'ģ': 'g', 'ĥ': 'h', 'ħ': 'h', 'ì': 'i', 'í': 'i',
  'î': 'i', 'ï': 'i', 'ĩ': 'i', 'ī': 'i', 'ĭ': 'i', 'į': 'i', 'ı': 'i',
  'ĳ': 'ij', 'ĵ': 'j', 'ķ': 'k', 'ĺ': 'l', 'ļ': 'l', 'ľ': 'l', 'ŀ': 'l',
  'ł': 'l', 'ñ': 'n', 'ń': 'n', 'ņ': 'n', 'ň': 'n', 'ŉ': 'n', 'ò': 'o',
  'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ŏ': 'o',
  'ő': 'o', 'œ': 'oe', 'ŕ': 'r', 'ŗ': 'r', 'ř': 'r', 'ś': 's', 'ŝ': 's',
  'ş': 's', 'š': 's', 'ß': 'ss', 'ţ': 't', 'ť': 't', 'ŧ': 't', 'þ': 'th',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ũ': 'u', 'ū': 'u', 'ŭ': 'u',
  'ů': 'u', 'ű': 'u', 'ų': 'u', 'ŵ': 'w', 'ý': 'y', 'ÿ': 'y', 'ŷ': 'y',
  'ź': 'z', 'ż': 'z', 'ž': 'z',
  // Typographic variants a reader types plainly.
  '’': "'", '‘': "'", '“': '"', '”': '"', '–': '-', '—': '-',
};

bool _isCombiningMark(int rune) =>
    (rune >= 0x0300 && rune <= 0x036F) || // Combining Diacritical Marks
    (rune >= 0x1AB0 && rune <= 0x1AFF) ||
    (rune >= 0x1DC0 && rune <= 0x1DFF) ||
    (rune >= 0x20D0 && rune <= 0x20FF) ||
    (rune >= 0xFE20 && rune <= 0xFE2F);

bool _isSpace(int rune) =>
    rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D ||
    rune == 0xA0 || rune == 0x202F;

/// Folds [text] for Find: lowercase, accents stripped (precomposed and
/// decomposed), runs of whitespace collapsed to one space. A combining mark
/// or a collapsed space contributes no folded unit; it widens the original
/// range of the unit before it, so a highlight covers the whole grapheme.
FoldedText foldForFind(String text) {
  final out = StringBuffer();
  final start = <int>[];
  final end = <int>[];
  var i = 0;
  var lastWasSpace = false;
  for (final rune in text.runes) {
    final len = rune > 0xFFFF ? 2 : 1;
    final ch = String.fromCharCode(rune);
    String folded;
    if (_isCombiningMark(rune)) {
      folded = '';
    } else if (_isSpace(rune)) {
      folded = lastWasSpace ? '' : ' ';
    } else {
      // toLowerCase can lengthen (İ → i̇): fold what it yields, recursively
      // stripping the combining dot it adds.
      final lower = ch.toLowerCase();
      final b = StringBuffer();
      for (final r in lower.runes) {
        if (_isCombiningMark(r)) continue;
        final c = String.fromCharCode(r);
        b.write(_latinFold[c] ?? c);
      }
      folded = b.toString();
    }
    lastWasSpace = _isSpace(rune);
    if (folded.isEmpty) {
      // Widen the previous unit's range to swallow this rune.
      if (end.isNotEmpty) end[end.length - 1] = i + len;
    } else {
      for (var k = 0; k < folded.length; k++) {
        start.add(i);
        end.add(i + len);
      }
      out.write(folded);
    }
    i += len;
  }
  return FoldedText._(out.toString(), start, end);
}

/// The folded form of a query (trimmed; empty means "no search").
String foldQuery(String query) => foldForFind(query.trim()).folded;

/// Every non-overlapping match of [query] in [text], as original ranges.
List<(int, int)> findMatches(String text, String query) {
  final q = foldQuery(query);
  if (q.isEmpty) return const [];
  final f = foldForFind(text);
  final result = <(int, int)>[];
  var from = 0;
  while (true) {
    final at = f.folded.indexOf(q, from);
    if (at < 0) break;
    result.add(f.originalRange(at, at + q.length));
    from = at + q.length;
  }
  return result;
}

// ---------------------------------------------------------------------------
// AST transform
// ---------------------------------------------------------------------------

/// Tags whose text forms one searchable run. A match never spans two runs.
const Set<String> _runTags = {
  'p', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'li', 'td', 'th', 'blockquote',
};

/// Tags whose text is never searched or highlighted.
const Set<String> _skipTags = {'code', 'pre'};

class _Leaf {
  _Leaf(this.node, this.parent, this.indexInParent, this.href);
  final md.Text node;
  final md.Element parent;
  final int indexInParent;
  final String? href;
}

/// Wraps every match of [query] in [nodes] in `<mark>` elements, in document
/// order, and returns the number of matches. A match that spans several text
/// nodes (e.g. part bold) becomes several `<mark>`s sharing one `data-match`
/// index. Text inside code spans and code blocks is left alone and breaks a
/// run, so no match straddles it.
int highlightMatches(List<md.Node> nodes, String query, {int current = -1}) {
  final q = foldQuery(query);
  if (q.isEmpty) return 0;
  var matchCount = 0;
  final root = md.Element('root', nodes);
  // Late-bound so collectRun can recurse into nested runs.
  late final void Function(md.Element) processRun;

  // Collect runs: a run is the list of searchable leaves under one run tag,
  // with null separators where skipped (code) content interrupts.
  void collectRun(md.Element el, List<_Leaf?> run, String? href) {
    final children = el.children;
    if (children == null) return;
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      if (child is md.Text) {
        run.add(_Leaf(child, el, i, href));
      } else if (child is md.Element) {
        if (_skipTags.contains(child.tag)) {
          run.add(null);
        } else if (_runTags.contains(child.tag)) {
          // A nested block (e.g. a paragraph inside a loose list item) is
          // its own run; process it separately and break this one.
          run.add(null);
          processRun(child);
        } else {
          collectRun(child, run, child.tag == 'a'
              ? child.attributes['href'] ?? href
              : href);
        }
      }
    }
  }

  // Splits by leaf; replacements are applied after all runs are found so the
  // indexes recorded in leaves stay valid.
  final replacements = <md.Text, List<md.Node>>{};

  void processRunLeaves(List<_Leaf?> run) {
    // Build the run's folded text with a sentinel at each break.
    final folded = StringBuffer();
    final unitLeaf = <int>[]; // folded unit → leaf index in run
    final unitStart = <int>[];
    final unitEnd = <int>[];
    for (var li = 0; li < run.length; li++) {
      final leaf = run[li];
      if (leaf == null) {
        folded.write('\u0000');
        unitLeaf.add(-1);
        unitStart.add(0);
        unitEnd.add(0);
        continue;
      }
      final f = foldForFind(leaf.node.text);
      folded.write(f.folded);
      for (var k = 0; k < f.folded.length; k++) {
        unitLeaf.add(li);
        unitStart.add(f.start[k]);
        unitEnd.add(f.end[k]);
      }
    }
    final s = folded.toString();
    // Per leaf: list of (start, end, matchIndex) original ranges.
    final perLeaf = <int, List<(int, int, int)>>{};
    var from = 0;
    while (true) {
      final at = s.indexOf(q, from);
      if (at < 0) break;
      final idx = matchCount++;
      // Split [at, at+q.length) by leaf.
      var u = at;
      while (u < at + q.length) {
        final li = unitLeaf[u];
        var v = u;
        while (v + 1 < at + q.length && unitLeaf[v + 1] == li) {
          v++;
        }
        perLeaf.putIfAbsent(li, () => []).add((unitStart[u], unitEnd[v], idx));
        u = v + 1;
      }
      from = at + q.length;
    }
    perLeaf.forEach((li, ranges) {
      final leaf = run[li]!;
      final text = leaf.node.text;
      final pieces = <md.Node>[];
      var pos = 0;
      for (final (a, b, idx) in ranges) {
        if (a > pos) pieces.add(md.Text(text.substring(pos, a)));
        final mark = md.Element('mark', [md.Text(text.substring(a, b))]);
        mark.attributes['data-match'] = '$idx';
        if (idx == current) mark.attributes['data-current'] = 'true';
        if (leaf.href != null) mark.attributes['href'] = leaf.href!;
        pieces.add(mark);
        pos = b;
      }
      if (pos < text.length) pieces.add(md.Text(text.substring(pos)));
      replacements[leaf.node] = pieces;
    });
  }

  void processRunImpl(md.Element el) {
    final run = <_Leaf?>[];
    collectRun(el, run, null);
    processRunLeaves(run);
  }

  processRun = processRunImpl;

  void walk(md.Element el) {
    final children = el.children;
    if (children == null) return;
    for (final child in children) {
      if (child is! md.Element || _skipTags.contains(child.tag)) continue;
      if (_runTags.contains(child.tag)) {
        processRun(child);
      } else {
        walk(child);
      }
    }
  }

  walk(root);

  // Apply replacements in place.
  void apply(md.Element el) {
    final children = el.children;
    if (children == null) return;
    for (var i = children.length - 1; i >= 0; i--) {
      final child = children[i];
      if (child is md.Text) {
        final r = replacements[child];
        if (r != null) children.replaceRange(i, i + 1, r);
      } else if (child is md.Element) {
        apply(child);
      }
    }
  }

  apply(root);
  return matchCount;
}

// ---------------------------------------------------------------------------
// Rendering
// ---------------------------------------------------------------------------

/// Colours for a highlighted match, from the app's theme tokens.
@immutable
class GuideHighlightColors {
  const GuideHighlightColors({
    required this.matchBackground,
    required this.matchForeground,
    required this.currentBackground,
    required this.currentForeground,
  });

  factory GuideHighlightColors.of(ColorScheme scheme) => GuideHighlightColors(
    matchBackground: scheme.tertiaryContainer,
    matchForeground: scheme.onTertiaryContainer,
    currentBackground: scheme.tertiary,
    currentForeground: scheme.onTertiary,
  );

  final Color matchBackground;
  final Color matchForeground;
  final Color currentBackground;
  final Color currentForeground;

  @override
  bool operator ==(Object other) =>
      other is GuideHighlightColors &&
      other.matchBackground == matchBackground &&
      other.matchForeground == matchForeground &&
      other.currentBackground == currentBackground &&
      other.currentForeground == currentForeground;

  @override
  int get hashCode => Object.hash(
    matchBackground,
    matchForeground,
    currentBackground,
    currentForeground,
  );

  TextStyle styleFor(TextStyle? base, {required bool current}) {
    final b = base ?? const TextStyle();
    return current
        ? b.copyWith(
            backgroundColor: currentBackground,
            color: currentForeground,
            // Not colour alone: the current match is also underlined.
            decoration: TextDecoration.underline,
            decorationColor: currentForeground,
            decorationThickness: 2.5,
          )
        : b.copyWith(
            backgroundColor: matchBackground,
            color: matchForeground,
          );
  }
}

/// Renders `<mark>` as one highlighted [TextSpan] that the markdown builder
/// merges into the surrounding paragraph.
class GuideMarkBuilder extends MarkdownElementBuilder {
  GuideMarkBuilder({
    required this.colors,
    required this.onTapLink,
    required this.recognizers,
  });

  final GuideHighlightColors colors;
  final ValueChanged<String> onTapLink;

  /// Owned by the caller, which disposes them when it rebuilds.
  final List<GestureRecognizer> recognizers;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => Text.rich(markSpan(element, parentStyle));

  TextSpan markSpan(md.Element element, TextStyle? parentStyle) {
    final href = element.attributes['href'];
    GestureRecognizer? recognizer;
    if (href != null) {
      recognizer = TapGestureRecognizer()..onTap = () => onTapLink(href);
      recognizers.add(recognizer);
    }
    return TextSpan(
      // Same soft-line-break handling the builder applies to plain text.
      text: element.textContent.replaceAll(RegExp(r' ?\n *'), ' '),
      style: colors.styleFor(
        parentStyle,
        current: element.attributes['data-current'] == 'true',
      ),
      recognizer: recognizer,
    );
  }
}

/// A non-scrolling Markdown body that highlights [query]. Mirrors
/// `MarkdownBody` (the package's own state class is private), with the
/// highlight transform run between parse and build.
class HighlightingMarkdownBody extends StatefulWidget {
  const HighlightingMarkdownBody({
    super.key,
    required this.data,
    required this.query,
    required this.currentMatch,
    required this.onTapLink,
    required this.builders,
    required this.styleSheet,
    required this.imageBuilder,
    required this.contextMenuBuilder,
    required this.colors,
    this.onMatchCount,
  });

  final String data;
  final String query;
  final int currentMatch;
  final ValueChanged<String> onTapLink;
  final Map<String, MarkdownElementBuilder> builders;
  final MarkdownStyleSheet styleSheet;
  final MarkdownImageBuilder imageBuilder;
  final EditableTextContextMenuBuilder contextMenuBuilder;
  final GuideHighlightColors colors;

  /// Reports how many matches the last build found.
  final ValueChanged<int>? onMatchCount;

  @override
  State<HighlightingMarkdownBody> createState() =>
      _HighlightingMarkdownBodyState();
}

class _HighlightingMarkdownBodyState extends State<HighlightingMarkdownBody>
    implements MarkdownBuilderDelegate {
  final List<GestureRecognizer> _recognizers = <GestureRecognizer>[];
  List<Widget> _children = const [];
  int _matchCount = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rebuild();
  }

  @override
  void didUpdateWidget(HighlightingMarkdownBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data ||
        widget.query != oldWidget.query ||
        widget.currentMatch != oldWidget.currentMatch ||
        widget.styleSheet != oldWidget.styleSheet ||
        widget.colors != oldWidget.colors) {
      _rebuild();
    }
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in List<GestureRecognizer>.of(_recognizers)) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _rebuild() {
    _disposeRecognizers();
    final styleSheet = MarkdownStyleSheet.fromTheme(sdk.Theme.of(context))
        .copyWith(textScaler: MediaQuery.textScalerOf(context))
        .merge(widget.styleSheet);
    final document = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    );
    // Parsed afresh each time: the builder mutates the AST it walks.
    final nodes = document.parseLines(const LineSplitter().convert(widget.data));
    _matchCount = highlightMatches(
      nodes,
      widget.query,
      current: widget.currentMatch,
    );
    final builder = MarkdownBuilder(
      delegate: this,
      selectable: true,
      styleSheet: styleSheet,
      imageDirectory: null,
      imageBuilder: widget.imageBuilder,
      checkboxBuilder: null,
      bulletBuilder: null,
      builders: {
        ...widget.builders,
        'mark': GuideMarkBuilder(
          colors: widget.colors,
          onTapLink: widget.onTapLink,
          recognizers: _recognizers,
        ),
      },
      paddingBuilders: const {},
      listItemCrossAxisAlignment:
          MarkdownListItemCrossAxisAlignment.baseline,
      contextMenuBuilder: widget.contextMenuBuilder,
    );
    _children = builder.build(nodes);
    final count = _matchCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onMatchCount?.call(count);
    });
  }

  @override
  GestureRecognizer createLink(String text, String? href, String title) {
    final recognizer = TapGestureRecognizer()
      ..onTap = () {
        if (href != null) widget.onTapLink(href);
      };
    _recognizers.add(recognizer);
    return recognizer;
  }

  @override
  TextSpan formatText(MarkdownStyleSheet styleSheet, String code) =>
      TextSpan(style: styleSheet.code, text: code.replaceAll(RegExp(r'\n$'), ''));

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: _children,
  );
}

/// Scrolls the current match (the span painted in [colors.currentBackground])
/// into view, by finding the paragraph that holds it under [root] and asking
/// that paragraph to show the match's rectangle. Returns whether it found it.
bool revealCurrentMatch(
  BuildContext root,
  GuideHighlightColors colors, {
  Duration duration = Duration.zero,
}) {
  RenderEditable? target;
  var startOffset = -1;
  var endOffset = -1;
  void visit(RenderObject r) {
    if (target != null) return;
    if (r is RenderEditable && r.text != null) {
      var offset = 0;
      void walk(InlineSpan span, TextStyle? inherited) {
        if (target != null) return;
        final style = inherited?.merge(span.style) ?? span.style;
        if (span is TextSpan) {
          final t = span.text ?? '';
          if (t.isNotEmpty &&
              style?.backgroundColor == colors.currentBackground) {
            target = r;
            startOffset = offset;
            endOffset = offset + t.length;
            return;
          }
          offset += t.length;
          for (final c in span.children ?? const <InlineSpan>[]) {
            walk(c, style);
          }
        } else {
          offset += 1; // placeholder
        }
      }

      walk(r.text!, null);
      if (target != null) return;
    }
    r.visitChildren(visit);
  }

  root.findRenderObject()?.visitChildren(visit);
  final t = target;
  if (t == null) return false;
  final boxes = t.getBoxesForSelection(
    TextSelection(baseOffset: startOffset, extentOffset: endOffset),
  );
  if (boxes.isEmpty) return false;
  var rect = boxes.first.toRect();
  for (final b in boxes.skip(1)) {
    rect = rect.expandToInclude(b.toRect());
  }
  // Bring the match to about a third of the way down the guide's viewport,
  // so the reader sees what leads into it, rather than the minimal scroll
  // that leaves it on the bottom edge.
  final viewport = RenderAbstractViewport.maybeOf(t);
  final position = Scrollable.maybeOf(root)?.position;
  if (viewport == null || position == null) {
    t.showOnScreen(rect: rect, duration: duration, curve: Curves.easeOut);
    return true;
  }
  final to = viewport
      .getOffsetToReveal(t, 0.33, rect: rect)
      .offset
      .clamp(position.minScrollExtent, position.maxScrollExtent);
  if (duration == Duration.zero) {
    position.jumpTo(to);
  } else {
    position.animateTo(to, duration: duration, curve: Curves.easeOut);
  }
  return true;
}
