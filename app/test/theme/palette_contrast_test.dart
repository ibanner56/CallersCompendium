import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_theme.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/palette_schemes.dart';
import 'package:compendium_app/src/theme/set_list_accents.dart';

/// [c] at 8 bits a channel, as a screen paints it and a custom theme stores it.
Color _painted(Color c) => Color(c.toARGB32());

/// WCAG 2.x relative-luminance contrast ratio between two colours as painted.
/// A derived colour is held in floating point, and rounding it can take a ratio
/// that just clears its bar below it.
double _contrast(Color a, Color b) {
  final la = _painted(a).computeLuminance();
  final lb = _painted(b).computeLuminance();
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// The gallery palettes under test, keyed by their selection name. Includes
/// the Default-group "Soft dark" so its dimmed canvas is held to the same AA bar.
final Map<String, ColorScheme> _galleryPalettes = {
  'softDark': AppColorSchemes.softDark,
  'blulocoLight': GalleryPalettes.blulocoLight,
  'oneDarkPro': GalleryPalettes.oneDarkPro,
  'monokai': GalleryPalettes.monokai,
  'noctis': GalleryPalettes.noctis,
  'githubLight': GalleryPalettes.githubLight,
  'catppuccinLatte': GalleryPalettes.catppuccinLatte,
  'gruvboxLight': GalleryPalettes.gruvboxLight,
  'everforestLight': GalleryPalettes.everforestLight,
  'rosePineDawn': GalleryPalettes.rosePineDawn,
  'ayuLight': GalleryPalettes.ayuLight,
  'tokyoNightLight': GalleryPalettes.tokyoNightLight,
  'nordLight': GalleryPalettes.nordLight,
  'kanagawaLotus': GalleryPalettes.kanagawaLotus,
  'dracula': GalleryPalettes.dracula,
  'nord': GalleryPalettes.nord,
  'tokyoNight': GalleryPalettes.tokyoNight,
  'gruvboxDark': GalleryPalettes.gruvboxDark,
  'catppuccinMocha': GalleryPalettes.catppuccinMocha,
  'githubDark': GalleryPalettes.githubDark,
  'everforestDark': GalleryPalettes.everforestDark,
  'rosePine': GalleryPalettes.rosePine,
  'ayuMirage': GalleryPalettes.ayuMirage,
  'cutiePro': GalleryPalettes.cutiePro,
  'pinkAsHeck': GalleryPalettes.pinkAsHeck,
  'vitesseLight': GalleryPalettes.vitesseLight,
  'zenburn': GalleryPalettes.zenburn,
  'shadesOfPurple': GalleryPalettes.shadesOfPurple,
  'catppuccinFrappe': GalleryPalettes.catppuccinFrappe,
  'synthwave84': GalleryPalettes.synthwave84,
  'noctisLilac': GalleryPalettes.noctisLilac,
};

/// Every selectable scheme: the gallery plus the three built-ins that are not
/// in it (Blue Hour light/dark and High contrast). 34 in all; the last test in
/// this file pins that to [AppThemeSelection] so a new palette cannot be left
/// out.
final Map<String, ColorScheme> _allSchemes = {
  'light': AppColorSchemes.light,
  'dark': AppColorSchemes.dark,
  'highContrast': AppColorSchemes.highContrast,
  ..._galleryPalettes,
};

ThemeData _themeFor(String name, ColorScheme scheme) => name == 'highContrast'
    ? AppTheme.highContrast
    : AppTheme.fromScheme(scheme);

void main() {
  const double aaText = 4.5; // body text & icons
  const double aaNonText = 3.0; // large text & non-text UI

  group('Every selectable scheme — contrast and tier pairs', () {
    _allSchemes.forEach((name, scheme) {
      group(name, () {
        void expectRatio(String role, Color fg, Color bg, double target) {
          expect(
            _contrast(fg, bg),
            greaterThanOrEqualTo(target),
            reason: '$name: $role must clear $target:1',
          );
        }

        test('surface-container tiers are distinct from surface', () {
          expect(
            scheme.surfaceContainerLow,
            isNot(scheme.surface),
            reason: '$name: cards would sit flat on the canvas',
          );
          expect(scheme.surfaceContainer, isNot(scheme.surfaceContainerLow));
          expect(scheme.surfaceContainerHigh, isNot(scheme.surfaceContainer));
          expect(
            scheme.surfaceContainerHighest,
            isNot(scheme.surfaceContainerHigh),
          );
          // Dim and Bright straddle the canvas in Material 3's direction.
          final dark = scheme.brightness == Brightness.dark;
          expect(
            dark ? scheme.surfaceBright : scheme.surfaceDim,
            isNot(scheme.surface),
            reason: '$name: surfaceDim/surfaceBright left at default',
          );
        });

        // Every tier something is drawn on: the canvas, cards (Low), menus
        // (default), dialogs (High), filled inputs (Highest), and Material's
        // Lowest, Dim and Bright.
        final tiers = <(String, Color)>[
          ('surface', scheme.surface),
          ('surfaceContainerLowest', scheme.surfaceContainerLowest),
          ('surfaceContainerLow', scheme.surfaceContainerLow),
          ('surfaceContainer', scheme.surfaceContainer),
          ('surfaceContainerHigh', scheme.surfaceContainerHigh),
          ('surfaceContainerHighest', scheme.surfaceContainerHighest),
          ('surfaceDim', scheme.surfaceDim),
          ('surfaceBright', scheme.surfaceBright),
        ];

        // Dim and Bright are left out of the checks below: neither the app
        // nor Flutter's Material widgets draw anything on them.
        final drawnTiers = tiers.where(
          (t) => t.$1 != 'surfaceDim' && t.$1 != 'surfaceBright',
        );

        test('text and accents clear AA on the canvas and every container '
            'tier', () {
          for (final (role, tier) in drawnTiers) {
            for (final (fgRole, fg) in [
              ('onSurface', scheme.onSurface),
              ('onSurfaceVariant', scheme.onSurfaceVariant),
              ('primary', scheme.primary),
              ('secondary', scheme.secondary),
              ('tertiary', scheme.tertiary),
              ('error', scheme.error),
            ]) {
              expectRatio('$fgRole/$role', fg, tier, aaText);
            }
          }
        });

        test('outline (input and chip borders) clears 3:1 on every '
            'container tier', () {
          for (final (role, tier) in drawnTiers) {
            expectRatio('outline/$role', scheme.outline, tier, aaNonText);
          }
        });

        test('SnackBar action reads on inverseSurface', () {
          expectRatio(
            'inversePrimary/inverseSurface',
            scheme.inversePrimary,
            scheme.inverseSurface,
            aaText,
          );
        });

        test('chip border is a visible boundary', () {
          final side =
              _themeFor(name, scheme).chipTheme.shape as RoundedRectangleBorder;
          expectRatio(
            'chip border/surface',
            side.side.color,
            scheme.surface,
            aaNonText,
          );
        });

        test('set-list accents clear 3:1 on the canvas', () {
          for (final family in FormationFamily.values) {
            final accent = setListAccent(
              family,
              brightPalette: scheme.brightness == Brightness.dark,
            )!;
            for (final (role, bg) in [
              ('surface', scheme.surface),
              ('surfaceContainerLow', scheme.surfaceContainerLow),
            ]) {
              expectRatio('${family.name} accent/$role', accent, bg, aaNonText);
            }
          }
        });

        test('focus ring clears 3:1 on every surface tier', () {
          // FocusRingLayer draws the ring outside the focused widget, over
          // whatever tier the widget sits on, so it must stand out from all.
          final ext = _themeFor(name, scheme).extension<AppThemeExtension>()!;
          for (final (role, tier) in drawnTiers) {
            expectRatio('focusRing/$role', ext.focusRing, tier, aaNonText);
          }
          expect(ext.focusRingWidth, greaterThanOrEqualTo(2));
        });

        test('the inverse accent clears 3:1 on the inverse surface', () {
          // A snackbar is drawn on inverseSurface; FocusRingLayer rings a
          // control inside one in inversePrimary.
          final theme = _themeFor(name, scheme);
          expectRatio(
            'inversePrimary/inverseSurface',
            theme.colorScheme.inversePrimary,
            theme.colorScheme.inverseSurface,
            aaNonText,
          );
        });

        test('status chips: label and icon on tint, full-alpha border', () {
          final ext = _themeFor(name, scheme).extension<AppThemeExtension>()!;
          for (final (role, token) in [
            ('statusDraft', ext.statusDraft),
            ('statusFinalized', ext.statusFinalized),
            ('statusPerformed', ext.statusPerformed),
            ('statusDeprecated', ext.statusDeprecated),
            ('statusBroken', ext.statusBroken),
            // The "Archived" chip (ProgramArchivedChip) is neutral.
            ('archived (outline)', scheme.outline),
          ]) {
            // A chip sits on the canvas or on a card or bottom sheet (Low).
            // The label and border also hold on the dance details card
            // (surfaceContainer), where the check's strip sits (#3082).
            for (final (tierRole, tier) in [
              ('surface', scheme.surface),
              ('surfaceContainerLow', scheme.surfaceContainerLow),
              ('surfaceContainer', scheme.surfaceContainer),
            ]) {
              final tint = Color.alphaBlend(
                token.withValues(alpha: AppThemeExtension.statusTintAlpha),
                tier,
              );
              expectRatio(
                'onSurface/$role tint on $tierRole',
                scheme.onSurface,
                tint,
                aaText,
              );
              // The chip's icon is drawn on that same tint. On the card tier
              // a status chip never sits; what does sits there asks for the
              // tier (`onContainer`): the check's strip (below), and the
              // dance status banner, Deprecated or Broken, on the details card.
              if (tierRole != 'surfaceContainer') {
                expectRatio(
                  '$role icon/$role tint on $tierRole',
                  AppThemeExtension.statusIconColor(token, scheme),
                  tint,
                  aaNonText,
                );
              } else if (role == 'statusDeprecated' || role == 'statusBroken') {
                expectRatio(
                  '$role banner icon/$role tint on $tierRole',
                  AppThemeExtension.statusIconColor(
                    token,
                    scheme,
                    onContainer: true,
                  ),
                  tint,
                  aaNonText,
                );
              }
            }
            for (final (tierRole, tier) in [
              ('surface', scheme.surface),
              ('surfaceContainerLow', scheme.surfaceContainerLow),
              ('surfaceContainer', scheme.surfaceContainer),
            ]) {
              expectRatio('$role border/$tierRole', token, tier, aaNonText);
            }
          }
          // The choreography check's chip (#1031) is a button with the same
          // tint. Hovering, focusing or pressing it lays the surface over the
          // tint, at the 8% and 10% Material's buttons use
          // (`ChoreographyCheckChip`); its label and icon must still read.
          // Its token or onSurface as the overlay fell below AA in several
          // palettes.
          for (final (role, token) in [
            ('statusFinalized', ext.statusFinalized),
            ('statusDeprecated', ext.statusDeprecated),
            ('statusBroken', ext.statusBroken),
          ]) {
            for (final (tierRole, tier) in [
              ('surface', scheme.surface),
              ('surfaceContainerLow', scheme.surfaceContainerLow),
            ]) {
              for (final overlay in [0.08, 0.10]) {
                final fill = Color.alphaBlend(
                  scheme.surface.withValues(alpha: overlay),
                  Color.alphaBlend(
                    token.withValues(alpha: AppThemeExtension.statusTintAlpha),
                    tier,
                  ),
                );
                expectRatio(
                  'onSurface/$role check chip +$overlay on $tierRole',
                  scheme.onSurface,
                  fill,
                  aaText,
                );
                expectRatio(
                  '$role check chip icon +$overlay on $tierRole',
                  AppThemeExtension.statusIconColor(token, scheme),
                  fill,
                  aaNonText,
                );
              }
            }
          }
          // The ContraDB import's numbered markers use the same tint behind
          // an onSurface number, over primary or onSurfaceVariant.
          for (final (role, token) in [
            ('primary', scheme.primary),
            ('onSurfaceVariant', scheme.onSurfaceVariant),
          ]) {
            final tint = Color.alphaBlend(
              token.withValues(alpha: AppThemeExtension.statusTintAlpha),
              scheme.surface,
            );
            expectRatio('onSurface/$role tint', scheme.onSurface, tint, aaText);
          }
        });

        test(
          'the choreography check strip reads on the dance details card',
          () {
            // The check's strip (#3082, `ChoreographyCheckStrip`) is the last
            // child of the dance details card, a `surfaceContainer` card: the
            // result's tint behind an onSurface label and the status icon, a
            // full-colour line across its top, and a decorative info icon in
            // onSurfaceVariant. Hovering, focusing or pressing it lays the
            // surface over the tint, as on the editor's button.
            final ext = _themeFor(name, scheme).extension<AppThemeExtension>()!;
            final card = scheme.surfaceContainer;
            for (final (role, token) in [
              ('statusFinalized', ext.statusFinalized),
              ('statusDeprecated', ext.statusDeprecated),
              ('statusBroken', ext.statusBroken),
            ]) {
              final tint = Color.alphaBlend(
                token.withValues(alpha: AppThemeExtension.statusTintAlpha),
                card,
              );
              expectRatio(
                '$role strip line/surfaceContainer',
                token,
                card,
                aaNonText,
              );
              for (final overlay in [0.0, 0.08, 0.10]) {
                final fill = Color.alphaBlend(
                  scheme.surface.withValues(alpha: overlay),
                  tint,
                );
                expectRatio(
                  'onSurface/$role strip +$overlay',
                  scheme.onSurface,
                  fill,
                  aaText,
                );
                expectRatio(
                  '$role strip icon +$overlay',
                  AppThemeExtension.statusIconColor(
                    token,
                    scheme,
                    onContainer: true,
                  ),
                  fill,
                  aaNonText,
                );
                expectRatio(
                  'onSurfaceVariant info icon/$role strip +$overlay',
                  scheme.onSurfaceVariant,
                  fill,
                  aaNonText,
                );
              }
            }
          },
        );
      });
    });
  });

  group('Gallery palettes — WCAG 2.2 AA (§4A / §7 UX-6)', () {
    _galleryPalettes.forEach((name, scheme) {
      group(name, () {
        void expectText(String role, Color fg, Color bg) {
          expect(
            _contrast(fg, bg),
            greaterThanOrEqualTo(aaText),
            reason: '$name: $role must clear AA text 4.5:1',
          );
        }

        test('body & variant text on surface', () {
          expectText('onSurface/surface', scheme.onSurface, scheme.surface);
          expectText(
            'onSurfaceVariant/surface',
            scheme.onSurfaceVariant,
            scheme.surface,
          );
        });

        test('primary and error read as text on surface', () {
          expectText('primary/surface', scheme.primary, scheme.surface);
          expectText('error/surface', scheme.error, scheme.surface);
        });

        test('accent on-colors', () {
          expectText('onPrimary/primary', scheme.onPrimary, scheme.primary);
          expectText(
            'onSecondary/secondary',
            scheme.onSecondary,
            scheme.secondary,
          );
          expectText('onTertiary/tertiary', scheme.onTertiary, scheme.tertiary);
          expectText('onError/error', scheme.onError, scheme.error);
        });

        test('container on-colors', () {
          expectText(
            'onPrimaryContainer/primaryContainer',
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
          );
          expectText(
            'onSecondaryContainer/secondaryContainer',
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
          );
          expectText(
            'onTertiaryContainer/tertiaryContainer',
            scheme.onTertiaryContainer,
            scheme.tertiaryContainer,
          );
          expectText(
            'onErrorContainer/errorContainer',
            scheme.onErrorContainer,
            scheme.errorContainer,
          );
        });

        test('non-text UI (borders, focus ring) clears 3:1', () {
          expect(
            _contrast(scheme.outline, scheme.surface),
            greaterThanOrEqualTo(aaNonText),
            reason: '$name: outline/surface must clear 3:1',
          );
          // The focus ring is scheme.primary (AppThemeExtension); it must be a
          // visible non-text UI element against the surface.
          expect(
            _contrast(scheme.primary, scheme.surface),
            greaterThanOrEqualTo(aaNonText),
            reason: '$name: primary (focus ring) vs surface must clear 3:1',
          );
        });

        test('Perform mode stays >=7:1 regardless of palette (§4A.4)', () {
          final theme = AppTheme.fromScheme(scheme);
          final ext = theme.extension<AppThemeExtension>();
          expect(ext, isNotNull, reason: '$name: missing AppThemeExtension');
          expect(
            _contrast(ext!.performOnSurface, ext.performSurface),
            greaterThanOrEqualTo(7.0),
            reason: '$name: Perform text must stay >=7:1',
          );
          expect(
            _contrast(ext.performAccent, ext.performSurface),
            greaterThanOrEqualTo(4.5),
            reason: '$name: Perform accent must stay legible',
          );
        });
      });
    });
  });

  test('a custom theme copied from Everforest Light keeps the coral Broken, '
      'and no other scheme has a hand-kept Broken', () {
    // "New custom theme" starts from a copy of the theme in use, stored as
    // 8-bit roles over Material's defaults, so the copy is not == the
    // palette; nothing on screen should change when it becomes active.
    final theme = CustomTheme(
      id: 'copy',
      name: 'Copy',
      brightness: Brightness.light,
      roles: CustomTheme.rolesFromScheme(GalleryPalettes.everforestLight),
    );
    expect(
      AppTheme.fromScheme(
        theme.toScheme(),
      ).extension<AppThemeExtension>()!.statusBroken.toARGB32(),
      0xFFDE524A,
    );
    // A copy made in 1.0 holds the error the palette had then.
    expect(
      GalleryPalettes.statusBrokenFor(
        theme.withColor('error', const Color(0xFFD00C08)).toScheme(),
      ),
      const Color(0xFFDE524A),
    );
    // Editing a role a derived Broken depends on hands the copy its own,
    // derived Broken; editing any other role keeps the coral. [nudged] is
    // the role's colour one step away in red.
    Color nudged(String role) => Color(theme.roles[role]! ^ 0x00010000);

    for (final role in [
      'error',
      'onSurface',
      'surface',
      'surfaceContainerLow',
      'surfaceContainer',
    ]) {
      expect(
        GalleryPalettes.statusBrokenFor(
          theme.withColor(role, nudged(role)).toScheme(),
        ),
        isNull,
        reason: 'copy with $role edited',
      );
    }
    expect(
      GalleryPalettes.statusBrokenFor(
        theme.withColor('outline', nudged('outline')).toScheme(),
      ),
      const Color(0xFFDE524A),
    );
    for (final MapEntry(key: name, value: scheme) in _allSchemes.entries) {
      if (name == 'everforestLight') continue;
      expect(GalleryPalettes.statusBrokenFor(scheme), isNull, reason: name);
    }
  });

  test('Everforest Light keeps its coral Broken status colour', () {
    // Darkening this palette's onSurface for focused rows would otherwise
    // let the Broken token be the raw error red (#CF0C08). The maintainer
    // chose to keep the coral it had before (2026-12-18). The contrast
    // checks above hold it to the same bars as every other token.
    final ext = AppTheme.fromScheme(
      GalleryPalettes.everforestLight,
    ).extension<AppThemeExtension>()!;
    expect(ext.statusBroken.toARGB32(), 0xFFDE524A);
  });

  test('Everforest Light: primary text reads at 4.5:1 on every drawn tier '
      'under the keyboard-focus overlay', () {
    // A focused row paints the theme's focusColor over the tier it sits on:
    // a modal sheet or card (Low), the details card (default), a dialog
    // (High), a filled input (Highest). Before this palette's onSurface was
    // darkened it read 4.37:1 on a focused row in a sheet and 4.00:1 on
    // Highest. Other palettes are not held to this here: several fall short
    // under the focus overlay, which is an app-wide overlay question left
    // open.
    final scheme = GalleryPalettes.everforestLight;
    final focus = AppTheme.fromScheme(scheme).focusColor;
    for (final (role, tier) in [
      ('surface', scheme.surface),
      ('surfaceContainerLowest', scheme.surfaceContainerLowest),
      ('surfaceContainerLow', scheme.surfaceContainerLow),
      ('surfaceContainer', scheme.surfaceContainer),
      ('surfaceContainerHigh', scheme.surfaceContainerHigh),
      ('surfaceContainerHighest', scheme.surfaceContainerHighest),
    ]) {
      expect(
        _contrast(scheme.onSurface, Color.alphaBlend(focus, tier)),
        greaterThanOrEqualTo(aaText),
        reason: 'onSurface on focused $role',
      );
    }
  });

  test('these pairs cover every selectable scheme', () {
    final pinned = AppThemeSelection.values
        .where((s) => s.isPinned)
        .map((s) => s.scheme)
        .toSet();
    expect(_allSchemes.values.toSet(), pinned);
    expect(_allSchemes, hasLength(34));
  });

  test('every non-system selection resolves to a scheme', () {
    for (final selection in AppThemeSelection.values) {
      if (selection == AppThemeSelection.system) {
        expect(selection.scheme, isNull);
        expect(selection.isPinned, isFalse);
      } else {
        expect(
          selection.scheme,
          isNotNull,
          reason: '${selection.name} must pin a ColorScheme',
        );
        expect(selection.isPinned, isTrue);
        expect(selection.scheme!.brightness, selection.brightness);
      }
    }
  });
}
