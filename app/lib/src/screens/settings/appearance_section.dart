// Part of the Settings screen, split by section (Stage-7 item 7.2).
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import 'settings_keys.dart';
import '../../data/dance_side_panel_scope.dart';
import '../../data/app_theme_labels_l10n.dart';
import '../../data/app_theme_scope.dart';
import '../../data/colour_dance_theme_scope.dart';
import '../../data/custom_themes_scope.dart';
import '../../data/formation_colors_scope.dart';
import '../../data/horizontal_top_nav_scope.dart';
import '../../data/persisted_preference.dart';
import '../../data/repositories_scope.dart';
import '../../data/set_list_color_coding_scope.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/section_header.dart';
import '../formation_colors_screen.dart';
import '../tag_manager_screen.dart';
import '../theme_screen.dart';

/// The Appearance settings section. The theme itself is chosen on its own
/// Theme screen (`theme_screen.dart`, issue #2228), which this section opens
/// from a row naming the active theme; the rest are the section's own toggles
/// and entries.
class AppearanceSection extends StatefulWidget {
  const AppearanceSection({super.key});

  @override
  State<AppearanceSection> createState() => _AppearanceSectionState();
}

class _AppearanceSectionState extends State<AppearanceSection> {
  Future<void> _onColourDanceThemeChanged(bool value) async {
    // Drive the live scope (loaded from settings at startup and kept current on
    // restore) so the switch reflects the real state and open dance views
    // re-tint instantly; then persist. Reading the scope in [build] means this
    // rebuilds whenever the setting changes elsewhere.
    ColourDanceThemeScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kColourDanceThemeKey, value);
  }

  /// Persists the "colour-code set-list rows" toggle (issue #270): flip the
  /// live scope notifier immediately, then write through in the background —
  /// the same optimistic pattern as the other Appearance/General toggles.
  Future<void> _onSetListColorCodingChanged(bool value) async {
    final repos = RepositoriesScope.of(context);
    SetListColorCodingScope.notifierOf(context).value = value;
    await persistSetting(repos.settings, kSetListColorCodingKey, value);
  }

  /// Persists the desktop-only "Horizontal navigation bar" toggle: flip the
  /// live scope notifier immediately, then write through in the background, the
  /// same optimistic pattern as the other Appearance switches.
  Future<void> _onHorizontalTopNavChanged(bool value) async {
    HorizontalTopNavScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kHorizontalTopNavKey, value);
  }

  /// Persists the "Navigation bar size" choice the same way: the live scope
  /// first, so the bar resizes at once, then the stored [TopNavSize.name].
  Future<void> _onTopNavSizeChanged(TopNavSize value) async {
    TopNavSizeScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kHorizontalTopNavSizeKey, value.name);
  }

  /// Persists "Dance details beside the figures" the same way.
  Future<void> _onDanceSidePanelChanged(bool value) async {
    DanceSidePanelScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kDanceSidePanelKey, value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A custom theme wins while it is active, so it is the one to name.
    final activeThemeName =
        CustomThemesScope.of(context).active?.name ??
        appThemeLabel(l10n, AppThemeScope.of(context));
    return _AppearanceView(
      activeThemeName: activeThemeName,
      colourDanceTheme: ColourDanceThemeScope.of(context),
      onColourDanceThemeChanged: _onColourDanceThemeChanged,
      setListColorCoding: SetListColorCodingScope.of(context),
      onSetListColorCodingChanged: _onSetListColorCodingChanged,
      horizontalTopNav: HorizontalTopNavScope.of(context),
      onHorizontalTopNavChanged: _onHorizontalTopNavChanged,
      topNavSize: TopNavSizeScope.of(context),
      onTopNavSizeChanged: _onTopNavSizeChanged,
      danceSidePanel: DanceSidePanelScope.of(context),
      onDanceSidePanelChanged: _onDanceSidePanelChanged,
    );
  }
}

/// The localized name of a horizontal navigation bar [size].
String _topNavSizeLabel(AppLocalizations l10n, TopNavSize size) =>
    switch (size) {
      TopNavSize.compact => l10n.settingsAppearanceTopNavSizeCompact,
      TopNavSize.medium => l10n.settingsAppearanceTopNavSizeMedium,
      TopNavSize.full => l10n.settingsAppearanceTopNavSizeFull,
    };

/// The Appearance section: a row into the Theme screen, then the toggles.
class _AppearanceView extends StatelessWidget {
  const _AppearanceView({
    required this.activeThemeName,
    required this.colourDanceTheme,
    required this.onColourDanceThemeChanged,
    required this.setListColorCoding,
    required this.onSetListColorCodingChanged,
    required this.horizontalTopNav,
    required this.onHorizontalTopNavChanged,
    required this.topNavSize,
    required this.onTopNavSizeChanged,
    required this.danceSidePanel,
    required this.onDanceSidePanelChanged,
  });

  /// The name of the theme in use: a saved custom theme's, else the
  /// built-in selection's.
  final String activeThemeName;
  final bool colourDanceTheme;
  final ValueChanged<bool> onColourDanceThemeChanged;
  final bool setListColorCoding;
  final ValueChanged<bool> onSetListColorCodingChanged;
  final bool horizontalTopNav;
  final ValueChanged<bool> onHorizontalTopNavChanged;
  final TopNavSize topNavSize;
  final ValueChanged<TopNavSize> onTopNavSizeChanged;
  final bool danceSidePanel;
  final ValueChanged<bool> onDanceSidePanelChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The horizontal bar is a desktop-window choice, and the shell honours it
    // only on a desktop, so the Navigation settings are offered only there.
    final desktop = isDesktopNavPlatform(Theme.of(context).platform);
    return ListView(
      children: [
        SectionHeader(title: l10n.settingsAppearanceThemeHeader),
        ListTile(
          key: const ValueKey('appearance-theme'),
          // The half-lit sun, not a palette: Appearance and Formation colors
          // already use the palette (the maintainer's pick).
          leading: const Icon(Icons.brightness_6_outlined),
          // A fixed title says what the row opens; the theme in use sits
          // under it.
          title: Text(l10n.settingsAppearanceThemeHeader),
          subtitle: Text(activeThemeName),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const ThemeScreen())),
        ),
        if (desktop) ...[
          SectionHeader(title: l10n.settingsAppearanceNavigationHeader),
          SwitchListTile(
            key: const ValueKey('appearance-horizontal-top-nav'),
            value: horizontalTopNav,
            onChanged: onHorizontalTopNavChanged,
            title: Text(l10n.settingsAppearanceHorizontalNavTitle),
            subtitle: Text(l10n.settingsAppearanceHorizontalNavSubtitle),
            isThreeLine: true,
          ),
          // Sizes the bar above. Shown while the bar is off too, so the choice
          // can be found, but disabled: it changes nothing until the bar is on.
          ListTile(
            key: const ValueKey('appearance-top-nav-size'),
            enabled: horizontalTopNav,
            title: Text(l10n.settingsAppearanceTopNavSizeTitle),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SegmentedButton<TopNavSize>(
                  showSelectedIcon: false,
                  segments: [
                    for (final size in TopNavSize.values)
                      ButtonSegment(
                        value: size,
                        label: Text(
                          _topNavSizeLabel(l10n, size),
                          key: ValueKey('appearance-top-nav-size-${size.name}'),
                        ),
                      ),
                  ],
                  selected: {topNavSize},
                  onSelectionChanged: horizontalTopNav
                      ? (selected) => onTopNavSizeChanged(selected.single)
                      : null,
                ),
              ),
            ),
          ),
        ],
        SectionHeader(title: l10n.settingsAppearanceDancePagesHeader),
        SwitchListTile(
          key: const ValueKey('appearance-dance-side-panel'),
          value: danceSidePanel,
          onChanged: onDanceSidePanelChanged,
          title: Text(l10n.settingsAppearanceDanceSidePanelTitle),
          subtitle: Text(l10n.settingsAppearanceDanceSidePanelSubtitle),
          isThreeLine: true,
        ),
        SectionHeader(title: l10n.settingsAppearanceEasterEggsHeader),
        SwitchListTile(
          key: const ValueKey('appearance-colour-dance-theme'),
          value: colourDanceTheme,
          onChanged: onColourDanceThemeChanged,
          title: Text(l10n.settingsAppearanceColourDanceTitle),
          subtitle: Text(l10n.settingsAppearanceColourDanceSubtitle),
          isThreeLine: true,
        ),
        SectionHeader(title: l10n.settingsAppearanceSetListsHeader),
        SwitchListTile(
          key: const ValueKey('appearance-set-list-color-coding'),
          title: Text(l10n.settingsAppearanceSetListColorTitle),
          subtitle: Text(l10n.settingsAppearanceSetListColorSubtitle),
          value: setListColorCoding,
          onChanged: onSetListColorCodingChanged,
        ),
        SectionHeader(title: l10n.settingsAppearanceFormationColoursHeader),
        ListTile(
          key: const ValueKey('appearance-formation-colours'),
          leading: const Icon(Icons.palette_outlined),
          title: Text(l10n.settingsAppearanceFormationColoursTitle),
          subtitle: Text(l10n.settingsAppearanceFormationColoursSubtitle),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => FormationColorsScreen(
                controller: FormationColorsScope.controllerOf(context),
              ),
            ),
          ),
        ),
        SectionHeader(title: l10n.settingsAppearanceTagColoursHeader),
        // Colours live in the Tags manager now; this entry opens it, so users
        // find colours where they left them (D-N2-3).
        ListTile(
          key: const ValueKey('appearance-tag-colours'),
          leading: const Icon(Icons.label_outline),
          title: Text(l10n.settingsAppearanceTagColoursTitle),
          subtitle: Text(l10n.settingsAppearanceTagColoursSubtitle),
          isThreeLine: true,
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const TagManagerScreen()),
          ),
        ),
      ],
    );
  }
}
