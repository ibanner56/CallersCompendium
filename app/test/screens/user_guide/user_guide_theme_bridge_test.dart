import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/screens/user_guide/user_guide_doc_view.dart';
import 'package:compendium_app/src/theme/app_theme.dart';

import '../../support/l10n_harness.dart';

/// The colour the guide paints [needle] in: the style of the text span that
/// holds it, merged down from the root of the selectable paragraph it sits in.
Color? _paintedColor(WidgetTester tester, String needle) {
  final editables = tester.allRenderObjects
      .whereType<RenderEditable>()
      .where((r) => r.text?.toPlainText().contains(needle) ?? false)
      .toList();
  expect(editables, hasLength(1), reason: 'one paragraph holds "$needle"');
  Color? found;
  void walk(InlineSpan span, TextStyle inherited) {
    final style = inherited.merge(span.style);
    if (span is TextSpan) {
      if (span.text?.contains(needle) ?? false) found ??= style.color;
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child, style);
      }
    }
  }

  walk(editables.single.text!, const TextStyle());
  return found;
}

void main() {
  // See user_guide_screen_test.dart: the cached-synchronous bundle path stalls
  // the guide's FutureBuilders on every test after the first.
  setUp(rootBundle.clear);

  // flutter_markdown_plus reads Flutter's SDK Material theme, which the app's
  // material_ui MaterialApp does not provide; the doc view bridges the app's
  // theme onto it (#2702). Without the bridge the package falls back to a
  // light SDK theme, and dark-theme guide text turns near-black on a dark page.
  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
    ('high contrast', AppTheme.highContrast),
  ]) {
    testWidgets('guide body text uses the app $name theme onSurface', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: UserGuideDocView(
              docId: 'x.md',
              data: '# Heading\n\nGuide body paragraph.',
              onTapLink: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        _paintedColor(tester, 'Guide body paragraph.'),
        theme.colorScheme.onSurface,
      );
    });
  }
  // The SDK SelectableText that flutter_markdown_plus builds labels its
  // selection toolbar from the SDK MaterialLocalizations (and, on iOS and
  // macOS, the SDK CupertinoLocalizations). The toolbar is built in the root
  // overlay, outside the bridge, so the app installs those at its root
  // (appLocalizationsDelegates, which testLocalizationsDelegates mirrors);
  // without them, opening it throws (#2702).
  testWidgets('guide body text opens its selection toolbar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: UserGuideDocView(
            docId: 'x.md',
            data: '# Heading\n\nGuide body paragraph.',
            onTapLink: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final paragraph = find.byWidgetPredicate(
      (w) =>
          w is EditableText &&
          w.controller.text.contains('Guide body paragraph.'),
    );
    expect(paragraph, findsOneWidget);
    await tester.longPress(paragraph);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Copy'), findsOneWidget);
  }, variant: TargetPlatformVariant.all());
}
