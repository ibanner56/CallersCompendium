import 'package:compendium_app/src/editor/figure_draft.dart';
import 'package:compendium_app/src/widgets/borrowed_figures_scope.dart';
import 'package:compendium_app/src/widgets/figure_list_editor.dart';
import 'package:compendium_app/src/widgets/lingo_text_editing_controller.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

/// ADR-010 §4.2: a row's note field reads figure words with the dance's own
/// (entry) taxonomy, not the wider one rows are resolved with. That holds for
/// a field that is already open when the dance's type changes, not only for
/// one built afresh.
void main() {
  testWidgets('an open note keeps reading with the entry taxonomy after the '
      'dance changes type', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final drafts = <FigureDraft>[
      FigureDraft(
        move: 'swing',
        params: {'who': 'partners', 'beats': 8},
        note: 'then siding',
      ),
    ];
    var form = DanceForm.ecd;
    late StateSetter setForm;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) {
                setForm = setState;
                return BorrowedFiguresScope(
                  danceForm: form,
                  entryTaxonomy: shippedTaxonomies.forForm(form),
                  child: FigureListEditor(
                    drafts: drafts,
                    taxonomy: shippedCounterparts.figureTaxonomy(form),
                    phraseStructure: PhraseStructure.standard,
                    dialect: Dialect.larksRobins,
                    onChanged: () => setState(() {}),
                    onAdd: () {},
                    onDelete: (_) {},
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('figure-0-summary')));
    await tester.pumpAndSettle();

    LingoTextEditingController noteController() =>
        tester
                .widget<TextField>(find.byKey(const ValueKey('figure-0-note')))
                .controller!
            as LingoTextEditingController;

    expect(noteController().taxonomy, shippedTaxonomies.forForm(DanceForm.ecd));

    setForm(() => form = DanceForm.contra);
    await tester.pumpAndSettle();

    // Contra's own taxonomy: an English figure's words ("siding") are not
    // marked as figure words in a contra dance's note.
    final contra = shippedTaxonomies.forForm(DanceForm.contra);
    expect(noteController().taxonomy, same(contra));
    expect(contra.moves.containsKey('ecd_siding'), isFalse);
  });
}
