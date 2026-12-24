import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/repositories_scope.dart';
import '../data/soft_delete_retention.dart';
import '../widgets/empty_state.dart';
import '../widgets/load_error_view.dart';
import '../widgets/setting_link_line.dart';
import '../diagnostics/error_log.dart';
import '../sync/sync_scope.dart';
import '../utils/confirm_delete.dart';
import 'settings/settings_links.dart';

/// Per-entity configuration for [RecentlyDeletedScreen].
///
/// Captures everything that differs between the dances and programs
/// "Recently deleted" screens — the entity accessors, the repository calls,
/// the retention window, and the copy — so the screen itself stays generic and
/// the two entry points ([RecentlyDeletedScreen.dances] /
/// [RecentlyDeletedScreen.programs]) are thin wrappers over the shared shape.
@immutable
class RecentlyDeletedConfig<T> {
  const RecentlyDeletedConfig({
    required this.pluralNoun,
    required this.initialRetention,
    this.loadRetention,
    required this.loadDeleted,
    required this.restore,
    required this.permanentlyDelete,
    required this.idOf,
    required this.titleOf,
    required this.deletedAtOf,
    required this.restoredMessage,
    required this.loadingLabel,
    this.emptyKept,
    required this.emptyRetention,
  });

  /// Developer-only lower-case plural entity noun ("dances" / "programs") used
  /// in the debug assert message below. Not user-facing (never localized).
  final String pluralNoun;

  /// Retention window shown on the first frame, before [loadRetention] (if any)
  /// resolves. `null` means "never auto-purge" (no countdown).
  final Duration? initialRetention;

  /// Optional resolver for the user-configurable retention window. When `null`
  /// the [initialRetention] is used unchanged (a fixed window).
  final Future<Duration?> Function(CompendiumRepositories repos)? loadRetention;

  /// Loads the soft-deleted items (those with a non-null `deletedAt`), leaving
  /// out any the user has already permanently deleted ([isPermanentlyDeleted]):
  /// those Device Sync has published stay on disk as a blank deletion record
  /// (LIFE-2), which is nothing the user can restore.
  ///
  /// Contract: implementations MUST filter out non-deleted items — the screen
  /// renders each item's purge-ETA from its `deletedAt` and asserts it is
  /// non-null.
  final Future<List<T>> Function(CompendiumRepositories repos) loadDeleted;

  /// Restores [item] to the active collection, and says whether it is live
  /// again. `false` means nothing was restored: a peer permanently deleted
  /// (blanked) the item, or it is gone, since the list was loaded. The
  /// repositories' own `restore` returns quietly for those, so this reads the
  /// outcome back rather than trusting that the call ran.
  final Future<bool> Function(CompendiumRepositories repos, T item) restore;

  /// Permanently deletes [item], and says what that did: erased it, or (once
  /// Device Sync has published it) blanked it down to a deletion record.
  final Future<PermanentDeletion> Function(CompendiumRepositories repos, T item)
  permanentlyDelete;

  final String Function(T item) idOf;
  final String Function(T item) titleOf;

  /// The item's soft-delete timestamp. Guaranteed non-null for every item
  /// [loadDeleted] returns; the screen asserts this before using it.
  final DateTime? Function(T item) deletedAtOf;

  /// Snackbar copy shown after a successful restore, given the item title.
  final String Function(AppLocalizations l10n, String title) restoredMessage;

  /// Accessibility label for the loading spinner (whole localized phrase).
  final String Function(AppLocalizations l10n) loadingLabel;

  /// Empty-state copy when auto-purge is off ("Never"). Required whenever
  /// [loadRetention] can resolve to `null`.
  final String Function(AppLocalizations l10n)? emptyKept;

  /// Empty-state copy given the configured retention window in days.
  final String Function(AppLocalizations l10n, int days) emptyRetention;
}

/// Shows soft-deleted items with their purge-ETA and individual Restore and
/// Permanently delete actions (`docs/design/ux.md` cross-cutting rule:
/// undo/soft-delete everywhere, with a deleted dance or program kept here for
/// the retention window).
///
/// A single generic implementation backs both the dances
/// ([RecentlyDeletedScreen.dances]) and programs
/// ([RecentlyDeletedScreen.programs]) screens; the per-entity differences live
/// in [RecentlyDeletedConfig].
///
/// For both kinds the retention window is the user-configurable one (ROADMAP
/// G.4): 30 / 90 days, or "Never" (kept until manually removed). The purge-ETA
/// and empty-state copy reflect the configured window so they never contradict
/// what the startup sweep actually does.
///
/// An empty state is shown when no items are pending deletion.
class RecentlyDeletedScreen<T> extends StatefulWidget {
  const RecentlyDeletedScreen({super.key, required this.config, this.onClose});

  final RecentlyDeletedConfig<T> config;
  final VoidCallback? onClose;

  /// The dances "Recently deleted" screen.
  static RecentlyDeletedScreen<Dance> dances({
    Key? key,
    VoidCallback? onClose,
  }) => RecentlyDeletedScreen<Dance>(
    key: key,
    config: danceRecentlyDeletedConfig,
    onClose: onClose,
  );

  /// The programs "Recently deleted" screen.
  static RecentlyDeletedScreen<Program> programs({
    Key? key,
    VoidCallback? onClose,
  }) => RecentlyDeletedScreen<Program>(
    key: key,
    config: programRecentlyDeletedConfig,
    onClose: onClose,
  );

  @override
  State<RecentlyDeletedScreen<T>> createState() =>
      _RecentlyDeletedScreenState<T>();
}

class _RecentlyDeletedScreenState<T> extends State<RecentlyDeletedScreen<T>> {
  /// The configured retention window, or `null` for "never auto-purge". Seeded
  /// with [RecentlyDeletedConfig.initialRetention] so the first frame is
  /// correct for the common case; replaced once the persisted setting resolves
  /// (when the config supplies a resolver).
  Duration? _retention;

  late CompendiumRepositories _repos;
  Future<List<T>>? _future;

  RecentlyDeletedConfig<T> get _config => widget.config;

  @override
  void initState() {
    super.initState();
    _retention = widget.config.initialRetention;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_future == null) {
      _repos = RepositoriesScope.of(context);
      _loadRetention();
      _reload();
    }
  }

  void _loadRetention() {
    final loader = _config.loadRetention;
    if (loader == null) return;
    loader(_repos)
        .then((resolved) {
          if (!mounted) return;
          setState(() => _retention = resolved);
        })
        .catchError((_) {
          /* diagnostics: silent — retention setting read failed; keeps seeded default. */
        });
  }

  void _reload() {
    final future = _config.loadDeleted(_repos);
    // A side chain, so the error still reaches the FutureBuilder's error state.
    future.then<void>(
      (_) {},
      onError: (Object e, StackTrace st) {
        logCaughtError(e, st, source: 'recently_deleted_screen._reload');
      },
    );
    setState(() {
      _future = future;
    });
  }

  Future<void> _restore(T item) async {
    final restored = await _config.restore(_repos, item);
    if (!mounted) return;
    // Not restored (blanked or removed elsewhere): claim nothing, as
    // [_permanentDelete] does for `PermanentDeletion.none`. The reload drops
    // the row.
    if (restored) {
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_config.restoredMessage(l10n, _config.titleOf(item))),
        ),
      );
    }
    _reload();
  }

  Future<void> _permanentDelete(T item) async {
    final l10n = AppLocalizations.of(context);
    final title = _config.titleOf(item);
    final confirmed = await confirmPermanentDelete(
      context,
      title: l10n.recentlyDeletedDeleteTitle,
      body: l10n.recentlyDeletedDeleteBody(title),
      confirmLabel: l10n.recentlyDeletedDeleteConfirm,
    );
    if (!confirmed || !mounted) return;
    final outcome = await _config.permanentlyDelete(_repos, item);
    if (!mounted) return;
    // A blanked item is gone from this device, but its deletion record stays
    // so other devices delete it too; the plain message would hide that.
    final message = switch (outcome) {
      PermanentDeletion.blanked => l10n.recentlyDeletedDeletedSyncedSnack(
        title,
      ),
      PermanentDeletion.erased => l10n.recentlyDeletedDeletedSnack(title),
      // Already gone (restored or deleted elsewhere): claim nothing.
      PermanentDeletion.none => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
    _reload();
  }

  /// How long items are kept, and the setting that decides it (#3128). It
  /// says "on all your devices" only while Device Sync is connected: without
  /// it, the setting reaches this device alone.
  Widget _retentionLine(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sync = SyncScope.maybeOf(context);
    final synced = sync != null && sync.enabled && sync.paired;
    final days = _retention?.inDays;
    return SettingLinkLine(
      key: const ValueKey('recently-deleted-retention'),
      text: days == null
          ? l10n.recentlyDeletedKeptUntilRemoved
          : synced
          ? l10n.recentlyDeletedKeptDaysAllDevices(days)
          : l10n.recentlyDeletedKeptDays(days),
      linkLabel: l10n.recentlyDeletedChangeRetention,
      linkKey: const ValueKey('recently-deleted-change-retention'),
      onPressed: _openRetentionSetting,
    );
  }

  Future<void> _openRetentionSetting() async {
    await openSettingsAt(
      Navigator.of(context),
      SettingsLink.deletedItemsRetention,
    );
    if (!mounted) return;
    // The line and every countdown follow what was chosen there, and the list
    // a backup restored there, which may have brought items back.
    _loadRetention();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.recentlyDeletedTitle),
        leading: widget.onClose == null
            ? null
            : IconButton(
                key: const ValueKey('recently-deleted-close'),
                tooltip: l10n.commonClose,
                icon: const Icon(Icons.close),
                onPressed: widget.onClose,
              ),
      ),
      body: FutureBuilder<List<T>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(
                semanticsLabel: _config.loadingLabel(l10n),
              ),
            );
          }
          // Without this a failed load would read as an empty trash, telling
          // the user their deleted items are gone when they may not be.
          if (snapshot.hasError) {
            return LoadErrorView(
              key: const ValueKey('load-error'),
              icon: LoadErrorView.errorGlyph(context),
              message: l10n.recentlyDeletedLoadError,
              onRetry: _reload,
            );
          }
          final deleted = snapshot.data ?? <T>[];
          if (deleted.isEmpty) {
            final retention = _retention;
            return EmptyState(
              key: const ValueKey('empty-state'),
              icon: EmptyState.glyph(context, Icons.delete_outline),
              title: l10n.recentlyDeletedEmptyTitle,
              body: retention == null
                  ? _config.emptyKept!(l10n)
                  : _config.emptyRetention(l10n, retention.inDays),
            );
          }
          return ListView.builder(
            itemCount: deleted.length + 1,
            itemBuilder: (context, index) {
              // Scrolls with the list, so very large text never leaves the
              // items without room.
              if (index == 0) return _retentionLine(context);
              final item = deleted[index - 1];
              final deletedAt = _config.deletedAtOf(item);
              // Invariant: loadDeleted only ever yields soft-deleted items, so
              // deletedAt is non-null here. Assert (debug-only) so a
              // misconfigured config surfaces with a clear message in dev/tests
              // instead of an opaque null-check crash.
              assert(
                deletedAt != null,
                'RecentlyDeletedConfig.loadDeleted must return only '
                'soft-deleted items (deletedAt != null); got a '
                '${_config.pluralNoun} item with a null deletedAt.',
              );
              return _DeletedItemTile(
                title: _config.titleOf(item),
                id: _config.idOf(item),
                deletedAt: deletedAt!,
                retention: _retention,
                onRestore: () => _restore(item),
                onPermanentDelete: () => _permanentDelete(item),
              );
            },
          );
        },
      ),
    );
  }
}

/// Config for the dances "Recently deleted" screen. Dances honor the
/// user-configurable retention window (ROADMAP G.4), so [loadRetention] reads
/// the persisted setting.
final RecentlyDeletedConfig<Dance> danceRecentlyDeletedConfig =
    RecentlyDeletedConfig<Dance>(
      pluralNoun: 'dances',
      initialRetention: const Duration(days: kSoftDeleteRetentionDefaultDays),
      loadRetention: (repos) => repos.settings
          .get(kSoftDeleteRetentionKey)
          .then(softDeleteRetentionFromStored),
      loadDeleted: (repos) => repos.dances
          .listAll(includeDeleted: true)
          .then(
            (all) => all
                .where(
                  (d) =>
                      d.deletedAt != null && !isPermanentlyDeleted(d.deletedAt),
                )
                .toList(),
          ),
      restore: (repos, dance) async {
        await repos.dances.restore(dance.id, at: DateTime.now().toUtc());
        return await repos.dances.getById(dance.id) != null;
      },
      // Scoped to this one dance: an unscoped purge would also erase every
      // other item trashed over 30 days ago, whatever the user's retention
      // setting says (LIFE-1).
      permanentlyDelete: (repos, dance) =>
          repos.dances.permanentlyDelete(dance.id, now: DateTime.now().toUtc()),
      idOf: (dance) => dance.id,
      titleOf: (dance) => dance.title,
      deletedAtOf: (dance) => dance.deletedAt,
      restoredMessage: (l10n, title) =>
          l10n.recentlyDeletedRestoredDance(title),
      loadingLabel: (l10n) => l10n.recentlyDeletedLoadingDances,
      emptyKept: (l10n) => l10n.recentlyDeletedEmptyDancesKept,
      emptyRetention: (l10n, days) =>
          l10n.recentlyDeletedEmptyDancesRetention(days),
    );

/// Whether [dance] is in Recently deleted, so a program slot that points at
/// it can offer Restore: soft-deleted, and not deleted for good on another
/// device (a blank Recently deleted does not list, which cannot be restored).
bool canRestoreSlotDance(Dance dance) =>
    dance.isDeleted && !isPermanentlyDeleted(dance.deletedAt);

/// Restores [dance], which a program slot points at, from Recently deleted
/// (LIFE-8), through [danceRecentlyDeletedConfig]'s `restore`: the same write
/// and read-back the Recently deleted screen makes. Says so with that screen's
/// snackbar, and nothing when nothing was restored (a peer permanently
/// deleted the dance meanwhile). No Undo and no confirm, as on that screen:
/// the dance can be deleted again. A failed write is logged and reported.
///
/// The slot's "deleted" marking is not cleared here: the builder, its matrix
/// and the summary read their dances from a collection watch, which the
/// restore's write reaches, as does a restore made on Recently deleted or on
/// another device. Perform keeps the dances it was opened with.
Future<void> restoreSlotDanceFromRecentlyDeleted(
  BuildContext context,
  CompendiumRepositories repos,
  Dance dance,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  final String? message;
  try {
    message = await danceRecentlyDeletedConfig.restore(repos, dance)
        ? danceRecentlyDeletedConfig.restoredMessage(l10n, dance.title)
        : null;
  } on Object catch (e, st) {
    logCaughtError(
      e,
      st,
      source: 'recently_deleted_screen.restoreSlotDanceFromRecentlyDeleted',
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.programsRestoreDeletedDanceError(dance.title)),
      ),
    );
    return;
  }
  if (message != null) {
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Config for the programs "Recently deleted" screen. Programs are purged by
/// the same user-configurable window as dances (the startup sweep in
/// `main.dart` passes one `retention` to both), so [loadRetention] reads the
/// same setting (`kSoftDeleteRetentionKey`, labelled "Keep recently deleted
/// items for" in Settings).
final RecentlyDeletedConfig<Program> programRecentlyDeletedConfig =
    RecentlyDeletedConfig<Program>(
      pluralNoun: 'programs',
      initialRetention: const Duration(days: kSoftDeleteRetentionDefaultDays),
      loadRetention: (repos) => repos.settings
          .get(kSoftDeleteRetentionKey)
          .then(softDeleteRetentionFromStored),
      loadDeleted: (repos) => repos.programs
          .listAll(includeDeleted: true)
          .then(
            (all) => all
                .where(
                  (p) =>
                      p.deletedAt != null && !isPermanentlyDeleted(p.deletedAt),
                )
                .toList(),
          ),
      restore: (repos, program) async {
        // Restored unarchived, so it shows in the Programs list (the
        // maintainer's decision on #2218).
        await repos.programs.restore(
          program.id,
          at: DateTime.now().toUtc(),
          unarchive: true,
        );
        return await repos.programs.getById(program.id) != null;
      },
      permanentlyDelete: (repos, program) => repos.programs.permanentlyDelete(
        program.id,
        now: DateTime.now().toUtc(),
      ),
      idOf: (program) => program.id,
      titleOf: (program) => program.title,
      deletedAtOf: (program) => program.deletedAt,
      restoredMessage: (l10n, title) =>
          l10n.recentlyDeletedRestoredProgram(title),
      loadingLabel: (l10n) => l10n.recentlyDeletedLoadingPrograms,
      emptyKept: (l10n) => l10n.recentlyDeletedEmptyProgramsKept,
      emptyRetention: (l10n, days) =>
          l10n.recentlyDeletedEmptyProgramsRetention(days),
    );

class _DeletedItemTile extends StatelessWidget {
  const _DeletedItemTile({
    required this.title,
    required this.id,
    required this.deletedAt,
    required this.retention,
    required this.onRestore,
    required this.onPermanentDelete,
  });

  final String title;
  final String id;
  final DateTime deletedAt;

  /// The configured retention window, or `null` when auto-purge is off
  /// ("Never") — in which case no countdown is shown.
  final Duration? retention;
  final VoidCallback onRestore;
  final VoidCallback onPermanentDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final retention = this.retention;
    final String purgeLabel;
    final bool urgent;
    if (retention == null) {
      purgeLabel = l10n.recentlyDeletedPurgeKept;
      urgent = false;
    } else {
      final purgeAt = deletedAt.add(retention);
      final daysLeft = purgeAt.difference(DateTime.now().toUtc()).inDays;
      purgeLabel = daysLeft > 0
          ? l10n.recentlyDeletedPurgeCountdown(daysLeft)
          : l10n.recentlyDeletedPurgeScheduled;
      urgent = daysLeft <= 3;
    }

    return ListTile(
      title: Text(title),
      subtitle: Text(
        purgeLabel,
        style: theme.textTheme.bodySmall?.copyWith(
          color: urgent
              ? theme.colorScheme.error
              : theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            key: ValueKey('restore-$id'),
            onPressed: onRestore,
            child: Text(l10n.recentlyDeletedRestore),
          ),
          IconButton(
            key: ValueKey('permanent-delete-$id'),
            tooltip: l10n.recentlyDeletedDeleteConfirm,
            icon: Icon(
              Icons.delete_forever_outlined,
              color: theme.colorScheme.error,
            ),
            onPressed: onPermanentDelete,
          ),
        ],
      ),
    );
  }
}
