import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../data/display_defaults.dart';
import '../../data/canonical_discouraged_terms_scope.dart';
import '../../data/persisted_preference.dart';
import '../../data/repositories_scope.dart';
import '../../data/shorthand_mappings_scope.dart';
import '../../data/wording_lessons_scope.dart';
import '../../data/show_custom_figures_scope.dart';
import '../../data/walkthrough_snippet_library_scope.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/section_header.dart';
import '../explained_lines_screen.dart';
import '../shorthand_mappings_screen.dart';
import '../walkthrough_snippets_screen.dart';

/// Settings for how dance details and figure entry use the active dialect.
class DanceDetailsAndShorthandsSection extends StatefulWidget {
  const DanceDetailsAndShorthandsSection({super.key});

  @override
  State<DanceDetailsAndShorthandsSection> createState() =>
      _DanceDetailsAndShorthandsSectionState();
}

class _DanceDetailsAndShorthandsSectionState
    extends State<DanceDetailsAndShorthandsSection> {
  bool _loaded = false;
  bool _canonicalFigureText = false;
  bool _canonicalDiscouragedTerms = true;
  DanceDetailRendering _defaultRendering = DanceDetailRendering.activeDialect;
  bool _canonicalFigureTextUserSet = false;
  bool _canonicalDiscouragedTermsUserSet = false;
  bool _defaultRenderingUserSet = false;

  void _ensureLoaded(BuildContext context) {
    if (_loaded) return;
    _loaded = true;
    final settings = RepositoriesScope.of(context).settings;
    settings
        .get(kCanonicalFigureTextKey)
        .then((stored) {
          if (!mounted || _canonicalFigureTextUserSet) return;
          setState(() => _canonicalFigureText = stored is bool && stored);
        })
        .catchError((_) {
          // diagnostics: silent — use the safe off default on read failure.
          if (!mounted || _canonicalFigureTextUserSet) return;
          setState(() => _canonicalFigureText = false);
        });
    settings
        .get(kCanonicalDiscouragedTermsKey)
        .then((stored) {
          if (!mounted || _canonicalDiscouragedTermsUserSet) return;
          setState(
            () => _canonicalDiscouragedTerms = stored is! bool || stored,
          );
        })
        .catchError((_) {
          // diagnostics: silent — use the safe on default on read failure.
          if (!mounted || _canonicalDiscouragedTermsUserSet) return;
          setState(() => _canonicalDiscouragedTerms = true);
        });
    settings
        .get(kDefaultDanceDetailRenderingKey)
        .then((stored) {
          if (!mounted || _defaultRenderingUserSet) return;
          setState(
            () => _defaultRendering = danceDetailRenderingFromStored(stored),
          );
        })
        .catchError((_) {
          // diagnostics: silent — use the active-dialect default on read failure.
          if (!mounted || _defaultRenderingUserSet) return;
          setState(
            () => _defaultRendering = DanceDetailRendering.activeDialect,
          );
        });
  }

  Future<void> _onCanonicalFigureTextChanged(bool value) async {
    setState(() {
      _canonicalFigureTextUserSet = true;
      _canonicalFigureText = value;
    });
    await persistSetting(
      RepositoriesScope.of(context).settings,
      kCanonicalFigureTextKey,
      value,
    );
  }

  Future<void> _onCanonicalDiscouragedTermsChanged(bool value) async {
    setState(() {
      _canonicalDiscouragedTermsUserSet = true;
      _canonicalDiscouragedTerms = value;
    });
    CanonicalDiscouragedTermsScope.notifierOf(context).value = value;
    await persistSetting(
      RepositoriesScope.of(context).settings,
      kCanonicalDiscouragedTermsKey,
      value,
    );
  }

  Future<void> _onDefaultRenderingChanged(DanceDetailRendering value) async {
    setState(() {
      _defaultRenderingUserSet = true;
      _defaultRendering = value;
    });
    await persistSetting(
      RepositoriesScope.of(context).settings,
      kDefaultDanceDetailRenderingKey,
      value.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureLoaded(context);
    final l10n = AppLocalizations.of(context);
    final shorthandController = ShorthandMappingsScope.maybeOf(context);
    final lessonsController = WordingLessonsScope.maybeOf(context);
    final walkthroughController = WalkthroughSnippetLibraryScope.maybeOf(
      context,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: l10n.settingsDialectDanceDetailsHeader),
        SwitchListTile(
          key: const ValueKey('dialect-canonical-figure-text'),
          value: _canonicalFigureText,
          onChanged: _onCanonicalFigureTextChanged,
          title: Text(l10n.settingsDialectCanonicalFigureTextTitle),
          subtitle: Text(l10n.settingsDialectCanonicalFigureTextSubtitle),
          isThreeLine: true,
        ),
        // Directly under Canonical figure text, the switch that enables it, so
        // the grayed-out row reads as belonging to the one above it.
        SwitchListTile(
          key: const ValueKey('dialect-dance-detail-canonical'),
          value: _defaultRendering == DanceDetailRendering.canonical,
          onChanged: _canonicalFigureText
              ? (value) => _onDefaultRenderingChanged(
                  value
                      ? DanceDetailRendering.canonical
                      : DanceDetailRendering.activeDialect,
                )
              : null,
          title: Text(l10n.settingsDefaultsCanonicalTitle),
          subtitle: Text(l10n.settingsDefaultsCanonicalSubtitle),
          isThreeLine: true,
        ),
        SwitchListTile(
          key: const ValueKey('dialect-canonical-discouraged-terms'),
          value: _canonicalDiscouragedTerms,
          onChanged: _onCanonicalDiscouragedTermsChanged,
          title: Text(l10n.settingsDialectCanonicalDiscouragedTermsTitle),
          subtitle: Text(l10n.settingsDialectCanonicalDiscouragedTermsSubtitle),
          isThreeLine: true,
        ),
        if (shorthandController != null)
          ListTile(
            key: const ValueKey('dialect-figure-shorthands'),
            title: Text(l10n.settingsDefaultsFigureShorthandsTitle),
            // The shorthands for the user's own figures, of both kinds (#709,
            // #1023), count while their section shows.
            subtitle: Text(switch (shorthandController.mappings.length +
                (customFiguresShown(context)
                    ? shorthandController.compoundShorthands.length +
                          shorthandController.userFigureShorthands.length
                    : 0)) {
              0 => l10n.settingsDefaultsFigureShorthandsEmptySubtitle,
              final count => l10n.settingsDefaultsFigureShorthandsCountSubtitle(
                count,
              ),
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ShorthandMappingsScreen(),
              ),
            ),
          ),
        if (lessonsController != null)
          ListTile(
            key: const ValueKey('dialect-explained-lines'),
            title: Text(l10n.explainedLinesTitle),
            subtitle: Text(switch (lessonsController.inForce.length) {
              0 => l10n.explainedLinesSettingsEmpty,
              final count => l10n.explainedLinesSettingsCount(count),
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const ExplainedLinesScreen(),
              ),
            ),
          ),
        if (walkthroughController != null)
          ListTile(
            key: const ValueKey('dialect-walkthrough-snippets'),
            title: Text(l10n.settingsWalkthroughSnippetsTitle),
            subtitle: Text(
              walkthroughController.library.isEmpty
                  ? l10n.settingsWalkthroughSnippetsSubtitle
                  : l10n.settingsWalkthroughSnippetsCount(
                      walkthroughController.library.length,
                    ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const WalkthroughSnippetsScreen(),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}
