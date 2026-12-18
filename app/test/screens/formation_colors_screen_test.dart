// The Formation colours settings screen previews each formation where its
// colour shows (ROW-1, 2026-12-18 decision sheet; option B, the maintainer's
// choice the same day): the dance row's leading circle, filled and ringed, and
// the label on the badge dance detail and the Perform header use. A formation
// the user has not customised shows neither (#3095); its subtitle says whether
// set lists still give it the family colour.
import 'package:compendium_core/compendium_core.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/formation_colors_controller.dart';
import 'package:compendium_app/src/data/formation_colors_scope.dart';
import 'package:compendium_app/src/data/set_list_color_coding_scope.dart';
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
  ValueNotifier<bool>? colorCoding,
}) async {
  final controller = await _controller(colour: colour);
  final coding = colorCoding ?? ValueNotifier<bool>(true);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      themeAnimationDuration: Duration.zero,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => SetListColorCodingScope(
        notifier: coding,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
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

/// The label's [Text] in [shape]'s row.
Finder _label(FormationShape shape, String name) =>
    find.descendant(of: _tile(shape), matching: find.text(name));

/// The badge round [shape]'s label, if any.
Finder _badge(FormationShape shape, String name) => find.ancestor(
  of: _label(shape, name),
  matching: find.byType(FormationColorBadge),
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
  // Each pump opens its own in-memory database on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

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
  });

  testWidgets('a customised formation\'s label sits on the badge dance '
      'detail and the Perform header show, in its colour', (tester) async {
    await _pumpScreen(tester);
    final badge = tester.widget<FormationColorBadge>(
      _badge(_custom, 'Becket (CW)'),
    );
    expect(badge.color, _yellow);
  });

  testWidgets('the reset button says it removes the colour, which is all it '
      'does: no family colour comes back on rows, detail or Perform', (
    tester,
  ) async {
    await _pumpScreen(tester);
    final reset = tester.widget<IconButton>(
      find.byKey(const ValueKey('formation-color-reset-becketCw')),
    );
    expect(reset.tooltip, 'Remove the color from Becket (CW)');
  });

  testWidgets('a formation left alone has a plain label: no badge and no '
      'coloured box behind it, and the theme\'s own text colour', (
    tester,
  ) async {
    await _pumpScreen(tester);
    final label = _label(_plain, 'Improper');
    expect(_badge(_plain, 'Improper'), findsNothing);
    for (final box in tester.widgetList<DecoratedBox>(
      find.ancestor(of: label, matching: find.byType(DecoratedBox)),
    )) {
      final decoration = box.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.color, isNull, reason: 'a fill behind the label');
      }
    }
    // Container(color:) paints with a ColoredBox; a tile colour with Ink.
    // (The screen's own background is a ColoredBox above the row, so look
    // only between the label and its row.)
    expect(
      find.ancestor(
        of: label,
        matching: find.descendant(
          of: _tile(_plain),
          matching: find.byType(ColoredBox),
        ),
      ),
      findsNothing,
      reason: 'a fill behind the label',
    );
    final tile = tester.widget<ListTile>(_tile(_plain));
    expect(tile.tileColor, isNull);
    expect(tile.selectedTileColor, isNull);
    // A badge recolours its text through DefaultTextStyle, not Text.style,
    // so read the colour the paragraph is actually drawn in.
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: label, matching: find.byType(RichText)),
    );
    // ListTile draws a title in onSurface; a badge would swap in black or
    // white, whichever reads on the fill.
    expect(paragraph.text.style?.color, AppTheme.light.colorScheme.onSurface);
  });

  for (final (on, expected) in [
    (true, 'Not customized · set lists use the family color'),
    (false, 'Not customized'),
  ]) {
    testWidgets('a formation left alone, set-list colour coding '
        '${on ? 'on' : 'off'}: the subtitle says "$expected", and follows '
        'the setting live', (tester) async {
      final coding = ValueNotifier<bool>(on);
      addTearDown(coding.dispose);
      await _pumpScreen(tester, colorCoding: coding);
      String subtitle(FormationShape shape) => tester
          .widgetList<Text>(
            find.descendant(of: _tile(shape), matching: find.byType(Text)),
          )
          .map((t) => t.data)
          .last!;
      expect(subtitle(_plain), expected);
      expect(subtitle(_custom), 'Custom color');
      coding.value = !on;
      await tester.pump();
      expect(
        subtitle(_plain),
        on
            ? 'Not customized'
            : 'Not customized · set lists use the family color',
      );
      expect(subtitle(_custom), 'Custom color');
    });
  }

  testWidgets('the preview draws exactly what a dance row with the same '
      'formation colour draws', (tester) async {
    for (final (colour, theme) in [
      for (final colour in [_yellow, _navy])
        for (final theme in [AppTheme.light, AppTheme.dark]) (colour, theme),
    ]) {
      await _pumpScreen(tester, colour: colour, theme: theme);
      final preview = _avatar(tester, _custom);
      final previewRing = _edgeOf(
        tester.widget<DecoratedBox>(_ring(_custom)).decoration,
      );

      final controller = await _controller(colour: colour);
      final now = DateTime.utc(2026, 1, 1);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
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

  testWidgets('the preview\'s ring reads at 3:1, and its glyph and the '
      'badge\'s text at 4.5:1, on the screen, plain, focused or hovered, in '
      'every shipped theme', (tester) async {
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
          greaterThanOrEqualTo(Wcag.aaText),
          reason: '$name ${shape.name} glyph',
        );
      }
      final badgeText = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: _label(_custom, 'Becket (CW)'),
          matching: find.byType(RichText),
        ),
      );
      expect(
        Wcag.contrastRatio(badgeText.text.style!.color!, _yellow),
        greaterThanOrEqualTo(Wcag.aaText),
        reason: '$name badge text',
      );
    }
  });

  testWidgets('2× text at 360 dp, customised and plain rows: nothing '
      'overflows, every line is laid out whole inside its row, and every row '
      'and reset button keeps a 48 dp target', (tester) async {
    await loadBundledFonts(tester);
    await setScreenSize(tester, const Size(360, 780));
    final controller = await _pumpScreen(tester, colour: null, textScale: 2);
    // Every other formation customised, so both kinds of row (badge and
    // reset button; plain label and the longer subtitle) are laid out.
    final custom = {
      for (final (i, shape) in FormationShape.values.indexed)
        if (i.isEven) shape,
    };
    for (final shape in custom) {
      await controller.setColor(shape, _yellow);
    }
    await tester.pumpAndSettle();
    final list = find.byType(Scrollable).first;
    for (final shape in FormationShape.values) {
      await tester.scrollUntilVisible(_tile(shape), 200, scrollable: list);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: shape.name);
      final tileRect = tester.getRect(_tile(shape));
      expect(tileRect.height, greaterThanOrEqualTo(48), reason: shape.name);
      if (custom.contains(shape)) {
        final reset = tester.getSize(
          find.byKey(ValueKey('formation-color-reset-${shape.name}')),
        );
        expect(reset.width, greaterThanOrEqualTo(48), reason: shape.name);
        expect(reset.height, greaterThanOrEqualTo(48), reason: shape.name);
        expect(tester.getSize(_ring(shape)).height, 40, reason: shape.name);
      } else {
        expect(_ring(shape), findsNothing, reason: shape.name);
      }
      final paragraphs = tester.renderObjectList<RenderParagraph>(
        find.descendant(of: _tile(shape), matching: find.byType(RichText)),
      );
      expect(paragraphs.length, greaterThanOrEqualTo(2), reason: shape.name);
      for (final paragraph in paragraphs) {
        final what = '${shape.name}: ${paragraph.text.toPlainText()}';
        // Not truncated or ellipsised: no line limit, and all its lines fit.
        expect(paragraph.maxLines, isNull, reason: what);
        expect(paragraph.didExceedMaxLines, isFalse, reason: what);
        expect(
          paragraph.size.height,
          greaterThanOrEqualTo(
            paragraph.getMaxIntrinsicHeight(paragraph.size.width) - 0.5,
          ),
          reason: what,
        );
        // Not clipped by its row.
        final rect = paragraph.localToGlobal(Offset.zero) & paragraph.size;
        expect(
          tileRect.inflate(0.5).contains(rect.topLeft) &&
              tileRect.inflate(0.5).contains(rect.bottomRight),
          isTrue,
          reason: what,
        );
      }
    }
  });
}
