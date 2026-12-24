import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/recently_deleted_screen.dart';
import 'package:compendium_app/src/widgets/text_action_tile.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/test_repositories.dart';

/// Rows that end in a labelled button keep room for their text in every
/// language and text size.
void main() {
  const title = 'The Reunion';
  final locales = AppLocalizations.supportedLocales;

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    required double width,
    required double scale,
    Locale locale = const Locale('en'),
  }) async {
    await loadBundledFonts(tester);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = Size(width, 740);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectRoomForText(WidgetTester tester, Key button) {
    expect(tester.takeException(), isNull);
    final width = tester.view.physicalSize.width;
    expect(
      tester.getSize(find.text(title)).width,
      greaterThanOrEqualTo(TextActionTile.minTextWidthPerTextScale),
    );
    final rect = tester.getRect(find.byKey(button));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(width));
  }

  for (final locale in locales) {
    for (final scale in [1.0, 1.3, 2.0, 2.5, 3.12]) {
      testWidgets('a recently deleted row in $locale at ${scale}x', (
        tester,
      ) async {
        final repos = openTestRepositories();
        final now = DateTime.utc(2026);
        await repos.dances.create(
          Dance(id: 'd', title: title, createdAt: now, updatedAt: now),
        );
        await repos.dances.softDelete('d', at: now);
        for (final width in [320.0, 360.0]) {
          await pump(
            tester,
            RepositoriesScope(
              repositories: repos,
              child: RecentlyDeletedScreen.dances(),
            ),
            width: width,
            scale: scale,
            locale: locale,
          );
          expectRoomForText(tester, const ValueKey('restore-d'));
          final delete = find.byKey(const ValueKey('permanent-delete-d'));
          expect(tester.getRect(delete).right, lessThanOrEqualTo(width));
        }
      });

      testWidgets('the Settings buttons in $locale at ${scale}x', (
        tester,
      ) async {
        final l10n = lookupAppLocalizations(locale);
        for (final width in [320.0, 360.0]) {
          for (final label in [l10n.commonCancel, l10n.backupFileClearAction]) {
            await pump(
              tester,
              Scaffold(
                body: TextActionTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text(title),
                  label: label,
                  buttonKey: const ValueKey('button'),
                  onPressed: () {},
                ),
              ),
              width: width,
              scale: scale,
              locale: locale,
            );
            expectRoomForText(tester, const ValueKey('button'));
          }
        }
      });
    }
  }

  testWidgets('on a phone at normal text size the button stays on the row', (
    tester,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: TextActionTile(
          title: const Text(title),
          label: 'Restore',
          buttonKey: const ValueKey('button'),
          onPressed: () {},
          iconAction: IconButton(
            onPressed: () {},
            icon: const Icon(Icons.delete_forever_outlined),
          ),
        ),
      ),
      width: 360,
      scale: 1,
    );
    expect(tester.widget<ListTile>(find.byType(ListTile)).trailing, isNotNull);
  });
}
