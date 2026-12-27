import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../diagnostics/error_log.dart';
import '../../theme/app_spacing.dart';
import '../../utils/launch_external_url.dart';
import '../../utils/perform_route_observer.dart';
import '../../widgets/app_shortcuts.dart';
import 'user_guide_doc_view.dart';
import 'user_guide_docs.dart';
import 'user_guide_find_panel.dart';
import 'user_guide_keyboard_passages.dart';
import 'user_guide_search.dart';

/// The guide's own commands, for callers above it: the app shell runs
/// [openFind] for Ctrl/Cmd-F while the guide is the destination showing
/// (#3086), and so does the page About pushes the guide on when there is no
/// shell to host it (`PageSearchScope`).
///
/// Returns whether a guide took it, as `CollectionCommands` does: a guide that
/// has not loaded, or could not, has no Find, so the key falls through to
/// Quick search.
class GuideCommands {
  _UserGuideScreenState? _screen;

  /// Opens Find with the keyboard focus in its field, or moves the focus back
  /// to the field if Find is already open.
  bool openFind() => _screen?._openFindFromKey() ?? false;
}

/// The in-app **User Guide**: an offline reader for the bundled user
/// documentation (`assets/docs/user`, mirrored from `docs/user`).
///
/// Rendered as a persistent destination inside [AppShell]'s content area, so the shell's navigation chrome stays visible
/// while the guide is open. Opens on the documentation hub
/// ([kUserGuideHomeDoc]) and keeps an in-panel navigation stack: tapping a link
/// to another bundled guide pushes it here and the in-content back affordance
/// returns to the previous guide. Links to not-yet-written guides surface a
/// brief message; external and non-bundled repo links open in the browser via
/// [launchExternalUrl]. Nothing is fetched from the network to render a guide.
///
/// **Find** (#3086), from the header's Find button or Ctrl/Cmd-F, searches the
/// open guide's text by section, or the headings of every guide
/// ([GuideFindPanel]). Each history entry keeps the reader's place
/// ([GuideReadingPoint]) when they leave it, so Back returns to the passage
/// they were reading, and to the Find they chose a heading from.
///
/// On a phone the guides leave out their passages about a hardware keyboard
/// ([guideShowsKeyboard]), in the text and in Find alike.
class UserGuideScreen extends StatefulWidget {
  const UserGuideScreen({
    super.key,
    this.bundle,
    this.initialDoc,
    this.isActive = true,
    this.commands,
  });

  /// Asset bundle to load guides from; defaults to the root bundle. A test
  /// seam for injecting a fixture bundle.
  final AssetBundle? bundle;

  /// The guide to open on; defaults to the hub ([kUserGuideHomeDoc]).
  final String? initialDoc;

  /// Whether this is the current shell destination. Because the guide is kept
  /// alive in an [IndexedStack], an offscreen instance must not intercept the
  /// system back gesture; only the active guide with in-panel history does.
  final bool isActive;

  /// Reaches this guide's Find from Ctrl/Cmd-F outside the guide's own view:
  /// the app shell's, or the page About pushes the guide on.
  final GuideCommands? commands;

  @override
  State<UserGuideScreen> createState() => _UserGuideScreenState();
}

class _UserGuideScreenState extends State<UserGuideScreen>
    with WidgetsBindingObserver {
  late final Future<UserGuideDocs> _docsFuture;
  UserGuideDocs? _docs;
  late final List<_GuideRef> _stack;
  Future<_GuideBody>? _bodyFuture;

  /// Increments on every anchor request so following the *same* in-page link
  /// twice scrolls again rather than being ignored as "no change".
  int _anchorRequest = 0;

  /// Whether Find covers the guide. The guide stays laid out underneath, so
  /// closing Find leaves the reader where they were.
  bool _findOpen = false;
  GuideFindScope _findScope = GuideFindScope.thisGuide;
  final TextEditingController _findQuery = TextEditingController();
  final FocusNode _findButton = FocusNode(debugLabel: 'user guide find');
  final FocusNode _findField = FocusNode(debugLabel: 'user guide find field');

  /// The sections of each guide read so far, by doc id.
  Map<String, GuideOutline> _outlines = {};

  /// Every guide's headings, read the first time **All guides** is used.
  Future<List<GuideIndexEntry>>? _index;

  /// Whether the guides are read with their keyboard passages; `null` until
  /// the first [didChangeDependencies].
  bool? _showKeyboard;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.commands?._screen = this;
    _stack = [_GuideRef(widget.initialDoc ?? kUserGuideHomeDoc)];
    _docsFuture = UserGuideDocs.load(widget.bundle).then((docs) {
      _docs = docs;
      _loadCurrent();
      return docs;
    });
    // The FutureBuilder shows the unavailable state; log the failure here,
    // once, rather than in its builder, which reruns on every rebuild.
    _docsFuture.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'user_guide_screen._loadDocs',
        );
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateShowKeyboard();
  }

  /// The platform reports the display and the window separately, in either
  /// order, and a change of display alone rebuilds nothing.
  @override
  void didChangeMetrics() {
    if (_showKeyboard != null && guideShowsKeyboard(context) != _showKeyboard) {
      setState(_updateShowKeyboard);
    }
  }

  /// Notes whether this is a phone, and if that has changed (a foldable opened
  /// or closed, or the window moved to another display), reads the guide again.
  void _updateShowKeyboard() {
    final show = guideShowsKeyboard(context);
    final before = _showKeyboard;
    if (before == show) return;
    _showKeyboard = show;
    // The first call comes before the bundle can have loaded, so before any
    // guide is read.
    if (before == null) return;
    // Come back at the reader's place, measured here while the old layout is
    // still standing.
    final reading = _currentRef.viewKey.currentState?.readingPoint();
    if (reading != null) _currentRef.reading = reading;
    // A new map, not a cleared one: a read of every guide that is still
    // running fills the map it started with.
    _outlines = {};
    _index = null;
    _loadCurrent();
  }

  @override
  void didUpdateWidget(UserGuideScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.commands != widget.commands) {
      if (oldWidget.commands?._screen == this) {
        oldWidget.commands?._screen = null;
      }
      widget.commands?._screen = this;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.commands?._screen == this) widget.commands?._screen = null;
    _findQuery.dispose();
    _findButton.dispose();
    _findField.dispose();
    super.dispose();
  }

  _GuideRef get _currentRef => _stack.last;

  String get _current => _currentRef.docId;

  bool get _canGoBackInPanel => _stack.length > 1;

  /// Starts reading the guide at the top of the stack. Resolving the title from
  /// the same read as the body keeps the header and the prose in step, so the
  /// panel never shows one guide's title above another's text.
  void _loadCurrent() {
    _shownDocId = null;
    final docs = _docs;
    if (docs == null) return;
    final docId = _current;
    _bodyFuture = docs
        .read(docId, showKeyboard: _showKeyboard!)
        .then(
          (data) => _GuideBody(
            docId: docId,
            data: data,
            title:
                UserGuideDocs.titleFromMarkdown(data) ??
                UserGuideDocs.labelForDoc(docId),
          ),
        );
    // A guide that cannot be read shows the unavailable state, which handles
    // the display; the read can fail before that builder listens, so handle it
    // here rather than let it reach the zone as uncaught, and log it once per
    // read (the builder reruns on every rebuild, so it must not log).
    _bodyFuture!.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'user_guide_screen._loadCurrent',
        );
      },
    );
  }

  /// Returns to the previous guide in the in-panel stack. Only reachable while
  /// there is history (the back affordance is hidden at the hub), so there is
  /// nothing to pop out to — the guide is a shell destination, not a route.
  void _handleBack() {
    if (_canGoBackInPanel) setState(_popEntry);
  }

  /// Leaves the top history entry for the one under it, which comes back at
  /// the reader's place, and with the Find they left it from, if any.
  void _popEntry() {
    _stack.removeLast();
    final find = _currentRef.find;
    _currentRef.find = null;
    if (find != null) {
      _findQuery.text = find.query;
      _findScope = find.scope;
      _findOpen = true;
      // Back to the Find the reader left: the keyboard goes back in its field.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _findOpen) _findField.requestFocus();
      });
    } else {
      _closeFindState();
    }
    _loadCurrent();
  }

  /// Pushes [ref], first noting where the reader is in the entry they leave,
  /// and the Find they left it from ([find]).
  void _pushEntry(_GuideRef ref, {_FindMemory? find}) {
    final leaving = _currentRef;
    leaving.reading = leaving.viewKey.currentState?.readingPoint();
    leaving.find = find;
    _stack.add(ref);
    _anchorRequest++;
    _loadCurrent();
  }

  // --- Find ------------------------------------------------------------------

  /// The guide whose text is on screen, once it has loaded; `null` while one
  /// is loading or after one failed to.
  String? _shownDocId;

  /// Whether the guide on screen has loaded, so there is something to find in.
  bool get _canFind => _shownDocId != null && _shownDocId == _current;

  bool _openFindFromKey() {
    if (!_canFind) return false;
    if (_findOpen) {
      _findField.requestFocus();
    } else {
      _openFind();
    }
    return true;
  }

  void _openFind() {
    setState(() {
      _findOpen = true;
      _findScope = GuideFindScope.thisGuide;
      _findQuery.clear();
    });
    // The field's autofocus gives way to focus already held elsewhere in the
    // scope (the tab the reader chose), so ask for it outright.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _findOpen) _findField.requestFocus();
    });
  }

  void _closeFindState() {
    _findOpen = false;
    _findScope = GuideFindScope.thisGuide;
    _findQuery.clear();
  }

  /// Closes Find and returns the keyboard focus to the Find button.
  void _closeFind() {
    setState(_closeFindState);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _findButton.requestFocus();
    });
  }

  void _toggleFind() => _findOpen ? _closeFind() : _openFind();

  void _announce(String message) {
    if (!mounted) return;
    SemanticsService.sendAnnouncement(
      View.of(context),
      message,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
  }

  /// A This guide result: closes Find and scrolls to the section, as an
  /// in-page link does.
  void _openSection(GuideSectionHit hit, String guideTitle) {
    setState(() {
      _closeFindState();
      _stack[_stack.length - 1] = _GuideRef(
        _current,
        anchor: hit.section.slug,
        viewKey: _currentRef.viewKey,
      );
      _anchorRequest++;
    });
    _announce(
      AppLocalizations.of(
        context,
      ).userGuideFindOpened(hit.section.heading, guideTitle),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _findButton.requestFocus();
    });
  }

  /// An All guides result: opens that guide at that heading as a new Back
  /// entry, so Back returns here and to this Find.
  void _openHeading(GuideHeadingHit hit) {
    final memory = _FindMemory(_findQuery.text, _findScope);
    setState(() {
      _pushEntry(_GuideRef(hit.docId, anchor: hit.section.slug), find: memory);
      _closeFindState();
    });
    _announce(
      AppLocalizations.of(
        context,
      ).userGuideFindOpened(hit.section.heading, hit.guideTitle),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _findButton.requestFocus();
    });
  }

  /// Every guide's headings for **All guides**, read once. A failed read is
  /// not kept, so the next search tries again.
  Future<List<GuideIndexEntry>> _guideIndex(AppLocalizations l10n) {
    final existing = _index;
    if (existing != null) return existing;
    final loading = _index = _loadIndex(l10n);
    loading.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        logCaughtError(
          error,
          stackTrace,
          source: 'user_guide_screen._guideIndex',
        );
        if (identical(_index, loading)) _index = null;
      },
    );
    return loading;
  }

  /// Every bundled guide's sections and name, for **All guides**. Read once,
  /// from the bundle, in memory.
  Future<List<GuideIndexEntry>> _loadIndex(AppLocalizations l10n) async {
    final docs = _docs!;
    final outlines = _outlines;
    final showKeyboard = _showKeyboard!;
    final entries = <GuideIndexEntry>[];
    for (final docId in docs.docIds) {
      final outline = outlines[docId] ??= GuideOutline.parse(
        await docs.read(docId, showKeyboard: showKeyboard),
      );
      entries.add((
        docId: docId,
        title: _guideName(l10n, docId, outline),
        outline: outline,
      ));
    }
    return entries;
  }

  /// The name a guide is shown under: the hub keeps its localized name, and
  /// every other guide is named by its own first heading.
  String _guideName(
    AppLocalizations l10n,
    String docId,
    GuideOutline? outline,
  ) {
    if (docId == kUserGuideHomeDoc) return l10n.userGuideTitle;
    for (final section in outline?.sections ?? const <GuideSection>[]) {
      if (section.level == 1) return section.heading;
    }
    return UserGuideDocs.labelForDoc(docId);
  }

  void _openLink(String href) {
    final docs = _docs;
    if (docs == null) return;
    final target = docs.resolveLink(_current, href);
    switch (target) {
      case GuideInternalLink(:final docId, :final fragment):
        if (docId == _current) {
          // An in-page link: stay put and scroll to the heading rather than
          // stacking the guide on top of itself.
          if (fragment != null && fragment.isNotEmpty) {
            setState(() {
              _stack[_stack.length - 1] = _GuideRef(
                docId,
                anchor: fragment,
                viewKey: _currentRef.viewKey,
              );
              _anchorRequest++;
            });
          }
        } else {
          setState(() => _pushEntry(_GuideRef(docId, anchor: fragment)));
        }
      case GuideMissingLink(:final label):
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context).userGuideMissing(label),
              ),
            ),
          );
      case GuideExternalLink(:final url):
        launchExternalUrl(context, url);
    }
  }

  /// The header title: the hub keeps its localized name, and every other guide
  /// is titled by its own first heading (falling back to a name derived from
  /// the file if a guide somehow has none).
  String _titleFor(AppLocalizations l10n, _GuideBody? body) {
    if (_current == kUserGuideHomeDoc) return l10n.userGuideTitle;
    if (body != null && body.docId == _current) return body.title;
    return UserGuideDocs.labelForDoc(_current);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      // While the active guide has in-panel history, intercept back so the
      // first "back" returns to the previous guide. An offscreen (kept-alive)
      // guide never intercepts, so back behaves normally on other destinations.
      // Open Find is closed by back too, before any history is rewound.
      canPop: !(widget.isActive && (_findOpen || _canGoBackInPanel)),
      onPopInvokedWithResult: (didPop, result) {
        // Only the active guide consumes back to rewind its in-panel stack; an
        // offscreen (kept-alive) instance must ignore back presses handled by
        // another destination so it never mutates its stack while hidden.
        if (didPop || !widget.isActive) return;
        if (_findOpen) {
          _closeFind();
        } else if (_canGoBackInPanel) {
          setState(_popEntry);
        }
      },
      // Reserve the safe-area insets within the widget itself so the header
      // stops below the status bar / Dynamic Island on the in-shell path
      // (AppShell's IndexedStack, which has no AppBar to consume the top inset),
      // matching the other destinations, and so the scrollable body doesn't run
      // under the home indicator / gesture bar on hosts without a bottom nav
      // (the pushed Settings > About route and the wide rail layout). On the
      // narrow shell the Scaffold's bottomNavigationBar already consumes the
      // bottom inset, so this stays a no-op there rather than double-insetting.
      // Making the embeddable guide self-inset keeps it consistent regardless of
      // where it is hosted, so callers don't need to wrap it in a SafeArea.
      child: SafeArea(
        child: FutureBuilder<UserGuideDocs>(
          future: _docsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return _frame(
                l10n,
                body: const Center(child: CircularProgressIndicator()),
              );
            }
            final docs = snapshot.data;
            if (snapshot.hasError || docs == null || docs.isEmpty) {
              return _frame(l10n, body: _unavailable());
            }
            return _buildDoc();
          },
        ),
      ),
    );
  }

  /// The guide's chrome: the header (title + in-panel back) above [body].
  Widget _frame(
    AppLocalizations l10n, {
    required Widget body,
    _GuideBody? doc,
  }) {
    return Column(
      key: const ValueKey('user-guide-screen'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _GuideHeader(
          title: _titleFor(l10n, doc),
          onBack: _canGoBackInPanel ? _handleBack : null,
          findOpen: _findOpen,
          findFocus: _findButton,
          onFind: doc == null ? null : _toggleFind,
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _unavailable() => _UnavailableState(
    onOpenOnline: () => launchExternalUrl(context, kUserGuideOnlineUrl),
  );

  Widget _buildDoc() {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<_GuideBody>(
      // Key the read on the history entry so navigation reloads, and each
      // entry gets a view of its own, which starts at its anchor or its
      // reader's place.
      key: ObjectKey(_currentRef.viewKey),
      future: _bodyFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _frame(
            l10n,
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        final body = snapshot.data;
        if (snapshot.hasError || body == null) {
          _shownDocId = null;
          return _frame(l10n, body: _unavailable());
        }
        _shownDocId = body.docId;
        final ref = _currentRef;
        final guideTitle = _titleFor(l10n, body);
        final view = UserGuideDocView(
          key: ref.viewKey,
          docId: body.docId,
          data: body.data,
          anchor: ref.anchor,
          anchorRequest: _anchorRequest,
          restore: ref.reading,
          onTapLink: _openLink,
        );
        // Ctrl/Cmd-F with the focus inside a loaded guide opens its Find
        // wherever the guide is hosted (the shell also routes the key here
        // when the focus is elsewhere on the Guide tab). Only a loaded guide
        // has the action: an action that is there but disabled would still
        // swallow the key, so a guide that failed to load leaves it to the
        // app's own action, Quick search. While a program or dance is being
        // performed the key does nothing here, as the app's own action does
        // nothing then (`PageSearchScope`).
        return Actions(
          actions: {
            FocusSearchIntent: CallbackAction<FocusSearchIntent>(
              onInvoke: (_) {
                if (PerformRouteObserver.performingOf(context)) return null;
                return _openFindFromKey();
              },
            ),
          },
          child: _frame(
            l10n,
            doc: body,
            body: Stack(
              fit: StackFit.expand,
              children: [
                // Laid out but hidden while Find covers it, so its place is
                // kept and an anchor or reading point can still be found.
                Offstage(
                  offstage: _findOpen,
                  child: ExcludeFocus(excluding: _findOpen, child: view),
                ),
                if (_findOpen)
                  GuideFindPanel(
                    query: _findQuery,
                    scope: _findScope,
                    onScopeChanged: (scope) =>
                        setState(() => _findScope = scope),
                    guideTitle: guideTitle,
                    // Parsed the first time Find opens on this guide, not when
                    // the guide is read.
                    outline: _outlines[body.docId] ??= GuideOutline.parse(
                      body.data,
                    ),
                    currentDocId: body.docId,
                    index: () => _guideIndex(l10n),
                    fieldFocus: _findField,
                    onSection: (hit) => _openSection(hit, guideTitle),
                    onHeading: _openHeading,
                    onClose: _closeFind,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// One entry in the panel's in-guide navigation stack: which guide, which
/// heading (if the link that got here named one), and, once the reader has
/// left it, where they were and the Find they left from.
class _GuideRef {
  _GuideRef(
    this.docId, {
    this.anchor,
    GlobalKey<UserGuideDocViewState>? viewKey,
  }) : viewKey = viewKey ?? GlobalKey<UserGuideDocViewState>();

  final String docId;
  final String? anchor;

  /// The entry's own doc view, to read the reader's place from.
  final GlobalKey<UserGuideDocViewState> viewKey;

  /// Where the reader was when they left this entry. In memory only.
  GuideReadingPoint? reading;

  /// The Find the reader left this entry from, reopened by Back.
  _FindMemory? find;
}

/// A Find to reopen: what was typed and which tab was showing.
class _FindMemory {
  const _FindMemory(this.query, this.scope);

  final String query;
  final GuideFindScope scope;
}

/// A loaded guide: its Markdown plus the title read from its first heading.
class _GuideBody {
  const _GuideBody({
    required this.docId,
    required this.data,
    required this.title,
  });

  final String docId;
  final String data;
  final String title;
}

/// The slim in-content header for the embedded guide: the current guide's title
/// plus an in-panel back affordance shown **only** when there is history to go
/// back to. There is no "close" affordance — the guide is a persistent shell
/// destination, so the shell nav (not this header) is how you leave it.
class _GuideHeader extends StatelessWidget {
  const _GuideHeader({
    required this.title,
    required this.findOpen,
    required this.findFocus,
    this.onBack,
    this.onFind,
  });

  final String title;

  /// Returns to the previous guide; `null` at the hub (no history), which hides
  /// the back button.
  final VoidCallback? onBack;

  /// Whether Find is open: the Find button then closes it.
  final bool findOpen;

  /// The Find button's focus, which Esc returns to.
  final FocusNode findFocus;

  /// Opens or closes Find; `null` until a guide has loaded, which hides the
  /// button.
  final VoidCallback? onFind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.xs,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                if (onBack != null)
                  IconButton(
                    key: const ValueKey('user-guide-back'),
                    icon: const Icon(Icons.arrow_back),
                    tooltip: AppLocalizations.of(context).commonBack,
                    onPressed: onBack,
                  )
                else
                  const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    title,
                    key: const ValueKey('user-guide-title'),
                    style: theme.textTheme.titleLarge,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onFind != null)
                  IconButton(
                    key: const ValueKey('user-guide-find-button'),
                    focusNode: findFocus,
                    icon: Icon(findOpen ? Icons.close : Icons.search),
                    tooltip: findOpen
                        ? AppLocalizations.of(context).userGuideFindClose
                        : AppLocalizations.of(context).userGuideFind,
                    onPressed: onFind,
                  ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
        ],
      ),
    );
  }
}

/// Shown if the bundled guides can't be loaded (e.g. a broken build). Offers a
/// link to the online documentation as a fallback — the only place in the
/// guide that reaches the network, and only on explicit tap.
class _UnavailableState extends StatelessWidget {
  const _UnavailableState({required this.onOpenOnline});

  final VoidCallback onOpenOnline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.help_outline,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context).userGuideLoadError,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('user-guide-open-online'),
              onPressed: onOpenOnline,
              icon: const Icon(Icons.open_in_new),
              label: Text(AppLocalizations.of(context).userGuideOpenOnline),
            ),
          ],
        ),
      ),
    );
  }
}
