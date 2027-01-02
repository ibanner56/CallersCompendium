import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';

import 'figure_draft.dart';
import 'line_reading.dart';

// ---------------------------------------------------------------------------
// FigureDraftSnapshot — immutable copy of a [FigureDraft]'s mutable fields.
// ---------------------------------------------------------------------------

@immutable
class FigureDraftSnapshot {
  const FigureDraftSnapshot({
    required this.id,
    required this.move,
    required this.params,
    required this.note,
    required this.progression,
    required this.schemaVersion,
    this.beatsTouched = false,
    this.assumedSubject = false,
    this.enteredNew = false,
    this.placeBeats,
    this.customOrigin = CustomOrigin.userEntered,
    this.uncounted = false,
    this.phraseLabel,
    this.walkthroughOverride,
    this.wordingOverride,
    this.meanwhileSides,
    this.modifierFigures,
    this.sequenceFigures,
    this.compound,
    this.readFrom,
  });

  factory FigureDraftSnapshot.fromDraft(FigureDraft draft) =>
      FigureDraftSnapshot(
        id: draft.id,
        move: draft.move,
        params: Map.unmodifiable(Map<String, Object?>.of(draft.params)),
        note: draft.note,
        progression: draft.progression,
        schemaVersion: draft.schemaVersion,
        beatsTouched: draft.beatsTouched,
        assumedSubject: draft.assumedSubject,
        enteredNew: draft.enteredNew,
        placeBeats: draft.placeBeats,
        customOrigin: draft.customOrigin,
        uncounted: draft.uncounted,
        phraseLabel: draft.phraseLabel,
        walkthroughOverride: draft.walkthroughOverride,
        wordingOverride: draft.wordingOverride,
        meanwhileSides: draft.meanwhileSides == null
            ? null
            : List.unmodifiable(
                draft.meanwhileSides!.map(FigureDraftSnapshot.fromDraft),
              ),
        modifierFigures: draft.modifierFigures == null
            ? null
            : List.unmodifiable(
                draft.modifierFigures!.map(FigureDraftSnapshot.fromDraft),
              ),
        sequenceFigures: draft.sequenceFigures == null
            ? null
            : List.unmodifiable(
                draft.sequenceFigures!.map(FigureDraftSnapshot.fromDraft),
              ),
        compound: draft.compound?.copy(),
        readFrom: draft.readFrom,
      );

  final String id;
  final String? move;
  final Map<String, Object?> params;
  final String note;
  final bool progression;
  final int schemaVersion;

  /// Whether the caller set this figure's beat count themselves
  /// ([FigureDraft.beatsTouched]); preserved across undo/redo and autosave so
  /// a typed count stays protected from a parameter change's recompute after
  /// an undo or a restore, as it is on the dance as opened (AUTH-5).
  final bool beatsTouched;

  /// Whether the figure's subject was parser-assumed (#460); preserved across
  /// undo/redo and autosave so the non-authoritative marker never silently
  /// disappears while editing.
  final bool assumedSubject;

  /// [FigureDraft.enteredNew], preserved across undo/redo and autosave so a
  /// figure entered in this edit still has to state its required params.
  final bool enteredNew;

  /// [FigureDraft.placeBeats], preserved across undo/redo and autosave so a
  /// figure added after either still takes the place.
  final int? placeBeats;

  /// How the figure originated when it is a custom (see [CustomOrigin]);
  /// preserved across undo/redo and autosave so a free-text/import parser-gap
  /// custom keeps its [CustomOrigin.importGap] flag (#419/#417) while editing.
  final CustomOrigin customOrigin;

  /// Whether the row is left out of the dance's count
  /// ([FigureDraft.uncounted]).
  final bool uncounted;

  /// The phrase label the dance's author gave the row
  /// ([FigureDraft.phraseLabel]).
  final String? phraseLabel;

  /// The per-dance walkthrough snippet override (#411); preserved across
  /// undo/redo and autosave so an in-progress per-dance snippet is never lost.
  final String? walkthroughOverride;

  /// The per-dance figure wording override, preserved across undo/redo and
  /// autosave.
  final String? wordingOverride;

  /// Non-`null` ⇒ this snapshot is a **meanwhile group** (#590/#593): the
  /// concurrent sides' own snapshots, preserved recursively so a group
  /// round-trips losslessly through undo/redo and autosave. Mirrors
  /// [FigureDraft.meanwhileSides].
  final List<FigureDraftSnapshot>? meanwhileSides;

  /// Non-null when this snapshot is a modifier group.
  final List<FigureDraftSnapshot>? modifierFigures;

  /// Non-null when this snapshot is a sequence group.
  final List<FigureDraftSnapshot>? sequenceFigures;

  /// Non-null when this snapshot is a compound placeholder (#709); mirrors
  /// [FigureDraft.compound]. A private copy: [toDraft] copies it again, so no
  /// draft ever shares it.
  final CompoundPlaceholder? compound;

  /// [FigureDraft.readFrom], preserved across undo/redo but not in an autosave:
  /// nothing about how a line was read is stored (ADR-015).
  final RowReading? readFrom;

  FigureDraft toDraft() => FigureDraft(
    id: id,
    move: move,
    params: Map<String, Object?>.of(params),
    note: note,
    progression: progression,
    schemaVersion: schemaVersion,
    beatsTouched: beatsTouched,
    assumedSubject: assumedSubject,
    enteredNew: enteredNew,
    placeBeats: placeBeats,
    customOrigin: customOrigin,
    uncounted: uncounted,
    phraseLabel: phraseLabel,
    walkthroughOverride: walkthroughOverride,
    wordingOverride: wordingOverride,
    meanwhileSides: meanwhileSides
        ?.map((s) => s.toDraft())
        .toList(growable: true),
    modifierFigures: modifierFigures
        ?.map((s) => s.toDraft())
        .toList(growable: true),
    sequenceFigures: sequenceFigures
        ?.map((s) => s.toDraft())
        .toList(growable: true),
    compound: compound?.copy(),
    readFrom: readFrom,
  );
}

// ---------------------------------------------------------------------------
// LinkSnapshot — immutable copy of a single link draft's mutable fields.
// ---------------------------------------------------------------------------

@immutable
class LinkSnapshot {
  const LinkSnapshot({
    required this.id,
    required this.kind,
    required this.url,
    required this.label,
    this.targetDanceId,
    this.transitive = false,
  });

  final String id;
  final LinkKind kind;

  /// URL for source/video/other kinds; empty string for relatedDance.
  final String url;

  final String label;

  /// Set when [kind] is [LinkKind.relatedDance]; `null` otherwise.
  final String? targetDanceId;

  /// Whether this related-dance link participates in a transitive group.
  final bool transitive;
}

// ---------------------------------------------------------------------------
// EditorSnapshot — complete immutable working-state snapshot.
// ---------------------------------------------------------------------------

/// An immutable snapshot of the dance editor's full working state (metadata
/// + figure drafts + links + custom values).  Used both for the in-memory
/// undo/redo stack and as the serialization unit for autosave drafts.
///
/// All list/map fields are unmodifiable so callers cannot accidentally mutate
/// a stored snapshot.
@immutable
class EditorSnapshot {
  const EditorSnapshot({
    required this.title,
    required this.hook,
    required this.notes,
    this.walkthrough = '',
    required this.phrase,
    required this.formationDetail,
    this.meter = '',
    this.musicalKey = '',
    this.alternateTitles = '',
    this.barnesReference = '',
    this.tempo = '',
    this.beatsPerBar = '',
    this.squareKind = SquareKind.main,
    this.repeatOrder = SquareRepeatOrder.unstated,
    this.repeatOrderText = '',
    this.newPartner = SquareNewPartner.unstated,
    this.newPartnerText = '',
    this.singing = false,
    this.freeForm,
    required this.form,
    required this.formationShape,
    this.formationFields,
    this.finishingOrder = '',
    this.improper = false,
    required this.progression,
    required this.status,
    this.level,
    this.mixedLevel = false,
    this.mixer = false,
    this.rating,
    this.composedOn,
    this.revisedOn,
    this.interpretedOn,
    required this.authorIds,
    this.interpreterIds = const [],
    required this.tagIds,
    required this.tunes,
    required this.links,
    required this.sourceCitations,
    required this.customValues,
    required this.figureDrafts,
    this.stagedTags = const [],
    this.textDialect,
    this.meterBeatsApplied,
    this.savedAt,
    this.baseUpdatedAt,
    this.unconfirmedRollAwayPaths = const {},
    this.pendingFreeText = '',
  });

  /// A copy with the given figure state, authors, tags and draft stamps in
  /// place of this snapshot's. Everything else is shared, which is safe because every
  /// field is immutable.
  EditorSnapshot copyWith({
    List<String>? authorIds,
    List<String>? interpreterIds,
    List<String>? tagIds,
    List<FigureDraftSnapshot>? figureDrafts,
    Dialect? textDialect,
    DateTime? savedAt,
    DateTime? baseUpdatedAt,
    Set<String>? unconfirmedRollAwayPaths,
  }) => EditorSnapshot(
    title: title,
    hook: hook,
    notes: notes,
    walkthrough: walkthrough,
    phrase: phrase,
    formationDetail: formationDetail,
    meter: meter,
    musicalKey: musicalKey,
    alternateTitles: alternateTitles,
    barnesReference: barnesReference,
    tempo: tempo,
    beatsPerBar: beatsPerBar,
    squareKind: squareKind,
    repeatOrder: repeatOrder,
    repeatOrderText: repeatOrderText,
    newPartner: newPartner,
    newPartnerText: newPartnerText,
    singing: singing,
    freeForm: freeForm,
    form: form,
    formationShape: formationShape,
    formationFields: formationFields,
    finishingOrder: finishingOrder,
    improper: improper,
    progression: progression,
    status: status,
    level: level,
    mixedLevel: mixedLevel,
    mixer: mixer,
    rating: rating,
    composedOn: composedOn,
    revisedOn: revisedOn,
    interpretedOn: interpretedOn,
    authorIds: authorIds == null
        ? this.authorIds
        : List.unmodifiable(authorIds),
    interpreterIds: interpreterIds == null
        ? this.interpreterIds
        : List.unmodifiable(interpreterIds),
    tagIds: tagIds == null ? this.tagIds : List.unmodifiable(tagIds),
    tunes: tunes,
    links: links,
    sourceCitations: sourceCitations,
    customValues: customValues,
    figureDrafts: figureDrafts == null
        ? this.figureDrafts
        : List.unmodifiable(figureDrafts),
    stagedTags: stagedTags,
    textDialect: textDialect ?? this.textDialect,
    meterBeatsApplied: meterBeatsApplied,
    savedAt: savedAt ?? this.savedAt,
    baseUpdatedAt: baseUpdatedAt ?? this.baseUpdatedAt,
    unconfirmedRollAwayPaths: unconfirmedRollAwayPaths == null
        ? this.unconfirmedRollAwayPaths
        : Set.unmodifiable(unconfirmedRollAwayPaths),
    pendingFreeText: pendingFreeText,
  );

  // ---- Text fields ----
  final String title;
  final String hook;
  final String notes;

  /// Free-form step-by-step walkthrough (issue #370); distinct from [notes].
  final String walkthrough;
  final String phrase;
  final String formationDetail;

  /// The tune's written meter and key, as typed ([Dance.meter],
  /// [Dance.musicalKey]).
  final String meter;
  final String musicalKey;

  /// The other titles as typed, one per line ([Dance.alternateTitles]).
  final String alternateTitles;

  /// The Barnes book reference as typed ([Dance.barnesReference]).
  final String barnesReference;

  /// An English dance's tempo as typed ([Dance.tempo]): digits only, as the
  /// field allows, or empty.
  final String tempo;

  /// An English dance's stated beats per bar as typed ([Dance.beatsPerBar],
  /// the Counted in field): digits only, as the field allows, or empty.
  final String beatsPerBar;

  /// The square fields (ADR-007 §8.1; [Dance.squareKind], [Dance.repeatOrder],
  /// [Dance.newPartner], [Dance.singing]). The texts are as typed, and kept
  /// whatever the value, so moving a dropdown off `other` and back restores
  /// them; only `other` saves them.
  final SquareKind squareKind;
  final SquareRepeatOrder repeatOrder;
  final String repeatOrderText;
  final SquareNewPartner newPartner;
  final String newPartnerText;
  final bool singing;

  /// The free-form toggle as the caller set it ([Dance.freeForm]), or `null`
  /// while it follows the kind.
  final bool? freeForm;

  // ---- Enum fields ----
  final DanceForm form;
  final FormationShape formationShape;

  /// What an English formation was given beyond [formationShape]
  /// ([Formation.fieldsJson]), as the editor holds it.
  final String? formationFields;

  /// The finishing order as typed, whether or not it reads as one.
  final String finishingOrder;

  /// Whether the dance starts improper ([Formation.improper]). Kept as set
  /// whatever the form, so switching to a form without the checkbox and back
  /// restores it; only a form that records it saves it.
  final bool improper;
  final Progression progression;
  final DanceStatus status;

  /// Difficulty on the ordered [DanceLevel] scale; `null` when unspecified.
  final DanceLevel? level;

  /// Whether the dance spans the difficulty scale (distinct from [level]).
  final bool mixedLevel;

  /// Whether the dance is a mixer — dancers change partners each time through.
  /// A flag orthogonal to [formationShape] (issue #732); see `Dance.mixer`.
  final bool mixer;

  /// Curatorial star rating on the closed `1..5` scale; `null` when unrated.
  final int? rating;

  /// Author composition date at partial precision; `null` when unspecified.
  final PartialDate? composedOn;

  /// Author revision date at partial precision; `null` when unspecified.
  final PartialDate? revisedOn;

  /// When the dance was interpreted; `null` when unspecified.
  final PartialDate? interpretedOn;

  // ---- Multi-value lists ----
  final List<String> authorIds;

  /// Ordered ids of the people who interpreted the dance.
  final List<String> interpreterIds;
  final List<String> tagIds;
  final List<String> tunes;

  // ---- Links ----

  /// All editable links (source, video, other, and relatedDance).
  final List<LinkSnapshot> links;

  // ---- Source citations ----

  /// Ordered citations of reusable [PublishedSource]s (which source, and the
  /// freeform page/number the dance appears at). The [PublishedSource] details
  /// themselves are shared entities edited out-of-band; only the citation
  /// (sourceId + page + number) is part of the editor working state.
  final List<SourceCitation> sourceCitations;

  /// Inline tags that exist only in the unsaved editor draft. These payloads
  /// travel with the provisional IDs in [tagIds] so autosave restoration can
  /// commit them later.
  final List<Tag> stagedTags;

  // ---- Custom fields ----
  final Map<String, Object?> customValues;

  // ---- Figures ----
  final List<FigureDraftSnapshot> figureDrafts;

  /// One-based dot-separated paths of unmarked roll aways whose `false`
  /// predates a reliable meaning. Derived by the draft codec, not a stored
  /// field. These must be confirmed before applying the snapshot.
  final Set<String> unconfirmedRollAwayPaths;

  /// The dialect the figure notes and custom-figure text in [figureDrafts] are
  /// written in: the editor shows them in its active dialect, and Save
  /// canonicalizes them against it, so a snapshot taken under one dialect is
  /// converted before it is applied under another (AUTH-17). Only its
  /// [Dialect.roles] take part in that conversion, so an autosave draft
  /// records only those, and decodes as a dialect holding just them. `null`
  /// means unknown — a draft written before this was recorded — and the text
  /// is taken to be in the active dialect.
  final Dialect? textDialect;

  /// The beats in a bar the Meter stated when it last set an English dance's
  /// phrases, so that a dance restored while it is another form and then
  /// made English again leaves phrases set by hand as they are while the
  /// Meter is unchanged (ADR-006 §9.2 point 8).
  /// Its `beatsPerBar` is null when the Meter has set no phrases since the
  /// dance was opened as another form, or states no one meter. `null`
  /// itself means unknown — a draft written before this was recorded — and
  /// the editor then reads it from the Meter as for a dance just opened.
  final ({int? beatsPerBar})? meterBeatsApplied;

  /// When this snapshot was written as an autosave draft; `null` for an
  /// in-memory undo entry, or a draft written before this was recorded.
  final DateTime? savedAt;

  /// The `updatedAt` of the stored dance the draft was edited from, so a
  /// restore can tell whether the dance has changed since (AUTH-10). `null`
  /// for a new dance, an in-memory undo entry, or a draft written before this
  /// was recorded.
  final DateTime? baseUpdatedAt;

  /// A line typed into the "Type a figure" box earlier versions had, and not
  /// yet added (#3120, F30), as typed; empty when there is none. Only an
  /// autosave draft one of them wrote carries it; a restore adds it as an
  /// unrecognized figure.
  final String pendingFreeText;
}
