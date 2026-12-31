import 'dart:convert';

import 'package:drift/drift.dart';

import '../../dialect/canonicalize.dart';
import '../../dialect/dialect.dart';
import '../../dialect/renderer.dart';
import '../../taxonomy/roll_away_relationships.dart';
import '../../model/custom_field.dart';
import '../../model/dance.dart';
import '../../model/dance_link.dart';
import '../../model/enums.dart';
import '../../model/figure_source.dart';
import '../../model/step_marks.dart';
import '../../model/tunes_source.dart';
import '../../model/figure.dart';
import '../../model/figure_line.dart';
import '../../model/formation.dart';
import '../../model/partial_date.dart';
import '../../model/phrase_structure.dart';
import '../../model/provenance.dart' as model;
import '../../model/source_citation.dart';
import '../../model/stored_timestamp.dart';
import '../../search/search_sort.dart';
import '../../search/title_sort_key.dart';
import '../../search/filter.dart';
import '../../search/filter_compiler.dart';
import '../../search/search_enrichment.dart';
import '../../search/fts_query.dart';
import '../../serialization/figure_codec.dart';
import '../figure_reparse.dart';
import '../../sync/sync_record_kind.dart';
import '../../sync/sync_review.dart' show syncConflictChoiceReason;
import '../../taxonomy/borrowed_twin_upgrade.dart';
import '../../taxonomy/ecd_taxonomy.dart';
import '../../taxonomy/figure_as_stored.dart';
import '../../taxonomy/figure_counterparts.dart';
import '../../taxonomy/form_figures.dart';
import '../../taxonomy/sequence_span.dart';
import '../../taxonomy/param_types.dart';
import '../../taxonomy/taxonomy.dart';
import '../calling_history_scope.dart';
import '../database.dart';
import '../existence.dart';
import '../permanent_deletion.dart';
import '../shareable_text.dart';
import '../tables.dart';
import '../utc_datetime.dart';
import 'custom_field_repository.dart';
import 'difficulty_level_repository.dart';
import 'sync_local_repository.dart';
import '../../taxonomy/user_figure_use.dart';
import '../../taxonomy/user_figure_switch.dart';
import '../../model/user_glossary.dart';
import 'user_glossary_repository.dart';

/// Progress of a [DanceRepository.rebuildAllDerived] pass: [completed] of
/// [total] dances have had their derived `dance_figures`/`dance_fts` rows
/// rewritten.
///
/// Emitted once with `completed == 0` before any work starts and again after
/// every committed chunk, so a UI can render determinate progress and the
/// post-migration rebuild never appears hung on a large collection (#440).
/// [completed] is monotonically non-decreasing and ends at [total].
class DerivedRebuildProgress {
  const DerivedRebuildProgress({required this.completed, required this.total});

  /// Number of dances whose derived rows have been rewritten and committed.
  final int completed;

  /// Total number of dances the rebuild will process (including soft-deleted,
  /// which stay in `dance_fts` and are filtered at query time — see #439).
  final int total;

  /// Fraction in `[0, 1]`; `1` when there is nothing to rebuild ([total] == 0).
  double get fraction => total == 0 ? 1 : completed / total;

  @override
  bool operator ==(Object other) =>
      other is DerivedRebuildProgress &&
      other.completed == completed &&
      other.total == total;

  @override
  int get hashCode => Object.hash(completed, total);

  @override
  String toString() => 'DerivedRebuildProgress($completed/$total)';
}

/// Callback invoked with monotonically non-decreasing [DerivedRebuildProgress]
/// while [DanceRepository.rebuildAllDerived] runs.
typedef DerivedRebuildProgressCallback =
    void Function(DerivedRebuildProgress progress);

/// What [DanceRepository.upgradeBorrowedTwinsInStore] did.
class BorrowedTwinStoreUpgrade {
  const BorrowedTwinStoreUpgrade({
    required this.upgraded,
    required this.failed,
  });

  /// Dances written with their borrowed figures upgraded.
  final int upgraded;

  /// Dances that needed examining or writing and could not be: their write,
  /// or their chunk's, threw and was rolled back. Zero when every candidate
  /// was examined, and written where it changed.
  final int failed;

  @override
  String toString() =>
      'BorrowedTwinStoreUpgrade(upgraded: $upgraded, failed: $failed)';
}

const Set<String> _legacyCallersBoxRollAwayRelationships = {
  'neighbors',
  'partners',
};

/// One clause of a Caller's Box roll-away note as the importer before taxonomy
/// v41 stored it (#2736): a role rolling (with or without a direction) or
/// staying put.
final RegExp _callersBoxStayPutClauseRe = RegExp(
  r'^(role1s|role2s) (roll|stays? put)(?: (?:left|right))?$',
);

final RegExp _legacyCallersBoxRollAwayClauseRe = RegExp(
  r'^(role1s|role2s) (roll|side-step|step aside)(?: (left|right))?$',
);

/// The text a custom-field value contributes to the search index.
///
/// A number reads the way a caller types it ([customNumberText]): a whole
/// number is "3", never the "3.0" `double.toString` gives, which indexed a
/// stray "0" token beside it. Every other value indexes as its own `toString`.
String _customValueIndexText(Object? value) =>
    value is num ? customNumberText(value) : value.toString();

/// CRUD + search for [Dance]s.
///
/// A write rebuilds the derived indexes ([DanceFigures] rows,
/// `dance_fts`, and `dance_substring_fts`) from `figures_json`, and from the
/// live definitions of the user's own figures it uses (#1023), inside the same
/// transaction, per
/// `docs/design/storage.md` — the derived tables are never the source of
/// truth and are always safe to drop and recompute (see [rebuildAllDerived]).
///
/// Some writes skip the rebuild. The batch level, status, rating and tune
/// setters change none of the rebuild's inputs and pass `rebuildDerived: false` for
/// speed (see [_updateMany]). Sync writes can pass it too: the phased inbound
/// writes ([writeFromSyncParent], [writeFromSyncRelations]) do not rebuild, and
/// the sync apply reindexes the dances its batch affected itself afterwards
/// ([reindexDerived], #1929).
class DanceRepository {
  /// [_taxonomy] resolves, renders and normalizes the stored figures of every
  /// dance, whatever its form, so the app passes `shippedTaxonomies.anyForm`
  /// (`TaxonomyRegistry`): a stored move ID's prefix names the form whose
  /// taxonomy defines it (ADR-006 §5.1). It is also the vocabulary search
  /// reads move names with, across dances of every form.
  ///
  /// [taxonomyForForm] gives the vocabulary a dance's own text is re-parsed
  /// with (#417), whose form is the dance's; the app passes
  /// `shippedTaxonomies.forForm`. An import-gap line in a contra dance is
  /// read as another form's figures only as the re-parse reads borrowed
  /// figures (ADR-010 §4.4: English ones, none shadowed), and with it a
  /// square's never is. Without it, every form re-parses with [_taxonomy],
  /// and borrows as [_taxonomy]'s form does.
  DanceRepository(this._db, this._taxonomy, {this._taxonomyForForm});

  final CompendiumDatabase _db;
  final Taxonomy _taxonomy;
  final Taxonomy Function(DanceForm form)? _taxonomyForForm;

  /// The taxonomy a dance of [form]'s text is re-parsed with.
  Taxonomy _parseTaxonomy(DanceForm form) =>
      _taxonomyForForm?.call(form) ?? _taxonomy;

  /// Returns [dance] with every figure's move id normalised through
  /// [Taxonomy.resolvedMoveId]. Returns the original [dance] unchanged if no
  /// figures need re-routing (avoids an allocation when nothing moves).
  Dance _normaliseMoveIds(Dance dance) {
    List<Figure>? normalised;
    final figures = switch (dance.figuresSource) {
      DecodedFigures(figures: final list) => list,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (figures == null) return dance;
    for (var i = 0; i < figures.length; i++) {
      final f = figures[i];
      final resolved = _normaliseFigure(f);
      if (!identical(resolved, f) && normalised == null) {
        // First change: lazily allocate and backfill.
        normalised = figures.sublist(0, i);
      }
      normalised?.add(resolved);
    }
    return normalised != null ? dance.copyWith(figures: normalised) : dance;
  }

  /// Public entry point for [_normaliseMoveIds], used by the one-time
  /// migration in [CompendiumRepositories._normaliseInversePairMoveIdsIfNeeded].
  Dance normaliseMoveIdsPublic(Dance dance) => _normaliseMoveIds(dance);

  /// Returns [dance] with the retired `star_promenade.hand` param stripped from
  /// every figure that still carries it, recursing into structural-container
  /// sub-figures.
  /// Returns the original [dance] unchanged when nothing carries it (avoiding
  /// an allocation, and letting the caller skip the write entirely).
  ///
  /// Used by the one-time pass in
  /// [CompendiumRepositories._stripStarPromenadeHandIfNeeded] (taxonomy v26,
  /// #843). Nothing WRITES this param any more, so unlike [_normaliseMoveIds]
  /// there is no write-time counterpart — this exists purely to retire data
  /// already on disk.
  Dance stripStarPromenadeHandPublic(Dance dance) {
    List<Figure>? stripped;
    final figures = switch (dance.figuresSource) {
      DecodedFigures(figures: final list) => list,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (figures == null) return dance;
    for (var i = 0; i < figures.length; i++) {
      final f = figures[i];
      final result = _stripStarPromenadeHand(f);
      if (!identical(result, f) && stripped == null) {
        stripped = figures.sublist(0, i);
      }
      stripped?.add(result);
    }
    return stripped != null ? dance.copyWith(figures: stripped) : dance;
  }

  /// Removes the legacy explicit `partners` subject from imported bare
  /// `box_circulate` figures, retaining the taxonomy default as authoritative.
  /// Explicitly authored `partners` figures are preserved.
  Dance normaliseTaxonomyV33Public(Dance dance) {
    List<Figure>? normalised;
    final figures = switch (dance.figuresSource) {
      DecodedFigures(figures: final list) => list,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (figures == null) return dance;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _normaliseTaxonomyV33Figure(figure);
      if (!identical(result, figure) && normalised == null) {
        normalised = figures.sublist(0, i);
      }
      normalised?.add(result);
    }
    return normalised != null ? dance.copyWith(figures: normalised) : dance;
  }

  /// Normalizes legacy assumed TCB `mad_robin` subjects, recursing into
  /// structural-container sub-figures. Only figures with an assumed subject and
  /// no explicit `who` are changed; explicit values remain user/source-authored
  /// facts.
  Dance normaliseTaxonomyV34Public(Dance dance) {
    List<Figure>? normalised;
    final figures = switch (dance.figuresSource) {
      DecodedFigures(figures: final list) => list,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (figures == null) return dance;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _normaliseTaxonomyV34Figure(figure);
      if (!identical(result, figure) && normalised == null) {
        normalised = figures.sublist(0, i);
      }

      normalised?.add(result);
    }
    return normalised != null ? dance.copyWith(figures: normalised) : dance;
  }

  /// Normalizes legacy v34 figure ids and parameter keys recursively.
  List<Figure> normaliseTaxonomyV35FiguresPublic(List<Figure> figures) {
    List<Figure>? normalised;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _taxonomy.normalizeFigureV35(figure);
      if (!identical(result, figure) && normalised == null) {
        normalised = figures.sublist(0, i);
      }
      normalised?.add(result);
    }
    return normalised ?? figures;
  }

  Dance normaliseTaxonomyV35Public(Dance dance) {
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    final figures = normaliseTaxonomyV35FiguresPublic(source);
    return identical(figures, source)
        ? dance
        : dance.copyWith(figures: figures);
  }

  Figure _normaliseTaxonomyV34Figure(Figure figure) =>
      normaliseFigureTaxonomyV34(figure);

  Figure _normaliseTaxonomyV33Figure(Figure figure) {
    if (figure.isContainer) {
      List<Figure>? subs;
      final origSubs = figure.subFigures;
      for (var i = 0; i < origSubs.length; i++) {
        final sub = origSubs[i];
        final result = _normaliseTaxonomyV33Figure(sub);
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
    if (figure.move != 'box_circulate' ||
        !figure.assumedSubject ||
        figure.params['who'] != 'partners') {
      return figure;
    }
    return figure.copyWith(
      params: {...figure.params}..remove('who'),
      assumedSubject: false,
    );
  }

  /// Strips a single figure's retired `star_promenade.hand`, recursing into
  /// structural-container sub-figures. Returns the original [figure] unchanged
  /// when nothing needs stripping.
  Figure _stripStarPromenadeHand(Figure figure) {
    if (figure.isContainer) {
      List<Figure>? subs;
      final origSubs = figure.subFigures;
      for (var i = 0; i < origSubs.length; i++) {
        final sub = origSubs[i];
        final result = _stripStarPromenadeHand(sub);
        if (!identical(result, sub) && subs == null) {
          subs = origSubs.sublist(0, i);
        }
        subs?.add(result);
      }
      if (subs == null) return figure;
      // copyWith, not a bare Figure(...), so schemaVersion / customOrigin /
      // assumedSubject / walkthroughOverride / wordingOverride survive the
      // one-time pass.
      return figure.copyWith(
        params: {...figure.params, 'figures': List<Figure>.unmodifiable(subs)},
      );
    }
    if (figure.move != 'star_promenade' || !figure.params.containsKey('hand')) {
      return figure;
    }
    return figure.copyWith(params: {...figure.params}..remove('hand'));
  }

  /// Returns [dance] with the role-implied `hand` written into every `chain`
  /// figure that names a `who` of `role1s`/`role2s` but stores no `hand` yet,
  /// recursing into structural-container sub-figures. Returns the original
  /// [dance] unchanged when nothing needs backfilling (avoiding an allocation,
  /// and letting the caller skip the write entirely).
  ///
  /// Used by the one-time pass in
  /// [CompendiumRepositories._backfillChainHandIfNeeded] (#976, taxonomy v28).
  /// A chain with no stored `who` is deliberately left alone — see
  /// [chainHandBackfillDoneKey]'s doc comment for why.
  Dance backfillChainHandPublic(Dance dance) {
    List<Figure>? backfilled;
    final figures = switch (dance.figuresSource) {
      DecodedFigures(figures: final list) => list,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (figures == null) return dance;
    for (var i = 0; i < figures.length; i++) {
      final f = figures[i];
      final result = _backfillChainHand(f);
      if (!identical(result, f) && backfilled == null) {
        backfilled = figures.sublist(0, i);
      }
      backfilled?.add(result);
    }
    return backfilled != null ? dance.copyWith(figures: backfilled) : dance;
  }

  /// Writes `bothSides: true` into every `ecd_set` of [dance] that does not
  /// state it (ECD taxonomy v2, #2850), recursing into structural-container
  /// sub-figures; see [ecdSetBothSidesBackfillDoneKey]. Returns [dance]
  /// itself when nothing changes, and leaves unreadable stored figures as
  /// they are.
  Dance backfillEcdSetBothSidesPublic(Dance dance) {
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    final backfilled = backfillEcdSetBothSidesFigures(source);
    if (identical(backfilled, source)) return dance;
    return dance.copyWith(figures: backfilled);
  }

  /// [backfillEcdSetBothSidesPublic] over a figure list: [figures] itself
  /// when no figure changes.
  List<Figure> backfillEcdSetBothSidesFigures(List<Figure> figures) {
    List<Figure>? backfilled;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _backfillEcdSetBothSides(figure);
      if (!identical(result, figure) && backfilled == null) {
        backfilled = figures.sublist(0, i);
      }
      backfilled?.add(result);
    }
    return backfilled ?? figures;
  }

  Figure _backfillEcdSetBothSides(Figure figure) {
    if (figure.isContainer) {
      final subFigures = figure.subFigures;
      final backfilled = backfillEcdSetBothSidesFigures(subFigures);
      if (identical(backfilled, subFigures)) return figure;
      return figure.copyWith(
        params: {
          ...figure.params,
          'figures': List<Figure>.unmodifiable(backfilled),
        },
      );
    }
    if (figure.move != 'ecd_set' ||
        figure.params.containsKey(ecdSetBothSidesParam)) {
      return figure;
    }
    return figure.copyWith(
      params: {...figure.params, ecdSetBothSidesParam: true},
    );
  }

  /// Moves a star promenade's center from its note into the `center` and
  /// `centerHand` params (taxonomy v41, #2789), recursing into
  /// structural-container sub-figures; see
  /// [starPromenadeCenterNoteMigrationDoneKey]. Returns [dance] itself when
  /// nothing changes, and leaves unreadable stored figures as they are.
  Dance migrateStarPromenadeCenterNotesPublic(Dance dance) {
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    final migrated = migrateStarPromenadeCenterNoteFigures(source);
    if (identical(migrated, source)) return dance;
    return dance.copyWith(figures: migrated);
  }

  /// [migrateStarPromenadeCenterNotesPublic] over a figure list: [figures]
  /// itself when no figure changes.
  List<Figure> migrateStarPromenadeCenterNoteFigures(List<Figure> figures) {
    List<Figure>? migrated;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _migrateStarPromenadeCenterNote(figure);
      if (!identical(result, figure) && migrated == null) {
        migrated = figures.sublist(0, i);
      }
      migrated?.add(result);
    }
    return migrated ?? figures;
  }

  Figure _migrateStarPromenadeCenterNote(Figure figure) {
    if (figure.isContainer) {
      final subFigures = figure.subFigures;
      final migrated = migrateStarPromenadeCenterNoteFigures(subFigures);
      if (identical(migrated, subFigures)) return figure;
      return figure.copyWith(
        params: {
          ...figure.params,
          'figures': List<Figure>.unmodifiable(migrated),
        },
      );
    }
    if (figure.move != 'star_promenade') return figure;
    bool unstated(Object? value) =>
        value == null || value == ParamVocab.unspecified;
    if (!unstated(figure.params['center']) ||
        !unstated(figure.params['centerHand'])) {
      return figure;
    }
    final match = _starPromenadeCenterNoteRe.firstMatch(figure.note ?? '');
    if (match == null) return figure;
    final center = match.group(1)!;
    if (!ParamVocab.dancerSets.contains(center)) return figure;
    // Built whole, not with `copyWith`, which cannot clear the note.
    return Figure(
      schemaVersion: figure.schemaVersion,
      move: figure.move,
      params: {...figure.params, 'center': center, 'centerHand': match[2]},
      progression: figure.progression,
      customOrigin: figure.customOrigin,
      assumedSubject: figure.assumedSubject,
      walkthroughOverride: figure.walkthroughOverride,
      wordingOverride: figure.wordingOverride,
    );
  }

  /// Moves an ECD turn single's end facing from its note into `endFacing`
  /// and `endFacingWhom` (ECD taxonomy v2, #2861), recursing into
  /// structural-container sub-figures; see
  /// [ecdTurnSingleFacingNoteMigrationDoneKey]. Returns [dance] itself when
  /// nothing changes, and leaves unreadable stored figures as they are.
  Dance migrateEcdTurnSingleFacingNotesPublic(Dance dance) {
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    final migrated = migrateEcdTurnSingleFacingNoteFigures(source);
    if (identical(migrated, source)) return dance;
    return dance.copyWith(figures: migrated);
  }

  /// [migrateEcdTurnSingleFacingNotesPublic] over a figure list: [figures]
  /// itself when no figure changes.
  List<Figure> migrateEcdTurnSingleFacingNoteFigures(List<Figure> figures) {
    List<Figure>? migrated;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _migrateEcdTurnSingleFacingNote(figure);
      if (!identical(result, figure) && migrated == null) {
        migrated = figures.sublist(0, i);
      }
      migrated?.add(result);
    }
    return migrated ?? figures;
  }

  Figure _migrateEcdTurnSingleFacingNote(Figure figure) {
    if (figure.isContainer) {
      final subFigures = figure.subFigures;
      final migrated = migrateEcdTurnSingleFacingNoteFigures(subFigures);
      if (identical(migrated, subFigures)) return figure;
      return figure.copyWith(
        params: {
          ...figure.params,
          'figures': List<Figure>.unmodifiable(migrated),
        },
      );
    }
    if (figure.move != 'ecd_turn_single') return figure;
    final facing = figure.params['endFacing'];
    if (facing != null && facing != ParamVocab.unspecified) return figure;
    final parts = (figure.note ?? '').split('; ');
    final matches = [
      for (final (i, part) in parts.indexed)
        if (_ecdTurnSingleFacingNoteRe.firstMatch(part) case final m?) (i, m),
    ];
    // One phrase only: two would be a note this pass did not write.
    if (matches.length != 1) return figure;
    final (index, match) = matches.single;
    final rest = [...parts]..removeAt(index);
    // Built whole, not with `copyWith`, which cannot clear the note.
    return Figure(
      schemaVersion: figure.schemaVersion,
      move: figure.move,
      params: {
        ...figure.params,
        'endFacing': ecdEndFacingDancer,
        ecdEndFacingWhomParam: match.group(1)!,
      },
      note: rest.isEmpty ? null : rest.join('; '),
      progression: figure.progression,
      customOrigin: figure.customOrigin,
      assumedSubject: figure.assumedSubject,
      walkthroughOverride: figure.walkthroughOverride,
      wordingOverride: figure.wordingOverride,
    );
  }

  /// The note part the ECD line reader wrote for a turn single's facing
  /// before ECD taxonomy v2 (`turn single right face P`).
  static final RegExp _ecdTurnSingleFacingNoteRe = RegExp(
    r'^end facing (partners|neighbors)$',
  );

  /// The whole note the Caller's Box import wrote for a `(WR)`-style cell
  /// before taxonomy v41: a canonical dancer token, then the hand.
  static final RegExp _starPromenadeCenterNoteRe = RegExp(
    r'^([A-Za-z0-9]+) by the (right|left) in the center$',
  );

  /// Repairs Caller's Box `roll_away` figures imported before contra taxonomy
  /// v41 from a `(W roll R, M stay put)` line (#2736; see
  /// [callersBoxRollAwayStayPutRepairDoneKey]), recursing into
  /// structural-container sub-figures, so they read as a fresh import does:
  /// the role that stays put is `who` and `halfSashay` is false. The caller
  /// must scope this pass to Caller's Box provenance; this transformer only
  /// recognizes the shapes the earlier importer stored, with no `halfSashay`
  /// and the annotation kept only as a note such as `role2s roll right,
  /// role1s stay put`: either no `who`, an assumed subject and a relationship
  /// `whom` (`Partner roll away (…)`), or a `who` the line named that is the
  /// role staying put (`Gents roll away partners (W roll R, M stay put)`). A
  /// stated `halfSashay` is left alone, so a flag set by hand is kept (the
  /// implementer's call), even though a fresh import of a line that also says
  /// "with a half sashay" reads the annotation instead.
  List<Figure> repairCallersBoxStayPutRollAwayFiguresPublic(
    List<Figure> figures,
  ) => _mapFigures(figures, _repairCallersBoxStayPutRollAway);

  /// [repairCallersBoxStayPutRollAwayFiguresPublic] over a whole [dance],
  /// leaving unreadable stored figures exactly as they are (#1347).
  Dance repairCallersBoxStayPutRollAwayPublic(Dance dance) {
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    final repaired = repairCallersBoxStayPutRollAwayFiguresPublic(source);
    if (identical(repaired, source)) return dance;
    return dance.copyWith(figures: repaired);
  }

  Figure _repairCallersBoxStayPutRollAway(Figure figure) {
    if (figure.move != 'roll_away' || figure.params.containsKey('halfSashay')) {
      return figure;
    }
    final stayer = _callersBoxStayPutRole(figure.note);
    if (stayer == null) return figure;
    final who = figure.params['who'];
    if (who == null) {
      if (!figure.assumedSubject ||
          !rollAwayRelationships.contains(figure.params['whom'])) {
        return figure;
      }
      return figure.copyWith(
        params: {...figure.params, 'who': stayer, 'halfSashay': false},
        assumedSubject: false,
      );
    }
    if (who != stayer) return figure;
    return figure.copyWith(params: {...figure.params, 'halfSashay': false});
  }

  /// The role a stored Caller's Box roll-away note says stays put: the one
  /// segment (annotations are joined with `; `) that is exactly two clauses,
  /// one role rolling and the other role staying put. Null otherwise.
  String? _callersBoxStayPutRole(String? note) {
    if (note == null) return null;
    String? found;
    for (final segment in note.split('; ')) {
      final clauses = segment.split(', ');
      if (clauses.length != 2) continue;
      final parsed = [
        for (final clause in clauses)
          _callersBoxStayPutClauseRe.firstMatch(clause),
      ];
      if (parsed.any((m) => m == null)) continue;
      final rolls = parsed.where((m) => m!.group(2) == 'roll').toList();
      final stays = parsed.where((m) => m!.group(2) != 'roll').toList();
      if (rolls.length != 1 || stays.length != 1) continue;
      if (rolls.single!.group(1) == stays.single!.group(1)) continue;
      if (found != null) return null;
      found = stays.single!.group(1);
    }
    return found;
  }

  /// Maps [transform] over [figures] and, recursively, over the sub-figures
  /// of structural containers. Returns [figures] itself, and a container
  /// itself, when nothing changes.
  List<Figure> _mapFigures(
    List<Figure> figures,
    Figure Function(Figure) transform,
  ) {
    List<Figure>? mapped;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      Figure result;
      if (figure.isContainer) {
        final subs = figure.subFigures;
        final mappedSubs = _mapFigures(subs, transform);
        result = identical(mappedSubs, subs)
            ? figure
            : figure.copyWith(
                params: {
                  ...figure.params,
                  'figures': List<Figure>.unmodifiable(mappedSubs),
                },
              );
      } else {
        result = transform(figure);
      }
      if (!identical(result, figure) && mapped == null) {
        mapped = figures.sublist(0, i);
      }
      mapped?.add(result);
    }
    return mapped ?? figures;
  }

  /// Repairs the legacy CallersBox `roll_away` subject/relationship assignment
  /// (#1192), recursing into structural-container sub-figures. The caller must
  /// scope this pass to CallersBox provenance; this transformer only recognizes
  /// the exact persisted figure shape emitted by the buggy parser.
  Dance repairLegacyCallersBoxRollAwayPublic(Dance dance) {
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    final repaired = repairLegacyCallersBoxRollAwayFiguresPublic(source);
    if (identical(repaired, source)) return dance;
    return dance.copyWith(figures: repaired);
  }

  /// Repairs the figures in a dance without requiring the caller to hydrate
  /// unrelated dance metadata or child relations.
  List<Figure> repairLegacyCallersBoxRollAwayFiguresPublic(
    List<Figure> figures,
  ) {
    List<Figure>? repaired;
    for (var i = 0; i < figures.length; i++) {
      final figure = figures[i];
      final result = _repairLegacyCallersBoxRollAway(figure);
      if (!identical(result, figure) && repaired == null) {
        repaired = figures.sublist(0, i);
      }
      repaired?.add(result);
    }
    return repaired ?? figures;
  }

  Figure _repairLegacyCallersBoxRollAway(Figure figure) {
    if (figure.isContainer) {
      List<Figure>? repaired;
      final subFigures = figure.subFigures;
      for (var i = 0; i < subFigures.length; i++) {
        final subFigure = subFigures[i];
        final result = _repairLegacyCallersBoxRollAway(subFigure);
        if (!identical(result, subFigure) && repaired == null) {
          repaired = subFigures.sublist(0, i);
        }
        repaired?.add(result);
      }
      if (repaired == null) return figure;
      return figure.copyWith(
        params: {
          ...figure.params,
          'figures': List<Figure>.unmodifiable(repaired),
        },
      );
    }

    if (figure.move != 'roll_away' ||
        figure.assumedSubject ||
        figure.params.containsKey('whom') ||
        !_legacyCallersBoxRollAwayRelationships.contains(
          figure.params['who'],
        )) {
      return figure;
    }

    final clauses = _legacyCallersBoxRollAwayClauses(figure.note);
    if (clauses == null) return figure;
    final rolling = clauses.where((clause) => clause.$2 == 'roll').toList();
    final nonRolling = clauses.where((clause) => clause.$2 != 'roll').toList();
    if (rolling.length != 1 || nonRolling.length != 1) return figure;

    return figure.copyWith(
      params: {
        ...figure.params,
        'who': nonRolling.single.$1,
        'whom': figure.params['who'],
      },
      assumedSubject: false,
    );
  }

  List<(String, String)>? _legacyCallersBoxRollAwayClauses(String? note) {
    if (note == null) return null;
    final clauses = note.split(', ');
    if (clauses.length != 2) return null;
    final parsed = <(String, String)>[];
    for (final clause in clauses) {
      final match = _legacyCallersBoxRollAwayClauseRe.firstMatch(clause);
      if (match == null) return null;
      parsed.add((match.group(1)!, match.group(2)!));
    }
    if (parsed[0].$1 == parsed[1].$1) return null;
    return parsed;
  }

  /// Backfills a single figure's `chain.hand`, recursing into
  /// structural-container sub-figures. Returns the original [figure] unchanged
  /// when nothing needs backfilling.
  Figure _backfillChainHand(Figure figure) {
    if (figure.isContainer) {
      List<Figure>? subs;
      final origSubs = figure.subFigures;
      for (var i = 0; i < origSubs.length; i++) {
        final sub = origSubs[i];
        final result = _backfillChainHand(sub);
        if (!identical(result, sub) && subs == null) {
          subs = origSubs.sublist(0, i);
        }
        subs?.add(result);
      }
      if (subs == null) return figure;
      // copyWith, not a bare Figure(...), so schemaVersion / customOrigin /
      // assumedSubject / walkthroughOverride / wordingOverride survive the
      // one-time pass.
      return figure.copyWith(
        params: {...figure.params, 'figures': List<Figure>.unmodifiable(subs)},
      );
    }
    if (figure.move != 'chain' || figure.params.containsKey('hand')) {
      return figure;
    }
    final who = figure.params['who'];
    if (who is! String) return figure;
    final hand = chainHandForWho(who);
    if (hand == null) return figure;
    return figure.copyWith(params: {...figure.params, 'hand': hand});
  }

  /// [normaliseFigureMoveId] with this repository's taxonomy: [figure] itself
  /// when nothing is re-routed (avoids an allocation when nothing moves).
  Figure _normaliseFigure(Figure figure) =>
      normaliseFigureMoveId(figure, _taxonomy);

  /// Writes a new dance, or overwrites one wholesale.
  ///
  /// [upgradeBorrowedTwins] (default true) upgrades the dance's borrowed
  /// figures that a twin maps fully as it writes (ADR-010 §4.6,
  /// [_normalisedForWrite]). A caller that writes a dance with the
  /// `updatedAt` it already had, restoring an earlier state rather than
  /// editing it, passes false: an upgrade there would change the body under
  /// an old stamp (sync-spec §6.5, I1), and a peer holding that dance at that
  /// stamp would meet an equal-stamp conflict. Such a caller upgrades
  /// afterwards with [upgradeBorrowedTwinsInStore], which stamps, or leaves
  /// it to the next save, sync or pass.
  Future<void> create(Dance dance, {bool upgradeBorrowedTwins = true}) =>
      _upsert(dance, upgradeTwins: upgradeBorrowedTwins);

  /// Writes an existing dance.
  ///
  /// Pass `localUserEdit: true` only when the person using the app deliberately
  /// edited this dance: that cancels a peer's pending tombstone for it
  /// (sync-spec §6.8, [cancelPendingSyncDeletionForLocalEdit]). It defaults to
  /// false because imports, archive restore and automatic writes share this
  /// method, and a cancellation they did not intend reverses a peer's deletion.
  ///
  /// [create] takes no such flag on purpose: a dance being created carries an
  /// id no peer has tombstoned, so there is never a hold for it to cancel.
  ///
  /// [upgradeBorrowedTwins] is [create]'s: false for a write that keeps the
  /// dance's earlier `updatedAt`.
  Future<void> update(
    Dance dance, {
    bool localUserEdit = false,
    bool upgradeBorrowedTwins = true,
  }) => _upsert(
    dance,
    localUserEdit: localUserEdit,
    upgradeTwins: upgradeBorrowedTwins,
  );

  /// Persists a validated peer body without taxonomy migration side effects.
  ///
  /// Sync records already passed wire admission and must retain their exact
  /// serialized content; ordinary editor/import writes may normalize legacy
  /// taxonomy IDs, and upgrade borrowed figures to their twins (ADR-010
  /// §4.6), before persistence. A synced dance's borrowed figures are
  /// upgraded afterwards, as a stamped edit ([upgradeBorrowedTwinsInStore]).
  Future<void> writeFromSync(
    Dance dance, {
    bool rebuildDerived = true,
    Iterable<CustomFieldValue> additionalDeviceLocalCustomFields = const [],
  }) => _upsert(
    dance,
    normalizeTaxonomy: false,
    preserveDeviceLocalCustomFields: true,
    additionalDeviceLocalCustomFields: additionalDeviceLocalCustomFields,
    rebuildDerived: rebuildDerived,
  );

  /// Persists only the dance row for a two-phase inbound sync write.
  Future<void> writeFromSyncParent(Dance dance) => _upsert(
    dance,
    normalizeTaxonomy: false,
    preserveDeviceLocalCustomFields: true,
    writeRelations: false,
  );

  /// Persists only the dance's dependent rows for a two-phase inbound write.
  Future<void> writeFromSyncRelations(Dance dance) => _upsert(
    dance,
    normalizeTaxonomy: false,
    preserveDeviceLocalCustomFields: true,
    writeParent: false,
    rebuildDerived: false,
  );

  /// [dance] as a write that normalises taxonomy stores it: legacy and
  /// inverse-pair move IDs normalised (v25, v34, v35), then its borrowed
  /// figures that a twin maps fully upgraded to the twin (ADR-010 §4.6,
  /// [upgradeBorrowedTwins]). Sync-written records skip this: they keep a
  /// peer's exact bytes, and are upgraded afterwards as a stamped edit
  /// ([upgradeBorrowedTwinsInStore]).
  Dance _normalisedForWrite(Dance dance, {required bool upgradeTwins}) {
    final normalised = _normalisedMoveIds(dance);
    return upgradeTwins ? upgradeBorrowedTwins(normalised).dance : normalised;
  }

  /// [dance] with legacy and inverse-pair move IDs normalised (v25, v34,
  /// v35), and nothing else changed.
  Dance _normalisedMoveIds(Dance dance) => normaliseTaxonomyV34Public(
    _normaliseTaxonomyV35Dance(_normaliseMoveIds(dance)),
  );

  Future<void> _upsert(
    Dance dance, {
    bool normalizeTaxonomy = true,
    bool preserveDeviceLocalCustomFields = false,
    Iterable<CustomFieldValue> additionalDeviceLocalCustomFields = const [],
    bool writeParent = true,
    bool writeRelations = true,
    bool rebuildDerived = true,
    bool localUserEdit = false,
    bool upgradeTwins = true,
  }) => _db.transaction(() async {
    assertUtc(dance.createdAt, 'dance.createdAt');
    assertUtc(dance.updatedAt, 'dance.updatedAt');
    assertUtcOrNull(dance.deletedAt, 'dance.deletedAt');
    assertUtcOrNull(
      dance.provenance?.importedAt,
      'dance.provenance.importedAt',
    );
    // v25 (#870): normalise move ids for inverse-pair aliases before
    // persisting. This is the single convergence point for all figure writers.
    // v34-v35: normalize legacy figures here as well as in one-time sweeps, so
    // restores and later imports cannot reintroduce old taxonomy keys.
    // ADR-010 §4.6: a borrowed figure a twin maps fully becomes that twin, so
    // a save or an import stores it upgraded ([_normalisedForWrite]).
    final normalisedDance = normalizeTaxonomy
        ? _normalisedForWrite(dance, upgradeTwins: upgradeTwins)
        : dance;
    final difficultyLevelId = normalisedDance.difficultyLevelId;
    if (difficultyLevelId != null) {
      // A dance that is itself a tombstone may cite a tombstoned level, and
      // inbound validation accepts exactly that: `validateInboundReferences`
      // relaxes its liveness predicate for a record with a `deletedAt`
      // (`allowTombstonedReferences`). Keeping this guard strict for the same
      // record made the two disagree, and because every inbound tombstone is
      // named to the storage adapter, that disagreement escalated a per-record
      // failure into a whole-batch rollback that repeated on every pass and
      // stalled Device Sync permanently. The liveness requirement still holds
      // for a live dance, which is the case the guard exists for.
      final requireLiveLevel = normalisedDance.deletedAt == null;
      final level =
          await (_db.select(_db.difficultyLevels)..where(
                (t) =>
                    t.id.equals(difficultyLevelId) &
                    (requireLiveLevel
                        ? t.deletedAt.isNull()
                        : const Constant(true)),
              ))
              .getSingleOrNull();
      if (level == null) {
        throw StateError(
          'dance "${dance.id}" has an unknown difficulty level '
          '"$difficultyLevelId"',
        );
      }
    }
    // Whether this write creates the dance. Only asked when the derived rows
    // are about to be rebuilt, and only of a write that owns the parent row.
    final isNewDance =
        writeParent &&
        rebuildDerived &&
        await (_db.selectOnly(_db.dances)
                  ..addColumns([_db.dances.id])
                  ..where(_db.dances.id.equals(normalisedDance.id))
                  ..limit(1))
                .getSingleOrNull() ==
            null;
    if (writeParent) {
      await _db
          .into(_db.dances)
          .insertOnConflictUpdate(
            DancesCompanion.insert(
              id: normalisedDance.id,
              title: normalizeShareableText(normalisedDance.title),
              form: normalisedDance.form,
              formationShape: normalisedDance.formation.shape,
              formationDetail: Value(
                normalisedDance.formation.detail == null
                    ? null
                    : normalizeShareableText(normalisedDance.formation.detail!),
              ),
              formationImproper: Value(normalisedDance.formation.improper),
              formationFieldsJson: Value(
                normalizeShareableJsonTextOrNull(
                  normalisedDance.formation.fieldsJson,
                ),
              ),
              progression: normalisedDance.progression,
              phraseStructure: Value(normalisedDance.phraseStructure.raw),
              // The single place a Dance's transcription becomes stored bytes.
              // An undecodable one is written back **verbatim**: it is not
              // re-encoded, and deliberately not re-normalised either, because
              // normalising requires decoding it as JSON and the whole premise
              // is that it may not be. Anything else here would let an ordinary
              // edit to a title or a tag destroy a transcription the app merely
              // cannot read today (#1347).
              figuresJson: Value(switch (normalisedDance.figuresSource) {
                DecodedFigures(:final figures) => normalizeShareableJsonText(
                  encodeFigures(figures),
                ),
                UnreadableFigures(:final storedJson) => storedJson,
              }),
              hook: Value(normalizeShareableText(normalisedDance.hook)),
              callingNotes: Value(
                normalizeShareableText(normalisedDance.callingNotes),
              ),
              walkthrough: Value(
                normalizeShareableText(normalisedDance.walkthrough),
              ),
              meter: Value(normalizeShareableText(normalisedDance.meter)),
              musicalKey: Value(
                normalizeShareableText(normalisedDance.musicalKey),
              ),
              alternateTitles: Value(
                normalizeShareableText(
                  alternateTitlesColumnText(normalisedDance.alternateTitles),
                ),
              ),
              barnesReference: Value(
                normalizeShareableText(normalisedDance.barnesReference),
              ),
              tempo: Value(normalisedDance.tempo),
              beatsPerBar: Value(normalisedDance.beatsPerBar),
              squareKind: Value(
                normalizeShareableText(normalisedDance.squareKind.wireName),
              ),
              repeatOrder: Value(
                normalizeShareableText(normalisedDance.repeatOrder.wireName),
              ),
              repeatOrderText: Value(
                normalizeShareableText(normalisedDance.repeatOrderText),
              ),
              newPartner: Value(
                normalizeShareableText(normalisedDance.newPartner.wireName),
              ),
              newPartnerText: Value(
                normalizeShareableText(normalisedDance.newPartnerText),
              ),
              singing: Value(normalisedDance.singing),
              freeForm: Value(normalisedDance.freeForm),
              status: normalisedDance.status,
              levelId: Value(dance.difficultyLevelId),
              mixedLevel: Value(dance.mixedLevel),
              mixer: Value(dance.mixer),
              rating: Value(dance.rating),
              composedOn: Value(dance.composedOn?.serialize()),
              interpretedOn: Value(dance.interpretedOn?.serialize()),
              revisedOn: Value(dance.revisedOn?.serialize()),
              // Re-emitted verbatim when it could not be decoded, and
              // deliberately not re-normalised either: normalising requires
              // decoding it as JSON, and the premise is that it may not be.
              tunesJson: Value(switch (dance.tunesSource) {
                DecodedTunes(:final tunes) => normalizeShareableJsonText(
                  jsonEncode(tunes),
                ),
                UnreadableTunes(:final storedJson) => storedJson,
              }),
              createdAt: dance.createdAt,
              updatedAt: dance.updatedAt,
              deletedAt: Value(dance.deletedAt),
            ),
          );
      await seedExistenceIfMissing(
        _db,
        table: _db.dances,
        keyColumn: 'id',
        key: dance.id,
      );
      if (localUserEdit) {
        await cancelPendingSyncDeletionForLocalEdit(
          _db,
          kind: SyncRecordKind.dance,
          recordId: dance.id,
          table: _db.dances,
          keyColumn: 'id',
          // The model carries this write's instant; there is no separately
          // resolved `now` on this path.
          at: dance.updatedAt,
        );
      }
    }

    if (writeRelations) {
      await (_db.delete(
        _db.danceAuthors,
      )..where((t) => t.danceId.equals(dance.id))).go();
      for (var i = 0; i < dance.authorIds.length; i++) {
        await _db
            .into(_db.danceAuthors)
            .insert(
              DanceAuthorsCompanion.insert(
                danceId: dance.id,
                choreographerId: dance.authorIds[i],
                position: i,
              ),
            );
      }
      await (_db.delete(
        _db.danceInterpreters,
      )..where((t) => t.danceId.equals(dance.id))).go();
      for (var i = 0; i < dance.interpreterIds.length; i++) {
        await _db
            .into(_db.danceInterpreters)
            .insert(
              DanceInterpretersCompanion.insert(
                danceId: dance.id,
                choreographerId: dance.interpreterIds[i],
                position: i,
              ),
            );
      }

      // Joins to a tombstoned tag are kept. `TagRepository.delete` leaves them
      // so a revived tag returns with its dances, and `_tagsForMany` hides the
      // tombstoned tag, so `dance.tagIds` never lists it: clearing every row
      // here would read that absence as a removal and destroy the association
      // on any unrelated edit (a peer body cannot list it either, so this holds
      // for the sync-applied paths too). A join to a live or missing tag is
      // replaced by `dance.tagIds` as before.
      final tombstonedTagIds = _db.selectOnly(_db.tags)
        ..addColumns([_db.tags.id])
        ..where(_db.tags.deletedAt.isNotNull());
      await (_db.delete(_db.danceTags)..where(
            (t) =>
                t.danceId.equals(dance.id) &
                t.tagId.isNotInQuery(tombstonedTagIds),
          ))
          .go();
      for (final tagId in dance.tagIds) {
        // `insertOrIgnore`: a retained tombstoned join may already hold this
        // (dance, tag) primary key, which is the intended outcome, not an error.
        await _db
            .into(_db.danceTags)
            .insert(
              DanceTagsCompanion.insert(danceId: dance.id, tagId: tagId),
              mode: InsertMode.insertOrIgnore,
            );
      }

      await (_db.delete(
        _db.danceLinks,
      )..where((t) => t.danceId.equals(dance.id))).go();
      for (final link in dance.links) {
        await _db
            .into(_db.danceLinks)
            .insert(
              DanceLinksCompanion.insert(
                id: link.id,
                danceId: dance.id,
                kind: link.kind,
                url: Value(
                  link.url == null ? null : normalizeShareableText(link.url!),
                ),
                targetDanceId: Value(link.targetDanceId),
                label: Value(
                  link.label == null
                      ? null
                      : normalizeShareableText(link.label!),
                ),
                transitive: Value(link.transitive),
              ),
            );
      }

      await (_db.delete(
        _db.danceSources,
      )..where((t) => t.danceId.equals(dance.id))).go();
      for (var i = 0; i < dance.sourceCitations.length; i++) {
        final citation = dance.sourceCitations[i];
        await _db
            .into(_db.danceSources)
            .insert(
              DanceSourcesCompanion.insert(
                danceId: dance.id,
                sourceId: citation.sourceId,
                page: Value(
                  citation.page == null
                      ? null
                      : normalizeShareableText(citation.page!),
                ),
                number: Value(
                  citation.number == null
                      ? null
                      : normalizeShareableText(citation.number!),
                ),
                position: i,
              ),
            );
      }

      final deviceLocalCustomFields = preserveDeviceLocalCustomFields
          ? await _deviceLocalCustomFields(dance.id)
          : const <CustomFieldValue>[];
      final preservedDeviceLocalCustomFields = <String, CustomFieldValue>{
        for (final value in deviceLocalCustomFields) value.fieldId: value,
      };
      for (final value in additionalDeviceLocalCustomFields) {
        preservedDeviceLocalCustomFields.putIfAbsent(
          value.fieldId,
          () => value,
        );
      }
      final incomingCustomFields = <String, CustomFieldValue>{
        for (final value in dance.customFields)
          if (!preservedDeviceLocalCustomFields.containsKey(value.fieldId))
            value.fieldId: value,
        ...preservedDeviceLocalCustomFields,
      };

      await (_db.delete(
        _db.customFieldValues,
      )..where((t) => t.danceId.equals(dance.id))).go();
      for (final value in incomingCustomFields.values) {
        final def = await (_db.select(
          _db.customFieldDefs,
        )..where((t) => t.id.equals(value.fieldId))).getSingleOrNull();
        if (def == null) {
          throw StateError(
            'dance "${dance.id}" has a value for unknown custom field '
            '"${value.fieldId}"',
          );
        }
        final fieldDef = CustomFieldDefRepository.toModel(def);
        if (fieldDef == null) {
          throw StateError(
            'dance "${dance.id}" has a value for custom field '
            '"${value.fieldId}" whose stored definition is corrupt',
          );
        }
        final (rawText, num) = encodeCustomFieldValue(value, fieldDef);
        await _db
            .into(_db.customFieldValues)
            .insert(
              CustomFieldValuesCompanion.insert(
                danceId: dance.id,
                fieldId: value.fieldId,
                valueText: Value(
                  rawText == null ? null : normalizeShareableText(rawText),
                ),
                valueNum: Value(num),
              ),
            );
      }

      await (_db.delete(
        _db.provenance,
      )..where((t) => t.danceId.equals(dance.id))).go();
      final prov = dance.provenance;
      if (prov != null) {
        await _db
            .into(_db.provenance)
            .insert(
              ProvenanceCompanion.insert(
                danceId: dance.id,
                source: prov.source,
                externalId: Value(
                  prov.externalId == null
                      ? null
                      : normalizeShareableText(prov.externalId!),
                ),
                importedAt: prov.importedAt,
                permission: Value(
                  prov.permission == null
                      ? null
                      : normalizeShareableText(prov.permission!),
                ),
                license: Value(
                  prov.license == null
                      ? null
                      : normalizeShareableText(prov.license!),
                ),
                sourceVersion: Value(
                  prov.sourceVersion == null
                      ? null
                      : normalizeShareableText(prov.sourceVersion!),
                ),
              ),
            );
      }

      if (rebuildDerived) {
        await _rebuildDerived(normalisedDance, isNewDance: isNewDance);
      }
    }
  });

  Future<List<CustomFieldValue>> _deviceLocalCustomFields(
    String danceId,
  ) async {
    final query = _db.select(_db.customFieldValues)
      ..where((table) => table.danceId.equals(danceId));
    final joined = query.join([
      innerJoin(
        _db.customFieldDefs,
        _db.customFieldDefs.id.equalsExp(_db.customFieldValues.fieldId) &
            _db.customFieldDefs.deletedAt.isNull() &
            _db.customFieldDefs.shareable.equals(false),
      ),
    ]);
    final rows = await joined.get();
    return [
      for (final row in rows)
        decodeCustomFieldValue(
          fieldId: row.readTable(_db.customFieldValues).fieldId,
          type: row.readTable(_db.customFieldDefs).type,
          valueText: row.readTable(_db.customFieldValues).valueText,
          valueNum: row.readTable(_db.customFieldValues).valueNum,
        ),
    ];
  }

  /// Reads active non-shareable values so a local-only value can survive a
  /// sync-side identity merge without entering the shareable wire body.
  Future<List<CustomFieldValue>> readDeviceLocalCustomFields(String danceId) =>
      _deviceLocalCustomFields(danceId);

  Dance _normaliseTaxonomyV35Dance(Dance dance) {
    List<Figure>? normalised;
    final source = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      // Nothing to transform, and the stored bytes must survive: returning
      // the dance unchanged leaves them exactly as read (#1347).
      UnreadableFigures() => null,
    };
    if (source == null) return dance;
    for (var i = 0; i < source.length; i++) {
      final figure = source[i];
      final result = _taxonomy.normalizeFigureV35(figure);
      if (!identical(result, figure) && normalised == null) {
        normalised = source.sublist(0, i);
      }
      normalised?.add(result);
    }
    return normalised == null ? dance : dance.copyWith(figures: normalised);
  }

  /// Rewrites the derived `dance_figures`/`dance_fts`/`dance_substring_fts` rows
  /// for a single dance:
  /// drops this dance's existing derived rows, then re-inserts them. Used by the
  /// per-write path ([_upsert]); the bulk [rebuildAllDerived] path instead
  /// clears every derived row once up front and calls [_insertDerivedRows]
  /// directly, so it never pays the per-dance `DELETE FROM dance_fts` scan.
  ///
  /// [isNewDance] means the dance had no `dances` row before this write, so it
  /// has no derived rows to drop: a hard delete removes them along with the
  /// dance ([hardDelete]), so a row-less id has none. Skipping the drop matters
  /// because both FTS tables carry `dance_id` UNINDEXED — each delete scans the
  /// whole table, so deleting for every dance of an N-dance import made it
  /// O(N²) (measured: per-dance commit cost rose from 0.57 ms at 1,000 dances to
  /// 1.66 ms at 8,000).
  Future<void> _rebuildDerived(Dance dance, {bool isNewDance = false}) async {
    if (!isNewDance) {
      await (_db.delete(
        _db.danceFigures,
      )..where((t) => t.danceId.equals(dance.id))).go();
      // Both FTS tables carry `dance_id` UNINDEXED, so these delete-by-scans are
      // fine for one existing dance on a write; [rebuildAllDerived]
      // deliberately avoids doing them N times (see there), and a brand-new
      // dance has nothing to delete.
      await _deleteFtsRows(dance.id);
    }
    await _insertDerivedRows(dance);
  }

  Future<void> _deleteFtsRows(String danceId) async {
    for (final table in const ['dance_fts', 'dance_substring_fts']) {
      await _db.customStatement('DELETE FROM $table WHERE dance_id = ?', [
        danceId,
      ]);
    }
  }

  /// [_deleteFtsRows] for many dances. `dance_id` is an `UNINDEXED` FTS column,
  /// so every statement is a full scan of the index; one `IN` per chunk (see
  /// [_chunkIds]) keeps a large [hardDelete] from scanning twice per dance.
  Future<void> _deleteFtsRowsFor(List<String> danceIds) async {
    for (final chunk in _chunkIds(danceIds)) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      for (final table in const ['dance_fts', 'dance_substring_fts']) {
        await _db.customStatement(
          'DELETE FROM $table WHERE dance_id IN ($placeholders)',
          chunk,
        );
      }
    }
  }

  /// Inserts this dance's `dance_figures` rows and its single `dance_fts` row,
  /// assuming any prior derived rows for it have already been removed by the
  /// caller. Extracted from [_rebuildDerived] so the bulk rebuild can re-insert
  /// after a one-shot clear instead of a per-dance delete+insert.
  ///
  /// [authorNames] (choreographer id → name), [sources] (published-source id
  /// → row) and [indexedFieldIds] (custom-field definition ids) let the bulk
  /// rebuild pass prefetched lookups so author/source/definition resolution
  /// doesn't fan out into a per-dance N+1 of single-row selects; when omitted
  /// (the single-write path) they are resolved on demand.
  ///
  /// All three prefetches are **live-only**: a soft-deleted author, source or
  /// field definition must contribute no searchable text (#898, #1358). The
  /// on-demand counterparts filter the same way, so the two paths cannot
  /// disagree about what a tombstoned parent contributes. [indexedFieldIds]
  /// is narrower still: only the definitions whose values the text index
  /// carries ([customFieldIndexesValueText]).
  ///
  /// [userFigures] is the user's own figures (#1023), prefetched by the bulk
  /// rebuild; when omitted, the ones this dance uses are read on demand. A
  /// use of one is indexed as it renders: its canonical text from the live
  /// definition, and its reference kept in `params_json` only while the use
  /// renders live from its figure, so a structured search for the figure
  /// never finds a use that shows only its stored line.
  Future<void> _insertDerivedRows(
    Dance dance, {
    Map<String, String>? authorNames,
    Map<String, PublishedSourceRow>? sources,
    Set<String>? indexedFieldIds,
    UserFigureCatalog? userFigures,
  }) async {
    final canonicalTexts = <String>[];
    final sectioned = dance.sectionedFigures;
    // No `dance_figures` rows for a transcription that cannot be read: there
    // are no figures to index. The dance still gets its title/FTS row below, so
    // it stays findable by title rather than vanishing from search entirely.
    final danceFigures = switch (dance.figuresSource) {
      DecodedFigures(:final figures) => figures,
      UnreadableFigures() => const <Figure>[],
    };
    final catalog = userFigures ?? await _userFiguresUsedBy(danceFigures);
    final renderer = FigureRenderer(_taxonomy, userFigures: catalog);
    // A use keeps its reference in the index only while it renders live, so
    // a structured search never finds one that shows only its stored line.
    Map<String, Object?> indexedParams(Figure part) =>
        hasUserFigureReferenceKeys(part) &&
            renderer.renderUserFigureCanonical(part) == null
        ? detachUserFigureUse(part).params
        : part.params;
    var idx = 0;
    var groupIdx = 0;
    for (var i = 0; i < danceFigures.length; i++) {
      final figure = danceFigures[i];
      final section = sectioned[i].label;
      // A heading, a comment or a diagram isn't danced (ADR-014 §7): its words
      // are findable as text, and it gets no row and no group, so a figure
      // search skips it and the steps either side of it are neighbours.
      if (!figure.isStep) {
        final words = figure.lineText.trim();
        if (words.isNotEmpty) canonicalTexts.add(words);
        continue;
      }
      // Flatten a structural container recursively to leaf rows so
      // `filterByMove` matches each constituent without trying to JSON-encode
      // in-memory nested Figure values. The top-level container remains in FTS
      // as one canonical structural render, while leaves supply searchable
      // moves and params. `idx` runs over the flattened leaf stream (the
      // `dance_figures` PK is `{danceId, idx}` so each row needs a distinct
      // idx), preserving child order.
      //
      // `groupIdx` is the correlation group used by the `Then` operator (#748):
      // every leaf flattened from this one top-level figure — including leaves
      // below a nested container — shares one group, and groups are
      // monotonic across top-level figures. Because simultaneous leaves share a
      // group, the next-group correlation never treats them as
      // one-after-the-other, while a genuine run of top-level figures
      // (distinct, consecutive groups) still matches.
      //
      // The one exception is a top-level `sequence`, whose children are danced
      // in order: each child takes the next group, so "balance and swing" kept
      // as one sequence matches `Then(balance, swing)` exactly as two adjacent
      // figures would. A sequence nested in a meanwhile or modifier keeps its
      // parent's single group, because its children are concurrent with the
      // other side and one integer cannot order them against both.
      //
      final subFigures = figure.subFigures;
      if (figure.isContainer && subFigures.isNotEmpty) {
        canonicalTexts.add(renderer.renderCanonical(figure));
      }
      // A top-level sequence's steps also take the section they start in, as
      // the same figures in separate rows would.
      final groups = <({List<Figure> leaves, String section})>[];
      if (figure.isSequence && subFigures.isNotEmpty) {
        var beat = sectioned[i].startBeat;
        final lengths = _sequenceStepBeats(figure, dance.form);
        for (var s = 0; s < subFigures.length; s++) {
          final child = subFigures[s];
          groups.add((
            leaves: _leafFigures(child),
            section: sectioned[i].place.labelAt(beat, lengths[s]),
          ));
          beat += lengths[s];
        }
      } else {
        groups.add((
          leaves: figure.isContainer && subFigures.isNotEmpty
              ? _leafFigures(figure)
              : <Figure>[figure],
          section: section,
        ));
      }
      for (final (:leaves, :section) in groups) {
        for (final part in leaves) {
          final canonicalText = renderer.renderCanonical(part);
          canonicalTexts.add(canonicalText);
          await _db
              .into(_db.danceFigures)
              .insert(
                DanceFiguresCompanion.insert(
                  danceId: dance.id,
                  idx: idx,
                  groupIdx: Value(groupIdx),
                  move: part.move,
                  beats: Value(part.beats),
                  progression: Value(part.progression),
                  paramsJson: Value(jsonEncode(indexedParams(part))),
                  canonicalText: Value(canonicalText),
                  section: Value(section),
                ),
              );
          idx++;
        }
        groupIdx++;
      }
    }

    final resolvedAuthors = await _resolveAuthorNames(dance, authorNames);
    final customValueText = (await _resolveCustomValueTexts(
      dance,
      indexedFieldIds,
    )).join(' ');
    final sourceTexts = await _resolveSourceTexts(dance, sources);
    final values = [
      dance.id,
      dance.title,
      resolvedAuthors.join(' '),
      dance.hook,
      dance.callingNotes,
      canonicalTexts.join(' '),
      customValueText,
      sourceTexts.join(' '),
    ];
    for (final table in const ['dance_fts', 'dance_substring_fts']) {
      await _db.customStatement(
        'INSERT INTO $table'
        '(dance_id, title, authors, hook, notes, figures_text, custom_values, '
        'sources) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        values,
      );
    }
  }

  /// The beats each step of [sequence] takes, for placing it in a phrase.
  ///
  /// A step that states its timing takes its own beats. In an English or
  /// square sequence that states one span for steps with no timing of their
  /// own ([formHasSequenceSpan]), those steps share what the
  /// timed ones leave of the span, evenly and in order, so a step late in a
  /// span that crosses a phrase is placed in the later phrase rather than
  /// where the sequence starts. Where the order of the steps is all the
  /// dance says, an even share is the guess that leaves no step out of its
  /// span. Contra's steps always state their timing, so they are unchanged.
  static List<int> _sequenceStepBeats(Figure sequence, DanceForm form) {
    final steps = sequence.subFigures;
    final untimed = steps.where((step) => !stepStatesTiming(step)).length;
    if (!formHasSequenceSpan(form) || untimed == 0) {
      return [for (final step in steps) step.beats];
    }
    final timed = steps
        .where(stepStatesTiming)
        .fold<int>(0, (sum, step) => sum + step.beats);
    final spare = sequence.beats - timed;
    final share = spare > 0 ? spare : 0;
    // The n-th untimed step ends at share * n ~/ untimed, so the shares add
    // up to the whole of it.
    var ended = 0;
    var seen = 0;
    final lengths = <int>[];
    for (final step in steps) {
      if (stepStatesTiming(step)) {
        lengths.add(step.beats);
      } else {
        seen++;
        final end = (share * seen) ~/ untimed;
        lengths.add(end - ended);
        ended = end;
      }
    }
    return lengths;
  }

  /// The live figures of your own (#1023) [figures] use, read for indexing;
  /// empty without a read when they use none.
  Future<UserFigureCatalog> _userFiguresUsedBy(Iterable<Figure> figures) {
    final ids = userFigureIdsUsedBy(figures);
    if (ids.isEmpty) return Future.value(UserFigureCatalog.empty);
    return _liveUserFigures(ids);
  }

  /// The live figures of your own, or those of [ids] only.
  Future<UserFigureCatalog> _liveUserFigures([Set<String>? ids]) async {
    final query = _db.select(_db.userGlossaryEntries)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            t.kind.equals(UserGlossaryEntryKind.customFigure.name),
      );
    if (ids != null) query.where((t) => t.id.isIn(ids));
    return UserFigureCatalog.fromEntries(
      (await query.get()).map(UserGlossaryRepository.modelFromRow),
    );
  }

  /// The ids of the dances whose figures use the figure of your own
  /// [userFigureId], attached, inside containers too: the live dances, or
  /// with [trashed] the soft-deleted ones.
  ///
  /// A `LIKE` on the stored figures narrows the candidates without decoding
  /// every dance; each candidate is then decoded and checked, so the pattern
  /// only has to over-match. Ids are UUIDs, but `_` and `%` are escaped all
  /// the same.
  Future<List<String>> _danceIdsUsingUserFigure(
    String userFigureId, {
    bool trashed = false,
  }) async {
    final escaped = userFigureId
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final rows = await _db
        .customSelect(
          'SELECT id, figures_json FROM dances '
          r"WHERE figures_json LIKE ? ESCAPE '\'"
          ' AND deleted_at IS ${trashed ? 'NOT ' : ''}NULL',
          variables: [Variable.withString('%"$userFigureRefKey":"$escaped"%')],
          readsFrom: {_db.dances},
        )
        .get();
    final ids = <String>[];
    for (final row in rows) {
      final List<Figure> figures;
      try {
        figures = decodeFigures(row.read<String>('figures_json'));
      } on Object {
        continue;
      }
      if (userFigureIdsUsedBy(figures).contains(userFigureId)) {
        ids.add(row.read<String>('id'));
      }
    }
    return ids;
  }

  /// How many live dances use the figure of your own [userFigureId] (#1023):
  /// the count deleting it asks about.
  Future<int> countDancesUsingUserFigure(String userFigureId) async =>
      (await _danceIdsUsingUserFigure(userFigureId)).length;

  /// How many dances in the Trash use the figure of your own [userFigureId]
  /// (#1023): the other part of the count deleting it says (plan C9). They
  /// are not frozen by the delete, and keep the line each last stored.
  Future<int> countTrashedDancesUsingUserFigure(String userFigureId) async =>
      (await _danceIdsUsingUserFigure(userFigureId, trashed: true)).length;

  /// Rebuilds the derived rows of every live dance that uses the figure of
  /// your own [userFigureId] (#1023), so search
  /// follows its definition. Editing a definition re-renders its uses without
  /// rewriting the dances (maintainer decision 2); this is what keeps their
  /// index in step after a local write. A sync apply batch does not come
  /// through here: it reindexes the dances its batch affected, the ones
  /// using an applied figure among them ([danceIdsDerivingFrom],
  /// [reindexDerived]; #1920). Returns the number of dances rebuilt.
  ///
  /// A dance in the Trash is skipped: search never shows it, and restoring
  /// it rebuilds its rows from the figures live then ([restore]).
  Future<int> reindexDancesUsingUserFigure(String userFigureId) async {
    final ids = await _danceIdsUsingUserFigure(userFigureId);
    if (ids.isEmpty) return 0;
    return _db.transaction(() async {
      await _reindexDerived(ids);
      return ids.length;
    });
  }

  /// The ids of every dance, in the Trash or not, whose derived rows read
  /// one of the given records (#1920): it credits one of [choreographerIds],
  /// cites one of [sourceIds], holds a value for one of [customFieldIds], or
  /// uses one of [userFigureIds] attached ([_insertDerivedRows] reads exactly
  /// these four besides the dance itself).
  ///
  /// Dances in the Trash are included because [rebuildAllDerived] indexes
  /// them too (#439), and a reindex that skipped them would leave their rows
  /// different from what a full rebuild writes. The joins are read whatever
  /// the parent's own state, so a tombstoned parent still finds the dances
  /// whose rows must stop carrying its text (#898).
  Future<Set<String>> danceIdsDerivingFrom({
    Iterable<String> choreographerIds = const [],
    Iterable<String> sourceIds = const [],
    Iterable<String> customFieldIds = const [],
    Iterable<String> userFigureIds = const [],
  }) async {
    final ids = <String>{};
    for (final chunk in _chunkIds(choreographerIds.toSet().toList())) {
      final rows = await (_db.select(
        _db.danceAuthors,
      )..where((t) => t.choreographerId.isIn(chunk))).get();
      ids.addAll(rows.map((row) => row.danceId));
    }
    for (final chunk in _chunkIds(sourceIds.toSet().toList())) {
      final rows = await (_db.select(
        _db.danceSources,
      )..where((t) => t.sourceId.isIn(chunk))).get();
      ids.addAll(rows.map((row) => row.danceId));
    }
    for (final chunk in _chunkIds(customFieldIds.toSet().toList())) {
      final rows = await (_db.select(
        _db.customFieldValues,
      )..where((t) => t.fieldId.isIn(chunk))).get();
      ids.addAll(rows.map((row) => row.danceId));
    }
    final figureIds = userFigureIds.toSet();
    if (figureIds.isNotEmpty) {
      // One pass for every figure, not two per figure as
      // [_danceIdsUsingUserFigure] would make it: a first sync can apply
      // hundreds of glossary entries. The pattern only has to over-match;
      // each candidate is decoded and checked.
      final rows = await _db
          .customSelect(
            'SELECT id, figures_json FROM dances WHERE figures_json LIKE ?',
            variables: [Variable.withString('%"$userFigureRefKey":%')],
            readsFrom: {_db.dances},
          )
          .get();
      for (final row in rows) {
        final List<Figure> figures;
        try {
          figures = decodeFigures(row.read<String>('figures_json'));
        } on Object {
          continue;
        }
        if (userFigureIdsUsedBy(figures).any(figureIds.contains)) {
          ids.add(row.read<String>('id'));
        }
      }
    }
    return ids;
  }

  /// Rebuilds the derived rows of exactly [danceIds] from their stored rows
  /// (#1920), the way [rebuildAllDerived] would write them: each dance is
  /// read back and hydrated as [listAll] hydrates it, so what the index
  /// carries follows what is stored now, not the body a writer was handed.
  /// An id with no `dances` row loses its derived rows and gains none.
  /// Returns the number of dances rebuilt.
  ///
  /// For the sync apply, which used to call [rebuildAllDerived] after every
  /// batch that applied anything; the caller works out which dances the
  /// batch could have changed ([danceIdsDerivingFrom]).
  Future<int> reindexDerived(Iterable<String> danceIds) async {
    final ids = danceIds.toSet().toList()..sort();
    if (ids.isEmpty) return 0;
    return _db.transaction(() => _reindexDerived(ids));
  }

  /// [reindexDerived] inside the caller's transaction. The FTS rows are
  /// deleted by `IN` over the ids ([_deleteFtsRowsFor]), never one scan of
  /// the `UNINDEXED` `dance_id` column per dance (#440), and the lookups are
  /// [rebuildAllDerived]'s own ([_derivedLookups]), read once, so a first
  /// sync that applies the whole library does not cost more than the full
  /// rebuild did. Measured on 5,000 dances (#1920, in-memory database):
  /// reindexing every one took 573-620 ms against 686-812 ms for
  /// [rebuildAllDerived], and reindexing 10 took 5-7 ms.
  Future<int> _reindexDerived(List<String> ids) async {
    var rebuilt = 0;
    final lookups = await _derivedLookups();
    await _deleteFtsRowsFor(ids);
    for (final chunk in _chunkIds(ids)) {
      await (_db.delete(
        _db.danceFigures,
      )..where((t) => t.danceId.isIn(chunk))).go();
      final rows = await (_db.select(
        _db.dances,
      )..where((t) => t.id.isIn(chunk))).get();
      for (final dance in await _hydrateRows(rows)) {
        await _insertDerivedRows(
          dance,
          authorNames: lookups.authorNames,
          sources: lookups.sources,
          indexedFieldIds: lookups.indexedFieldIds,
          userFigures: lookups.userFigures,
        );
        rebuilt++;
      }
    }
    return rebuilt;
  }

  /// Freezes every use of the figure of your own [userFigureId] in a live
  /// dance as plain text, without the reference (maintainer decision 2, for
  /// a deleted definition): the line it renders to now while the figure is
  /// still live, else the line it last stored. Call it before deleting the
  /// figure.
  ///
  /// A dance in the Trash is not written (implementer's choice: rewriting a
  /// deleted dance would publish a changed tombstone). Restored, it shows the
  /// line its use last stored, which may predate an edit to the figure. Each dance changed
  /// is written once, stamped [now]; an automatic write, so it never cancels
  /// a peer's pending deletion. Returns the number of dances changed.
  Future<int> freezeUserFigureUses(
    String userFigureId, {
    required DateTime now,
  }) async {
    assertUtc(now, 'now');
    final ids = await _danceIdsUsingUserFigure(userFigureId);
    if (ids.isEmpty) return 0;
    // Each use freezes to the line it renders to now, so read the figure
    // while it is still live: the caller freezes before deleting it.
    final renderer = FigureRenderer(
      _taxonomy,
      userFigures: await _liveUserFigures({userFigureId}),
    );
    return _updateMany(
      ids,
      (dance) {
        final figures = switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          UnreadableFigures() => null,
        };
        if (figures == null) return null;
        final frozen = freezeUserFigureUsesIn(figures, userFigureId, renderer);
        if (identical(frozen, figures)) return null;
        return dance.copyWith(figures: frozen, updatedAt: now);
      },
      rebuildDerived: true,
      localUserEdit: false,
    );
  }

  /// Switches every use of the figure of your own [userFigureId] in a live
  /// dance to the shipped figure [mapping] names (#1023, maintainer decision
  /// 5), as [switchUserFigureUsesIn] does: what follows the user choosing the
  /// app's figure over theirs when a later version ships one of the same
  /// name. Call it before deleting the figure, which the switch retires.
  ///
  /// Throws a [StateError], writing nothing, when the figure is not live here
  /// or [mapping] is not complete for it ([userFigureSwitchProblems]): the
  /// mapping editor offers no switch until it is.
  ///
  /// A dance in the Trash is not written, as [freezeUserFigureUses] leaves it.
  /// Each dance changed is written once, stamped [now]; an automatic write,
  /// so it never cancels a peer's pending deletion. Returns the number of
  /// dances changed.
  Future<int> switchUserFigureUses(
    String userFigureId,
    UserFigureSwitch mapping, {
    required DateTime now,
  }) async {
    assertUtc(now, 'now');
    final catalog = await _liveUserFigures({userFigureId});
    final definition = catalog[userFigureId]?.definition;
    if (definition == null) {
      throw StateError('no live figure of your own "$userFigureId"');
    }
    final problems = userFigureSwitchProblems(definition, mapping, _taxonomy);
    if (problems.isNotEmpty) {
      throw StateError('incomplete switch: ${problems.join('; ')}');
    }
    final ids = await _danceIdsUsingUserFigure(userFigureId);
    if (ids.isEmpty) return 0;
    final renderer = FigureRenderer(_taxonomy, userFigures: catalog);
    return _updateMany(
      ids,
      (dance) {
        final figures = switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          UnreadableFigures() => null,
        };
        if (figures == null) return null;
        final switched = switchUserFigureUsesIn(
          figures,
          userFigureId,
          definition,
          mapping,
          _taxonomy,
          renderer,
        );
        if (identical(switched, figures)) return null;
        return dance.copyWith(figures: switched, updatedAt: now);
      },
      rebuildDerived: true,
      localUserEdit: false,
    );
  }

  /// Points each attached use, in the dances [danceIds], of one of the user's
  /// figures in [idMap] at its new id (#1023, plan C12): what an import does
  /// when it adds a shared figure as a copy, so the dances it brought keep
  /// using that figure rather than whatever this device holds under the old
  /// id. Only the reference changes: the stored line, and so its check, stay
  /// as they were, which keeps each use attached.
  ///
  /// A dance in the Trash, unknown, or not using any of them is not written.
  /// Each dance changed is written once, stamped [now]; an automatic write,
  /// so it never cancels a peer's pending deletion. Returns the number of
  /// dances changed.
  Future<int> remapUserFigureUses(
    Iterable<String> danceIds,
    Map<String, String> idMap, {
    required DateTime now,
  }) async {
    assertUtc(now, 'now');
    if (idMap.isEmpty) return 0;
    return _updateMany(
      danceIds,
      (dance) {
        final figures = switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          UnreadableFigures() => null,
        };
        if (figures == null) return null;
        final mapped = remapUserFigureUsesIn(figures, idMap);
        if (identical(mapped, figures)) return null;
        return dance.copyWith(figures: mapped, updatedAt: now);
      },
      rebuildDerived: true,
      localUserEdit: false,
    );
  }

  List<Figure> _leafFigures(Figure figure) {
    if (!figure.isContainer || figure.subFigures.isEmpty) return [figure];
    return [for (final child in figure.subFigures) ..._leafFigures(child)];
  }

  /// Author display names for [dance]'s `authorIds`, in position order. Uses
  /// [prefetched] (choreographer id → name) when the caller supplied it,
  /// otherwise reads each choreographer row on demand.
  ///
  /// Tombstoned choreographers are skipped on both paths (#1358). The bulk
  /// rebuild's prefetch has always been live-only; the on-demand read was not,
  /// so a write naming an already-tombstoned author wrote that author's name
  /// into the index — text the dance's own detail view does not show, because
  /// hydration inner-joins the live choreographer.
  Future<List<String>> _resolveAuthorNames(
    Dance dance,
    Map<String, String>? prefetched,
  ) async {
    final names = <String>[];
    if (prefetched != null) {
      for (final authorId in dance.authorIds) {
        final name = prefetched[authorId];
        if (name != null) names.add(name);
      }
      return names;
    }
    for (final authorId in dance.authorIds) {
      final row =
          await (_db.select(_db.choreographers)
                ..where((t) => t.id.equals(authorId) & t.deletedAt.isNull()))
              .getSingleOrNull();
      if (row != null) names.add(row.name);
    }
    return names;
  }

  /// Searchable source text (title, then author when present) for [dance]'s
  /// citations, in citation order. Uses [prefetched] (published-source id →
  /// row) when supplied, otherwise batch-reads exactly the cited rows.
  ///
  /// Tombstoned sources are skipped on both paths, for the reason given on
  /// [_resolveAuthorNames] (#1358).
  Future<List<String>> _resolveSourceTexts(
    Dance dance,
    Map<String, PublishedSourceRow>? prefetched,
  ) async {
    if (dance.sourceCitations.isEmpty) return const [];
    final Map<String, PublishedSourceRow> byId;
    if (prefetched != null) {
      byId = prefetched;
    } else {
      final sourceIds = dance.sourceCitations.map((c) => c.sourceId).toList();
      final rows = await (_db.select(
        _db.publishedSources,
      )..where((t) => t.id.isIn(sourceIds) & t.deletedAt.isNull())).get();
      byId = {for (final r in rows) r.id: r};
    }
    final texts = <String>[];
    for (final citation in dance.sourceCitations) {
      final row = byId[citation.sourceId];
      if (row == null) continue;
      texts.add(row.title);
      if (row.author != null) texts.add(row.author!);
    }
    return texts;
  }

  /// Searchable custom-field text for [dance], in the model's value order,
  /// excluding any value whose definition is tombstoned (#1358) or does not
  /// index its values ([customFieldIndexesValueText]).
  ///
  /// [prefetchedIndexedIds] is the set of indexed definition ids when the
  /// caller has one (the bulk rebuild); otherwise exactly the cited
  /// definitions are batch-read live-only. Matching hydration's live-only
  /// filter (`_customFieldsForMany` inner-joins `custom_field_defs` on
  /// `deleted_at IS NULL`) keeps the index and the detail view agreeing about
  /// which values exist; the index then leaves out, deliberately, the ones the
  /// detail view still shows but [customFieldIndexesValueText] rejects.
  Future<List<String>> _resolveCustomValueTexts(
    Dance dance,
    Set<String>? prefetchedIndexedIds,
  ) async {
    if (dance.customFields.isEmpty) return const [];
    final Set<String> indexedIds;
    if (prefetchedIndexedIds != null) {
      indexedIds = prefetchedIndexedIds;
    } else {
      final fieldIds = dance.customFields.map((v) => v.fieldId).toList();
      final rows = await (_db.select(
        _db.customFieldDefs,
      )..where((t) => t.id.isIn(fieldIds) & t.deletedAt.isNull())).get();
      indexedIds = {
        for (final r in rows)
          if (customFieldIndexesValueText(r)) r.id,
      };
    }
    return [
      for (final value in dance.customFields)
        if (indexedIds.contains(value.fieldId))
          _customValueIndexText(value.value),
    ];
  }

  /// Rebuilds the derived rows of every dance, in the Trash or not, holding a
  /// value for one of the custom fields [fieldIds], and returns how many it
  /// rebuilt.
  ///
  /// For a write that changes whether a field's values are indexed
  /// ([customFieldIndexesValueText]): a local edit of the Searchable setting, and the
  /// one-shot repair of indexes written before that rule. An inbound sync
  /// write needs nothing of its own, since the apply reindexes the dances
  /// holding a value for every definition it wrote ([danceIdsDerivingFrom],
  /// #1920). Trashed dances are included for the reason
  /// [danceIdsDerivingFrom] gives.
  Future<int> reindexDancesHoldingCustomFields(Iterable<String> fieldIds) =>
      _db.transaction(() async {
        final ids = await danceIdsDerivingFrom(customFieldIds: fieldIds);
        if (ids.isEmpty) return 0;
        return _reindexDerived(ids.toList()..sort());
      });

  /// The lookups [_insertDerivedRows] resolves besides the dance itself, read
  /// once for a pass over many dances ([rebuildAllDerived], [reindexDerived]).
  ///
  /// Prefetching makes per-dance FTS assembly O(1) reads instead of an N+1 of
  /// single-row author/source selects. These tables are small relative to the
  /// dance collection.
  ///
  /// Tombstoned rows are excluded (schema v25, issue #898): a soft-deleted
  /// author, source or field definition must not contribute searchable text,
  /// exactly as it no longer contributes a displayed credit, citation or
  /// value. All three kinds are referentially guarded, so a tombstone here
  /// can only exist once nothing *live* cites it — the filter is what keeps
  /// that true if a guard is ever relaxed. #1328 relaxed exactly those
  /// guards (a parent may now be deleted while only a soft-deleted dance
  /// cites it), which is why the same filtering now also runs on the
  /// single-write path and on restore (#1358). The user's own figures
  /// (#1023) are live only too, as the per-write path reads them: a use of a
  /// deleted figure is indexed as its stored line.
  Future<
    ({
      Map<String, String> authorNames,
      Map<String, PublishedSourceRow> sources,
      Set<String> indexedFieldIds,
      UserFigureCatalog userFigures,
    })
  >
  _derivedLookups() async => (
    authorNames: {
      for (final row in await (_db.select(
        _db.choreographers,
      )..where((t) => t.deletedAt.isNull())).get())
        row.id: row.name,
    },
    sources: {
      for (final row in await (_db.select(
        _db.publishedSources,
      )..where((t) => t.deletedAt.isNull())).get())
        row.id: row,
    },
    indexedFieldIds: {
      for (final row in await (_db.select(
        _db.customFieldDefs,
      )..where((t) => t.deletedAt.isNull())).get())
        if (customFieldIndexesValueText(row)) row.id,
    },
    userFigures: await _liveUserFigures(),
  );

  /// Number of dances rebuilt per transaction in [rebuildAllDerived]. Bounds
  /// each transaction's work so a large-collection rebuild commits incrementally
  /// (progress is reported per chunk and a crash loses at most one chunk) rather
  /// than holding one multi-minute transaction open.
  static const int _rebuildChunkSize = 250;

  /// Recomputes `dance_figures`, `dance_fts`, and `dance_substring_fts` for
  /// **every** dance (including soft-deleted — they stay in the FTS tables and
  /// are filtered at query time,
  /// see [searchText] and #439) from `figures_json`. Intended as an integrity
  /// repair after a migration that changes derived-table shape, or if
  /// corruption is detected by `PRAGMA quick_check`.
  ///
  /// Runs in bounded chunks of [chunkSize] dances, each committed in its own
  /// transaction, and reports progress through [onProgress] so a post-migration
  /// rebuild on a large collection shows determinate progress instead of
  /// appearing hung (#440). [onProgress] fires once with `completed: 0` before
  /// work begins and again after each committed chunk.
  ///
  /// Wall-clock: both FTS tables and `dance_figures` are cleared once up front
  /// and every dance is then re-inserted, so the rebuild never runs the
  /// per-dance `DELETE ... WHERE dance_id = ?` scan N times — that scan is
  /// O(N²) because `dance_fts.dance_id` is `UNINDEXED` (#440). Shared author /
  /// source lookups are prefetched once to drop the last per-dance N+1 reads.
  ///
  /// Crash-safety: this is idempotent and safe to interrupt. The migration
  /// marker that schedules it (`derivedRebuildRequiredKey`) is only cleared
  /// after a *successful* full pass, and `CompendiumRepositories.ensureMigrated`
  /// gates all reads on that pass, so a crash mid-rebuild simply re-runs the
  /// whole clear+reinsert on the next open — a partially populated index is
  /// never observed by a search.
  Future<void> rebuildAllDerived({
    int chunkSize = _rebuildChunkSize,
    DerivedRebuildProgressCallback? onProgress,
  }) async {
    // Runtime guard (not just an assert, which is stripped in release builds):
    // a non-positive chunkSize would make the `start += chunkSize` loop never
    // advance and hang the rebuild, so fail fast in production too (#440).
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be > 0');
    }
    final dances = await listAll(includeDeleted: true);
    final total = dances.length;
    onProgress?.call(DerivedRebuildProgress(completed: 0, total: total));

    final lookups = await _derivedLookups();

    // One-shot bulk clear instead of N per-dance delete-by-scans. Both FTS5
    // tables are self-contained, so an unqualified DELETE resets each index
    // cheaply; `dance_figures` is an ordinary table.
    await _db.transaction(() async {
      for (final table in const ['dance_fts', 'dance_substring_fts']) {
        await _db.customStatement('DELETE FROM $table');
      }
      await _db.delete(_db.danceFigures).go();
    });

    var completed = 0;
    for (var start = 0; start < dances.length; start += chunkSize) {
      final end = start + chunkSize > dances.length
          ? dances.length
          : start + chunkSize;
      final chunk = dances.sublist(start, end);
      await _db.transaction(() async {
        for (final dance in chunk) {
          await _insertDerivedRows(
            dance,
            authorNames: lookups.authorNames,
            sources: lookups.sources,
            indexedFieldIds: lookups.indexedFieldIds,
            userFigures: lookups.userFigures,
          );
        }
      });
      completed = end;
      onProgress?.call(
        DerivedRebuildProgress(completed: completed, total: total),
      );
    }
  }

  /// [includeDeletedAuthors] keeps soft-deleted choreographers in the returned
  /// `authorIds`, which every other read hides (see [_authorsForMany]). Off by
  /// default; it exists for the one reader that shows a soft-deleted dance with
  /// its credit line (Perform, issue #1648) and resolves the names itself.
  Future<Dance?> getById(
    String id, {
    bool includeDeleted = false,
    bool includeDeletedAuthors = false,
  }) async {
    final row =
        await (_db.select(_db.dances)..where(
              (t) =>
                  t.id.equals(id) &
                  (includeDeleted
                      ? const Constant(true)
                      : t.deletedAt.isNull()),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return _toModel(row, includeDeletedAuthors: includeDeletedAuthors);
  }

  /// Returns the soft-delete state for [id] without hydrating child
  /// collections. Returns `null` when no row exists.
  Future<bool?> isDeletedById(String id) async {
    final row =
        await (_db.selectOnly(_db.dances)
              ..addColumns([_db.dances.deletedAt])
              ..where(_db.dances.id.equals(id)))
            .getSingleOrNull();
    if (row == null) return null;
    return row.read(_db.dances.deletedAt) != null;
  }

  Future<List<Dance>> listAll({bool includeDeleted = false}) async {
    final query = _db.select(_db.dances)
      ..orderBy([(t) => OrderingTerm(expression: t.title)]);
    if (!includeDeleted) {
      query.where((t) => t.deletedAt.isNull());
    }
    return _hydrateRows(await query.get());
  }

  /// The dances among [ids], hydrated exactly as [listAll] hydrates them, in a
  /// bounded number of batched queries rather than one [getById] per dance.
  /// Unordered; an id with no row is left out.
  Future<List<Dance>> getByIds(
    Iterable<String> ids, {
    bool includeDeleted = false,
  }) async {
    final dances = <Dance>[];
    for (final chunk in _chunkIds(ids.toSet().toList())) {
      final query = _db.select(_db.dances)..where((t) => t.id.isIn(chunk));
      if (!includeDeleted) {
        query.where((t) => t.deletedAt.isNull());
      }
      dances.addAll(await _hydrateRows(await query.get()));
    }
    return dances;
  }

  /// Assembles [Dance]s from fetched [rows]: batch-loads every child relation
  /// in a bounded number of `dance_id IN (…)` queries, then hydrates in memory
  /// — instead of the per-row [_toModel] fan-out (six child queries each) that
  /// made a full load O(1 + 6N) queries (~120k at 20k dances). Mirrors the
  /// batched `_slotsForMany` / `_provenanceForMany` approach ProgramRepository
  /// already uses. The `IN` lists are chunked (see [_chunkIds]) so the
  /// collection can grow past the SQLite bound-variable limit. Shared by
  /// [listAll] and [_updateMany] so the two cannot assemble a dance differently.
  Future<List<Dance>> _hydrateRows(List<DanceRow> rows) async {
    final ids = [for (final row in rows) row.id];
    final authors = await _authorsForMany(ids);
    final interpreters = await _interpretersForMany(ids);
    final tags = await _tagsForMany(ids);
    final links = await _linksForMany(ids);
    final sources = await _sourcesForMany(ids);
    final customFields = await _customFieldsForMany(ids);
    final provenance = await _provenanceForMany(ids);
    return [
      for (final row in rows)
        _buildDance(
          row,
          authorIds: authors[row.id] ?? const [],
          interpreterIds: interpreters[row.id] ?? const [],
          tagIds: tags[row.id] ?? const [],
          links: links[row.id] ?? const [],
          sourceCitations: sources[row.id] ?? const [],
          customFields: customFields[row.id] ?? const [],
          provenance: provenance[row.id],
        ),
    ];
  }

  /// Whether the collection contains at least one dance, reading at most a
  /// single row (`LIMIT 1`) rather than materializing every id/title. A
  /// lightweight emptiness probe for callers — e.g. the first-run seed — that
  /// only need to know if any dance exists. Soft-deleted dances are excluded
  /// unless [includeDeleted] is set.
  Future<bool> hasAny({bool includeDeleted = false}) async {
    final query = _db.selectOnly(_db.dances)
      ..addColumns([_db.dances.id])
      ..limit(1);
    if (!includeDeleted) {
      query.where(_db.dances.deletedAt.isNull());
    }
    final rows = await query.get();
    return rows.isNotEmpty;
  }

  /// Lightweight `(id, title)` listing that reads only the two columns it
  /// needs — avoiding the per-row [_toModel] hydration (figure decoding, child
  /// queries) that [listAll] performs. Ordered by title; soft-deleted dances
  /// are excluded unless [includeDeleted] is set. Used by callers that only
  /// need to resolve or scan dance titles (e.g. auto cross-reference links).
  Future<List<({String id, String title})>> listIdsAndTitles({
    bool includeDeleted = false,
  }) async {
    final query = _db.selectOnly(_db.dances)
      ..addColumns([_db.dances.id, _db.dances.title])
      ..orderBy([
        OrderingTerm(expression: _db.dances.title),
        OrderingTerm(expression: _db.dances.id),
      ]);
    if (!includeDeleted) {
      query.where(_db.dances.deletedAt.isNull());
    }
    final rows = await query.get();
    return [
      for (final row in rows)
        (id: row.read(_db.dances.id)!, title: row.read(_db.dances.title)!),
    ];
  }

  /// Lightweight `(id, title, form)` listing that reads only the three columns
  /// it needs — avoiding the per-row [_toModel] hydration (figure decoding,
  /// child queries) that [listAll] performs. Ordered by title then id;
  /// soft-deleted dances are excluded unless [includeDeleted] is set. Used by
  /// callers that render a dance's title alongside its [DanceForm] but need
  /// nothing else — e.g. the command palette, whose per-row icon + label are
  /// derived from the form.
  Future<List<({String id, String title, DanceForm form})>>
  listIdsTitlesAndForms({bool includeDeleted = false}) async {
    final query = _db.selectOnly(_db.dances)
      ..addColumns([_db.dances.id, _db.dances.title, _db.dances.form])
      ..orderBy([
        OrderingTerm(expression: _db.dances.title),
        OrderingTerm(expression: _db.dances.id),
      ]);
    if (!includeDeleted) {
      query.where(_db.dances.deletedAt.isNull());
    }
    final rows = await query.get();
    return [
      for (final row in rows)
        (
          id: row.read(_db.dances.id)!,
          title: row.read(_db.dances.title)!,
          form: row.readWithConverter(_db.dances.form)!,
        ),
    ];
  }

  /// Tombstones the dance, stamping `existence_at` causally (schema v25, issue
  /// #898). One shared [at] goes into both `deletedAt` and `updatedAt` and
  /// `body` is untouched — unchanged and correct, because nothing causal flows
  /// into either of those two: `updated_at` answers "which content is newer"
  /// and `deleted_at` drives retention, while only `existence_at` orders the
  /// transition itself.
  Future<void> softDelete(String id, {required DateTime at}) =>
      _stampExistence(id, at: at, deleted: true);

  /// Soft-deletes every live dance in [ids] at [at], in one transaction, for
  /// the Collection multi-select Delete (N4-S3). Each dance goes through
  /// [softDelete], so a bulk delete is exactly N single deletes; the
  /// transaction only makes them all-or-nothing, so a failure part-way leaves
  /// every dance live.
  ///
  /// Skips ids that are unknown or already in Recently deleted, and returns
  /// the ids it deleted, in [ids]' order. That list is what Undo passes to
  /// [restoreMany]: a dance that was already in the trash must not come back
  /// with the ones this call put there.
  Future<List<String>> softDeleteMany(
    Iterable<String> ids, {
    required DateTime at,
  }) {
    assertUtc(at, 'at');
    final list = ids.toSet().toList();
    if (list.isEmpty) return Future.value(const []);
    return _db.transaction(() async {
      final live = <String>{};
      for (final chunk in _chunkIds(list)) {
        final query = _db.selectOnly(_db.dances)
          ..addColumns([_db.dances.id])
          ..where(_db.dances.id.isIn(chunk) & _db.dances.deletedAt.isNull());
        live.addAll(await query.map((r) => r.read(_db.dances.id)!).get());
      }
      final deleted = [
        for (final id in list)
          if (live.contains(id)) id,
      ];
      for (final id in deleted) {
        await softDelete(id, at: at);
      }
      return deleted;
    });
  }

  /// Revives the dance, stamping `existence_at` causally (schema v25, issue
  /// #898). A revival is an existence transition, so it must advance
  /// `existence_at`: leaving it at the tombstone's value would tie, and a tie
  /// resolves in favour of the tombstone, so a peer would delete the restored
  /// dance straight back.
  ///
  /// Also refreshes this dance's derived rows (#1358). The FTS row was written
  /// when the dance was last saved, from the parents that were live *then*;
  /// since #1328 a choreographer, published source or custom-field definition
  /// may be deleted while the only dance citing it is itself soft-deleted, and
  /// nothing rewrites the index in between. Restore is the single point where
  /// such a stale row becomes visible again — deleted dances are filtered out
  /// of every search — so it is where the index is brought back into agreement
  /// with what the dance actually shows. Refreshing every citing dance at the
  /// moment the parent is tombstoned was rejected: it would have to touch
  /// soft-deleted dances too, for a staleness no search can observe yet.
  ///
  /// The rebuild is unconditional. Skipping it when no cited parent is
  /// tombstoned would save two FTS delete-by-scans on a single-dance user
  /// action, at the cost of a second code path that can drift from this one.
  ///
  /// The rebuild hydrates the dance, so this decodes `figures_json`. That used to make
  /// restore throw for a row whose stored text cannot be decoded, and this
  /// comment used to say so and call failing loudly deliberate "in the
  /// meantime", pending #1347. #1347 has landed: the load path is total for
  /// both JSON columns, such a row hydrates as [UnreadableFigures] /
  /// [UnreadableTunes], and restore completes and leaves the stored text
  /// exactly as it was. Asserted, not assumed — `unreadable_figures_test.dart`,
  /// "soft delete and restore work on an undecodable row".
  ///
  /// With [reviveReferences] (the default; every restore the user asks for),
  /// it also revives, in this transaction, the tombstoned difficulty level and
  /// custom-field definitions the dance still names. The trash does not
  /// protect what its records use (the maintainer's trash-policy decision,
  /// 2026-10-29, option b), so either may have been deleted while the dance
  /// was in Recently deleted; without the revival the restored dance would hide
  /// its field values, and its next save would fail on the tombstoned level.
  /// Each revival is that record's own `restore`, so it stamps `existence_at`
  /// and syncs, unless a peer's held tombstone still covers the record (see
  /// [_reviveReferences]). A reference that is gone outright needs nothing: both are
  /// foreign keys, so an erased level cannot be named and an erased field takes
  /// its values with it. A permanently deleted dance ([isPermanentlyDeleted])
  /// is not in Recently deleted, so this path neither restores it nor revives
  /// anything for it.
  ///
  /// Pass `reviveReferences: false` only from a caller that overwrites the
  /// dance straight after reviving it (the archive merge), so its stale
  /// references must not come back with it.
  ///
  /// The dance comes back with the figures it had: a borrowed figure a twin
  /// maps fully (ADR-010 §4.6) is upgraded at the dance's next save, or after
  /// the next sync pass that applies a dance, not here. *Agent's call:* a restore from Recently deleted is an Undo,
  /// and upgrading in it would add a content edit with a stamp of its own to
  /// a revival; the rejected alternative ran
  /// [upgradeBorrowedTwinsInStore] over the restored ids.
  Future<void> restore(
    String id, {
    required DateTime at,
    bool clearPending = true,
    bool reviveReferences = true,
  }) => _restoreAll(
    [id],
    at: at,
    clearPending: clearPending,
    reviveReferences: reviveReferences,
  );

  /// Restores every dance in [ids] that is in Recently deleted, at [at], in
  /// one transaction: the Undo of [softDeleteMany]. It runs [restore]'s own
  /// body with its defaults ([_restoreAll]), never a second path, so a bulk Undo
  /// revives the level and custom fields each dance names and clears its
  /// pending sync deletion exactly as a single restore does. A failure
  /// part-way leaves every dance in the trash.
  ///
  /// Skips ids that are unknown, live or permanently deleted, so a dance
  /// restored from Recently deleted in the meantime is not stamped with a second revival. Returns how
  /// many dances it restored.
  Future<int> restoreMany(Iterable<String> ids, {required DateTime at}) {
    assertUtc(at, 'at');
    final list = ids.toSet().toList();
    if (list.isEmpty) return Future.value(0);
    return _db.transaction(() async {
      final trashed = <String>{};
      for (final chunk in _chunkIds(list)) {
        final query = _db.selectOnly(_db.dances)
          ..addColumns([_db.dances.id, _db.dances.deletedAt])
          ..where(_db.dances.id.isIn(chunk) & _db.dances.deletedAt.isNotNull());
        for (final row in await query.get()) {
          // A permanently deleted dance is not in Recently deleted; [restore]
          // would skip it, so it is not counted either.
          if (isPermanentlyDeleted(row.read(_db.dances.deletedAt))) continue;
          trashed.add(row.read(_db.dances.id)!);
        }
      }
      final restoring = [
        for (final id in list)
          if (trashed.contains(id)) id,
      ];
      await _restoreAll(restoring, at: at);
      return restoring.length;
    });
  }

  /// The body of [restore], for one dance or many, so [restoreMany] is
  /// [restore] and never a second path beside it. Each step runs for every
  /// dance before the next: the revivals, then the existence stamps, then the
  /// rebuild of the derived rows, then the pending sync deletions. The order
  /// matters only in that a revival precedes the rebuild, so the index sees
  /// the revived parents. Many dances are rebuilt together ([_reindexDerived]):
  /// rebuilding each one scans both FTS tables, which made a 5,000-dance Undo
  /// take about 25 s (N4-S3, in-memory database).
  Future<void> _restoreAll(
    List<String> ids, {
    required DateTime at,
    bool clearPending = true,
    bool reviveReferences = true,
  }) => _db.transaction(() async {
    var restoring = ids;
    if (reviveReferences) {
      restoring = [];
      for (final chunk in _chunkIds(ids)) {
        final rows = {
          for (final row in await (_db.select(
            _db.dances,
          )..where((t) => t.id.isIn(chunk))).get())
            row.id: row,
        };
        for (final id in chunk) {
          final row = rows[id];
          if (row == null || isPermanentlyDeleted(row.deletedAt)) continue;
          await _reviveReferences(row, at: at);
          restoring.add(id);
        }
      }
    }
    if (restoring.isEmpty) return;
    for (final id in restoring) {
      await _stampExistence(id, at: at, deleted: false);
    }
    // One dance keeps the per-dance rebuild: [_reindexDerived] reads its
    // lookups from whole tables, which costs more than two FTS scans when one
    // dance is restored at a time (the archive merge restores per dance).
    if (restoring.length == 1) {
      final restored = await getById(restoring.single, includeDeleted: true);
      if (restored != null) await _rebuildDerived(restored);
    } else {
      await _reindexDerived(restoring);
    }
    if (clearPending) {
      for (final id in restoring) {
        await clearPendingSyncDeletionForRestore(
          _db,
          kind: SyncRecordKind.dance,
          recordId: id,
          table: _db.dances,
          keyColumn: 'id',
          at: at,
        );
      }
    }
  });

  /// Revives the tombstoned level and custom-field definitions [row] names;
  /// see [restore]. A revival derived from another record's restore must not
  /// cancel a pending peer tombstone (sync-spec §6.8), hence
  /// `clearPending: false`. A tombstoned record can still carry one: holds are
  /// revalidated lazily, so a peer's held tombstone survives a local delete
  /// made after its last live citer was trashed. Such a record is revived here
  /// but stays advertised as a tombstone, and peers keep it deleted, until the
  /// hold resolves under §6.8.
  Future<void> _reviveReferences(DanceRow row, {required DateTime at}) async {
    final levelId = row.levelId;
    if (levelId != null &&
        await (_db.selectOnly(_db.difficultyLevels)
                  ..addColumns([_db.difficultyLevels.id])
                  ..where(
                    _db.difficultyLevels.id.equals(levelId) &
                        _db.difficultyLevels.deletedAt.isNotNull(),
                  ))
                .getSingleOrNull() !=
            null) {
      await DifficultyLevelRepository(
        _db,
      ).restore(levelId, at: at, clearPending: false);
    }
    final values = _db.customFieldValues;
    final tombstonedFieldIds =
        await (_db.selectOnly(values, distinct: true)
              ..addColumns([values.fieldId])
              ..join([
                // sync-invariant-exception: soft-delete-join reads only tombstoned definitions, the ones a restore revives.
                innerJoin(
                  _db.customFieldDefs,
                  _db.customFieldDefs.id.equalsExp(values.fieldId) &
                      _db.customFieldDefs.deletedAt.isNotNull(),
                  useColumns: false,
                ),
              ])
              ..where(values.danceId.equals(row.id)))
            .map((r) => r.read(values.fieldId)!)
            .get();
    final fields = CustomFieldDefRepository(_db);
    for (final fieldId in tombstonedFieldIds) {
      await fields.restore(fieldId, at: at, clearPending: false);
    }
  }

  /// Shared live<->deleted transition: one statement that writes
  /// `max(at, current + 1 tick)` while reading the pre-update
  /// `existence_at`, so the stamp cannot be computed from a value another
  /// writer has already moved. Matching no rows is a no-op, exactly as the
  /// previous unconditional UPDATE was.
  Future<void> _stampExistence(
    String id, {
    required DateTime at,
    required bool deleted,
  }) => stampExistenceTransition(
    _db,
    table: _db.dances,
    keyColumn: 'id',
    key: id,
    at: at,
    deleted: deleted,
  );

  /// Hard-deletes unpublished soft-deleted dances whose `deletedAt` is older
  /// than [retention] (default 30 days). A published dance cannot be erased,
  /// so an expired one is blanked instead, as "Permanently delete" blanks it
  /// ([_markExpiredPublished]); its deletion record stays so peers still learn
  /// of the deletion. Returns how many dances it erased. Physical
  /// purges cascade to child rows (authors, tags, links, custom values,
  /// provenance, derived figures) via FK; any `program_slots.dance_id`
  /// pointing at a purged dance is set to `NULL` (the slot's `text`, if any,
  /// survives as a tombstone caption). Reusable `choreographers` /
  /// `published_sources` / `tags` rows left unreferenced after the cascade
  /// are garbage-collected in the same transaction (#462, #1199) — but only
  /// *bare* ones: a row holding a detail survives, unused (see
  /// [_garbageCollectOrphanedRefs]).
  ///
  /// When [onlyIds] is non-null the purge is restricted to those ids: a row
  /// outside the set is left alone even if it is past the cutoff. The manual
  /// "Permanently delete" action uses this so erasing one item cannot sweep
  /// other expired items past the user's retention setting (LIFE-1). The
  /// cutoff and the published-record exclusion still apply, so a caller wanting
  /// one specific row gone first backdates its `deletedAt` (see
  /// [softDelete]).
  Future<int> purgeDeleted({
    required DateTime now,
    Duration retention = const Duration(days: 30),
    Iterable<String>? onlyIds,
  }) async {
    assertUtc(now, 'now');
    final cutoff = now.subtract(retention);
    final restrictTo = onlyIds?.toSet();
    return _db.transaction(() async {
      // Select eligibility INSIDE the transaction so selection, cleanup, and
      // deletion all operate on one consistent snapshot. Selecting outside the
      // txn opened a TOCTOU race: a dance restored between the SELECT and the
      // DELETE would keep its row (it no longer matches the cutoff predicate)
      // while its dance-only slots were already tombstoned and its incoming
      // relatedDance links deleted — corrupting a dance that ends up surviving.
      final toPurge = <DanceRow>[];
      if (restrictTo == null) {
        toPurge.addAll(
          await (_db.select(
            _db.dances,
          )..where((t) => t.deletedAt.isSmallerOrEqualValue(cutoff))).get(),
        );
      } else {
        for (final chunk in _chunkIds(restrictTo.toList())) {
          toPurge.addAll(
            await (_db.select(_db.dances)..where(
                  (t) =>
                      t.deletedAt.isSmallerOrEqualValue(cutoff) &
                      t.id.isIn(chunk),
                ))
                .get(),
          );
        }
      }
      if (toPurge.isEmpty) return 0;
      final publishedIds = await publishedSyncRecordIds(
        _db,
        kind: SyncRecordKind.dance,
        recordIds: toPurge.map((row) => row.id),
      );
      await _markExpiredPublished([
        for (final row in toPurge)
          if (publishedIds.contains(row.id) &&
              !isPermanentlyDeleted(row.deletedAt))
            row.id,
      ], now: now);
      final erasable = [
        for (final row in toPurge)
          if (!publishedIds.contains(row.id)) row,
      ];
      if (erasable.isEmpty) return 0;
      final ids = [for (final r in erasable) r.id];
      // Snapshot the orphan-ref candidates from the SAME in-txn snapshot,
      // before _cleanupDanglingReferences / the DELETE cascade the purged
      // dances' dance_authors / dance_sources join rows away (#462).
      final orphanCandidates = await _referencedRefIds(ids);
      await _cleanupDanglingReferences([
        for (final r in erasable) (id: r.id, title: r.title),
      ]);
      for (final id in ids) {
        await _deleteFtsRows(id);
      }
      // Delete exactly the rows we selected and cleaned up — by id, not by a
      // re-evaluated cutoff predicate — so cleanup and deletion can never
      // diverge onto different sets of dances.
      var deleted = 0;
      for (final chunk in _chunkIds(ids)) {
        deleted += await (_db.delete(
          _db.dances,
        )..where((t) => t.id.isIn(chunk))).go();
      }
      await _garbageCollectOrphanedRefs(orphanCandidates);
      return deleted;
    });
  }

  /// Neutralises the two `onDelete: SET NULL` FKs that point at [toPurge]
  /// **before** the owning dances are hard-deleted, so the SET NULL can never
  /// leave a row the domain layer rejects. Called inside the delete
  /// transaction of both [purgeDeleted] and [hardDelete].
  ///
  /// - **#429** — `program_slots.danceId`: a *dance-only* slot (its `text` is
  ///   NULL) would become `(danceId, text) = (null, null)`, which the
  ///   [ProgramSlot] constructor rejects, corrupting every Programs load. We
  ///   tombstone it in place with the purged dance's title so the caption
  ///   survives and the slot stays valid. Text-bearing slots already survive
  ///   SET NULL unharmed, so they are left untouched.
  /// - **#466** — `dance_links.targetDanceId`: a `relatedDance` link whose
  ///   *target* is purged would become `(relatedDance, targetDanceId = null)`,
  ///   which the [DanceLink] constructor rejects, corrupting the *owner*
  ///   dance's load. The link no longer refers to anything, so we delete it.
  ///   (Owner-side links are cascade-deleted with their dance separately.)
  ///
  /// ## Both writes announce themselves to drift, and must keep doing so
  ///
  /// These are raw SQL, which drift cannot attribute to a table on its own, so
  /// each passes `updates:` explicitly. Without that a `.watch()` stream over
  /// `program_slots` or `dance_links` never re-runs for a purge — the silent
  /// staleness issue #768 exists to remove, arriving from the write side.
  ///
  /// Each statement's table name is interpolated from the **same** table object
  /// it names in `updates:`, so the SQL target and the notified table cannot
  /// disagree — the convention `stampExistenceTransition` established in
  /// `existence.dart`. A literal string in either position would let one be
  /// renamed without the other, and the resulting mismatch is silent: the write
  /// still succeeds, and the wrong table (or no table) is notified. The
  /// sub-selects are left literal because they are *read*, not written, so they
  /// have no notification target to diverge from.
  ///
  /// **Today these two writes would survive the omission by accident, and that
  /// is the reason to state this rather than rely on it.** drift generates
  /// `WritePropagation` rules from the schema's foreign keys
  /// (`database.g.dart`, `streamUpdateRules`), and two of them are:
  ///
  /// ```
  /// on: dances   (delete) -> result: program_slots (update)
  /// on: dances   (delete) -> result: dance_links   (delete)
  /// ```
  ///
  /// Both callers run these raw writes in the same transaction as a
  /// drift-native `delete(_db.dances)`, and drift dispatches a transaction's
  /// updates as one set on commit — so the native delete notifies both tables
  /// on this method's behalf. That protection is **incidental co-location**,
  /// not a property of this code: it disappears if the native delete is
  /// reordered out of the transaction, or if a purge path is added that only
  /// does raw writes. Nothing would fail; a subscribed view would simply stop
  /// updating.
  ///
  /// The propagation rules are also **kind-limited** — only `delete` on
  /// `dances` propagates, so a `dances` *update* notifies neither table.
  ///
  /// Established by experiment rather than from the API docs (drift 2.34.2),
  /// because the difference is invisible in behaviour until something watches
  /// the table:
  ///
  /// | probe | result |
  /// |---|---|
  /// | bare `customStatement` on `program_slots` | no notification |
  /// | same, alone inside a `transaction` | no notification |
  /// | native `delete(dances)` on an *unrelated* row | notifies `program_slots` |
  /// | native `delete(dances)` on the referenced row | notifies, correct value |
  ///
  /// See [_garbageCollectOrphanedRefs], where the same raw-write hazard exists
  /// with **no** incidental cover at all.
  Future<void> _cleanupDanglingReferences(
    List<({String id, String title})> toPurge,
  ) async {
    if (toPurge.isEmpty) return;
    for (final d in toPurge) {
      // normalization-structure-exempt: maintenance copies a canonicalized
      // dance title into a tombstone slot, rather than accepting new input.
      await _db.customUpdate(
        // sync-invariant-exclusion: maintenance-cleanup is idempotent; not a sync record edit.
        'UPDATE ${_db.programSlots.actualTableName} '
        'SET text = ?, is_purged_dance = 1 '
        'WHERE dance_id = ? AND text IS NULL',
        variables: [
          Variable<String>(normalizeShareableText(d.title)),
          Variable<String>(d.id),
        ],
        updates: {_db.programSlots},
        updateKind: UpdateKind.update,
      );
    }
    final ids = [for (final d in toPurge) d.id];
    for (final chunk in _chunkIds(ids)) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db.customUpdate(
        'DELETE FROM ${_db.danceLinks.actualTableName} '
        'WHERE kind = ? AND target_dance_id IN ($placeholders)',
        variables: [
          Variable<String>(LinkKind.relatedDance.name),
          for (final id in chunk) Variable<String>(id),
        ],
        updates: {_db.danceLinks},
        updateKind: UpdateKind.delete,
      );
    }
  }

  /// Snapshots the reusable reference rows — `choreographers` (via
  /// `dance_authors` and `dance_interpreters`), `published_sources` (via `dance_sources`), and tags (via
  /// `dance_tags`) — cited by [danceIds] **before** those dances are
  /// hard-deleted, so
  /// [_garbageCollectOrphanedRefs] knows exactly which rows might have just
  /// lost their last citation. Scoping to this snapshot keeps the sweep precise:
  /// pre-existing unreferenced rows (e.g. reusable "Traditional"/"Unknown"
  /// choreographers) that this purge did not touch are never candidates for
  /// removal. Called inside the delete transaction of [purgeDeleted] /
  /// [hardDelete] before the `DELETE FROM dances` cascades the join rows away.
  Future<
    ({Set<String> choreographerIds, Set<String> sourceIds, Set<String> tagIds})
  >
  _referencedRefIds(List<String> danceIds) async {
    final choreographerIds = <String>{};
    final sourceIds = <String>{};
    final tagIds = <String>{};
    if (danceIds.isEmpty) {
      return (
        choreographerIds: choreographerIds,
        sourceIds: sourceIds,
        tagIds: tagIds,
      );
    }
    for (final chunk in _chunkIds(danceIds)) {
      final authors = await (_db.select(
        _db.danceAuthors,
      )..where((t) => t.danceId.isIn(chunk))).get();
      for (final r in authors) {
        choreographerIds.add(r.choreographerId);
      }
      final interpreters = await (_db.select(
        _db.danceInterpreters,
      )..where((t) => t.danceId.isIn(chunk))).get();
      for (final r in interpreters) {
        choreographerIds.add(r.choreographerId);
      }
      final sources = await (_db.select(
        _db.danceSources,
      )..where((t) => t.danceId.isIn(chunk))).get();
      for (final r in sources) {
        sourceIds.add(r.sourceId);
      }
      final tags = await (_db.select(
        _db.danceTags,
      )..where((t) => t.danceId.isIn(chunk))).get();
      for (final r in tags) {
        tagIds.add(r.tagId);
      }
    }
    return (
      choreographerIds: choreographerIds,
      sourceIds: sourceIds,
      tagIds: tagIds,
    );
  }

  /// Garbage-collects the reusable reference rows in [candidates] (gathered by
  /// [_referencedRefIds]) that, **after** the owning dances were hard-deleted
  /// and their `dance_authors` / `dance_sources` / `dance_tags` join rows
  /// cascaded away, are
  /// now referenced by ZERO remaining dances (#462). Runs inside the same
  /// delete transaction as [purgeDeleted] / [hardDelete], after the
  /// `DELETE FROM dances`.
  ///
  /// A row is kept if any surviving dance still cites it — including a
  /// soft-deleted-but-retained dance, whose join rows persist until its own
  /// purge — because the `NOT IN (SELECT …)` guard tests the live join tables.
  /// This mirrors (and never weakens) the delete-guards in
  /// `ChoreographerRepository` / `PublishedSourceRepository`, which refuse to
  /// remove a still-referenced row; here the last reference is already gone, so
  /// the removal is safe hygiene rather than silent data loss.
  ///
  /// **Only bare rows are erased (N2-6 (b)).** A row that holds a detail the
  /// user (or an import they chose) entered survives as a **Not used** row: a
  /// tag with a colour; a choreographer with a website, notes, email, location
  /// or deceased mark; a source with an author, year, URL or notes. A blank or
  /// whitespace-only (space, tab, CR, LF) text value is not a detail. See
  /// [_bareTagSql], [_bareChoreographerSql] and [_bareSourceSql]. The test
  /// reads columns that already exist, so it adds no persisted field.
  ///
  /// **Stays a HARD delete after the schema-v25 soft-delete conversion (#898),
  /// unlike the guarded deletes it mirrors.** Those now tombstone, so this is a
  /// deliberate divergence rather than an oversight. Two reasons: this only
  /// runs inside `purgeDeleted` / `hardDelete`, which are already erasing the
  /// owning dances outright with no tombstone of their own, so a tombstone here
  /// would outlive the records that explain it; and nobody *deleted* these rows
  /// — they were collected as a side effect of a retention purge, so
  /// advertising a deletion the user never performed would be wrong. Giving
  /// tags their own sync retention/purge policy belongs with the sync
  /// implementation, which owns retention; this migration ships none.
  /// ## These raw deletes announce themselves to drift, and here nothing else
  /// would
  ///
  /// Raw SQL is opaque to drift, so each delete names its target table via
  /// `updates:`. [_cleanupDanglingReferences] explains the mechanism and why
  /// omitting it is silent; this site is the **worse** half of that pair and is
  /// worth separating rather than covering with one shared sentence.
  ///
  /// There, an omission would be masked by a `WritePropagation` rule that fires
  /// on the native `delete(_db.dances)` sharing the transaction. **No such rule
  /// exists for these three tables.** Every generated rule targeting
  /// `choreographers`, `published_sources`, or `tags` runs in the opposite
  /// direction — `choreographers (delete) -> dance_authors`,
  /// `published_sources (delete) -> dance_sources`, and
  /// `tags (delete) -> dance_tags` — i.e. they are *sources* of propagation,
  /// never results of it. Nothing in the schema notifies them.
  ///
  /// So a `.watch()` over any of these three tables would simply never see a
  /// row this method removes. Demonstrated before the fix, by attaching a watcher to
  /// `choreographers` and purging a dance whose sole author was thereby
  /// orphaned:
  ///
  /// ```text
  /// initial count seen by watcher: [1]
  /// after purge -> watcher saw: [1]   | truth in db: 0
  /// ```
  ///
  /// Nothing watched these tables when the omission was found, so it was
  /// unobservable rather than harmless — and all three are watched now, so the
  /// `updates:` sets below are load-bearing today rather than prospectively.
  /// See `dance_hard_delete_test.dart`, which holds that scenario as a guard.
  Future<void> _garbageCollectOrphanedRefs(
    ({Set<String> choreographerIds, Set<String> sourceIds, Set<String> tagIds})
    candidates,
  ) async {
    final publishedChoreographers = await publishedSyncRecordIds(
      _db,
      kind: SyncRecordKind.choreographer,
      recordIds: candidates.choreographerIds,
    );
    final erasableChoreographers = candidates.choreographerIds
        .difference(publishedChoreographers)
        .toList();
    for (final chunk in _chunkIds(erasableChoreographers)) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db.customUpdate(
        'DELETE FROM ${_db.choreographers.actualTableName} '
        'WHERE id IN ($placeholders) '
        'AND id NOT IN (SELECT choreographer_id FROM dance_authors) '
        'AND id NOT IN (SELECT choreographer_id FROM dance_interpreters) '
        'AND $_bareChoreographerSql',
        variables: [for (final id in chunk) Variable<String>(id)],
        updates: {_db.choreographers},
        updateKind: UpdateKind.delete,
      );
    }
    final publishedSources = await publishedSyncRecordIds(
      _db,
      kind: SyncRecordKind.publishedSource,
      recordIds: candidates.sourceIds,
    );
    final erasableSources = candidates.sourceIds
        .difference(publishedSources)
        .toList();
    for (final chunk in _chunkIds(erasableSources)) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db.customUpdate(
        'DELETE FROM ${_db.publishedSources.actualTableName} '
        'WHERE id IN ($placeholders) '
        'AND id NOT IN (SELECT source_id FROM dance_sources) '
        'AND $_bareSourceSql',
        variables: [for (final id in chunk) Variable<String>(id)],
        updates: {_db.publishedSources},
        updateKind: UpdateKind.delete,
      );
    }
    final publishedTags = await publishedSyncRecordIds(
      _db,
      kind: SyncRecordKind.tag,
      recordIds: candidates.tagIds,
    );
    await _garbageCollectOrphanedTags(
      candidates.tagIds.difference(publishedTags),
    );
  }

  /// SQL predicates, ANDed into the GC's `DELETE`s, that are true only for a
  /// row with none of the details [_garbageCollectOrphanedRefs] spares. A text
  /// column counts as empty when it is NULL or holds only space, tab, CR or LF
  /// (SQLite's one-argument `TRIM` strips spaces only).
  static const _blankChars = 'char(32, 9, 10, 13)';
  static const _bareTagSql = 'color IS NULL';
  static const _bareChoreographerSql =
      "COALESCE(TRIM(website, $_blankChars), '') = '' "
      "AND COALESCE(TRIM(notes, $_blankChars), '') = '' "
      "AND COALESCE(TRIM(email, $_blankChars), '') = '' "
      "AND COALESCE(TRIM(location, $_blankChars), '') = '' "
      'AND deceased = 0';
  static const _bareSourceSql =
      "COALESCE(TRIM(author, $_blankChars), '') = '' AND year IS NULL "
      "AND COALESCE(TRIM(url, $_blankChars), '') = '' "
      "AND COALESCE(TRIM(notes, $_blankChars), '') = ''";

  Future<void> _garbageCollectOrphanedTags(
    Iterable<String> candidateIds,
  ) async {
    for (final chunk in _chunkIds(candidateIds.toList())) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db.customUpdate(
        'DELETE FROM ${_db.tags.actualTableName} '
        'WHERE id IN ($placeholders) '
        'AND id NOT IN (SELECT tag_id FROM ${_db.danceTags.actualTableName}) '
        'AND $_bareTagSql',
        variables: [for (final id in chunk) Variable<String>(id)],
        updates: {_db.tags},
        updateKind: UpdateKind.delete,
      );
    }
  }

  /// Immediately removes unpublished dances identified by [ids] (bypassing the
  /// soft-delete/retention path). Published dances are tombstoned instead so
  /// peers retain deletion evidence. Physical deletes cascade to child rows
  /// (authors, tags, links, custom values, provenance, derived figures) via
  /// FK, and clear each dance's `dance_fts` row (that virtual table is not
  /// FK-linked). Any `program_slots.dance_id` pointing at a removed dance is
  /// set to `NULL` (the slot's `text`, if any, survives as a tombstone
  /// caption). Unknown ids are ignored. Runs in a single transaction.
  ///
  /// When [gcOrphanedRefs] is `true` (the default), reusable `choreographers` /
  /// `published_sources` / `tags` rows this delete leaves referenced by ZERO
  /// remaining dances are garbage-collected in the same transaction (#462,
  /// #1199) — but only *bare* ones: a row holding a detail survives, unused
  /// (see [_garbageCollectOrphanedRefs]). Tag GC includes rows retained by soft-deleted dances in its
  /// reference check. The
  /// import-session **undo** path passes `false`: undo is a faithful rollback
  /// to the pre-import state, so it must leave pre-existing reference rows in
  /// place and do its own targeted cleanup of only the rows that import
  /// *created* (see `ImportPipeline.undo`).
  ///
  /// A dance already named by a final manifest snapshot is **tombstoned rather
  /// than erased** (sync-spec.md §3.1 forfeiture), so its `dance_authors` rows
  /// survive — a soft delete fires no FK cascade. Callers that erase a
  /// reference row's owner on the strength of that cascade must count only
  /// *live* owners when deciding whether to **refuse**, as the referential
  /// guards do — but they must NOT erase merely because no live owner remains.
  /// A surviving row held by a tombstoned owner downgrades the erasure to a
  /// tombstone (issue #1357), because the cascade would otherwise destroy that
  /// owner's authorship, tag, citation or field value for good.
  ///
  /// Intended for reverting a just-committed import batch (import-session
  /// undo); ordinary user deletes should go through [softDelete].
  Future<void> hardDelete(Iterable<String> ids, {bool gcOrphanedRefs = true}) {
    final list = ids.toList();
    if (list.isEmpty) return Future.value();
    return _db.transaction(() async {
      // Chunked (see [_chunkIds]): an import undo can exceed SQLite's
      // bound-variable limit.
      final rows = <DanceRow>[];
      for (final chunk in _chunkIds(list)) {
        rows.addAll(
          await (_db.select(_db.dances)..where((t) => t.id.isIn(chunk))).get(),
        );
      }
      final publishedIds = await publishedSyncRecordIds(
        _db,
        kind: SyncRecordKind.dance,
        recordIds: rows.map((row) => row.id),
      );
      for (final id in publishedIds) {
        await stampExistenceTransition(
          _db,
          table: _db.dances,
          keyColumn: 'id',
          key: id,
          at: DateTime.now().toUtc(),
          deleted: true,
        );
      }
      final erasableRows = [
        for (final row in rows)
          if (!publishedIds.contains(row.id)) row,
      ];
      if (erasableRows.isEmpty) return;
      final erasableIds = [for (final row in erasableRows) row.id];
      final orphanCandidates = gcOrphanedRefs
          ? await _referencedRefIds(erasableIds)
          : null;
      await _cleanupDanglingReferences([
        for (final r in erasableRows) (id: r.id, title: r.title),
      ]);
      await _deleteFtsRowsFor(erasableIds);
      // Chunked (see [_chunkIds]), inside the enclosing transaction.
      for (final chunk in _chunkIds(erasableIds)) {
        await (_db.delete(_db.dances)..where((t) => t.id.isIn(chunk))).go();
      }
      if (orphanCandidates != null) {
        await _garbageCollectOrphanedRefs(orphanCandidates);
      }
    });
  }

  /// "Permanently delete" for one dance in Recently deleted (LIFE-2).
  ///
  /// Erases the dance when no device has published it, exactly as before. A
  /// published dance cannot be erased (sync-spec.md §3.1 forfeiture), so it is
  /// blanked instead and hidden from Recently deleted; see
  /// `permanent_deletion.dart` for the design and the maintainer's decision.
  ///
  /// The deletion is a user's decision, so it stamps `existence_at` causally,
  /// as [softDelete] does; it then marks the row with [permanentlyDeletedAt]
  /// and hands it to [removePermanentlyDeleted]. A dance that is missing or
  /// live is left alone and reported as [PermanentDeletion.none].
  Future<PermanentDeletion> permanentlyDelete(
    String id, {
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    return _db.transaction(() async {
      final trashed =
          await (_db.select(_db.dances)
                ..where((t) => t.id.equals(id) & t.deletedAt.isNotNull()))
              .getSingleOrNull();
      if (trashed == null) return PermanentDeletion.none;
      await _stampExistence(id, at: now, deleted: true);
      // The stamp above also moved `updated_at` to [now]. Put the content stamp
      // back: the blank body must outrank the content it replaces, which may
      // carry a stamp ahead of this clock.
      await (_db.update(_db.dances)..where((t) => t.id.equals(id))).write(
        DancesCompanion(
          updatedAt: Value(trashed.updatedAt),
          deletedAt: Value(permanentlyDeletedAt),
        ),
      );
      final published = await isPublishedSyncRecord(
        _db,
        kind: SyncRecordKind.dance,
        recordId: id,
      );
      await removePermanentlyDeleted(
        now: now,
        onlyIds: [id],
        rewriteCitations: true,
      );
      return published ? PermanentDeletion.blanked : PermanentDeletion.erased;
    });
  }

  /// Finishes every permanently deleted dance ([isPermanentlyDeleted]): erases
  /// the unpublished ones through [purgeDeleted] and blanks the published ones
  /// that still hold content. Returns how many it erased or blanked.
  ///
  /// The startup sweep runs this whatever the retention setting, because the
  /// mark records the user's own decision, not an expiry. It is how a dance
  /// marked by a build that predates blanking, or by such a build on a peer,
  /// gets blanked. A dance already blank is skipped, so the sweep does not
  /// restamp it and republish it on every launch.
  ///
  /// When [onlyIds] is non-null only those dances are considered.
  ///
  /// Only [permanentlyDelete], the user's own action, passes
  /// [rewriteCitations]: then the programs and dances that cite the dance get
  /// what a purge leaves them and are restamped, like any edit the user makes.
  /// A sweep must not do that. It runs at startup, before Device Sync, on a
  /// device that may have been offline for weeks, and restamping its stale
  /// copies of those records would overwrite whatever other devices changed in
  /// them meanwhile. So a sweep leaves every citer alone, and a dance something
  /// still cites keeps its title, which those citers show, until nothing does.
  Future<int> removePermanentlyDeleted({
    required DateTime now,
    Iterable<String>? onlyIds,
    bool rewriteCitations = false,
  }) {
    assertUtc(now, 'now');
    final restrictTo = onlyIds?.toSet();
    return _db.transaction(() async {
      final marked = <DanceRow>[];
      if (restrictTo == null) {
        marked.addAll(
          await (_db.select(
            _db.dances,
          )..where((t) => t.deletedAt.equals(permanentlyDeletedAt))).get(),
        );
      } else {
        for (final chunk in _chunkIds(restrictTo.toList())) {
          marked.addAll(
            await (_db.select(_db.dances)..where(
                  (t) =>
                      t.deletedAt.equals(permanentlyDeletedAt) &
                      t.id.isIn(chunk),
                ))
                .get(),
          );
        }
      }
      if (marked.isEmpty) return 0;
      final publishedIds = await publishedSyncRecordIds(
        _db,
        kind: SyncRecordKind.dance,
        recordIds: marked.map((row) => row.id),
      );
      var removed = await purgeDeleted(
        now: now,
        onlyIds: [
          for (final row in marked)
            if (!publishedIds.contains(row.id)) row.id,
        ],
      );
      for (final row in marked) {
        if (!publishedIds.contains(row.id)) continue;
        final keepTitle = !rewriteCitations && await _isCited(row.id);
        if (await _isBlank(row, keepTitle: keepTitle)) continue;
        await _blank(
          row,
          now: now,
          rewriteCitations: rewriteCitations,
          keepTitle: keepTitle,
        );
        removed++;
      }
      return removed;
    });
  }

  /// The stamp of an automatic upgrade of a body stamped [current]: one
  /// stored tick past it, whatever the clock says
  /// ([upgradeBorrowedTwinsInStore]). Deterministic, so every device that
  /// upgrades one version stamps it alike; the bodies agree too only where
  /// the devices' twin tables do, and a tie between bodies that differ only
  /// by the upgrade is settled by sync merge (sync-spec §6.3).
  static DateTime _upgradeStamp(DateTime current) =>
      _stampAfter(current, current);

  /// A content stamp strictly after [current]: [now], or one stored tick past
  /// [current] when the clock is behind it. A blank body that did not outrank
  /// the content it replaces would lose last-writer-wins on every peer.
  static DateTime _stampAfter(DateTime current, DateTime now) =>
      nextStoredTimestamp(
        now: now.isAfter(current) ? now : current.add(storedTimestampTick),
        current: [current],
      );

  /// Blanks published dances whose retention has run out, as "Permanently
  /// delete" would, so the retention setting applies on every device rather
  /// than leaving shared items in the trash for good (maintainer decision
  /// 2026-10-30, "Blank on retention too":
  /// `docs/dev/audits/2026-10-behavior/maintainer-decisions-2026-10-30.md`,
  /// "B7 / LIFE-2: retention auto-purge and items that have synced").
  ///
  /// Unlike [permanentlyDelete], this leaves `existence_at` alone. Expiry is
  /// not a new decision: the user deleted the dance when it went to the trash,
  /// and any later stamp could outrank, or tie with, a revival a peer made
  /// since, and delete a dance someone restored. A peer holding the same
  /// tombstone still takes the mark: among tied tombstones the merge prefers
  /// the marked copy (`sync_merge.dart`). Only the content is stamped: by the
  /// mark itself, and again by [_blank] when it runs, so the blank body
  /// replaces theirs. (Both are the implementer's
  /// choices, not part of the decision.) Like any sweep it leaves citers alone;
  /// see [removePermanentlyDeleted].
  Future<void> _markExpiredPublished(
    List<String> ids, {
    required DateTime now,
  }) async {
    if (ids.isEmpty) return;
    // The mark changes the body (it carries `deletedAt`), so it stamps content
    // too. [_blank] stamps again when it runs, but a cited dance that already
    // holds nothing but its title is not blanked, and without this a peer
    // holding the unmarked tombstone would tie on `updatedAt` with a different
    // body and report it on every pass.
    for (final chunk in _chunkIds(ids)) {
      await _db.customUpdate(
        'UPDATE ${_db.dances.actualTableName} '
        'SET deleted_at = ?, updated_at = MAX(updated_at + 1, ?) '
        'WHERE id IN (${List.filled(chunk.length, '?').join(', ')})',
        variables: [
          Variable<int>(unixSeconds(permanentlyDeletedAt)),
          Variable<int>(unixSeconds(now)),
          for (final id in chunk) Variable<String>(id),
        ],
        updates: {_db.dances},
        updateKind: UpdateKind.update,
      );
    }
    await removePermanentlyDeleted(now: now, onlyIds: ids);
  }

  /// Whether a program slot or a related-dance link still cites dance [id].
  Future<bool> _isCited(String id) async {
    final slot = await _db
        .customSelect(
          'SELECT 1 FROM ${_db.programSlots.actualTableName} '
          'WHERE dance_id = ? LIMIT 1',
          variables: [Variable<String>(id)],
          readsFrom: {_db.programSlots},
        )
        .getSingleOrNull();
    if (slot != null) return true;
    final link = await _db
        .customSelect(
          'SELECT 1 FROM ${_db.danceLinks.actualTableName} '
          'WHERE kind = ? AND target_dance_id = ? AND dance_id <> ? LIMIT 1',
          variables: [
            Variable<String>(LinkKind.relatedDance.name),
            Variable<String>(id),
            Variable<String>(id),
          ],
          readsFrom: {_db.danceLinks},
        )
        .getSingleOrNull();
    return link != null;
  }

  /// Whether [row] already holds nothing but a deletion record. Dependent rows
  /// are checked too: a peer applying a blank body keeps its own device-local
  /// custom-field values (`writeFromSync` preserves them), and an older build
  /// can tag or link a "—" row it restored, so a blank row alone is not proof.
  ///
  /// With [keepTitle] the title may be anything: a dance something still cites
  /// keeps it (see [removePermanentlyDeleted]).
  Future<bool> _isBlank(DanceRow row, {bool keepTitle = false}) async {
    if (!keepTitle && row.title != blankedRecordTitle) return false;
    if (!_isBlankRow(row)) return false;
    for (final TableInfo<Table, dynamic> table in [
      _db.danceAuthors,
      _db.danceInterpreters,
      _db.danceTags,
      _db.danceLinks,
      _db.danceSources,
      _db.customFieldValues,
      _db.provenance,
    ]) {
      final held = await _db
          .customSelect(
            'SELECT 1 FROM ${table.actualTableName} WHERE dance_id = ? LIMIT 1',
            variables: [Variable<String>(row.id)],
            readsFrom: {table},
          )
          .getSingleOrNull();
      if (held != null) return false;
    }
    return true;
  }

  /// Every content column except the title is empty.
  static bool _isBlankRow(DanceRow row) =>
      row.form == DanceForm.contra &&
      row.formationShape == FormationShape.dupleImproper &&
      row.formationDetail == null &&
      !row.formationImproper &&
      row.formationFieldsJson == null &&
      row.progression == Progression.single &&
      row.phraseStructure.isEmpty &&
      row.figuresJson == '[]' &&
      row.hook.isEmpty &&
      row.callingNotes.isEmpty &&
      row.walkthrough.isEmpty &&
      row.meter.isEmpty &&
      row.musicalKey.isEmpty &&
      row.alternateTitles.isEmpty &&
      row.barnesReference.isEmpty &&
      row.tempo == null &&
      row.beatsPerBar == null &&
      row.squareKind == SquareKind.main.wireName &&
      row.repeatOrder == SquareRepeatOrder.unstated.wireName &&
      row.repeatOrderText.isEmpty &&
      row.newPartner == SquareNewPartner.unstated.wireName &&
      row.newPartnerText.isEmpty &&
      !row.singing &&
      row.freeForm == null &&
      row.status == DanceStatus.active &&
      row.levelId == null &&
      !row.mixedLevel &&
      !row.mixer &&
      row.rating == null &&
      row.tunesJson == '[]' &&
      row.composedOn == null &&
      row.interpretedOn == null &&
      row.revisedOn == null;

  /// Removes everything a trashed, published dance holds except its deletion
  /// record, and stamps the blank body newer than every copy a peer holds.
  ///
  /// With [rewriteCitations], what cited the dance keeps what a purge would
  /// have left it:
  ///
  /// - A program slot that showed only the dance becomes a caption with the
  ///   dance's title, as [_cleanupDanglingReferences] writes for a purge, and
  ///   every slot stops pointing at the dance, as `ON DELETE SET NULL` does.
  /// - A related-dance link to it is deleted.
  ///
  /// Both change another record's body without touching its row, so each
  /// citing program and linking dance is restamped first, while the joins still
  /// identify it (sync-spec §6.5 I1); otherwise two devices would hold one
  /// `updatedAt` over different bodies. Live and trashed citers alike: a
  /// trashed program can be restored. Without it citers are left alone, and
  /// [keepTitle] keeps the title they show.
  ///
  /// Kept parts a newer peer's build sent (`retained_sync_fields`) are content
  /// too, and would otherwise be republished with the blank body, so they go.
  /// So do the queued reviews about the dance (`review_queue`): a conflict
  /// choice holds another device's whole version, and a fresh-attach
  /// ambiguity pairs it with a second dance. Either side of a pair counts.
  /// References the dance alone held are collected as a purge collects them.
  Future<void> _blank(
    DanceRow row, {
    required DateTime now,
    required bool rewriteCitations,
    required bool keepTitle,
  }) async {
    final id = row.id;
    if (rewriteCitations) await _rewriteCitationsOf(row, now: now);
    final orphanCandidates = await _referencedRefIds([id]);
    await (_db.delete(
      _db.danceAuthors,
    )..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(
      _db.danceInterpreters,
    )..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(_db.danceTags)..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(_db.danceLinks)..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(
      _db.danceSources,
    )..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(
      _db.customFieldValues,
    )..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(_db.provenance)..where((t) => t.danceId.equals(id))).go();
    await (_db.delete(
      _db.danceFigures,
    )..where((t) => t.danceId.equals(id))).go();
    await _deleteFtsRows(id);
    await (_db.delete(_db.retainedSyncFields)..where(
          (t) =>
              t.kind.equals(SyncRecordKind.dance.name) & t.recordId.equals(id),
        ))
        .go();
    await (_db.delete(_db.reviewQueue)..where(
          (t) =>
              t.kind.equalsValue(SyncRecordKind.dance) &
              (t.recordId.equals(id) | t.counterpartId.equals(id)),
        ))
        .go();
    await (_db.update(_db.dances)..where((t) => t.id.equals(id))).write(
      DancesCompanion(
        title: Value(
          normalizeShareableText(keepTitle ? row.title : blankedRecordTitle),
        ),
        form: const Value(DanceForm.contra),
        formationShape: const Value(FormationShape.dupleImproper),
        formationDetail: Value(normalizeShareableTextOrNull(null)),
        formationImproper: const Value(false),
        formationFieldsJson: Value(normalizeShareableJsonTextOrNull(null)),
        progression: const Value(Progression.single),
        phraseStructure: const Value(''),
        figuresJson: Value(normalizeShareableJsonText('[]')),
        hook: Value(normalizeShareableText('')),
        callingNotes: Value(normalizeShareableText('')),
        walkthrough: Value(normalizeShareableText('')),
        meter: Value(normalizeShareableText('')),
        musicalKey: Value(normalizeShareableText('')),
        alternateTitles: Value(normalizeShareableText('')),
        barnesReference: Value(normalizeShareableText('')),
        tempo: const Value(null),
        beatsPerBar: const Value(null),
        squareKind: Value(normalizeShareableText(SquareKind.main.wireName)),
        repeatOrder: Value(
          normalizeShareableText(SquareRepeatOrder.unstated.wireName),
        ),
        repeatOrderText: Value(normalizeShareableText('')),
        newPartner: Value(
          normalizeShareableText(SquareNewPartner.unstated.wireName),
        ),
        newPartnerText: Value(normalizeShareableText('')),
        singing: const Value(false),
        freeForm: const Value(null),
        status: const Value(DanceStatus.active),
        levelId: const Value(null),
        mixedLevel: const Value(false),
        mixer: const Value(false),
        rating: const Value(null),
        tunesJson: Value(normalizeShareableJsonText('[]')),
        composedOn: const Value(null),
        interpretedOn: const Value(null),
        revisedOn: const Value(null),
        updatedAt: Value(_stampAfter(asUtc(row.updatedAt), now)),
        deletedAt: Value(permanentlyDeletedAt),
      ),
    );
    await _garbageCollectOrphanedRefs(orphanCandidates);
  }

  /// What a purge leaves the records citing [row], for [_blank]: program
  /// slots become captions and stop pointing at the dance, related-dance links
  /// to it are deleted, and every citing program and linking dance is
  /// restamped first, while the joins still identify it.
  Future<void> _rewriteCitationsOf(
    DanceRow row, {
    required DateTime now,
  }) async {
    final id = row.id;
    final at = unixSeconds(now);
    // normalization-structure-exempt: writes `updated_at` only, no shareable
    // text.
    await _db.customUpdate(
      // sync-invariant-exclusion: join-hydrated-body the program's slots stop citing the blanked dance.
      'UPDATE ${_db.programs.actualTableName} '
      'SET updated_at = MAX(updated_at + 1, ?) '
      'WHERE id IN (SELECT program_id FROM ${_db.programSlots.actualTableName} '
      'WHERE dance_id = ?)',
      variables: [Variable<int>(at), Variable<String>(id)],
      updates: {_db.programs},
      updateKind: UpdateKind.update,
    );
    // normalization-structure-exempt: writes `updated_at` only, no shareable
    // text.
    await _db.customUpdate(
      // sync-invariant-exclusion: join-hydrated-body the dance's link to the blanked dance is deleted.
      'UPDATE ${_db.dances.actualTableName} '
      'SET updated_at = MAX(updated_at + 1, ?) '
      'WHERE id <> ? AND id IN (SELECT dance_id FROM '
      '${_db.danceLinks.actualTableName} '
      'WHERE kind = ? AND target_dance_id = ?)',
      variables: [
        Variable<int>(at),
        Variable<String>(id),
        Variable<String>(LinkKind.relatedDance.name),
        Variable<String>(id),
      ],
      updates: {_db.dances},
      updateKind: UpdateKind.update,
    );
    await _cleanupDanglingReferences([(id: id, title: row.title)]);
    await (_db.update(_db.programSlots)..where((t) => t.danceId.equals(id)))
        .write(const ProgramSlotsCompanion(danceId: Value(null)));
  }

  /// Applies [edit] to each live dance in [ids] inside one transaction and
  /// returns how many it changed. [edit] returns the replacement dance, or
  /// `null` to leave that dance alone (unchanged, or one the caller refuses to
  /// touch); only a non-null result is written, through [_upsert] with the
  /// defaults a single-dance [update] uses plus [localUserEdit].
  ///
  /// Dances are read [_idChunkSize] at a time with the same batched assembly
  /// [listAll] uses ([_hydrateRows]), not one `getById` per id, so the read cost
  /// is a fixed number of statements per chunk instead of ~7 per dance. Unknown
  /// and soft-deleted ids are skipped, as `getById` skipped them; a repeated id
  /// is edited once, as it was when each pass re-read the row the last one wrote.
  ///
  /// [rebuildDerived] is whether each write rewrites the dance's derived
  /// `dance_figures`/`dance_fts`/`dance_substring_fts` rows. It is safe to pass
  /// `false` only for an edit that changes none of the inputs to
  /// [_insertDerivedRows]: id, title, resolved authors, hook, calling notes, the
  /// figures (their rows and canonical text), custom-field values and source
  /// texts. Difficulty level, status, rating and tunes are none of those, so the
  /// batch methods over them skip the rebuild — it deletes by scanning both FTS
  /// tables, which dominates a large batch. A custom-field edit changes
  /// `custom_values`, so those pass `true`. **Adding a column to the FTS insert
  /// in [_insertDerivedRows] means re-checking every caller passing `false`.**
  /// A write that skips the rebuild also skips taxonomy normalisation, so the
  /// stored figures stay exactly what the derived rows were built from.
  Future<int> _updateMany(
    Iterable<String> ids,
    Dance? Function(Dance dance) edit, {
    required bool rebuildDerived,
    bool localUserEdit = true,
  }) {
    final list = ids.toSet().toList();
    if (list.isEmpty) return Future.value(0);
    return _db.transaction(() async {
      var changed = 0;
      for (final chunk in _chunkIds(list)) {
        final rows = await (_db.select(
          _db.dances,
        )..where((t) => t.id.isIn(chunk) & t.deletedAt.isNull())).get();
        final byId = {
          for (final dance in await _hydrateRows(rows)) dance.id: dance,
        };
        for (final id in chunk) {
          final dance = byId[id];
          if (dance == null) continue;
          final updated = edit(dance);
          if (updated == null) continue;
          await _upsert(
            updated,
            // Normalising rewrites `figures_json`; without the rebuild the
            // derived rows would keep the pre-normalisation moves (a sync-
            // written dance keeps legacy ids), so the two would disagree.
            normalizeTaxonomy: rebuildDerived,
            rebuildDerived: rebuildDerived,
            localUserEdit: localUserEdit,
          );
          changed++;
        }
      }
      return changed;
    });
  }

  /// Sets the difficulty-level ID [difficultyLevelId] on many dances at once, in
  /// a single
  /// transaction, for the Collection multi-select "batch set level" flow.
  ///
  /// Contract: to *set* a level pass a non-null [difficultyLevelId]; to *unset*
  /// it pass [clearDifficultyLevel] `true`. These are mutually exclusive —
  /// calling with neither
  /// throws an [ArgumentError] (and trips a debug assert) to prevent the
  /// footgun of accidentally clearing every dance by omitting [level] (which
  /// would otherwise diverge from [Dance.copyWith], where a null value without
  /// a clear flag keeps the existing value). A set [clearDifficultyLevel] wins
  /// over any [difficultyLevelId] value, matching
  /// [Dance.copyWith]. Each affected dance is rewritten through the same upsert
  /// path as [update], so the derived figure/FTS indexes stay consistent.
  ///
  /// Skips unknown ids and dances already at the target level (idempotent), and
  /// stamps [now] as `updatedAt` only on dances that actually change. Returns
  /// the number of dances changed. An empty [ids] is a no-op returning `0`.
  /// Because the whole batch runs in one transaction, an error leaves the
  /// collection untouched rather than half-updated.
  Future<int> setLevelForMany(
    Iterable<String> ids, {
    String? difficultyLevelId,
    bool clearDifficultyLevel = false,
    required DateTime now,
  }) {
    // Release-safe guard (asserts are stripped in release): a caller must pass
    // a concrete level, or opt in to clearing via clearDifficultyLevel. This is
    // checked
    // before the debug-only assert so the thrown ArgumentError is deterministic
    // across build modes. clearDifficultyLevel still takes precedence when both
    // are set.
    if (!clearDifficultyLevel && difficultyLevelId == null) {
      throw ArgumentError(
        'setLevelForMany requires a non-null difficultyLevelId unless '
        'clearDifficultyLevel is true',
      );
    }
    assert(
      clearDifficultyLevel || difficultyLevelId != null,
      'setLevelForMany: pass a non-null difficultyLevelId, or '
      'clearDifficultyLevel: true to unset',
    );
    assertUtc(now, 'now');
    final target = clearDifficultyLevel ? null : difficultyLevelId;
    final list = ids.toList();
    if (list.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      if (dance.difficultyLevelId == target) return null;
      return dance.copyWith(
        difficultyLevelId: target,
        clearDifficultyLevel: target == null,
        updatedAt: now,
      );
    }, rebuildDerived: false);
  }

  /// Sets the lifecycle [status] on many dances at once, in a single
  /// transaction, for the Collection multi-select "batch status" flow.
  /// Direct analogue of [setLevelForMany], minus the clear option: a status is
  /// never null.
  ///
  /// Skips unknown ids and dances already at [status] (idempotent), and stamps
  /// [now] as `updatedAt` only on dances that actually change. Returns the
  /// number of dances changed. An empty [ids] is a no-op returning `0`. Because
  /// the whole batch runs in one transaction, an error leaves the collection
  /// untouched rather than half-updated. Status is no input to the derived
  /// figure/FTS rows, so the rebuild is skipped (see [_updateMany]).
  Future<int> setStatusForMany(
    Iterable<String> ids, {
    required DanceStatus status,
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    final list = ids.toList();
    if (list.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      if (dance.status == status) return null;
      return dance.copyWith(status: status, updatedAt: now);
    }, rebuildDerived: false);
  }

  /// Sets the curatorial star [rating] on many dances at once, in a single
  /// transaction, for the Collection multi-select "batch set rating" flow
  /// (#423). Direct analogue of [setLevelForMany].
  ///
  /// Contract: to *set* a rating pass a non-null [rating] on the closed `1..5`
  /// scale; to *unset* it pass [clearRating] `true`. Calling with neither
  /// throws an [ArgumentError] (and trips a debug assert) to prevent the
  /// footgun of accidentally clearing every dance by omitting [rating] (which
  /// would otherwise diverge from [Dance.copyWith], where a null value without
  /// a clear flag keeps the existing value). A set [clearRating] wins over any
  /// [rating] value, matching [Dance.copyWith]. An out-of-range [rating] is
  /// rejected up front with an [ArgumentError] so no dance is touched.
  ///
  /// Skips unknown ids and dances already at the target rating (idempotent),
  /// and stamps [now] as `updatedAt` only on dances that actually change.
  /// Returns the number of dances changed. An empty [ids] is a no-op returning
  /// `0`. Because the whole batch runs in one transaction, an error leaves the
  /// collection untouched rather than half-updated.
  Future<int> setRatingForMany(
    Iterable<String> ids, {
    int? rating,
    bool clearRating = false,
    required DateTime now,
  }) {
    // Release-safe guard (asserts are stripped in release): a caller must pass
    // a concrete rating, or opt in to clearing via clearRating. clearRating
    // still takes precedence when both are set.
    if (!clearRating && rating == null) {
      throw ArgumentError(
        'setRatingForMany requires a non-null rating unless clearRating is true',
      );
    }
    assert(
      clearRating || rating != null,
      'setRatingForMany: pass a non-null rating, or clearRating: true to unset',
    );
    // Reject an out-of-range rating before opening the transaction so the
    // thrown error is deterministic and the collection is never half-updated.
    if (!clearRating && rating != null && (rating < 1 || rating > 5)) {
      throw ArgumentError.value(
        rating,
        'rating',
        'must be in the range 1..5 (to clear a rating pass clearRating: true)',
      );
    }
    assertUtc(now, 'now');
    final target = clearRating ? null : rating;
    final list = ids.toList();
    if (list.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      if (dance.rating == target) return null;
      return dance.copyWith(
        rating: target,
        clearRating: target == null,
        updatedAt: now,
      );
    }, rebuildDerived: false);
  }

  /// Merges [tunes] into the tune set of many dances at once (additive union),
  /// in a single transaction, for the Collection multi-select "batch add tunes"
  /// flow (#423). Mirrors the tag *add* model: existing tunes are preserved and
  /// the specified tunes are appended where missing — nothing is ever removed.
  /// Use [clearTunesForMany] for removal.
  ///
  /// Incoming tunes are sanitized once up front (trimmed, blanks dropped,
  /// case-sensitively de-duplicated preserving first-seen order), matching the
  /// single-dance edit path (`DanceEditorController.addTune`). Per dance, tunes
  /// are appended only where not already present; a dance whose set does not
  /// grow is skipped (idempotent). Skips unknown ids, stamps [now] as
  /// `updatedAt` only on changed dances, and returns the number changed. An
  /// empty [ids] — or an [tunes] that sanitizes to empty — is a no-op returning
  /// `0`.
  Future<int> addTunesForMany(
    Iterable<String> ids, {
    required Iterable<String> tunes,
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    final additions = <String>[];
    for (final raw in tunes) {
      final tune = raw.trim();
      if (tune.isEmpty || additions.contains(tune)) continue;
      additions.add(tune);
    }
    final list = ids.toList();
    if (list.isEmpty || additions.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      // Skipped rather than appended to: `current` would be an empty list,
      // so writing back would replace the stored text with just the
      // additions — destroying a tune list this device merely cannot read.
      final current = switch (dance.tunesSource) {
        DecodedTunes(:final tunes) => tunes,
        UnreadableTunes() => null,
      };
      if (current == null) return null;
      final next = [
        ...current,
        for (final tune in additions)
          if (!current.contains(tune)) tune,
      ];
      // Append-only: an unchanged length means every addition was already
      // present, so there is nothing to write.
      if (next.length == current.length) return null;
      return dance.copyWith(tunes: next, updatedAt: now);
    }, rebuildDerived: false);
  }

  /// Removes *all* tunes from many dances at once, in a single transaction, for
  /// the Collection multi-select "batch clear tunes" flow (#423) — the explicit
  /// removal counterpart to the additive [addTunesForMany].
  ///
  /// Skips unknown ids and dances that already have no tunes (idempotent),
  /// stamps [now] as `updatedAt` only on changed dances, and returns the number
  /// changed. An empty [ids] is a no-op returning `0`.
  Future<int> clearTunesForMany(Iterable<String> ids, {required DateTime now}) {
    assertUtc(now, 'now');
    final list = ids.toList();
    if (list.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      // Skipped, like the append path. Clearing is the user's intent, but a
      // BATCH clear would destroy stored text this device cannot read, and
      // the undo that should put it back cannot: the caller's snapshot is a
      // `List<String>`, so it captures an empty list and restores an empty
      // list. Refusing to act on a row it cannot read is the same call made
      // for the unattended import resolver. Clearing one dance deliberately
      // is a per-dance action, and belongs with surfacing the state.
      final hasTunes = switch (dance.tunesSource) {
        DecodedTunes(:final tunes) => tunes.isNotEmpty,
        UnreadableTunes() => null,
      };
      if (hasTunes == null || !hasTunes) return null;
      return dance.copyWith(tunes: const [], updatedAt: now);
    }, rebuildDerived: false);
  }

  /// Upserts a single custom-field key→[value] across many dances at once, in a
  /// single transaction, for the Collection multi-select "batch edit custom
  /// field" flow (#423). For each selected dance the entry for [def] is set or
  /// overwritten while **all other custom-field keys are left untouched**; a
  /// dance lacking the key has it added.
  ///
  /// The [value] is validated against [def] via [CustomFieldValue.matchesType]
  /// (respecting `choice` options and numeric/boolean/text typing) and an
  /// invalid value is rejected up front with an [ArgumentError] so no dance is
  /// touched — the OWASP-aligned guard mirroring the single-dance edit path.
  ///
  /// Skips unknown ids and dances whose entry for [def] already equals [value]
  /// (idempotent), stamps [now] as `updatedAt` only on changed dances, and
  /// returns the number changed. An empty [ids] is a no-op returning `0`.
  Future<int> upsertCustomFieldForMany(
    Iterable<String> ids, {
    required CustomFieldDef def,
    required Object value,
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    final incoming = CustomFieldValue(fieldId: def.id, value: value);
    if (!incoming.matchesType(def)) {
      throw ArgumentError.value(
        value,
        'value',
        'does not match custom field "${def.key}" of type ${def.type.name}',
      );
    }
    final list = ids.toList();
    if (list.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      final current = dance.customFields;
      final alreadySet = current.any(
        (f) => f.fieldId == def.id && f.value == value,
      );
      if (alreadySet) return null;
      final next = [
        for (final f in current)
          if (f.fieldId != def.id) f,
        incoming,
      ];
      return dance.copyWith(customFields: next, updatedAt: now);
    }, rebuildDerived: true);
  }

  /// Clears a single custom-field key (identified by [fieldId]) across many
  /// dances at once, in a single transaction, for the Collection multi-select
  /// "batch edit custom field" flow (#423) — the removal counterpart to
  /// [upsertCustomFieldForMany]. Only the entry for [fieldId] is removed from
  /// each dance; **all other keys are left untouched**.
  ///
  /// Skips unknown ids and dances that lack the key (idempotent), stamps [now]
  /// as `updatedAt` only on changed dances, and returns the number changed. An
  /// empty [ids] is a no-op returning `0`.
  Future<int> clearCustomFieldForMany(
    Iterable<String> ids, {
    required String fieldId,
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    final list = ids.toList();
    if (list.isEmpty) return Future.value(0);
    return _updateMany(list, (dance) {
      final current = dance.customFields;
      if (!current.any((f) => f.fieldId == fieldId)) return null;
      final next = [
        for (final f in current)
          if (f.fieldId != fieldId) f,
      ];
      return dance.copyWith(customFields: next, updatedAt: now);
    }, rebuildDerived: true);
  }

  /// The stated beats per bar a dry run reads from [row], a raw `dances` row
  /// of [form], as the row mapper's [Dance] would hold it: a value outside
  /// 1..12, or on a dance that is not English, is none (#2970). So a preview
  /// counts a bar range as the apply, which reads the [Dance], does.
  int? _beatsPerBarOf(TypedResult row, DanceForm form) {
    final value = row.read(_db.dances.beatsPerBar);
    return value != null &&
            formHasBeatsPerBar(form) &&
            isDanceBeatsPerBarInRange(value)
        ? value
        : null;
  }

  /// Read-only dry-run for the #417 "re-check custom figures" flow: scans every
  /// non-deleted dance and returns a [CustomReparsePreview] for each one that
  /// has at least one import-gap custom figure that [reparse] now reads. Dances
  /// with nothing to upgrade are omitted, so an empty result means "nothing to do". Writes nothing.
  ///
  /// Reads only the dance columns the re-parse needs (`id`, `title`, `form`,
  /// `meter`, `phrase_structure`, `formation_shape`, `figures_json`), plus every dance's
  /// provenance source in one more query (a star promenade line is read by its
  /// dance's source, #2891), and decodes the figures locally — deliberately
  /// avoiding [listAll]/[_toModel], whose six per-dance relationship queries
  /// would make this an O(1 + 6N)-query scan. Results are ordered
  /// by accent-folded title ([foldForTitleMatch]), the order the Collection's
  /// title sort uses.
  ///
  /// A dance whose stored transcription cannot be decoded is **skipped**, not
  /// raised on (#1347). Bypassing [_toModel] also bypassed [_figureSourceFor],
  /// so this scan kept the pre-#1382 behaviour after the load path was made
  /// total: one undecodable row aborted the whole scan, and the screen that
  /// calls this rendered its error state with a Retry that could never succeed.
  /// Skipping is what [reparseImportGapFiguresForMany] already does for such a
  /// row, so the dry-run and the apply agree — and the row is absent from the
  /// list rather than shown with a zero count, which would read as "nothing to
  /// upgrade here" about a transcription that was never read at all.
  ///
  /// [reparse] is the same caller-supplied re-parse
  /// [reparseImportGapFiguresForMany] applies, so the dry-run cannot disagree
  /// with the apply about what upgrades.
  ///
  /// [isHeading] says which entries of a dance's list to offer as headings
  /// (`readsAsHeading`, ADR-014 §7), asked of the figures as re-read, so a line
  /// that upgrades is never offered. With one, a dance that has such a line is
  /// listed too, whether or not it has anything to upgrade.
  Future<List<CustomReparsePreview>> previewImportGapReparse({
    required FigureReparser reparse,
    bool Function(Figure figure)? isHeading,
  }) async {
    final rows =
        await (_db.selectOnly(_db.dances)
              ..addColumns([
                _db.dances.id,
                _db.dances.title,
                _db.dances.form,
                _db.dances.meter,
                _db.dances.beatsPerBar,
                _db.dances.phraseStructure,
                _db.dances.formationShape,
                _db.dances.figuresJson,
              ])
              ..where(_db.dances.deletedAt.isNull()))
            .get();
    // Each dance's provenance, which says how a star promenade line reads
    // (#2891), in one query rather than one per dance. Read as text, so a
    // source this build does not know leaves the line custom rather than
    // aborting the scan.
    final sourceByName = ProvenanceSource.values.asNameMap();
    final sources = {
      for (final r
          in await (_db.selectOnly(_db.provenance)..addColumns([
                _db.provenance.danceId,
                _db.provenance.source,
                _db.provenance.externalId,
              ]))
              .get())
        r.read(_db.provenance.danceId)!: (
          source: sourceByName[r.read(_db.provenance.source)],
          externalId: r.read(_db.provenance.externalId),
        ),
    };

    final previews = <CustomReparsePreview>[];
    // Reading a large collection takes a while, so a frame can be drawn between
    // two dances.
    final slice = Stopwatch()..start();
    for (final row in rows) {
      if (slice.elapsedMilliseconds >= 12) {
        await Future<void>.delayed(Duration.zero);
        slice.reset();
      }
      // Routed through [_figureSourceFor] rather than a local try/catch so this
      // site inherits the measured exception surface (`FormatException` *and*
      // `ArgumentError`) instead of restating it, and so a third
      // [FigureSource] case would stop this switch compiling too.
      final figures = switch (_figureSourceFor(
        row.read(_db.dances.figuresJson)!,
      )) {
        DecodedFigures(:final figures) => figures,
        // Nothing can be re-parsed out of text that never decoded, and
        // [reparseImportGapFiguresForMany] would skip this row anyway.
        UnreadableFigures() => null,
      };
      if (figures == null) continue;
      final id = row.read(_db.dances.id)!;
      final outcome = reparse(
        figures,
        taxonomy: _parseTaxonomy(row.readWithConverter(_db.dances.form)!),
        meter: row.read(_db.dances.meter),
        // As the row mapper reads it: a value stored before the bounds
        // existed loads as standard, so the dry run matches the apply.
        phraseStructure: PhraseStructure.parseOrStandard(
          row.read(_db.dances.phraseStructure) ?? '',
        ),
        beatsPerBar: _beatsPerBarOf(
          row,
          row.readWithConverter(_db.dances.form)!,
        ),
        source: sources[id]?.source,
        externalId: sources[id]?.externalId,
        // What a Caller's Box trail buddy is (#2907).
        formation: row.readWithConverter(_db.dances.formationShape),
      );
      final headings = <HeadingOffer>[
        if (isHeading != null)
          for (final (index, figure) in outcome.figures.indexed)
            if (isHeading(figure)) (index: index, line: figure),
      ];
      if (outcome.upgradedCount > 0 || headings.isNotEmpty) {
        previews.add(
          CustomReparsePreview(
            danceId: id,
            title: row.read(_db.dances.title)!,
            upgradeCount: outcome.upgradedCount,
            headings: headings,
          ),
        );
      }
    }
    previews.sort(
      (a, b) =>
          foldForTitleMatch(a.title).compareTo(foldForTitleMatch(b.title)),
    );
    return previews;
  }

  /// Applies the #417 re-parse to the dances in [ids], upgrading import-gap
  /// custom figures that [reparse] now reads. Only the individual upgraded
  /// figures are rewritten, one of them possibly as several where the caller's
  /// lessons read it (ADR-015), which moves the ones after it; every other field —
  /// tags, rating, tunes, notes, custom fields, author/program links, id,
  /// favorite/updated status, and all non-import-gap figures — is preserved
  /// exactly, because each dance is rewritten via [Dance.copyWith] through the
  /// same upsert path as [update].
  ///
  /// Stamps [now] as `updatedAt` only on dances that actually change; dances
  /// with nothing to upgrade are skipped, so the operation is idempotent
  /// (re-running changes nothing further). Skips unknown ids. Returns the
  /// number of dances changed. An empty [ids] is a no-op returning `0`. The
  /// whole batch runs in one transaction, so an error leaves the collection
  /// untouched rather than half-updated.
  ///
  /// [reparse] is the re-parse to apply (`reparseImportGapFigures`); the caller
  /// supplies it so this layer does not import `imports/`.
  Future<int> reparseImportGapFiguresForMany(
    Iterable<String> ids, {
    required FigureReparser reparse,
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    return _updateMany(
      ids,
      (dance) {
        final figures = switch (dance.figuresSource) {
          DecodedFigures(:final figures) => figures,
          // Nothing to reparse, and nothing may be written for this dance:
          // skipping leaves the stored bytes untouched.
          UnreadableFigures() => null,
        };
        if (figures == null) return null;
        final outcome = reparse(
          figures,
          taxonomy: _parseTaxonomy(dance.form),
          meter: dance.meter,
          phraseStructure: dance.phraseStructure,
          beatsPerBar: dance.beatsPerBar,
          source: dance.provenance?.source,
          externalId: dance.provenance?.externalId,
          formation: dance.formation.shape,
        );
        if (outcome.upgradedCount == 0) return null;
        return dance.copyWith(figures: outcome.figures, updatedAt: now);
      },
      // Figures text is an input to the derived FTS rows, so they are rebuilt
      // (and the figures normalised, as before).
      rebuildDerived: true,
      // Deliberately not a local user edit, unlike every sibling batch method
      // here. The user asks for the reparse, but what it writes is a pure
      // re-derivation of existing stored content — the same class as the
      // normalisation passes §6.8 excludes from cancelling a pending
      // tombstone. Nothing here is content the user authored.
      localUserEdit: false,
    );
  }

  /// Takes what the Re-check screen was told to: re-reads the dances in
  /// [upgrade] ([reparseImportGapFiguresForMany]) and makes each line of
  /// [headings], by dance, a heading ([figureAsLine]), all in one transaction,
  /// so an error leaves the collection untouched. Returns how many dances were
  /// re-read to something new and how many lines were made headings.
  ///
  /// A line that is no longer where the scan found it, or whose words, count,
  /// progression mark or step's marks have changed since, is left as it is and
  /// not counted: a heading holds none but the words, and the user wasn't shown
  /// the change. Nor is one that is now a use of one of the user's own
  /// figures.
  Future<({int upgradedDances, int headings})> applyImportRecheck({
    required Iterable<String> upgrade,
    required Map<String, List<HeadingOffer>> headings,
    required FigureReparser reparse,
    required DateTime now,
  }) {
    assertUtc(now, 'now');
    return _db.transaction(() async {
      final upgradedDances = await reparseImportGapFiguresForMany(
        upgrade,
        reparse: reparse,
        now: now,
      );
      var made = 0;
      await _updateMany(headings.keys, (dance) {
        final figures = switch (dance.figuresSource) {
          DecodedFigures(:final figures) => [...figures],
          UnreadableFigures() => null,
        };
        if (figures == null) return null;
        final before = made;
        for (final (:index, :line) in headings[dance.id]!) {
          if (index >= figures.length) continue;
          final figure = figures[index];
          if (!figure.isCustom ||
              !figure.isStep ||
              figure.params['text'] != line.params['text'] ||
              figure.beats != line.beats ||
              figure.progression != line.progression ||
              figure.phraseLabel != line.phraseLabel ||
              figure.isUncounted != line.isUncounted ||
              userFigureUseOf(figure)?.attached == true) {
            continue;
          }
          figures[index] = figureAsLine(figure, FigureLineKind.heading);
          made++;
        }
        if (made == before) return null;
        return dance.copyWith(figures: figures, updatedAt: now);
        // The user chose each line, so this is an edit of theirs, where the
        // re-read above only derives what the stored text says.
      }, rebuildDerived: true);
      return (upgradedDances: upgradedDances, headings: made);
    });
  }

  /// Upgrades the borrowed figures of the live contra and English dances in
  /// [danceIds] that a twin in the dance's own form maps fully to that twin
  /// (ADR-010 §4.6, [upgradeBorrowedTwins]), keeping each figure's beats (a
  /// count it leaves unstated in bars of the meter of an English dance with
  /// one bar length, except a step of a sequence, which shares the span),
  /// note and the rest of its row. With no [danceIds], the candidates are the
  /// dances whose derived `dance_figures` rows hold a move some twin table
  /// maps from into the dance's own form ([_borrowedTwinCandidateIds]), so
  /// a collection with none decodes no dance.
  ///
  /// Each upgrade is an ordinary edit that syncs, stamped one stored tick
  /// past the dance's own `updatedAt` ([_upgradeStamp]), not at the clock.
  /// The upgrade is an automatic rewrite of one body: a human edit made
  /// anywhere after that body, at a later stamp, still wins last-writer-wins
  /// (sync-spec §6.3) rather than losing to a rewrite of the version it
  /// replaced.
  ///
  /// The stamp does outrank another device's edit made in the same second as
  /// that body, which sync would otherwise put to the user. So a dance whose
  /// choice is already queued here is skipped ([idsAwaitingConflictChoice],
  /// read in the transaction that writes), and counted neither as upgraded
  /// nor as failed; it is upgraded at its next save, or after a sync pass
  /// that applies a dance once the choice is gone. A same-second edit this
  /// device has not synced yet is queued nowhere, so the upgrade still
  /// outranks it and nobody is asked: the maintainer accepted that on #3163
  /// (24 December 2026). The same holds for a choice whose queue was cleared
  /// (a restore, a file import, joining a store) until a sync pass reads the
  /// other device's copy and queues it again, which the maintainer accepted
  /// too (#3163, 25 December 2026).
  ///
  /// Stamps are whole seconds, so a human edit
  /// stamped in the same second as the upgrade ties with it instead; sync
  /// merge settles that tie without asking only if the two are the same
  /// dance once each is stored as a save stores it (`SyncMergeEngine`), and
  /// otherwise it is an ordinary equal-stamp conflict. Two devices with the
  /// same twin tables that upgrade the same version write the same body under
  /// the same stamp; devices whose builds' tables differ can write different
  /// bodies under it, a tie the same merge rule settles on a build that maps
  /// both to one body (an older build still asks). A dance with nothing to
  /// upgrade is not written, so it keeps its `updatedAt` (sync-spec §6.5,
  /// I2), and running this twice changes nothing more. It re-expresses
  /// content already stored, each figure keeping its meaning, so, like
  /// [reparseImportGapFiguresForMany], it is not a local user edit and never
  /// cancels a peer's pending tombstone (sync-spec §6.8).
  ///
  /// The dances are read and written [_chunkIds] at a time, one transaction
  /// per chunk, each dance's write in its own nested transaction: a dance
  /// whose write throws (a difficulty level tombstoned under it, say) is
  /// rolled back alone, reported to [onDanceFailed] and counted in
  /// [BorrowedTwinStoreUpgrade.failed], and the rest go on. A chunk that
  /// fails as a whole (its read, or its index rebuild) is rolled back, and
  /// each of its ids not already reported is reported and counted then, once:
  /// which of them needed an upgrade is not known once its read has failed,
  /// so the count can include a dance that had none. The derived rows of a
  /// chunk's changed dances are rebuilt together at the end of the chunk
  /// ([_reindexDerived]), deleting their FTS rows by one `IN` rather than one
  /// scan per dance.
  ///
  /// It runs after a sync pass has applied dances (the app's sync runtime),
  /// since a sync write keeps the peer's bytes ([writeFromSync]); after an
  /// archive restore, which writes the archive's dances as they were; and
  /// from `CompendiumRepositories.ensureMigrated` once per change of the
  /// shipped twin tables. A save or an import needs no call: [create] and
  /// [update] upgrade as they write.
  Future<BorrowedTwinStoreUpgrade> upgradeBorrowedTwinsInStore({
    Iterable<String>? danceIds,
    void Function(String danceId, Object error, StackTrace stack)?
    onDanceFailed,
  }) async {
    final ids = (danceIds ?? await _borrowedTwinCandidateIds())
        .toSet()
        .toList();
    if (ids.isEmpty) {
      return const BorrowedTwinStoreUpgrade(upgraded: 0, failed: 0);
    }
    var upgraded = 0;
    var failed = 0;
    for (final chunk in _chunkIds(ids)) {
      final reported = <String>{};
      try {
        upgraded += await _db.transaction(() async {
          final rows = await (_db.select(
            _db.dances,
          )..where((t) => t.id.isIn(chunk) & t.deletedAt.isNull())).get();
          final awaiting = await idsAwaitingConflictChoice();
          rows.removeWhere((row) => awaiting.contains(row.id));
          final written = <String>[];
          for (final dance in await _hydrateRows(rows)) {
            try {
              // Judged on the dance as a write would store it, so a figure
              // only the ID normalisation would change is not mistaken for an
              // upgrade, and one the normalisation makes upgradable is not
              // missed.
              final result = upgradeBorrowedTwins(_normalisedMoveIds(dance));
              if (!result.changed) continue;
              // [_upsert] runs in its own transaction, nested here as a
              // savepoint, so a write that throws part-way is rolled back
              // alone.
              await _upsert(
                result.dance.copyWith(
                  updatedAt: _upgradeStamp(dance.updatedAt),
                ),
                // Already normalised and upgraded above.
                normalizeTaxonomy: false,
                // Rebuilt for the whole chunk below.
                rebuildDerived: false,
                localUserEdit: false,
              );
              written.add(dance.id);
            } on Object catch (error, stack) {
              reported.add(dance.id);
              onDanceFailed?.call(dance.id, error, stack);
            }
          }
          if (written.isNotEmpty) await _reindexDerived(written);
          return written.length;
        });
      } on Object catch (error, stack) {
        for (final id in chunk) {
          if (reported.add(id)) onDanceFailed?.call(id, error, stack);
        }
      }
      failed += reported.length;
    }
    return BorrowedTwinStoreUpgrade(upgraded: upgraded, failed: failed);
  }

  /// The dances with a queued choice between versions stamped in the same
  /// second, which only the user may settle (sync-spec §6.3). An automatic
  /// edit of one, stamped newer, would settle it for them.
  Future<Set<String>> idsAwaitingConflictChoice() async {
    final query = _db.selectOnly(_db.reviewQueue, distinct: true)
      ..addColumns([_db.reviewQueue.recordId])
      ..where(
        _db.reviewQueue.kind.equalsValue(SyncRecordKind.dance) &
            _db.reviewQueue.reason.equals(syncConflictChoiceReason),
      );
    return {
      for (final row in await query.get()) row.read(_db.reviewQueue.recordId)!,
    };
  }

  /// The live contra and English dances whose derived `dance_figures` rows
  /// (leaves inside containers included) hold a move that a shipped twin
  /// table maps from into the dance's own form: the only dances
  /// [upgradeBorrowedTwins] can change. A dance whose figures could not be
  /// read has no such rows, and nothing to upgrade.
  Future<List<String>> _borrowedTwinCandidateIds() async {
    final ids = <String>{};
    for (final form in shippedCounterparts.borrowingForms) {
      final own = ownFigureForm(form);
      final sources = {
        for (final table in shippedCounterparts.twinTables)
          if (table.to == own && table.from != own) ...table.twins.keys,
      };
      if (sources.isEmpty) continue;
      final query =
          _db.selectOnly(_db.danceFigures, distinct: true).join([
              innerJoin(
                _db.dances,
                _db.dances.id.equalsExp(_db.danceFigures.danceId),
                useColumns: false,
              ),
            ])
            ..addColumns([_db.danceFigures.danceId])
            ..where(
              _db.dances.deletedAt.isNull() &
                  _db.dances.form.equalsValue(form) &
                  _db.danceFigures.move.isIn(sources),
            );
      for (final row in await query.get()) {
        ids.add(row.read(_db.danceFigures.danceId)!);
      }
    }
    return ids.toList()..sort();
  }

  /// [Dance.duplicate] (fresh identity, no provenance) and persists it in one
  /// write. [newTitle] is applied to the copy before it is written; see
  /// [Dance.duplicate]. This does not touch the *other* dances' reverse
  /// related-dance links; callers that want those maintained go through the
  /// app layer's `duplicateDanceWithRelatedLinks`.
  Future<Dance> duplicate({
    required String id,
    required String newId,
    required DateTime now,
    String? newTitle,
  }) async {
    assertUtc(now, 'now');
    final source = await getById(id, includeDeleted: true);
    if (source == null) {
      throw ArgumentError.value(id, 'id', 'no such dance');
    }
    final copy = source.duplicate(newId: newId, now: now, newTitle: newTitle);
    await create(copy);
    return copy;
  }

  /// Full-text search over title/authors/hook/notes/figures/custom values.
  /// Returns dance ids ranked by FTS5's `bm25` relevance (best first).
  ///
  /// Soft-deleted (trashed) dances are excluded (#439): the `dance_fts` virtual
  /// table retains a row until the owning dance is purged/hard-deleted, so the
  /// bare `MATCH` must JOIN `dances` and filter `deleted_at IS NULL` to stay
  /// consistent with every other list/search path (mirrors the
  /// `FilterCompiler._compileRelevance` convention). Ranking/order is unchanged.
  ///
  /// A move keyword in [query] is read as the name of its move ("docey doe"
  /// finds a structured do si do), and the words as typed, with only their
  /// role words canonicalized, are matched too, since text a caller typed is
  /// stored as written (pre-release audit B-04).
  Future<List<String>> searchText(String query) async {
    final roleCanonical = canonicalizeText(query, Dialect.canonical);
    final canonicalQuery = toFtsMatchQuery(
      canonicalizeMoveSearchText(roleCanonical, _taxonomy),
    );
    final typedQuery = toFtsMatchQuery(roleCanonical);
    final rawTitleQuery = toFtsMatchQuery(query);
    final ftsQuery =
        '(($canonicalQuery) OR ($typedQuery) OR title : $rawTitleQuery)';
    final rows = await _db
        .customSelect(
          'SELECT dance_fts.dance_id FROM dance_fts '
          'JOIN dances ON dances.id = dance_fts.dance_id '
          'WHERE dance_fts MATCH ? AND dances.deleted_at IS NULL '
          'ORDER BY bm25(dance_fts)',
          variables: [Variable.withString(ftsQuery)],
        )
        .get();
    return [for (final r in rows) r.read<String>('dance_id')];
  }

  /// Composable structural + metadata search (`docs/design/search.md`).
  ///
  /// Compiles [filter] to a single parameterized query over the derived
  /// indexes ([FilterCompiler]) and returns the matching non-deleted dance
  /// ids in [sort] order. [dialect] (default [Dialect.canonical]) canonicalizes
  /// move names, full-text terms and role-valued params at the compiler
  /// boundary so a dialect user's query matches the canonical stored tokens.
  /// [enrichment] optionally adds always-on reverse synonyms from the union of
  /// every saved dialect, so terms configured in any saved dialect resolve
  /// regardless of which one is active (the active dialect and legacy synonyms
  /// still win on overlap).
  ///
  /// [SearchSort.recentlyAdded], [SearchSort.recentlyEdited] and
  /// (bare-full-text) [SearchSort.relevance] are ordered in SQL.
  /// [SearchSort.title] is ordered in SQL too (`COLLATE NOCASE`, ASCII case
  /// only) and then re-sorted in Dart over accent-folded keys, unless the
  /// articles setting is off and every title is ASCII, when the SQL order
  /// already is the folded order. [SearchSort.author] and
  /// [SearchSort.lastCalled] reuse the Phase 3.1 orderings and are applied in
  /// Dart over the fetched id set. The author and last-called keys are **not**
  /// columns on `dances`: the first author's name comes from `dance_authors`
  /// joined to `choreographers`, and the last-called date is an aggregate over
  /// `program_slots`/`programs` — so they can't be an SQL `ORDER BY` here and
  /// are computed as a post-fetch step. Each post-sort is stable, preserving
  /// the SQL title base order for ties.
  ///
  /// [callerFilter], [performedOnly] and [requireEventDate] scope
  /// [SearchSort.lastCalled] exactly as they scope a [CalledFilter] and the
  /// "called ×N" count (issue #583's "in lockstep"; FIND-2): pass the same
  /// values. They have no effect on any other sort. [tracking]'s
  /// `orderIgnoreUndated` and `orderIgnoreUnperformed` drop a slot with no
  /// ordering date from [SearchSort.lastCalled] without changing which dances
  /// count as called. [currentProgramId] leaves that program's slots out of
  /// [SearchSort.lastCalled], as it leaves them out of a [CalledFilter]
  /// (N1-6): pass the same value.
  ///
  /// [SearchSort.title] and [SearchSort.author] compare accent-folded keys
  /// ([foldForTitleMatch]), so "École" files with **E**. When
  /// [ignoreLeadingArticles] is `true`, [SearchSort.title] also ignores a
  /// leading article ("the"/"a"/"an", see [titleSortKey]) — e.g. "The Nice
  /// Combination" files under **N**. Both are a stable Dart post-sort over the
  /// SQL base order (which is ASCII-case-only, `COLLATE NOCASE`); other sorts
  /// are unaffected.
  ///
  /// [direction] flips the ordering; when omitted it resolves to the sort key's
  /// [SearchSortDirectionX.defaultDirection], preserving the historical order.
  /// For the timestamp, rating, composed-date, and last-called sorts,
  /// NULL/absent/never-called rows stay **last** in both directions. The author
  /// sort instead orders author-less dances by an empty key (so they sort first
  /// ascending, last descending), matching Phase 3.1's Collection author sort.
  Future<List<String>> search(
    DanceFilter filter, {
    SearchSort sort = SearchSort.title,
    SortDirection? direction,
    Dialect? dialect,
    SearchEnrichment? enrichment,
    bool ignoreLeadingArticles = false,
    String? callerFilter,
    bool performedOnly = false,
    bool requireEventDate = false,
    CallingHistoryTracking tracking = CallingHistoryTracking.defaults,
    String? currentProgramId,
  }) async {
    final dir = direction ?? sort.defaultDirection;
    final descending = dir == SortDirection.descending;
    final compiled = FilterCompiler(
      dialect,
      enrichment,
      _taxonomy,
    ).compile(filter, sort: sort, direction: dir);
    final rows = await _db
        .customSelect(
          compiled.sql,
          variables: [for (final b in compiled.binds) Variable(b)],
        )
        .get();
    final ids = [for (final r in rows) r.read<String>(r.data.keys.first)];
    switch (sort) {
      case SearchSort.author:
        return _sortByAuthor(ids, descending: descending);
      case SearchSort.lastCalled:
        return _sortByLastCalled(
          ids,
          descending: descending,
          caller: normalizeCallingHistoryCaller(callerFilter),
          performedOnly: performedOnly,
          requireEventDate: requireEventDate,
          tracking: tracking,
          currentProgramId: currentProgramId,
        );
      case SearchSort.title:
        // SQL `COLLATE NOCASE` folds only ASCII case, so "École" would file
        // after Z; [titleSortKey] folds accents in a Dart post-pass. That pass
        // costs a second query over every result of the default sort, so
        // without the articles setting it is skipped while no title is
        // non-ASCII (the SQL order is already the folded order then).
        if (!ignoreLeadingArticles && !await _anyNonAsciiTitle(ids)) return ids;
        return _sortByTitle(
          ids,
          descending: descending,
          ignoreLeadingArticles: ignoreLeadingArticles,
        );
      case SearchSort.recentlyAdded:
      case SearchSort.recentlyEdited:
      case SearchSort.composedOn:
      case SearchSort.rating:
      case SearchSort.relevance:
        return ids;
    }
  }

  /// Which of the dances [ids] match [filter], one query (#2340): how an
  /// event rule finds the dances of a program its saved search means. A dance
  /// in Recently deleted counts (it is still in the program); a purged one
  /// has no row, so it never does. [dialect] and [enrichment] are the ones
  /// [search] would use, so the rule and Collection read the search alike.
  Future<Set<String>> matchingAmong(
    DanceFilter filter,
    Iterable<String> ids, {
    Dialect? dialect,
    SearchEnrichment? enrichment,
  }) async {
    final all = ids.toSet().toList();
    final matched = <String>{};
    for (final chunk in _chunkIds(all)) {
      final compiled = FilterCompiler(
        dialect,
        enrichment,
        _taxonomy,
      ).compileAmong(filter, chunk);
      final rows = await _db
          .customSelect(
            compiled.sql,
            variables: [for (final b in compiled.binds) Variable(b)],
          )
          .get();
      matched.addAll([for (final r in rows) r.read<String>('id')]);
    }
    return matched;
  }

  /// Whether any dance among [ids] has a non-ASCII title (character count
  /// differs from byte count). Scans `dances` once in SQL rather than fetching
  /// the result's titles; the non-ASCII set is normally empty or tiny.
  Future<bool> _anyNonAsciiTitle(List<String> ids) async {
    if (ids.isEmpty) return false;
    final rows = await _db
        .customSelect(
          'SELECT id FROM dances '
          'WHERE length(title) <> length(CAST(title AS BLOB))',
        )
        .get();
    if (rows.isEmpty) return false;
    final wanted = ids.toSet();
    return rows.any((r) => wanted.contains(r.read<String>('id')));
  }

  /// Alphabetizes [ids] by accent-folded title (see [foldForTitleMatch]), with
  /// a leading article ignored when [ignoreLeadingArticles] (see
  /// [titleSortKey]). [ids] arrive in SQL title (base) order, kept as a stable
  /// tiebreak for equal keys (e.g. "Rose" vs "The Rose" both key to "rose").
  ///
  /// Only the `(id, title)` of the already-filtered [ids] is fetched (via an
  /// `id IN (...)` restriction), so this scales with the result size rather
  /// than the whole library.
  Future<List<String>> _sortByTitle(
    List<String> ids, {
    bool descending = false,
    required bool ignoreLeadingArticles,
  }) async {
    if (ids.isEmpty) return ids;
    // Chunked (see [_chunkIds]) so a result past SQLite's bound-variable limit
    // still sorts.
    final keys = <String, String>{};
    for (final chunk in _chunkIds(ids)) {
      final rows =
          await (_db.selectOnly(_db.dances)
                ..addColumns([_db.dances.id, _db.dances.title])
                ..where(_db.dances.id.isIn(chunk)))
              .get();
      for (final row in rows) {
        final title = row.read(_db.dances.title)!;
        keys[row.read(_db.dances.id)!] = ignoreLeadingArticles
            ? titleSortKey(title)
            : foldForTitleMatch(title);
      }
    }
    final baseOrder = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    final sorted = [...ids]
      ..sort((a, b) {
        var cmp = (keys[a] ?? '').compareTo(keys[b] ?? '');
        if (descending) cmp = -cmp;
        return cmp != 0 ? cmp : baseOrder[a]!.compareTo(baseOrder[b]!);
      });
    return sorted;
  }

  Future<List<String>> _sortByAuthor(
    List<String> ids, {
    bool descending = false,
  }) async {
    if (ids.isEmpty) return ids;
    // First author (position 0) name per dance; dances with no author have an
    // empty key, so they sort first ascending / last descending, matching
    // Phase 3.1's Collection author sort. The aggregate is restricted to the
    // incoming result `ids` (chunked `dance_id IN (…)`, like [listAll]) so a
    // narrowed result set does not scan the whole collection. Each dance_id is
    // unique and lands in one chunk, and `position = 0` yields at most one row
    // per dance, so merging the chunk rows equals a single restricted query.
    final names = <String, String>{};
    for (final chunk in _chunkIds(ids)) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await _db
          .customSelect(
            'SELECT dance_authors.dance_id AS dance_id, '
            'choreographers.name AS name FROM dance_authors '
            'JOIN choreographers '
            'ON choreographers.id = dance_authors.choreographer_id '
            'WHERE dance_authors.position = 0 '
            'AND choreographers.deleted_at IS NULL '
            'AND dance_authors.dance_id IN ($placeholders)',
            variables: [for (final id in chunk) Variable(id)],
          )
          .get();
      for (final r in rows) {
        names[r.read<String>('dance_id')] = foldForTitleMatch(
          r.read<String>('name'),
        );
      }
    }
    // `ids` arrives in title (base) order; keep it as a stable tiebreak since
    // Dart's List.sort is not guaranteed stable.
    final baseOrder = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    final sorted = [...ids]
      ..sort((a, b) {
        var cmp = (names[a] ?? '').compareTo(names[b] ?? '');
        if (descending) cmp = -cmp;
        return cmp != 0 ? cmp : baseOrder[a]!.compareTo(baseOrder[b]!);
      });
    return sorted;
  }

  /// Orders [ids] by each dance's most recent calling-history date.
  ///
  /// The slots it reads are exactly the ones that make up the "called ×N"
  /// count and the dance-detail history (`ProgramRepository`'s
  /// `_programDerivedRows` / `_callingHistoryRows`): non-deleted programs, the
  /// host-caller scope [caller], the alternate rule, when [performedOnly]
  /// performed slots only, and when [requireEventDate] dated programs only.
  /// Each slot's date is the one the history list orders by,
  /// `COALESCE(event_date, performed_at, updated_at)`
  /// ([callingHistoryDateSql], `DanceCallingRecord.effectiveDate`; GIG-2): the
  /// program's event date when it has one, so a slot marked performed days
  /// later still sorts by the night it was called. A dance the count would show as never called
  /// sorts last regardless of direction (FIND-2).
  Future<List<String>> _sortByLastCalled(
    List<String> ids, {
    bool descending = true,
    required String? caller,
    required bool performedOnly,
    required bool requireEventDate,
    required CallingHistoryTracking tracking,
    String? currentProgramId,
  }) async {
    if (ids.isEmpty) return ids;
    // The aggregate is restricted to the incoming result `ids` (chunked
    // `dance_id IN (…)`, like [listAll]) so a narrowed result set does not scan
    // every slot in the library. Each dance_id is unique and lands in one
    // chunk, and `GROUP BY dance_id` computes each dance's MAX fully within its
    // chunk, so merging the chunk rows equals a single restricted query.
    final lastCalled = <String, DateTime>{};
    for (final chunk in _chunkIds(ids)) {
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await _db
          .customSelect(
            'SELECT program_slots.dance_id AS dance_id, '
            'MAX(${callingHistoryDateSql(slotTable: 'program_slots', programTable: 'programs', ignoreUndated: tracking.orderIgnoreUndated, ignoreUnperformed: tracking.orderIgnoreUnperformed)}) '
            'AS last_called '
            'FROM program_slots '
            'JOIN programs ON programs.id = program_slots.program_id '
            'WHERE program_slots.dance_id IS NOT NULL '
            '${performedOnly ? 'AND program_slots.performed_at IS NOT NULL ' : ''}'
            'AND programs.deleted_at IS NULL '
            '${callingHistoryAlternateClause(slotTable: 'program_slots')}'
            '${callingHistoryEventDateClause(requireEventDate: requireEventDate, programTable: 'programs')}'
            '${callingHistoryCallerClause(caller, callerColumn: 'programs.caller')}'
            '${currentProgramId == null ? '' : 'AND programs.id <> ? '}'
            'AND program_slots.dance_id IN ($placeholders) '
            'GROUP BY program_slots.dance_id',
            variables: [
              if (caller != null) Variable<String>(caller),
              if (currentProgramId != null) Variable<String>(currentProgramId),
              for (final id in chunk) Variable(id),
            ],
          )
          .get();
      for (final r in rows) {
        // NULL: every counted slot of this dance lacks an ordering date, so it
        // sorts with the never-called dances though it still counts as called.
        if (r.read<DateTime?>('last_called') case final date?) {
          lastCalled[r.read<String>('dance_id')] = date;
        }
      }
    }
    // `ids` arrives in title (base) order; keep it as a stable tiebreak.
    final baseOrder = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    final sorted = [...ids]
      ..sort((a, b) {
        final ca = lastCalled[a];
        final cb = lastCalled[b];
        final tie = baseOrder[a]!.compareTo(baseOrder[b]!);
        if (ca == null && cb == null) return tie;
        if (ca == null) return 1;
        if (cb == null) return -1;
        // Default (descending) is most-recent-first; ascending is oldest-first.
        final cmp = descending ? cb.compareTo(ca) : ca.compareTo(cb);
        return cmp != 0 ? cmp : tie;
      });
    return sorted;
  }

  /// Structural search: ids of non-deleted dances containing a figure with
  /// the given canonical [move] id (and, if given, an exact `params[key]`
  /// match — compared as JSON text, so values must be passed pre-encoded,
  /// e.g. `'"partners"'` for a string or `16` for a number). A minimal
  /// building block; the full composable filter-tree compiler is Phase 3.2.
  Future<List<String>> danceIdsWithFigure(
    String move, {
    String? paramKey,
    String? paramJsonValue,
  }) async {
    final query =
        _db.select(_db.danceFigures).join([
          // join-columns: needed — the loop reads readTable(_db.dances).id
          innerJoin(
            _db.dances,
            _db.dances.id.equalsExp(_db.danceFigures.danceId),
          ),
        ])..where(
          _db.danceFigures.move.equals(move) & _db.dances.deletedAt.isNull(),
        );
    final rows = await query.get();
    final ids = <String>{};
    for (final row in rows) {
      if (paramKey == null) {
        ids.add(row.readTable(_db.dances).id);
        continue;
      }
      final params =
          jsonDecode(row.readTable(_db.danceFigures).paramsJson)
              as Map<String, Object?>;
      final actual = params[paramKey];
      final expected = paramJsonValue == null
          ? null
          : jsonDecode(paramJsonValue);
      if (actual == expected) {
        ids.add(row.readTable(_db.dances).id);
      }
    }
    return ids.toList();
  }

  Future<Dance> _toModel(
    DanceRow row, {
    bool includeDeletedAuthors = false,
  }) async {
    // Single-dance hydration reuses the same batched child loaders as
    // [listAll] (each becomes a one-`id` `IN (…)` query), so the two paths
    // stay byte-for-byte consistent in field ordering and decoding.
    final id = row.id;
    final authors = await _authorsForMany([
      id,
    ], includeDeletedChoreographers: includeDeletedAuthors);
    final interpreters = await _interpretersForMany([
      id,
    ], includeDeletedChoreographers: includeDeletedAuthors);
    final tags = await _tagsForMany([id]);
    final links = await _linksForMany([id]);
    final sources = await _sourcesForMany([id]);
    final customFields = await _customFieldsForMany([id]);
    final provenance = await _provenanceForMany([id]);
    return _buildDance(
      row,
      authorIds: authors[id] ?? const [],
      interpreterIds: interpreters[id] ?? const [],
      tagIds: tags[id] ?? const [],
      links: links[id] ?? const [],
      sourceCitations: sources[id] ?? const [],
      customFields: customFields[id] ?? const [],
      provenance: provenance[id],
    );
  }

  /// Assembles a [Dance] from a fetched [DanceRow] and its already-resolved
  /// child collections. Pure (no I/O), so both the single-row [_toModel] and
  /// the batched [listAll] feed it the same way.
  /// Decodes a stored `tunes_json`, or holds it as [UnreadableTunes] when it
  /// cannot be decoded (#1347).
  ///
  /// **Every failure mode here was measured, not read off a doc comment**, and
  /// the surface is wider and differently-typed than the figures one:
  ///
  /// * `[{"a":`  -> `FormatException` (not JSON)
  /// * `{"a":1}` -> `TypeError` (root is not a list)
  /// * `[1,2,3]` -> `TypeError` (element is not a string)
  /// * `[null]`  -> `TypeError` (element is not a string)
  ///
  /// The element failures are **lazy**. `cast<String>()` returns a view, so it
  /// does not throw at the cast — it throws when the list is first iterated,
  /// which was inside `List.unmodifiable(tunes)` in the `Dance` constructor. The
  /// eager `List<String>.from` below is what makes the failure happen here,
  /// inside the try, instead of escaping from the caller's constructor.
  static TunesSource _tunesSourceFor(String storedJson) {
    try {
      return DecodedTunes(List<String>.from(jsonDecode(storedJson) as List));
    } on FormatException {
      return UnreadableTunes(storedJson);
    } on TypeError {
      return UnreadableTunes(storedJson);
    }
  }

  /// Decodes a stored `figures_json`, or holds it as [UnreadableFigures] when
  /// it cannot be decoded at all (#1347).
  ///
  /// This is where a stored transcription becomes a model on the load path, so
  /// it is what stops an unreadable row from taking down every read. Before it,
  /// `getById`/`listAll` raised, which meant `ensureMigrated()` raised at
  /// startup and the app would not open.
  ///
  /// It is **not** the only route from stored text to figures, and reading it as
  /// one is how two sites were missed after the load path landed: the one-time
  /// sweeps in `repositories.dart` decode raw rows themselves, and
  /// [previewImportGapReparse] bypassed [_toModel] for query-count reasons and
  /// kept raising until it was routed through here. Any new caller that reads
  /// `figures_json` directly inherits nothing from this and must come through
  /// it, or restate the whole exception surface below.
  ///
  /// **Both exception types are caught because both are reachable.** The codec's
  /// documentation now says so too — this PR corrected it, having found it
  /// claimed `FormatException` alone. Measured against stored text rather than
  /// inferred:
  ///
  /// * `[{"kind":`  -> FormatException (not JSON)
  /// * `{"a":1}`    -> FormatException (root is not an array)
  /// * `[1,2,3]`    -> FormatException (entry is not an object)
  /// * `[{"move":""}]` -> **ArgumentError** (the `Figure` constructor rejects an
  ///   empty move)
  /// * `[{"move":"swing","params":{"beats":1e999}}]` -> **ArgumentError**
  ///   (`1e999` parses to infinity, which is not a non-negative integer)
  ///
  /// Catching only `FormatException` would leave the last two raising out of
  /// startup — the exact defect this exists to remove, reintroduced by trusting
  /// a doc comment over the code.
  static FigureSource _figureSourceFor(String storedJson) {
    try {
      return DecodedFigures(decodeFigures(storedJson));
    } on FormatException {
      return UnreadableFigures(storedJson);
    } on ArgumentError {
      return UnreadableFigures(storedJson);
    }
  }

  Dance _buildDance(
    DanceRow row, {
    required List<String> authorIds,
    required List<String> interpreterIds,
    required List<String> tagIds,
    required List<DanceLink> links,
    required List<SourceCitation> sourceCitations,
    required List<CustomFieldValue> customFields,
    required model.Provenance? provenance,
  }) {
    return Dance(
      id: row.id,
      title: row.title,
      alternateTitles: alternateTitlesFromColumnText(row.alternateTitles),
      authorIds: authorIds,
      form: row.form,
      formation: Formation(
        row.formationShape,
        detail: row.formationDetail,
        improper: row.formationImproper,
        fieldsJson: _formationFieldsOf(row.formationFieldsJson),
      ),
      progression: row.progression,
      // Tolerant: the editor and importers once accepted unbounded counts, so
      // a stored value may be out of bounds; it must not block loading.
      phraseStructure: PhraseStructure.parseOrStandard(row.phraseStructure).raw,
      figuresSource: _figureSourceFor(row.figuresJson),
      hook: row.hook,
      callingNotes: row.callingNotes,
      walkthrough: row.walkthrough,
      meter: row.meter,
      musicalKey: row.musicalKey,
      barnesReference: row.barnesReference,
      // Tolerant: the constructor reads a value outside 30..300, or one on a
      // dance that is not English, as no tempo rather than failing the load.
      tempo: row.tempo,
      // Tolerant likewise: outside 1..12, or not English, reads as none.
      beatsPerBar: row.beatsPerBar,
      // Tolerant, like the phrase structure: a value this build does not
      // know (a newer build's, or a hand-edited database) reads as the
      // default rather than blocking the load.
      squareKind: SquareKind.fromWireName(row.squareKind) ?? SquareKind.main,
      repeatOrder:
          SquareRepeatOrder.fromWireName(row.repeatOrder) ??
          SquareRepeatOrder.unstated,
      repeatOrderText: row.repeatOrderText,
      newPartner:
          SquareNewPartner.fromWireName(row.newPartner) ??
          SquareNewPartner.unstated,
      newPartnerText: row.newPartnerText,
      singing: row.singing,
      freeForm: row.freeForm,
      status: row.status,
      difficultyLevelId: row.levelId,
      mixedLevel: row.mixedLevel,
      mixer: row.mixer,
      rating: row.rating,
      composedOn: row.composedOn == null
          ? null
          : PartialDate.parse(row.composedOn!),
      interpreterIds: interpreterIds,
      interpretedOn: row.interpretedOn == null
          ? null
          : PartialDate.parse(row.interpretedOn!),
      revisedOn: row.revisedOn == null
          ? null
          : PartialDate.parse(row.revisedOn!),
      tunesSource: _tunesSourceFor(row.tunesJson),
      customFields: customFields,
      tagIds: tagIds,
      links: links,
      sourceCitations: sourceCitations,
      provenance: provenance,
      createdAt: asUtc(row.createdAt),
      updatedAt: asUtc(row.updatedAt),
      deletedAt: asUtcOrNull(row.deletedAt),
    );
  }

  /// Max ids per `IN (…)` clause. Kept well under SQLite's default
  /// `SQLITE_MAX_VARIABLE_NUMBER` (999 on older builds) so a full-collection
  /// load stays correct no matter how large the library grows; the batched
  /// loaders below split their id list into chunks of this size.
  static const int _idChunkSize = 500;

  Iterable<List<String>> _chunkIds(List<String> ids) sync* {
    for (var i = 0; i < ids.length; i += _idChunkSize) {
      final end = i + _idChunkSize;
      yield ids.sublist(i, end > ids.length ? ids.length : end);
    }
  }

  /// First-author-first `dance_id → [choreographerId]` in position order.
  ///
  /// Soft-deleted choreographers are skipped unless
  /// [includeDeletedChoreographers] (only [getById]'s opt-in sets it).
  Future<Map<String, List<String>>> _authorsForMany(
    List<String> ids, {
    bool includeDeletedChoreographers = false,
  }) async {
    if (ids.isEmpty) return const {};
    final byDance = <String, List<String>>{};
    for (final chunk in _chunkIds(ids)) {
      final query = _db.select(_db.danceAuthors)
        ..where((t) => t.danceId.isIn(chunk));
      final rows =
          await (query.join([
                innerJoin(
                  _db.choreographers,
                  _db.choreographers.id.equalsExp(
                        _db.danceAuthors.choreographerId,
                      ) &
                      (includeDeletedChoreographers
                          ? const Constant(true)
                          : _db.choreographers.deletedAt.isNull()),
                ),
              ])..orderBy([
                OrderingTerm(expression: _db.danceAuthors.danceId),
                OrderingTerm(expression: _db.danceAuthors.position),
              ]))
              .get();
      for (final r in rows) {
        final row = r.readTable(_db.danceAuthors);
        (byDance[row.danceId] ??= <String>[]).add(row.choreographerId);
      }
    }
    return byDance;
  }

  /// `dance_id → [choreographerId]` for the interpreters
  /// (`dance_interpreters`), in position order; the same rules as
  /// [_authorsForMany], including skipping soft-deleted choreographers.
  Future<Map<String, List<String>>> _interpretersForMany(
    List<String> ids, {
    bool includeDeletedChoreographers = false,
  }) async {
    if (ids.isEmpty) return const {};
    final t = _db.danceInterpreters;
    final byDance = <String, List<String>>{};
    for (final chunk in _chunkIds(ids)) {
      final query = _db.select(t)..where((r) => r.danceId.isIn(chunk));
      final rows =
          await (query.join([
                innerJoin(
                  _db.choreographers,
                  _db.choreographers.id.equalsExp(t.choreographerId) &
                      (includeDeletedChoreographers
                          ? const Constant(true)
                          : _db.choreographers.deletedAt.isNull()),
                ),
              ])..orderBy([
                OrderingTerm(expression: t.danceId),
                OrderingTerm(expression: t.position),
              ]))
              .get();
      for (final r in rows) {
        final row = r.readTable(t);
        (byDance[row.danceId] ??= <String>[]).add(row.choreographerId);
      }
    }
    return byDance;
  }

  /// `dance_id → [tagId]` in insertion (row) order, matching the un-ordered
  /// per-dance query the single-row path historically used.
  ///
  /// Joined to `tags` and filtered on `tags.deleted_at IS NULL` since schema
  /// v25 (issue #898). The ordinary tombstoning `TagRepository.delete` is the
  /// one soft-deletable kind's delete with **no** referential guard (its
  /// erasing `permanent` branch has carried one since issue #1357): deleting a
  /// tag used to clear its `dance_tags` rows by FK cascade, and a tombstone
  /// fires no cascade, so without this filter every dance would keep reporting
  /// a tag the user deleted. The join rows are deliberately left in place
  /// rather than cleared, so a revived tag comes back with its dances intact.
  Future<Map<String, List<String>>> _tagsForMany(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final byDance = <String, List<String>>{};
    for (final chunk in _chunkIds(ids)) {
      final query = _db.select(_db.danceTags)
        ..where((t) => t.danceId.isIn(chunk));
      final rows =
          await (query.join([
                innerJoin(
                  _db.tags,
                  _db.tags.id.equalsExp(_db.danceTags.tagId) &
                      _db.tags.deletedAt.isNull(),
                ),
              ])..orderBy([
                OrderingTerm(expression: _db.danceTags.danceId),
                OrderingTerm(expression: _db.danceTags.rowId),
              ]))
              .get();
      for (final r in rows) {
        final row = r.readTable(_db.danceTags);
        (byDance[row.danceId] ??= <String>[]).add(row.tagId);
      }
    }
    return byDance;
  }

  /// `dance_id → [DanceLink]` in insertion (row) order.
  Future<Map<String, List<DanceLink>>> _linksForMany(List<String> ids) async {
    if (ids.isEmpty) return const {};
    final byDance = <String, List<DanceLink>>{};
    for (final chunk in _chunkIds(ids)) {
      final rows =
          await (_db.select(_db.danceLinks)
                ..where((t) => t.danceId.isIn(chunk))
                ..orderBy([
                  (t) => OrderingTerm(expression: t.danceId),
                  (t) => OrderingTerm(expression: t.rowId),
                ]))
              .get();
      for (final r in rows) {
        final link = _linkFromRow(r);
        if (link == null) continue;
        (byDance[r.danceId] ??= <DanceLink>[]).add(link);
      }
    }
    return byDance;
  }

  /// Maps a link row to a [DanceLink], returning `null` for a row the domain
  /// invariants reject rather than throwing. A pre-fix purge could leave a
  /// `relatedDance` link whose `target_dance_id` was SET NULL (#466); tolerating
  /// it here means one corrupt row can't fail the whole Collection load
  /// (`listAll`/`getById`). [purgeDeleted]/[hardDelete] and the one-time repair
  /// in `CompendiumRepositories.ensureMigrated` remove such rows for good.
  DanceLink? _linkFromRow(DanceLinkRow r) {
    try {
      return DanceLink(
        id: r.id,
        kind: r.kind,
        url: r.url,
        targetDanceId: r.targetDanceId,
        label: r.label,
        transitive: r.transitive,
      );
    } on ArgumentError {
      return null;
    }
  }

  /// `dance_id → [SourceCitation]` in position order.
  Future<Map<String, List<SourceCitation>>> _sourcesForMany(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return const {};
    final byDance = <String, List<SourceCitation>>{};
    for (final chunk in _chunkIds(ids)) {
      final query = _db.select(_db.danceSources)
        ..where((t) => t.danceId.isIn(chunk));
      final rows =
          await (query.join([
                innerJoin(
                  _db.publishedSources,
                  _db.publishedSources.id.equalsExp(_db.danceSources.sourceId) &
                      _db.publishedSources.deletedAt.isNull(),
                ),
              ])..orderBy([
                OrderingTerm(expression: _db.danceSources.danceId),
                OrderingTerm(expression: _db.danceSources.position),
              ]))
              .get();
      for (final r in rows) {
        final row = r.readTable(_db.danceSources);
        (byDance[row.danceId] ??= <SourceCitation>[]).add(
          SourceCitation(
            sourceId: row.sourceId,
            page: row.page,
            number: row.number,
          ),
        );
      }
    }
    return byDance;
  }

  /// `dance_id → [CustomFieldValue]` in insertion (row) order, decoded against
  /// each value's field definition (inner-joined, so a value whose def is gone
  /// is dropped — exactly as the single-row path did).
  Future<Map<String, List<CustomFieldValue>>> _customFieldsForMany(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return const {};
    final byDance = <String, List<CustomFieldValue>>{};
    for (final chunk in _chunkIds(ids)) {
      final query = _db.select(_db.customFieldValues)
        ..where((t) => t.danceId.isIn(chunk));
      final joined =
          query.join([
            innerJoin(
              _db.customFieldDefs,
              _db.customFieldDefs.id.equalsExp(_db.customFieldValues.fieldId) &
                  _db.customFieldDefs.deletedAt.isNull(),
            ),
          ])..orderBy([
            OrderingTerm(expression: _db.customFieldValues.danceId),
            OrderingTerm(expression: _db.customFieldValues.rowId),
          ]);
      final rows = await joined.get();
      for (final r in rows) {
        final value = r.readTable(_db.customFieldValues);
        final def = r.readTable(_db.customFieldDefs);
        (byDance[value.danceId] ??= <CustomFieldValue>[]).add(
          decodeCustomFieldValue(
            fieldId: value.fieldId,
            type: def.type,
            valueText: value.valueText,
            valueNum: value.valueNum,
          ),
        );
      }
    }
    return byDance;
  }

  /// `dance_id → Provenance` (at most one row per dance).
  Future<Map<String, model.Provenance>> _provenanceForMany(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return const {};
    final byDance = <String, model.Provenance>{};
    for (final chunk in _chunkIds(ids)) {
      final rows = await (_db.select(
        _db.provenance,
      )..where((t) => t.danceId.isIn(chunk))).get();
      for (final r in rows) {
        byDance[r.danceId] = model.Provenance(
          source: r.source,
          externalId: r.externalId,
          importedAt: asUtc(r.importedAt),
          permission: r.permission,
          license: r.license,
          sourceVersion: r.sourceVersion,
        );
      }
    }
    return byDance;
  }
}

/// A single dance's dry-run result for the #417 re-parse flow: how many of its
/// import-gap custom figures would be upgraded to structured moves, and which
/// lines read as [headings] (ADR-014 §7). Produced by
/// [DanceRepository.previewImportGapReparse]; UI shows these before the user
/// confirms the (opt-in, non-destructive) apply.
class CustomReparsePreview {
  const CustomReparsePreview({
    required this.danceId,
    required this.title,
    required this.upgradeCount,
    this.headings = const [],
  });

  final String danceId;
  final String title;
  final int upgradeCount;
  final List<HeadingOffer> headings;
}

/// A stored `dances.formation_fields_json`, or null when it is not a JSON object,
/// which nothing here writes: the shape then speaks for the formation.
String? _formationFieldsOf(String? stored) {
  if (stored == null) return null;
  try {
    return jsonDecode(stored) is Map ? stored : null;
  } on FormatException {
    // diagnostics: silent — only a damaged row holds one, and its dance still
    // reads by its shape.
    return null;
  }
}
