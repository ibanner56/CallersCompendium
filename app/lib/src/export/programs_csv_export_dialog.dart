import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_motion.dart';
import 'csv_export.dart';
import 'programs_csv.dart';
import 'share_file.dart';

/// What the user chose in the programs CSV export dialog (#3075): how to
/// deliver the file, and whether this one file has pay columns.
class ProgramsCsvExportChoice {
  const ProgramsCsvExportChoice(this.delivery, {required this.includePay});

  final CsvExportChoice delivery;

  /// Whether to include the pay columns in this file. Applies to this export
  /// only: it never changes **Show pay**, and it is `false` whenever Show pay
  /// is off.
  final bool includePay;
}

/// Opens the programs CSV export dialog. A test seam with the shape of
/// [showProgramsCsvExportDialog].
typedef ProgramsCsvChoicePicker =
    Future<ProgramsCsvExportChoice?> Function(
      BuildContext context, {
      required ProgramsCsvSummary summary,
      required bool showPay,
    });

/// Shows the programs CSV export dialog (#3075): what the file will hold, then
/// **Save**, **Share** and **Cancel**; where the share sheet cannot carry
/// files ([isBundleShareUnsupported]), one **Save…** and **Cancel** (#3122). Dismissing it returns `null`,
/// which the caller treats as Cancel.
///
/// [summary] counts the programs, how many are archived and how many have pay
/// recorded; the dialog never shows an amount. The notes column is always in
/// the file, and the dialog says so.
///
/// While [showPay] is on, an **Include pay in this file** checkbox, ticked by
/// default, decides the pay columns for this file only. While it is off the
/// dialog says pay is hidden in Settings and so left out, as before, and the
/// result's [ProgramsCsvExportChoice.includePay] is always `false`.
Future<ProgramsCsvExportChoice?> showProgramsCsvExportDialog(
  BuildContext context, {
  required ProgramsCsvSummary summary,
  required bool showPay,
}) => showDialog<ProgramsCsvExportChoice>(
  context: context,
  builder: (context) =>
      _ProgramsCsvExportDialog(summary: summary, showPay: showPay),
  animationStyle: AppMotion.styleFor(context),
);

class _ProgramsCsvExportDialog extends StatefulWidget {
  const _ProgramsCsvExportDialog({
    required this.summary,
    required this.showPay,
  });

  final ProgramsCsvSummary summary;
  final bool showPay;

  @override
  State<_ProgramsCsvExportDialog> createState() =>
      _ProgramsCsvExportDialogState();
}

class _ProgramsCsvExportDialogState extends State<_ProgramsCsvExportDialog> {
  // Ticked on every open: the choice is never remembered (#3075).
  bool _includePay = true;

  void _pop(CsvExportChoice delivery) => Navigator.of(context).pop(
    ProgramsCsvExportChoice(
      delivery,
      includePay: widget.showPay && _includePay,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = widget.summary;
    return AlertDialog(
      title: Text(l10n.exportCsvDialogTitle),
      // Scrolls at large text sizes on a phone, so the actions stay reachable.
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.exportCsvDialogMessage),
          const SizedBox(height: 12),
          Text(
            l10n.exportProgramsCsvSummaryPrograms(summary.programs),
            key: const ValueKey('programs-csv-summary-count'),
          ),
          Text(
            l10n.exportProgramsCsvSummaryArchived(summary.archived),
            key: const ValueKey('programs-csv-summary-archived'),
          ),
          Text(
            l10n.exportProgramsCsvSummaryNotes,
            key: const ValueKey('programs-csv-summary-notes'),
          ),
          const SizedBox(height: 4),
          if (widget.showPay)
            CheckboxListTile(
              key: const ValueKey('programs-csv-include-pay'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _includePay,
              onChanged: (value) => setState(() => _includePay = value!),
              title: Text(l10n.exportProgramsCsvIncludePay),
              subtitle: Text(
                l10n.exportProgramsCsvPayRecorded(summary.withPay),
                key: const ValueKey('programs-csv-summary-pay'),
              ),
            )
          else ...[
            const SizedBox(height: 8),
            Text(
              l10n.exportCsvPayHiddenNotice,
              key: const ValueKey('csv-export-notice'),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const ValueKey('csv-export-save'),
          onPressed: () => _pop(CsvExportChoice.save),
          child: Text(
            isBundleShareUnsupported()
                ? l10n.exportSaveEllipsis
                : l10n.exportJsonSave,
          ),
        ),
        // Linux's share sheet cannot carry files: Share would save
        // through the same dialog as Save, so it is left out (#3122).
        if (!isBundleShareUnsupported())
          TextButton(
            key: const ValueKey('csv-export-share'),
            onPressed: () => _pop(CsvExportChoice.share),
            child: Text(l10n.exportJsonShare),
          ),
        TextButton(
          key: const ValueKey('csv-export-cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.exportJsonCancel),
        ),
      ],
    );
  }
}
