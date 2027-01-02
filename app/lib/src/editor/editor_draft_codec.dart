import 'dart:convert';

import 'package:compendium_core/compendium_core.dart';

import 'editor_snapshot.dart';
import 'figure_draft.dart';

/// Settings-table key prefix for the dance editor's transient autosave drafts.
///
/// Draft keys are dynamic ([danceEditorDraftKey]: `editor_draft:<danceId>`, or
/// `editor_draft:new:<editor id>` for a dance not yet saved) and hold unsaved,
/// device-local in-progress edits — not user content or preferences. They must
/// never travel in a backup, so `backup_service.dart` excludes this prefix from
/// both export and restore (see `kBackupSettingsDenylistPrefixes`). It lives in
/// this non-UI module so both the editor screen and `BackupService` can share
/// it without a data→UI dependency.
const String kDanceEditorDraftKeyPrefix = 'editor_draft:';

/// The draft key for [id] under [kDanceEditorDraftKeyPrefix]: a dance's id,
/// or for a dance not yet saved, an id made from [kNewDanceDraftIdPrefix].
String danceEditorDraftKey(String id) => '$kDanceEditorDraftKeyPrefix$id';

/// The draft id every new dance shared before each new dance got its own
/// (AUTH-10). A draft still stored under it is read as one more new dance's.
const String kLegacyNewDanceDraftId = 'new';

/// How the draft id of a dance not yet saved starts: each new-dance editor
/// writes under this plus its own id, so two new dances never share a draft.
const String kNewDanceDraftIdPrefix = '$kLegacyNewDanceDraftId:';

/// Whether [key] holds the draft of a dance not yet saved, under either the
/// per-editor form or the legacy shared id.
bool isNewDanceEditorDraftKey(String key) {
  if (!key.startsWith(kDanceEditorDraftKeyPrefix)) return false;
  final id = key.substring(kDanceEditorDraftKeyPrefix.length);
  return id == kLegacyNewDanceDraftId || id.startsWith(kNewDanceDraftIdPrefix);
}

/// Draft schema version. Increment if the JSON shape changes in a
/// backward-incompatible way; [decodeDraft] checks this and rejects
/// unrecognised future versions gracefully.
///
/// v1 → v2: `links` now supports relatedDance kind with `targetDanceId`;
/// the separate `preservedLinks` bucket is removed (all four LinkKinds live
/// in `links`).
///
/// v2 → v3: adds `level` (nullable [DanceLevel] name, omitted when unspecified)
/// and `mixedLevel` (bool). Older drafts decode with `level:null` /
/// `mixedLevel:false`.
///
/// v3 → v4: adds `composedOn` / `revisedOn` (nullable canonical [PartialDate]
/// strings, omitted when unspecified). Older drafts decode with both `null`.
///
/// v4 → v5: adds `rating` (nullable `int` star rating on the closed `1..5`
/// scale, omitted when unrated). Older drafts decode with `rating:null`.
///
/// v5 → v6: adds `sourceCitations` (ordered list of `{sourceId, page?, number?}`
/// citing reusable published sources; omitted entirely when empty). Older
/// drafts (v ≤ 5) decode with `sourceCitations: const []`.
///
/// v6 → v7: adds `walkthrough` (free-form step-by-step text, issue #370; omitted
/// when empty). Older drafts (v ≤ 6) decode with `walkthrough: ''`.
///
/// v7 → v8: adds a per-figure `walkthroughOverride` (per-dance snippet override,
/// issue #411; omitted when null/blank). Older drafts (v ≤ 7) decode each figure
/// with `walkthroughOverride: null`.
///
/// v8 → v9: adds `mixer` (bool — a dance in which dancers change partners each
/// time through, issue #732; a flag orthogonal to `formationShape`). Older
/// drafts (v ≤ 8) decode with `mixer: false`.
///
/// v9 → v10: adds a per-figure `wordingOverride` (display-only text for this
/// occurrence). Older drafts decode each figure with `wordingOverride: null`.
/// v10 -> v11: adds the optional `transitive` flag to related-dance links.
/// Older drafts decode it as `false`.
///
/// v11 -> v12: `level` stores the stable difficulty-level ID. Legacy enum names
/// remain accepted and map to the fixed shipped IDs. It also adds staged inline
/// tag payloads so provisional tag IDs survive autosave and can be upserted
/// when the dance is eventually saved.
///
/// v12 -> v13: adds recursive structural-container children to figure drafts.
/// A later `sequence` container kind needed no new version: a build that
/// predates it rejects the unknown `containerKind` as malformed, which is
/// what it does with an unknown version too.
///
/// v13 -> v14: adds the optional per-figure `compound` object, a row that is
/// one of the user's own compound figures not yet expanded (#709). Only a
/// draft holding such a row is stamped v14 (see [encodeDraft]): an older build
/// would read the row as an empty one and drop it unseen, so it treats that
/// draft as unreadable instead — and, as for any unknown version, deletes it
/// when the editor opens — while every other draft stays v13 and still
/// restores there.
///
/// Added without a version bump, because a build that ignores them still
/// restores the draft without losing anything (AUTH-5, AUTH-10, AUTH-17):
/// - per-figure `beatsTouched` (bool). A draft without it reads each figure as
///   touched when it carries a `beats` count, except a group whose count is 0,
///   which follows its sides (AUTH-11).
/// - `savedAt` and `baseUpdatedAt` (ISO-8601 UTC timestamps, omitted when
///   unknown): when the draft was written, and the stored dance's `updatedAt`
///   it was edited from.
/// - `textRoles` (role id → `{singular, plural}`, as [RoleTerm.toJson]): the
///   role terms of the dialect the figure notes and custom-figure text are
///   written in, which stay as typed. A restore under other role terms
///   converts them; an older build reads them as before.
/// - `meter`, `musicalKey`, `improper`, `interpreterIds` and `interpretedOn`
///   (ADR-006 §12.1 F2 and F3, §9.2 point 7), each omitted when empty, false
///   or unset. A build that ignores them predates the database version that
///   stores them (v42), and a database of that version cannot be opened by
///   it, so no older build ever restores a draft that holds them. The other
///   way round, a draft written before them decodes them as empty, and Save
///   writes that over the stored dance; such a draft predates v42, so the
///   dance can hold them only if sync has brought them since, which the
///   restore prompt reports as a change to the dance (AUTH-10).
/// - `alternateTitles` (the other titles as typed, one per line) and
///   `barnesReference`, each omitted when empty. They joined v42 while it was
///   unreleased, so the same holds for them.
/// - `tempo` (an English dance's tempo as typed, digits only), omitted when
///   empty. A build that ignores it predates the database version that
///   stores it (v43), and cannot open a database of that version, so no
///   older build restores a draft that holds it. A draft written before it
///   decodes it as empty, and Save writes that over the stored dance; such a
///   draft predates v43, so the dance can hold a tempo only if sync or an
///   import has brought one since, which the restore prompt reports as a
///   change to the dance (AUTH-10).
/// - `beatsPerBar` (an English dance's Counted in field as typed, digits
///   only), omitted when empty. It joined v43 while v43 was unreleased
///   (#2970), so the same holds for it as for `tempo`.
/// - `formationFields` (what an English formation was given beyond its shape,
///   as [Formation.fieldsJson]; ADR-009) and `finishingOrder` (as typed), each
///   omitted when there is none. A build that ignores them predates the
///   database version that stores them (v44), so the same holds for them as
///   for `tempo`.
/// - The square fields (ADR-007 §8.1): `squareKind`, `repeatOrder` and
///   `newPartner` as their wire names, `repeatOrderText`, `newPartnerText`
///   and `singing`, each omitted at its default, and `freeForm`, omitted
///   while it follows the kind. They joined v42 the same way, and an unknown
///   value decodes as the default.
/// - `meterBeatsApplied` (a whole number of beats in a bar, or `null`): the
///   beats the Meter last gave an English dance's phrases
///   ([EditorSnapshot.meterBeatsApplied]). A
///   draft without it, or with a value that is not a positive whole number,
///   reads it as unknown, and the editor takes it from the Meter as for a
///   dance just opened, as every build did before it was recorded; a build
///   that ignores it does the same.
///
/// - `pendingFreeText` (a string, omitted when empty; #3120): a line typed
///   into the "Type a figure" box earlier builds had, and not yet added. This
///   build has no such box and does not write it; a restore adds the line as
///   an unrecognized figure, as typed. A build that ignores it restores the
///   rest of the draft and loses only that line.
///
/// - `spanStated` (true, or omitted) on a sequence that states its own span
///   (ADR-006 §5.5). A sequence's `beatsTouched` is read from it alone, since
///   a build before spans wrote `beatsTouched` on every sequence it loaded.
///   A build that ignores it counts the sequence's steps, as it always did.
///
/// - per-figure `placeBeats` (a whole number, or omitted): the count of a stand
///   still that only holds a place in a new dance ([FigureDraft.placeBeats]). A
///   build that ignores it restores the stand still, and adds figures after it.
///
/// An older build does look for a new dance's draft under the shared key
/// `editor_draft:new` only, so after a downgrade it does not
/// offer a draft written under a per-editor key. The draft is
/// not deleted, and is offered again once the newer build is back.
///
/// Roll aways reuse the figure codec's `guideStaysPut` param marker on new
/// writes. Unmarked `halfSashay: false` is ambiguous: both pre-v41 ordinary
/// roll aways and early v41 stay-put drafts used it, with the same draft
/// versions. Decoding preserves it and requires confirmation before restore.
const _kDraftVersion = 14;

/// The version a draft without a compound placeholder is stamped with.
const _kDraftVersionWithoutCompounds = 13;

// ---------------------------------------------------------------------------
// Encode
// ---------------------------------------------------------------------------

/// Serialises [snapshot] to a JSON string suitable for storage in
/// [SettingsRepository].
///
/// Schema (v14; v13 when no row is a compound placeholder):
/// ```jsonc
/// {
///   "v": 14,
///   "savedAt": "2026-10-28T15:04:05.000Z",
///   "baseUpdatedAt": "2026-10-27T09:00:00.000Z",
///   "textRoles": {"role1": {"singular": "lark", "plural": "larks"},
///                 "role2": {"singular": "robin", "plural": "robins"}},
///   "title": "...", "hook": "...", "notes": "...",
///   "walkthrough": "...",
///   "phrase": "...", "formationDetail": "...",
///   "meter": "3/2", "meterBeatsApplied": 3, "musicalKey": "G minor",
///   "alternateTitles": "Monymusk", "barnesReference": "BIII p. 92",
///   "tempo": "112", "beatsPerBar": "2",
///   "squareKind": "break", "repeatOrder": "other",
///   "repeatOrderText": "Heads once", "newPartner": "corner",
///   "newPartnerText": "", "singing": true, "freeForm": false,
///   "form": "contra", "formationShape": "dupleImproper", "improper": true,
///   "formationFields": "{\"setSize\":8,...}", "finishingOrder": "3142",
///   "progression": "single", "status": "active",
///   "level": "intermediate", "mixedLevel": false, "mixer": false,
///   "rating": 4,
///   "composedOn": "1989", "revisedOn": "2004-03-15",
///   "interpretedOn": "1975",
///   "authorIds": ["..."], "interpreterIds": ["..."],
///   "tagIds": ["..."], "tunes": ["..."],
///   "stagedTags": [{"id":"...","name":"...","color":4294901760}],
///   "links": [
///     {"id":"...", "kind":"source", "url":"...", "label":"..."},
///     {"id":"...", "kind":"relatedDance", "targetDanceId":"...", "label":"...",
///      "transitive":true}
///   ],
///   "sourceCitations": [
///     {"sourceId":"...", "page":"12-14", "number":"A1"}
///   ],
///   "customValues": {"fieldId": <value>},
///   "figureDrafts": [
///     {"id":"...", "move":"swing",
///      "params":{"who":"partners","beats":16},
///      "note":"", "progression":false, "sv":1, "beatsTouched":true,
///      "walkthroughOverride":"Swing them."},
///     {"id":"...", "move":null, "params":{}, "note":"", "progression":false,
///      "sv":1, "beatsTouched":false,
///      "compound":{"id":"...","name":"grand right and left",
///                  "args":{"hand":"right"},"beats":8}}
///   ]
/// }
/// ```
/// `move` may be `null` for an incomplete draft row, and is for a compound
/// placeholder.
/// `label`, `url`, and `targetDanceId` may be omitted when empty/null.
/// `level`, `rating`, `composedOn`, and `revisedOn` are omitted when unset, as
/// are `savedAt`, `baseUpdatedAt` and `textRoles`; `meterBeatsApplied` is
/// omitted when unknown and `null` when the Meter has set no phrases.
/// `sourceCitations` is omitted when empty; per-citation `page`/`number` are
/// omitted when null.
String encodeDraft(EditorSnapshot snapshot) {
  return jsonEncode({
    'v': snapshot.figureDrafts.any((d) => d.compound != null)
        ? _kDraftVersion
        : _kDraftVersionWithoutCompounds,
    if (snapshot.savedAt case final savedAt?)
      'savedAt': savedAt.toUtc().toIso8601String(),
    if (snapshot.baseUpdatedAt case final base?)
      'baseUpdatedAt': base.toUtc().toIso8601String(),
    if (snapshot.textDialect case final dialect?)
      'textRoles': {
        for (final e in dialect.roles.entries) e.key: e.value.toJson(),
      },
    'title': snapshot.title,
    'hook': snapshot.hook,
    'notes': snapshot.notes,
    if (snapshot.walkthrough.isNotEmpty) 'walkthrough': snapshot.walkthrough,
    'phrase': snapshot.phrase,
    'formationDetail': snapshot.formationDetail,
    if (snapshot.meter.isNotEmpty) 'meter': snapshot.meter,
    if (snapshot.meterBeatsApplied case final applied?)
      'meterBeatsApplied': applied.beatsPerBar,
    if (snapshot.musicalKey.isNotEmpty) 'musicalKey': snapshot.musicalKey,
    if (snapshot.alternateTitles.isNotEmpty)
      'alternateTitles': snapshot.alternateTitles,
    if (snapshot.barnesReference.isNotEmpty)
      'barnesReference': snapshot.barnesReference,
    if (snapshot.tempo.isNotEmpty) 'tempo': snapshot.tempo,
    if (snapshot.beatsPerBar.isNotEmpty) 'beatsPerBar': snapshot.beatsPerBar,
    if (snapshot.squareKind != SquareKind.main)
      'squareKind': snapshot.squareKind.wireName,
    if (snapshot.repeatOrder != SquareRepeatOrder.unstated)
      'repeatOrder': snapshot.repeatOrder.wireName,
    if (snapshot.repeatOrderText.isNotEmpty)
      'repeatOrderText': snapshot.repeatOrderText,
    if (snapshot.newPartner != SquareNewPartner.unstated)
      'newPartner': snapshot.newPartner.wireName,
    if (snapshot.newPartnerText.isNotEmpty)
      'newPartnerText': snapshot.newPartnerText,
    if (snapshot.singing) 'singing': true,
    if (snapshot.freeForm != null) 'freeForm': snapshot.freeForm,
    'form': snapshot.form.name,
    'formationShape': snapshot.formationShape.name,
    'formationFields': ?snapshot.formationFields,
    if (snapshot.finishingOrder.isNotEmpty)
      'finishingOrder': snapshot.finishingOrder,
    if (snapshot.improper) 'improper': true,
    'progression': snapshot.progression.name,
    'status': snapshot.status.name,
    if (snapshot.level != null) 'level': snapshot.level!.id,
    'mixedLevel': snapshot.mixedLevel,
    'mixer': snapshot.mixer,
    if (snapshot.rating != null) 'rating': snapshot.rating,
    if (snapshot.composedOn != null)
      'composedOn': snapshot.composedOn!.serialize(),
    if (snapshot.revisedOn != null)
      'revisedOn': snapshot.revisedOn!.serialize(),
    if (snapshot.interpretedOn case final interpretedOn?)
      'interpretedOn': interpretedOn.serialize(),
    'authorIds': snapshot.authorIds,
    if (snapshot.interpreterIds.isNotEmpty)
      'interpreterIds': snapshot.interpreterIds,
    'tagIds': snapshot.tagIds,
    'tunes': snapshot.tunes,
    if (snapshot.stagedTags.isNotEmpty)
      'stagedTags': [
        for (final tag in snapshot.stagedTags)
          {
            'id': tag.id,
            'name': tag.name,
            if (tag.color != null) 'color': tag.color,
          },
      ],
    'links': [
      for (final l in snapshot.links)
        {
          'id': l.id,
          'kind': l.kind.name,
          if (l.url.isNotEmpty) 'url': l.url,
          if (l.label.isNotEmpty) 'label': l.label,
          if (l.targetDanceId != null) 'targetDanceId': l.targetDanceId,
          if (l.transitive) 'transitive': true,
        },
    ],
    if (snapshot.sourceCitations.isNotEmpty)
      'sourceCitations': [
        for (final c in snapshot.sourceCitations)
          {
            'sourceId': c.sourceId,
            if (c.page != null) 'page': c.page,
            if (c.number != null) 'number': c.number,
          },
      ],
    'customValues': snapshot.customValues,
    'figureDrafts': [
      for (var i = 0; i < snapshot.figureDrafts.length; i++)
        _figureDraftJson(
          snapshot.figureDrafts[i],
          '${i + 1}',
          snapshot.unconfirmedRollAwayPaths,
        ),
    ],
  });
}

// ---------------------------------------------------------------------------
// Decode
// ---------------------------------------------------------------------------

/// Deserialises a draft JSON value (as returned by [SettingsRepository.get])
/// back into an [EditorSnapshot].
///
/// Accepts drafts with schema versions **v1 through v14** (forward-compatible
/// read):
/// - v1 has URL-kind links only (no `targetDanceId`). Since v1 couldn't create
///   relatedDance links, missing `targetDanceId` fields decode as `null` —
///   a v1 draft loads intact as a valid draft with only URL-kind links.
/// - v2 added `targetDanceId` to links and removed the `preservedLinks` bucket.
///
/// Throws [FormatException] for unknown future versions (`v > _kDraftVersion`)
/// or for structurally invalid content. Unknown top-level keys are silently
/// ignored (forward-compat).
EditorSnapshot decodeDraft(Object? value, {Iterable<DifficultyLevel>? levels}) {
  final Map<String, Object?> json;
  if (value is String) {
    // SettingsRepository round-trips through jsonDecode, so we expect a Map.
    // Guard for the case where the stored value is the raw JSON string.
    final decoded = jsonDecode(value);
    if (decoded is! Map) {
      throw const FormatException('draft root must be a JSON object');
    }
    json = decoded.cast();
  } else if (value is Map) {
    json = value.cast();
  } else {
    throw FormatException('unexpected draft type: ${value.runtimeType}');
  }

  final v = json['v'];
  // Accept any version in the range [1, _kDraftVersion]. Versions below 1
  // or above the current version are unknown and must be rejected so we never
  // silently mangle data from a future schema we don't understand.
  if (v is! int || v < 1 || v > _kDraftVersion) {
    throw FormatException('unsupported draft schema version: $v');
  }

  final unconfirmedRollAwayPaths = <String>{};
  final figures = _parseFigureDrafts(
    json['figureDrafts'],
    unconfirmedRollAwayPaths,
  );
  return EditorSnapshot(
    title: _str(json, 'title'),
    hook: _str(json, 'hook'),
    notes: _str(json, 'notes'),
    walkthrough: _str(json, 'walkthrough'),
    phrase: _str(json, 'phrase'),
    formationDetail: _str(json, 'formationDetail'),
    meter: _str(json, 'meter'),
    musicalKey: _str(json, 'musicalKey'),
    alternateTitles: _str(json, 'alternateTitles'),
    barnesReference: _str(json, 'barnesReference'),
    pendingFreeText: _str(json, 'pendingFreeText'),
    tempo: _str(json, 'tempo'),
    beatsPerBar: _str(json, 'beatsPerBar'),
    squareKind:
        SquareKind.fromWireName(_str(json, 'squareKind')) ?? SquareKind.main,
    repeatOrder:
        SquareRepeatOrder.fromWireName(_str(json, 'repeatOrder')) ??
        SquareRepeatOrder.unstated,
    repeatOrderText: _str(json, 'repeatOrderText'),
    newPartner:
        SquareNewPartner.fromWireName(_str(json, 'newPartner')) ??
        SquareNewPartner.unstated,
    newPartnerText: _str(json, 'newPartnerText'),
    singing: _bool(json, 'singing'),
    freeForm: _boolOrNull(json, 'freeForm'),
    form: _parseEnum(DanceForm.values, _str(json, 'form')),
    formationShape: _parseEnum(
      FormationShape.values,
      _str(json, 'formationShape'),
    ),
    formationFields: switch (json['formationFields']) {
      final String fields => fields,
      _ => null,
    },
    finishingOrder: _str(json, 'finishingOrder'),
    improper: _bool(json, 'improper'),
    progression: _parseEnum(Progression.values, _str(json, 'progression')),
    status: _parseEnum(DanceStatus.values, _str(json, 'status')),
    level: _parseDifficulty(json['level'], levels ?? DifficultyLevel.shipped),
    mixedLevel: _bool(json, 'mixedLevel'),
    mixer: _bool(json, 'mixer'),
    rating: _parseNullableRating(json['rating']),
    composedOn: _parseNullablePartialDate(json['composedOn']),
    revisedOn: _parseNullablePartialDate(json['revisedOn']),
    interpretedOn: _parseNullablePartialDate(json['interpretedOn']),
    authorIds: _strList(json, 'authorIds'),
    interpreterIds: _strList(json, 'interpreterIds'),
    tagIds: _strList(json, 'tagIds'),
    tunes: _strList(json, 'tunes'),
    stagedTags: _parseStagedTags(json['stagedTags']),
    links: _parseLinks(json['links']),
    sourceCitations: _parseSourceCitations(json['sourceCitations']),
    customValues: _parseCustomValues(json['customValues']),
    figureDrafts: figures,
    unconfirmedRollAwayPaths: Set.unmodifiable(unconfirmedRollAwayPaths),
    textDialect: _parseTextRoles(json['textRoles']),
    meterBeatsApplied: _parseMeterBeatsApplied(json),
    savedAt: _parseNullableTimestamp(json['savedAt']),
    baseUpdatedAt: _parseNullableTimestamp(json['baseUpdatedAt']),
  );
}

/// Resolves each ambiguous roll away independently; `true` is the ordinary
/// half sashay, `false` means the guiding dancer stays put. Nothing is inferred
/// from direction, timestamps, database version or the saved dance.
EditorSnapshot confirmDraftRollAways(
  EditorSnapshot snapshot,
  Map<String, bool> halfSashayByPath,
) {
  if (!snapshot.unconfirmedRollAwayPaths.every(halfSashayByPath.containsKey)) {
    throw StateError('Every ambiguous roll away needs a choice');
  }
  final drafts = snapshot.figureDrafts.map((s) => s.toDraft()).toList();
  void visit(List<FigureDraft> rows, String parent) {
    for (var i = 0; i < rows.length; i++) {
      final path = '$parent${i + 1}';
      final row = rows[i];
      if (snapshot.unconfirmedRollAwayPaths.contains(path)) {
        row.params['halfSashay'] = halfSashayByPath[path]!;
      }
      if (row.containerChildren case final children?) {
        visit(children, '$path.');
      }
    }
  }

  visit(drafts, '');
  return snapshot.copyWith(
    figureDrafts: drafts.map(FigureDraftSnapshot.fromDraft).toList(),
    unconfirmedRollAwayPaths: const {},
  );
}

/// Reads the optional `meterBeatsApplied`: absent, or neither `null` nor a
/// positive whole number, reads as unknown (`null`), so the editor falls back
/// as for a draft written before the key existed.
({int? beatsPerBar})? _parseMeterBeatsApplied(Map<String, Object?> json) {
  if (!json.containsKey('meterBeatsApplied')) return null;
  return switch (json['meterBeatsApplied']) {
    null => (beatsPerBar: null),
    final int beats when beats > 0 => (beatsPerBar: beats),
    _ => null,
  };
}

/// Reads the optional `textRoles` as a dialect holding just those role terms,
/// which is all the conversion between dialects reads. Tolerant, like the
/// timestamps: an absent or unreadable value reads as `null`, and the text is
/// then taken to be in the active dialect, as before the key existed.
Dialect? _parseTextRoles(Object? raw) {
  if (raw is! Map) return null;
  final roles = <String, RoleTerm>{};
  for (final entry in raw.entries) {
    final value = entry.value;
    if (value is! Map) return null;
    final term = RoleTerm.fromJson(value.cast<String, Object?>());
    if (term == null) return null;
    roles[entry.key.toString()] = term;
  }
  return Dialect(name: 'Draft text', roles: roles);
}

/// Reads an optional ISO-8601 timestamp. Tolerant: the draft is still worth
/// restoring without one, so an absent or unreadable value reads as `null`.
DateTime? _parseNullableTimestamp(Object? raw) =>
    raw is String ? DateTime.tryParse(raw)?.toUtc() : null;

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

String _str(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v == null) return '';
  if (v is! String) throw FormatException('draft.$key must be a string: $v');
  return v;
}

List<String> _strList(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v == null) return const [];
  if (v is! List) throw FormatException('draft.$key must be an array: $v');
  return [
    for (final e in v)
      if (e is String)
        e
      else
        throw FormatException('draft.$key entries must be strings: $e'),
  ];
}

List<Tag> _parseStagedTags(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) {
    throw const FormatException('draft.stagedTags must be an array');
  }
  return [for (final e in raw) _parseStagedTag(e)];
}

Tag _parseStagedTag(Object? e) {
  if (e is! Map) {
    throw const FormatException('stagedTag entry must be an object');
  }
  final m = e.cast<String, Object?>();
  final id = _str(m, 'id');
  final name = _str(m, 'name');
  if (id.isEmpty) throw const FormatException('stagedTag.id is required');
  if (name.trim().isEmpty) {
    throw const FormatException('stagedTag.name is required');
  }
  final color = m['color'];
  if (color != null && color is! int) {
    throw FormatException('stagedTag.color must be an int: $color');
  }
  return Tag(id: id, name: name, color: color as int?);
}

T _parseEnum<T extends Enum>(List<T> values, String name) {
  return values.firstWhere(
    (v) => v.name == name,
    orElse: () => throw FormatException(
      'unknown enum value "$name" for ${values.first.runtimeType}',
    ),
  );
}

DifficultyLevel? _parseDifficulty(
  Object? raw,
  Iterable<DifficultyLevel> levels,
) {
  if (raw == null) return null;
  if (raw is! String) {
    throw FormatException('draft.level must be a string: $raw');
  }
  final legacyId = switch (raw) {
    'beginner' => DifficultyLevel.beginnerId,
    'intermediate' => DifficultyLevel.intermediateId,
    'advanced' => DifficultyLevel.advancedId,
    _ => raw,
  };
  for (final level in levels) {
    if (level.id == legacyId) return level;
  }
  // A draft may outlive a deleted vocabulary entry. Preserve the rest of the
  // draft and let the editor present the assignment as unspecified.
  return null;
}

/// Parses an optional canonical [PartialDate] string: `null`/absent → `null`;
/// a string is parsed (an unparseable/invalid value throws). Used for the
/// nullable `composedOn` / `revisedOn` fields.
PartialDate? _parseNullablePartialDate(Object? raw) {
  if (raw == null) return null;
  if (raw is! String) {
    throw FormatException('draft date value must be a string: $raw');
  }
  return PartialDate.parse(raw);
}

/// Parses an optional star rating: `null`/absent → `null`; otherwise an `int`
/// on the closed `1..5` scale (out-of-range or non-int values throw). Used for
/// the nullable `rating` field.
int? _parseNullableRating(Object? raw) {
  if (raw == null) return null;
  if (raw is! int) {
    throw FormatException('draft rating value must be an int: $raw');
  }
  if (raw < 1 || raw > 5) {
    throw FormatException('draft rating must be null or 1..5: $raw');
  }
  return raw;
}

bool? _boolOrNull(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v == null) return null;
  if (v is! bool) throw FormatException('draft.$key must be a bool: $v');
  return v;
}

bool _bool(Map<String, Object?> json, String key) {
  final v = json[key];
  if (v == null) return false;
  if (v is! bool) throw FormatException('draft.$key must be a bool: $v');
  return v;
}

List<LinkSnapshot> _parseLinks(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) throw const FormatException('draft.links must be an array');
  return [for (final e in raw) _parseLinkSnapshot(e)];
}

LinkSnapshot _parseLinkSnapshot(Object? e) {
  if (e is! Map) throw const FormatException('link entry must be an object');
  final m = e.cast<String, Object?>();
  return LinkSnapshot(
    id: _str(m, 'id'),
    kind: _parseEnum(LinkKind.values, _str(m, 'kind')),
    url: _str(m, 'url'),
    label: _str(m, 'label'),
    targetDanceId: m['targetDanceId'] is String
        ? m['targetDanceId'] as String
        : null,
    transitive: _bool(m, 'transitive'),
  );
}

SourceCitation _parseSourceCitation(Object? e) {
  if (e is! Map) {
    throw const FormatException('sourceCitation entry must be an object');
  }
  final m = e.cast<String, Object?>();
  final sourceId = _str(m, 'sourceId');
  if (sourceId.isEmpty) {
    throw const FormatException('sourceCitation.sourceId is required');
  }
  final page = m['page'];
  if (page != null && page is! String) {
    throw FormatException('sourceCitation.page must be a string: $page');
  }
  final number = m['number'];
  if (number != null && number is! String) {
    throw FormatException('sourceCitation.number must be a string: $number');
  }
  return SourceCitation(
    sourceId: sourceId,
    page: page as String?,
    number: number as String?,
  );
}

List<SourceCitation> _parseSourceCitations(Object? raw) {
  if (raw == null) return const [];
  if (raw is! List) {
    throw const FormatException('draft.sourceCitations must be an array');
  }
  return [for (final e in raw) _parseSourceCitation(e)];
}

Map<String, Object?> _parseCustomValues(Object? raw) {
  if (raw == null) return const {};
  if (raw is! Map) {
    throw const FormatException('draft.customValues must be an object');
  }
  return Map<String, Object?>.unmodifiable(raw.cast());
}

List<FigureDraftSnapshot> _parseFigureDrafts(
  Object? raw,
  Set<String> unconfirmedRollAwayPaths,
) {
  if (raw == null) return const [];
  if (raw is! List) {
    throw const FormatException('draft.figureDrafts must be an array');
  }
  return [
    for (var i = 0; i < raw.length; i++)
      _parseFigureDraftSnapshot(
        raw[i],
        path: '${i + 1}',
        unconfirmedRollAwayPaths: unconfirmedRollAwayPaths,
      ),
  ];
}

FigureDraftSnapshot _parseFigureDraftSnapshot(
  Object? e, {
  required String path,
  required Set<String> unconfirmedRollAwayPaths,
  int containerDepth = 0,
  String? parentContainerKind,
}) {
  if (e is! Map) {
    throw const FormatException('figureDraft entry must be an object');
  }
  final m = e.cast<String, Object?>();
  final id = _str(m, 'id');
  if (id.isEmpty) throw const FormatException('figureDraft.id is required');

  final rawMove = m['move'] as String?;
  final params = m['params'];
  final parsedParams = <String, Object?>{};
  if (params is Map) {
    for (final entry in params.entries) {
      parsedParams[entry.key.toString()] = entry.value;
    }
    if (rawMove == 'roll_away') {
      if (parsedParams['halfSashay'] == false &&
          parsedParams[rollAwayStaysPutMarker] != true) {
        unconfirmedRollAwayPaths.add(path);
      }
      parsedParams.remove(rollAwayStaysPutMarker);
    }
  }
  final containerKind = m['containerKind'];
  if (containerKind != null &&
      (containerKind is! String || !isContainerMove(containerKind))) {
    throw FormatException(
      'figureDraft.containerKind is invalid: $containerKind',
    );
  }
  final children = m['children'];
  if (containerKind == null && children != null) {
    throw const FormatException(
      'figureDraft.children requires a structural container kind',
    );
  }
  if (containerKind != null && children is! List) {
    throw const FormatException(
      'figureDraft.children must be an array for structural containers',
    );
  }
  if (containerKind != null && containerDepth >= kMaxContainerDepth) {
    throw const FormatException('figureDraft container depth is too deep');
  }
  if (containerKind != null && containerKind == parentContainerKind) {
    throw const FormatException(
      'figureDraft containers may not nest their own kind',
    );
  }
  if (containerKind is String &&
      children is List &&
      children.length > maxContainerChildren(containerKind)) {
    throw FormatException(
      'figureDraft.children exceeds the '
      '${maxContainerChildren(containerKind)}-child limit',
    );
  }
  final parsedChildren = children is List
      ? [
          for (var i = 0; i < children.length; i++)
            _parseFigureDraftSnapshot(
              children[i],
              path: '$path.${i + 1}',
              unconfirmedRollAwayPaths: unconfirmedRollAwayPaths,
              containerDepth: containerKind == null
                  ? containerDepth
                  : containerDepth + 1,
              parentContainerKind: containerKind as String?,
            ),
        ]
      : null;
  final note = _str(m, 'note');
  final progression = m['progression'];
  if (progression is! bool) {
    throw FormatException(
      'figureDraft.progression must be a bool: $progression',
    );
  }
  final sv = m['sv'] ?? figureSchemaVersion;
  if (sv is! int) {
    throw FormatException('figureDraft.sv must be an int: $sv');
  }
  final compound = _parseCompound(m['compound']);
  if (compound != null && (rawMove != null || containerKind != null)) {
    throw const FormatException(
      'figureDraft.compound cannot have a move or children',
    );
  }
  if (compound != null && containerDepth > 0) {
    throw const FormatException(
      'figureDraft.compound is allowed only at the top level',
    );
  }

  final normalized = rawMove == null
      ? null
      : shippedTaxonomies.anyForm.normalizeFigureV35(
          Figure(move: rawMove, params: parsedParams),
        );
  return FigureDraftSnapshot(
    id: id,
    move: normalized?.move,
    params: Map.unmodifiable(normalized?.params ?? parsedParams),
    note: note,
    progression: progression,
    schemaVersion: sv,
    // Additive/tolerant (AUTH-5): a draft from before the flag was written
    // reads a stored count as the caller's, except a group's 0, which
    // follows its sides (AUTH-11).
    // A sequence's flag marks a span of its own (ADR-006 §5.5), which only
    // `spanStated` records: a build before spans wrote `beatsTouched` on
    // every sequence it loaded, over a count it never kept up to date.
    beatsTouched: switch (m['beatsTouched']) {
      _ when containerKind == sequenceMove => m['spanStated'] == true,
      final bool touched => touched,
      _ => _legacyBeatsTouched(
        normalized?.params ?? parsedParams,
        isContainer: containerKind != null,
      ),
    },
    // Additive/tolerant (#460): absent or non-bool → not assumed.
    assumedSubject: m['assumedSubject'] == true,
    // Additive/tolerant (taxonomy v40): absent or non-bool → loaded, not new.
    enteredNew: m['enteredNew'] == true,
    // Additive/tolerant: absent or not a number → a figure, not a held place.
    placeBeats: switch (m['placeBeats']) {
      final int beats => beats,
      _ => null,
    },
    // Additive/tolerant (#419): only the string 'importGap' flags a parser-gap
    // custom; any other/absent/garbage value decodes as the userEntered default.
    customOrigin: m['customOrigin'] == 'importGap'
        ? CustomOrigin.importGap
        : CustomOrigin.userEntered,
    // Additive/tolerant (ADR-014 §5 and §6): absent → counted, with no label.
    uncounted: m[uncountedParam] == true,
    phraseLabel: normalizePhraseLabel(m[phraseLabelParam]),
    // Additive/tolerant (#411): absent/blank/non-string → no override.
    walkthroughOverride: _optSnippet(m['walkthroughOverride']),
    wordingOverride: _optSnippet(m['wordingOverride']),
    meanwhileSides: containerKind == meanwhileMove ? parsedChildren : null,
    modifierFigures: containerKind == modifierMove ? parsedChildren : null,
    sequenceFigures: containerKind == sequenceMove ? parsedChildren : null,
    compound: compound,
  );
}

/// Reads a figure draft's optional `compound` object (v14).
CompoundPlaceholder? _parseCompound(Object? raw) {
  if (raw == null) return null;
  if (raw is! Map) {
    throw const FormatException('figureDraft.compound must be an object');
  }
  final id = raw['id'];
  final name = raw['name'];
  final args = raw['args'];
  final beats = raw['beats'] ?? 0;
  if (id is! String || id.isEmpty) {
    throw const FormatException('figureDraft.compound.id is required');
  }
  if (name is! String) {
    throw const FormatException('figureDraft.compound.name must be a string');
  }
  if (args is! Map) {
    throw const FormatException('figureDraft.compound.args must be an object');
  }
  if (beats is! int || beats < 0) {
    throw FormatException('figureDraft.compound.beats is invalid: $beats');
  }
  return CompoundPlaceholder(
    id: id,
    name: name,
    args: {for (final e in args.entries) e.key.toString(): e.value},
    beats: beats,
  );
}

Map<String, Object?> _figureDraftJson(
  FigureDraftSnapshot draft,
  String path,
  Set<String> unconfirmedRollAwayPaths,
) {
  final children =
      draft.meanwhileSides ?? draft.modifierFigures ?? draft.sequenceFigures;
  final params = Map<String, Object?>.of(draft.params);
  if (children != null) {
    params.remove('figures');
  }
  if (draft.move == 'roll_away') {
    params.remove(rollAwayStaysPutMarker);
    if (params['halfSashay'] == false &&
        !unconfirmedRollAwayPaths.contains(path)) {
      params[rollAwayStaysPutMarker] = true;
    }
  }
  return {
    'id': draft.id,
    'move': draft.move,
    'params': params,
    'note': draft.note,
    'progression': draft.progression,
    'sv': draft.schemaVersion,
    'beatsTouched': draft.beatsTouched,
    if (draft.sequenceFigures != null &&
        draft.beatsTouched &&
        draft.params['beats'] is int)
      'spanStated': true,
    if (draft.assumedSubject) 'assumedSubject': true,
    if (draft.enteredNew) 'enteredNew': true,
    'placeBeats': ?draft.placeBeats,
    if (draft.customOrigin == CustomOrigin.importGap)
      'customOrigin': 'importGap',
    if (draft.uncounted) uncountedParam: true,
    phraseLabelParam: ?normalizePhraseLabel(draft.phraseLabel),
    if (draft.walkthroughOverride != null &&
        draft.walkthroughOverride!.trim().isNotEmpty)
      'walkthroughOverride': draft.walkthroughOverride,
    if (draft.wordingOverride != null &&
        draft.wordingOverride!.trim().isNotEmpty)
      'wordingOverride': draft.wordingOverride,
    if (draft.compound case final compound?)
      'compound': {
        'id': compound.id,
        'name': compound.name,
        'args': compound.args,
        'beats': compound.beats,
      },
    if (children != null) ...{
      'containerKind': draft.modifierFigures != null
          ? modifierMove
          : draft.sequenceFigures != null
          ? sequenceMove
          : meanwhileMove,
      'children': [
        for (var i = 0; i < children.length; i++)
          _figureDraftJson(
            children[i],
            '$path.${i + 1}',
            unconfirmedRollAwayPaths,
          ),
      ],
    },
  };
}

/// Reads an optional walkthrough snippet override: a non-blank string
/// (soft-clamped), else `null`. Tolerant of legacy drafts and bad types.
String? _optSnippet(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return null;
  return raw.length > kMaxWalkthroughSnippetLength
      ? raw.substring(0, kMaxWalkthroughSnippetLength)
      : raw;
}

/// [FigureDraftSnapshot.beatsTouched] for a draft written before the flag
/// was: a stored count is the caller's, except a group's 0 (AUTH-11).
bool _legacyBeatsTouched(
  Map<String, Object?> params, {
  required bool isContainer,
}) {
  if (!params.containsKey('beats')) return false;
  final beats = params['beats'];
  return !isContainer || (beats is int && beats > 0);
}
