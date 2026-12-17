import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/program_status_chip.dart';
import '../support/l10n_harness.dart';

/// The tokens [StatusChip] is drawn with (program and dance status, and the
/// neutral "Archived" chip), keyed by a human-readable role for failure
/// messages.
Map<String, Color> _statusTokens(AppThemeExtension ext, ColorScheme scheme) => {
  'statusDraft': ext.statusDraft,
  'statusFinalized': ext.statusFinalized,
  'statusPerformed': ext.statusPerformed,
  'statusDeprecated': ext.statusDeprecated,
  'statusBroken': ext.statusBroken,
  'archived (outline)': scheme.outline,
};

void main() {
  group('StatusChip text contrast — WCAG 2.2 AA across all bundled themes', () {
    // Every pinned selection (Default group + High contrast + every gallery
    // palette) is held to the bar; `system` has no fixed scheme.
    for (final selection in AppThemeSelection.values) {
      final scheme = selection.scheme;
      if (scheme == null) continue;

      test('${selection.name}: label clears 4.5:1 against the tinted fill', () {
        final ext = AppThemeExtension.fromColorScheme(scheme);
        // StatusChip draws its label in onSurface over a statusTintAlpha
        // color fill that composites over the surface behind the chip.
        final textColor = scheme.onSurface;
        _statusTokens(ext, scheme).forEach((role, token) {
          final fill = Color.alphaBlend(
            token.withValues(alpha: AppThemeExtension.statusTintAlpha),
            scheme.surface,
          );
          final ratio = Wcag.contrastRatio(textColor, fill);
          expect(
            ratio,
            greaterThanOrEqualTo(Wcag.aaText),
            reason:
                '${selection.name}: $role chip label contrast $ratio must '
                'clear AA text 4.5:1 against its own tinted fill',
          );
        });
      });
    }
  });

  group('Finalized reads as done, not as a warning', () {
    // Hue distance in degrees around the color wheel (0–180).
    double hueGap(Color a, Color b) {
      final d = (HSLColor.fromColor(a).hue - HSLColor.fromColor(b).hue).abs();
      return d > 180 ? 360 - d : d;
    }

    for (final selection in AppThemeSelection.values) {
      final scheme = selection.scheme;
      if (scheme == null) continue;

      test('${selection.name}: Finalized is far in hue from Broken and '
          'Performed, and legible as an icon', () {
        final ext = AppThemeExtension.fromColorScheme(scheme);
        expect(
          hueGap(ext.statusFinalized, ext.statusBroken),
          greaterThanOrEqualTo(60),
          reason: '${selection.name}: Finalized must not share Broken\'s hue',
        );
        expect(
          hueGap(ext.statusFinalized, ext.statusPerformed),
          greaterThanOrEqualTo(30),
          reason: '${selection.name}: Finalized and Performed must differ',
        );
        expect(
          Wcag.contrastRatio(ext.statusFinalized, scheme.surface),
          greaterThanOrEqualTo(Wcag.aaNonText),
          reason: '${selection.name}: the Finalized icon must clear 3:1',
        );
      });
    }
  });

  Future<void> pumpDanceChip(
    WidgetTester tester,
    DanceStatus status, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,

        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: Center(child: DanceStatusChip(status: status)),
        ),
      ),
    );
  }

  testWidgets('DanceStatusChip pairs an icon with a text label', (
    tester,
  ) async {
    await pumpDanceChip(tester, DanceStatus.deprecated);
    expect(find.text('Deprecated'), findsOneWidget);
    expect(find.byIcon(Icons.history_toggle_off), findsOneWidget);
  });

  testWidgets('DanceStatusChip tints with the §2 dance status token', (
    tester,
  ) async {
    await pumpDanceChip(tester, DanceStatus.broken);

    final context = tester.element(find.byType(DanceStatusChip));
    final theme = Theme.of(context);
    final expected = theme.extension<AppThemeExtension>()!.statusBroken;

    final icon = tester.widget<Icon>(
      find.byIcon(Icons.report_problem_outlined),
    );
    expect(icon.color, expected);
    // Deprecated and broken read differently (distinct token + icon + label).
    expect(
      expected,
      isNot(theme.extension<AppThemeExtension>()!.statusDeprecated),
    );
  });

  testWidgets('the chip draws its icon in a colour that clears 3:1 on the '
      'fill, even where the token alone does not', (tester) async {
    // A pale Broken token, well under 3:1 on its own tint. The bundled
    // palettes' tokens fall short only on the card tier, and only just
    // (`palette_contrast_test.dart` holds each palette's icons to 3:1), so
    // they cannot show this reliably.
    final base = AppTheme.light;
    final scheme = base.colorScheme;
    await pumpDanceChip(
      tester,
      DanceStatus.broken,
      theme: base.copyWith(
        extensions: [
          base.extension<AppThemeExtension>()!.copyWith(
            statusBroken: const Color(0xFFF2A49C),
          ),
        ],
      ),
    );
    final ext = Theme.of(
      tester.element(find.byType(DanceStatusChip)),
    ).extension<AppThemeExtension>()!;
    final fill = Color.alphaBlend(
      ext.statusBroken.withValues(alpha: AppThemeExtension.statusTintAlpha),
      scheme.surface,
    );
    expect(
      Wcag.contrastRatio(ext.statusBroken, fill),
      lessThan(Wcag.aaNonText),
      reason: 'precondition: the token alone falls short in this palette',
    );
    final icon = tester.widget<Icon>(
      find.byIcon(Icons.report_problem_outlined),
    );
    expect(
      Wcag.contrastRatio(icon.color!, fill),
      greaterThanOrEqualTo(Wcag.aaNonText),
    );
    // The tint and border keep the token, so the label guarantee holds.
    final chip = tester.widget<Chip>(find.byType(Chip));
    expect(chip.side?.color, ext.statusBroken);
  });

  testWidgets('StatusChip fills at statusTintAlpha with a full-alpha border', (
    tester,
  ) async {
    await pumpDanceChip(tester, DanceStatus.broken);
    final context = tester.element(find.byType(DanceStatusChip));
    final token = Theme.of(
      context,
    ).extension<AppThemeExtension>()!.statusBroken;
    final chip = tester.widget<Chip>(find.byType(Chip));
    // The label's AA guarantee is computed at this alpha; a stronger fill
    // would void it.
    expect(
      chip.backgroundColor,
      token.withValues(alpha: AppThemeExtension.statusTintAlpha),
    );
    // A half-alpha border fell below the 3:1 a component boundary needs.
    expect(chip.side?.color, token);
  });

  testWidgets('new dance statuses render distinct icon and text pairs', (
    tester,
  ) async {
    await pumpDanceChip(tester, DanceStatus.draft);
    expect(find.text('Draft'), findsOneWidget);
    expect(find.byIcon(Icons.edit_note_outlined), findsOneWidget);

    await pumpDanceChip(tester, DanceStatus.variation);
    expect(find.text('Variation'), findsOneWidget);
    expect(find.byIcon(Icons.alt_route), findsOneWidget);
  });

  testWidgets('DanceStatusChip and ProgramStatusChip share StatusChip', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,

        theme: AppTheme.light,
        home: const Scaffold(
          body: Column(
            children: [
              DanceStatusChip(status: DanceStatus.deprecated),
              ProgramStatusChip(status: ProgramStatus.draft),
            ],
          ),
        ),
      ),
    );
    // Both status chips delegate to the one shared construction.
    expect(find.byType(StatusChip), findsNWidgets(2));
  });

  test(
    'statusBroken keeps the error token when no tint can satisfy the label',
    () {
      // A custom theme may save an onSurface that fails against its own surface;
      // the chip-safe derivation must not fade the icon into the surface.
      final scheme = ColorScheme.fromSeed(seedColor: Colors.red).copyWith(
        surface: const Color(0xFFFFFFFF),
        onSurface: const Color(0xFFFAFAFA),
        error: const Color(0xFFB3261E),
      );
      final ext = AppThemeExtension.fromColorScheme(scheme);
      expect(ext.statusBroken, scheme.error);
    },
  );
}
