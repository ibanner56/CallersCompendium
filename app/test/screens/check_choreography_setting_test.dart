import 'package:compendium_core/compendium_core.dart'
    show settingsClassifications, EgressClass;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/check_choreography_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/settings/experimental_section.dart';
import 'package:compendium_app/src/sync/sync_setting_labels.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

void main() {
  final l10n = AppLocalizationsEn();

  testWidgets('Settings ▸ Experimental has the Check choreography switch, '
      'off by default, and saves it (#1031)', (tester) async {
    final repos = openTestRepositories();
    final notifier = ValueNotifier(false);
    addTearDown(notifier.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: RepositoriesScope(
          repositories: repos,
          child: CheckChoreographyScope(
            notifier: notifier,
            child: const Scaffold(body: CheckChoreographySection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(l10n.settingsExperimentalCheckChoreographyHeader),
    );
    await tester.pumpAndSettle();
    final toggle = find.byKey(
      const ValueKey('experimental-check-choreography'),
    );
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(await repos.settings.get(kCheckChoreographyKey), isNull);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(notifier.value, isTrue);
    expect(await repos.settings.get(kCheckChoreographyKey), isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(notifier.value, isFalse);
    expect(await repos.settings.get(kCheckChoreographyKey), isFalse);
  });

  test('the switch syncs like the other experimental switches', () {
    expect(
      settingsClassifications[kCheckChoreographyKey]?.egress,
      EgressClass.shareable,
    );
    expect(
      syncSettingLabel(l10n, kCheckChoreographyKey),
      l10n.settingsExperimentalCheckChoreographyTitle,
    );
  });
}
