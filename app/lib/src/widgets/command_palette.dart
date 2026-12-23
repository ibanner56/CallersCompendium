import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../data/program_forms.dart';
import '../data/reduce_motion_scope.dart';
import '../data/import_error_labels.dart' show provenanceFromLabel;
import '../data/repositories_scope.dart';
import '../data/sort_ignore_articles_scope.dart';
import '../diagnostics/error_log.dart';
import '../search/facet_labels.dart';
import '../theme/app_motion.dart';
import '../theme/app_spacing.dart';
import 'dance_form_icon.dart';
import 'skeleton.dart';

/// The kind of entity a [CommandResult] points at, so the shell knows which
/// section to switch to and which route to open.
enum CommandResultKind { dance, program }

/// A single selectable row in the [CommandPalette] — a dance or a program the
/// user can jump straight to.
class CommandResult {
  const CommandResult({
    required this.kind,
    required this.id,
    required this.title,
    this.subtitle,
    this.icon = Icons.tag,
    this.danceForm,
    this.forms,
  });

  final CommandResultKind kind;
  final String id;
  final String title;
  final String? subtitle;
  final IconData icon;

  /// A dance's form, whose [DanceFormIcon] leads the row in place of [icon].
  /// Null for a program.
  final DanceForm? danceForm;

  /// A program's dance forms as a label ([programFormsLabel]), which a search
  /// also matches: "english" lists the programs of English dances. Null for
  /// a dance, and for a program with no dances.
  final String? forms;
}

/// Requests the global search palette. Bound to Ctrl-K / Cmd-K by
/// [searchShortcuts] on the root `MaterialApp`, so it fires from pushed routes
/// as well as the main tabs.
class OpenSearchIntent extends Intent {
  const OpenSearchIntent();
}

/// The Ctrl-K / Cmd-K bindings for [OpenSearchIntent]; the only place `keyK` is
/// bound.
const Map<ShortcutActivator, Intent> searchShortcuts = {
  SingleActivator(LogicalKeyboardKey.keyK, control: true): OpenSearchIntent(),
  SingleActivator(LogicalKeyboardKey.keyK, meta: true): OpenSearchIntent(),
};

/// [RouteSettings.name] of the Perform route. Ctrl-K is suppressed while a route
/// with this name is on top, so a keystroke mid-event cannot cover the card.
const String performRouteName = 'perform';

/// Opens the global search / command palette as a modal, returning the chosen
/// [CommandResult] or `null` if dismissed. Triggered by Ctrl/Cmd-K
/// ([searchShortcuts]) and the shell's rail button
/// (`docs/design/ux-modernization.md` §6). The palette itself only *selects*;
/// the caller performs navigation so it can also switch the active section.
///
/// With [programsOnly] it lists programs and never dances: the narrow Programs
/// list's app-bar search, whose screen holds only programs.
Future<CommandResult?> showCommandPalette(
  BuildContext context, {
  bool programsOnly = false,
}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<CommandResult>(
    context: context,
    barrierLabel: programsOnly
        ? l10n.programsSearchTooltip
        : l10n.commandPaletteBarrierLabel,
    builder: (_) => CommandPalette(programsOnly: programsOnly),
    animationStyle: AppMotion.styleFor(context),
  );
}

/// Keyboard-first global search overlay. Type to filter dances and programs by
/// title; ↑/↓ move the highlight, Enter jumps to the highlighted result, Esc
/// closes. Every row pairs an icon with text (never color alone).
class CommandPalette extends StatefulWidget {
  const CommandPalette({super.key, this.programsOnly = false});

  /// Lists programs only, for the narrow Programs list's search. Dances are
  /// then not even read.
  final bool programsOnly;

  /// Max results shown per group so the list stays scannable.
  static const int perGroupLimit = 8;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  final _fieldFocus = FocusNode(debugLabel: 'command-palette-field');
  final _scrollController = ScrollController();
  final _query = ValueNotifier<String>('');

  List<CommandResult> _all = const [];
  List<CommandResult> _results = const [];
  List<GlobalKey> _rowKeys = const [];

  /// How many entries matched the current query before the per-group cap was
  /// applied, so the count the palette reports is honest when the list is
  /// truncated.
  int _matchCount = 0;
  int _highlighted = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fieldFocus.onKeyEvent = _onFieldKey;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _fieldFocus.dispose();
    _scrollController.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repos = RepositoriesScope.of(context);
    // The two queries are independent; start both before awaiting so the
    // database work overlaps and the palette opens sooner.
    final dancesFuture = widget.programsOnly
        ? null
        : repos.dances.listIdsTitlesAndForms();
    final programsFuture = repos.programs.listIdsAndTitles();
    final formsFuture = repos.programs.formsByProgram();
    final archivedFuture = repos.programs.archivedIds();
    final dances = await dancesFuture ?? const [];
    final programs = await programsFuture;
    final formsById = await formsFuture;
    final archived = await archivedFuture;
    final facts = await _sameTitleFacts(repos, dances);
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final all = <CommandResult>[
      for (final d in dances)
        CommandResult(
          kind: CommandResultKind.dance,
          id: d.id,
          title: d.title,
          // Two dances of one title and type would read alike, so each says
          // just enough to tell them apart (#3122 P7).
          subtitle: [
            danceFormLabel(l10n, d.form),
            ?_factsLabel(l10n, facts[d.id]),
          ].join(' · '),
          danceForm: d.form,
        ),
      for (final p in programs)
        if (programFormsLabel(l10n, formsById[p.id]) case final forms)
          CommandResult(
            kind: CommandResultKind.program,
            id: p.id,
            title: p.title,
            // An archived program is still found (decision 4 on #2218), and
            // says so, as its tile on the Programs list does, so two programs
            // of one title can be told apart (pre-release audit finding
            // D1a-04). The subtitle is in the row's screen-reader label and
            // in the highlight announcement too.
            subtitle: [
              l10n.commandPaletteProgramSubtitle,
              ?forms,
              if (archived.contains(p.id)) l10n.programsArchivedLabel,
            ].join(' · '),
            icon: Icons.event_note_outlined,
            forms: forms,
          ),
    ];
    setState(() {
      _all = all;
      _loading = false;
      _applyFilter(_query.value);
    });
  }

  /// What tells apart the dances that share a title and type, by id: their
  /// credits, figure count and source (#3122 P7, the shell's counterpart of
  /// the import review's same-title detail line, #3119). Read only for those
  /// dances, so a library without such a pair costs no query. Empty if the
  /// read fails: the rows then show their title and type, as before.
  static Future<Map<String, _DanceFacts>> _sameTitleFacts(
    CompendiumRepositories repos,
    List<({String id, String title, DanceForm form})> dances,
  ) async {
    final groups = <(String, DanceForm), List<String>>{};
    for (final d in dances) {
      (groups[(foldForTitleMatch(d.title).trim(), d.form)] ??= []).add(d.id);
    }
    final ids = [
      for (final group in groups.values)
        if (group.length > 1) ...group,
    ];
    if (ids.isEmpty) return const {};
    try {
      final names = <String, String?>{};
      final facts = <String, _DanceFacts>{};
      for (final dance in await repos.dances.getByIds(ids)) {
        final authors = <String>[];
        for (final authorId in dance.authorIds) {
          final name = names.containsKey(authorId)
              ? names[authorId]
              : names[authorId] = (await repos.choreographers.getById(
                  authorId,
                ))?.name.trim();
          if (name != null && name.isNotEmpty) authors.add(name);
        }
        facts[dance.id] = _DanceFacts(
          authors: authors,
          figureCount: switch (dance.figuresSource) {
            DecodedFigures(:final figures) => figures.length,
            UnreadableFigures() => null,
          },
          source: dance.provenance?.source,
        );
      }
      return facts;
    } on Object catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'command_palette._sameTitleFacts',
      );
      return const {};
    }
  }

  /// [facts] as one line: "By Jane Caller · 12 figures · From ContraDB".
  static String? _factsLabel(AppLocalizations l10n, _DanceFacts? facts) {
    if (facts == null) return null;
    final authors = joinPersonNames(
      facts.authors,
      separator: l10n.commonListSeparator,
    );
    final parts = [
      if (authors.isNotEmpty) l10n.importReviewMetadataAuthor(authors),
      if (facts.figureCount case final count?)
        l10n.commandPaletteDanceFigureCount(count),
      if (facts.source case final source?)
        l10n.importReviewMetadataSource(provenanceFromLabel(l10n, source)),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Whether every word of [raw] starts a word of [forms] (a program's
  /// forms label), ignoring case and accents: "eng" and "contra english"
  /// match "Contra + English"; an empty query matches no forms.
  static bool _matchesForms(String? forms, String raw) {
    if (forms == null) return false;
    final words = foldForTitleMatch(raw).split(RegExp(r'\s+'))
      ..removeWhere((w) => w.isEmpty);
    if (words.isEmpty) return false;
    final labelWords = foldForTitleMatch(
      forms,
    ).split(RegExp(r'[^\p{L}\p{N}]+', unicode: true));
    return words.every((w) => labelWords.any((l) => l.startsWith(w)));
  }

  void _applyFilter(String raw) {
    // Same matching as the other title surfaces: diacritics folded, a leading
    // article ignored for the ordering (per "Ignore leading articles when
    // sorting"), and an exact or prefix hit ahead of a mid-title one, so
    // typing "hey" lists "Hey" before "Cheyenne" however many titles there are.
    final ignoreArticles = SortIgnoreArticlesScope.of(context);
    final ranked =
        <({int rank, String key, int index, CommandResult result})>[];
    for (var i = 0; i < _all.length; i++) {
      final r = _all[i];
      final rank =
          rankTitleMatch(
            r.title,
            raw,
            ignoreLeadingArticles: ignoreArticles,
          )?.index ??
          // A program's forms match after every title match, so a title hit
          // is never cut off by the group's limit in favour of one.
          (_matchesForms(r.forms, raw) ? TitleMatchRank.values.length : null);
      if (rank == null) continue;
      final folded = foldForTitleMatch(r.title);
      ranked.add((
        rank: rank,
        key: ignoreArticles ? titleSortKey(folded) : folded,
        index: i,
        result: r,
      ));
    }
    ranked.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      if (byRank != 0) return byRank;
      final byKey = a.key.compareTo(b.key);
      return byKey != 0 ? byKey : a.index.compareTo(b.index);
    });
    final dances = <CommandResult>[];
    final programs = <CommandResult>[];
    for (final entry in ranked) {
      final r = entry.result;
      final bucket = r.kind == CommandResultKind.dance ? dances : programs;
      if (bucket.length < CommandPalette.perGroupLimit) bucket.add(r);
    }
    _matchCount = ranked.length;
    _results = [...dances, ...programs];
    _rowKeys = [for (var i = 0; i < _results.length; i++) GlobalKey()];
    _highlighted = _results.isEmpty
        ? 0
        : _highlighted.clamp(0, _results.length - 1);
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query.value = value;
      _highlighted = 0;
      _applyFilter(value);
    });
  }

  KeyEventResult _onFieldKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _move(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _move(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _activateHighlighted();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _move(int delta) {
    if (_results.isEmpty) return;
    setState(() {
      _highlighted = (_highlighted + delta) % _results.length;
      if (_highlighted < 0) _highlighted += _results.length;
    });
    _ensureHighlightedVisible();
    _announceHighlighted();
  }

  /// Tells assistive technology which row Enter will now open. Arrow-key
  /// movement keeps focus in the text field, so the highlighted row is never
  /// the focused node: `ListTile.selected` only flips a flag on an unfocused
  /// node, which screen readers do not speak. Mirrors the Perform screen's
  /// slot-position announcement.
  void _announceHighlighted() {
    if (_highlighted < 0 || _highlighted >= _results.length) return;
    final r = _results[_highlighted];
    final l10n = AppLocalizations.of(context);
    final name = r.subtitle == null ? r.title : '${r.title}, ${r.subtitle}';
    SemanticsService.sendAnnouncement(
      View.of(context),
      l10n.commandPaletteHighlightedResult(
        name,
        _highlighted + 1,
        _results.length,
      ),
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  void _ensureHighlightedVisible() {
    // Scroll the highlighted row into view via its element, so the maths is
    // robust to variable row heights (group headers differ from result rows).
    // Respect "Reduce motion" (ROADMAP G.7): jump instantly when it's on.
    final reduceMotion = ReduceMotionScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_highlighted < 0 || _highlighted >= _rowKeys.length) return;
      final context = _rowKeys[_highlighted].currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: reduceMotion ? Duration.zero : AppMotion.quick,
        curve: Curves.easeOut,
      );
    });
  }

  void _activateHighlighted() {
    if (_highlighted < 0 || _highlighted >= _results.length) return;
    Navigator.of(context).pop(_results[_highlighted]);
  }

  void _activate(CommandResult result) => Navigator.of(context).pop(result);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Dialog(
      key: const ValueKey('command-palette'),
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        // Clears the status bar and keeps the palette in the top third.
        vertical: AppSpacing.xxl + AppSpacing.xl,
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: TextField(
                key: const ValueKey('command-palette-field'),
                focusNode: _fieldFocus,
                autofocus: true,
                onChanged: _onQueryChanged,
                onSubmitted: (_) => _activateHighlighted(),
                textInputAction: TextInputAction.go,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: widget.programsOnly
                      ? l10n.programsSearchHint
                      : l10n.commandPaletteSearchHint,
                ),
              ),
            ),
            // Result count as a polite live region (accessibility baseline:
            // "announce dynamic changes such as search result counts"), so a
            // screen-reader user hears the list change as they type. Kept
            // outside the scrollable so it cannot scroll away.
            if (!_loading && _results.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.xxs,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _matchCount > _results.length
                          ? l10n.commandPaletteResultCountCapped(
                              _results.length,
                              _matchCount,
                            )
                          : l10n.commandPaletteResultCount(_results.length),
                      key: const ValueKey('command-palette-result-count'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            Flexible(child: _buildBody(theme, l10n)),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme, AppLocalizations l10n) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: SkeletonResultRows(),
      );
    }
    if (_results.isEmpty) {
      return Padding(
        key: const ValueKey('command-palette-empty'),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Center(
          // Live region for the same reason as the result count above: an
          // empty result set is a change in what Enter would do.
          child: Semantics(
            liveRegion: true,
            child: Text(
              _all.isEmpty
                  ? l10n.commandPaletteEmptyInitial
                  : l10n.commandPaletteNoMatches,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    // Flat, scrollable result list with a group label before the first item of
    // each kind so navigation index == visual order.
    final children = <Widget>[];
    CommandResultKind? lastKind;
    for (var i = 0; i < _results.length; i++) {
      final r = _results[i];
      if (r.kind != lastKind) {
        children.add(_GroupHeader(kind: r.kind));
        lastKind = r.kind;
      }
      children.add(
        KeyedSubtree(
          key: i < _rowKeys.length ? _rowKeys[i] : null,
          child: _ResultTile(
            result: r,
            highlighted: i == _highlighted,
            onTap: () => _activate(r),
          ),
        ),
      );
    }
    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      children: children,
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.kind});

  final CommandResultKind kind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final label = kind == CommandResultKind.dance
        ? l10n.commandPaletteGroupDances
        : l10n.commandPaletteGroupPrograms;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xxs,
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.result,
    required this.highlighted,
    required this.onTap,
  });

  final CommandResult result;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: highlighted
          ? theme.colorScheme.secondaryContainer
          : Colors.transparent,
      child: ListTile(
        key: ValueKey('command-result-${result.kind.name}-${result.id}'),
        dense: true,
        leading: switch (result.danceForm) {
          final form? => DanceFormIcon(form),
          null => Icon(result.icon),
        },
        title: Text(result.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: result.subtitle == null ? null : Text(result.subtitle!),
        selected: highlighted,
        // The highlight's fill takes its own foreground, not the theme's
        // selected-row colour, which is unreadable on it in High contrast
        // (#3118).
        selectedColor: theme.colorScheme.onSecondaryContainer,
        onTap: onTap,
      ),
    );
  }
}

/// What [_CommandPaletteState._sameTitleFacts] read for one dance.
class _DanceFacts {
  const _DanceFacts({
    required this.authors,
    required this.figureCount,
    required this.source,
  });

  final List<String> authors;

  /// Null when the dance's figures could not be read.
  final int? figureCount;
  final ProvenanceSource? source;
}
