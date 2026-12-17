import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart' show Key;

import '../../l10n/app_localizations.dart';
import 'collection_data.dart';
import 'facet_labels.dart';
import '../widgets/active_criteria_row.dart';

/// The Filters selections in [facets] as criteria for the row of active
/// criteria (#3087), one per selected value, in the order the Filters panel
/// lists its sections, each named "{filter}: {value}" from the same labels the
/// panel uses.
///
/// Read from [facets] itself on every build, so the row cannot disagree with
/// the query. A history scope shows only while it applies
/// ([FacetSelections.scopesApply]), as the Filters count counts it; a custom
/// text or number filter only while it holds a value
/// ([TextFacetState.isEffective]). Every criterion's removal changes only its
/// own selection and then calls [onChanged], which re-runs the search; text,
/// tempo and number filters are removed through
/// [FacetSelections.clearFacets], so the panel's fields empty too.
///
/// [panel] is the Filters tool's key, which "+N more" opens; [formatDate]
/// writes a **Since** date as the panel's chip does; [deletedCustomFieldNames]
/// names a deleted custom field a saved search still filters on.
List<SearchCriterion> activeFacetCriteria({
  required AppLocalizations l10n,
  required FacetSelections facets,
  required CollectionData data,
  required Key panel,
  required String Function(DateTime date) formatDate,
  required void Function() onChanged,
  Map<String, String> deletedCustomFieldNames = const {},
}) {
  final out = <SearchCriterion>[];
  void add(
    String id,
    String facet,
    String? value,
    void Function() remove, {
    String? spokenValue,
  }) {
    out.add(
      SearchCriterion(
        id: id,
        label: value == null ? facet : l10n.searchCriterionLabel(facet, value),
        semanticsLabel: spokenValue == null
            ? null
            : l10n.searchCriterionLabel(facet, spokenValue),
        panel: panel,
        onRemove: () {
          remove();
          onChanged();
        },
      ),
    );
  }

  final missing = l10n.collectionFacetMissingValue;

  for (final form in facets.forms.toList()) {
    add(
      'form-${form.name}',
      l10n.collectionFacetType,
      danceFormLabel(l10n, form),
      () => facets.forms.remove(form),
    );
  }
  for (final shape in facets.formations.toList()) {
    add(
      'formation-${shape.name}',
      l10n.collectionFacetFormation,
      formationShapeLabel(l10n, shape),
      () => facets.formations.remove(shape),
    );
  }
  for (final p in facets.progressions.toList()) {
    add(
      'progression-${p.name}',
      l10n.commonProgression,
      progressionLabel(l10n, p),
      () => facets.progressions.remove(p),
    );
  }
  for (final s in facets.statuses.toList()) {
    add(
      'status-${s.name}',
      l10n.collectionFacetStatus,
      danceStatusLabel(l10n, s),
      () => facets.statuses.remove(s),
    );
  }
  final levelsById = {for (final l in data.allLevels) l.id: l};
  // In the configured order, then any the configuration no longer has.
  final levelIds = [
    for (final l in data.allLevels)
      if (facets.levels.contains(l.id)) l.id,
    for (final id in facets.levels)
      if (!levelsById.containsKey(id)) id,
  ];
  for (final id in levelIds) {
    add('level-$id', l10n.collectionFacetLevel, switch (levelsById[id]) {
      final level? => danceLevelLabel(l10n, level),
      null => missing,
    }, () => facets.levels.remove(id));
  }
  if (facets.mixedLevel case final mixed?) {
    add(
      'mixed-level',
      l10n.commonMixedLevel,
      mixed ? null : l10n.commonNo,
      () => facets.mixedLevel = null,
    );
  }
  if (facets.mixer case final mixer?) {
    add(
      'mixer',
      l10n.commonMixer,
      mixer ? null : l10n.commonNo,
      () => facets.mixer = null,
    );
  }
  if (facets.minRating case final min?) {
    add(
      'min-rating',
      l10n.collectionFacetMinRating,
      l10n.collectionFacetMinRatingChip(min),
      () => facets.minRating = null,
      spokenValue: l10n.searchCriterionRatingSpoken(min),
    );
  }
  for (final called in [true, false]) {
    if (!facets.callStatuses.contains(called)) continue;
    add(
      called ? 'call-status-called' : 'call-status-not-called',
      l10n.collectionFacetCallStatus,
      called ? l10n.collectionFacetCalled : l10n.collectionFacetNotCalled,
      () => facets.callStatuses.remove(called),
    );
  }
  if (facets.scopesApply) {
    if (facets.historyVenue != null) {
      add(
        'history-venue',
        l10n.collectionFacetVenue,
        facets.historyVenueLabel ?? l10n.collectionFacetVenueUnnamed,
        () => facets.setHistoryVenue(null),
      );
    }
    if (facets.historyMonths case final months?) {
      add(
        'history-within',
        l10n.collectionFacetWithin,
        l10n.collectionFacetWithinMonths(months),
        () => facets.setHistoryMonths(null),
      );
    } else if (facets.historySince case final since?) {
      add(
        'history-within',
        l10n.collectionFacetWithin,
        l10n.collectionFacetWithinSinceDate(formatDate(since)),
        () => facets.setHistorySince(null),
      );
    }
  }
  for (final id in facets.authorIds.toList()) {
    add(
      'author-$id',
      l10n.collectionFacetAuthor,
      data.choreographerNames[id] ?? missing,
      () => facets.authorIds.remove(id),
    );
  }
  for (final tune in facets.tunes.toList()) {
    add(
      'tune-$tune',
      l10n.searchCriterionTune,
      tune,
      () => facets.tunes.remove(tune),
    );
  }
  for (final meter in facets.meters.toList()) {
    add(
      'meter-$meter',
      l10n.collectionFacetMeter,
      meter,
      () => facets.meters.remove(meter),
    );
  }
  for (final key in facets.musicalKeys.toList()) {
    add(
      'key-$key',
      l10n.collectionFacetMusicalKey,
      key,
      () => facets.musicalKeys.remove(key),
    );
  }
  if (facets.hasTempo) {
    final min = facets.tempoMin;
    final max = facets.tempoMax;
    add(
      'tempo',
      l10n.collectionFacetTempo,
      switch ((min, max)) {
        (final min?, final max?) => l10n.searchCriterionTempoRange(min, max),
        (final min?, null) => l10n.searchCriterionTempoAtLeast(min),
        (null, final max?) => l10n.searchCriterionTempoAtMost(max),
        (null, null) => '',
      },
      () => facets.clearFacets({CollectionFacetIds.tempo}),
      spokenValue: (min != null && max != null)
          ? l10n.searchCriterionTempoRangeSpoken(min, max)
          : null,
    );
  }
  if (facets.untagged) {
    add(
      'untagged',
      l10n.collectionFacetUntagged,
      null,
      () => facets.untagged = false,
    );
  }
  for (final id in facets.tagIds.toList()) {
    add(
      'tag-$id',
      l10n.searchCriterionTag,
      data.allTagNames[id] ?? missing,
      () => facets.setTag(id, selected: false),
    );
  }
  for (final id in facets.sourceIds.toList()) {
    add(
      'source-$id',
      l10n.collectionFacetSource,
      data.sourceTitles[id] ?? missing,
      () => facets.sourceIds.remove(id),
    );
  }

  // Custom fields, in the order the collection lists them, then any a saved
  // search names that no longer exists.
  final defsById = {for (final d in data.customFieldDefs) d.id: d};
  final fieldIds = <String>[
    for (final d in data.customFieldDefs) d.id,
    ...{
      ...facets.choiceValues.keys,
      ...facets.booleanValues.keys,
      ...facets.textValues.keys,
      ...facets.numberValues.keys,
    }.where((id) => !defsById.containsKey(id)).toList()..sort(),
  ];
  for (final id in fieldIds) {
    final name = defsById[id]?.label ?? deletedCustomFieldNames[id] ?? missing;
    void clearField() => facets.clearFacets({customFieldFacetId(id)});
    for (final choice
        in (facets.choiceValues[id] ?? const <String>{}).toList()) {
      add('cf-$id-choice-$choice', name, choice, () {
        final set = facets.choiceValues[id];
        set?.remove(choice);
        if (set != null && set.isEmpty) facets.choiceValues.remove(id);
      });
    }
    if (facets.booleanValues[id] case final value?) {
      add(
        'cf-$id-bool',
        name,
        value ? l10n.commonYes : l10n.commonNo,
        () => facets.booleanValues.remove(id),
      );
    }
    if (facets.textValues[id] case final state? when state.isEffective) {
      add(
        'cf-$id-text',
        name,
        l10n.searchCriterionOpValue(
          state.op == CustomFieldOp.equals
              ? l10n.collectionFacetOpEquals
              : l10n.collectionFacetOpContains,
          state.value.trim(),
        ),
        clearField,
      );
    }
    if (facets.numberValues[id] case final state? when state.isEffective) {
      final lo = _number(state.lo);
      final hi = _number(state.hi ?? state.lo);
      add(
        'cf-$id-number',
        name,
        switch (state.op) {
          CustomFieldOp.between => l10n.searchCriterionNumberRange(lo, hi),
          CustomFieldOp.lt => l10n.searchCriterionOpValue(
            l10n.collectionFacetNumOpLt,
            lo,
          ),
          CustomFieldOp.gt => l10n.searchCriterionOpValue(
            l10n.collectionFacetNumOpGt,
            lo,
          ),
          _ => l10n.searchCriterionOpValue(l10n.collectionFacetNumOpEq, lo),
        },
        clearField,
        spokenValue: switch (state.op) {
          CustomFieldOp.between => l10n.searchCriterionNumberRangeSpoken(
            lo,
            hi,
          ),
          CustomFieldOp.lt => l10n.searchCriterionLessThan(lo),
          CustomFieldOp.gt => l10n.searchCriterionGreaterThan(lo),
          _ => l10n.searchCriterionEqualTo(lo),
        },
      );
    }
  }
  return out;
}

/// The By phrase rows in [selections] as criteria for the row of active
/// criteria (#3087), one per move, in the order the By phrase panel lists its
/// phrases ([sectionLabels], then any other phrase that holds a pick), each
/// phrase's "figures match" moves before its "but do not match" ones: "Phrase
/// 1: Balance", "Not in phrase 1: Swing". A phrase outside the standard four
/// is named by its own label ("C1: Balance"). Each removes only its own move,
/// then calls [onChanged]. [moveName] names a move as the panel's chips do.
List<SearchCriterion> activeByPhraseCriteria({
  required AppLocalizations l10n,
  required ByPhraseSelections selections,
  required List<String> sectionLabels,
  required Key panel,
  required String Function(String moveId) moveName,
  required void Function() onChanged,
}) {
  final offered = sectionLabels.toSet();
  final phrases = [
    ...sectionLabels,
    ...{
      for (final picks in [selections.match, selections.exclude])
        for (final MapEntry(:key, :value) in picks.entries)
          if (value.isNotEmpty && !offered.contains(key)) key,
    }.toList()..sort(),
  ];
  final out = <SearchCriterion>[];
  for (final phrase in phrases) {
    final index = PhraseStructure.standard.labels.indexOf(phrase);
    for (final (exclude, picks) in [
      (false, selections.match),
      (true, selections.exclude),
    ]) {
      for (final move in (picks[phrase] ?? const <String>[]).toList()) {
        final name = moveName(move);
        out.add(
          SearchCriterion(
            id: '${exclude ? 'not' : 'in'}-$phrase-$move',
            label: switch ((exclude, index < 0)) {
              (false, false) => l10n.searchCriterionPhraseMatch(
                index + 1,
                name,
              ),
              (true, false) => l10n.searchCriterionPhraseExclude(
                index + 1,
                name,
              ),
              (false, true) => l10n.searchCriterionNamedPhraseMatch(
                phrase,
                name,
              ),
              (true, true) => l10n.searchCriterionNamedPhraseExclude(
                phrase,
                name,
              ),
            },
            panel: panel,
            // As the panel's own chip does: the move leaves the list the
            // panel edits, which stays in place.
            onRemove: () {
              picks[phrase]?.remove(move);
              onChanged();
            },
          ),
        );
      }
    }
  }
  return out;
}

/// A number as the number field shows it: no ".0" on a whole number.
String _number(num value) =>
    value == value.truncate() ? value.truncate().toString() : value.toString();
