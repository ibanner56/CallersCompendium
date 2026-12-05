import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../diagnostics/error_log.dart';
import '../published_collections/published_collection_manifest.dart';
import '../published_collections/published_collection_service.dart';
import '../theme/app_spacing.dart';

typedef PublishedCollectionImportCallback =
    Future<void> Function(
      PublishedCollectionEntry entry,
      List<int> archiveBytes,
    );

class PublishedCollectionStatus {
  const PublishedCollectionStatus({
    required this.heldCount,
    required this.importedVersion,
  });

  final int heldCount;
  final String? importedVersion;
}

/// Full-screen route for the signed, immutable dance-collection catalog.
///
/// Settings keeps this route while Collection embeds [PublishedCollectionCatalog]
/// below its import-source selector.
class PublishedCollectionCatalogScreen extends StatelessWidget {
  const PublishedCollectionCatalogScreen({
    super.key,
    this.service,
    this.statusLoader,
    required this.onImport,
  });

  final PublishedCollectionService? service;
  final Future<PublishedCollectionStatus> Function(
    String collectionId,
    String version,
  )?
  statusLoader;
  final PublishedCollectionImportCallback onImport;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.publishedCollectionsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          PublishedCollectionCatalog(
            service: service,
            statusLoader: statusLoader,
            onImport: onImport,
          ),
        ],
      ),
    );
  }
}

/// Signed catalog content usable from either a full-screen route or an importer.
class PublishedCollectionCatalog extends StatefulWidget {
  const PublishedCollectionCatalog({
    super.key,
    this.service,
    this.statusLoader,
    required this.onImport,
  });

  final PublishedCollectionService? service;
  final Future<PublishedCollectionStatus> Function(
    String collectionId,
    String version,
  )?
  statusLoader;
  final PublishedCollectionImportCallback onImport;

  @override
  State<PublishedCollectionCatalog> createState() =>
      _PublishedCollectionCatalogState();
}

class _PublishedCollectionCatalogState
    extends State<PublishedCollectionCatalog> {
  late final PublishedCollectionService _service =
      widget.service ?? PublishedCollectionService();
  late Future<PublishedCollectionManifest> _catalog = _loadCatalog();
  final _statusByEntry =
      <(String, String), Future<PublishedCollectionStatus?>>{};
  PublishedCollectionEntry? _loadingEntry;
  PublishedCollectionFetchFailure? _archiveError;
  PublishedCollectionEntry? _archiveErrorEntry;

  /// Fetches the catalog, recording a failure in the diagnostics log once per
  /// attempt (not once per rebuild of the [FutureBuilder]). A typed failure
  /// logs its code; anything else logs only its runtime type.
  Future<PublishedCollectionManifest> _loadCatalog() async {
    try {
      return await _service.fetchCatalog();
    } on PublishedCollectionFetchException catch (error, stackTrace) {
      logCaughtError(
        error,
        stackTrace,
        source: 'published_collection_catalog_screen._loadCatalog',
      );
      rethrow;
    } catch (error, stackTrace) {
      logCaughtErrorTypeOnly(
        error,
        stackTrace,
        source: 'published_collection_catalog_screen._loadCatalog',
      );
      rethrow;
    }
  }

  void _retryCatalog() {
    setState(() {
      _catalog = _loadCatalog();
    });
  }

  /// The local import status of [entry], memoised per id+version. A failed
  /// lookup reads as unknown (null), never as an error the UI must handle.
  Future<PublishedCollectionStatus?>? _statusFutureFor(
    PublishedCollectionEntry entry,
  ) => widget.statusLoader == null
      ? null
      : _statusByEntry.putIfAbsent((entry.id, entry.version), () async {
          try {
            return await widget.statusLoader!(entry.id, entry.version);
          } catch (error, stackTrace) {
            logCaughtErrorTypeOnly(
              error,
              stackTrace,
              source: 'published_collection_catalog_screen._statusFutureFor',
            );
            return null;
          }
        });

  Future<PublishedCollectionStatus?> _statusFor(
    PublishedCollectionEntry entry,
  ) async => await _statusFutureFor(entry);

  Future<void> _import(PublishedCollectionEntry entry) async {
    if (!entry.isSupported || _loadingEntry != null) return;
    setState(() {
      _loadingEntry = entry;
      _archiveError = null;
      _archiveErrorEntry = null;
    });
    try {
      // Defence in depth for SUPPLY-2: the button is disabled for an entry
      // older than what is imported, but any other route here must not roll a
      // newer imported collection back. Checked after _loadingEntry is set so
      // a second tap cannot slip in while the status loads.
      final status = await _statusFor(entry);
      if (!mounted ||
          isOlderThanImportedPublishedVersion(
            entry.version,
            status?.importedVersion,
          )) {
        return;
      }
      final bytes = await _service.fetchArchive(entry);
      if (!mounted) return;
      await widget.onImport(entry, bytes);
      if (mounted) {
        _statusByEntry.removeWhere((key, _) => key.$1 == entry.id);
      }
    } on PublishedCollectionFetchException catch (error) {
      logCaughtError(
        error,
        null,
        source: 'published_collection_catalog_screen._import',
      );
      if (!mounted) return;
      setState(() {
        _archiveError = error.code;
        _archiveErrorEntry = entry;
      });
    } finally {
      if (mounted) setState(() => _loadingEntry = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<PublishedCollectionManifest>(
      future: _catalog,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: Semantics(
                label: l10n.publishedCollectionsLoading,
                child: const CircularProgressIndicator(),
              ),
            ),
          );
        }
        final error = snapshot.error;
        if (error != null || !snapshot.hasData) {
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _failureMessage(
                    l10n,
                    error is PublishedCollectionFetchException
                        ? error.code
                        : PublishedCollectionFetchFailure.unavailable,
                    catalog: true,
                  ),
                  textAlign: TextAlign.center,
                ),
                // Updating the app is the fix for a newer catalog; a retry
                // would fail the same way.
                if (error is! PublishedCollectionFetchException ||
                    error.code !=
                        PublishedCollectionFetchFailure.unsupported) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: _retryCatalog,
                    child: Text(l10n.commonTryAgain),
                  ),
                ],
              ],
            ),
          );
        }
        final entries = latestPublishedCollectionEntries(
          snapshot.data!.collections,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.publishedCollectionsDescription,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final entry in entries) _buildEntry(context, entry),
          ],
        );
      },
    );
  }

  Widget _buildEntry(BuildContext context, PublishedCollectionEntry entry) {
    final l10n = AppLocalizations.of(context);
    final loading = _loadingEntry == entry;
    final unsupported = !entry.isSupported;
    final archiveError = _archiveError != null && _archiveErrorEntry == entry;
    final statusFuture = _statusFutureFor(entry);
    final metaStyle = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.publishedCollectionSummary(entry.danceCount, entry.version),
              style: metaStyle,
            ),
            const SizedBox(height: AppSpacing.sm),
            ..._rightsRows(context, entry),
            if (statusFuture != null)
              FutureBuilder<PublishedCollectionStatus?>(
                future: statusFuture,
                builder: (context, snapshot) {
                  final line = _statusLine(l10n, entry, snapshot.data);
                  if (line == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Text(
                      line,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            if (unsupported) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l10n.publishedCollectionUnsupported,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (archiveError) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _failureMessage(l10n, _archiveError!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: _loadingEntry != null
                      ? null
                      : () => _import(entry),
                  child: Text(l10n.commonTryAgain),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            FutureBuilder<PublishedCollectionStatus?>(
              future: statusFuture,
              builder: (context, snapshot) {
                // An entry older than what is imported is refused, not offered
                // (SUPPLY-2); the status line above says why.
                final olderThanImported = isOlderThanImportedPublishedVersion(
                  entry.version,
                  snapshot.data?.importedVersion,
                );
                return Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: FilledButton.icon(
                    onPressed:
                        unsupported ||
                            olderThanImported ||
                            _loadingEntry != null
                        ? null
                        : () => _import(entry),
                    icon: loading
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download),
                    label: Text(l10n.publishedCollectionImport),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// The signed licence and permission declaration, one labelled line each.
  /// The values are publisher text and shown as signed; only the licence
  /// keyword `NONE` (SPDX: no licence is granted) and known dance-field ids
  /// are localized. The recipient line is left out when it repeats the
  /// grantor.
  List<Widget> _rightsRows(
    BuildContext context,
    PublishedCollectionEntry entry,
  ) {
    final l10n = AppLocalizations.of(context);
    final permission = entry.permission;
    final rows = <(String, String)>[
      (
        l10n.publishedCollectionLicenseLabel,
        entry.license.toUpperCase() == 'NONE'
            ? l10n.publishedCollectionLicenseNone
            : entry.license,
      ),
      (l10n.publishedCollectionGrantorLabel, permission.grantor),
      if (permission.holder != permission.grantor)
        (l10n.publishedCollectionHolderLabel, permission.holder),
      (l10n.publishedCollectionBasisLabel, permission.basis),
      (
        l10n.publishedCollectionCoversLabel,
        permission.fields.isEmpty
            ? l10n.publishedCollectionNoCoveredFields
            : permission.fields
                  .map((f) => _fieldLabel(l10n, f))
                  .join(l10n.commonListSeparator),
      ),
    ];
    final style = Theme.of(context).textTheme.bodyMedium;
    return [
      for (final (label, value) in rows)
        labelledLine(
          l10n.publishedCollectionRightsLine,
          label,
          value,
          style: style,
        ),
    ];
  }
}

/// The line [format] makes of [label] and [value], with the label, and the
/// punctuation between it and a value that follows it, in bold.
///
/// [format] is called with marker characters in place of the two arguments to
/// learn where the translation puts each, so the value is never searched for
/// the label: a value such as "Keine Lizenz" contains the label "Lizenz", and a
/// translation may put the value first. A format that drops a marker is shown
/// plain.
@visibleForTesting
Widget labelledLine(
  String Function(String label, String value) format,
  String label,
  String value, {
  TextStyle? style,
}) {
  const labelMark = '\u{E000}';
  const valueMark = '\u{E001}';
  final template = format(labelMark, valueMark);
  final l = template.indexOf(labelMark);
  final v = template.indexOf(valueMark);
  if (l < 0 || v < 0) return Text(format(label, value), style: style);
  String sub(String text) =>
      text.replaceAll(labelMark, label).replaceAll(valueMark, value);
  const bold = TextStyle(fontWeight: FontWeight.bold);
  final List<TextSpan> spans;
  if (l < v) {
    spans = [
      TextSpan(text: sub(template.substring(0, l))),
      TextSpan(text: label + sub(template.substring(l + 1, v)), style: bold),
      TextSpan(text: value + sub(template.substring(v + 1))),
    ];
  } else {
    spans = [
      TextSpan(text: sub(template.substring(0, v)) + value),
      TextSpan(text: sub(template.substring(v + 1, l))),
      TextSpan(text: label, style: bold),
      TextSpan(text: sub(template.substring(l + 1))),
    ];
  }
  return Text.rich(
    TextSpan(
      children: [
        for (final s in spans)
          if (s.text!.isNotEmpty) s,
      ],
    ),
    style: style,
  );
}

/// A localized name for a dance field a permission declaration covers; an id
/// this app does not know is shown as the publisher wrote it.
String _fieldLabel(AppLocalizations l10n, String field) => switch (field) {
  'figures' => l10n.danceSectionFigures,
  'callingNotes' => l10n.danceSectionCallingNotes,
  'walkthrough' => l10n.danceSectionWalkthrough,
  'links' => l10n.danceSectionLinks,
  _ => field,
};

/// What this library holds of [entry], or null while the status is unknown.
/// The held count is per version, so it is shown only when the imported
/// version is this one; an older import reads as an update, and a newer one
/// explains why the import button is disabled (SUPPLY-2).
String? _statusLine(
  AppLocalizations l10n,
  PublishedCollectionEntry entry,
  PublishedCollectionStatus? status,
) {
  if (status == null) return null;
  final imported = status.importedVersion;
  if (imported == null) {
    return status.heldCount == 0
        ? l10n.publishedCollectionNotImported
        : l10n.publishedCollectionInLibrary(status.heldCount, entry.danceCount);
  }
  if (isOlderThanImportedPublishedVersion(entry.version, imported)) {
    return l10n.publishedCollectionNewerImported(imported);
  }
  if (comparePublishedCollectionVersions(entry.version, imported) > 0) {
    return l10n.publishedCollectionUpdateAvailable(imported);
  }
  return l10n.publishedCollectionInLibrary(status.heldCount, entry.danceCount);
}

/// Plain-language reason for a failed published-collection fetch. A transport
/// failure reads as "offline" and an unreadable newer format as "needs a newer
/// app". A catalog signature that no pinned key verifies reads as "couldn't be
/// verified" and suggests updating the app if it persists, because after a
/// signing-key rotation that is the only fix for an install that predates the
/// new key (#2161); it could equally be tampering, so it is not worded as a
/// certainty. Every other integrity or trust failure reads as "unavailable"
/// (the cause is in the diagnostics log, not shown). [catalog] selects the
/// whole-catalog wording of the newer-app case.
String _failureMessage(
  AppLocalizations l10n,
  PublishedCollectionFetchFailure code, {
  bool catalog = false,
}) {
  return switch (code) {
    PublishedCollectionFetchFailure.unavailable =>
      l10n.publishedCollectionsOffline,
    PublishedCollectionFetchFailure.unsupported =>
      catalog
          ? l10n.publishedCollectionsNeedsNewerApp
          : l10n.publishedCollectionUnsupported,
    PublishedCollectionFetchFailure.invalidSignature =>
      l10n.publishedCollectionsUnverified,
    PublishedCollectionFetchFailure.redirectRefused ||
    PublishedCollectionFetchFailure.responseTooLarge ||
    PublishedCollectionFetchFailure.malformed ||
    PublishedCollectionFetchFailure.missingSignature ||
    PublishedCollectionFetchFailure.digestMismatch ||
    PublishedCollectionFetchFailure.byteCountMismatch =>
      l10n.publishedCollectionsUnavailable,
  };
}
