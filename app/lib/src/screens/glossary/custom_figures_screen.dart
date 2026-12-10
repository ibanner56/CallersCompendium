import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../data/active_dialect_scope.dart';
import '../../data/dialect_library_scope.dart';
import '../../widgets/empty_state.dart';
import '../../data/repositories_scope.dart';
import '../../data/shorthand_mappings_scope.dart';
import '../../glossary/custom_figures.dart';
import '../../theme/app_spacing.dart';
import 'compound_editor_screen.dart';
import 'custom_figure_detail.dart';
import '../../widgets/adaptive_fab.dart';

final FigureRenderer _renderer = FigureRenderer(shippedTaxonomies.anyForm);

/// The user's own figures on a screen of their own, opened from the Glossary &
/// custom figures settings like the figure shorthands are from the dialect
/// settings, so they can be added, edited and deleted whether or not the
/// Glossary is shown.
///
/// It lists the same entries the Glossary marks as custom, apart from terms,
/// which belong to the Glossary (#1023, maintainer decision 9); selecting one
/// opens the Glossary's own detail page for it, with the same Edit and Delete.
class CustomFiguresScreen extends StatefulWidget {
  const CustomFiguresScreen({super.key});

  @override
  State<CustomFiguresScreen> createState() => _CustomFiguresScreenState();
}

class _CustomFiguresScreenState extends State<CustomFiguresScreen> {
  CompendiumRepositories? _repos;
  StreamSubscription<List<UserGlossaryEntry>>? _sub;
  List<UserGlossaryEntry> _entries = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repos = RepositoriesScope.maybeOf(context);
    if (identical(repos, _repos)) return;
    _repos = repos;
    unawaited(_sub?.cancel());
    _sub = repos?.userGlossary.watchAll().listen((entries) {
      if (mounted) setState(() => _entries = entries);
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _open(BuildContext context, CustomGlossaryItem item, String name) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: CustomFigureTitle(entryId: item.entry.id, fallback: name),
          ),
          body: GlossaryCustomFigureDetail(
            key: ValueKey('glossary-detail-${item.selectionId}'),
            entryId: item.entry.id,
          ),
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    await Navigator.of(context).push<UserGlossaryEntry>(
      MaterialPageRoute(
        builder: (_) => const CompoundEditorScreen(figuresOnly: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dialects = ActiveDialectScope.of(context);
    // Each figure is shown in the dialect of the form it was made for, so the
    // list can mix dialects (#2294).
    Dialect dialectOf(CustomGlossaryItem item) =>
        dialects.forForm(glossaryEntryDanceForm(item.entry.payload));
    // Each is checked for a rename against every entry, terms included.
    final all = resolveCustomGlossary(
      _entries,
      dialects: [...?DialectLibraryScope.maybeOf(context)?.allCustomDialects],
      dialectsFor: (payload) => [
        dialects.forForm(glossaryEntryDanceForm(payload)),
      ],
      shorthandTokens: ShorthandMappingsScope.tokensOf(context),
    );
    final shown = [
      for (final item in all)
        if (!item.isTerm)
          (item, _renderer.renderFreeText(item.entry.name, dialectOf(item))),
    ]..sort((a, b) => a.$2.toLowerCase().compareTo(b.$2.toLowerCase()));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.customFiguresTitle)),
      // A full-screen manager creates with the floating button, as the venue
      // and custom field managers do. The empty state carries its own button,
      // so it waits until there is a figure.
      floatingActionButton: _repos == null || shown.isEmpty
          ? null
          : adaptiveExtendedFab(
              context,
              key: const ValueKey('custom-figures-add'),
              heroTag: 'custom-figures-add',
              onPressed: () => _add(context),
              icon: const Icon(Icons.add),
              label: l10n.customFiguresNewFigure,
            ),
      body: shown.isEmpty
          ? EmptyState(
              key: const ValueKey('custom-figures-empty'),
              icon: EmptyState.glyph(context, Icons.extension_outlined),
              title: l10n.customFiguresEmptyTitle,
              body: l10n.customFiguresEmpty,
              actions: [
                if (_repos != null)
                  FilledButton.icon(
                    key: const ValueKey('custom-figures-empty-add'),
                    onPressed: () => _add(context),
                    icon: const Icon(Icons.add),
                    label: Text(l10n.glossaryAddCustomFigure),
                  ),
              ],
            )
          : ListView(
              // Lets the last figure scroll clear of the floating button.
              padding: const EdgeInsets.only(bottom: AppSpacing.fabClearance),
              children: [
                for (final (item, name) in shown)
                  ListTile(
                    key: ValueKey('custom-figure-${item.entry.id}'),
                    title: Text(name),
                    subtitle: Text(
                      _renderer.renderFreeText(
                        item.entry.definition,
                        dialectOf(item),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: CustomFigureMarker(item: item),
                    onTap: () => _open(context, item, name),
                  ),
              ],
            ),
    );
  }
}
