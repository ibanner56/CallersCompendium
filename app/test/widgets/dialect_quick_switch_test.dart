import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/dialect_library_controller.dart';
import 'package:compendium_app/src/data/dialect_library_scope.dart';
import 'package:compendium_app/src/widgets/dialect_quick_switch.dart';
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/theme/app_theme.dart';

import '../support/test_repositories.dart';
import '../support/l10n_harness.dart';

/// Renders the active dialect's name through [ActiveDialectScope] — the live
/// path every screen uses — so the test can assert the switch propagates.
class _ActiveDialectLabel extends StatelessWidget {
  const _ActiveDialectLabel();

  @override
  Widget build(BuildContext context) => Text(
    'active: ${ActiveDialectScope.of(context).forForm(DanceForm.contra).name}',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (locale, scale, platform) in [
    (const Locale('en'), 1.0, TargetPlatform.android),
    (const Locale('en'), 1.0, TargetPlatform.linux),
    (const Locale('de'), 2.0, TargetPlatform.linux),
  ]) {
    testWidgets('temporary menu wraps and exposes form, scope and selection '
        'at 360px in $locale at ${scale}x on $platform', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      final repos = openTestRepositories();
      final libraries = DialectLibraries(repos.settings);
      await libraries.load();
      addTearDown(libraries.dispose);
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.highContrast,
          locale: locale,
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: DialectLibraryScope(
            libraries: libraries,
            child: Scaffold(
              appBar: AppBar(
                actions: [
                  DialectQuickSwitch(
                    form: DanceForm.ecd,
                    selectedName: 'Canonical',
                    onSelected: (name) => picked = name,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('dialect-quick-switch'));
      final l10n = AppLocalizations.of(tester.element(button));
      final form = danceFormLabel(l10n, DanceForm.ecd);
      final label = l10n.performDialectSwitchTooltip('Canonical', form);
      expect(find.byTooltip(label), findsOneWidget);
      final trigger = find.descendant(
        of: button,
        matching: find.byType(IconButton),
      );
      expect(tester.getSemantics(trigger), containsSemantics(tooltip: label));
      expect(tester.getSize(trigger).shortestSide, greaterThanOrEqualTo(44));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(form), findsOneWidget);
      expect(find.text(l10n.performDialectScope), findsOneWidget);
      expect(
        find.bySemanticsLabel('$form\n${l10n.performDialectScope}'),
        findsOneWidget,
      );
      final header = find.byKey(const ValueKey('dialect-quick-switch-scope'));
      expect(tester.widget<PopupMenuItem<String>>(header).enabled, isFalse);
      expect(
        tester.getSemantics(
          find.byKey(const ValueKey('dialect-quick-switch-Canonical')),
        ),
        containsSemantics(isChecked: true),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(header);
      await tester.pumpAndSettle();
      expect(picked, isNull);
      expect(header, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(picked, isNull);
      expect(libraries.forForm(DanceForm.ecd).activeName, isNull);
      semantics.dispose();
    });
  }

  testWidgets(
    'lists all dialects with the active checked and switches on selection',
    (tester) async {
      final repos = openTestRepositories();
      await repos.ensureMigrated();

      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      await controller.setActive(Dialect.larksRobins.name);

      // Bridge the controller into ActiveDialectScope exactly like main.dart.
      final notifier = ValueNotifier<Dialect>(controller.active);
      void sync() => notifier.value = controller.active;
      controller.addListener(sync);
      addTearDown(() {
        controller.removeListener(sync);
        controller.dispose();
        notifier.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,

          home: DialectLibraryScope(
            libraries: DialectLibraries.withContra(controller),
            child: ActiveDialectScope(
              notifier: notifier,
              child: const Scaffold(
                body: Column(
                  children: [
                    DialectQuickSwitch(form: DanceForm.contra),
                    _ActiveDialectLabel(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('active: ${Dialect.larksRobins.name}'), findsOneWidget);

      // Open the menu: it lists every dialect in the library.
      await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
      await tester.pumpAndSettle();
      for (final dialect in controller.all) {
        expect(
          find.byKey(ValueKey('dialect-quick-switch-${dialect.name}')),
          findsOneWidget,
        );
      }

      // The active dialect's item is checked.
      final activeItem = tester.widget<CheckedPopupMenuItem<String>>(
        find.byKey(
          ValueKey('dialect-quick-switch-${Dialect.larksRobins.name}'),
        ),
      );
      expect(activeItem.checked, isTrue);
      final otherItem = tester.widget<CheckedPopupMenuItem<String>>(
        find.byKey(
          ValueKey('dialect-quick-switch-${Dialect.leadsFollows.name}'),
        ),
      );
      expect(otherItem.checked, isFalse);

      // Selecting another dialect switches the active one live.
      await tester.tap(
        find.byKey(
          ValueKey('dialect-quick-switch-${Dialect.leadsFollows.name}'),
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.activeName, Dialect.leadsFollows.name);
      expect(find.text('active: ${Dialect.leadsFollows.name}'), findsOneWidget);
    },
  );

  testWidgets(
    'uses the Dialect glyph (groups_outlined), not the language glyph translate',
    (tester) async {
      // Regression for UX review 6.8: the quick-switch must NOT share
      // `Icons.translate`, the app-language glyph (Settings no longer draws
      // it) — dialect selection and app-locale selection are different
      // concepts. It uses the app's Dialect glyph, outlined (an idle
      // affordance per the 6.3 convention).
      final repos = openTestRepositories();
      await repos.ensureMigrated();
      final controller = DialectLibraryController(repos.settings);
      await controller.load();
      final notifier = ValueNotifier<Dialect>(controller.active);
      addTearDown(() {
        controller.dispose();
        notifier.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: testLocalizationsDelegates,
          supportedLocales: testSupportedLocales,

          home: DialectLibraryScope(
            libraries: DialectLibraries.withContra(controller),
            child: ActiveDialectScope(
              notifier: notifier,
              child: const Scaffold(
                body: DialectQuickSwitch(form: DanceForm.contra),
              ),
            ),
          ),
        ),
      );

      final button = tester.widget<PopupMenuButton<String>>(
        find.byKey(const ValueKey('dialect-quick-switch')),
      );
      expect(button.icon, isA<Icon>());
      expect((button.icon! as Icon).icon, Icons.groups_outlined);
      expect(find.byIcon(Icons.translate), findsNothing);
    },
  );

  testWidgets('session-local mode reports the choice and leaves the active '
      'dialect alone (issue #1554)', (tester) async {
    final repos = openTestRepositories();
    await repos.ensureMigrated();
    final controller = DialectLibraryController(repos.settings);
    await controller.load();
    await controller.setActive(Dialect.larksRobins.name);
    addTearDown(controller.dispose);

    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: DialectLibraryScope(
          libraries: DialectLibraries.withContra(controller),
          child: Scaffold(
            body: DialectQuickSwitch(
              form: DanceForm.contra,
              selectedName: Dialect.leadsFollows.name,
              onSelected: (name) => picked = name,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('dialect-quick-switch')));
    await tester.pumpAndSettle();
    // The check follows selectedName, not the app's active dialect.
    expect(
      tester
          .widget<CheckedPopupMenuItem<String>>(
            find.byKey(const ValueKey('dialect-quick-switch-Leads/Follows')),
          )
          .checked,
      isTrue,
    );
    await tester.tap(
      find.byKey(const ValueKey('dialect-quick-switch-Canonical')),
    );
    await tester.pumpAndSettle();

    expect(picked, Dialect.canonical.name);
    expect(controller.activeName, Dialect.larksRobins.name);
  });
}
