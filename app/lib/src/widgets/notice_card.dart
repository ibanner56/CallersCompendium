import 'package:material_ui/material_ui.dart';

import '../theme/app_shapes.dart';
import '../theme/app_spacing.dart';
import '../theme/on_selection_fill.dart';
import '../theme/state_fills.dart';

/// How loudly a [NoticeCard] speaks.
enum NoticeKind {
  /// Neutral information.
  info,

  /// A non-blocking warning: the user may carry on. Tertiary colours, as the
  /// editors' warning cards use.
  warning,

  /// Something failed or was refused.
  error,
}

/// An inline notice: a flat tinted container with an icon, an optional bold
/// title and a body. The one shape for boxed warnings and errors, so they read
/// alike across editors, the import review and settings.
///
/// Flat on purpose: a notice is part of the page, not a raised surface, so it
/// is a plain [Container] rather than a [Card].
///
/// The body inherits the notice's foreground colour and `bodyMedium` through
/// [DefaultTextStyle]; a `Text` that sets its own colour overrides it. A
/// [TextButton] or [IconButton] in the body takes the same foreground (#3118):
/// the theme's primary and onSurfaceVariant are written for the surface, and
/// on a notice's fill they fall below AA in several themes (High contrast's
/// primary reads at about 1.0:1 on its info fill).
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.kind,
    required this.child,
    this.icon,
    this.title,
  });

  final NoticeKind kind;

  /// Overrides the icon the [kind] implies (an info, warning or error glyph).
  final IconData? icon;

  final String? title;
  final Widget child;

  static IconData _defaultIcon(NoticeKind kind) => switch (kind) {
    NoticeKind.info => Icons.info_outline,
    NoticeKind.warning => Icons.warning_amber_outlined,
    NoticeKind.error => Icons.error_outline,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (background, foreground) = switch (kind) {
      NoticeKind.info => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      NoticeKind.warning => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      NoticeKind.error => (scheme.errorContainer, scheme.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppShapes.borderRadiusSmall,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? _defaultIcon(kind), size: 20, color: foreground),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            // Only the info notice's fill is the selection fill (#3136).
            child: _OnFillIf(
              fill: kind == NoticeKind.info,
              color: foreground,
              child: _ButtonForeground(
                color: foreground,
                fills: StateFills.on(
                  scheme,
                  background: background,
                  text: foreground,
                ),
                child: DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: foreground,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.xxs,
                          ),
                          child: Text(
                            title!,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: foreground,
                            ),
                          ),
                        ),
                      child,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gives the [TextButton]s and [IconButton]s under [child] the foreground
/// [color] and the hover, focus and pressed [fills], keeping the rest of the
/// theme's button styles (High contrast's focus outline, for one). A disabled
/// button dims it, as Material's do.
class _ButtonForeground extends StatelessWidget {
  const _ButtonForeground({
    required this.color,
    required this.fills,
    required this.child,
  });

  final Color color;
  final StateFills fills;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final disabled = color.withValues(alpha: 0.38);
    return TextButtonTheme(
      data: TextButtonThemeData(
        style:
            TextButton.styleFrom(
                  foregroundColor: color,
                  disabledForegroundColor: disabled,
                )
                .copyWith(overlayColor: fills.overlay)
                .merge(TextButtonTheme.of(context).style),
      ),
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style:
              IconButton.styleFrom(
                    foregroundColor: color,
                    disabledForegroundColor: disabled,
                  )
                  .copyWith(overlayColor: fills.overlay)
                  .merge(IconButtonTheme.of(context).style),
        ),
        child: child,
      ),
    );
  }
}

/// [OnSelectionFill] when [fill] (the notice is on the selection fill).
class _OnFillIf extends StatelessWidget {
  const _OnFillIf({
    required this.fill,
    required this.color,
    required this.child,
  });

  final bool fill;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      fill ? OnSelectionFill(color: color, child: child) : child;
}
