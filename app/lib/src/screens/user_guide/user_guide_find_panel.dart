import 'dart:async' show Timer;

import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/app_shapes.dart';
import '../../theme/app_spacing.dart';
import 'user_guide_search.dart';

/// Which of Find's two tabs is showing.
enum GuideFindScope {
  /// The open guide's text, listed by section.
  thisGuide,

  /// The headings of every bundled guide.
  allGuides,
}

/// The guide's **Find** (#3086): a search field, the **This guide** and
/// **All guides** tabs, a count line, and the results.
///
/// **This guide** searches the open guide's text and lists one row per section
/// that contains the words: its heading, a snippet with the first match marked,
/// and how many matches the section holds. **All guides** searches the
/// headings of every bundled guide, never their text, and lists one row per
/// heading with the guide's name underneath; when no heading matches, its one
/// row offers to search the open guide's text for the same words instead. Case
/// and accents are ignored. Everything is read from the bundled guides in
/// memory.
///
/// The count line is announced to screen readers once typing pauses
/// ([announceDelay]), not on every keystroke.
///
/// Esc closes Find ([onClose]); the panel's host returns the keyboard focus to
/// the Find button.
class GuideFindPanel extends StatefulWidget {
  const GuideFindPanel({
    super.key,
    required this.query,
    required this.scope,
    required this.onScopeChanged,
    required this.guideTitle,
    required this.outline,
    required this.index,
    required this.currentDocId,
    required this.onSection,
    required this.onHeading,
    required this.onClose,
    required this.fieldFocus,
  });

  /// What the reader typed; owned by the host so Back can bring it back.
  final TextEditingController query;

  final GuideFindScope scope;
  final ValueChanged<GuideFindScope> onScopeChanged;

  /// The open guide's name, shown under the "Search the text" row.
  final String guideTitle;

  /// The open guide's sections.
  final GuideOutline outline;

  /// Every bundled guide's headings, read on first use of **All guides**.
  final Future<List<GuideIndexEntry>> Function() index;

  final String currentDocId;

  /// Opens a section of the open guide.
  final ValueChanged<GuideSectionHit> onSection;

  /// Opens a heading of any guide.
  final ValueChanged<GuideHeadingHit> onHeading;

  final VoidCallback onClose;

  /// The search field's focus, owned by the host so Ctrl/Cmd-F can return to
  /// it while Find is open.
  final FocusNode fieldFocus;

  @override
  State<GuideFindPanel> createState() => _GuideFindPanelState();
}

class _GuideFindPanelState extends State<GuideFindPanel>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 2,
    vsync: this,
    initialIndex: widget.scope.index,
  );
  Future<List<GuideIndexEntry>>? _index;

  /// The count line as last built, for the pending announcement.
  String? _count;
  Timer? _announce;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTab);
    widget.query.addListener(_onQuery);
    if (widget.scope == GuideFindScope.allGuides) _loadIndex();
  }

  @override
  void didUpdateWidget(GuideFindPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      oldWidget.query.removeListener(_onQuery);
      widget.query.addListener(_onQuery);
    }
    if (widget.scope.index != _tabs.index) {
      _tabs.index = widget.scope.index;
    }
    if (widget.scope == GuideFindScope.allGuides && _index == null) {
      _loadIndex();
    }
  }

  @override
  void dispose() {
    _announce?.cancel();
    widget.query.removeListener(_onQuery);
    _tabs
      ..removeListener(_onTab)
      ..dispose();
    super.dispose();
  }

  /// Starts reading every guide's headings, and announces the count once they
  /// are in.
  void _loadIndex() {
    final index = _index = widget.index();
    index.then<void>(
      (_) => mounted ? _scheduleAnnouncement() : null,
      onError: (Object _) => mounted ? _scheduleAnnouncement() : null,
    );
  }

  void _onQuery() {
    setState(() {});
    _scheduleAnnouncement();
  }

  /// Announces the count line once the reader stops typing or switching tabs
  /// for [announceDelay]: a screen reader then hears one count, not a count
  /// per keystroke. The count read is the one on screen when the wait ends.
  void _scheduleAnnouncement() {
    _announce?.cancel();
    _announce = Timer(announceDelay, () {
      final count = _count;
      if (!mounted || count == null) return;
      SemanticsService.sendAnnouncement(
        View.of(context),
        count,
        Directionality.maybeOf(context) ?? TextDirection.ltr,
      );
    });
  }

  void _onTab() {
    if (_tabs.indexIsChanging) return;
    final scope = GuideFindScope.values[_tabs.index];
    if (scope != widget.scope) widget.onScopeChanged(scope);
    _scheduleAnnouncement();
  }

  /// **Search the text of this guide**: the same words, on **This guide**.
  void _searchThisGuide() {
    widget.onScopeChanged(GuideFindScope.thisGuide);
    widget.fieldFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final query = widget.query.text;
    final hasQuery = foldQuery(query).isNotEmpty;
    if (!hasQuery) _count = null;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Material(
        key: const ValueKey('user-guide-find'),
        color: theme.colorScheme.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: TextField(
                key: const ValueKey('user-guide-find-field'),
                controller: widget.query,
                focusNode: widget.fieldFocus,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: widget.scope == GuideFindScope.thisGuide
                      ? l10n.userGuideFindHintThisGuide
                      : l10n.userGuideFindHintAllGuides,
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(
                      Radius.circular(AppShapes.radiusFull),
                    ),
                  ),
                  isDense: true,
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          key: const ValueKey('user-guide-find-clear'),
                          icon: const Icon(Icons.close),
                          tooltip: l10n.userGuideFindClear,
                          onPressed: () {
                            widget.query.clear();
                            widget.fieldFocus.requestFocus();
                          },
                        ),
                ),
              ),
            ),
            TabBar(
              controller: _tabs,
              tabs: [
                _FindTab(label: l10n.userGuideFindThisGuide),
                _FindTab(label: l10n.userGuideFindAllGuides),
              ],
            ),
            Expanded(
              child: !hasQuery
                  ? const SizedBox.shrink()
                  : widget.scope == GuideFindScope.thisGuide
                  ? _thisGuide(l10n, query)
                  : FutureBuilder<List<GuideIndexEntry>>(
                      future: _index,
                      builder: (context, snapshot) {
                        final index = snapshot.data;
                        if (snapshot.hasError) {
                          // The guides could not be read. Say so, rather
                          // than claim no heading matches, and still offer
                          // the open guide's text, which is on screen.
                          return _results(l10n.userGuideLoadError, [
                            _SearchTextRow(
                              guideTitle: widget.guideTitle,
                              onTap: _searchThisGuide,
                            ),
                          ]);
                        }
                        if (index == null) {
                          // Nothing to announce until the headings are read.
                          _count = null;
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        return _allGuides(l10n, query, index);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// The results under [count], which is kept for the pending announcement.
  Widget _results(String count, List<Widget> rows) {
    _count = count;
    return _Results(count: count, rows: rows);
  }

  Widget _thisGuide(AppLocalizations l10n, String query) {
    final hits = findInGuide(widget.outline, query);
    final total = hits.fold<int>(0, (sum, hit) => sum + hit.count);
    return _results(
      hits.isEmpty
          ? l10n.userGuideFindNoMatches
          : l10n.userGuideFindMatchCount(
              l10n.userGuideFindMatches(total),
              l10n.userGuideFindSections(hits.length),
            ),
      [
        for (final hit in hits)
          _SectionRow(hit: hit, onTap: () => widget.onSection(hit)),
      ],
    );
  }

  Widget _allGuides(
    AppLocalizations l10n,
    String query,
    List<GuideIndexEntry> index,
  ) {
    final hits = findHeadings(index, query, currentDocId: widget.currentDocId);
    if (hits.isEmpty) {
      return _results(l10n.userGuideFindNoHeadings, [
        _SearchTextRow(guideTitle: widget.guideTitle, onTap: _searchThisGuide),
      ]);
    }
    return _results(l10n.userGuideFindHeadingCount(hits.length), [
      for (final hit in hits)
        _HeadingRow(hit: hit, onTap: () => widget.onHeading(hit)),
    ]);
  }
}

/// How long typing must pause before the result count is announced.
const Duration announceDelay = Duration(milliseconds: 500);

/// A tab label that wraps rather than clips at large text sizes, at least
/// 48 dp tall.
class _FindTab extends StatelessWidget {
  const _FindTab({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Center(child: Text(label, textAlign: TextAlign.center)),
      ),
    );
  }
}

/// The count line, then the rows, separated by thin dividers.
class _Results extends StatelessWidget {
  const _Results({required this.count, required this.rows});

  final String count;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      key: const ValueKey('user-guide-find-results'),
      itemCount: rows.length + 1,
      separatorBuilder: (context, i) =>
          i == 0 ? const SizedBox.shrink() : const Divider(height: 1),
      itemBuilder: (context, i) =>
          i == 0 ? _CountLine(text: count) : rows[i - 1],
    );
  }
}

/// How many results there are. Announced by the panel once typing pauses,
/// so it is not a live region (which would speak on every keystroke).
class _CountLine extends StatelessWidget {
  const _CountLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Text(
        text,
        key: const ValueKey('user-guide-find-count'),
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// [text] with [mark] marked: bold, on the primary-container tint, in the
/// colour drawn for that tint, so the marked letters keep their contrast in
/// every theme and the mark does not rest on colour alone.
TextSpan guideMarkedText(
  BuildContext context,
  String text,
  GuideTextRange mark, {
  TextStyle? style,
}) {
  final scheme = Theme.of(context).colorScheme;
  final start = mark.start.clamp(0, text.length);
  final end = mark.end.clamp(start, text.length);
  return TextSpan(
    style: style,
    children: [
      TextSpan(text: text.substring(0, start)),
      TextSpan(
        text: text.substring(start, end),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: scheme.onPrimaryContainer,
          backgroundColor: scheme.primaryContainer,
        ),
      ),
      TextSpan(text: text.substring(end)),
    ],
  );
}

/// A section of the open guide: heading, snippet, and its match count.
class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.hit, required this.onTap});

  final GuideSectionHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListTile(
      key: ValueKey('user-guide-find-section-${hit.section.slug}'),
      title: Text(
        hit.section.heading,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: _Snippet(hit: hit),
      trailing: Text(
        l10n.userGuideFindMatches(hit.count),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      onTap: onTap,
    );
  }
}

/// A section result's snippet: one line, as drawn, when the match fits on it;
/// otherwise as many lines as the match needs (a long query, large text), so
/// the match itself is never cut off by the ellipsis.
class _Snippet extends StatelessWidget {
  const _Snippet({required this.hit});

  final GuideSectionHit hit;

  /// Enough for a match that starts a little way in and runs long.
  static const int _wrapLines = 4;

  @override
  Widget build(BuildContext context) {
    final span = guideMarkedText(
      context,
      hit.snippet,
      hit.mark,
      style: DefaultTextStyle.of(context).style,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: span,
          maxLines: 1,
          ellipsis: '…',
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final lastShown = painter
            .getPositionForOffset(
              Offset(constraints.maxWidth, painter.height - 1),
            )
            .offset;
        final fits = !painter.didExceedMaxLines || lastShown >= hit.mark.end;
        painter.dispose();
        return Text.rich(
          span,
          key: ValueKey('user-guide-find-snippet-${hit.section.slug}'),
          maxLines: fits ? 1 : _wrapLines,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

/// A heading of any guide, with the guide's name underneath.
class _HeadingRow extends StatelessWidget {
  const _HeadingRow({required this.hit, required this.onTap});

  final GuideHeadingHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      key: ValueKey('user-guide-find-heading-${hit.docId}#${hit.section.slug}'),
      title: Text.rich(guideMarkedText(context, hit.section.heading, hit.mark)),
      subtitle: Text(
        hit.guideTitle,
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      onTap: onTap,
    );
  }
}

/// The All guides row shown when no heading matches: search the open guide's
/// text for the same words instead.
class _SearchTextRow extends StatelessWidget {
  const _SearchTextRow({required this.guideTitle, required this.onTap});

  final String guideTitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return ListTile(
      key: const ValueKey('user-guide-find-search-text'),
      leading: Icon(Icons.search, color: primary),
      title: Text(
        l10n.userGuideFindSearchText,
        style: TextStyle(color: primary, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        guideTitle,
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      ),
      onTap: onTap,
    );
  }
}
