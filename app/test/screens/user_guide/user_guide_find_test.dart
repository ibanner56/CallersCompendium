import 'dart:async' show unawaited;
import 'dart:convert' show utf8;

import 'package:flutter/rendering.dart' show RenderImage, RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/screens/user_guide/user_guide_doc_view.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_find_panel.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_screen.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_search.dart';
import 'package:compendium_app/src/utils/perform_route_observer.dart';
import 'package:compendium_app/src/widgets/app_shortcuts.dart';
import 'package:compendium_app/src/widgets/command_palette.dart'
    show performRouteName;

import '../../support/announcements.dart';
import '../../support/l10n_harness.dart';
import '../../support/pump_until.dart';
import '../../support/real_fonts.dart';

/// Find in the user guide, headings across guides, and Back to the passage
/// you left (#3086). The guides here are fixtures, so counts and positions do
/// not move when the real guides are edited.

/// A long guide: a heading, then enough paragraphs that a passage well past it
/// is far below the fold, and a link to another guide.
String _longGuide({int images = 0}) {
  final b = StringBuffer('# Long guide\n\n## Early\n\n');
  // Real bundled screenshots: the doc view loads them from the app's assets.
  for (var i = 0; i < images; i++) {
    b.writeln('![](images/collection-search-filters.png)\n');
  }
  for (var i = 0; i < 30; i++) {
    b.writeln('Early filler paragraph $i.\n');
  }
  b.writeln('## Middle\n');
  for (var i = 0; i < 40; i++) {
    b.writeln('Middle paragraph $i of the long guide.\n');
  }
  b.writeln('[See the other guide](other.md)\n');
  b.writeln('## Late\n\nThe late section.\n');
  for (var i = 0; i < 30; i++) {
    b.writeln('Late filler paragraph $i.\n');
  }
  return b.toString();
}

const String _dances = '''
# Dances

Intro text before any section about swing.

## Write figures

A neighbour balance and swing counts as one figure. Then SWING again,
and a partner swing.

## Repeated

A swing here.

## Repeated

And a swing there.

## Café corner

Meet at the café, or the CAFE.

## Quiet

Nothing to see.
''';

const String _other = '''
# Programs & matrix

## Kinds of slots

A slot holds a dance.

## Programs

A program has a slot for each dance. [Long](long.md#late)
''';

const String _glossary = '''
# App terms

## Slot

One place in a program.

## Swing

A turn with a partner.
''';

const Map<String, String> _fixtureDocs = {
  'README.md': '# Hub\n\n[Long](long.md) [Dances](dances.md)\n',
  'dances.md': _dances,
  'long.md': '',
  'other.md': _other,
  'glossary.md': _glossary,
};

/// An asset bundle holding only [docs], under the guides' asset directory,
/// with a manifest listing them.
class _GuideBundle extends AssetBundle {
  _GuideBundle(this.docs, {this.broken = const {}, this.failOnce = const {}});

  final Map<String, String> docs;

  /// Guides listed in the manifest whose read fails.
  final Set<String> broken;

  /// Guides whose first read fails and later reads succeed.
  final Set<String> failOnce;
  final Set<String> _failed = {};

  static const _dir = 'assets/docs/user/';

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      final manifest = <String, Object>{
        for (final id in {...docs.keys, ...broken})
          '$_dir$id': [
            {'asset': '$_dir$id'},
          ],
      };
      return const StandardMessageCodec().encodeMessage(manifest)!;
    }
    final id = key.replaceFirst(_dir, '');
    if (broken.contains(id)) throw FlutterError('Unreadable fixture $key');
    if (failOnce.contains(id) && _failed.add(id)) {
      throw FlutterError('Fixture $key fails its first read');
    }
    final doc = docs[id];
    if (doc == null) throw FlutterError('No fixture for $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(doc)));
  }
}

Map<String, String> _docsWith({int images = 0}) => {
  ..._fixtureDocs,
  'long.md': _longGuide(images: images),
};

Map<String, String> get _docs => _docsWith();

Future<void> _pumpGuide(
  WidgetTester tester, {
  String initialDoc = 'dances.md',
  double textScale = 1,
  int images = 0,
  Set<String> broken = const {},
  Set<String> failOnce = const {},
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: tester.view.physicalSize / tester.view.devicePixelRatio,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: Column(
            children: [
              // Something outside the guide that can hold the focus, as the
              // app's navigation can.
              Focus(focusNode: _outside, child: const SizedBox(height: 1)),
              Expanded(
                child: UserGuideScreen(
                  bundle: _GuideBundle(
                    _docsWith(images: images),
                    broken: broken,
                    failOnce: failOnce,
                  ),
                  initialDoc: initialDoc,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await pumpUntilFound(tester, find.byType(Markdown));
  await tester.pumpAndSettle();
}

String _title(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('user-guide-title'))).data!;

final Finder _findButton = find.byKey(const ValueKey('user-guide-find-button'));
final Finder _findField = find.byKey(const ValueKey('user-guide-find-field'));
final Finder _count = find.byKey(const ValueKey('user-guide-find-count'));

String _countText(WidgetTester tester) => tester.widget<Text>(_count).data!;

Future<void> _openFind(WidgetTester tester) async {
  await tester.tap(_findButton);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_findField, text);
  await tester.pumpAndSettle();
}

Future<void> _allGuides(WidgetTester tester) async {
  await tester.tap(find.text('All guides'));
  await pumpUntil(
    tester,
    () => _count.evaluate().isNotEmpty,
    description: 'the All guides count line',
  );
  await tester.pumpAndSettle();
}

ScrollController _scroll(WidgetTester tester) => tester
    .widget<SingleChildScrollView>(
      find.descendant(
        of: find.byType(UserGuideDocView),
        matching: find.byType(SingleChildScrollView),
      ),
    )
    .controller!;

void _tapLink(WidgetTester tester, String href) {
  tester.widget<Markdown>(find.byType(Markdown)).onTapLink!('link', href, '');
}

/// Whether the text [text] is drawn within the guide's visible area.
bool _onScreen(WidgetTester tester, String text) {
  final finder = find.text(text);
  if (finder.evaluate().isEmpty) return false;
  final view = tester.getRect(find.byType(UserGuideDocView));
  final rect = tester.getRect(finder);
  return rect.top >= view.top - 1 && rect.bottom <= view.bottom + 1;
}

/// Every section snippet on screen shows the whole of [query] (ASCII, as the
/// fixtures are), not an ellipsis in its place.
void expectSnippetsShowTheirMatch(WidgetTester tester, String query) {
  final snippets = find.byWidgetPredicate(
    (w) => w is Text && '${w.key}'.contains('user-guide-find-snippet-'),
  );
  expect(snippets, findsWidgets);
  for (final element in snippets.evaluate()) {
    final span = (element.widget as Text).textSpan! as TextSpan;
    final text = span.toPlainText();
    final start = text.toLowerCase().indexOf(query.toLowerCase());
    expect(start, isNonNegative, reason: text);
    final end = start + query.length;
    final paragraph = element.renderObject! as RenderParagraph;
    // The last character drawn before the ellipsis, or the end.
    final lastShown = paragraph
        .getPositionForOffset(
          Offset(paragraph.size.width, paragraph.size.height - 1),
        )
        .offset;
    expect(end, lessThanOrEqualTo(lastShown), reason: text);
  }
}

void main() {
  group('GuideOutline and matching', () {
    test('splits a guide into sections with the doc view\'s slugs', () {
      final outline = GuideOutline.parse(_dances);
      expect(
        outline.sections.map((s) => (s.heading, s.slug, s.level)).toList(),
        [
          ('Dances', 'dances', 1),
          ('Write figures', 'write-figures', 2),
          ('Repeated', 'repeated', 2),
          ('Repeated', 'repeated-1', 2),
          ('Café corner', 'café-corner', 2),
          ('Quiet', 'quiet', 2),
        ],
      );
    });

    test('a known term gives its sections and counts, case ignored', () {
      final hits = findInGuide(GuideOutline.parse(_dances), 'swing');
      expect(hits.map((h) => (h.section.slug, h.count)).toList(), [
        ('dances', 1),
        ('write-figures', 3),
        ('repeated', 1),
        ('repeated-1', 1),
      ]);
      final first = hits[1];
      expect(
        first.snippet.substring(first.match.start, first.match.end),
        'swing',
      );
    });

    test('accents and case are ignored both ways', () {
      final outline = GuideOutline.parse(_dances);
      for (final query in ['cafe', 'CAFÉ', 'Café', 'cafe\u0301']) {
        final hits = findInGuide(outline, query);
        expect(hits.map((h) => (h.section.slug, h.count)), [
          ('café-corner', 3),
        ], reason: query);
      }
    });

    test('words split across lines still match', () {
      final hits = findInGuide(
        GuideOutline.parse(_dances),
        'SWING  again, and',
      );
      expect(hits.single.section.slug, 'write-figures');
    });

    test('a snippet at the end of its section has no trailing space', () {
      final hit = findInGuide(GuideOutline.parse(_dances), 'to see').single;
      expect(hit.snippet, 'Quiet Nothing to see.');
      expect(hit.snippet.substring(hit.match.start, hit.match.end), 'to see');
    });

    test('raw HTML in a guide (comments, markers) is not searched', () {
      final outline = GuideOutline.parse(
        '# Guide\n\n## Section\n\n<!-- maintainer note: hidden -->\n\n'
        'Shown text.\n',
      );
      expect(findInGuide(outline, 'maintainer'), isEmpty);
      expect(findInGuide(outline, 'shown'), hasLength(1));
    });

    test('no match, and blank input, find nothing', () {
      final outline = GuideOutline.parse(_dances);
      expect(findInGuide(outline, 'contra'), isEmpty);
      expect(findInGuide(outline, '   '), isEmpty);
    });

    test('heading search reads headings only, open guide first', () {
      final index = <GuideIndexEntry>[
        (
          docId: 'glossary.md',
          title: 'App terms',
          outline: GuideOutline.parse(_glossary),
        ),
        (
          docId: 'other.md',
          title: 'Programs & matrix',
          outline: GuideOutline.parse(_other),
        ),
      ];
      final hits = findHeadings(index, 'slot', currentDocId: 'other.md');
      expect(hits.map((h) => (h.section.heading, h.guideTitle)).toList(), [
        ('Kinds of slots', 'Programs & matrix'),
        ('Slot', 'App terms'),
      ]);
      // "A slot holds a dance." is text, not a heading.
      expect(findHeadings(index, 'holds', currentDocId: 'other.md'), isEmpty);
    });
  });

  group('Find in this guide', () {
    setUp(rootBundle.clear);

    testWidgets('the Find button opens Find with the focus in its field', (
      tester,
    ) async {
      await _pumpGuide(tester);
      await _openFind(tester);

      final field = tester.widget<TextField>(_findField);
      expect(field.focusNode!.hasFocus, isTrue);
      expect(find.text('This guide'), findsOneWidget);
      expect(find.text('All guides'), findsOneWidget);
    });

    testWidgets('a known term lists its sections with counts', (tester) async {
      await _pumpGuide(tester);
      await _openFind(tester);
      await _type(tester, 'swing');

      expect(_countText(tester), '6 matches in 4 sections');
      final row = find.byKey(
        const ValueKey('user-guide-find-section-write-figures'),
      );
      expect(
        find.descendant(of: row, matching: find.text('Write figures')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('3 matches')),
        findsOneWidget,
      );
      // Both repeated headings are their own rows.
      expect(
        find.byKey(const ValueKey('user-guide-find-section-repeated-1')),
        findsOneWidget,
      );
    });

    testWidgets('the count is announced once typing pauses, not per key', (
      tester,
    ) async {
      final announced = recordAnnouncements();
      await _pumpGuide(tester);
      await _openFind(tester);

      // Typed a letter at a time, faster than the pause: nothing yet.
      for (final text in ['s', 'sw', 'swi', 'swin', 'swing']) {
        await tester.enterText(_findField, text);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(announced, isEmpty);
      await tester.pump(announceDelay - const Duration(milliseconds: 201));
      expect(announced, isEmpty);

      // The pause: one announcement, of the count on screen.
      await tester.pump(const Duration(milliseconds: 2));
      expect(announced, ['6 matches in 4 sections']);

      // Switching tabs announces that tab's count once its headings are read
      // and the same pause has passed.
      await _allGuides(tester);
      await tester.pump(announceDelay);
      expect(announced, hasLength(2));
      expect(announced.last, '1 heading matches');
    });

    testWidgets('choosing a result announces where it went', (tester) async {
      final announced = recordAnnouncements();
      await _pumpGuide(tester, initialDoc: 'long.md');
      await _openFind(tester);
      await _type(tester, 'late section');
      await tester.tap(
        find.byKey(const ValueKey('user-guide-find-section-late')),
      );
      await tester.pumpAndSettle();
      expect(announced, contains('Late, Long guide'));
    });

    testWidgets('one match reads in the singular; no match says so', (
      tester,
    ) async {
      await _pumpGuide(tester);
      await _openFind(tester);
      await _type(tester, 'partner swing');
      expect(_countText(tester), '1 match in 1 section');
      await _type(tester, 'contra');
      expect(_countText(tester), 'No matches in this guide');
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('choosing a section closes Find and scrolls to it', (
      tester,
    ) async {
      await _pumpGuide(tester, initialDoc: 'long.md');
      await _openFind(tester);
      await _type(tester, 'late section');
      await tester.tap(
        find.byKey(const ValueKey('user-guide-find-section-late')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('user-guide-find')), findsNothing);
      expect(_scroll(tester).offset, greaterThan(0));
      expect(_onScreen(tester, 'The late section.'), isTrue);
    });

    testWidgets('Esc closes Find and returns the focus to the Find button', (
      tester,
    ) async {
      await _pumpGuide(tester);
      await _openFind(tester);
      await _type(tester, 'swing');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('user-guide-find')), findsNothing);
      expect(find.byType(Markdown), findsOneWidget);
      final button = tester.widget<IconButton>(_findButton);
      expect(button.focusNode!.hasFocus, isTrue);
    });

    testWidgets('closing Find keeps the reader where they were', (
      tester,
    ) async {
      await _pumpGuide(tester, initialDoc: 'long.md');
      _scroll(tester).jumpTo(1500);
      await tester.pumpAndSettle();
      await _openFind(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_scroll(tester).offset, 1500);
    });
  });

  group('All guides', () {
    setUp(rootBundle.clear);

    testWidgets('lists matching headings, one row each, with the guide name', (
      tester,
    ) async {
      await _pumpGuide(tester, initialDoc: 'other.md');
      await _openFind(tester);
      await _type(tester, 'slot');
      await _allGuides(tester);

      expect(_countText(tester), '2 headings match');
      final kinds = find.byKey(
        const ValueKey('user-guide-find-heading-other.md#kinds-of-slots'),
      );
      final slot = find.byKey(
        const ValueKey('user-guide-find-heading-glossary.md#slot'),
      );
      expect(
        find.descendant(of: kinds, matching: find.text('Programs & matrix')),
        findsOneWidget,
      );
      // A glossary term is an ordinary row under App terms.
      expect(
        find.descendant(of: slot, matching: find.text('App terms')),
        findsOneWidget,
      );
      expect(tester.getTopLeft(kinds).dy, lessThan(tester.getTopLeft(slot).dy));
      expect(find.byType(ListTile), findsNWidgets(2));
    });

    testWidgets('choosing a heading opens it as a new Back entry, and Back '
        'returns to the guide and the Find', (tester) async {
      await _pumpGuide(tester, initialDoc: 'other.md');
      await _openFind(tester);
      await _type(tester, 'slot');
      await _allGuides(tester);
      await tester.tap(
        find.byKey(const ValueKey('user-guide-find-heading-glossary.md#slot')),
      );
      await pumpUntil(
        tester,
        () => _title(tester) == 'App terms',
        description: 'the App terms guide',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('user-guide-find')), findsNothing);

      // System back (a mouse's Back button), with the keyboard focus outside
      // the guide, as on the navigation rail: the field's autofocus alone
      // would leave it there.
      _outside.requestFocus();
      await tester.pump();
      await tester.binding.handlePopRoute();
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'back to Programs & matrix',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('user-guide-find')), findsOneWidget);
      expect(tester.widget<TextField>(_findField).controller!.text, 'slot');
      expect(tester.widget<TextField>(_findField).focusNode!.hasFocus, isTrue);
      expect(_countText(tester), '2 headings match');
    });

    testWidgets('no heading matches offers to search this guide\'s text', (
      tester,
    ) async {
      await _pumpGuide(tester);
      await _openFind(tester);
      await _type(tester, 'balance and swing');
      await _allGuides(tester);

      expect(_countText(tester), 'No headings match');
      final row = find.byKey(const ValueKey('user-guide-find-search-text'));
      expect(find.byType(ListTile), findsOneWidget);
      expect(
        find.descendant(
          of: row,
          matching: find.text('Search the text of this guide'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: row, matching: find.text('Dances')),
        findsOneWidget,
      );

      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(_countText(tester), '1 match in 1 section');
      expect(
        tester.widget<TextField>(_findField).controller!.text,
        'balance and swing',
      );
    });
  });

  group('Names and failures', () {
    setUp(rootBundle.clear);

    testWidgets('the hub goes by its header name inside Find', (tester) async {
      await _pumpGuide(tester, initialDoc: 'README.md');
      expect(_title(tester), 'User guide');
      await _openFind(tester);
      await _type(tester, 'no such heading');
      await _allGuides(tester);
      final row = find.byKey(const ValueKey('user-guide-find-search-text'));
      expect(
        find.descendant(of: row, matching: find.text('User guide')),
        findsOneWidget,
      );
    });

    testWidgets('headings that cannot be read say so, not "no match"', (
      tester,
    ) async {
      await _pumpGuide(tester, broken: {'broken.md'});
      await _openFind(tester);
      await _type(tester, 'slot');
      await _allGuides(tester);
      expect(_countText(tester), "Couldn't load the user guide. Try again.");
      expect(find.text('No headings match'), findsNothing);
      expect(
        find.byKey(const ValueKey('user-guide-find-search-text')),
        findsOneWidget,
      );
    });

    testWidgets('after a failed headings read, the next search tries again', (
      tester,
    ) async {
      await _pumpGuide(tester, failOnce: {'glossary.md'});
      await _openFind(tester);
      await _type(tester, 'slot');
      await _allGuides(tester);
      expect(_countText(tester), "Couldn't load the user guide. Try again.");

      // Find stays open; the reader types again.
      await tester.enterText(_findField, 'slots');
      await pumpUntil(
        tester,
        () => _countText(tester) == '1 heading matches',
        description: 'the headings read again',
      );
      await _type(tester, 'slot');
      expect(_countText(tester), '2 headings match');
    });

    /// The guide on a page of its own, as About pushes it, with the keyboard
    /// focus on its Back button inside the loaded guide; with [overPerform],
    /// that page is pushed over a route named as Perform's is, in an app that
    /// watches its routes as the real one does.
    Future<int Function()> pumpPushedGuide(
      WidgetTester tester, {
      required bool overPerform,
    }) async {
      var appSearches = 0;
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          navigatorObservers: [PerformRouteObserver()],
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          shortcuts: {
            ...WidgetsApp.defaultShortcuts,
            const SingleActivator(LogicalKeyboardKey.keyF, control: true):
                const FocusSearchIntent(),
          },
          actions: {
            ...WidgetsApp.defaultActions,
            FocusSearchIntent: CallbackAction<FocusSearchIntent>(
              onInvoke: (_) => appSearches++,
            ),
          },
          home: const Scaffold(body: Text('home')),
        ),
      );
      if (overPerform) {
        unawaited(
          navigator.currentState!.push(
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: performRouteName),
              builder: (_) => const Scaffold(body: Text('performing')),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: UserGuideScreen(
                bundle: _GuideBundle(_docs),
                initialDoc: 'dances.md',
              ),
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.byType(Markdown));
      await tester.pumpAndSettle();
      _tapLink(tester, 'other.md');
      await tester.pumpAndSettle();
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byKey(const ValueKey('user-guide-back')),
            matching: find.byIcon(Icons.arrow_back),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      return () => appSearches;
    }

    Future<void> pressCtrlF(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    testWidgets('Ctrl-F inside a guide pushed as a page opens its Find', (
      tester,
    ) async {
      final appSearches = await pumpPushedGuide(tester, overPerform: false);
      await pressCtrlF(tester);
      expect(_findField, findsOneWidget);
      expect(appSearches(), 0);
    });

    testWidgets(
      'Ctrl-F inside a guide pushed over Perform does nothing, as the '
      "app's own action does nothing there",
      (tester) async {
        final appSearches = await pumpPushedGuide(tester, overPerform: true);
        await pressCtrlF(tester);
        expect(_findField, findsNothing);
        expect(appSearches(), 0);
      },
    );

    testWidgets('Ctrl-F inside a guide that failed to load reaches the '
        "app's own search", (tester) async {
      var appSearches = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          shortcuts: {
            ...WidgetsApp.defaultShortcuts,
            const SingleActivator(LogicalKeyboardKey.keyF, control: true):
                const FocusSearchIntent(),
          },
          actions: {
            ...WidgetsApp.defaultActions,
            FocusSearchIntent: CallbackAction<FocusSearchIntent>(
              onInvoke: (_) => appSearches++,
            ),
          },
          home: Scaffold(
            body: UserGuideScreen(
              bundle: _GuideBundle(_docs, broken: {'broken.md'}),
              initialDoc: 'dances.md',
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.byType(Markdown));
      await tester.pumpAndSettle();
      _tapLink(tester, 'broken.md');
      await pumpUntilFound(
        tester,
        find.byKey(const ValueKey('user-guide-open-online')),
      );
      await tester.pumpAndSettle();
      expect(_findButton, findsNothing);

      // The keyboard focus inside the guide, on its Back button.
      Focus.of(
        tester.element(
          find.descendant(
            of: find.byKey(const ValueKey('user-guide-back')),
            matching: find.byIcon(Icons.arrow_back),
          ),
        ),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(appSearches, 1);
    });
  });

  group('Back to the passage you left', () {
    setUp(rootBundle.clear);

    /// Scrolls the long guide so [paragraph] sits a little below the top of
    /// the view, well past the Middle heading.
    Future<void> scrollTo(WidgetTester tester, String paragraph) async {
      final controller = _scroll(tester);
      final view = tester.getRect(find.byType(UserGuideDocView));
      final at = tester.getRect(find.text(paragraph));
      controller.jumpTo(controller.offset + at.top - view.top - 40);
      await tester.pumpAndSettle();
      expect(_onScreen(tester, paragraph), isTrue);
    }

    const target = 'Middle paragraph 25 of the long guide.';

    testWidgets('a cross-guide link and Back return to the paragraph', (
      tester,
    ) async {
      await _pumpGuide(tester, initialDoc: 'long.md');
      await scrollTo(tester, target);

      _tapLink(tester, 'other.md');
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'the other guide',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await pumpUntil(
        tester,
        () => _title(tester) == 'Long guide',
        description: 'back to the long guide',
      );
      await tester.pumpAndSettle();
      expect(_onScreen(tester, target), isTrue);
    });

    testWidgets('twice to the same guide by two routes, each Back returns', (
      tester,
    ) async {
      await _pumpGuide(tester, initialDoc: 'long.md');
      await scrollTo(tester, target);

      // Route one: a link to another guide, and its link back to the long
      // guide's Late heading: a direct anchor on new navigation wins.
      _tapLink(tester, 'other.md');
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'the other guide',
      );
      await tester.pumpAndSettle();
      _tapLink(tester, 'long.md#late');
      await pumpUntil(
        tester,
        () => _title(tester) == 'Long guide',
        description: 'the long guide again',
      );
      await tester.pumpAndSettle();
      expect(_onScreen(tester, 'The late section.'), isTrue);
      expect(_onScreen(tester, target), isFalse);

      // Route two, from this second visit: a heading from All guides.
      const second = 'Late filler paragraph 12.';
      await scrollTo(tester, second);
      await _openFind(tester);
      await _type(tester, 'kinds');
      await _allGuides(tester);
      await tester.tap(
        find.byKey(
          const ValueKey('user-guide-find-heading-other.md#kinds-of-slots'),
        ),
      );
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'the other guide by its heading',
      );
      await tester.pumpAndSettle();

      // Back: the second visit's passage, under the Find it was left from.
      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await pumpUntil(
        tester,
        () => _title(tester) == 'Long guide',
        description: 'back to the second visit',
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_onScreen(tester, second), isTrue);

      // Back twice more: the other guide, then the first visit's passage.
      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'the other guide again',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await pumpUntil(
        tester,
        () => _title(tester) == 'Long guide',
        description: 'back to the first visit',
      );
      await tester.pumpAndSettle();
      expect(_onScreen(tester, target), isTrue);
    });

    testWidgets('the passage stays on screen while screenshots above it '
        'lay out late', (tester) async {
      // Screenshots above the passage decode after the guide's first layout
      // and push the text down by hundreds of pixels each. A restore that
      // only ran once, on the first frame, would leave the passage below the
      // fold.
      bool imagesDrawn() {
        final images = tester.renderObjectList<RenderImage>(
          find.byType(RawImage),
        );
        return images.length == 4 && images.every((i) => i.image != null);
      }

      await _pumpGuide(tester, initialDoc: 'long.md', images: 4);
      await pumpUntil(tester, imagesDrawn, description: 'the screenshots');
      await tester.pumpAndSettle();
      await scrollTo(tester, target);

      _tapLink(tester, 'other.md');
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'the other guide',
      );
      await tester.pumpAndSettle();
      // Coming back must decode them again.
      imageCache
        ..clear()
        ..clearLiveImages();

      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await pumpUntil(
        tester,
        () => _title(tester) == 'Long guide',
        description: 'back to the long guide',
      );
      await tester.pump();
      expect(imagesDrawn(), isFalse, reason: 'the screenshots lay out late');
      await pumpUntil(tester, imagesDrawn, description: 'the screenshots');
      await tester.pumpAndSettle();
      expect(_onScreen(tester, target), isTrue);
    });

    testWidgets('with larger text and another width, Back lands on the '
        'heading', (tester) async {
      Future<void> pumpAt(double scale) async {
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: UserGuideScreen(
                    key: const ValueKey('guide'),
                    bundle: _bundle,
                    initialDoc: 'long.md',
                  ),
                ),
              ),
            ),
          ),
        );
      }

      _bundle = _GuideBundle(_docs);
      await pumpAt(1);
      await pumpUntilFound(tester, find.byType(Markdown));
      await tester.pumpAndSettle();
      await scrollTo(tester, target);
      _tapLink(tester, 'other.md');
      await pumpUntil(
        tester,
        () => _title(tester) == 'Programs & matrix',
        description: 'the other guide',
      );
      await tester.pumpAndSettle();

      // Text doubles and the window narrows while the other guide is open.
      tester.view.physicalSize = Size(
        tester.view.physicalSize.width * 0.7,
        tester.view.physicalSize.height,
      );
      addTearDown(tester.view.resetPhysicalSize);
      await pumpAt(2);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await pumpUntil(
        tester,
        () => _title(tester) == 'Long guide',
        description: 'back to the long guide',
      );
      await tester.pumpAndSettle();
      final view = tester.getRect(find.byType(UserGuideDocView));
      final heading = tester.getRect(find.text('Middle'));
      // At the top of the view, below only the page's own padding.
      expect(heading.top, inInclusiveRange(view.top, view.top + 17));
    });
  });

  group('Large text on a narrow phone', () {
    setUp(rootBundle.clear);

    testWidgets('tabs, rows and the count line wrap, with 48 dp targets', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Real glyph widths: the default test font would misjudge what fits.
      await loadBundledFonts(tester);
      await _pumpGuide(tester, initialDoc: 'long.md', textScale: 2);
      await _openFind(tester);
      // A match well into its line: "…of the long guide." at the end.
      await _type(tester, 'long guide');
      expect(tester.takeException(), isNull);

      expectSnippetsShowTheirMatch(tester, 'long guide');

      for (final tab in ['This guide', 'All guides']) {
        final text = find.text(tab);
        expect(tester.getSize(text).width, lessThanOrEqualTo(180));
        // The whole tab is the target, not just its label.
        final target = find.ancestor(of: text, matching: find.byType(InkWell));
        expect(tester.getSize(target.first).height, greaterThanOrEqualTo(48));
      }
      for (final tile in tester.widgetList<ListTile>(find.byType(ListTile))) {
        expect(
          tester.getSize(find.byWidget(tile)).height,
          greaterThanOrEqualTo(48),
        );
      }
      expect(tester.getSize(_findButton).height, greaterThanOrEqualTo(48));

      await _type(tester, 'balance and swing');
      await _allGuides(tester);
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('user-guide-find-search-text')))
            .height,
        greaterThanOrEqualTo(48),
      );
    });
  });

  group('Snippets at ordinary text size', () {
    setUp(rootBundle.clear);

    testWidgets('a long match on a narrow phone is not cut off', (
      tester,
    ) async {
      await loadBundledFonts(tester);
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pumpGuide(tester);
      await _openFind(tester);
      await _type(tester, 'balance and swing counts as one figure');
      expectSnippetsShowTheirMatch(
        tester,
        'balance and swing counts as one figure',
      );
    });
  });
}

late _GuideBundle _bundle;

/// A focus outside the guide, for tests of where the focus goes.
final FocusNode _outside = FocusNode(debugLabel: 'outside the guide');
