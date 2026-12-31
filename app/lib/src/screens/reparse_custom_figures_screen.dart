import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/active_dialect_scope.dart';
import '../data/repositories_scope.dart';
import '../data/wording_lessons_controller.dart' show LessonUses;
import '../data/wording_lessons_scope.dart';
import '../diagnostics/error_log.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_error_view.dart';

/// Signature for loading the re-parse preview; defaults to
/// [DanceRepository.previewImportGapReparse]. A test seam.
typedef ReparsePreviewLoader =
    Future<List<CustomReparsePreview>> Function(CompendiumRepositories repos);

/// Signature for upgrading the figures of the dances [upgrade] and making the
/// lines [headings], by dance id, headings; defaults to
/// [DanceRepository.applyImportRecheck]. A test seam.
typedef ReparseApplier =
    Future<({int upgradedDances, int headings})> Function(
      CompendiumRepositories repos,
      List<String> upgrade,
      Map<String, List<HeadingOffer>> headings,
    );

/// Settings → "Re-check unrecognized figures" (issue #417).
///
/// Re-runs the current figure parser locally over the stored text of every
/// *import-gap* custom figure (customs that only exist because the parser
/// couldn't map them at import time, flagged by #398) and upgrades any that now
/// map to a structured taxonomy move, or that the lines the caller has explained
/// say the meaning of (ADR-015) — without deleting and re-importing, so every
/// tag, rating, note, tune, custom field, and link is preserved.
///
/// It also lists the imported lines that read as headings (`Part 2`,
/// [readsAsHeading], ADR-014 §7), each with a checkbox, and makes the checked
/// ones headings. One with a count starts unchecked, since a heading can't keep
/// it.
///
/// The screen is a dry-run first: it previews which dances (and how many
/// figures) would be upgraded and requires explicit confirmation before it
/// writes anything. User-entered customs and already-structured figures are
/// never touched, and applying is idempotent.
class ReparseCustomFiguresScreen extends StatefulWidget {
  const ReparseCustomFiguresScreen({
    super.key,
    this.previewLoader,
    this.applier,
  });

  /// Test seam for the preview scan; defaults to
  /// [DanceRepository.previewImportGapReparse].
  final ReparsePreviewLoader? previewLoader;

  /// Test seam for the apply write; defaults to
  /// [DanceRepository.applyImportRecheck] (stamped with `now`).
  final ReparseApplier? applier;

  @override
  State<ReparseCustomFiguresScreen> createState() =>
      _ReparseCustomFiguresScreenState();
}

class _ReparseCustomFiguresScreenState
    extends State<ReparseCustomFiguresScreen> {
  /// The dry-run result; `null` until the first scan resolves.
  List<CustomReparsePreview>? _previews;

  /// The offered lines that are unchecked, by dance and place.
  final _declined = <(String, int)>{};

  /// Every offered line, by dance and place.
  Iterable<(String, int)> get _offered => [
    for (final CustomReparsePreview(:danceId, :headings)
        in _previews ?? const <CustomReparsePreview>[])
      for (final offer in headings) (danceId, offer.index),
  ];

  /// Set when the preview scan fails, so the body can offer a retry instead of
  /// spinning forever.
  Object? _loadError;
  bool _loadRequested = false;
  bool _applying = false;

  /// How the scan read stored text: in the caller's dialects, and with the
  /// lines they have explained (ADR-015). Applying it reads the same way.
  FigureReparser _reparse = reparseImportGapFigures;
  LessonUses? _uses;

  void _ensurePreviewLoaded() {
    if (_loadRequested) return;
    _loadRequested = true;
    _load();
  }

  void _load() {
    final repos = RepositoriesScope.of(context);
    final lessons = WordingLessonsScope.maybeReadOf(context);
    final wordings = <DanceForm, LearnedWordings>{};
    final uses = _uses = lessons?.uses();
    _reparse = reparseImportGapFiguresIn(
      ActiveDialectScope.maybeOf(context) ?? DialectsByForm.defaults,
      lessonsFor: lessons == null
          ? null
          : (form) => wordings[form] ??= lessons.wordingsFor(form),
      onLearned: uses?.add,
    );
    final loader =
        widget.previewLoader ??
        (r) => r.dances.previewImportGapReparse(
          reparse: _reparse,
          isHeading: readsAsHeading,
        );
    loader(repos)
        .then((previews) {
          if (!mounted) return;
          setState(() {
            _previews = previews;
            _declined
              ..clear()
              ..addAll([
                for (final preview in previews)
                  for (final offer in preview.headings)
                    if (offer.line.beats > 0) (preview.danceId, offer.index),
              ]);
            _loadError = null;
          });
        })
        .catchError((Object error, StackTrace stackTrace) {
          logCaughtError(
            error,
            stackTrace,
            source: 'reparse_custom_figures_screen._load',
          );
          if (!mounted) return;
          setState(() => _loadError = error);
        });
  }

  void _retryLoad() {
    setState(() {
      _previews = null;
      _loadError = null;
    });
    _load();
  }

  int get _totalFigures =>
      (_previews ?? const []).fold(0, (sum, p) => sum + p.upgradeCount);

  /// The dances with a figure to upgrade.
  List<CustomReparsePreview> get _upgrades => [
    for (final preview in _previews ?? const <CustomReparsePreview>[])
      if (preview.upgradeCount > 0) preview,
  ];

  /// The checked lines, by dance.
  Map<String, List<HeadingOffer>> get _acceptedHeadings => {
    for (final CustomReparsePreview(:danceId, :headings)
        in _previews ?? const <CustomReparsePreview>[])
      if ([
            for (final offer in headings)
              if (!_declined.contains((danceId, offer.index))) offer,
          ]
          case final accepted when accepted.isNotEmpty)
        danceId: accepted,
  };

  Future<void> _onApply() async {
    final upgrades = _upgrades;
    final headings = _acceptedHeadings;
    final headingCount = headings.values.fold(0, (n, some) => n + some.length);
    if (upgrades.isEmpty && headings.isEmpty || _applying) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repos = RepositoriesScope.of(context);
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          headings.isEmpty
              ? l10n.reparseConfirmTitle
              : l10n.reparseConfirmChangesTitle,
        ),
        content: Text(
          headings.isEmpty
              ? l10n.reparseConfirmBody(_totalFigures, upgrades.length)
              : [
                  if (upgrades.isNotEmpty)
                    l10n.reparseConfirmUpgrades(_totalFigures, upgrades.length),
                  l10n.reparseConfirmHeadings(headingCount),
                  l10n.reparseConfirmRest,
                ].join('\n\n'),
        ),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            key: const ValueKey('reparse-confirm-apply'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              headings.isEmpty
                  ? l10n.reparseConfirmUpgrade
                  : l10n.reparseMakeChanges,
            ),
          ),
        ],
      ),
      animationStyle: AppMotion.styleFor(context),
    );
    if (confirmed != true) return;

    setState(() => _applying = true);
    final applier =
        widget.applier ??
        (r, upgrade, headings) => r.dances.applyImportRecheck(
          upgrade: upgrade,
          headings: headings,
          reparse: _reparse,
          now: DateTime.now().toUtc(),
        );
    final ({int upgradedDances, int headings}) changed;
    try {
      changed = await applier(repos, [
        for (final preview in upgrades) preview.danceId,
      ], headings);
    } catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'reparse_custom_figures_screen._onApply',
      );
      // Re-enable the button and tell the user; nothing was committed because
      // the batch is a single transaction (it rolls back as a whole).
      if (!mounted) return;
      setState(() => _applying = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            headings.isEmpty ? l10n.reparseFailed : l10n.reparseChangesFailed,
          ),
        ),
      );
      return;
    }

    if (changed.upgradedDances > 0) unawaited(_uses?.save());
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          changed.upgradedDances == 0 && changed.headings == 0
              ? headings.isEmpty
                    ? l10n.reparseNothingUpgradedSnack
                    : l10n.reparseNothingChangedSnack
              : [
                  if (changed.upgradedDances > 0)
                    l10n.reparseUpgradedSnack(changed.upgradedDances),
                  if (changed.headings > 0)
                    l10n.reparseHeadingsSnack(changed.headings),
                ].join(' '),
        ),
      ),
    );
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    _ensurePreviewLoaded();
    return Scaffold(
      appBar: AppBar(
        key: const ValueKey('reparse-customs-appbar'),
        title: Text(AppLocalizations.of(context).reparseScreenTitle),
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loadError != null) {
      return LoadErrorView(
        key: const ValueKey('reparse-customs-error'),
        icon: LoadErrorView.errorGlyph(context),
        message: AppLocalizations.of(context).reparseErrorTitle,
        body: AppLocalizations.of(context).reparseErrorBody,
        onRetry: _retryLoad,
      );
    }
    final previews = _previews;
    if (previews == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (previews.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return EmptyState(
        key: const ValueKey('reparse-customs-empty'),
        icon: Icon(
          Icons.check_circle_outline,
          size: 64,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: l10n.reparseEmptyTitle,
        body: l10n.reparseEmptyBody,
      );
    }

    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final upgrades = _upgrades;
    final anyHeading = previews.any((preview) => preview.headings.isNotEmpty);
    final headings = _acceptedHeadings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CustomScrollView(
            key: const ValueKey('reparse-customs-list'),
            slivers: [
              if (upgrades.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Text(
                      l10n.reparseIntro(_totalFigures, upgrades.length),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: Divider(height: 1)),
                SliverList.builder(
                  itemCount: upgrades.length,
                  itemBuilder: (context, index) {
                    final preview = upgrades[index];
                    return ListTile(
                      key: ValueKey('reparse-dance-${preview.danceId}'),
                      leading: const Icon(Icons.auto_fix_high_outlined),
                      title: Text(preview.title),
                      subtitle: Text(
                        l10n.reparsePreviewCount(preview.upgradeCount),
                      ),
                    );
                  },
                ),
              ],
              if (upgrades.isNotEmpty && anyHeading)
                const SliverToBoxAdapter(child: Divider(height: 1)),
              if (anyHeading) ..._headingOffers(theme, l10n, previews),
            ],
          ),
        ),
        const Divider(height: 1),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: FilledButton.icon(
              key: const ValueKey('reparse-customs-apply-button'),
              onPressed: _applying || upgrades.isEmpty && headings.isEmpty
                  ? null
                  : _onApply,
              icon: const Icon(Icons.auto_fix_high),
              label: Text(
                anyHeading
                    ? l10n.reparseMakeChanges
                    : l10n.reparseUpgradeButton(upgrades.length),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The lines that read as headings, a checkbox each, under what checking one
  /// does.
  List<Widget> _headingOffers(
    ThemeData theme,
    AppLocalizations l10n,
    List<CustomReparsePreview> previews,
  ) {
    final offers = [
      for (final preview in previews)
        for (final offer in preview.headings) (preview: preview, offer: offer),
    ];
    final anyChecked = _acceptedHeadings.isNotEmpty;
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.reparseHeadingsTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(l10n.reparseHeadingsBody, style: theme.textTheme.bodyMedium),
              if (offers.length > 1)
                TextButton(
                  key: const ValueKey('reparse-headings-toggle-all'),
                  onPressed: _applying
                      ? null
                      : () => setState(
                          () => anyChecked
                              ? _declined.addAll(_offered)
                              : _declined.clear(),
                        ),
                  child: Text(
                    anyChecked
                        ? l10n.reparseHeadingsUncheckAll
                        : l10n.reparseHeadingsCheckAll,
                  ),
                ),
            ],
          ),
        ),
      ),
      SliverList.builder(
        itemCount: offers.length,
        itemBuilder: (context, index) {
          final (:preview, :offer) = offers[index];
          final line = (preview.danceId, offer.index);
          return CheckboxListTile(
            key: ValueKey('reparse-heading-${line.$1}-${line.$2}'),
            controlAffinity: ListTileControlAffinity.leading,
            value: !_declined.contains(line),
            title: Text(
              stripInlineEmphasis('${offer.line.params['text']}'.trim()),
            ),
            subtitle: Text(
              [
                preview.title,
                if (offer.line.beats > 0)
                  l10n.danceFigureBeats(offer.line.beats),
              ].join('\n'),
            ),
            onChanged: _applying
                ? null
                : (checked) => setState(
                    () => checked ?? false
                        ? _declined.remove(line)
                        : _declined.add(line),
                  ),
          );
        },
      ),
    ];
  }
}
