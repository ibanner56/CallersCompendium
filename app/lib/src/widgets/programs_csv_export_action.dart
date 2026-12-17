import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/repositories_scope.dart';
import '../data/show_program_pay_scope.dart';
import '../export/csv_export.dart';
import '../export/programs_csv.dart';
import '../export/programs_csv_export_dialog.dart';
import 'export_guard.dart';

/// The programs CSV export that is loading its programs, or encoding its
/// file. One runs at a time: a second activation then is ignored, as for the
/// dances CSV export (`exportDancesCsv`).
Object? _exportInFlight;

/// Exports programs as a CSV spreadsheet (#2333) and asks how to deliver it.
///
/// [programIds] are the programs in the Programs list's current view, in its
/// order: archived programs are among them only while **Show archived** is on.
/// Deleted programs are never exported, nor is one deleted while the export
/// loads.
///
/// The programs, their dances and the venues are loaded once. The dialog
/// ([showProgramsCsvExportDialog], or [choicePicker] in tests) summarises that
/// snapshot, and once it closes the file is built from the same snapshot and
/// the user's choice (#3075), so the summary describes the file delivered.
///
/// While **Show pay** is on ([ShowProgramPayScope], #2355) the dialog's
/// **Include pay in this file** checkbox decides the pay columns of this file
/// only; Show pay itself is never changed. While it is off the file has no
/// pay columns and the dialog says why (maintainer decision on #2333).
///
/// Everything read from [context] is resolved before the first await, as in
/// `exportDancesCsv`; the share sheet anchors to [origin], or to the centre of
/// the screen without one. Loading, building and encoding run under
/// [guardExport], and delivery under the [CsvExportDelivery]'s own guards
/// ([CsvExportDelivery.deliverChosen]).
///
/// While one export is loading its programs, another call returns at once
/// without exporting. The guard is released once they are loaded, or when
/// loading fails, before the dialog: the dialog and the save or share sheet
/// that follow are modal, and a delivery that never completes must not
/// disable the export for the rest of the run. It is taken again while the
/// chosen file is encoded, if no other export holds it by then.
Future<void> exportProgramsCsv(
  BuildContext context, {
  required List<String> programIds,
  CsvExportDelivery delivery = const CsvExportDelivery(),
  ProgramsCsvChoicePicker? choicePicker,
  Rect? origin,
  required String source,
  DateTime Function() now = DateTime.now,
}) async {
  if (_exportInFlight != null) return;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final repos = RepositoriesScope.of(context);
  final showPay = ShowProgramPayScope.of(context);
  final size = MediaQuery.sizeOf(context);
  final anchor =
      origin ??
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 1,
        height: 1,
      );

  final token = Object();
  _exportInFlight = token;
  void release() {
    if (identical(_exportInFlight, token)) _exportInFlight = null;
  }

  try {
    await guardExport(messenger, l10n.exportCsvError, () async {
      final _ProgramsSnapshot snapshot;
      try {
        snapshot = await _loadSnapshot(repos, programIds);
      } finally {
        release();
      }
      if (!context.mounted) return;
      final picked = await (choicePicker ?? showProgramsCsvExportDialog)(
        context,
        summary: ProgramsCsvSummary.of(snapshot.programs),
        showPay: showPay,
      );
      if (picked == null || !context.mounted) return;

      final String csv;
      _exportInFlight ??= token;
      try {
        csv = await encodeCsvOffUiIsolate(
          buildProgramsCsvRows(
            snapshot.programs,
            l10n: l10n,
            danceFor: (id) => snapshot.dances[id],
            venuesById: snapshot.venues,
            includePay: showPay && picked.includePay,
          ),
        );
      } finally {
        release();
      }
      if (!context.mounted) return;
      await delivery.deliverChosen(
        context,
        picked.delivery,
        csv: csv,
        fileName: programsCsvFileName(l10n.csvProgramsFileStem, now()),
        subject: l10n.csvProgramsFileStem,
        sharePositionOrigin: anchor,
        source: source,
      );
    }, source: source);
  } finally {
    release();
  }
}

/// The programs a CSV export writes, in the order asked for, with the dances
/// and venues their rows name: what the dialog summarises and the file is
/// built from.
typedef _ProgramsSnapshot = ({
  List<Program> programs,
  Map<String, Dance> dances,
  Map<String, Venue> venues,
});

/// Loads [programIds] in that order, skipping any no longer there, with the
/// dances (deleted ones included) and venues their rows name.
Future<_ProgramsSnapshot> _loadSnapshot(
  CompendiumRepositories repos,
  List<String> programIds,
) async {
  final byId = {
    for (final p in await repos.programs.getByIds(programIds)) p.id: p,
  };
  final programs = [for (final id in programIds) ?byId[id]];
  final danceIds = {
    for (final program in programs)
      for (final slot in program.slots) ?slot.danceId,
  };
  final dances = {
    for (final d in await repos.dances.getByIds(danceIds, includeDeleted: true))
      d.id: d,
  };
  final venues = {for (final v in await repos.venues.listAll()) v.id: v};
  return (programs: programs, dances: dances, venues: venues);
}
