import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Taps a dance-detail secondary action (`duplicate-dance`, `reimport-dance`,
/// `delete-dance`) by its key, opening the `dance-actions-overflow` menu first.
///
/// On every width these actions live in the overflow menu, so a test that
/// taps them must open it; the menu entries carry the same keys the old icon
/// buttons did.
Future<void> tapDanceOverflowAction(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(const ValueKey('dance-actions-overflow')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(key)).last);
  await tester.pumpAndSettle();
}

/// Opens the dance-detail Links section, which starts collapsed: its rows are
/// not built until it is expanded.
Future<void> expandDanceLinks(WidgetTester tester) async {
  final header = find.byKey(const ValueKey('dance-links-section'));
  await tester.ensureVisible(header);
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(of: header, matching: find.byType(ListTile)).first,
  );
  await tester.pumpAndSettle();
}
