import '../../l10n/app_localizations.dart';
import 'horizontal_top_nav_scope.dart';

/// The name Settings gives each top navigation bar size. Shared by the
/// Appearance section's size control and the sync conflict choice, so a
/// conflict names the size exactly as Settings does.
String topNavSizeLabel(AppLocalizations l10n, TopNavSize size) =>
    switch (size) {
      TopNavSize.compact => l10n.settingsAppearanceTopNavSizeCompact,
      TopNavSize.medium => l10n.settingsAppearanceTopNavSizeMedium,
      TopNavSize.full => l10n.settingsAppearanceTopNavSizeFull,
    };
