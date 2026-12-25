import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/app_snack_bar_action.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('runs once, closes the snackbar as an action, and is laid out '
      'as Material lays out its own', (tester) async {
    var runs = 0;
    SnackBarClosedReason? closed;
    Future<Rect> show(SnackBarAction action) async {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light,
          home: const Scaffold(body: Text('Page')),
        ),
      );
      closed = null;
      ScaffoldMessenger.of(tester.element(find.text('Page')))
          .showSnackBar(SnackBar(content: const Text('Gone'), action: action))
          .closed
          .then((reason) => closed = reason);
      await tester.pumpAndSettle();
      return tester.getRect(find.byType(TextButton));
    }

    final material = await show(
      SnackBarAction(label: 'Undo', onPressed: () {}),
    );
    final own = await show(
      AppSnackBarAction(label: 'Undo', onPressed: () => runs++),
    );
    expect(own, material);

    final button = find.byType(TextButton);
    final color = AppTheme.light.colorScheme.inversePrimary;
    Color? label() => tester
        .renderObject<RenderParagraph>(find.text('Undo'))
        .text
        .style!
        .color;
    expect(label(), color);

    await tester.tap(button);
    await tester.tap(button, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(label(), color, reason: 'not dimmed while it leaves');
    await tester.pumpAndSettle();
    expect(runs, 1);
    expect(closed, SnackBarClosedReason.action);
    expect(find.text('Gone'), findsNothing);
  });
}
