import 'dart:convert' show utf8;
import 'dart:io';

import 'package:compendium_app/src/screens/user_guide/user_guide_doc_view.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_docs.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_keyboard_passages.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_screen.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_search.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/l10n_harness.dart';
import '../../support/pump_until.dart';

const _open = '<!-- keyboard -->';
const _close = '<!-- /keyboard -->';

String _phone(String data) => guideTextFor(data, showKeyboard: false);
String _full(String data) => guideTextFor(data, showKeyboard: true);

/// Keys no on-screen keyboard has: see `_KEYBOARD_ONLY_KEY` in
/// `tools/ci/sync_user_docs.py`, which runs the same pattern for a
/// Markdown-only change, as that skips this suite. Its test fails if the two
/// patterns differ.
final _keyboardOnlyKey = RegExp(
  r'\b(?:Ctrl|Control|Cmd|Command|Alt|Option|Shift)[-+]'
  r'(?:Ctrl|Control|Cmd|Command|Alt|Option|Shift|Enter|Return|Tab|Space|Esc'
  r'|Escape|Delete|Backspace|Home|End|Page|Up|Down|Left|Right|F?[0-9]{1,2}'
  r'|[A-Za-z])(?!\w)'
  r'|\b(?:Ctrl|Control|Cmd|Command|Alt|Option|Shift)[-+][,./;=\[\]\\↑↓←→+-]'
  r'|[⌘⌥⌃⎋]'
  r'|\bF(?:[1-9]|1[0-9]|2[0-4])\b'
  r'|\*\*(?:Esc|Escape|Tab)\*\*'
  r'|\b(?:[Pp]ress(?:es|ed|ing)?|[Ww]ith)\s+(?:Esc|Escape|Tab)\b',
);

final Map<String, String> _fixture = {
  'README.md':
      '# Hub\n\n'
      'Choose Find$_open, or press Ctrl-F$_close.\n\n'
      '$_open\n\n## Shortcuts\n\nPress Ctrl-K anywhere.\n\n$_close\n\n'
      '## After\n\nThe tail.\n',
  // Long either side of its middle heading, with a keyboard passage above it.
  'long.md':
      '# Long\n\n$_open\n\n## Keys\n\nPress Ctrl-K.\n\n$_close\n\n'
      '${'A paragraph before the middle.\n\n' * 60}'
      '## Middle\n\n'
      '${'A paragraph after the middle.\n\n' * 60}',
  // A section a phone leaves out, long enough to be read well inside it.
  'inside.md':
      '# Inside\n\n${'Opening words.\n\n' * 20}'
      '## Before\n\n${'Before it.\n\n' * 20}'
      '$_open\n\n## Hidden\n\n[Hub](README.md)\n\n'
      '${'Press Ctrl-K.\n\n' * 60}$_close\n\n'
      '## Later\n\n${'Later on.\n\n' * 60}',
  // A section with a long keyboard passage of its own.
  'mixed.md':
      '# Mixed\n\n${'Opening words.\n\n' * 20}'
      '## Partly\n\n$_open\n\n${'Press Ctrl-K.\n\n' * 20}$_close\n\n'
      '${'The rest of it.\n\n' * 80}',
};

class _FixtureBundle extends AssetBundle {
  static const _dir = 'assets/docs/user/';

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object>{
        for (final id in _fixture.keys)
          '$_dir$id': [
            {'asset': '$_dir$id'},
          ],
      })!;
    }
    return ByteData.sublistView(
      Uint8List.fromList(utf8.encode(_fixture[key.replaceFirst(_dir, '')]!)),
    );
  }
}

void main() {
  group('guideTextFor', () {
    test('a block goes with its marker lines on a phone, and stays '
        'without them elsewhere', () {
      const data = 'One.\n\n$_open\n\n## Keys\n\nTwo.\n\n$_close\n\nThree.\n';
      expect(_phone(data), 'One.\n\n\nThree.\n');
      expect(_full(data), 'One.\n\n\n## Keys\n\nTwo.\n\n\nThree.\n');
    });

    test('a passage inside a paragraph leaves the sentence whole', () {
      const data = 'Choose Find$_open, or press\n**Ctrl-F**$_close. Then type.';
      expect(_phone(data), 'Choose Find. Then type.');
      expect(_full(data), 'Choose Find, or press\n**Ctrl-F**. Then type.');
    });

    test('a list item goes, and the list stays one list', () {
      const data = '- one$_open\n- two$_close\n- three\n';
      expect(_phone(data), '- one\n- three\n');
      expect(_full(data), '- one\n- two\n- three\n');
    });

    test('a table row goes, and the table stays one table', () {
      const data =
          '| A | B |\n|---|---|\n| a | b $_open|\n| c | d $_close|\n| e | f |\n';
      expect(_phone(data), '| A | B |\n|---|---|\n| a | b |\n| e | f |\n');
      expect(
        _full(data),
        '| A | B |\n|---|---|\n| a | b |\n| c | d |\n| e | f |\n',
      );
    });

    test('Windows line endings and loose spacing are read the same', () {
      expect(
        _phone(
          'One.\r\n\r\n<!--keyboard-->\r\nTwo.\r\n<!-- / keyboard -->\r\nEnd.',
        ),
        'One.\r\n\r\nEnd.',
      );
    });

    test('unbalanced or nested markers show everything, and no marker', () {
      for (final data in const [
        'One.$_open Two. Three.',
        'One.$_close Two. Three.',
        'One.$_open Two.$_open Three.$_close',
        'One.$_open Two.$_open$_close$_close Three.',
        'One.$_close Two.$_open Three.',
      ]) {
        expect(guideKeyboardMarkersAreBalanced(data), isFalse, reason: data);
        expect(_phone(data), 'One. Two. Three.', reason: data);
        expect(_full(data), 'One. Two. Three.', reason: data);
      }
    });
  });

  group('every bundled guide', () {
    final raw = {
      for (final file in Directory(
        'assets/docs/user',
      ).listSync().whereType<File>())
        if (file.path.endsWith('.md'))
          file.uri.pathSegments.last: file.readAsStringSync(),
    };
    final phone = {for (final e in raw.entries) e.key: _phone(e.value)};

    test('marks its keyboard passages in pairs, and shows no comment', () {
      expect(raw.values.where((t) => t.contains(_open)), isNotEmpty);
      for (final MapEntry(key: name, value: text) in raw.entries) {
        expect(guideKeyboardMarkersAreBalanced(text), isTrue, reason: name);
        expect(phone[name], isNot(contains('<!--')), reason: name);
        expect(_full(text), isNot(contains('<!--')), reason: name);
      }
    });

    test('names no key on a phone that a phone does not have', () {
      // Positive control: the full text has them.
      expect(
        _keyboardOnlyKey.hasMatch(_full(raw['accessibility.md']!)),
        isTrue,
      );
      expect([
        for (final MapEntry(key: name, value: text) in phone.entries)
          for (final key in _keyboardOnlyKey.allMatches(text))
            '$name: ${key.group(0)}',
      ], isEmpty);
    });

    test('links, on a phone, only to headings the phone shows', () {
      final docs = UserGuideDocs.forTest(raw.keys.toSet());
      final slugs = {
        for (final MapEntry(key: name, value: text) in phone.entries)
          name: {for (final s in GuideOutline.parse(text).sections) s.slug},
      };
      final link = RegExp(r'\]\(([^)\s]+)\)');
      final dangling = <String>[];
      var checked = 0;
      for (final MapEntry(key: name, value: text) in phone.entries) {
        for (final match in link.allMatches(text)) {
          final target = docs.resolveLink(name, match.group(1)!);
          if (target case GuideInternalLink(:final docId, :final fragment?)) {
            checked++;
            if (!slugs[docId]!.contains(fragment)) {
              dangling.add('$name: ${match.group(1)}');
            }
          }
        }
      }
      expect(dangling, isEmpty);
      expect(checked, greaterThan(100));
    });

    test('has no heading on a phone with nothing under it', () {
      for (final MapEntry(key: name, value: text) in phone.entries) {
        final sections = GuideOutline.parse(text).sections;
        for (var i = 0; i < sections.length; i++) {
          final section = sections[i];
          final empty = section.text.trim() == section.heading.trim();
          final opensSubsection =
              i + 1 < sections.length && sections[i + 1].level > section.level;
          expect(
            empty && !opensSubsection,
            isFalse,
            reason: '$name: ${section.heading}',
          );
        }
      }
    });
  });

  group('the guide', () {
    /// Shows the guide in a window of [size] on a [display] of that size,
    /// unless given another.
    Future<void> pump(
      WidgetTester tester,
      Size size, {
      Size? display,
      String? initialDoc,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.display.size = display ?? size;
      addTearDown(tester.view.reset);
      addTearDown(tester.view.display.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: UserGuideScreen(
              bundle: _FixtureBundle(),
              initialDoc: initialDoc,
            ),
          ),
        ),
      );
      await pumpUntilFound(tester, find.byType(Markdown));
      await tester.pumpAndSettle();
    }

    String shown(WidgetTester tester) =>
        tester.widget<Markdown>(find.byType(Markdown)).data;

    Future<void> search(WidgetTester tester, String text) async {
      await tester.tap(find.byKey(const ValueKey('user-guide-find-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('user-guide-find-field')),
        text,
      );
      await tester.pumpAndSettle();
    }

    final hit = find.byWidgetPredicate(
      (w) => '${w.key}'.contains('user-guide-find-snippet-'),
    );

    Future<void> expectHidden(WidgetTester tester) async {
      expect(shown(tester), contains('Choose Find.'));
      expect(shown(tester), isNot(contains('Ctrl-')));
      expect(find.text('Shortcuts'), findsNothing);
      await search(tester, 'Ctrl-');
      expect(hit, findsNothing);
      // Find works: it is the passage that is gone.
      await tester.enterText(
        find.byKey(const ValueKey('user-guide-find-field')),
        'tail',
      );
      await tester.pumpAndSettle();
      expect(hit, findsWidgets);
    }

    Future<void> expectShown(WidgetTester tester) async {
      expect(shown(tester), contains('or press Ctrl-F.'));
      expect(shown(tester), isNot(contains('<!--')));
      expect(find.text('Shortcuts'), findsOneWidget);
      await search(tester, 'Ctrl-');
      expect(hit, findsNWidgets(2));
    }

    /// Folds or unfolds the device: window and display change size together.
    Future<void> foldTo(
      WidgetTester tester,
      Size size, {
      required bool showsKeyboard,
    }) async {
      tester.view.physicalSize = size;
      tester.view.display.size = size;
      await pumpUntil(
        tester,
        () =>
            find.byType(Markdown).evaluate().isNotEmpty &&
            shown(tester).contains('Ctrl-') == showsKeyboard,
        description: 'the guide with keyboard passages: $showsKeyboard',
      );
      await tester.pumpAndSettle();
    }

    /// Scrolls the guide until [pixels] past the top of its [heading].
    Future<void> scrollPast(
      WidgetTester tester,
      String heading,
      double pixels,
    ) async {
      final view = find.byType(UserGuideDocView);
      tester
          .widget<SingleChildScrollView>(
            find.descendant(
              of: view,
              matching: find.byType(SingleChildScrollView),
            ),
          )
          .controller!
          .jumpTo(
            tester.getTopLeft(find.text(heading)).dy -
                tester.getTopLeft(view).dy +
                pixels,
          );
      await tester.pumpAndSettle();
    }

    void expectAtTop(WidgetTester tester, String heading) => expect(
      tester.getTopLeft(find.text(heading)).dy,
      closeTo(tester.getTopLeft(find.byType(UserGuideDocView)).dy, 1),
    );

    const portrait = Size(400, 850);
    const tablet = Size(820, 1180);
    const phones = TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    });

    testWidgets('leaves keyboard passages out on a phone, and out of Find', (
      tester,
    ) async {
      await pump(tester, portrait);
      await expectHidden(tester);
    }, variant: phones);

    testWidgets('leaves them out on a phone on its side', (tester) async {
      await pump(tester, portrait.flipped);
      await expectHidden(tester);
    }, variant: phones);

    testWidgets('keeps them on a tablet', (tester) async {
      await pump(tester, tablet);
      await expectShown(tester);
    }, variant: phones);

    testWidgets('keeps them on a tablet split evenly between two apps', (
      tester,
    ) async {
      await pump(tester, const Size(590, 820), display: tablet);
      await expectShown(tester);
    }, variant: phones);

    testWidgets('goes by the window if the display gives no size: phone', (
      tester,
    ) async {
      await pump(tester, portrait, display: Size.zero);
      await expectHidden(tester);
    }, variant: phones);

    testWidgets('goes by the window if the display gives no size: tablet', (
      tester,
    ) async {
      await pump(tester, tablet, display: Size.zero);
      await expectShown(tester);
    }, variant: phones);

    testWidgets('follows the window if the display gives no size', (
      tester,
    ) async {
      await pump(tester, portrait, display: Size.zero);
      expect(shown(tester), isNot(contains('Ctrl-')));
      tester.view.physicalSize = tablet;
      await tester.pumpAndSettle();
      await expectShown(tester);
    }, variant: phones);

    testWidgets('keeps them on a computer, in a window as small as a phone', (
      tester,
    ) async {
      await pump(tester, portrait);
      await expectShown(tester);
    }, variant: TargetPlatformVariant.desktop());

    testWidgets('changes with the screen, as when a foldable opens', (
      tester,
    ) async {
      await pump(tester, portrait);
      expect(shown(tester), isNot(contains('Ctrl-')));
      // Find reads the guide's sections once and keeps them: they change too.
      await search(tester, 'Ctrl-');
      expect(hit, findsNothing);
      await tester.tap(find.byKey(const ValueKey('user-guide-find-button')));
      await tester.pumpAndSettle();
      await foldTo(tester, const Size(820, 900), showsKeyboard: true);
      await expectShown(tester);
    }, variant: phones);

    testWidgets('changes when the display is reported after the window', (
      tester,
    ) async {
      await pump(tester, portrait);
      tester.view.physicalSize = const Size(820, 900);
      await tester.pumpAndSettle();
      expect(shown(tester), isNot(contains('Ctrl-')));
      await foldTo(tester, const Size(820, 900), showsKeyboard: true);
      await expectShown(tester);
    }, variant: phones);

    testWidgets('keeps the reader at their section when that happens', (
      tester,
    ) async {
      await pump(tester, portrait, initialDoc: 'long.md');
      await scrollPast(tester, 'Middle', 0);
      expectAtTop(tester, 'Middle');
      await foldTo(tester, const Size(820, 900), showsKeyboard: true);
      expectAtTop(tester, 'Middle');
    }, variant: phones);

    testWidgets('from inside a passage that goes, falls back to the heading '
        'before it', (tester) async {
      await pump(tester, tablet, initialDoc: 'inside.md');
      await scrollPast(tester, 'Hidden', 900);
      await foldTo(tester, portrait, showsKeyboard: false);
      expect(find.text('Hidden'), findsNothing);
      expectAtTop(tester, 'Before');
    }, variant: phones);

    testWidgets('Back to a passage that has gone lands on the heading before '
        'it', (tester) async {
      await pump(tester, tablet, initialDoc: 'inside.md');
      await scrollPast(tester, 'Hidden', 900);
      tester.widget<Markdown>(find.byType(Markdown)).onTapLink!(
        'Hub',
        'README.md',
        '',
      );
      await tester.pumpAndSettle();
      expect(shown(tester), startsWith('# Hub'));
      await foldTo(tester, portrait, showsKeyboard: false);
      await tester.tap(find.byKey(const ValueKey('user-guide-back')));
      await tester.pumpAndSettle();
      expect(shown(tester), startsWith('# Inside'));
      expectAtTop(tester, 'Before');
    }, variant: phones);

    testWidgets('lands on the heading when the text above the reader changed, '
        'even at the same width', (tester) async {
      await pump(tester, const Size(850, 900), initialDoc: 'mixed.md');
      await scrollPast(tester, 'Partly', 1000);
      await foldTo(tester, const Size(850, 400), showsKeyboard: false);
      expectAtTop(tester, 'Partly');
    }, variant: phones);
  });
}
