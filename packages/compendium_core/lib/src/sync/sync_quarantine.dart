import '../model/stored_timestamp.dart';
import '../storage/repositories/sync_local_repository.dart';
import 'sync_codec.dart';
import 'sync_merge.dart';
import 'sync_record_kind.dart';

const Duration syncQuarantineWindow = Duration(hours: 24);

DateTime syncQuarantineWindowEnd(DateTime localNow) =>
    localNow.toUtc().add(syncQuarantineWindow);

enum SyncQuarantineField { updatedAt, existenceAt }

class SyncQuarantineAssessment {
  const SyncQuarantineAssessment({
    required this.updatedAtOutOfWindow,
    required this.existenceAtOutOfWindow,
  });

  final bool updatedAtOutOfWindow;
  final bool existenceAtOutOfWindow;

  bool get isQuarantined => updatedAtOutOfWindow || existenceAtOutOfWindow;

  Set<SyncQuarantineField> get fields => {
    if (updatedAtOutOfWindow) SyncQuarantineField.updatedAt,
    if (existenceAtOutOfWindow) SyncQuarantineField.existenceAt,
  };
}

class SyncQuarantineClassifier {
  const SyncQuarantineClassifier();

  SyncQuarantineAssessment assess(
    SyncMergeCandidate candidate, {
    required DateTime windowEnd,
  }) {
    final limit = windowEnd.toUtc();
    return SyncQuarantineAssessment(
      updatedAtOutOfWindow: candidate.updatedAt.isAfter(limit),
      existenceAtOutOfWindow: candidate.existenceAt.isAfter(limit),
    );
  }
}

class SyncRepairResult {
  const SyncRepairResult({
    required this.original,
    required this.repaired,
    required this.before,
    required this.after,
  });

  final SyncMergeCandidate original;
  final SyncMergeCandidate? repaired;
  final SyncQuarantineAssessment before;
  final SyncQuarantineAssessment after;

  bool get completed => repaired != null && !after.isQuarantined;
}

SyncRepairResult repairSyncCandidate({
  required SyncMergeCandidate local,
  required SyncBaselineEntry? baseline,
  required Iterable<SyncMergeCandidate> peers,
  required DateTime windowEnd,
}) {
  const classifier = SyncQuarantineClassifier();
  final before = classifier.assess(local, windowEnd: windowEnd);
  if (!before.isQuarantined) {
    return SyncRepairResult(
      original: local,
      repaired: local,
      before: before,
      after: before,
    );
  }
  if (baseline?.bodyHashVersion == SyncBaselineBodyHashVersion.legacyFullBody) {
    return SyncRepairResult(
      original: local,
      repaired: local,
      before: before,
      after: before,
    );
  }

  final peerList = peers.toList(growable: false);
  var updatedAt = local.updatedAt;
  var existenceAt = local.existenceAt;

  if (before.existenceAtOutOfWindow) {
    final inWindow = peerList
        .where((peer) => !peer.existenceAt.isAfter(windowEnd))
        .toList(growable: false);
    if (inWindow.isNotEmpty) {
      final matchingState = inWindow
          .where((peer) => peer.isDeleted == local.isDeleted)
          .toList(growable: false);
      final source = _greatestByExistence(
        matchingState.isNotEmpty ? matchingState : inWindow,
      );
      existenceAt = matchingState.isNotEmpty
          ? source.existenceAt
          : source.existenceAt.add(storedTimestampTick);
    }
  }

  if (before.updatedAtOutOfWindow) {
    final inWindow = peerList
        .where((peer) => !peer.updatedAt.isAfter(windowEnd))
        .toList(growable: false);
    if (inWindow.isNotEmpty) {
      final matchingBody = inWindow
          .where((peer) => _bodyAgreesWithLocal(local, baseline, peer))
          .toList(growable: false);
      if (matchingBody.isNotEmpty) {
        updatedAt = _greatestByUpdatedAt(matchingBody).updatedAt;
      } else if (baseline != null) {
        // A baseline proves agreement only when a peer still carries the
        // same body. Do not stamp a different body over it.
      } else {
        updatedAt = _greatestByUpdatedAt(
          inWindow,
        ).updatedAt.add(storedTimestampTick);
      }
    }
  }

  final candidate = SyncMergeCandidate.fromBlob(
    SyncRecordBlob(
      v: local.blob.v,
      kind: local.blob.kind,
      id: local.blob.id,
      updatedAt: updatedAt,
      deletedAt: local.blob.deletedAt,
      existenceAt: existenceAt,
      body: local.blob.body,
    ),
  );
  final after = classifier.assess(candidate, windowEnd: windowEnd);
  return SyncRepairResult(
    original: local,
    repaired: candidate,
    before: before,
    after: after,
  );
}

bool _bodyAgreesWithLocal(
  SyncMergeCandidate local,
  SyncBaselineEntry? baseline,
  SyncMergeCandidate peer,
) {
  final expected = baseline?.bodyHash;
  if (expected != null) {
    return local.comparisonBodyHash == expected &&
        peer.comparisonBodyHash == expected;
  }
  return peer.comparisonBodyHash == local.comparisonBodyHash;
}

SyncMergeCandidate _greatestByExistence(List<SyncMergeCandidate> candidates) {
  var greatest = candidates.first;
  for (final candidate in candidates.skip(1)) {
    final comparison = candidate.existenceAt.compareTo(greatest.existenceAt);
    if (comparison > 0 ||
        (comparison == 0 &&
            candidate.wireHash.compareTo(greatest.wireHash) < 0)) {
      greatest = candidate;
    }
  }
  return greatest;
}

SyncMergeCandidate _greatestByUpdatedAt(List<SyncMergeCandidate> candidates) {
  var greatest = candidates.first;
  for (final candidate in candidates.skip(1)) {
    final comparison = candidate.updatedAt.compareTo(greatest.updatedAt);
    if (comparison > 0 ||
        (comparison == 0 &&
            candidate.wireHash.compareTo(greatest.wireHash) < 0)) {
      greatest = candidate;
    }
  }
  return greatest;
}

Set<SyncRecordAddress> syncQuarantineClosure({
  required Map<SyncRecordAddress, SyncMergeCandidate?> candidates,
  required Set<SyncRecordAddress> quarantined,
  SyncRecordAddress Function(SyncRecordAddress address)? resolveAlias,
}) => _dependentClosure(
  quarantined,
  _dependentsByReference(candidates, resolveAlias: resolveAlias),
);

/// Which of [candidates] cite each record.
Map<SyncRecordAddress, Set<SyncRecordAddress>> _dependentsByReference(
  Map<SyncRecordAddress, SyncMergeCandidate?> candidates, {
  SyncRecordAddress Function(SyncRecordAddress address)? resolveAlias,
}) {
  final dependentsByReference = <SyncRecordAddress, Set<SyncRecordAddress>>{};
  for (final entry in candidates.entries) {
    final candidate = entry.value;
    if (candidate == null) continue;
    for (final reference in syncRecordReferences(
      candidate,
      resolveAlias: resolveAlias,
    )) {
      dependentsByReference
          .putIfAbsent(reference, () => <SyncRecordAddress>{})
          .add(entry.key);
    }
  }
  return dependentsByReference;
}

/// [roots] and everything that cites them, however many steps away.
Set<SyncRecordAddress> _dependentClosure(
  Set<SyncRecordAddress> roots,
  Map<SyncRecordAddress, Set<SyncRecordAddress>> dependentsByReference,
) {
  final blocked = {...roots};
  final pending = <SyncRecordAddress>[...blocked];
  for (var index = 0; index < pending.length; index++) {
    final dependency = pending[index];
    for (final dependent
        in dependentsByReference[dependency] ?? const <SyncRecordAddress>{}) {
      if (blocked.add(dependent)) {
        pending.add(dependent);
      }
    }
  }
  return blocked;
}

/// The records in [candidates] whose blob is larger than
/// [maxSyncRecordBlobBytes], so no store would take it (spec §6.9).
Set<SyncRecordAddress> syncTooLargeAddresses(
  Map<SyncRecordAddress, SyncMergeCandidate?> candidates,
) => {
  for (final entry in candidates.entries)
    if (entry.value case final candidate?
        when encodeSyncRecordBlobUtf8(candidate.blob).length >
            maxSyncRecordBlobBytes)
      entry.key,
};

Set<SyncRecordAddress> syncQuarantinedAddresses(
  Map<SyncRecordAddress, SyncMergeCandidate?> candidates, {
  required DateTime windowEnd,
}) {
  const classifier = SyncQuarantineClassifier();
  return {
    for (final entry in candidates.entries)
      if (entry.value != null &&
          classifier.assess(entry.value!, windowEnd: windowEnd).isQuarantined)
        entry.key,
  };
}

Map<SyncRecordAddress, SyncMergeCandidate?> filterSyncQuarantinedCandidates(
  Map<SyncRecordAddress, SyncMergeCandidate?> candidates, {
  required DateTime windowEnd,
  SyncRecordAddress Function(SyncRecordAddress address)? resolveAlias,
}) {
  final blocked = syncQuarantineClosure(
    candidates: candidates,
    quarantined: syncQuarantinedAddresses(candidates, windowEnd: windowEnd),
    resolveAlias: resolveAlias,
  );
  return {
    for (final entry in candidates.entries)
      if (!blocked.contains(entry.key)) entry.key: entry.value,
  };
}

class SyncPublicationPlan {
  const SyncPublicationPlan({
    required this.manifestHashes,
    required this.uploadCandidates,
    required this.uploadAddresses,
    required this.fallbackHashes,
    required this.withheldDependentCounts,
    required this.withheld,
    this.tooLarge = const {},
  });

  final Map<SyncRecordAddress, String> manifestHashes;
  final Map<String, SyncMergeCandidate> uploadCandidates;
  final Set<SyncRecordAddress> uploadAddresses;
  final Set<String> fallbackHashes;
  final Map<SyncRecordAddress, int> withheldDependentCounts;
  final Set<SyncRecordAddress> withheld;

  /// The records in [withheld] because their blob is larger than
  /// [maxSyncRecordBlobBytes], so no store would take it (spec §6.9).
  final Set<SyncRecordAddress> tooLarge;
}

/// What this device's manifest names and which blobs it uploads.
///
/// A quarantined record, and one too large to send, is not uploaded: the
/// manifest names the version last agreed with another device instead, or, with
/// none, leaves out the record and everything that cites it (spec §6.9).
///
/// [baseline] must hold only hashes agreed for the address they are filed
/// under: a hash agreed for another id names a blob that carries that id.
SyncPublicationPlan planSyncPublication({
  required Map<SyncRecordAddress, SyncMergeCandidate?> publication,
  required Map<SyncRecordAddress, SyncBaselineEntry> baseline,
  required DateTime windowEnd,
  SyncRecordAddress Function(SyncRecordAddress address)? resolveAlias,
  Set<String> unavailableFallbackHashes = const {},
}) {
  final tooLarge = syncTooLargeAddresses(publication);
  final roots = {
    ...syncQuarantinedAddresses(publication, windowEnd: windowEnd),
    ...tooLarge,
  };
  final rootsWithoutFallback = {
    for (final address in roots)
      if (!baseline.containsKey(address) ||
          unavailableFallbackHashes.contains(baseline[address]!.wireHash))
        address,
  };
  // Built only when something needs it, and once: every pass plans.
  late final dependents = _dependentsByReference(
    publication,
    resolveAlias: resolveAlias,
  );
  final withheld = {
    ...roots,
    if (rootsWithoutFallback.isNotEmpty)
      ..._dependentClosure(rootsWithoutFallback, dependents),
  };
  final withheldDependentCounts = <SyncRecordAddress, int>{
    for (final root in rootsWithoutFallback)
      root: _dependentClosure({root}, dependents).length - 1,
  };
  final manifestHashes = <SyncRecordAddress, String>{};
  for (final entry in publication.entries) {
    final candidate = entry.value;
    if (candidate == null) continue;
    if (withheld.contains(entry.key)) {
      final agreed = baseline[entry.key];
      if (agreed != null &&
          !unavailableFallbackHashes.contains(agreed.wireHash)) {
        manifestHashes[entry.key] = agreed.wireHash;
      }
      continue;
    }
    manifestHashes[entry.key] = candidate.wireHash;
  }

  var changed = true;
  while (changed) {
    changed = false;
    for (final address in manifestHashes.keys.toList()) {
      final candidate = publication[address];
      if (candidate == null ||
          syncRecordReferences(
            candidate,
            resolveAlias: resolveAlias,
          ).any((reference) => !manifestHashes.containsKey(reference))) {
        manifestHashes.remove(address);
        changed = true;
      }
    }
  }

  final uploadCandidates = <String, SyncMergeCandidate>{};
  final uploadAddresses = <SyncRecordAddress>{};
  for (final entry in publication.entries) {
    final candidate = entry.value;
    if (candidate == null ||
        withheld.contains(entry.key) ||
        manifestHashes[entry.key] != candidate.wireHash) {
      continue;
    }
    uploadCandidates[candidate.wireHash] = candidate;
    uploadAddresses.add(entry.key);
  }
  final fallbackHashes = {
    for (final entry in manifestHashes.entries)
      if (publication[entry.key]?.wireHash != entry.value) entry.value,
  };
  return SyncPublicationPlan(
    manifestHashes: Map.unmodifiable(manifestHashes),
    uploadCandidates: Map.unmodifiable(uploadCandidates),
    uploadAddresses: Set.unmodifiable(uploadAddresses),
    fallbackHashes: Set.unmodifiable(fallbackHashes),
    withheldDependentCounts: Map.unmodifiable(withheldDependentCounts),
    withheld: Set.unmodifiable(withheld),
    tooLarge: Set.unmodifiable(tooLarge),
  );
}

Set<SyncRecordAddress> syncRecordReferences(
  SyncMergeCandidate candidate, {
  SyncRecordAddress Function(SyncRecordAddress address)? resolveAlias,
}) {
  final body = candidate.blob.body;
  final references = <SyncRecordAddress>{};
  void add(SyncRecordKind kind, Object? value) {
    if (value is String && value.isNotEmpty) {
      final address = (kind: kind, recordId: value);
      references.add(resolveAlias?.call(address) ?? address);
    }
  }

  void addList(SyncRecordKind kind, Object? value) {
    if (value is! List) return;
    for (final item in value) {
      add(kind, item);
    }
  }

  switch (candidate.blob.kind) {
    case SyncRecordKind.dance:
      addList(SyncRecordKind.choreographer, body['authorIds']);
      addList(SyncRecordKind.choreographer, body['interpreterIds']);
      addList(SyncRecordKind.tag, body['tagIds']);
      add(SyncRecordKind.difficultyLevel, body['difficultyLevelId']);
      final customFields = body['customFields'];
      if (customFields is List) {
        for (final item in customFields) {
          if (item is Map) {
            add(SyncRecordKind.customFieldDef, item['fieldId']);
          }
        }
      }
      final sourceCitations = body['sourceCitations'];
      if (sourceCitations is List) {
        for (final item in sourceCitations) {
          if (item is Map) {
            add(SyncRecordKind.publishedSource, item['sourceId']);
          }
        }
      }
      final links = body['links'];
      if (links is List) {
        for (final item in links) {
          if (item is Map) add(SyncRecordKind.dance, item['targetDanceId']);
        }
      }
    case SyncRecordKind.program:
      final slots = body['slots'];
      if (slots is List) {
        for (final item in slots) {
          if (item is Map) add(SyncRecordKind.dance, item['danceId']);
        }
      }
    // Programs.venueId is intentionally exempt by §6.7.
    case SyncRecordKind.choreographer:
    case SyncRecordKind.tag:
    case SyncRecordKind.publishedSource:
    case SyncRecordKind.customFieldDef:
    case SyncRecordKind.difficultyLevel:
    case SyncRecordKind.venue:
    case SyncRecordKind.setting:
    // The user's glossary refers to no record (sync-spec §6.15).
    case SyncRecordKind.glossaryEntry:
    case SyncRecordKind.figureNote:
    // An event rule cites a saved search, a setting, by id; a missing one is
    // shown as needing attention, never a broken reference (#2340).
    case SyncRecordKind.eventRule:
      break;
  }
  return references;
}
