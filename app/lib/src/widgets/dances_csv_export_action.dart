import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/repositories_scope.dart';
import '../data/user_figures_scope.dart';
import '../export/csv_export.dart';
import '../export/dances_csv.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'export_guard.dart';

/// Whether a dances CSV export is loading and building its rows. One runs at a
/// time: a second tap while the rows are built is ignored.
bool _exportInFlight = false;

/// Exports dances as a CSV spreadsheet (#2332) and asks how to deliver it.
///
/// [danceIds] are the dances to export, as the Collection's selection holds
/// them, including any the current search hides; `null` exports every dance in
/// the collection (Settings ▸ General ▸ Backup & restore). Deleted dances are
/// never exported.
///
/// Everything read from [context] (repositories, dialects, the renderer that
/// knows the user's own figures, and [origin]) is resolved before the first
/// await. [origin] anchors the share sheet (iPad and macOS need one); without
/// it the sheet anchors to the centre of the screen, as the dance screen's
/// compact menu does. Loading
/// and building run under [guardExport], and delivery under the
/// [CsvExportDelivery]'s own guards, so every failure is logged and shown.
///
/// The rows are built in slices ([buildDancesCsvRowsInSlices]) so the app
/// keeps drawing, and encoded on a worker isolate. If that takes longer than
/// [progressDelay], a progress dialog that cannot be dismissed covers the
/// screen until the rows are ready; it closes before the Save or Share choice.
/// While one export is building its rows, another call returns at once
/// without exporting.
/// [buildSlice] is [buildDancesCsvRowsInSlices]'s `slice`.
Future<void> exportDancesCsv(
  BuildContext context, {
  Iterable<String>? danceIds,
  CsvExportDelivery delivery = const CsvExportDelivery(),
  Rect? origin,
  required String source,
  DateTime Function() now = DateTime.now,
  @visibleForTesting Duration progressDelay = const Duration(milliseconds: 300),
  @visibleForTesting Duration buildSlice = dancesCsvBuildSlice,
}) async {
  if (_exportInFlight) return;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final repos = RepositoriesScope.of(context);
  final dialects =
      ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults;
  final renderer = UserFiguresScope.rendererOf(context);
  final canonicalize = CanonicalDiscouragedTermsScope.of(context);
  final ids = danceIds?.toList();
  final size = MediaQuery.sizeOf(context);
  final anchor =
      origin ??
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 1,
        height: 1,
      );

  final navigator = Navigator.of(context, rootNavigator: true);
  final animationStyle = AppMotion.styleFor(context);
  final progressLabel = l10n.exportCsvInProgress;

  _exportInFlight = true;
  // Released once the rows are encoded: from there the choice dialog and the
  // save or share sheet are modal, and a delivery that never completes must
  // not disable the export for the rest of the run.
  var released = false;
  void release() {
    if (released) return;
    released = true;
    _exportInFlight = false;
  }

  Route<void>? progress;
  final showProgress = Timer(progressDelay, () {
    if (!navigator.mounted) return;
    final route = DialogRoute<void>(
      context: navigator.context,
      barrierDismissible: false,
      animationStyle: animationStyle,
      builder: (_) => _DancesCsvProgressDialog(label: progressLabel),
    );
    progress = route;
    unawaited(navigator.push(route));
  });
  void closeProgress() {
    showProgress.cancel();
    final route = progress;
    progress = null;
    if (route != null && route.isActive) navigator.removeRoute(route);
  }

  try {
    await guardExport(messenger, l10n.exportCsvError, () async {
      final String csv;
      try {
        final dances = ids == null
            ? await repos.dances.listAll()
            : await repos.dances.getByIds(ids);
        final lookups = await DancesCsvLookups.load(repos);
        final rows = await buildDancesCsvRowsInSlices(
          dances,
          l10n: l10n,
          dialects: dialects,
          renderer: renderer,
          canonicalizeDiscouragedTerms: canonicalize,
          lookups: lookups,
          slice: buildSlice,
        );
        csv = await encodeCsvOffUiIsolate(rows);
      } finally {
        closeProgress();
        release();
      }
      if (!context.mounted) return;
      await delivery.deliver(
        context,
        csv: csv,
        fileName: dancesCsvFileName(l10n.csvDancesFileStem, now()),
        subject: l10n.csvDancesFileStem,
        sharePositionOrigin: anchor,
        source: source,
      );
    }, source: source);
  } finally {
    closeProgress();
    release();
  }
}

/// The modal shown while a dances CSV is built (audit E1-08): an
/// indeterminate bar and [label], announced to screen readers. Its owner,
/// [exportDancesCsv], closes it; the barrier and Back do not.
class _DancesCsvProgressDialog extends StatelessWidget {
  const _DancesCsvProgressDialog({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: AlertDialog(
      key: const ValueKey('dances-csv-export-progress'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: AppSpacing.md),
          Semantics(liveRegion: true, child: Text(label)),
        ],
      ),
    ),
  );
}
