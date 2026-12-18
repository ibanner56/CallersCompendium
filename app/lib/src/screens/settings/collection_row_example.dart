// Part of the Settings screen: the example row in Collection card fields.
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../data/collection_tile_fields_scope.dart';
import '../../models/dance_list_entry.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/dance_list_tile.dart';

/// A made-up dance row above the Collection card fields switches (#3098), drawn
/// by the real [DanceListTile] with [CollectionTileFieldsScope.of], so each
/// switch changes it at once, exactly as it changes the Collection's rows.
///
/// The row is labelled as an example and has a value for every field group:
/// authors, times called, formation, a status other than Active, level with
/// mixed level and mixer, a rating, a tag and a list-enabled custom field. It
/// is built from strings alone: it is never saved, reads no repository and
/// shows none of the user's data. A colour the user gave its formation
/// (Improper) shows on it, as on a real row, through the tile.
///
/// It is inert: no pointer reaches it ([IgnorePointer]), the keyboard passes
/// over it ([ExcludeFocus]), and a screen reader hears one node that says it is
/// an example, with no action, rather than the row's own reading: the tile's
/// [ListTile] always carries a tap handler, so it would be announced as a
/// button. Under it, a note says the unreadable-figures warning is not one of
/// the fields the switches hide.
class CollectionRowExample extends StatelessWidget {
  const CollectionRowExample({super.key});

  /// The example's dance ID, which the tile also keys its parts by. Not a
  /// UUID, so it can never be a stored dance's.
  static const danceId = 'collection-row-example';

  /// Kept fixed rather than [DateTime.now], so the example never changes.
  static final _epoch = DateTime.utc(2026);

  static DanceListEntry _entry(AppLocalizations l10n) => DanceListEntry(
    dance: Dance(
      id: danceId,
      title: l10n.settingsCollectionRowExampleTitle,
      form: DanceForm.contra,
      formation: const Formation(FormationShape.dupleImproper),
      status: DanceStatus.draft,
      level: DanceLevel.intermediate,
      mixedLevel: true,
      mixer: true,
      rating: 4,
      createdAt: _epoch,
      updatedAt: _epoch,
    ),
    authorNames: [l10n.settingsCollectionRowExampleAuthor],
    tagNames: [l10n.settingsCollectionRowExampleTag],
    tags: [
      (
        id: '$danceId-tag',
        name: l10n.settingsCollectionRowExampleTag,
        color: null,
      ),
    ],
    listCustomFields: [
      (
        label: l10n.settingsCollectionRowExampleCustomField,
        value: l10n.settingsCollectionRowExampleCustomFieldValue,
      ),
    ],
    // The same count under every calling-history setting, so ×4 always shows.
    callCounts: const DanceCallCounts(all: 4, performed: 4),
  );

  /// The tile's required tap handler. Nothing reaches it ([IgnorePointer]).
  static void _inert() {}

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.xxs,
          ),
          // Read as the example's own label below, not twice.
          child: ExcludeSemantics(
            child: Text(
              l10n.settingsCollectionRowExampleLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Semantics(
          key: const ValueKey(danceId),
          container: true,
          label: l10n.settingsCollectionRowExampleSemantics,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: ExcludeFocus(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.symmetric(
                      horizontal: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                  child: DanceListTile(
                    entry: _entry(l10n),
                    onTap: _inert,
                    showChevron: false,
                    visibleFields: CollectionTileFieldsScope.of(context),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xxs,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Text(
            l10n.settingsCollectionRowExampleWarningsNote,
            style: muted,
          ),
        ),
      ],
    );
  }
}
