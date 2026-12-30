import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The Move box of the open figure row.
final Finder openMoveBox = find.byWidgetPredicate(
  (widget) => switch (widget.key) {
    ValueKey<String>(:final value) => _moveBoxKey.hasMatch(value),
    _ => false,
  },
  description: 'the open Move box',
);

final RegExp _moveBoxKey = RegExp(r'^figure-\d+-move-input$');

/// Chooses **Add figure**, through its menu where it has one, in the list whose
/// Add button's key starts with [keyPrefix], and returns the Move box of the
/// empty row it added.
Future<Finder> addEmptyFigure(
  WidgetTester tester, {
  String keyPrefix = 'figure',
}) async {
  final add = find.byKey(ValueKey('$keyPrefix-add'));
  await tester.ensureVisible(add);
  await tester.pumpAndSettle();
  await tester.tap(add);
  await tester.pumpAndSettle();
  final item = find.byKey(ValueKey('$keyPrefix-add-figure'));
  if (item.evaluate().isNotEmpty) {
    await tester.tap(item);
    await tester.pumpAndSettle();
  }
  expect(openMoveBox, findsOneWidget);
  expect(tester.widget<TextField>(openMoveBox).controller!.text, isEmpty);
  return openMoveBox;
}

/// Adds [line] as a caller types it: **Add figure**, the line in the new row's
/// Move box, Enter.
Future<void> typeNewFigure(
  WidgetTester tester,
  String line, {
  String keyPrefix = 'figure',
}) async {
  final box = await addEmptyFigure(tester, keyPrefix: keyPrefix);
  await tester.enterText(box, line);
  await tester.pumpAndSettle();
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}
