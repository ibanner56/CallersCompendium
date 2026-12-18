import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import '../theme/set_list_accents.dart';
import '../theme/app_shapes.dart';

/// Renders [child] inside a rounded highlight whose background is the user's
/// chosen per-formation [color] (issue #367), with an automatically-chosen
/// readable foreground (black/white, WCAG AA ≥4.5:1 via [readableForegroundOn])
/// applied to any text and icons in [child].
///
/// Used to color the **formation label** in dance detail and the Perform
/// header, and previewed beside the row's circle on the Formation colours
/// settings screen. (Collection and picker rows fill the dance's leading icon
/// with the color instead: `DanceFormAvatar`.) The label text itself is
/// always present, so color stays a redundant cue (`docs/design/ux.md` §4
/// "never colour alone").
class FormationColorBadge extends StatelessWidget {
  const FormationColorBadge({
    super.key,
    required this.color,
    required this.child,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.xs,
      vertical: AppSpacing.xxxs,
    ),
  });

  final Color color;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final foreground = readableForegroundOn(color);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppShapes.borderRadiusSmall,
      ),
      child: Padding(
        padding: padding,
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: foreground),
            child: child,
          ),
        ),
      ),
    );
  }
}
