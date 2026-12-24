import 'package:compendium_core/compendium_core.dart' show ProgramMatrix;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../screens/settings/matrix_column_editor_screen.dart';
import 'setting_link_line.dart';

/// A matrix [table] and, above it while a column of [matrix] is hidden, a line
/// saying that hiding reaches this view only, with a button to the editor that
/// changes the columns for every program (#3128).
///
/// The button opens the editor itself, not Settings, so one Back returns here,
/// where the matrix already shows the change.
class MatrixWithHiddenColumnsLine extends StatefulWidget {
  const MatrixWithHiddenColumnsLine({
    super.key,
    required this.matrix,
    required this.hiddenColumns,
    required this.table,
  });

  final ProgramMatrix matrix;

  /// The column ids the caller hid, which may name columns [matrix] no longer
  /// has; those are not counted.
  final Set<String> hiddenColumns;

  final Widget table;

  /// The most of the space the line may take from the table. At large text on
  /// a phone it would take nearly all of it, so past this it scrolls.
  static const double _maxShare = 0.4;

  @override
  State<MatrixWithHiddenColumnsLine> createState() =>
      _MatrixWithHiddenColumnsLineState();
}

class _MatrixWithHiddenColumnsLineState
    extends State<MatrixWithHiddenColumnsLine> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hidden = widget.matrix.columns
        .where((column) => widget.hiddenColumns.contains(column.moveId))
        .length;
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Always a child, so the table keeps its place, and its scroll
          // position, as the line comes and goes.
          if (hidden == 0)
            const SizedBox.shrink()
          else
            _line(
              context,
              hidden,
              constraints.maxHeight * MatrixWithHiddenColumnsLine._maxShare,
            ),
          Expanded(child: widget.table),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, int hidden, double maxHeight) {
    final l10n = AppLocalizations.of(context);
    return ConstrainedBox(
      key: const ValueKey('matrix-hidden-columns-line'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Scrollbar(
        controller: _scroll,
        // Says there is more, the button included, when the line is cut.
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scroll,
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
      ),
    );
  }
}
