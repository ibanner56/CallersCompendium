import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens the dance editor's folded setup panel (Credits, formation and
/// music), so its fields are on stage and hittable, and then the Phrase
/// structure panel folded inside it ([openDanceEditorPhraseStructure]),
/// unless [phraseStructure] is false. Does nothing when it is already open,
/// or while a dialog (such as the draft-restore prompt) covers the editor,
/// where a tap would land on the dialog's barrier instead.
Future<void> openDanceEditorSetup(
  WidgetTester tester, {
  bool phraseStructure = true,
}) async {
  await _openSetupPanel(tester);
  if (phraseStructure) await openDanceEditorPhraseStructure(tester);
}

/// Opens the Phrase structure panel inside the dance editor's setup panel,
/// so its fields (the phrase rows or named phrases, the Meter and the
/// phrase structure's text) are on stage and hittable. Does nothing when it
/// is already open, when the setup panel is folded, or while a dialog covers
/// the editor.
Future<void> openDanceEditorPhraseStructure(WidgetTester tester) async {
  if (find.byType(Dialog).evaluate().isNotEmpty) return;
  // The Meter is in the panel for every form, free form included, so it is
  // on stage exactly when the panel is open.
  if (find.byKey(const ValueKey('meter-field')).evaluate().isNotEmpty) return;
  final summary = find.byKey(const ValueKey('phrase-structure-summary'));
  if (summary.evaluate().isEmpty) return;
  if (summary.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(summary);
    // The jump is laid out in the next frame, which the tap's offset needs.
    await tester.pump();
  }
  await tester.tap(summary);
  await tester.pumpAndSettle();
}

Future<void> _openSetupPanel(WidgetTester tester) async {
  if (find.byType(Dialog).evaluate().isNotEmpty) return;
  final summary = find.byKey(const ValueKey('setup-summary'));
  if (summary.evaluate().isEmpty) return;
  // Scrolled to only when off screen: scrolling it to the top would move
  // what is above it (the custom-number message) out of view.
  if (summary.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(summary);
  }
  await tester.tap(summary);
  await tester.pumpAndSettle();
}
