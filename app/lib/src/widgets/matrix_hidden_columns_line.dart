import 'package:compendium_core/compendium_core.dart' show ProgramMatrix;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../screens/settings/matrix_column_editor_screen.dart';
import 'setting_link_line.dart';

/// Says that hiding a matrix column reaches this view only, and opens the
/// editor that changes the columns for every program (#3128). Nothing while
/// no column of [matrix] is hidden.
///
/// It opens the editor itself, not Settings, so one Back returns here, where
/// the matrix already shows the change.
class MatrixHiddenColumnsLine extends StatelessWidget {
  const MatrixHiddenColumnsLine({
    super.key,
    required this.matrix,
    required this.hiddenColumns,
  });

  final ProgramMatrix matrix;

  /// The column ids the caller hid, which may name columns [matrix] no longer
  /// has; those are not counted.
  final Set<String> hiddenColumns;

  @override
  Widget build(BuildContext context) {
    final hidden = matrix.columns
        .where((column) => hiddenColumns.contains(column.moveId))
        .length;
    if (hidden == 0) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    // At the largest text on a phone the line would take most of the page, so
    // past this share of the window it scrolls and the matrix keeps its room.
    return ConstrainedBox(
      key: const ValueKey('matrix-hidden-columns-line'),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.3,
      ),
      child: SingleChildScrollView(
        child: SettingLinkLine(
          text: l10n.programsMatrixHiddenColumns(hidden),
          linkLabel: l10n.programsMatrixChangeColumns,
          linkKey: const ValueKey('matrix-change-columns'),
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => const MatrixColumnEditorScreen(),
            ),
          ),
        ),
      ),
    );
  }
}
