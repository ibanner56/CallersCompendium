import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/on_selection_fill.dart';
import '../theme/state_fills.dart';

/// The Online search icon, on the toggle beside the search tools and on the
/// search box while online, so the two read as one control. Shared by the
/// Collection and the collection picker so they cannot drift apart.
const IconData kOnlineSearchIcon = Icons.travel_explore;

/// The Online search switch: an icon at the end of a [SearchPanelBar]'s row
/// rather than a labelled switch, so the row stays one line. Its help text is
/// the tooltip (hover or long-press); screen readers get the name, the on/off
/// state and the help as a hint, and the tooltip itself is kept out of
/// semantics so it is not read twice.
class OnlineSearchToggle extends StatelessWidget {
  const OnlineSearchToggle({
    super.key,
    required this.enabled,
    required this.onChanged,
  });

  /// Whether online search is on.
  final bool enabled;

  /// Called with the new state; null disables the control (an import is in
  /// flight).
  final ValueChanged<bool>? onChanged;

  /// How wide the toggle is: a compact icon button. The row of search tools
  /// reads it to decide whether its chevrons fit (`SearchPanelBar`).
  static const double width = 40;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final callback = onChanged;
    return Tooltip(
      message: l10n.onlineSearchToggleSubtitle,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        toggled: enabled,
        enabled: callback != null,
        label: l10n.onlineSearchToggleTitle,
        hint: l10n.onlineSearchToggleSubtitle,
        // excludeSemantics drops the button's own tap action, so say it here.
        onTap: callback == null ? null : () => callback(!enabled),
        excludeSemantics: true,
        child: _OnFill(
          enabled: enabled,
          child: IconButton(
            isSelected: enabled,
            icon: const Icon(kOnlineSearchIcon),
            // Compact, so it adds 40dp rather than 48 to a row that must still
            // hold Filters, By phrase and Advanced on a phone.
            visualDensity: VisualDensity.compact,
            style:
                IconButton.styleFrom(
                  // Filled like an open tool's chip while online mode is on.
                  backgroundColor: enabled ? scheme.secondaryContainer : null,
                  foregroundColor: enabled ? scheme.onSecondaryContainer : null,
                ).copyWith(
                  // Filled, it takes its fill's own: the rows' tint would make it
                  // look switched off.
                  overlayColor: enabled
                      ? StateFills.onSelection(scheme).overlay
                      : IconButtonTheme.of(context).style?.overlayColor,
                ),
            onPressed: callback == null ? null : () => callback(!enabled),
          ),
        ),
      ),
    );
  }
}

/// The toggle's button wears the fill's foreground for its focus ring and
/// outline while it is filled (#3136).
class _OnFill extends StatelessWidget {
  const _OnFill({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => enabled
      ? OnSelectionFill(
          color: Theme.of(context).colorScheme.onSecondaryContainer,
          // The toggle is its own fill: its ring is drawn outside it, on the bar.
          ring: false,
          child: child,
        )
      : child;
}
