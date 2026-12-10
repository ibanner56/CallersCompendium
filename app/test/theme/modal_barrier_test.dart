import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/theme/app_theme.dart';

import '../support/l10n_harness.dart';

/// The colour the open modal route dims the page with.
Color? _barrierColor(WidgetTester tester) {
  final barriers = tester
      .widgetList<ModalBarrier>(find.byType(ModalBarrier))
      .where((b) => b.color != null && b.color!.a > 0)
      .toList();
  expect(barriers, hasLength(1), reason: 'one tinted barrier, the modal');
  return barriers.single.color;
}

void main() {
  // material_ui dims behind dialogs and modal sheets with the scheme's scrim at
  // 32%; the app keeps the 54% black it had under Flutter's own Material
  // library (#2702), in every built-in theme and in a custom one whose scrim
  // colour is not black.
  final themes = <(String, ThemeData)>[
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
    ('high contrast', AppTheme.highContrast),
    (
      'custom with a red scrim',
      AppTheme.fromScheme(
        ColorScheme.fromSeed(
          seedColor: const Color(0xFF3366CC),
        ).copyWith(scrim: const Color(0xFFFF0000)),
      ),
    ),
  ];

  final opens = <(String, void Function(BuildContext))>[
    (
      'a dialog',
      (context) => showDialog<void>(
        context: context,
        builder: (_) => const AlertDialog(content: Text('Dialog')),
      ),
    ),
    (
      'the date picker',
      (context) => showDatePicker(
        context: context,
        initialDate: DateTime(2026, 6, 15),
        firstDate: DateTime(2026),
        lastDate: DateTime(2027),
      ),
    ),
    (
      'a modal bottom sheet',
      (context) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => const SizedBox(height: 200, child: Text('Sheet')),
      ),
    ),
  ];

  for (final (themeName, theme) in themes) {
    for (final (what, open) in opens) {
      testWidgets('$what dims with 54% black in the $themeName theme', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: testSupportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => open(context),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(_barrierColor(tester), Colors.black54);
      });
    }
  }
}
