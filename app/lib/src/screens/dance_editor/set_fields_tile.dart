import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../search/facet_labels.dart';
import '../../theme/app_shapes.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/app_dropdown_field.dart';
import '../../widgets/exclude_focus_when_collapsed.dart';
import 'dance_editor_controller.dart';
import 'editor_fields.dart';

/// Why the Finishing order field's [text] cannot be saved, or null when it
/// can: empty (not stated), or each of the first couples once
/// ([isEcdPermutation]). The field's own validator, which Save also asks of
/// the draft when the list has let go of the field (DanceEditorScreen).
String? finishingOrderFieldError(AppLocalizations l10n, String text) =>
    isEcdPermutation(text.trim())
    ? null
    : l10n.danceEditorFinishingOrderInvalid;

/// What an English dance's formation states beyond the Formation field
/// (ADR-009 D2): how many the set holds, whether it is danced in couples,
/// trios or single dancers, its minor sets, a Becket, which couples start
/// improper and the order they finish in. A panel that folds to the formation
/// in words, since most dances need nothing here.
///
/// It folds without unmounting its fields, as the setup panel it is in does,
/// so the finishing order's validator still runs on save.
class SetFieldsTile extends StatelessWidget {
  const SetFieldsTile({
    super.key,
    required this.controller,
    required this.expansionController,
    required this.openInstantly,
  });

  final DanceEditorController controller;
  final ExpansibleController expansionController;

  /// Whether the panel opens without its animation, so a field in it can be
  /// scrolled to at once.
  final bool openInstantly;

  /// The largest set the size field lists. ECDDB counts to 12 and then says
  /// "13+"; a larger size a dance already has is listed after these.
  static const int _listedSizes = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final shape = RoundedRectangleBorder(
      borderRadius: AppShapes.borderRadiusMedium,
      side: BorderSide(color: colorScheme.outlineVariant),
    );
    return ExpansionTile(
      key: const ValueKey('set-fields-tile'),
      controller: expansionController,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.danceEditorSetTitle, style: textTheme.titleSmall),
          Text(
            formationSetLabel(l10n, controller.draftFormation),
            key: const ValueKey('set-fields-summary'),
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      expansionAnimationStyle: openInstantly
          ? AnimationStyle.noAnimation
          : null,
      maintainState: true,
      shape: shape,
      collapsedShape: shape,
      tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      childrenPadding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeFocusWhenCollapsed(
          controller: expansionController,
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _fields(context, l10n),
          ),
        ),
      ],
    );
  }

  List<Widget> _fields(BuildContext context, AppLocalizations l10n) {
    final fields = controller.setFields;
    final count = fields.setSize.count;
    return [
      FieldGrid(
        children: [
          AppDropdownField<EcdSetSize>(
            key: const ValueKey('set-size-field'),
            decoration: InputDecoration(labelText: l10n.danceEditorSetSize),
            value: fields.setSize,
            entries: [
              for (final size in [EcdSetSize.unspecified, EcdSetSize.many])
                AppDropdownEntry(value: size, label: setSizeLabel(l10n, size)),
              for (var size = 1; size <= _listedSizes; size++)
                AppDropdownEntry(value: EcdSetSize.of(size), label: '$size'),
              if (count != null && count > _listedSizes)
                AppDropdownEntry(value: fields.setSize, label: '$count'),
            ],
            onChanged: controller.setSetSize,
          ),
          AppDropdownField<EcdSetUnit>(
            key: const ValueKey('set-unit-field'),
            decoration: InputDecoration(labelText: l10n.danceEditorSetUnit),
            value: fields.unit,
            entries: [
              for (final unit in EcdSetUnit.values)
                AppDropdownEntry(value: unit, label: setUnitLabel(l10n, unit)),
            ],
            onChanged: (unit) =>
                controller.setSetFields(fields.copyWith(unit: unit)),
          ),
          AppDropdownField<EcdMinorSet>(
            key: const ValueKey('minor-set-field'),
            decoration: InputDecoration(labelText: l10n.danceEditorMinorSet),
            value: fields.minorSet,
            entries: [
              for (final minor in EcdMinorSet.values)
                // A set for as many as will with no minor sets would read as
                // a duple minor (ADR-009 D8), so it is not offered there.
                if (minor != EcdMinorSet.none ||
                    fields.setSize != EcdSetSize.many ||
                    fields.minorSet == minor)
                  AppDropdownEntry(
                    value: minor,
                    label: minorSetLabel(l10n, minor),
                  ),
            ],
            onChanged: (minor) =>
                controller.setSetFields(fields.copyWith(minorSet: minor)),
          ),
          AppDropdownField<EcdBecket?>(
            key: const ValueKey('becket-field'),
            decoration: InputDecoration(labelText: l10n.danceEditorBecket),
            value: fields.becket,
            entries: [
              for (final becket in [null, ...EcdBecket.values])
                AppDropdownEntry(
                  value: becket,
                  label: becketLabel(l10n, becket),
                ),
            ],
            onChanged: (becket) =>
                controller.setSetFields(fields.copyWith(becket: () => becket)),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        l10n.danceEditorImproperCouples,
        style: Theme.of(context).textTheme.labelLarge,
      ),
      const SizedBox(height: AppSpacing.xs),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final couple in _couples(fields))
            FilterChip(
              key: ValueKey('improper-couple-$couple'),
              label: Text(l10n.commonFormationCouplesNumbered(couple)),
              selected: fields.improperCouples.contains(couple),
              onSelected: (on) => controller.setSetFields(
                fields.copyWith(
                  improperCouples: [
                    for (final other in fields.improperCouples)
                      if (other != couple) other,
                    if (on) couple,
                  ],
                ),
              ),
            ),
        ],
      ),
      if (fields.improperUnstated)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Text(
            l10n.danceEditorImproperCouplesNotStated,
            key: const ValueKey('improper-couples-not-stated'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ?_beyondSetNote(
        context,
        l10n,
        'improper-couples-beyond-set',
        fields.improperCouplesBeyondSet,
      ),
      const SizedBox(height: AppSpacing.md),
      TextFormField(
        key: const ValueKey('finishing-order-field'),
        controller: controller.finishingOrderController,
        maxLength: 9,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        keyboardType: TextInputType.number,
        validator: (value) => finishingOrderFieldError(l10n, value ?? ''),
        decoration: InputDecoration(
          labelText: l10n.danceEditorFinishingOrder,
          hintText: '3142',
          helperText: l10n.danceEditorFinishingOrderHelper,
          helperMaxLines: 3,
          errorMaxLines: 3,
          counterText: '',
        ),
        onChanged: (_) => controller.onFinishingOrderEdited(),
      ),
      ?_beyondSetNote(
        context,
        l10n,
        'finishing-couples-beyond-set',
        fields.finishingCouplesBeyondSet,
      ),
    ];
  }

  /// Says which [couples] a set of the chosen size does not have, or null when
  /// it has them all. A note, not an error: a dance as a source gives it may
  /// be saved, and the couples stay until they are unchosen.
  Widget? _beyondSetNote(
    BuildContext context,
    AppLocalizations l10n,
    String key,
    List<int> couples,
  ) {
    if (couples.isEmpty) return null;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Semantics(
        liveRegion: true,
        child: Text(
          l10n.danceEditorCouplesBeyondSet(
            controller.setFields.setSize.count!,
            coupleListLabel(l10n, couples),
          ),
          key: ValueKey(key),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
  }

  /// The couples offered as improper: each of a numbered set (the first
  /// [_listedSizes]), each of a minor set, else the first four; and any the
  /// dance already names.
  static List<int> _couples(EcdFormationFields fields) {
    final last =
        fields.setSize.count ?? int.tryParse(fields.minorSet.wireName) ?? 4;
    return {
      for (var couple = 1; couple <= last && couple <= _listedSizes; couple++)
        couple,
      ...fields.improperCouples,
    }.toList()..sort();
  }
}
