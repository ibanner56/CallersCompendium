import 'dart:math' as math;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/recently_deleted_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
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
        theme: AppTheme.light,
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

  void expectRoomForText(WidgetTester tester, Key button, double scale) {
    expect(tester.takeException(), isNull);
    final width = tester.view.physicalSize.width;
    expect(
      tester.getSize(find.text(title)).width,
      // A literal, not the widget's own constant: a weaker constant must fail.
      // Never more than a whole row has beside its padding and leading icon.
      greaterThanOrEqualTo(math.min(96 * scale, width - 80)),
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
          expectRoomForText(tester, const ValueKey('restore-d'), scale);
          final delete = find.byKey(const ValueKey('permanent-delete-d'));
          expect(tester.getRect(delete).right, lessThanOrEqualTo(width));
        }
      });

      testWidgets('the other labels in $locale at ${scale}x', (tester) async {
        final l10n = lookupAppLocalizations(locale);
        for (final width in [320.0, 360.0]) {
          for (final (label, filled) in [
            (l10n.commonCancel, false),
            (l10n.backupFileClearAction, false),
            (l10n.commonRemove, false),
            (l10n.settingsSyncConnectTitle, true),
          ]) {
            await pump(
              tester,
              Scaffold(
                body: TextActionTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text(title),
                  label: label,
                  filled: filled,
                  buttonKey: const ValueKey('button'),
                  onPressed: () {},
                ),
              ),
              width: width,
              scale: scale,
              locale: locale,
            );
            expectRoomForText(tester, const ValueKey('button'), scale);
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

  testWidgets('the button keeps keyboard focus when the layout changes', (
    tester,
  ) async {
    Widget home() => Scaffold(
      body: TextActionTile(
        title: const Text(title),
        label: 'Wiederherstellen',
        buttonKey: const ValueKey('button'),
        onPressed: () {},
      ),
    );
    bool stacked() =>
        tester.widget<ListTile>(find.byType(ListTile)).trailing == null;
    await pump(tester, home(), width: 700, scale: 1);
    expect(stacked(), isFalse);
    final focus = Focus.of(tester.element(find.text('Wiederherstellen')));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);

    await pump(tester, home(), width: 320, scale: 2);
    expect(stacked(), isTrue);
    expect(
      Focus.of(tester.element(find.text('Wiederherstellen'))).hasPrimaryFocus,
      isTrue,
    );
  });
}
