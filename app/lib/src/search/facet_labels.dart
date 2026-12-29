import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../l10n/app_localizations.dart';

// `figureParamChoices` and `figureParamSelectableChoices` live in
// compendium_core (#2325) so a saved search can judge a stored figure parameter
// by the same rule as the panel; re-exported for this file's importers.
export 'package:compendium_core/compendium_core.dart'
    show figureParamChoices, figureParamSelectableChoices;

/// Localized labels for the facet enums, for chips and dropdowns.
///
/// The facet enums live in the Flutter-free `compendium_core` package
/// (ADR-001), so they cannot carry `AppLocalizations`-aware labels themselves;
/// UI routes through these app-side helpers (mirroring
/// `collection_query_labels.dart`). The deferred export path keeps English
/// wording via the `.label` extensions in `models/dance_list_entry.dart`.
String danceFormLabel(AppLocalizations l10n, DanceForm form) => switch (form) {
  DanceForm.contra => l10n.commonDanceFormContra,
  DanceForm.ecd => l10n.commonDanceFormEcd,
  DanceForm.square => l10n.commonDanceFormSquare,
};

/// A glossary entry's stored dance [form]'s label (#1023), or [form] as
/// written for one a later build added.
String glossaryEntryFormLabel(AppLocalizations l10n, String form) {
  for (final value in DanceForm.values) {
    if (value.name == form) return danceFormLabel(l10n, value);
  }
  return form;
}

/// The one canonical glyph for the "formation" facet (the shape of the set:
/// duple, becket, triple, square, …). Deliberately **distinct** from the Matrix
/// feature's grid glyph (`Icons.grid_on_outlined`) so the two concepts never
/// read as the same thing. Always paired with a formation text label — meaning
/// is never carried by the glyph alone (`docs/research/accessibility-baseline.md`).
const IconData formationIcon = Icons.table_rows_outlined;

/// The one canonical glyph for "progression" (a figure/dance that advances
/// dancers to new neighbours). Replaces the earlier inconsistent mix of
/// `Icons.repeat` and a `¶` pilcrow across the UI. Always paired with a
/// "Progression" label/tooltip. (The plain-text and PDF exports keep the
/// typographic `¶` marker, which is a text artifact rather than a UI glyph.)
const IconData progressionIcon = Icons.repeat;

/// The dance's authors with the year it was composed, as one line for the
/// dance detail screen and the Perform card: "Pat Shaw (1951)", the names
/// alone without a [composedOn], "Composed 1651" without names, and null with
/// neither. Only the year is shown, whatever else [composedOn] holds; the
/// editor keeps the month and day.
String? authorsWithYearLabel(
  AppLocalizations l10n,
  List<String> authorNames,
  PartialDate? composedOn,
) {
  final names = joinPersonNames(
    authorNames,
    separator: l10n.commonListSeparator,
  );
  final year = composedOn?.year.toString();
  return switch ((names.isEmpty, year)) {
    (true, null) => null,
    (false, null) => names,
    (true, final year?) => l10n.danceComposedYear(year),
    (false, final year?) => l10n.danceAuthorsWithYear(names, year),
  };
}

/// Who interpreted the dance and when, as one line for the dance detail
/// screen and the Perform card: "Interpreted by Cecil Sharp (1916)", without
/// the year or the names when either is missing, and null with neither.
String? interpretersWithYearLabel(
  AppLocalizations l10n,
  List<String> interpreterNames,
  PartialDate? interpretedOn,
) {
  final names = joinPersonNames(
    interpreterNames,
    separator: l10n.commonListSeparator,
  );
  final year = interpretedOn?.year.toString();
  return switch ((names.isEmpty, year)) {
    (true, null) => null,
    (false, null) => l10n.danceInterpretedBy(names),
    (true, final year?) => l10n.danceInterpretedYear(year),
    (false, final year?) => l10n.danceInterpretedByWithYear(names, year),
  };
}

/// The glyph for a dance's Barnes reference (where its tune is printed in the
/// Barnes books). Always paired with the labelled reference text.
const IconData barnesReferenceIcon = Icons.menu_book_outlined;

/// The glyph for a dance's tune details (meter, key and tempo). Always
/// paired with the labelled [tuneDetailsLabel] text, never shown alone.
const IconData tuneDetailsIcon = Icons.music_note_outlined;

/// A dance's meter, key and tempo as one labelled line, such as
/// "Meter: 6/8 · Key: G minor · Tempo: 112 BPM", for the dance detail screen,
/// the Perform card and a program's set list. Meter or key is left out when
/// blank (after trimming), the tempo when not stated ([Dance.tempo], an
/// English dance's only); null when all are. After the meter, "Counted in 2"
/// where the dance states a beats per bar its meter does not
/// ([danceBeatsPerBarToShow], #2970), as a 4/4 dance counted in 2 does. [render] is applied to each typed
/// value, not to the labels or the tempo, so a caller can pass the dance's
/// discouraged-term rendering.
String? tuneDetailsLabel(
  AppLocalizations l10n,
  Dance dance, {
  String Function(String value)? render,
}) {
  final meter = dance.meter.trim();
  final key = dance.musicalKey.trim();
  final tempo = dance.tempo;
  final countedIn = danceBeatsPerBarToShow(dance);
  String shown(String value) => render == null ? value : render(value);
  final parts = [
    if (meter.isNotEmpty) l10n.danceMeterValue(shown(meter)),
    if (countedIn != null) l10n.danceCountedInValue(countedIn),
    if (key.isNotEmpty) l10n.danceMusicalKeyValue(shown(key)),
    if (tempo != null) l10n.danceTempoValue(tempo),
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

String progressionLabel(AppLocalizations l10n, Progression p) => switch (p) {
  Progression.none => l10n.commonProgressionNone,
  Progression.single => l10n.commonProgressionSingle,
  Progression.double => l10n.commonProgressionDouble,
  Progression.triple => l10n.commonProgressionTriple,
  Progression.quadruple => l10n.commonProgressionQuadruple,
  Progression.other => l10n.commonProgressionOther,
};

/// What a square dance record holds (ADR-007 §8.1).
String squareKindLabel(AppLocalizations l10n, SquareKind k) => switch (k) {
  SquareKind.main => l10n.squareKindMain,
  SquareKind.breakPart => l10n.squareKindBreak,
  SquareKind.patter => l10n.squareKindPatter,
};

/// How a square's main part is repeated (ADR-007 §8.1).
String squareRepeatOrderLabel(AppLocalizations l10n, SquareRepeatOrder o) =>
    switch (o) {
      SquareRepeatOrder.unstated => l10n.squareRepeatOrderUnstated,
      SquareRepeatOrder.headsHeadsSidesSides =>
        l10n.squareRepeatOrderHeadsHeadsSidesSides,
      SquareRepeatOrder.headsSidesHeadsSides =>
        l10n.squareRepeatOrderHeadsSidesHeadsSides,
      SquareRepeatOrder.allFour => l10n.squareRepeatOrderAllFour,
      SquareRepeatOrder.other => l10n.squareRepeatOrderOther,
    };

/// Who the new partner is each time through a square (ADR-007 §8.1).
/// [dialect] gives the role term for [SquareNewPartner.rightHandRole2]: the
/// stored value is role-neutral, as every square selector is. A dialect with
/// no role terms (the canonical one) reads it in larks and robins, since a
/// label naming a role token ("role2") means nothing to a reader.
String squareNewPartnerLabel(
  AppLocalizations l10n,
  SquareNewPartner p,
  Dialect dialect,
) => switch (p) {
  SquareNewPartner.unstated => l10n.squareNewPartnerUnstated,
  SquareNewPartner.none => l10n.squareNewPartnerNone,
  SquareNewPartner.corner => l10n.squareNewPartnerCorner,
  SquareNewPartner.rightHandRole2 => l10n.squareNewPartnerRightHand(
    dialect.roles['role2']?.singular ??
        Dialect.larksRobins.roles['role2']!.singular,
  ),
  SquareNewPartner.opposite => l10n.squareNewPartnerOpposite,
  SquareNewPartner.other => l10n.squareNewPartnerOther,
};

String danceStatusLabel(AppLocalizations l10n, DanceStatus s) => switch (s) {
  DanceStatus.active => l10n.commonDanceStatusActive,
  DanceStatus.deprecated => l10n.commonDanceStatusDeprecated,
  DanceStatus.broken => l10n.commonDanceStatusBroken,
  DanceStatus.draft => l10n.commonDanceStatusDraft,
  DanceStatus.variation => l10n.commonDanceStatusVariation,
};

/// Human-readable label for a difficulty level (app UI string, not a dialect
/// term). Shipped levels retain localization; custom labels are user data.
String danceLevelLabel(AppLocalizations l10n, DifficultyLevel level) {
  if (level.id == DifficultyLevel.beginnerId &&
      level.label == DifficultyLevel.beginner.label) {
    return l10n.commonDanceLevelBeginner;
  }
  if (level.id == DifficultyLevel.intermediateId &&
      level.label == DifficultyLevel.intermediate.label) {
    return l10n.commonDanceLevelIntermediate;
  }
  if (level.id == DifficultyLevel.advancedId &&
      level.label == DifficultyLevel.advanced.label) {
    return l10n.commonDanceLevelAdvanced;
  }
  return level.label;
}

/// Localized label for a [FormationShape], for chips and filters.
String formationShapeLabel(
  AppLocalizations l10n,
  FormationShape shape,
) => switch (shape) {
  FormationShape.dupleImproper => l10n.commonFormationDupleImproper,
  FormationShape.progressedImproper => l10n.commonFormationProgressedImproper,
  FormationShape.reverseProgressionImproper =>
    l10n.commonFormationReverseProgressionImproper,
  FormationShape.becketCw => l10n.commonFormationBecketCw,
  FormationShape.becketCcw => l10n.commonFormationBecketCcw,
  FormationShape.dupleProper => l10n.commonFormationDupleProper,
  FormationShape.dupleIndecent => l10n.commonFormationDupleIndecent,
  FormationShape.tripleMinor => l10n.commonFormationTripleMinor,
  FormationShape.threeFaceThree => l10n.commonFormationThreeFaceThree,
  FormationShape.fourFaceFour => l10n.commonFormationFourFaceFour,
  FormationShape.circleMixer => l10n.commonFormationCircleMixer,
  FormationShape.sicilianCircle => l10n.commonFormationSicilianCircle,
  FormationShape.scatterMixer => l10n.commonFormationScatterMixer,
  FormationShape.longways => l10n.commonFormationLongways,
  FormationShape.triplet => l10n.commonFormationTriplet,
  FormationShape.grid => l10n.commonFormationGrid,
  FormationShape.quadruplet => l10n.commonFormationQuadruplet,
  FormationShape.other => l10n.commonFormationOther,
  FormationShape.dupleMinor => l10n.commonFormationDupleMinor,
  FormationShape.threeCoupleLongways => l10n.commonFormationThreeCoupleLongways,
  FormationShape.fourCoupleLongways => l10n.commonFormationFourCoupleLongways,
  FormationShape.fiveCoupleLongways => l10n.commonFormationFiveCoupleLongways,
  FormationShape.sixCoupleLongways => l10n.commonFormationSixCoupleLongways,
  FormationShape.circle => l10n.commonFormationCircle,
  FormationShape.square => l10n.commonFormationSquare,
  FormationShape.twoCoupleSet => l10n.commonFormationTwoCoupleSet,
};

/// The formation's label without its free-text detail: the shape, marked
/// improper when ECD's proper/improper checkbox is set (ADR-006 §12, F2; a
/// contra dance never sets it, its shape already says), then what an English
/// formation states beyond that (ADR-009), such as "Longways, 8 couples, 1s &
/// 3s improper". A Becket is left out: the detail's words say it.
String formationSetLabel(AppLocalizations l10n, Formation formation) {
  final own = _ownFields(formation);
  final shape = formationShapeLabel(
    l10n,
    own == null ? formation.shape : own.namedShape,
  );
  final base =
      formation.improper && (own == null || !_namesImproperCouples(own))
      ? l10n.commonFormationImproperFlag(shape)
      : shape;
  if (own == null) return base;
  return _setFacts(l10n, own).fold(base, l10n.commonFormationWithFact);
}

/// The formation as a spreadsheet cell the CSV import reads back
/// (`_formationOf` in csv_adapter.dart): the stored shape as every version
/// writes it, then the detail, and what [formationSetLabel] would add after
/// it as words, which the import reads back into the fields
/// ([readFormationCellWords]). Any the detail already holds, as an import by version
/// 1.0.0 leaves them, are not added again.
String formationCellLabel(
  AppLocalizations l10n,
  Formation formation, {
  required String? detail,
}) {
  final own = _ownFields(formation);
  final typed = detail?.trim() ?? '';
  final said = typed.split('; ').toSet();
  final words = [
    if (typed.isNotEmpty) typed,
    if (own != null)
      for (final fact in [
        if (own.namedShape != formation.shape)
          formationShapeLabel(l10n, own.namedShape),
        ..._setFacts(l10n, own),
      ])
        if (!said.contains(fact)) fact,
  ].join('; ');
  final base = formationSetLabel(l10n, formation.withoutEcdFields());
  return words.isEmpty ? base : l10n.commonFormationWithDetail(base, words);
}

/// What an English formation states that its shape does not, or null.
EcdFormationFields? _ownFields(Formation formation) =>
    formation.fieldsJson == null ? null : formation.normalizedEcd().ecdFields;

bool _namesImproperCouples(EcdFormationFields fields) =>
    fields.improperCouples.isNotEmpty &&
    !(fields.namedShape == FormationShape.dupleMinor &&
        fields.improperCouples.length == 1 &&
        fields.improperCouples.single == 1);

/// What [fields] say that [EcdFormationFields.namedShape]'s own label does
/// not, each as a short phrase.
List<String> _setFacts(AppLocalizations l10n, EcdFormationFields fields) {
  final named = EcdFormationFields.ofFormation(Formation(fields.namedShape));
  final count = fields.setSize.count;
  return [
    if (count != null &&
        (fields.setSize != named.setSize ||
            (fields.unit != named.unit &&
                fields.unit != EcdSetUnit.unspecified)))
      switch (fields.unit) {
        EcdSetUnit.trio => l10n.commonFormationSetOfTrios(count),
        EcdSetUnit.person => l10n.commonFormationSetOfPeople(count),
        EcdSetUnit.couple ||
        EcdSetUnit.unspecified => l10n.commonFormationSetOfCouples(count),
      }
    else ...[
      if (fields.setSize == EcdSetSize.many && named.setSize != EcdSetSize.many)
        l10n.commonFormationAsManyAsWill,
      if (fields.unit == EcdSetUnit.trio) l10n.commonFormationTrios,
      if (fields.unit == EcdSetUnit.person) l10n.commonFormationSingleDancers,
    ],
    if (fields.minorSet != named.minorSet)
      if (int.tryParse(fields.minorSet.wireName) case final size?)
        l10n.commonFormationMinorSets(size),
    if (_namesImproperCouples(fields))
      l10n.commonFormationCouplesImproper(
        coupleListLabel(l10n, fields.improperCouples),
      ),
    if (fields.permutation.isNotEmpty)
      l10n.commonFormationFinishing(fields.permutation),
  ];
}

/// [formation], as the CSV import reads a cell of [formationCellLabel]'s, with
/// the words that say what its set states beyond its shape read back into its
/// fields, and the rest left as the detail.
///
/// Those words come last in the detail. They are read only where the result
/// would be written as the very same cell, so a caller's own words stay:
/// `Square — 4 couples` says no more than the shape and is never written, and
/// of `8 couples; 10 couples` only the last can be the app's.
Formation readFormationCellWords(AppLocalizations l10n, Formation formation) {
  final detail = formation.detail;
  if (detail == null || formation.fieldsJson != null) return formation;
  String cell(Formation of) =>
      csvFold(formationCellLabel(l10n, of, detail: of.detail));
  final written = cell(formation);
  final phrases = detail.split('; ');
  // A shape's name and one phrase for each of [_setFacts] is the most there is.
  final first = phrases.length > 6 ? phrases.length - 6 : 0;
  for (var typed = first; typed < phrases.length; typed++) {
    final rest = phrases.take(typed).join('; ');
    // What a shape's name says of the size, then no stated size: the words of
    // a set of none differ where the name implies one, as `Longways` implies as
    // many as will.
    for (final sizeStated in const [true, false]) {
      EcdFormationFields? fields = _impliedBy(formation, sizeStated);
      for (final phrase in phrases.skip(typed)) {
        if (fields == null) break;
        fields = _withFormationFact(l10n, fields, phrase, sizeStated);
      }
      if (fields == null) continue;
      // The shape of a set of trios or single dancers in lines is not
      // `longways`, where the words alone would say it is a Becket.
      if (fields.shape == EcdSetShape.longways &&
          formation.shape == FormationShape.other) {
        fields = fields.copyWith(becket: () => ecdBecketOf(rest));
      }
      final read = Formation(
        formation.shape,
        improper: formation.improper,
        detail: rest.isEmpty ? null : rest,
        fieldsJson: fields.encode(),
      ).normalizedEcd();
      if (cell(read) == written) return read;
    }
  }
  return formation;
}

/// What [formation]'s shape says by itself, without its size unless
/// [sizeStated].
EcdFormationFields _impliedBy(Formation formation, bool sizeStated) {
  final fields = EcdFormationFields.ofFormation(formation);
  return sizeStated ? fields : fields.copyWith(setSize: EcdSetSize.unspecified);
}

/// [fields] with the fact [phrase] states in the words of [l10n], or null when
/// it is not one of the wordings of [_setFacts] or a shape's name. The numbers
/// in [phrase] are put into each wording in turn.
EcdFormationFields? _withFormationFact(
  AppLocalizations l10n,
  EcdFormationFields fields,
  String phrase,
  bool sizeStated,
) {
  final said = csvFold(phrase);
  bool says(String words) => csvFold(words) == said;
  final digits = [
    for (final match in RegExp('[0-9]+').allMatches(phrase)) match[0]!,
  ];
  final numbers = [
    for (final text in digits)
      if (int.tryParse(text) case final number?
          when number >= 1 && number <= kMaxEcdSetSize)
        number,
  ];
  if (numbers.length == 1) {
    final number = numbers.single;
    for (final (unit, words) in [
      (EcdSetUnit.couple, l10n.commonFormationSetOfCouples(number)),
      (EcdSetUnit.trio, l10n.commonFormationSetOfTrios(number)),
      (EcdSetUnit.person, l10n.commonFormationSetOfPeople(number)),
    ]) {
      if (says(words)) {
        return fields.copyWith(setSize: EcdSetSize.of(number), unit: unit);
      }
    }
    for (final minor in EcdMinorSet.values) {
      if (minor.wireName == '$number' &&
          says(l10n.commonFormationMinorSets(number))) {
        return fields.copyWith(minorSet: minor);
      }
    }
  }
  if (numbers.isNotEmpty &&
      numbers.length == digits.length &&
      says(
        l10n.commonFormationCouplesImproper(coupleListLabel(l10n, numbers)),
      )) {
    return fields.copyWith(improperCouples: numbers);
  }
  if (digits.length == 1 &&
      isEcdPermutation(digits.single) &&
      says(l10n.commonFormationFinishing(digits.single))) {
    return fields.copyWith(permutation: digits.single);
  }
  if (says(l10n.commonFormationAsManyAsWill)) {
    return fields.copyWith(setSize: EcdSetSize.many);
  }
  if (says(l10n.commonFormationTrios)) {
    return fields.copyWith(unit: EcdSetUnit.trio);
  }
  if (says(l10n.commonFormationSingleDancers)) {
    return fields.copyWith(unit: EcdSetUnit.person);
  }
  // A set of trios or of single dancers is stored as `other`, and its shape is
  // one of the words.
  if (fields.shape == EcdSetShape.other) {
    for (final shape in const [
      FormationShape.longways,
      FormationShape.circle,
      FormationShape.sicilianCircle,
      FormationShape.square,
    ]) {
      if (says(formationShapeLabel(l10n, shape))) {
        // It is the first of the words, and the ones after it leave out what
        // the name says by itself, such as as many as will.
        return _impliedBy(
          Formation(shape),
          sizeStated,
        ).copyWith(improperUnstated: fields.improperUnstated);
      }
    }
  }
  return null;
}

/// Everything a formation's fields state, each with its field's name in the
/// editor, for two versions [formationLabel] words alike: it leaves out what
/// goes without saying, such as "No minor sets", a Becket's direction and
/// whether a numbered set's unit is stated.
List<String> formationFieldTexts(AppLocalizations l10n, Formation formation) {
  final fields = formation.fields;
  final notStated = l10n.danceEditorSetNotStated;
  return [
    for (final (name, value) in [
      (l10n.danceEditorSetSize, setSizeLabel(l10n, fields.setSize)),
      (l10n.danceEditorSetUnit, setUnitLabel(l10n, fields.unit)),
      (l10n.danceEditorMinorSet, minorSetLabel(l10n, fields.minorSet)),
      (l10n.danceEditorBecket, becketLabel(l10n, fields.becket)),
      if (fields.improper)
        (
          l10n.danceEditorImproperCouples,
          fields.improperCouples.isEmpty
              ? notStated
              : coupleListLabel(l10n, fields.improperCouples),
        ),
    ])
      l10n.syncConflictFieldValue(name, value),
  ];
}

/// The More about the set values, as the dance editor's panel and the filter
/// list them.
String setSizeLabel(AppLocalizations l10n, EcdSetSize size) =>
    size == EcdSetSize.many
    ? l10n.danceEditorSetSizeMany
    : size.count?.toString() ?? l10n.danceEditorSetNotStated;

String setUnitLabel(AppLocalizations l10n, EcdSetUnit unit) => switch (unit) {
  EcdSetUnit.couple => l10n.danceEditorSetUnitCouples,
  EcdSetUnit.trio => l10n.danceEditorSetUnitTrios,
  EcdSetUnit.person => l10n.danceEditorSetUnitPeople,
  EcdSetUnit.unspecified => l10n.danceEditorSetNotStated,
};

String minorSetLabel(AppLocalizations l10n, EcdMinorSet minor) =>
    switch (minor) {
      EcdMinorSet.none => l10n.danceEditorMinorSetNone,
      EcdMinorSet.unspecified => l10n.danceEditorSetNotStated,
      _ => minor.wireName,
    };

String becketLabel(AppLocalizations l10n, EcdBecket? becket) =>
    switch (becket) {
      null => l10n.danceEditorBecketNone,
      EcdBecket.clockwise => l10n.danceEditorBecketClockwise,
      EcdBecket.counterclockwise => l10n.danceEditorBecketCounterclockwise,
      EcdBecket.unspecified => l10n.danceEditorBecketDirectionNotStated,
    };

/// Couples by number as callers write them: "1s", "1s and 3s", "1s, 2s and 4s".
String coupleListLabel(AppLocalizations l10n, List<int> couples) {
  final names = [
    for (final couple in couples) l10n.commonFormationCouplesNumbered(couple),
  ];
  if (names.length == 1) return names.single;
  return l10n.commonFormationCouplesPair(
    names.sublist(0, names.length - 1).join(l10n.commonListSeparator),
    names.last,
  );
}

/// Full formation label, including free-text [Formation.detail] if present.
/// The detail is untrusted user text; it flows through a gen-l10n placeholder
/// and is rendered as plain text by the caller.
String formationLabel(AppLocalizations l10n, Formation formation) {
  final base = formationSetLabel(l10n, formation);
  final detail = formation.detail?.trim();
  return (detail == null || detail.isEmpty)
      ? base
      : l10n.commonFormationWithDetail(base, detail);
}

/// Full formation label with the detail rendered through the active dialect.
String formationDisplayLabel(
  AppLocalizations l10n,
  Formation formation,
  FigureRenderer renderer,
  Dialect dialect, {
  required bool canonicalizeDiscouragedTerms,
}) {
  final base = formationSetLabel(l10n, formation);
  final detail = formationDetailText(
    formation,
    renderer,
    dialect,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
  );
  return detail == null ? base : l10n.commonFormationWithDetail(base, detail);
}

/// The formation's free-text detail in the active dialect, or null when it has
/// none.
String? formationDetailText(
  Formation formation,
  FigureRenderer renderer,
  Dialect dialect, {
  required bool canonicalizeDiscouragedTerms,
}) {
  final detail = formation.detail?.trim();
  if (detail == null || detail.isEmpty) return null;
  return canonicalizeDiscouragedTerms
      ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(detail, dialect)
      : renderer.renderFreeText(detail, dialect);
}

/// Turns `role1s` → `role1s`, `rightDiagonal` → `right diagonal`,
/// `threeQuarter` → `three quarter` for display.
///
/// Lives here rather than beside the figure param editor because it is the
/// shared presentation primitive for figure-param vocabulary: the dance editor
/// and the Advanced-search facet must label the same canonical token the same
/// way (issue #741), and the dialect editor labels its dancer-substitution rows
/// with it too (issue #832). `figure_param_editors.dart` re-exports it so its
/// existing importers are unaffected.
///
/// Not dialect-aware by design — callers that need a dialect term reach for
/// [FigureRenderer.displayToken] (or [FigureRenderer.singleDancerDefaultTerm])
/// and fall back to this.
///
/// A capital that starts a word after a one-letter capital word is a break
/// too (`inARing` -> "in a ring"), as in the core renderer's humanizer.
String humanizeToken(String token) =>
    token.replaceAllMapped(_camelBoundary, (_) => ' ').toLowerCase();

final RegExp _camelBoundary = RegExp(
  r'(?<=[a-z])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])',
);

/// The balances whose `formationText` is a shape's words (contra v41, ECD v2;
/// #2809), aliases included.
const Set<String> _balanceMoves = {
  'balance',
  'balance_the_ring',
  'ecd_balance',
  'ecd_balance_ring',
};

/// Human-readable label for a figure parameter's KEY (`meetTarget` -> "meet
/// target"), for field labels and the facet's "Any <param>" option.
///
/// The taxonomy carries no display name for a param key ([ParamSpec] has no
/// `label`), and it declares dozens of them. Canonical keys are therefore
/// humanized by default, while context-specific localized overrides can be
/// defined here when a UI label differs for a particular move. Keeping both
/// paths centralized ensures the dance editor and search surfaces stay aligned.
///
/// [params] are the figure's, for a label that names a sibling's value: an
/// English set's [ecdSetBothSidesParam] reads "and right" while the set goes
/// to the left first, "and left" while it goes to the right, and "both sides"
/// while no side is chosen or [params] are not given (#2850). A contra hey's
/// ricochet flags name the dancers its line names, in [dialect] (#3199): give
/// both, with a figure's params as [Taxonomy.effectiveParams] reads them, so
/// a pass it leaves out is the one its line shows. Without them, or where they
/// leave the dancers open (a search row that states no pass), those labels say
/// "first pair" and "second pair".
String figureParamKeyLabel(
  AppLocalizations l10n,
  String paramKey, {
  String? moveId,
  Map<String, Object?>? params,
  Dialect? dialect,
}) {
  if (moveId == 'ecd_set' && paramKey == ecdSetBothSidesParam) {
    return switch (params?['direction']) {
      'left' => l10n.figureParamSetAndRight,
      'right' => l10n.figureParamSetAndLeft,
      _ => l10n.figureParamSetBothSides,
    };
  }
  if (moveId == 'facing_star' && paramKey == 'who') {
    return l10n.figureParamFacingStarBackingUp;
  }
  if (_heyParamLabel(l10n, paramKey, moveId, params, dialect)
      case final label?) {
    return label;
  }
  // A forward and back's `custom` formation, in the caller's words (#2808).
  // A balance's custom shape (#2809) shares the key but names no dancers, so
  // it keeps the humanized key ("formation text").
  if (paramKey == forwardAndBackFormationTextParam &&
      !_balanceMoves.contains(moveId)) {
    return l10n.figureParamFormationText;
  }
  return humanizeToken(paramKey);
}

/// The hey family's own words for its params (#3120, F29), whose keys are
/// storage names (`pass1`, `rico3`, `who2`) that humanize to nothing a
/// caller says. Each label is the meaning the taxonomy's comments and the
/// renderer's wording give the param for that move; a key with no entry
/// here keeps the humanized key. Display only: the keys are unchanged.
String? _heyParamLabel(
  AppLocalizations l10n,
  String paramKey,
  String? moveId,
  Map<String, Object?>? params,
  Dialect? dialect,
) {
  if (moveId == null) return null;
  // The shoulder of a hey's first pass ("right shoulder to start"), in
  // every hey that states one (the square hey's comment: "The shoulder of
  // the first pass").
  if (paramKey == 'shoulder' && moveId.contains('hey')) {
    return l10n.figureParamHeyShoulderToStart;
  }
  return switch ((moveId, paramKey)) {
    // The contra hey's `pass1` and `pass2`, and the circular hey's `who` and
    // `who2`, are who passes first and who second. Where each pass happens
    // depends on who makes it, so the label does not say.
    ('hey', 'pass1') || ('circular_hey', 'who') => l10n.figureParamHeyFirstPass,
    ('hey', 'pass2') ||
    ('circular_hey', 'who2') => l10n.figureParamHeySecondPass,
    // A hey is run until its target meet; a half or full one is danced whole
    // and ends facing them (v42). Where no length is stated, as in a search
    // for a hey of any length, the label is the general one; the figure editor
    // passes the length its line reads.
    ('hey', 'meetTarget') =>
      const {'half', 'full'}.contains(params?['length'])
          ? l10n.figureParamHeyEndsFacing
          : l10n.figureParamHeyUntilMeeting,
    ('hey', 'rico1' || 'rico2' || 'rico3' || 'rico4') => _heyRicochetLabel(
      l10n,
      paramKey,
      params,
      dialect,
    ),
    // "start with {who} passing {whom}": the dolphin hey's `whom` is its
    // lead (dolphin) dancer; the hey for three's is the one passed first.
    ('dolphin_hey' || 'hey_for_three', 'who') => l10n.figureParamHeyStarts,
    ('dolphin_hey', 'whom') => l10n.figureParamHeyDolphin,
    ('hey_for_three', 'whom') => l10n.figureParamHeyPassedFirst,
    _ => null,
  };
}

/// A contra hey's ricochet switch: the dancers its line names, else the pair
/// by its order.
String _heyRicochetLabel(
  AppLocalizations l10n,
  String flag,
  Map<String, Object?>? params,
  Dialect? dialect,
) {
  final dancers = params == null || dialect == null
      ? null
      : _heyRenderer.heyRicochetDancers(flag, params, dialect);
  if (dancers != null) {
    return switch (flag) {
      'rico1' || 'rico2' => l10n.figureParamHeyRicochetFirstTime(dancers),
      _ => l10n.figureParamHeyRicochetSecondTime(dancers),
    };
  }
  return switch (flag) {
    'rico1' => l10n.figureParamHeyRicochetFirstPairFirstTime,
    'rico2' => l10n.figureParamHeyRicochetSecondPairFirstTime,
    'rico3' => l10n.figureParamHeyRicochetFirstPairSecondTime,
    _ => l10n.figureParamHeyRicochetSecondPairSecondTime,
  };
}

final FigureRenderer _heyRenderer = FigureRenderer(contraTaxonomy);

/// Display label for a single figure-param [choice].
///
/// THE one labelling path for figure-param vocabulary, shared by the dance
/// editor's `FigureParamEditor` and the Advanced-search facet's param
/// dropdowns. Extracted so the two cannot drift: before issue #741 the facet
/// rendered raw canonical tokens (`role1s`) while the editor rendered the same
/// token through the user's dialect ("Larks" / "Gents").
///
/// Dancer sets/pairs are dialect vocabulary and route through
/// [FigureRenderer.displayToken]; every other kind is structural vocabulary and
/// is humanized, but for a value that names a role (the hall enders
/// `rightHandHigh` and `rightHandHighRole2`), which reads with the dialect's role term
/// ([FigureRenderer.choiceWords]). The single-dancer identities (`twosRole2`) are dancer
/// vocabulary too, and read as `<ordinal> <role term>` unless the dialect
/// rewords them — before issue #832 they fell through to humanization and this
/// picker showed `twos role2`. The stored value is always the canonical token
/// regardless of the label shown.
String figureParamChoiceLabel(
  AppLocalizations l10n,
  ParamSpec spec,
  Dialect dialect,
  String choice,
) {
  // Defensive: the sentinel is filtered out of every pickable list by
  // [figureParamSelectableChoices], so this branch is only reached when
  // labelling a param's CURRENT unstated state — never a menu entry. Gated on
  // the spec admitting it so a free-`text` param whose value happens to be the
  // word "unspecified" is still shown verbatim.
  if (choice == ParamVocab.unspecified && paramAdmitsUnspecified(spec)) {
    return l10n.danceEditorParamNotStated;
  }
  // A fraction of `other` states its amount in a sibling param (#2120); as a
  // value on its own it means "some amount no named fraction states".
  if (spec.kind == ParamKind.fraction && choice == 'other') {
    return l10n.figureParamFractionOther;
  }
  final isDancerKind =
      spec.kind == ParamKind.dancerSet ||
      spec.kind == ParamKind.dancerPair ||
      spec.kind == ParamKind.dancerList;
  return isDancerKind
      ? FigureRenderer.displayToken(
          choice,
          // A list's token is labelled as a dancer set's (ECD's `who`).
          spec.kind == ParamKind.dancerList
              ? ParamSpec(
                  ParamKind.dancerSet,
                  defaultValue: null,
                  choices: spec.choices,
                )
              : spec,
          dialect,
        )
      : FigureRenderer.choiceWords(choice, dialect);
}
