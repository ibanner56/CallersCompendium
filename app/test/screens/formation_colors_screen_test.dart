// The Formation colours settings screen previews each formation as its dance
// rows show it (ROW-1, 2026-12-18 decision sheet): the row's leading circle,
// filled with the user's colour and ringed, or plain where the user has not
// customised the formation (#3095: rows show no family default).
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/formation_colors_controller.dart';
import 'package:compendium_app/src/data/formation_colors_scope.dart';
import 'package:compendium_app/src/models/dance_list_entry.dart';
import 'package:compendium_app/src/screens/formation_colors_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';
import 'package:compendium_app/src/widgets/formation_color_badge.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';
import '../support/test_repositories.dart';

const _yellow = Color(0xFFFFEB3B);
const _navy = Color(0xFF1A237E);

/// The customised formation in every test, and one left alone.
const _custom = FormationShape.becketCw;
const _plain = FormationShape.dupleImproper;

Future<FormationColorsController> _controller({Color? colour}) async {
  final repos = openTestRepositories();
  await repos.ensureMigrated();
  final controller = FormationColorsController(repos.settings);
  await controller.load();
  if (colour != null) await controller.setColor(_custom, colour);
  return controller;
}

Future<FormationColorsController> _pumpScreen(
  WidgetTester tester, {
  Color? colour = _yellow,
  ThemeData? theme,
  double textScale = 1,
}) async {
  final controller = await _controller(colour: colour);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      themeAnimationDuration: Duration.zero,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: FormationColorsScreen(controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Finder _tile(FormationShape shape) =>
    find.byKey(ValueKey('formation-color-${shape.name}'));

Finder _ring(FormationShape shape) =>
    find.byKey(ValueKey('formation-color-ring-${shape.name}'));

CircleAvatar _avatar(WidgetTester tester, FormationShape shape) =>
    tester.widget<CircleAvatar>(
      find.descendant(of: _tile(shape), matching: find.byType(CircleAvatar)),
    );

Color _edgeOf(Decoration decoration) =>
    ((decoration as BoxDecoration).border! as Border).top.color;

Map<String, ThemeData> _shippedThemes() => {
  'light': AppTheme.light,
  'dark': AppTheme.dark,
  'high contrast': AppTheme.highContrast,
  for (final s in AppThemeSelection.values)
    if (s.scheme case final scheme?) s.name: AppTheme.fromScheme(scheme),
};

void main() {
  for (final (label, colour) in [('pale', _yellow), ('dark', _navy)]) {
    testWidgets('a customised formation ($label) previews as a circle filled '
        'with its colour, its glyph readable, ringed', (tester) async {
      await _pumpScreen(tester, colour: colour);
      final avatar = _avatar(tester, _custom);
      expect(avatar.backgroundColor, colour);
      expect(
        Wcag.contrastRatio(avatar.foregroundColor!, colour),
        greaterThanOrEqualTo(Wcag.aaText),
      );
      expect(_ring(_custom), findsOneWidget);
    });
  }

  testWidgets('a formation left alone previews as the plain circle rows show, '
      'not the family default', (tester) async {
    await _pumpScreen(tester);
    final scheme = AppTheme.light.colorScheme;
    final avatar = _avatar(tester, _plain);
    expect(avatar.backgroundColor, scheme.secondaryContainer);
    expect(avatar.foregroundColor, scheme.onSecondaryContainer);
    expect(_ring(_plain), findsNothing);
    // No tinted badge anywhere on the screen: that was the old preview.
    expect(find.byType(FormationColorBadge), findsNothing);
  });

  testWidgets('the label stays plain text, never coloured', (tester) async {
    await _pumpScreen(tester);
    for (final (shape, name) in [
      (_custom, 'Becket (CW)'),
      (_plain, 'Improper'),
    ]) {
      final text = tester.widget<Text>(
        find.descendant(of: _tile(shape), matching: find.text(name)),
      );
      expect(text.style?.color, isNull, reason: name);
      expect(text.style?.backgroundColor, isNull, reason: name);
    }
  });

  testWidgets('the preview draws exactly what a dance row with the same '
      'formation colour draws', (tester) async {
    for (final colour in [_yellow, _navy]) {
      await _pumpScreen(tester, colour: colour);
      final preview = _avatar(tester, _custom);
      final previewRing = _edgeOf(
        tester.widget<DecoratedBox>(_ring(_custom)).decoration,
      );

      final controller = await _controller(colour: colour);
      final now = DateTime.utc(2026, 1, 1);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          home: Scaffold(
            body: FormationColorsScope(
              controller: controller,
              child: DanceListTile(
                entry: DanceListEntry(
                  dance: Dance(
                    id: 'd1',
                    title: 'A dance',
                    form: DanceForm.contra,
                    formation: const Formation(_custom),
                    createdAt: now,
                    updatedAt: now,
                  ),
                  authorNames: const [],
                  tagNames: const [],
                  listCustomFields: const [],
                  callCounts: const DanceCallCounts(all: 0, performed: 0),
                ),
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final row = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      final rowRing = _edgeOf(
        tester
            .widget<DecoratedBox>(
              find.byKey(const ValueKey('formation-ring-d1')),
            )
            .decoration,
      );
      expect(preview.backgroundColor, row.backgroundColor);
      expect(preview.foregroundColor, row.foregroundColor);
      expect(preview.radius, row.radius);
      expect(previewRing, rowRing);
    }
  });

  testWidgets('the preview\'s ring reads at 3:1 and its glyph at 4.5:1 on the '
      'screen, plain, focused or hovered, in every shipped theme', (
    tester,
  ) async {
    for (final MapEntry(key: name, value: theme) in _shippedThemes().entries) {
      await _pumpScreen(tester, theme: theme);
      final ring = _edgeOf(
        tester.widget<DecoratedBox>(_ring(_custom)).decoration,
      );
      for (final ground in [
        theme.scaffoldBackgroundColor,
        theme.colorScheme.surface,
      ]) {
        for (final background in [
          ground,
          Color.alphaBlend(theme.focusColor, ground),
          Color.alphaBlend(theme.hoverColor, ground),
        ]) {
          expect(
            Wcag.contrastRatio(ring, background),
            greaterThanOrEqualTo(Wcag.aaNonText),
            reason: '$name ring',
          );
        }
      }
      for (final shape in [_custom, _plain]) {
        final avatar = _avatar(tester, shape);
        expect(
          Wcag.contrastRatio(avatar.foregroundColor!, avatar.backgroundColor!),
          greaterThanOrEqualTo(Wcag.aaNonText),
          reason: '$name ${shape.name} glyph',
        );
      }
    }
  });

  testWidgets('2× text at 360 dp: nothing overflows or is cut short, and '
      'every row and reset button keeps a 48 dp target', (tester) async {
    await loadBundledFonts(tester);
    await setScreenSize(tester, const Size(360, 780));
    final controller = await _pumpScreen(tester, textScale: 2);
    for (final shape in FormationShape.values) {
      await controller.setColor(shape, _yellow);
    }
    await tester.pumpAndSettle();
    final list = find.byType(Scrollable).first;
    for (final shape in FormationShape.values) {
      await tester.scrollUntilVisible(_tile(shape), 200, scrollable: list);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: shape.name);
      final tile = tester.getSize(_tile(shape));
      expect(tile.height, greaterThanOrEqualTo(48), reason: shape.name);
      final reset = tester.getSize(
        find.byKey(ValueKey('formation-color-reset-${shape.name}')),
      );
      expect(reset.width, greaterThanOrEqualTo(48), reason: shape.name);
      expect(reset.height, greaterThanOrEqualTo(48), reason: shape.name);
      expect(tester.getSize(_ring(shape)).height, 40, reason: shape.name);
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.descendant(of: _tile(shape), matching: find.byType(RichText)),
      )) {
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: '${shape.name}: ${paragraph.text.toPlainText()}',
        );
      }
    }
  });
}
