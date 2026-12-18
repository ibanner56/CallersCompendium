// Guide links (#3118, audit F5; maintainer: option A): the theme's primary
// colour with an underline, at least 4.5:1 on each background the guide draws
// text on, in every shipped theme. The package default was #2196F3 with no
// underline, 2.89:1 on the light page.
import 'package:flutter/rendering.dart' show RenderEditable;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_doc_view.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/wcag.dart';

import '../../support/l10n_harness.dart';

/// The merged style of the span that paints [needle] in the guide's one
/// selectable paragraph holding it.
TextStyle? _paintedStyle(WidgetTester tester, String needle) {
  final editables = tester.allRenderObjects
      .whereType<RenderEditable>()
      .where((r) => r.text?.toPlainText().contains(needle) ?? false)
      .toList();
  expect(editables, hasLength(1), reason: 'one paragraph holds "$needle"');
  TextStyle? found;
  void walk(InlineSpan span, TextStyle inherited) {
    final style = inherited.merge(span.style);
    if (span is TextSpan) {
      if (span.text?.contains(needle) ?? false) found ??= style;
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

  testWidgets('a guide link is primary, underlined and at least 4.5:1 on the '
      'page and in a quote, in every theme', (tester) async {
    final failures = <String>[];
    var themes = 0;
    for (final s in AppThemeSelection.values) {
      if (s.scheme == null) continue;
      themes++;
      final theme = s.isHighContrast
          ? AppTheme.highContrast
          : AppTheme.fromScheme(s.scheme!);
      final scheme = theme.colorScheme;
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(s),
          theme: theme,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: UserGuideDocView(
              docId: 'x.md',
              data:
                  'See [page link](other.md) here.\n\n'
                  '> Quoted, with [quote link](more.md).',
              onTapLink: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The page is the scaffold's background; a quote sits on its own
      // container fill.
      final page = theme.scaffoldBackgroundColor;
      final quote = Color.alphaBlend(scheme.surfaceContainerHighest, page);
      for (final (needle, background, where) in [
        ('page link', page, 'page'),
        ('quote link', quote, 'quote'),
      ]) {
        final style = _paintedStyle(tester, needle);
        final color = style?.color;
        if (color != scheme.primary) {
          failures.add('${s.name} $where: colour $color, not primary');
        }
        if (!(style?.decoration?.contains(TextDecoration.underline) ??
            false)) {
          failures.add('${s.name} $where: not underlined');
        }
        if (color != null) {
          final ratio = Wcag.contrastRatio(
            Color.alphaBlend(color, background),
            background,
          );
          if (ratio < Wcag.aaText) {
            failures.add(
              '${s.name} $where: ${ratio.toStringAsFixed(2)}:1 < 4.5:1',
            );
          }
        }
      }
    }
    expect(themes, 34, reason: 'every pinned theme');
    expect(failures, isEmpty);
  });
}
