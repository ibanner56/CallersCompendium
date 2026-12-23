import 'dart:convert';

import '../model/dance.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/formation.dart';
import '../taxonomy/param_types.dart';
import '../util/text_sanitizer.dart';
import 'author_tokenizer.dart';
import 'contradb_dancer_vocab.dart';
import 'figure_text_scrub.dart';
import 'formation_set_names.dart';
import 'import_error.dart';
import 'raw_record.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';

/// A [SourceAdapter] that imports dances from **ContraDB** JSON
/// (`docs/design/imports.md` §"ContraDB (6.4)"; model surveyed in
/// `docs/research/contradb.md`). ContraDB is the strongest structured prior art
/// for figures + dialect, so its `figures_json` move/parameter model maps
/// move-for-move onto our taxonomy via a **positional→named** parameter
/// conversion table per move, plus term migrations (gyre → `shoulder_round`)
/// and aliases (see saw, swat the flea, meltdown swing).
///
/// **No real ContraDB export exists** — the site is grey-code with no committed
/// sample, and the primary path is user-supplied dumps rather than a live API.
/// The input shape and the per-move positional parameter orders below are
/// therefore *assumed* from the documented `defineFigure(name, params[])` model
/// and are validated against **synthetic** fixtures. When a real dump becomes
/// available this table should be revisited (the orders are the only guesswork;
/// the vocabulary mapping is factual).
///
/// ## Assumed input shape (tolerant)
/// [ImportRequest.payload] carries inline JSON text that is **one of**:
/// - a single dance object,
/// - an array of dance objects, or
/// - an object with a `dances` (or `records`) array.
///
/// Each dance object: `{id?, title, choreographer|choreographer_name?,
/// start_type?, hook?, preamble?, notes?, figures_json[], publish?}`. Each
/// `figures_json` element: `{move, parameter_values[] (positional), note?,
/// progression?, custom_figure?, beats?}`.
///
/// ## Contract
/// - [discover] decodes the payload once and emits one [DiscoveredRecord] per
///   dance (`externalId` = ContraDB `id` when present, else a stable id derived
///   from the title; `label` = title). A payload that is not decodable JSON, or
///   whose root is neither an object nor an array, throws a discover
///   [ImportError] — there is nothing to import.
/// - [fetch] re-serializes the single dance element into a self-contained
///   single-dance JSON [RawRecord] (source contradb, contentType
///   `application/json`) so [parse] works from the record alone.
/// - [parse] maps one dance JSON → [StructuredDraft]. It throws a parse
///   [ImportError] only when the payload is not a valid ContraDB dance record
///   at all (undecodable / not an object / no title). **It never fails on
///   figure content** (the parse-never-fails invariant): an unmapped move, a
///   `custom` move, or a parameter that will not convert falls back to
///   [customFigure] and/or the move's taxonomy default, recording a non-fatal
///   [ImportIssue].
///
/// ## Choreographer / metadata
/// The ContraDB choreographer name is carried on the draft's `authorNames`; the
/// import pipeline resolves it to a real [Choreographer] association
/// ([Dance.authorIds]) at commit (match-or-create). It is no longer folded into
/// [Dance.callingNotes]. ContraDB `hook` → [Dance.hook]; `notes` →
/// [Dance.callingNotes]; normalized `preamble` → [Formation.detail].
/// `start_type` free text is classified to a [FormationShape] best-effort;
/// recognized text is shape-only (except that a set shape such as a triplet
/// keeps its Proper / Improper / Indecent start word as detail, ahead of any
/// preamble), while an unclassifiable string yields a
/// warning and [FormationShape.other]. If both an unclassifiable `start_type`
/// and a preamble are present, both normalized values are retained in detail.
///
/// ## Deprecated — use [ContraDbHtmlAdapter] instead
/// This JSON adapter is **not wired into any live import path**: ContraDB serves
/// no JSON (`dances/N.json` → HTTP 406, no public API), so a typical user cannot
/// obtain the `figures_json` input this adapter expects. The live, user-facing
/// ContraDB import parses the **server-rendered HTML** at `contradb.com/dances/N`
/// via [ContraDbHtmlAdapter]. This class is retained only as reference prior art
/// (and to keep its unit tests exercising the positional→named mapping); do not
/// instantiate it in application code.
@Deprecated(
  'Dead JSON path — ContraDB serves no JSON. The live ContraDB import parses '
  'rendered HTML via ContraDbHtmlAdapter. Kept for reference/tests only.',
)
class ContraDbAdapter implements SourceAdapter {
  ContraDbAdapter();

  @override
  ProvenanceSource get source => ProvenanceSource.contradb;

  /// Raw dance elements discovered from the most recent [discover] call, in
  /// order, so [fetch] can re-serialize a single dance by index. [parse] never
  /// consults this — it works from the [RawRecord] alone.
  final List<Object?> _records = [];

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    // Reset up front so a failed attempt never leaves stale records fetchable
    // from a prior successful discover on this instance.
    _records.clear();

    final payload = request.payload;
    if (payload == null || payload.trim().isEmpty) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.emptyFile,
        message: 'No ContraDB payload provided to import.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException catch (e) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.notJson,
        message: 'Payload is not valid JSON: ${e.message}',
        cause: e,
      );
    }

    final elements = _extractDanceElements(decoded);
    if (elements == null) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.notContraDbDance,
        message:
            'Payload is not a ContraDB export: expected a dance object, an '
            'array of dances, or an object with a "dances"/"records" array.',
      );
    }

    _records.addAll(elements);
    return [
      for (var i = 0; i < elements.length; i++)
        DiscoveredRecord(
          source: source,
          externalId: _externalIdOf(elements[i]),
          label: _titleOf(elements[i]),
          locator: {'index': i},
        ),
    ];
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    final index = record.locator['index'];
    if (index is! int || index < 0 || index >= _records.length) {
      throw fetchError(
        source,
        'Record locator is missing a valid "index"; re-run discover.',
        externalId: record.externalId,
      );
    }
    return RawRecord(
      source: source,
      externalId: record.externalId,
      payload: jsonEncode(_records[index]),
      contentType: 'application/json',
    );
  }

  @override
  StructuredDraft parse(RawRecord raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw.payload);
    } on FormatException catch (e) {
      throw parseError(
        source,
        'Payload is not valid JSON: ${e.message}',
        externalId: raw.externalId,
        cause: e,
      );
    }
    if (decoded is! Map) {
      throw parseError(
        source,
        'Payload is not a ContraDB dance object.',
        externalId: raw.externalId,
      );
    }
    final dance = Map<String, Object?>.from(decoded);

    final title = _sanitizeLine(_asString(dance['title']));
    if (title == null || title.isEmpty) {
      throw parseError(
        source,
        'ContraDB dance record has no title.',
        externalId: raw.externalId,
      );
    }

    final issues = <ImportIssue>[];
    final figures = _parseFigures(dance['figures_json'], issues);
    final formation = _parseFormation(
      dance['start_type'],
      dance['preamble'],
      issues,
    );
    final choreographer = _sanitizeLine(_choreographerName(dance));

    return StructuredDraft(
      dance: Dance(
        id: 'contradb-import',
        title: title,
        formation: formation,
        figures: figures,
        // `Dance.hook` is a one-line description, so sanitize single-line
        // (allowLineBreaks: false) — strips embedded tab/newline/CR too (#444).
        hook: sanitizeImportedText(
          _asString(dance['hook'])?.trim() ?? '',
          allowLineBreaks: false,
        ),
        callingNotes: _buildNotes(dance),
        // The pipeline attaches provenance at commit, derived from `raw`.
        createdAt: _epoch,
        updatedAt: _epoch,
      ),
      raw: raw,
      issues: issues,
      // Split on the shared canonical delimiter set (#685) — ContraDB stores
      // multi-author dances as one combined string (e.g. "Alice Smith and
      // Bob Jones"), so this is the ONLY place that string gets tokenized
      // into individual author names for dedupe/authorship purposes.
      authorNames: splitAuthorNames([choreographer], issues: issues),
    );
  }

  // --- Figures ---------------------------------------------------------------

  List<Figure> _parseFigures(Object? figuresJson, List<ImportIssue> issues) {
    if (figuresJson == null) return const [];
    // ContraDB stores figures_json as an embedded JSON string in some dumps and
    // as an inline array in others — accept both.
    Object? decoded = figuresJson;
    if (decoded is String) {
      final trimmed = decoded.trim();
      if (trimmed.isEmpty) return const [];
      try {
        decoded = jsonDecode(trimmed);
      } on FormatException {
        issues.add(
          const ImportIssue(
            severity: ImportIssueSeverity.warning,
            code: 'contradb_figures_unreadable',
            message:
                'figures_json was a string that is not valid JSON; '
                'no figures imported.',
          ),
        );
        return const [];
      }
    }
    if (decoded is! List) {
      issues.add(
        const ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'contradb_figures_unreadable',
          message: 'figures_json is not an array; no figures imported.',
        ),
      );
      return const [];
    }

    final figures = <Figure>[];
    for (var i = 0; i < decoded.length; i++) {
      figures.add(_parseFigure(decoded[i], i, issues));
    }
    return figures;
  }

  Figure _parseFigure(Object? raw, int index, List<ImportIssue> issues) {
    if (raw is! Map) {
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'contradb_move_fallback',
          message: 'Figure $index is not an object; imported as custom.',
          figureIndex: index,
        ),
      );
      return customFigure(
        '(unreadable figure)',
        origin: CustomOrigin.importGap,
      );
    }
    final fig = Map<String, Object?>.from(raw);
    final moveName = _asString(fig['move'])?.trim() ?? '';
    final params = fig['parameter_values'];
    final paramList = params is List ? params : const <Object?>[];
    final note = _asString(fig['note'])?.trim();
    final progression = _asFlag(fig['progression']) ?? false;
    final explicitBeats = _asBeats(fig['beats']);

    // ContraDB `custom` move: free-text `custom_figure` + beats, mapped
    // directly to our custom figure (parse-never-fails). Provenance splits by
    // condition: an explicit `custom` move is source-authored intent
    // (userEntered), while a MISSING move is a genuine data gap (importGap).
    if (moveName == 'custom' || moveName.isEmpty) {
      final text = _asString(fig['custom_figure'])?.trim();
      final reconstructed = (text != null && text.isNotEmpty)
          ? text
          : _reconstructText(
              moveName.isEmpty ? 'figure' : moveName,
              paramList,
              note,
            );
      return customFigure(
        sanitizeImportedText(reconstructed),
        beats: explicitBeats ?? _trailingBeats(paramList) ?? 0,
        progression: progression,
        origin: moveName.isEmpty
            ? CustomOrigin.importGap
            : CustomOrigin.userEntered,
      );
    }

    final mapping = _moveMappings[_normalizeMove(moveName)];
    if (mapping == null) {
      // Unknown move: reconstruct readable text, never throw.
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'contradb_move_fallback',
          message:
              'Move "$moveName" has no taxonomy mapping; '
              'imported as custom.',
          figureIndex: index,
        ),
      );
      return customFigure(
        sanitizeImportedText(_reconstructText(moveName, paramList, note)),
        beats: explicitBeats ?? _trailingBeats(paramList) ?? 0,
        progression: progression,
        origin: CustomOrigin.importGap,
      );
    }

    return _buildMappedFigure(
      mapping,
      moveName: moveName,
      paramList: paramList,
      note: note,
      progression: progression,
      explicitBeats: explicitBeats,
      // ContraDB embeds a `custom_figure` sub-field on contra corners / turn
      // alone; carry it onto our matching `custom` text param.
      customFigureField: _sanitizeLine(_asString(fig['custom_figure'])),
      index: index,
      issues: issues,
    );
  }

  Figure _buildMappedFigure(
    _MoveMap mapping, {
    required String moveName,
    required List<Object?> paramList,
    required String? note,
    required bool progression,
    required int? explicitBeats,
    required String? customFigureField,
    required int index,
    required List<ImportIssue> issues,
  }) {
    final params = <String, Object?>{};
    final specs = mapping.positional;

    for (var p = 0; p < specs.length; p++) {
      final spec = specs[p];
      if (p >= paramList.length) continue; // too few → taxonomy default applies
      final raw = paramList[p];
      if (raw == null) continue;
      final converted = spec.convert(raw);
      if (converted == null && mapping.strict) {
        issues.add(
          ImportIssue(
            severity: ImportIssueSeverity.warning,
            code: 'contradb_move_fallback',
            message:
                'Move "$moveName" parameter "${spec.name}" value '
                '"$raw" has no taxonomy mapping; imported as custom.',
            figureIndex: index,
            data: {'param': spec.name},
          ),
        );
        return customFigure(
          sanitizeImportedText(_reconstructText(moveName, paramList, note)),
          beats: explicitBeats ?? _trailingBeats(paramList) ?? 0,
          progression: progression,
          origin: CustomOrigin.importGap,
        );
      }
      if (converted == null) {
        issues.add(
          ImportIssue(
            severity: ImportIssueSeverity.info,
            code: 'contradb_param_unmapped',
            message:
                'Move "$moveName" parameter "${spec.name}" value '
                '"$raw" did not convert; taxonomy default used.',
            figureIndex: index,
            data: {'param': spec.name},
          ),
        );
        continue;
      }
      if (converted is _ParamGroup) {
        params.addAll(converted.params);
      } else {
        params[spec.name] = converted;
      }
    }

    if (paramList.length > specs.length) {
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.info,
          code: 'contradb_param_unmapped',
          message:
              'Move "$moveName" had ${paramList.length} positional '
              'values but only ${specs.length} are mapped; extras ignored.',
          figureIndex: index,
          data: {'provided': paramList.length, 'mapped': specs.length},
        ),
      );
    }

    // Aliases / term migrations pin fixed params (e.g. see saw → left shoulder).
    params.addAll(mapping.pinned);

    // A `custom_figure` sub-field fills the `custom` text param when the
    // positional table declares one and it was not already set positionally.
    // Guard the cast so the adapter stays parse-never-fails even if a future
    // mapping ever populates `custom` with a non-String value.
    final existingCustom = params['custom'];
    if (customFigureField != null &&
        customFigureField.isNotEmpty &&
        mapping.positional.any((p) => p.name == 'custom') &&
        (existingCustom is! String || existingCustom.isEmpty)) {
      params['custom'] = customFigureField;
    }

    // An explicit figure-level beats overrides any positional value.
    if (explicitBeats != null) params['beats'] = explicitBeats;

    // A star promenade's center params are stored only while stated
    // (taxonomy v41, `starPromenadeCenterParams`): ContraDB's `*` hand is not.
    if (mapping.move == 'star_promenade') {
      for (final key in starPromenadeCenterParams) {
        if (params[key] == ParamVocab.unspecified) params.remove(key);
      }
    }

    // Issue #295: the fused `allemande_orbit` move was retired; the ContraDB
    // combined figure is now modeled as `meanwhile[allemande, orbit]`. The
    // shorthand table above defines the positional order (who/hand/inner/outer/
    // beats); here we decompose those converted params into the container using
    // the SAME rules as the schema-v18 migration and the free-text importer:
    // the fused `who` allemandes; the OTHER pair (invert(who)) orbits; the orbit
    // direction is the opposite of the allemande hand (left → clockwise,
    // right → counterclockwise); the shared beat total rides on the container.
    // A hand with no clockwise/counterclockwise mapping, or a `who` with no
    // pair-inverse, can't be decomposed without fabricating choreography, so it
    // falls back to a faithful custom figure rather than an unregistered move.
    if (mapping.move == 'allemande_orbit') {
      final orbit = _allemandeOrbitContainer(
        params,
        note: (note != null && note.isNotEmpty) ? note : null,
        progression: progression,
      );
      if (orbit != null) return orbit;
      return customFigure(
        sanitizeImportedText(_reconstructText(moveName, paramList, note)),
        beats: explicitBeats ?? _trailingBeats(paramList) ?? 0,
        progression: progression,
        origin: CustomOrigin.importGap,
      );
    }

    return Figure(
      move: mapping.move,
      params: params,
      note: (note != null && note.isNotEmpty) ? note : null,
      progression: progression,
    );
  }

  // --- Formation -------------------------------------------------------------

  /// Decomposes the ContraDB fused-`allemande_orbit` params (who/hand/inner/
  /// outer/beats) into a `meanwhile[allemande, orbit]` container (issue #295),
  /// mirroring the schema-v18 migration and the free-text importer. Returns
  /// null (so the caller falls back to a faithful custom figure) when the hand
  /// has no clockwise/counterclockwise mapping or the `who` has no pair-inverse
  /// — never fabricating a direction or an orbiting pair.
  static Figure? _allemandeOrbitContainer(
    Map<String, Object?> params, {
    required String? note,
    required bool progression,
  }) {
    final who = params['who'] is String ? params['who'] as String : 'ones';
    final hand = params['hand'] is String ? params['hand'] as String : 'left';
    final inner = params['inner'] is num ? params['inner'] : 1.5;
    final outer = params['outer'] is num ? params['outer'] : 0.5;
    final beats = params['beats'] is int ? params['beats'] as int : 8;

    final String direction;
    if (hand == 'left') {
      direction = 'clockwise';
    } else if (hand == 'right') {
      direction = 'counterclockwise';
    } else {
      return null;
    }
    final orbitWho = invertPairDancerSet(who);
    if (orbitWho == null) return null;

    return Figure.meanwhile(
      figures: [
        Figure(
          move: 'allemande',
          params: {'who': who, 'hand': hand, 'travel': inner},
        ),
        Figure(
          move: 'orbit',
          params: {'who': orbitWho, 'direction': direction, 'travel': outer},
        ),
      ],
      beats: beats,
      note: note,
      progression: progression,
    );
  }

  Formation _parseFormation(
    Object? startType,
    Object? preamble,
    List<ImportIssue> issues,
  ) {
    final text = scrubFigureText(_asString(startType) ?? '');
    final detail = scrubFigureText(_asString(preamble) ?? '');
    String? detailForUnknown(String source) {
      final parts = [detail, source].where((part) => part.isNotEmpty);
      final combined = parts.join('\n\n');
      return combined.isEmpty ? null : combined;
    }

    if (text.isEmpty) {
      return Formation(
        FormationShape.dupleImproper,
        detail: detail.isEmpty ? null : detail,
      );
    }
    final lower = text.toLowerCase();

    FormationShape? shape;
    // Set shapes first: "Proper Triplet (231)" is a triplet, not a duple proper.
    final set = classifyFormationSetName(lower);
    if (lower.contains('becket')) {
      shape = (lower.contains('ccw') || lower.contains('counter'))
          ? FormationShape.becketCcw
          : FormationShape.becketCw;
    } else if (set != null) {
      return Formation(
        set.shape,
        detail: joinFormationDetail(set.qualifier, detail),
      );
    } else if (lower.contains('improper')) {
      shape = FormationShape.dupleImproper;
    } else if (lower.contains('indecent')) {
      shape = FormationShape.dupleIndecent;
    } else if (lower.contains('proper')) {
      shape = FormationShape.dupleProper;
    } else if (lower.contains('triple')) {
      shape = FormationShape.tripleMinor;
    } else if (lower.contains('sicilian')) {
      shape = FormationShape.sicilianCircle;
    } else if (lower.contains('scatter')) {
      shape = FormationShape.scatterMixer;
    } else if (lower.contains('circle')) {
      shape = FormationShape.circleMixer;
    } else if (lower.contains('longways')) {
      shape = FormationShape.longways;
    }

    if (shape == null) {
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'contradb_formation_unclassified',
          message:
              'start_type "$text" did not classify to a known '
              'formation; kept as detail on "other".',
        ),
      );
      return Formation(FormationShape.other, detail: detailForUnknown(text));
    }
    return Formation(shape, detail: detail.isEmpty ? null : detail);
  }

  // --- Notes -----------------------------------------------------------------

  String _buildNotes(Map<String, Object?> dance) {
    final parts = <String>[];
    // The choreographer name is resolved to a Choreographer association by the
    // import pipeline (Dance.authorIds) via the draft's authorNames, so it is
    // no longer folded into the notes.
    final notes = _asString(dance['notes'])?.trim();
    if (notes != null && notes.isNotEmpty) {
      parts.add(notes);
    }
    // Multi-line sanitize: strip control/bidi/format spoofing characters from
    // the assembled free-text notes while keeping legitimate line breaks
    // (issue #444).
    return sanitizeImportedText(parts.join('\n\n')).trim();
  }

  String? _choreographerName(Map<String, Object?> dance) {
    final c = dance['choreographer'];
    if (c is String) return c.trim();
    if (c is Map) {
      final name = _asString(c['name']);
      if (name != null) return name.trim();
    }
    return _asString(dance['choreographer_name'])?.trim();
  }

  // --- Top-level shape helpers ----------------------------------------------

  /// Normalizes the decoded payload to a flat list of dance elements, or
  /// `null` when the root is not a recognizable ContraDB shape.
  static List<Object?>? _extractDanceElements(Object? decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map) {
      final dances = decoded['dances'];
      if (dances is List) return dances;
      final records = decoded['records'];
      if (records is List) return records;
      // A bare object is treated as a single dance (tolerant).
      return [decoded];
    }
    return null;
  }

  static String? _externalIdOf(Object? element) {
    if (element is! Map) return null;
    final id = element['id'];
    if (id != null) return id.toString();
    final title = _sanitizeLine(_asString(element['title']));
    if (title != null && title.isNotEmpty) {
      return 'title:${title.toLowerCase()}';
    }
    return null;
  }

  static String? _titleOf(Object? element) {
    if (element is! Map) return null;
    return _sanitizeLine(_asString(element['title']));
  }

  static String _reconstructText(
    String move,
    List<Object?> paramValues,
    String? note,
  ) {
    final parts = <String>[move];
    for (final v in paramValues) {
      if (v == null) continue;
      final s = v.toString().trim();
      if (s.isNotEmpty) parts.add(s);
    }
    if (note != null && note.isNotEmpty) parts.add('($note)');
    return parts.join(' ');
  }

  /// The last positional value that looks like a beat count, if any.
  static int? _trailingBeats(List<Object?> paramValues) {
    for (final v in paramValues.reversed) {
      final b = _asBeats(v);
      if (b != null) return b;
    }
    return null;
  }

  static final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );
}

// --- Value converters --------------------------------------------------------

typedef _Conv = Object? Function(Object? raw);

/// A conversion that sets several params from one positional value: a
/// fraction amount sets `fraction` and `amount` together (#2120).
final class _ParamGroup {
  const _ParamGroup(this.params);
  final Map<String, Object?> params;
}

/// One positional parameter in a ContraDB move's `parameter_values`: our
/// named [name] and a [convert] that maps the ContraDB value into our
/// vocabulary (returning `null` when it cannot convert cleanly, or a
/// [_ParamGroup] when it sets more than one param).
class _PosParam {
  const _PosParam(this.name, this.convert);
  final String name;
  final _Conv convert;
}

/// A ContraDB move's mapping onto our taxonomy: the target [move] id, the
/// ordered [positional] parameter conversion table, and any [pinned] params
/// (aliases / term migrations, e.g. see saw → do si do left shoulder).
class _MoveMap {
  const _MoveMap(
    this.move,
    this.positional, {
    this.pinned = const {},
    this.strict = false,
  });
  final String move;
  final List<_PosParam> positional;
  final Map<String, Object?> pinned;

  /// Whether a stated value that does not convert sends the whole figure to
  /// custom text, instead of being dropped (with an info issue) for the
  /// taxonomy default. For a move whose default would state something the
  /// source did not say: a star promenade's `center` read from a value it
  /// cannot express (#2789).
  final bool strict;
}

String _normalizeMove(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'[\s_&-]+'), ' ');

String? _asString(Object? v) => v is String ? v : (v == null ? null : '$v');

/// Sanitizes a single-line imported string (title, author, formation detail),
/// stripping control, bidi-override and invisible/format characters plus any
/// embedded tab/newline/CR (issue #444). The title also feeds external-id
/// derivation (`title:<lowercased title>`), so removing line breaks keeps those
/// ids stable. Returns null for null/blank/all-stripped input.
String? _sanitizeLine(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final clean = sanitizeImportedText(trimmed, allowLineBreaks: false).trim();
  return clean.isEmpty ? null : clean;
}

bool? _asFlag(Object? v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    if (s == 'true' || s == 'yes' || s == '1') return true;
    if (s == 'false' || s == 'no' || s == '0') return false;
  }
  return null;
}

int? _asBeats(Object? v) {
  final n = _asNum(v);
  if (n == null) return null;
  final b = n.round();
  if (b < 0 || b > 64) return null;
  return b;
}

num? _asNum(Object? v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v.trim());
  return null;
}

Object? _dancers(Object? raw) {
  final s = _asString(raw);
  if (s == null) return null;
  return contradbDancerVocab[s.trim().toLowerCase()];
}

Object? _hand(Object? raw) {
  final s = _asString(raw)?.trim().toLowerCase();
  if (s == 'right' || s == 'left') return s;
  return null;
}

Object? _shoulder(Object? raw) => _hand(raw);

/// ContraDB's `chooser_pair`, the only dancers its star promenade offers for
/// the center (libfigure `param.js`, `subject_pair_gentlespoons`), mapped to
/// our tokens. Any other value is not a center this table can express.
const Map<String, String> _contradbStarPromenadeCenters = {
  'gentlespoons': 'role1s',
  'ladles': 'role2s',
  'ones': 'ones',
  'twos': 'twos',
  'first corners': 'firstCorners',
  'second corners': 'secondCorners',
};

Object? _starPromenadeCenter(Object? raw) =>
    _contradbStarPromenadeCenters[_asString(raw)?.trim().toLowerCase()];

/// A star promenade's `xhand_spin`: `right`/`left`, or ContraDB's `*` (any
/// hand), which states none and so reads as `unspecified` here; the builder
/// then leaves it unstored ([starPromenadeCenterParams]).
Object? _starPromenadeHand(Object? raw) =>
    _asString(raw)?.trim() == '*' ? ParamVocab.unspecified : _hand(raw);

Object? _spin(Object? raw) {
  final s = _asString(raw);
  if (s == null) return null;
  final n = _stripSeparators(s);
  if (n == 'clockwise' || n == 'cw') return 'clockwise';
  if (n == 'counterclockwise' || n == 'ccw') return 'counterclockwise';
  return null;
}

/// ContraDB rotations are stored in degrees (90–900). Convert to our turns
/// (0.25–2.5), snapped to a quarter turn. Values already in the turn range
/// (≤2.5) are treated as turns.
Object? _turns(Object? raw) {
  final n = _asNum(raw);
  if (n == null) return null;
  final turns = n > 2.5 ? n / 360.0 : n.toDouble();
  final snapped = (turns * 4).round() / 4;
  if (snapped < 0.25 || snapped > 2.5) return null;
  return snapped;
}

/// ContraDB "places" travel. Large values (>10) are read as degrees
/// (one place ≈ 90°); otherwise taken as a place count. Clamped to 1..10.
Object? _places(Object? raw) {
  final n = _asNum(raw);
  if (n == null) return null;
  final places = n > 10 ? (n / 90).round() : n.round();
  if (places < 1) return 1;
  if (places > 10) return 10;
  return places;
}

/// ContraDB `half_or_full`. ContraDB itself writes only 0.5 and 1.0 (the
/// half-or-full stringifier in its libfigure `param.js` throws on anything
/// else), so any other number
/// is foreign data. A quarter step up to 2½ keeps its amount, as `other` with
/// [fractionAmountParam] when no named value states it (#2120); a number
/// outside that domain is still not a named fraction, so it is `other` with
/// no amount, which reads as unstated rather than as a guess.
Object? _fraction(Object? raw) {
  final n = _asNum(raw);
  if (n != null) {
    final params = fractionParamsForAmount(n);
    if (params == null) return 'other';
    return params.length == 1 ? params['fraction'] : _ParamGroup(params);
  }
  final s = _asString(raw)?.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  switch (s) {
    case 'quarter':
      return 'quarter';
    case 'half':
      return 'half';
    case 'threequarter':
    case 'threequarters':
      return 'threeQuarter';
    case 'full':
    case 'whole':
      return 'full';
    case 'other':
      return 'other';
  }
  return null;
}

Object? _direction(Object? raw) {
  final s = _asString(raw)?.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  switch (s) {
    case 'along':
      return 'along';
    case 'across':
      return 'across';
    case 'rightdiagonal':
      return 'rightDiagonal';
    case 'leftdiagonal':
      return 'leftDiagonal';
    case 'in':
      return 'in';
    case 'out':
      return 'out';
    case 'up':
      return 'up';
    case 'down':
      return 'down';
  }
  return null;
}

Object? Function(Object?) _flag() =>
    (raw) => _asFlag(raw);

/// roll_away's `half_sashay`: true stores true; false stores nothing (an
/// empty [_ParamGroup], so no "did not convert" issue is raised), leaving the
/// default half sashay (#2736, decision 2). An unreadable value is null, as
/// [_flag]'s is.
Object? _halfSashayFlag(Object? raw) => switch (_asFlag(raw)) {
  true => true,
  false => const _ParamGroup({}),
  null => null,
};

Object? Function(Object?) _beatsConv() =>
    (raw) => _asBeats(raw);

/// A choice converter over a fixed allowed set, with optional ContraDB→ours
/// [aliases]. Matching is case- and separator-insensitive (spaces, `_`, and
/// `-` are all ignored), so `forward_then_backward` and `forward then
/// backward` both match.
_Conv _choice(Set<String> allowed, {Map<String, String> aliases = const {}}) {
  final norm = <String, String>{
    for (final a in allowed) _stripSeparators(a): a,
    for (final e in aliases.entries) _stripSeparators(e.key): e.value,
  };
  return (raw) {
    final s = _asString(raw);
    if (s == null) return null;
    return norm[_stripSeparators(s)];
  };
}

/// Lowercases and removes separators (whitespace, `_`, `-`) for
/// separator-insensitive vocabulary matching.
String _stripSeparators(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');

/// The positional→named conversion table per ContraDB move (keys normalized by
/// [_normalizeMove]). Positional order is the **assumed** `defineFigure` order;
/// `beats` is taken as the trailing positional value. Aliases / term migrations
/// pin fixed params. See the class doc-comment for the no-real-fixture caveat.
final Map<String, _MoveMap> _moveMappings = {
  'swing': _MoveMap('swing', [
    _PosParam('who', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  'meltdown swing': _MoveMap(
    'swing',
    [_PosParam('who', _dancers), _PosParam('beats', _beatsConv())],
    pinned: {'prefix': 'meltdown'},
  ),
  'balance': _MoveMap('balance', [
    _PosParam('who', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  'balance the ring': _MoveMap('balance_the_ring', [
    _PosParam('beats', _beatsConv()),
  ]),
  'allemande': _MoveMap('allemande', [
    _PosParam('who', _dancers),
    _PosParam('hand', _hand),
    _PosParam('travel', _turns),
    _PosParam('beats', _beatsConv()),
  ]),
  'allemande orbit': _MoveMap('allemande_orbit', [
    _PosParam('who', _dancers),
    _PosParam('hand', _hand),
    _PosParam('inner', _turns),
    _PosParam('outer', _turns),
    _PosParam('beats', _beatsConv()),
  ]),
  'do si do': _MoveMap('do_si_do', [
    _PosParam('who', _dancers),
    _PosParam('travel', _turns),
    _PosParam('beats', _beatsConv()),
  ]),
  'see saw': _MoveMap(
    'do_si_do',
    [
      _PosParam('who', _dancers),
      _PosParam('travel', _turns),
      _PosParam('beats', _beatsConv()),
    ],
    pinned: {'shoulder': 'left'},
  ),
  'box the gnat': _MoveMap('box_the_gnat', [
    _PosParam('who', _dancers),
    _PosParam('hand', _hand),
    _PosParam('beats', _beatsConv()),
  ]),
  'swat the flea': _MoveMap(
    'box_the_gnat',
    [_PosParam('who', _dancers), _PosParam('beats', _beatsConv())],
    pinned: {'hand': 'left'},
  ),
  // Term migration: gyre → shoulder_round (community/TCB usage post-2022).
  'gyre': _MoveMap('shoulder_round', [
    _PosParam('who', _dancers),
    _PosParam('shoulder', _shoulder),
    _PosParam('travel', _turns),
    _PosParam('beats', _beatsConv()),
  ]),
  'gypsy': _MoveMap('shoulder_round', [
    _PosParam('who', _dancers),
    _PosParam('shoulder', _shoulder),
    _PosParam('travel', _turns),
    _PosParam('beats', _beatsConv()),
  ]),
  'petronella': _MoveMap('petronella', [
    _PosParam('balance', _flag()),
    _PosParam('beats', _beatsConv()),
  ]),
  'long lines': _MoveMap('long_lines', [
    _PosParam('goBack', _flag()),
    _PosParam('beats', _beatsConv()),
  ]),
  'pass through': _MoveMap('pass_through', [
    _PosParam('where', _direction),
    _PosParam('shoulder', _shoulder),
    _PosParam('beats', _beatsConv()),
  ]),
  'pass by': _MoveMap('pass_by', [
    _PosParam('who', _dancers),
    _PosParam('shoulder', _shoulder),
    _PosParam('beats', _beatsConv()),
  ]),
  'right left through': _MoveMap('right_left_through', [
    _PosParam('where', _direction),
    _PosParam('beats', _beatsConv()),
  ]),
  'chain': _MoveMap('chain', [
    _PosParam('who', _dancers),
    _PosParam('where', _direction),
    _PosParam('beats', _beatsConv()),
  ]),
  'promenade': _MoveMap('promenade', [
    _PosParam('who', _dancers),
    _PosParam('where', _direction),
    _PosParam('beats', _beatsConv()),
  ]),
  // ContraDB's `who` + `hand` name the dancers in the CENTER of the star, and
  // our `who` names the dancer picked up on the side (#843), which ContraDB
  // never states. Since taxonomy v41 (#2789) the center has its own params:
  // ContraDB's `who` fills `center` and its `hand` fills `centerHand`, and
  // `who` is pinned to `unspecified` so ContraDB's value can never reach it
  // (the maintainer's decision 2 on #2789). `strict`: a center, hand or
  // amount this table cannot express sends the line to custom text rather
  // than leaving a default standing in for it.
  // A null center leaves `center` unstated. The HTML import reads an absent
  // subject as `gentlespoons` instead, because there libfigure's prose leaves
  // out exactly that default (`who != "gentlespoons" && swho`); a null in the
  // JSON is no such omission *(agent's call, 2026-12-12; rejected: `role1s`,
  // which would state a center the record does not)*.
  'star promenade': _MoveMap(
    'star_promenade',
    [
      _PosParam('center', _starPromenadeCenter),
      _PosParam('centerHand', _starPromenadeHand),
      _PosParam('travel', _turns),
      _PosParam('beats', _beatsConv()),
    ],
    pinned: {'who': ParamVocab.unspecified},
    strict: true,
  ),
  'roll away': _MoveMap('roll_away', [
    _PosParam('who', _dancers),
    _PosParam('whom', _dancers),
    // ContraDB's `half_sashay` defaults to false and is almost never set,
    // so it is not read as meaning the guiding dancer stays put: a false
    // stores nothing and the roll away keeps the taxonomy's default, a half
    // sashay (maintainer decision 2 on #2736).
    _PosParam('halfSashay', _halfSashayFlag),
    _PosParam('beats', _beatsConv()),
  ]),
  'butterfly whirl': _MoveMap('butterfly_whirl', [
    _PosParam('beats', _beatsConv()),
  ]),
  'arch and dive': _MoveMap('arch_and_dive', [
    _PosParam('who', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  'california twirl': _MoveMap('california_twirl', [
    _PosParam('who', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  'stand still': _MoveMap('stand_still', [_PosParam('beats', _beatsConv())]),
  'slide along set': _MoveMap('slide_along_set', [
    _PosParam('slide', _choice({'left', 'right'})),
    _PosParam('beats', _beatsConv()),
  ]),
  'mad robin': _MoveMap('mad_robin', [
    _PosParam('who', _dancers),
    _PosParam('travel', _turns),
    _PosParam('beats', _beatsConv()),
  ]),
  'revolving door': _MoveMap('revolving_door', [
    _PosParam('who', _dancers),
    _PosParam('hand', _hand),
    _PosParam('whom', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  // libfigure `gate` — positional (subject, object, gate_face, beats_8).
  // `figure.js:844`: "'ones gate twos' means: ones, extend a hand to twos -
  // twos walk forward, ones back up, orbiting around the joined hands" — so the
  // SUBJECT backs up (`who`) and the OBJECT walks forward (`whom`). `gate_face`
  // is the ENDING FACING, not a travel direction: `figure.js:841` renders
  // `words(ssubject, smove, sobject, "to face", sgate_face)` over
  // `{up:"up the set", down:"down the set", in:"into the set",
  // out:"out of the set"}` (`param.js:711`). ContraDB states no rotation sense
  // and no turn amount, so `direction`/`travel`/`pair` stay `unspecified`
  // (v22).
  'gate': _MoveMap('gate', [
    _PosParam('who', _dancers),
    _PosParam('whom', _dancers),
    _PosParam('endFacing', _choice({'up', 'down', 'in', 'out'})),
    _PosParam('beats', _beatsConv()),
  ]),
  'give and take': _MoveMap('give_and_take', [
    _PosParam('who', _dancers),
    _PosParam('whom', _dancers),
    _PosParam('give', _flag()),
    _PosParam('beats', _beatsConv()),
  ]),
  'pull by': _MoveMap('pull_by', [
    _PosParam('who', _dancers),
    _PosParam('balance', _flag()),
    _PosParam('hand', _hand),
    _PosParam('beats', _beatsConv()),
  ]),
  'cross trails': _MoveMap('cross_trails', [
    _PosParam('who', _dancers),
    _PosParam('where', _direction),
    _PosParam('who2', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  'down the hall': _MoveMap('down_the_hall', [
    _PosParam('who', _dancers),
    _PosParam(
      'facing',
      _choice(
        {'forward', 'forwardThenBackward', 'backward'},
        aliases: {'forwardthenbackward': 'forwardThenBackward'},
      ),
    ),
    _PosParam('ender', _choice(_downTheHallEnders)),
    _PosParam('beats', _beatsConv()),
  ]),
  'up the hall': _MoveMap('up_the_hall', [
    _PosParam('who', _dancers),
    _PosParam(
      'facing',
      _choice(
        {'forward', 'forwardThenBackward', 'backward'},
        aliases: {'forwardthenbackward': 'forwardThenBackward'},
      ),
    ),
    _PosParam('ender', _choice(_downTheHallEnders)),
    _PosParam('beats', _beatsConv()),
  ]),
  // `zig_zag.places` and `destination` (taxonomy v41, #2705) are left out on
  // purpose: ContraDB's zig zag has no formal for either (its four are who,
  // spin, ender and beats), so a ContraDB figure is always one place with no
  // stated destination, the defaults. This adapter keeps a figure's note as
  // written; only the figure-text reader (`contradb_figure_dialect.dart`'s
  // `_zigZag`) reads a "to <dancers>" from the text.
  'zig zag': _MoveMap('zig_zag', [
    _PosParam('who', _dancers),
    _PosParam('slide', _choice({'left', 'right'})),
    _PosParam('ender', _choice({'none', 'ring', 'allemande'})),
    _PosParam('beats', _beatsConv()),
  ]),
  'slice': _MoveMap('slice', [
    _PosParam('slice', _choice({'left', 'right'})),
    _PosParam('by', _choice({'couple', 'dancer'})),
    _PosParam('return', _choice({'straight', 'diagonal', 'none'})),
    _PosParam('beats', _beatsConv()),
  ]),
  'contra corners': _MoveMap('contra_corners', [
    _PosParam('who', _dancers),
    _PosParam('custom', (raw) => _asString(raw)),
    _PosParam('beats', _beatsConv()),
  ]),
  'turn alone': _MoveMap('turn_alone', [
    _PosParam('who', _dancers),
    _PosParam('custom', (raw) => _asString(raw)),
    _PosParam('beats', _beatsConv()),
  ]),
  'figure 8': _MoveMap('figure_8', [
    _PosParam('who', _dancers),
    _PosParam('fraction', _fraction),
    _PosParam('beats', _beatsConv()),
  ]),
  'rory o more': _MoveMap('rory_o_more', [
    _PosParam('who', _dancers),
    _PosParam('balance', _flag()),
    _PosParam('slide', _choice({'left', 'right'})),
    _PosParam('beats', _beatsConv()),
  ]),
  'poussette': _MoveMap('poussette', [
    _PosParam('who', _dancers),
    _PosParam('whom', _dancers),
    _PosParam('fraction', _fraction),
    _PosParam('direction', _spin),
    _PosParam('beats', _beatsConv()),
  ]),
  'circle': _MoveMap('circle', [
    _PosParam('direction', _choice({'left', 'right'})),
    _PosParam('places', _places),
    _PosParam('beats', _beatsConv()),
  ]),
  'star': _MoveMap('star', [
    _PosParam('hand', _hand),
    _PosParam('places', _places),
    _PosParam('beats', _beatsConv()),
  ]),
  'facing star': _MoveMap('facing_star', [
    _PosParam('who', _dancers),
    _PosParam('direction', _spin),
    _PosParam('places', _places),
    _PosParam('beats', _beatsConv()),
  ]),
  'square through': _MoveMap('square_through', [
    _PosParam('who', _dancers),
    _PosParam('who2', _dancers),
    _PosParam('places', _places),
    _PosParam('beats', _beatsConv()),
  ]),
  'hey': _MoveMap('hey', [
    _PosParam('pass1', _dancers),
    _PosParam('shoulder', _shoulder),
    _PosParam(
      'length',
      _choice(
        {'lessThanHalf', 'half', 'betweenHalfAndFull', 'full'},
        aliases: {
          'lessthanhalf': 'lessThanHalf',
          'betweenhalfandfull': 'betweenHalfAndFull',
        },
      ),
    ),
    _PosParam('where', _direction),
    _PosParam('beats', _beatsConv()),
  ]),
  'dolphin hey': _MoveMap('dolphin_hey', [
    _PosParam('who', _dancers),
    _PosParam('shoulder', _shoulder),
    _PosParam('beats', _beatsConv()),
  ]),
  'form long waves': _MoveMap('form_long_waves', [
    _PosParam('who', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  'form a long wave': _MoveMap('form_a_long_wave', [
    _PosParam('who', _dancers),
    _PosParam('beats', _beatsConv()),
  ]),
  // Issue #290: `form_an_ocean_wave` was removed from the taxonomy (v14).
  // ContraDB's "form an ocean wave" defaults to pass_through=true, so map it to
  // `pass_the_ocean` (carry beats) rather than letting it degrade to an
  // unknown-move custom figure. (The legacy minimal mapping only ever carried
  // beats; retargeting the id keeps that behavior while pointing at a live move.)
  'form an ocean wave': _MoveMap('pass_the_ocean', [
    _PosParam('beats', _beatsConv()),
  ]),
};

/// The hall enders read here: ContraDB's, and the taxonomy's
/// `rightHandHighRole2` (v42, #3191). ContraDB's `right-high` names no dancer
/// and is always the plain `rightHandHigh`.
const Set<String> _downTheHallEnders = {
  'none',
  'turnCouple',
  'turnAlone',
  'circle',
  'cozy',
  'cloverleaf',
  'threadNeedle',
  hallEnderRightHandHigh,
  hallEnderRightHandHighRole2,
  'slidingDoors',
};
