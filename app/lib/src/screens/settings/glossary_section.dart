// Part of the Settings screen, split by section (Stage-7 item 7.2).
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../data/persisted_preference.dart';
import '../../data/repositories_scope.dart';
import '../../data/show_custom_figures_scope.dart';
import '../../data/show_glossary_scope.dart';
import '../../widgets/section_header.dart';
import '../glossary/custom_figures_screen.dart';

/// The Glossary & custom figures settings section (issues #695, #709): a
/// switch that adds or removes the Glossary navigation destination, and a
/// switch for the user's own figures with, once it is on, a row that opens
/// them to be added and edited, as the figure-shorthands row does under
/// free-text entry.
///
/// The two switches are independent: your own figures work with the Glossary
/// off, so the row is the way to reach them then.
class GlossarySection extends StatelessWidget {
  const GlossarySection({super.key});

  Future<void> _onChanged(BuildContext context, bool value) async {
    // Flip the live notifier first so the shell's destinations update
    // immediately, then persist.
    ShowGlossaryScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShowGlossaryKey, value);
  }

  Future<void> _onCustomChanged(BuildContext context, bool value) async {
    ShowCustomFiguresScope.notifierOf(context).value = value;
    final repos = RepositoriesScope.of(context);
    await persistSetting(repos.settings, kShowCustomFiguresKey, value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final show = ShowGlossaryScope.of(context);
    final custom = ShowCustomFiguresScope.of(context);
    return ListView(
      children: [
        SectionHeader(title: l10n.settingsGlossaryTitle),
        SwitchListTile(
          key: const ValueKey('glossary-show-glossary'),
          secondary: const Icon(Icons.menu_book_outlined),
          value: show,
          onChanged: (value) => _onChanged(context, value),
          title: Text(l10n.settingsExperimentalShowGlossaryTitle),
          subtitle: Text(l10n.settingsExperimentalShowGlossarySubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('glossary-show-custom-figures'),
          secondary: const Icon(Icons.dashboard_customize_outlined),
          value: custom,
          onChanged: (value) => _onCustomChanged(context, value),
          title: Text(l10n.settingsExperimentalShowCustomFiguresTitle),
          subtitle: Text(l10n.settingsExperimentalShowCustomFiguresSubtitle),
          isThreeLine: true,
        ),
        ListTile(
          key: const ValueKey('glossary-custom-figures-open'),
          enabled: custom,
          leading: const Icon(Icons.edit_outlined),
          title: Text(l10n.settingsExperimentalCustomFiguresManageTitle),
          subtitle: Text(l10n.settingsExperimentalCustomFiguresManageSubtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: custom
              ? () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CustomFiguresScreen(),
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
