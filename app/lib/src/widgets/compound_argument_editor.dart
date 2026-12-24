import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../search/facet_labels.dart';
import 'figure_param_editors.dart';

/// The values [args] gives [definition]'s parameters, labelled as their
/// editors label them and comma-separated, in the order the parameters are
/// declared: "neighbors, right".
String compoundArgumentsText(
  AppLocalizations l10n,
  CompoundDefinition definition,
  Map<String, Object?> args,
  Dialect dialect,
) => [
  for (final param in definition.params)
    switch (args[param.key]) {
      // "Not stated", as the argument's own editor shows it: a sentinel the
      // spec built below does not list would otherwise read "unspecified".
      ParamVocab.unspecified when param.kind != ParamKind.text =>
        l10n.danceEditorParamNotStated,
      final String value => figureParamChoiceLabel(
        l10n,
        ParamSpec(param.kind, defaultValue: null),
        dialect,
        value,
      ),
      true => l10n.commonYes,
      false => l10n.commonNo,
      null => l10n.danceEditorParamNotStated,
      final Object value => '$value',
    },
].join(', ');

final FigureRenderer _renderer = FigureRenderer(contraTaxonomy);

/// A stored compound shorthand ([CompoundShorthand.toJson]) as one line, from
/// the stored value alone, where its figure's definition is not at hand (the
/// sync conflict view): the figure's name and each value, readable and in the
/// dialect's words, in the order stored. Null when [value] is not one.
String? compoundShorthandValueText(
  AppLocalizations l10n,
  Object? value,
  Dialect dialect,
) {
  if (value case {
    'name': final String name,
    'args': final Map<Object?, Object?> args,
  }) {
    final shown = _renderer.renderFreeText(name, dialect);
    if (args.isEmpty) return shown;
    final values = [
      for (final v in args.values)
        switch (v) {
          ParamVocab.unspecified => l10n.danceEditorParamNotStated,
          // A dancer token in the dialect's words, single dancers included.
          final String text when ParamVocab.dancerSets.contains(text) =>
            FigureRenderer.displayToken(
              text,
              const ParamSpec(ParamKind.dancerSet, defaultValue: null),
              dialect,
            ),
          final String text => FigureRenderer.choiceWords(
            _renderer.renderFreeText(text, dialect),
            dialect,
          ),
          true => l10n.commonYes,
          false => l10n.commonNo,
          _ => '$v',
        },
    ];
    return l10n.danceEditorCompoundSummary(shown, values.join(', '));
  }
  return null;
}

/// The editor for one argument of one of the user's compound figures (#709):
/// the parameter's kind's own editor, its choices narrowed to the values the
/// compound accepts ([allowedValues]).
///
/// Used by a compound placeholder row in the dance editor and by the compound
/// shorthand editor, so both offer the same values. A stored value the
/// compound no longer accepts, or a missing one, is never replaced by the
/// editor itself, and is never shown as a value it holds: a list or a rotation
/// asks for a choice in place of a value, and every other kind's editor has a
/// line beneath it asking for one. "Not stated" is shown only when it is the
/// value.
class CompoundArgumentEditor extends StatelessWidget {
  const CompoundArgumentEditor({
    super.key,
    required this.keyPrefix,
    required this.definition,
    required this.param,
    required this.value,
    required this.onChanged,
    required this.dialect,
    this.mixer = false,
    this.formationShape,
    this.taxonomy,
  });

  /// Stem of the editor's key: it is `<keyPrefix>-<param key>`.
  final String keyPrefix;
  final CompoundDefinition definition;
  final CompoundParam param;
  final Object? value;
  final ValueChanged<Object?> onChanged;
  final Dialect dialect;
  final bool mixer;

  /// The dance's formation (#2907): the four-face-four relationships
  /// ([ParamVocab.fourFaceFourRelationships]) are offered only in a
  /// four-face-four or three-face-three, as [mixer] gates the partner series.
  final FormationShape? formationShape;

  /// Defaults to the shipped taxonomy.
  final Taxonomy? taxonomy;

  /// The kinds whose values are a list of strings the editor offers.
  static const Set<ParamKind> _listed = {
    ParamKind.dancerSet,
    ParamKind.dancerPair,
    ParamKind.handedness,
    ParamKind.shoulder,
    ParamKind.spinDirection,
    ParamKind.fraction,
    ParamKind.direction,
    ParamKind.choice,
  };

  @override
  Widget build(BuildContext context) {
    final allowed = allowedValues(
      definition,
      param.key,
      taxonomy ?? contraTaxonomy,
    );
    final listed = _listed.contains(param.kind);
    final editor = FigureParamEditor(
      keyPrefix: keyPrefix,
      paramKey: param.key,
      spec: ParamSpec(
        param.kind,
        defaultValue: null,
        choices: switch (param.kind) {
          _ when listed && allowed != null => [
            for (final v in allowed)
              if (v is String &&
                  (param.kind != ParamKind.fraction ||
                      offersFractionChoice(v, value)))
                v,
          ],
          // Listing the sentinel is how a rotation or a count of places admits
          // "not stated": its stepper or field then shows that state (an empty
          // places field, v39), rather than a number it never held.
          ParamKind.rotation || ParamKind.places
              when allowed?.contains(ParamVocab.unspecified) ?? false =>
            const [ParamVocab.unspecified],
          _ => null,
        },
        // The field stops at the largest count every slot takes, so a slot
        // with a lower maximum (`zig_zag.places`, 1 to 5, taxonomy v41) is
        // not offered counts it would refuse.
        maxPlaces: param.kind == ParamKind.places
            ? allowed?.whereType<int>().fold<int?>(
                null,
                (max, v) => max == null || v > max ? v : max,
              )
            : null,
        // Half a place (#2919, a veer) where every slot takes it, so an
        // argument seeded from a veer template shows ½ and can be picked
        // again, not a whole-number field showing 1.
        halfPlace:
            param.kind == ParamKind.places &&
            (allowed?.contains(halfPlaceValue) ?? false),
        // No places (a loop, v41) where every slot takes it, so an argument
        // bound only to a cast's places can be set to 0.
        zeroPlace:
            param.kind == ParamKind.places && (allowed?.contains(0) ?? false),
      ),
      dialect: dialect,
      mixer: mixer,
      formationShape: formationShape,
      value: value,
      // A value the compound no longer accepts stays as it is, not replaced
      // by opening the editor, so the caller keeps saying it can't be used
      // until the user chooses another.
      correctsValue: false,
      onChanged: onChanged,
    );
    // A list and a rotation ask for a choice themselves; every other kind's
    // editor shows a fallback (1, 0, off, empty) for a value it can't show, so
    // say so here.
    final accepted = allowed == null
        ? value is String
        : allowed.contains(value);
    if (listed || accepted || param.kind == ParamKind.rotation) return editor;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        editor,
        Text(
          AppLocalizations.of(context).danceEditorParamChooseValue,
          key: ValueKey('$keyPrefix-${param.key}-choose'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.error,
          ),
        ),
      ],
    );
  }
}
