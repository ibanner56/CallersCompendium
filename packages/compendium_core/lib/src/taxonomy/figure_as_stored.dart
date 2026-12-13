/// A figure as a write that normalises taxonomy stores it: its legacy and
/// inverse-pair move IDs normalised (taxonomy v25, v35, v34), then, in a
/// dance that borrows, rewritten as the twin that maps it fully (ADR-010
/// §4.6).
///
/// `DanceRepository` applies this to every figure it saves; it lives here,
/// pure, so that what compares an incoming body with a stored one (dedupe's
/// `choreographyFingerprint`, sync merge's settlement of an equal-stamp tie)
/// reads the figures exactly as a save would store them, without a database.
library;

import '../model/bar_count.dart';
import '../model/dance.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/phrase_structure.dart';
import '../serialization/figure_codec.dart';
import '../util/text_sanitizer.dart';
import 'borrowed_twin_upgrade.dart';
import 'figure_counterparts.dart';
import 'param_change_rules.dart';
import 'param_types.dart';
import 'taxonomy.dart';
import 'taxonomy_registry.dart';

/// [figure] with its move ID routed through [Taxonomy.resolvedMoveId],
/// recursing into structural-container sub-figures. Returns [figure] itself
/// when nothing is re-routed.
Figure normaliseFigureMoveId(Figure figure, Taxonomy taxonomy) {
  if (figure.isContainer) {
    List<Figure>? subs;
    final origSubs = figure.subFigures;
    for (var i = 0; i < origSubs.length; i++) {
      final sub = origSubs[i];
      final resolved = normaliseFigureMoveId(sub, taxonomy);
      if (!identical(resolved, sub) && subs == null) {
        subs = origSubs.sublist(0, i);
      }
      subs?.add(resolved);
    }
    if (subs == null) return figure;
    // Use copyWith so schemaVersion, customOrigin, assumedSubject, and
    // walkthroughOverride / wordingOverride survive — a bare Figure(...)
    // resets them to defaults, which silently loses metadata during the
    // one-time migration.
    return figure.copyWith(
      params: {...figure.params, 'figures': List<Figure>.unmodifiable(subs)},
    );
  }
  final resolvedId = taxonomy.resolvedMoveId(figure);
  // Routed to another id, it keeps what each param it leaves out meant
  // under the id it came with (a pass through's unstated `who` stays
  // unstated as a pass by, taxonomy v40).
  var routed = figure.params;
  if (resolvedId != figure.move) {
    routed = Map<String, Object?>.of(figure.params);
    keepOmittedMeaning(taxonomy, figure.move, resolvedId, routed);
  }
  // Under the id it is routed to, without the value an alias listed as a
  // move pins (a long lines stores no `formation`, taxonomy v39).
  final params = taxonomy.withoutListedAliasPins(resolvedId, routed);
  return resolvedId != figure.move || !identical(params, figure.params)
      ? figure.copyWith(move: resolvedId, params: params)
      : figure;
}

/// [figure] with a legacy assumed TCB `mad_robin` subject normalised
/// (taxonomy v34), recursing into structural-container sub-figures. Only a
/// figure with an assumed subject and no explicit `who` is changed; an
/// explicit value is a user- or source-authored fact. Returns [figure]
/// itself when nothing changes.
Figure normaliseFigureTaxonomyV34(Figure figure) {
  if (figure.isContainer) {
    List<Figure>? subs;
    final origSubs = figure.subFigures;
    for (var i = 0; i < origSubs.length; i++) {
      final sub = origSubs[i];
      final result = normaliseFigureTaxonomyV34(sub);
      if (!identical(result, sub) && subs == null) {
        subs = origSubs.sublist(0, i);
      }
      subs?.add(result);
    }
    if (subs == null) return figure;
    return figure.copyWith(
      params: {...figure.params, 'figures': List<Figure>.unmodifiable(subs)},
    );
  }
  if (figure.move != 'mad_robin' ||
      !figure.assumedSubject ||
      figure.params.containsKey('who')) {
    return figure;
  }
  return figure.copyWith(
    params: {...figure.params, 'who': ParamVocab.unspecified},
    assumedSubject: false,
  );
}

/// [figure]'s move IDs as a write that normalises taxonomy stores them:
/// [normaliseFigureMoveId], then [Taxonomy.normalizeFigureV35], then
/// [normaliseFigureTaxonomyV34], the order `DanceRepository` applies them to
/// a dance. Returns [figure] itself when nothing changes.
Figure figureMoveIdsAsStored(Figure figure, Taxonomy taxonomy) =>
    normaliseFigureTaxonomyV34(
      taxonomy.normalizeFigureV35(normaliseFigureMoveId(figure, taxonomy)),
    );

/// The `figures` of [body], an archive-shaped dance body (a sync body after
/// its shareable projection included), with each figure as a save stores it:
/// move IDs normalised ([figureMoveIdsAsStored]), then a borrowed figure a
/// twin maps fully rewritten as that twin ([upgradeBorrowedTwinFigure]), in
/// the dance of the body's `form` (its form's name) and counted in the bars
/// the body's `phraseStructure`, `meter` and `beatsPerBar` give
/// ([danceBodyBeatsPerBarForTwins]), as a save of the decoded dance counts
/// them ([danceBeatsPerBarForTwins]). An entry that
/// changes is re-encoded ([figureToJson]); every other entry is returned
/// exactly as given, and the `figures` value itself when nothing changes,
/// when it is not a list, or when any entry does not decode as a figure: a
/// save treats such a list as unreadable and changes none of it.
///
/// [taxonomy] defaults to `shippedTaxonomies.anyForm`, the taxonomy the app
/// gives `DanceRepository`; [counterparts] to the shipped twin tables. The
/// result therefore depends on this build's taxonomies and twin tables: two
/// builds with different ones can read the same list differently. On one
/// build it depends on the body alone, so every device reads the same body
/// the same way (sync merge's equal-stamp tie rule relies on it).
Object? danceFiguresJsonAsStored(
  Map<String, Object?> body, {
  Taxonomy? taxonomy,
  FigureCounterparts? counterparts,
}) {
  final figures = body['figures'];
  if (figures is! List) return figures;
  final form = body['form'];
  final danceForm = form is String ? DanceForm.values.asNameMap()[form] : null;
  final beatsPerBar = danceForm == null
      ? null
      : danceBodyBeatsPerBarForTwins(body, danceForm);
  final moves = taxonomy ?? shippedTaxonomies.anyForm;
  // A list a save cannot read whole is unreadable figures to it, and it
  // changes none of them (`DanceRepository._figureSourceFor`, which catches
  // the same two errors: a FormatException from the codec, an ArgumentError
  // from the Figure constructor, e.g. an empty move). So such a list is
  // compared exactly as given.
  final decoded = <Figure>[];
  for (final raw in figures) {
    if (raw is! Map<String, Object?>) return figures;
    try {
      decoded.add(figureFromJson(raw));
    } on FormatException {
      // diagnostics: silent — compared as given; a save cannot read it either.
      return figures;
    } on ArgumentError {
      // diagnostics: silent — compared as given; a save cannot read it either.
      return figures;
    }
  }
  List<Object?>? next;
  for (var i = 0; i < decoded.length; i++) {
    final figure = decoded[i];
    final normalised = figureMoveIdsAsStored(figure, moves);
    final upgraded = danceForm == null
        ? null
        : upgradeBorrowedTwinFigure(
            normalised,
            danceForm,
            beatsPerBar: beatsPerBar,
            counterparts: counterparts,
          );
    final stored = upgraded ?? normalised;
    if (identical(stored, figure)) continue;
    (next ??= List<Object?>.of(figures))[i] = figureToJson(stored);
  }
  return next ?? figures;
}

/// [danceBeatsPerBarForTwins] of the dance of [form] that [body], an
/// archive-shaped dance body, decodes to: its `phraseStructure`, `meter` and
/// `beatsPerBar` read as the archive codec and the [Dance] constructor read
/// them (the texts sanitized, the meter cut to [kMaxMusicLabelLength], a
/// count kept only in range for an English dance). Null where the body
/// holds a value the codec would refuse, or a structure that does not
/// parse: no dance decodes from it, and the count is kept as it is.
int? danceBodyBeatsPerBarForTwins(Map<String, Object?> body, DanceForm form) {
  final rawStructure = body['phraseStructure'] ?? '';
  final rawMeter = body['meter'] ?? '';
  final rawBeatsPerBar = body['beatsPerBar'];
  if (rawStructure is! String || rawMeter is! String) return null;
  if (rawBeatsPerBar != null && rawBeatsPerBar is! int) return null;
  final PhraseStructure structure;
  try {
    structure = PhraseStructure.parse(sanitizeImportedText(rawStructure));
  } on FormatException {
    // diagnostics: silent — no dance decodes from such a body, and the count
    // is kept as it is.
    return null;
  }
  final meter = sanitizeImportedText(rawMeter);
  final stated = rawBeatsPerBar as int?;
  return danceBeatsPerBar(
    form,
    structure,
    meter: meter.length <= kMaxMusicLabelLength
        ? meter
        : meter.substring(0, kMaxMusicLabelLength),
    beatsPerBar:
        stated != null &&
            formHasBeatsPerBar(form) &&
            isDanceBeatsPerBarInRange(stated)
        ? stated
        : null,
  );
}
