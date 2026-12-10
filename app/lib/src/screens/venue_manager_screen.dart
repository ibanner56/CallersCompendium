import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/repositories_scope.dart';
import '../diagnostics/error_log.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_error_view.dart';
import '../widgets/link_typed_venues_offer.dart';
import '../theme/app_spacing.dart';
import '../utils/confirm_delete.dart';
import '../utils/undo_snack_bar.dart';
import 'venue_editor_sheet.dart';
import '../widgets/adaptive_fab.dart';

/// A full-screen manager to browse, search, create, edit, and delete the
/// reusable [Venue] records. Reached from Settings ▸ Venues.
///
/// Deletion is **soft**, offers Undo, and is guarded: the repository throws
/// when a venue is still referenced by a live program's `venueId`. That guard
/// error is caught and surfaced as a friendly message rather than crashing
/// (the user must unlink the venue from those programs first), and no Undo is
/// offered for a delete that did not happen.
///
/// `VenueRepository.delete` tombstones via `stampExistenceTransition` unless
/// `permanent: true`, which this screen never passes, and Undo calls
/// `VenueRepository.restore` on the same row. Venues have no entry in the
/// recently-deleted screen, so the prompt is marked `onlyWayBack`: a later
/// Undo prompt carries this Undo rather than replacing it (see
/// `showUndoSnackBar`). Once no prompt holds it any more, nothing in the app
/// brings the venue back, while the row itself survives.
///
/// The distinction is load-bearing in both directions: the tombstone write is
/// what re-emits on the watched stream below (a hard delete would too, but the
/// row would be gone rather than filtered), and a surviving row is data that
/// export and any future device sync must account for. Reads filter
/// `deleted_at IS NULL`, so a deleted venue is absent from every list here.
class VenueManagerScreen extends StatefulWidget {
  const VenueManagerScreen({super.key});

  @override
  State<VenueManagerScreen> createState() => _VenueManagerScreenState();
}

class _VenueManagerScreenState extends State<VenueManagerScreen> {
  final TextEditingController _searchController = TextEditingController();

  late CompendiumRepositories _repos;
  bool _started = false;
  bool _loading = true;
  Object? _error;
  List<Venue> _venues = const [];
  String _query = '';

  /// The live venue catalogue (issue #768).
  ///
  /// Replaces a one-shot read plus a `_load()` after each of this screen's own
  /// writes. That worked only because this screen was the sole writer of the
  /// table while it was mounted — a property of where it happens to be mounted
  /// rather than of the code, and precisely the assumption that broke for the
  /// kept-alive Collection and Programs lists when their parenting changed
  /// underneath it.
  StreamSubscription<List<Venue>>? _venuesSub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _repos = RepositoriesScope.of(context);
      _subscribe();
    }
  }

  void _subscribe() {
    _venuesSub = _repos.venues.watchAll().listen(
      (venues) {
        if (!mounted) return;
        setState(() {
          _venues = venues;
          _loading = false;
          _error = null;
        });
      },
      onError: (Object error, StackTrace stackTrace) {
        if (kDebugMode) {
          debugPrint('Could not load venues: $error\n$stackTrace');
        }
        logCaughtError(
          error,
          stackTrace,
          source: 'venue_manager_screen._subscribe',
        );
        if (!mounted) return;
        setState(() {
          _error = error;
          _loading = false;
        });
      },
    );
  }

  /// Retry after a load error. The stream may have terminated with it, so the
  /// old subscription is cancelled and a new one opened rather than waiting for
  /// an emit a closed source will never produce.
  void _retry() {
    unawaited(_venuesSub?.cancel());
    _venuesSub = null;
    setState(() {
      _loading = true;
      _error = null;
    });
    _subscribe();
  }

  @override
  void dispose() {
    unawaited(_venuesSub?.cancel());
    _searchController.dispose();
    super.dispose();
  }

  List<Venue> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _venues;
    return _venues
        .where((v) => v.displayName.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _create() async {
    final repos = _repos;
    // The sheet writes before it closes, and stays open if the write fails.
    final created = await VenueEditorSheet.show(
      context,
      save: (venue) => repos.venues.upsert(venue, localUserEdit: true),
    );
    if (created == null || !mounted) return;
    // No reload: the upsert writes `venues`, which this screen watches.
    if (!mounted) return;
    await offerToLinkTypedVenues(context, venues: [created]);
  }

  Future<void> _edit(Venue venue) async {
    final repos = _repos;
    // The sheet writes before it closes, and stays open if the write fails.
    // No reload: the upsert writes `venues`, which this screen watches.
    await VenueEditorSheet.show(
      context,
      initial: venue,
      save: (edited) => repos.venues.upsert(edited, localUserEdit: true),
    );
  }

  /// Deletes [venue] at once and offers Undo, asking first only when
  /// "Confirm before delete" is on (see `confirm_delete.dart`). A venue still
  /// linked to a program is not deleted: the repository refuses, and the
  /// snackbar says why instead.
  Future<void> _delete(Venue venue) async {
    if (!await confirmDeleteIfEnabled(context, itemLabel: venue.name)) return;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    final repos = _repos;
    try {
      await repos.venues.delete(venue.id);
    } on StateError catch (e, stackTrace) {
      // The delete guard fired: the venue is still linked to one or more
      // programs. Surface a friendly, actionable message instead of crashing.
      logCaughtError(e, stackTrace, source: 'venue_manager_screen._delete');
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          key: const ValueKey('venue-delete-blocked'),
          content: Text(l10n.venueManagerDeleteBlocked(venue.name)),
        ),
      );
      return;
    }
    // No reload: the delete tombstones the row in `venues`, which this screen
    // watches, so the list drops it without being told, and Undo's restore
    // brings it back the same way.
    showUndoSnackBar(
      messenger,
      key: const ValueKey('venue-delete-undo-snackbar'),
      actionKey: const ValueKey('venue-delete-undo'),
      // Nothing else brings it back: a later prompt carries this Undo.
      onlyWayBack: true,
      message: l10n.commonDeletedSnack(venue.name),
      undoLabel: l10n.commonUndo,
      undoFailedMessage: l10n.commonUndoFailed,
      accessibleNavigation: accessibleNavigation,
      onUndo: () => repos.venues.restore(venue.id, at: DateTime.now().toUtc()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.venueManagerTitle)),
      // The floating New is for a list: the empty state carries its own New
      // venue button, so it waits until there is a venue.
      floatingActionButton: _loading || _error != null || _venues.isEmpty
          ? null
          : adaptiveExtendedFab(
              context,
              key: const ValueKey('venue-manager-add'),
              heroTag: 'venue-manager-add',
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: l10n.venueNew,
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: TextField(
              key: const ValueKey('venue-manager-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.venueManagerSearchHint,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: l10n.venueManagerClearSearchTooltip,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return LoadErrorView(
        icon: LoadErrorView.errorGlyph(context),
        message: l10n.venueLoadError,
        onRetry: _retry,
      );
    }
    if (_venues.isEmpty) {
      return EmptyState(
        key: const ValueKey('venue-manager-empty'),
        icon: EmptyState.glyph(context, Icons.place_outlined),
        title: l10n.venueManagerEmptyTitle,
        body: l10n.venueManagerEmptyBody,
        actions: [
          FilledButton.icon(
            key: const ValueKey('venue-manager-empty-add'),
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: Text(l10n.venueNew),
          ),
        ],
      );
    }
    final filtered = _filtered;
    if (filtered.isEmpty) {
      return Center(
        key: const ValueKey('venue-manager-no-matches'),
        child: Text(l10n.venueManagerNoMatches),
      );
    }
    return ListView.builder(
      // Lets the last venue scroll clear of the floating New venue.
      padding: const EdgeInsets.only(bottom: AppSpacing.fabClearance),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final venue = filtered[index];
        return ListTile(
          key: ValueKey('venue-manager-tile-${venue.id}'),
          leading: const Icon(Icons.place_outlined),
          title: Text(venue.name),
          subtitle: venue.displayName == venue.name
              ? null
              : Text(venue.displayName),
          onTap: () => _edit(venue),
          trailing: IconButton(
            key: ValueKey('venue-manager-delete-${venue.id}'),
            tooltip: l10n.venueManagerDeleteTooltip(venue.name),
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(venue),
          ),
        );
      },
    );
  }
}
