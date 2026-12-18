import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/set_list_accents.dart';
import 'dance_form_icon.dart';

/// The round dance-form icon that leads a dance row, filled with a formation
/// colour the user chose (#367) when [fill] is set, or in the theme's
/// `secondaryContainer` when it is null (#3095: a row shows no family
/// default).
///
/// Filled, its glyph is whichever of black or white reads on [fill]
/// ([readableForegroundOn]), and a thin ring keeps a pale fill apart from the
/// row. The ring is `onSurfaceVariant`, which reads at 3:1 on every row
/// background, plain, focused or hovered, in every shipped theme; `outline`
/// does not in most gallery palettes.
///
/// [DanceListTile] leads each row with it, and the Formation colours settings
/// screen previews each formation with it, so the two cannot drift apart.
/// Like [DanceFormIcon] it adds nothing to the semantics tree: the caller
/// pairs it with a label (the tile's form-name tooltip, the settings row's
/// formation name).
class DanceFormAvatar extends StatelessWidget {
  const DanceFormAvatar({
    super.key,
    required this.form,
    this.fill,
    this.ringKey,
  });

  /// Whose glyph the circle shows.
  final DanceForm form;

  /// The user's formation colour, or null for the plain circle.
  final Color? fill;

  /// The key of the ring drawn round a filled circle, for tests.
  final Key? ringKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fill = this.fill;
    final avatar = CircleAvatar(
      radius: 20,
      backgroundColor: fill ?? scheme.secondaryContainer,
      foregroundColor: fill == null
          ? scheme.onSecondaryContainer
          : readableForegroundOn(fill),
      child: DanceFormIcon(form, size: 20),
    );
    if (fill == null) return avatar;
    return DecoratedBox(
      key: ringKey,
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: scheme.onSurfaceVariant),
      ),
      child: avatar,
    );
  }
}
