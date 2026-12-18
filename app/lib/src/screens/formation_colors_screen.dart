import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/formation_colors_controller.dart';
import '../data/set_list_color_coding_scope.dart';
import '../search/facet_labels.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../theme/set_list_accents.dart';
import '../widgets/color_edit_dialog.dart';
import '../widgets/dance_form_avatar.dart';
import '../widgets/formation_color_badge.dart';
import '../widgets/section_header.dart';

/// Settings screen for the user's per-[FormationShape] colors (issue #367).
/// Lists every formation shape as its color shows (ROW-1, option B, the
/// maintainer's choice of 2026-12-18): led by the circle its dance rows lead
/// with ([DanceFormAvatar]), its label on the [FormationColorBadge] dance
/// detail and the Perform header use. Both show only a color the user chose,
/// as those surfaces do (#3095); a formation left alone has a plain circle
/// and label, and its subtitle says whether set lists still tint it with its
/// family color, which they do while set-list color coding is on
/// ([setListAccentForRow]). Tapping a row opens the shared [ColorEditDialog]
/// to set a custom color, and overridden shapes expose a reset action to
/// clear it.
///
/// The family color is also the picker's starting seed here.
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
    final override = overrideColor;
    final overridden = override != null;
    return ListTile(
      key: ValueKey('formation-color-${shape.name}'),
      // The dance row's own circle, and the label on the badge dance detail
      // and the Perform header use, so each previews where the colour shows.
      // The label is always written, so the colour is never the only cue.
      leading: DanceFormAvatar(
        form: _previewForm(shape),
        fill: override,
        ringKey: ValueKey('formation-color-ring-${shape.name}'),
      ),
      title: override == null
          ? Text(label)
          : Align(
              alignment: AlignmentDirectional.centerStart,
              child: FormationColorBadge(color: override, child: Text(label)),
            ),
      subtitle: Text(
        overridden
            ? l10n.settingsFormationColoursCustom
            : SetListColorCodingScope.of(context)
            ? l10n.settingsFormationColoursNotCustomisedSetLists
            : l10n.settingsFormationColoursNotCustomised,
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
  /// form, and a row shows its own dance's form, so this picks one, as an
  /// implementer's call (ROW-1): contra's glyph for every shape contra offers
  /// (ADR-006 §12, F2: contra's own shapes, which predate the others), the
  /// square glyph for [FormationShape.square], the square set a traditional
  /// square dances in (ADR-007 §8.1) though ECD offers it too, and ECD's
  /// figure eight for the rest, which ECD added (a circle among them, which
  /// squares also offer).
  static DanceForm _previewForm(FormationShape shape) {
    if (contraFormationShapes.contains(shape)) return DanceForm.contra;
    if (shape == FormationShape.square) return DanceForm.square;
    return DanceForm.ecd;
  }
}
