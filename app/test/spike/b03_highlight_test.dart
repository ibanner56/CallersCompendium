// SPIKE (B03): checks, measurements and captures for word-by-word Find
// highlighting in the user guide. Throwaway; see spike/b03-highlight/REPORT.md.
//
// Captures: flutter test test/spike/b03_highlight_test.dart --update-goldens
// writes the PNGs to spike/b03-highlight/ at the repository root.
import 'dart:io';

import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show ByteData, FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/screens/user_guide/guide_find_highlight.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_doc_view.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/wcag.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';

const _out = '../../../spike/b03-highlight';

String _guide(String name) =>
    File('assets/docs/user/$name').readAsStringSync();

/// Every highlighted span painted under the tree, as (text, isCurrent).
List<(String, bool)> _paintedMarks(WidgetTester tester, ThemeData theme) {
  final colors = GuideHighlightColors.of(theme.colorScheme);
  final out = <(String, bool)>[];
  for (final r in tester.allRenderObjects.whereType<RenderEditable>()) {
    void walk(InlineSpan span, TextStyle? inherited) {
      final style = inherited?.merge(span.style) ?? span.style;
      if (span is TextSpan) {
        final bg = style?.backgroundColor;
        if ((span.text ?? '').isNotEmpty &&
            (bg == colors.matchBackground || bg == colors.currentBackground)) {
          out.add((span.text!, bg == colors.currentBackground));
        }
        for (final c in span.children ?? const <InlineSpan>[]) {
          walk(c, style);
        }
      }
    }

    walk(r.text!, null);
  }
  return out;
}

/// A minimal Find bar over the real doc view, enough to drive and show it.
class _FindHarness extends StatefulWidget {
  const _FindHarness({
    super.key,
    required this.data,
    required this.query,
    this.initialMatch = 0,
    this.onTapLink,
    this.showBar = true,
  });

  final bool showBar;
  final String data;
  final String query;
  final int initialMatch;
  final ValueChanged<String>? onTapLink;

  @override
  State<_FindHarness> createState() => _FindHarnessState();
}

class _FindHarnessState extends State<_FindHarness> {
  late String query = widget.query;
  late int current = widget.initialMatch;
  int count = 0;

  void step(int by) => setState(() {
    if (count == 0) return;
    current = (current + by) % count;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showBar) Material(
              color: theme.colorScheme.surfaceContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    const Icon(Icons.search),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        query,
                        key: const ValueKey('find-query'),
                        style: theme.textTheme.bodyLarge,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      count == 0 ? 'No matches' : '${current + 1} of $count',
                      key: const ValueKey('find-count'),
                      style: theme.textTheme.bodyMedium,
                    ),
                    IconButton(
                      key: const ValueKey('find-prev'),
                      tooltip: 'Previous match',
                      icon: const Icon(Icons.keyboard_arrow_up),
                      onPressed: () => step(-1),
                    ),
                    IconButton(
                      key: const ValueKey('find-next'),
                      tooltip: 'Next match',
                      icon: const Icon(Icons.keyboard_arrow_down),
                      onPressed: () => step(1),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: UserGuideDocView(
                docId: 'spike.md',
                data: widget.data,
                onTapLink: widget.onTapLink ?? (_) {},
                findQuery: query,
                currentMatch: count == 0 ? -1 : current,
                onMatchCount: (n) {
                  if (n != count) setState(() => count = n);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _app(ThemeData theme, Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: theme,
  localizationsDelegates: testLocalizationsDelegates,
  supportedLocales: testSupportedLocales,
  home: home,
);

void main() {
  setUp(rootBundle.clear);

  group('folding', () {
    test('accent and case folding finds precomposed and decomposed forms', () {
      expect(findMatches('Le café est ici', 'CAFE'), [(3, 7)]);
      // "e" + U+0301: the highlight swallows the combining mark too.
      expect(findMatches('Le cafe\u0301 est ici', 'cafe'), [(3, 8)]);
      expect(findMatches('Émile', 'emile'), [(0, 5)]);
      // The query may carry accents of its own.
      expect(findMatches('emile', 'Émile'), [(0, 5)]);
    });

    test('folding that changes length maps back to whole characters', () {
      // ß → "ss": a match on "strasse" covers the one ß.
      expect(findMatches('Die Straße', 'strasse'), [(4, 10)]);
      // A match that ends inside ß's expansion still covers the whole ß.
      expect(findMatches('Straße', 'stras'), [(0, 5)]);
      // İ lowercases to i + U+0307 (two units); the dot is dropped.
      expect(findMatches('İstanbul', 'istanbul'), [(0, 8)]);
      // Astral characters keep offsets in UTF-16 units.
      expect(findMatches('🎻 café', 'cafe'), [(3, 7)]);
      // Æ folds to "ae", so "ae" matches it (a product call, not a bug).
      expect(findMatches('Æ and Ø', 'ae'), [(0, 1)]);
    });

    test('whitespace runs collapse, so a soft line break still matches', () {
      expect(findMatches('foo\n  bar', 'foo bar'), [(0, 9)]);
    });
  });

  group('AST transform', () {
    List<md.Node> parse(String s) => md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parseLines(s.split('\n'));

    String render(List<md.Node> nodes) => md.renderToHtml(nodes);

    test('wraps matches in headings, lists, links and tables; not code', () {
      final nodes = parse('''
# Café heading

A **ca**fé split by bold, and [a café link](x.md).

- list café

| a | b |
| - | - |
| café | `café` |

```
café in a block
```
''');
      final n = highlightMatches(nodes, 'cafe', current: 1);
      final html = render(nodes);
      expect(n, 5, reason: html);
      expect(html, contains('<h1><mark data-match="0">Café</mark> heading'));
      // Split across bold: one match, two marks, the second is current.
      expect(
        html,
        contains(
          '<strong><mark data-match="1" data-current="true">ca</mark></strong>'
          '<mark data-match="1" data-current="true">fé</mark>',
        ),
      );
      expect(html, contains('<a href="x.md">a <mark data-match="2" '
          'href="x.md">café</mark> link</a>'));
      expect(html, contains('<li>list <mark data-match="3">café</mark></li>'));
      expect(html, contains('<td><mark data-match="4">café</mark></td>'));
      expect(html, contains('<code>café</code>'));
      expect(html, contains('café in a block'));
    });
  });

  group('rendered', () {
    const fixture = '''
# Café heading

A plain café, and [a café link](linked.md).

- list café

| col | other |
| --- | ----- |
| café | `café` |
''';

    testWidgets('highlights every kind of text except code', (tester) async {
      final theme = AppTheme.light;
      await tester.pumpWidget(
        _app(theme, const _FindHarness(data: fixture, query: 'CAFE')),
      );
      await tester.pumpAndSettle();
      final marks = _paintedMarks(tester, theme);
      expect(marks.map((m) => m.$1), [
        'Café', // heading
        'café', // body
        'café', // link
        'café', // list
        'café', // table cell
      ]);
      expect(marks.where((m) => m.$2), hasLength(1));
      expect(
        find.text('1 of 5'),
        findsOneWidget,
      );
    });

    testWidgets('a highlighted link still follows its link', (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        _app(
          AppTheme.light,
          _FindHarness(data: fixture, query: 'cafe', onTapLink: tapped.add),
        ),
      );
      await tester.pumpAndSettle();
      // Tap the highlighted word itself, by its laid-out position.
      final editable = tester.allRenderObjects
          .whereType<RenderEditable>()
          .firstWhere((r) => r.text!.toPlainText().contains('a café link'));
      final plain = editable.text!.toPlainText();
      final at = plain.indexOf('café link') + 1;
      final box = editable
          .getBoxesForSelection(
            TextSelection(baseOffset: at, extentOffset: at + 1),
          )
          .first
          .toRect();
      await tester.tapAt(editable.localToGlobal(box.center));
      await tester.pumpAndSettle();
      expect(tapped, ['linked.md']);
      // The unhighlighted part of the same link too.
      tapped.clear();
      final at2 = plain.indexOf('a café link');
      final box2 = editable
          .getBoxesForSelection(
            TextSelection(baseOffset: at2, extentOffset: at2 + 1),
          )
          .first
          .toRect();
      await tester.tapAt(editable.localToGlobal(box2.center));
      await tester.pumpAndSettle();
      expect(tapped, ['linked.md']);
    });

    testWidgets('next / previous scroll the current match into view', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final data = _guide('imports.md');
      await tester.pumpWidget(
        _app(AppTheme.light, _FindHarness(data: data, query: 'spreadsheet')),
      );
      await tester.pumpAndSettle();
      final count = int.parse(
        RegExp(r'of (\d+)')
            .firstMatch(tester.widget<Text>(find.byKey(const ValueKey('find-count'))).data!)!
            .group(1)!,
      );
      expect(count, greaterThan(5));
      final guideScroll = find.byKey(
        const ValueKey('user-guide-scroll-spike.md'),
      );
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: guideScroll, matching: find.byType(Scrollable)).first,
      );
      final offsets = <double>[];
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const ValueKey('find-next')));
        await tester.pumpAndSettle();
        offsets.add(scrollable.position.pixels);
        // The current match's rectangle is inside the viewport.
        final colors = GuideHighlightColors.of(AppTheme.light.colorScheme);
        final r = _currentRect(tester, colors);
        final viewport = tester.getRect(guideScroll);
        expect(viewport.contains(r.center), isTrue, reason: 'match $i at $r');
      }
      // It actually moved down the guide.
      expect(offsets.last, greaterThan(0));
      await tester.tap(find.byKey(const ValueKey('find-prev')));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, lessThanOrEqualTo(offsets.last));
    });

    testWidgets('semantics: text exposed with and without marks', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final data = _guide('collection.md');
      Future<List<String>> labels(String q) async {
        await tester.pumpWidget(
          _app(
            AppTheme.light,
            _FindHarness(
              key: ValueKey(q),
              data: data,
              query: q,
              showBar: false,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final out = <String>[];
        void visit(SemanticsNode n) {
          final l = n.label.isNotEmpty ? n.label : n.value;
          if (l.isNotEmpty) out.add(l);
          n.visitChildren((c) {
            visit(c);
            return true;
          });
        }

        visit(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
        return out;
      }

      final report = StringBuffer();
      final before = await labels('');
      report.writeln('collection.md, query "": ${before.length} labelled nodes');
      for (final q in ['emile', 'fields']) {
        final after = await labels(q);
        report.writeln(
          'query "$q": ${after.length} labelled nodes; identical to no query: '
          '${_listEq(before, after)}',
        );
        // Print the first differing stretch.
        var i = 0;
        while (i < before.length && i < after.length && before[i] == after[i]) {
          i++;
        }
        if (i < before.length || i < after.length) {
          report.writeln('  first difference at node $i:');
          for (var k = i; k < i + 4 && k < before.length; k++) {
            report.writeln('    before: ${jsonish(before[k])}');
          }
          for (var k = i; k < i + 6 && k < after.length; k++) {
            report.writeln('    after:  ${jsonish(after[k])}');
          }
        }
        // Text content is the same either way (node boundaries may differ).
        expect(after.join(), before.join(), reason: q);
      }
      File('$_outFromApp/semantics.txt').writeAsStringSync(report.toString());
      handle.dispose();
    });
  });

  group('contrast', () {
    test('match and current-match colours clear AA in every theme', () {
      final lines = <String>[];
      for (final (name, theme) in [
        ('light', AppTheme.light),
        ('dark', AppTheme.dark),
        ('high contrast', AppTheme.highContrast),
      ]) {
        final s = theme.colorScheme;
        final c = GuideHighlightColors.of(s);
        double r(Color a, Color b) => Wcag.contrastRatio(a, b);
        final rows = {
          'match text on match bg': r(c.matchForeground, c.matchBackground),
          'current text on current bg':
              r(c.currentForeground, c.currentBackground),
          'match bg vs page surface': r(c.matchBackground, s.surface),
          'current bg vs page surface': r(c.currentBackground, s.surface),
          'current bg vs match bg': r(c.currentBackground, c.matchBackground),
        };
        rows.forEach((k, v) => lines.add('$name | $k | ${v.toStringAsFixed(2)}'));
        expect(rows['match text on match bg']!, greaterThanOrEqualTo(4.5));
        expect(rows['current text on current bg']!, greaterThanOrEqualTo(4.5));
      }
      File('$_outFromApp/contrast.txt').writeAsStringSync('${lines.join('\n')}\n');
    });
  });

  group('cost', () {
    testWidgets('rebuild cost on the longest chapter (imports.md)', (
      tester,
    ) async {
      await loadBundledFonts(tester);
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final data = _guide('imports.md');
      final lines = <String>[
        'imports.md: ${data.length} chars. Debug-mode widget test (JIT, '
            'test binding, no rasterization); wall-clock ms of one pump '
            '(build + layout + paint) after changing the query.',
      ];

      // Pure transform cost, outside the widget tree.
      final sw = Stopwatch()..start();
      const reps = 20;
      for (var i = 0; i < reps; i++) {
        final nodes = md.Document(
          extensionSet: md.ExtensionSet.gitHubFlavored,
          encodeHtml: false,
        ).parseLines(data.split('\n'));
        highlightMatches(nodes, 'spreadsheet');
      }
      final parseAndMark = sw.elapsedMicroseconds / reps / 1000;
      sw
        ..reset()
        ..start();
      for (var i = 0; i < reps; i++) {
        md.Document(
          extensionSet: md.ExtensionSet.gitHubFlavored,
          encodeHtml: false,
        ).parseLines(data.split('\n'));
      }
      final parseOnly = sw.elapsedMicroseconds / reps / 1000;
      lines.add(
        'parse only: ${parseOnly.toStringAsFixed(1)} ms; parse + mark '
        '"spreadsheet": ${parseAndMark.toStringAsFixed(1)} ms (mean of $reps)',
      );

      final key = GlobalKey<_QueryHostState>();
      await tester.pumpWidget(
        _app(AppTheme.light, _QueryHost(key: key, data: data)),
      );
      await tester.pumpAndSettle();

      Future<double> time(String q, {int current = 0}) async {
        key.currentState!.set(q, current);
        final s = Stopwatch()..start();
        await tester.pump();
        return s.elapsedMicroseconds / 1000;
      }

      // Warm up JIT.
      for (final q in ['x', 'xy', '', 'x', '']) {
        await time(q);
      }
      final samples = <String, List<double>>{};
      for (var round = 0; round < 5; round++) {
        for (final q in [
          's',
          'sp',
          'spr',
          'spre',
          'sprea',
          'spreadsheet',
          '',
        ]) {
          samples.putIfAbsent('type "$q"', () => []).add(await time(q));
        }
        // Settled query, moving the current match only.
        await time('spreadsheet');
        samples.putIfAbsent('next match (settled)', () => []).add(
          await time('spreadsheet', current: 1),
        );
        // Baseline: a rebuild with no query change at all.
        samples.putIfAbsent('no-op rebuild', () => []).add(
          await time('spreadsheet', current: 1),
        );
        await time('');
      }
      samples.forEach((k, v) {
        v.sort();
        final median = v[v.length ~/ 2];
        lines.add('$k: median ${median.toStringAsFixed(1)} ms '
            '(min ${v.first.toStringAsFixed(1)}, max ${v.last.toStringAsFixed(1)})');
      });
      lines.add('matches of "s": ${key.currentState!.counts['s']}, '
          '"spreadsheet": ${key.currentState!.counts['spreadsheet']}');
      File('$_outFromApp/cost.txt').writeAsStringSync('${lines.join('\n')}\n');
    });
  });

  group('captures', () {
    Future<void> capture(
      WidgetTester tester, {
      required String file,
      required ThemeData theme,
      required String guide,
      required String query,
      int match = 0,
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      await loadBundledFonts(tester);
      await tester.runAsync(_loadCaptureExtraFonts);
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        _app(
          theme,
          _FindHarness(data: _guide(guide), query: query, initialMatch: match),
        ),
      );
      await tester.pumpAndSettle();
      // The first match is revealed only when the index changes; step there.
      final state = tester.state<_FindHarnessState>(find.byType(_FindHarness));
      state.setState(() => state.current = match + 1);
      await tester.pumpAndSettle();
      state.setState(() => state.current = match);
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(_FindHarness),
        matchesGoldenFile('$_out/$file.png'),
      );
    }

    for (final (name, theme) in [
      ('light', AppTheme.light),
      ('dark', AppTheme.dark),
    ]) {
      testWidgets('accent fold, phone, $name', (tester) async {
        await capture(
          tester,
          file: 'phone-$name-emile',
          theme: theme,
          guide: 'collection.md',
          query: 'emile',
        );
      });
      testWidgets('accent fold in a list, phone, $name', (tester) async {
        await capture(
          tester,
          file: 'phone-$name-ecole',
          theme: theme,
          guide: 'collection.md',
          query: 'ecole',
        );
      });
      testWidgets('headings, table cells and links, desktop, $name', (
        tester,
      ) async {
        await capture(
          tester,
          file: 'desktop-$name-import',
          theme: theme,
          guide: 'imports.md',
          query: 'import a',
          match: 2,
          size: const Size(1200, 900),
        );
      });
    }
    testWidgets('2x text, phone, light', (tester) async {
      await capture(
        tester,
        file: 'phone-light-2x-emile',
        theme: AppTheme.light,
        guide: 'collection.md',
        query: 'emile',
        textScale: 2,
      );
    });
    testWidgets('2x text, phone, dark, table', (tester) async {
      await capture(
        tester,
        file: 'phone-dark-2x-import',
        theme: AppTheme.dark,
        guide: 'imports.md',
        query: 'import a',
        match: 2,
        textScale: 2,
      );
    });
    testWidgets('code spans are not highlighted, phone, light', (
      tester,
    ) async {
      await capture(
        tester,
        file: 'phone-light-cafe-code-span',
        theme: AppTheme.light,
        guide: 'imports.md',
        query: 'cafe',
      );
    });
  });
}

/// Fonts the device supplies rather than the app bundle: the Markdown code
/// style asks for the generic 'monospace' family, and the icons need the
/// Material icon font. Without them the test font draws boxes. DejaVu Sans
/// Mono stands in for the platform's monospace font.
Future<void> _loadCaptureExtraFonts() async {
  Future<void> load(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  await load('monospace', '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf');
  // The SDK's full icon font (a release build's copy is tree-shaken).
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent.path;
  await load(
    'MaterialIcons',
    '$sdk/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  // Let the engine's font-change messages land before the test pumps.
  await Future<void>.delayed(const Duration(milliseconds: 200));
}

/// The rectangle of the current match on screen.
Rect _currentRect(WidgetTester tester, GuideHighlightColors colors) {
  for (final r in tester.allRenderObjects.whereType<RenderEditable>()) {
    var offset = 0;
    int? start;
    int? end;
    void walk(InlineSpan span, TextStyle? inherited) {
      if (start != null) return;
      final style = inherited?.merge(span.style) ?? span.style;
      if (span is TextSpan) {
        final t = span.text ?? '';
        if (t.isNotEmpty && style?.backgroundColor == colors.currentBackground) {
          start = offset;
          end = offset + t.length;
          return;
        }
        offset += t.length;
        for (final c in span.children ?? const <InlineSpan>[]) {
          walk(c, style);
        }
      }
    }

    walk(r.text!, null);
    if (start != null) {
      final box = r
          .getBoxesForSelection(TextSelection(baseOffset: start!, extentOffset: end!))
          .first
          .toRect();
      return MatrixUtils.transformRect(r.getTransformTo(null), box);
    }
  }
  throw StateError('no current match painted');
}

String jsonish(String s) => '"${s.replaceAll('\n', r'\n')}"';

bool _listEq(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Where the text measurements go, relative to the `app` directory that
/// `flutter test` runs in.
const _outFromApp = '../spike/b03-highlight';

/// Hosts the doc view with a query the test sets directly (no Find bar), for
/// timing.
class _QueryHost extends StatefulWidget {
  const _QueryHost({super.key, required this.data});
  final String data;
  @override
  State<_QueryHost> createState() => _QueryHostState();
}

class _QueryHostState extends State<_QueryHost> {
  String query = '';
  int current = 0;
  final Map<String, int> counts = {};
  void set(String q, int c) => setState(() {
    query = q;
    current = c;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: UserGuideDocView(
      docId: 'imports.md',
      data: widget.data,
      onTapLink: (_) {},
      findQuery: query,
      currentMatch: query.isEmpty ? -1 : current,
      onMatchCount: (n) => counts[query] = n,
    ),
  );
}
