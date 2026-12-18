import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/formation_colors_controller.dart';
import '../search/facet_labels.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../theme/set_list_accents.dart';
import '../widgets/color_edit_dialog.dart';
import '../widgets/dance_form_avatar.dart';
import '../widgets/section_header.dart';

/// Settings screen for the user's per-[FormationShape] colors (issue #367).
/// Lists every formation shape, each led by the circle its dance rows lead
/// with ([DanceFormAvatar]): filled with the user's color where they chose
/// one, plain where they did not, as rows show it (#3095). Tapping a row opens
/// the shared [ColorEditDialog] to set a custom color, and overridden shapes
/// expose a reset action to clear it.
///
/// Only shapes the user explicitly overrides are colored on dance rows; the
/// family default is the picker's starting seed here and the set-list rows'
/// tint ([setListAccentForRow]), and this screen does not preview it.
class FormationColorsScreen extends StatelessWidget {
  const FormationColorsScreen({super.key, required this.controller});

  final FormationColorsController controller;

  Future<void> _edit(BuildContext context, FormationShape shape) async {
    final l10n = AppLocalizations.of(context);
    final brightAccents = setListAccentsBright(context);
    // Seed the picker with the current override, else the family default so the
    // user starts from a sensible on-theme color rather than plain black.
    final seed =
        controller.overrideFor(shape) ??
        setListAccentForShape(shape, brightPalette: brightAccents) ??
        Theme.of(context).colorScheme.primary;
    final picked = await showDialog<Color>(
      context: context,
      builder: (_) => ColorEditDialog(
        title: formationShapeLabel(l10n, shape),
        initial: seed,
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (picked != null) await controller.setColor(shape, picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsFormationColoursTitle)),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                child: Text(
                  l10n.settingsFormationColoursIntro,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              SectionHeader(title: l10n.settingsFormationColoursListHeader),
              for (final shape in FormationShape.values)
                _FormationColorTile(
                  shape: shape,
                  overrideColor: controller.overrideFor(shape),
                  onEdit: () => _edit(context, shape),
                  onReset: () => controller.clearColor(shape),
                ),
              const SizedBox(height: AppSpacing.lg),
            ],
          );
        },
      ),
    );
  }
}

class _FormationColorTile extends StatelessWidget {
  const _FormationColorTile({
    required this.shape,
    required this.overrideColor,
    required this.onEdit,
    required this.onReset,
  });

  final FormationShape shape;
  final Color? overrideColor;
  final VoidCallback onEdit;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = formationShapeLabel(l10n, shape);
    final overridden = overrideColor != null;
    return ListTile(
      key: ValueKey('formation-color-${shape.name}'),
      // The row's own circle, so the preview is what a row shows; the label
      // beside it says which formation, so the colour is never the only cue.
      leading: DanceFormAvatar(
        form: _previewForm(shape),
        fill: overrideColor,
        ringKey: ValueKey('formation-color-ring-${shape.name}'),
      ),
      title: Text(label),
      subtitle: Text(
        overridden
            ? l10n.settingsFormationColoursCustom
            : l10n.settingsFormationColoursFamilyDefault,
      ),
      trailing: overridden
          ? IconButton(
              key: ValueKey('formation-color-reset-${shape.name}'),
              icon: const Icon(Icons.settings_backup_restore),
              tooltip: l10n.settingsFormationColoursResetTooltip(label),
              onPressed: onReset,
            )
          : const Icon(Icons.edit_outlined),
      onTap: onEdit,
    );
  }

  /// Whose glyph previews [shape]. A shape can be danced in more than one
  /// form, and a row shows its own dance's form, so this picks the form the
  /// shape was first offered for: contra's shapes (ADR-006 §12, F2), the
  /// square set for squares (ADR-007 §8.1), and ECD for the rest.
  static DanceForm _previewForm(FormationShape shape) {
    if (contraFormationShapes.contains(shape)) return DanceForm.contra;
    if (shape == FormationShape.square) return DanceForm.square;
    return DanceForm.ecd;
  }
}
