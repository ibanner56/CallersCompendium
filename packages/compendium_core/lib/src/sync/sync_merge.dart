import '../storage/permanent_deletion.dart';
import '../storage/repositories/sync_local_repository.dart';
import '../imports/dedupe.dart';
import '../model/formation.dart';
import '../model/ecd_formation_fields.dart';
import '../model/dance.dart' show normalizeAlternateTitles;
import '../model/stored_timestamp.dart';
import '../taxonomy/figure_as_stored.dart';
import 'canonical_json.dart';
import 'sync_codec.dart';
import 'sync_conflict_compare.dart';
import 'sync_record_kind.dart';
import 'sync_report.dart';
import 'sync_retained_fields.dart';

/// A record candidate carrying the hashes needed by the baseline diff.
class SyncMergeCandidate {
  SyncMergeCandidate({required this.blob, String? wireHash, this.peerId})
    : wireHash = wireHash ?? sha256Hex(encodeSyncRecordBlobUtf8(blob));

  factory SyncMergeCandidate.fromBlob(SyncRecordBlob blob, {String? peerId}) =>
      SyncMergeCandidate(blob: blob, peerId: peerId);

  final SyncRecordBlob blob;
  final String wireHash;
  final String? peerId;

  SyncRecordAddress get address => (kind: blob.kind, recordId: blob.id);

  String get bodyHash => contentHash(blob.body);

  /// Hashes user content for quarantine repair agreement.
  ///
  /// Archive-shaped dance and program bodies repeat the envelope's timestamp
  /// fields. Those projections are ignored only for this comparison; the
  /// full body hash and wire hash retain their existing meanings.
  String get comparisonBodyHash {
    switch (blob.kind) {
      case SyncRecordKind.dance:
      case SyncRecordKind.program:
        final body = Map<String, Object?>.from(blob.body)
          ..remove('updatedAt')
          ..remove('deletedAt');
        return contentHash(body);
      case SyncRecordKind.choreographer:
      case SyncRecordKind.tag:
      case SyncRecordKind.publishedSource:
      case SyncRecordKind.customFieldDef:
      case SyncRecordKind.difficultyLevel:
      case SyncRecordKind.venue:
      case SyncRecordKind.setting:
      case SyncRecordKind.glossaryEntry:
      case SyncRecordKind.figureNote:
      case SyncRecordKind.eventRule:
        return bodyHash;
    }
  }

  bool get isDeleted => blob.deletedAt != null;

  DateTime get updatedAt => blob.updatedAt;

  DateTime get existenceAt => blob.existenceAt;
}

/// The action required for one address after comparing all available copies.
///
/// [review] leaves both sides untouched and hands the user the choice
/// (sync-spec §6.3): bodies at an equal `updatedAt` that differ in what the
/// user is shown, which no convergent rule may decide on the user's behalf (a
/// tie in nothing the user is shown is settled instead), and a changed/changed
/// conflict on a whole-collection setting, where last-writer-wins would
/// discard one device's entire set.
enum SyncMergeAction { none, upload, download, report, review, dropBaseline }

/// The settings keys whose single value is a whole user-built collection.
///
/// A changed/changed conflict on one of these is routed to review instead of
/// resolved by last-writer-wins, because the losing side is not one edit but
/// every dialect, theme, shorthand or snippet that device holds (ADR-004,
/// *Consequences*). The app declares the same keys beside the controllers that
/// own them; `app/test/sync/sync_whole_collection_keys_test.dart` holds the
/// two together.
const Set<String> syncWholeCollectionSettingKeys = {
  'compound_shorthands',
  'custom_dialects',
  'custom_dialects_ecd',
  'custom_dialects_square',
  'custom_themes',
  'shorthand_mappings',
  'user_figure_shorthands',
  'walkthrough_snippets',
};

/// A conflict the user must decide: the versions on offer for one record.
///
/// [local] is this device's live copy, when it holds one. [candidates] are the
/// other versions, one per version that looks different from [local] and from
/// each other ([syncUserVisibleBody]), each the newest copy of what it shows.
/// Neither is applied; storage queues them for review (sync-spec §6.6).
class SyncMergeConflict {
  const SyncMergeConflict({
    required this.local,
    required this.candidates,
    this.copies = const {},
  });

  final SyncMergeCandidate? local;
  final List<SyncMergeCandidate> candidates;

  /// The wire hashes of every other copy on offer that is not shown: an older
  /// copy of a version in [candidates], or a copy that looks the same as
  /// [local] or a shown candidate ([syncUserVisibleBody]). Never [local]'s own
  /// hash or a shown candidate's. A choice goes
  /// against these too, so they are recorded with it; recording only the
  /// shown copies would let a hidden one raise the choice again.
  final Set<String> copies;
}

/// One result of the total baseline merge table.
class SyncMergeDecision {
  const SyncMergeDecision({
    required this.address,
    required this.action,
    this.winner,
    this.report,
    this.conflict,
  });

  final SyncRecordAddress address;
  final SyncMergeAction action;
  final SyncMergeCandidate? winner;
  final SyncReport? report;

  /// Set exactly when [action] is [SyncMergeAction.review].
  final SyncMergeConflict? conflict;

  bool get changesLocalState =>
      action == SyncMergeAction.download ||
      action == SyncMergeAction.dropBaseline;
}

/// The complete result of one pure merge calculation.
class SyncMergePlan {
  const SyncMergePlan({required this.decisions, required this.reports});

  final List<SyncMergeDecision> decisions;
  final List<SyncReport> reports;

  Iterable<SyncMergeDecision> get uploads =>
      decisions.where((decision) => decision.action == SyncMergeAction.upload);

  Iterable<SyncMergeDecision> get downloads => decisions.where(
    (decision) => decision.action == SyncMergeAction.download,
  );

  Iterable<SyncMergeDecision> get reviews =>
      decisions.where((decision) => decision.action == SyncMergeAction.review);
}

/// One deterministic live-dance merge discovered during a fresh attach.
///
/// The [winner] already contains the merged body under the lexicographically
/// smallest dance ID. [losingIds] are the identities that must be aliased,
/// rewired, and removed by the storage transaction.
class SyncDanceDedupeMerge {
  const SyncDanceDedupeMerge({required this.winner, required this.losingIds});

  final SyncMergeCandidate winner;
  final List<String> losingIds;
}

/// A title match whose choreography is not equal and therefore needs the
/// durable review surface rather than a silent merge.
class SyncDanceDedupeAmbiguity {
  const SyncDanceDedupeAmbiguity({required this.left, required this.right});

  final SyncMergeCandidate left;
  final SyncMergeCandidate right;

  String get firstId =>
      left.blob.id.compareTo(right.blob.id) <= 0 ? left.blob.id : right.blob.id;

  String get secondId =>
      left.blob.id.compareTo(right.blob.id) <= 0 ? right.blob.id : left.blob.id;

  /// The candidate stored in the canonical `(firstId, secondId)` queue row.
  SyncMergeCandidate get candidate => left.blob.id == secondId ? left : right;
}

/// The pure result of comparing all live dance candidates in a fresh union.
class SyncFreshAttachDedupePlan {
  const SyncFreshAttachDedupePlan({
    required this.merges,
    required this.ambiguities,
    required this.aliases,
  });

  final List<SyncDanceDedupeMerge> merges;
  final List<SyncDanceDedupeAmbiguity> ambiguities;
  final Map<String, String> aliases;
}

/// Merges live dance candidates after an explicit dedupe decision.
///
/// The caller may use this for a choreography ambiguity only after the user
/// chose Merge. Automatic fresh-attach planning calls the same helper only
/// for candidates whose choreography already matches.
SyncDanceDedupeMerge mergeDanceCandidates(
  Iterable<SyncMergeCandidate> candidates,
) {
  final group = candidates.toList(growable: false)
    ..sort((left, right) => left.blob.id.compareTo(right.blob.id));
  if (group.length < 2 ||
      group.any(
        (candidate) =>
            candidate.blob.kind != SyncRecordKind.dance || candidate.isDeleted,
      )) {
    throw ArgumentError(
      'dance merge requires at least two live dance candidates',
    );
  }
  final survivor = group.first;
  final latestUpdatedAt = group
      .map((candidate) => candidate.blob.updatedAt)
      .reduce((left, right) => left.isAfter(right) ? left : right);
  final merged = SyncMergeCandidate(
    blob: SyncRecordBlob(
      v: survivor.blob.v,
      kind: SyncRecordKind.dance,
      id: survivor.blob.id,
      updatedAt: latestUpdatedAt.add(storedTimestampTick),
      deletedAt: null,
      existenceAt: group
          .map((candidate) => candidate.blob.existenceAt)
          .reduce((left, right) => left.isAfter(right) ? left : right),
      body: _mergeDanceBodies(group, survivor.blob.id),
    ),
  );
  return SyncDanceDedupeMerge(
    winner: merged,
    losingIds: List.unmodifiable([
      for (final candidate in group.skip(1)) candidate.blob.id,
    ]),
  );
}

/// Finds live dance duplicates without touching storage.
///
/// Matching intentionally delegates title normalization to the shipped import
/// normalizer. Choreography comparison includes figure parameters and all
/// intrinsic fields, while collections and non-choreography scalars are
/// resolved only after a match is established.
SyncFreshAttachDedupePlan planFreshAttachDedupe(
  Iterable<SyncMergeCandidate> candidates,
) {
  final liveDances = [
    for (final candidate in candidates)
      if (candidate.blob.kind == SyncRecordKind.dance &&
          !candidate.isDeleted &&
          candidate.blob.body['title'] is String)
        candidate,
  ]..sort((left, right) => left.blob.id.compareTo(right.blob.id));

  final byTitle = <String, List<SyncMergeCandidate>>{};
  for (final candidate in liveDances) {
    final title = normalizeTitle(candidate.blob.body['title']! as String);
    if (title.isEmpty) continue;
    byTitle.putIfAbsent(title, () => []).add(candidate);
  }

  final choreographyGroups = <List<SyncMergeCandidate>>[];
  final ambiguities = <SyncDanceDedupeAmbiguity>[];
  for (final titleCandidates in byTitle.values) {
    final byChoreography = <String, List<SyncMergeCandidate>>{};
    for (final candidate in titleCandidates) {
      byChoreography
          .putIfAbsent(_syncChoreographyKey(candidate.blob.body), () => [])
          .add(candidate);
    }
    final groups = byChoreography.values.toList()
      ..forEach(
        (group) =>
            group.sort((left, right) => left.blob.id.compareTo(right.blob.id)),
      )
      ..sort(
        (left, right) => left.first.blob.id.compareTo(right.first.blob.id),
      );
    choreographyGroups.addAll(groups);
    for (var i = 0; i < groups.length; i++) {
      for (var j = i + 1; j < groups.length; j++) {
        ambiguities.add(
          SyncDanceDedupeAmbiguity(
            left: groups[i].first,
            right: groups[j].first,
          ),
        );
      }
    }
  }

  final merges = <SyncDanceDedupeMerge>[];
  final aliases = <String, String>{};
  for (final group in choreographyGroups) {
    if (group.length < 2) continue;
    final merge = mergeDanceCandidates(group);
    for (final losingId in merge.losingIds) {
      aliases[losingId] = merge.winner.blob.id;
    }
    merges.add(merge);
  }

  ambiguities.sort((left, right) {
    final first = left.firstId.compareTo(right.firstId);
    return first == 0 ? left.secondId.compareTo(right.secondId) : first;
  });
  merges.sort((left, right) {
    final first = left.winner.blob.id.compareTo(right.winner.blob.id);
    return first == 0
        ? left.losingIds.first.compareTo(right.losingIds.first)
        : first;
  });
  return SyncFreshAttachDedupePlan(
    merges: List.unmodifiable(merges),
    ambiguities: List.unmodifiable(ambiguities),
    aliases: Map.unmodifiable(aliases),
  );
}

String _syncChoreographyKey(Map<String, Object?> body) =>
    contentHash(choreographyFingerprint(body));

Map<String, Object?> _mergeDanceBodies(
  List<SyncMergeCandidate> candidates,
  String survivorId,
) {
  final survivor = candidates.firstWhere(
    (candidate) => candidate.blob.id == survivorId,
  );
  final latest = _latestDanceCandidate(candidates, survivorId);
  final body = _copySyncBody(survivor.blob.body)..['id'] = survivorId;

  for (final key in const [
    'walkthrough',
    'rating',
    'status',
    'composedOn',
    'revisedOn',
  ]) {
    if (latest.blob.body.containsKey(key)) {
      body[key] = latest.blob.body[key];
    }
  }
  // Left out of the choreography fingerprint (`dedupe.dart`): a build older
  // than schema v42 never sees them, so including them would split one dance
  // into two fingerprints. Each is omitted from a body when it holds its
  // default, so in a copy a build that knows them wrote, a missing key is the
  // default, not "keep the survivor's": the latest copy's value wins, or its
  // clear. No build up to v0.10.0-beta writes any of them, and this build's
  // copy that holds none is the same bytes as one of those, so a latest copy
  // that holds none of them cannot say it cleared any: each is then taken
  // from the most recent copy that holds it (sync-spec §6.7, pre-release
  // audit finding MIG-05).
  final speaksForNewFields = _holdsPostV010DanceField(latest.blob.body);
  SyncMergeCandidate source(bool Function(Map<String, Object?> body) holds) {
    if (speaksForNewFields) return latest;
    return _mostRecentDanceCandidate(
          candidates,
          survivorId,
          where: (candidate) => holds(candidate.blob.body),
        ) ??
        latest;
  }

  for (final key in _postV010DanceScalars) {
    if (key == 'barnesReference') continue;
    final from = source((b) => b.containsKey(key)).blob.body;
    if (from.containsKey(key)) {
      body[key] = from[key];
    } else {
      body.remove(key);
    }
  }
  // The Barnes reference likewise, but only from a copy of the merged
  // dance's own form: the merged body keeps the survivor's form, and only an
  // ECD dance holds one (`formHasBarnesReference`), so a copy of another
  // form says nothing about it and must not clear or set the survivor's.
  final barnes = source(
    (b) => b['form'] == body['form'] && b.containsKey('barnesReference'),
  ).blob.body;
  if (barnes['form'] == body['form']) {
    if (barnes.containsKey('barnesReference')) {
      body['barnesReference'] = barnes['barnesReference'];
    } else {
      body.remove('barnesReference');
    }
  }
  // The tempo (#2969) from a copy of the merged dance's own form too, as the
  // Barnes reference, but with its own test of which copy speaks for it: a
  // build up to v0.11.2-beta never sets one (it only keeps and puts back a
  // tempo a newer build sent it), and those builds do write the keys above,
  // so a latest copy that holds them may not carry a tempo: a duplicate such
  // a build created never had one. A copy that holds no tempo cannot say it cleared one, so the most
  // recent copy of the same form that holds one supplies it.
  final tempo = _mostRecentDanceCandidate(
    candidates,
    survivorId,
    where: (candidate) =>
        candidate.blob.body['form'] == body['form'] &&
        candidate.blob.body.containsKey('tempo'),
  )?.blob.body['tempo'];
  if (tempo == null) {
    body.remove('tempo');
  } else {
    body['tempo'] = tempo;
  }
  // A stated beats per bar (#2970) by the tempo's rule, for the same reason:
  // no build up to v0.11.2-beta sets one, so a latest copy without the key
  // may be one such a build created rather than one that cleared it. Only a
  // copy with the merged (survivor's) phrase structure speaks for it: the
  // review queue's Merge joins copies whose choreography, and so structure,
  // can differ, and a count set beside another structure would miscount the
  // survivor's figures.
  final beatsPerBar = _mostRecentDanceCandidate(
    candidates,
    survivorId,
    where: (candidate) =>
        candidate.blob.body['form'] == body['form'] &&
        candidate.blob.body['phraseStructure'] == body['phraseStructure'] &&
        candidate.blob.body.containsKey('beatsPerBar'),
  )?.blob.body['beatsPerBar'];
  if (beatsPerBar == null) {
    body.remove('beatsPerBar');
  } else {
    body['beatsPerBar'] = beatsPerBar;
  }
  // The improper mark likewise: only an ECD dance holds one
  // (`formHasImproperFlag`), so only a copy of the merged dance's form speaks
  // for it.
  final improperSource = source(
    (b) =>
        b['form'] == body['form'] &&
        b['formation'] is Map &&
        (b['formation']! as Map)['improper'] == true,
  ).blob.body;
  final improperFormation = improperSource['formation'];
  final survivorFormation = body['formation'];
  if (improperSource['form'] == body['form'] &&
      improperFormation is Map &&
      survivorFormation is Map) {
    final formation = Map<String, Object?>.from(survivorFormation);
    if (improperFormation['improper'] == true) {
      formation['improper'] = true;
    } else {
      formation.remove('improper');
    }
    // An English formation's fields (ADR-009) describe one shape, improper
    // flag and detail. A copy without them may be one an older build made, so
    // the most recent copy with the merged three supplies them. Fields an
    // older build's edit left behind, which no longer agree with their own
    // copy's formation, supply nothing.
    bool sameFormation(Object? other) {
      if (other is! Map ||
          other['shape'] != formation['shape'] ||
          other['detail'] != formation['detail'] ||
          (other['improper'] == true) != (formation['improper'] == true)) {
        return false;
      }
      final fields = EcdFormationFields.tryFromJson(other['fields']);
      final shape = FormationShape.values.asNameMap()[other['shape']];
      final detail = other['detail'];
      return fields == null ||
          shape == null ||
          fields.agreesWith(
            Formation(
              shape,
              detail: detail is String ? detail : null,
              improper: other['improper'] == true,
            ),
          );
    }

    final fields = _mostRecentDanceCandidate(
      candidates,
      survivorId,
      where: (candidate) {
        final other = candidate.blob.body['formation'];
        return candidate.blob.body['form'] == body['form'] &&
            sameFormation(other) &&
            (other! as Map).containsKey('fields');
      },
    )?.blob.body['formation'];
    if (fields is Map) {
      formation['fields'] = fields['fields'];
    } else {
      formation.remove('fields');
    }
    body['formation'] = formation;
  }

  body['authorIds'] = _unionStrings(candidates, 'authorIds');
  // Interpreters union as authors do, and like the keys above the list is
  // left out when empty.
  final interpreterIds = _unionStrings(candidates, 'interpreterIds');
  if (interpreterIds.isEmpty) {
    body.remove('interpreterIds');
  } else {
    body['interpreterIds'] = interpreterIds;
  }
  // Every copy's other titles are kept, as interpreters are, up to the
  // bound every [Dance] holds (so the merged body decodes to itself); omitted
  // when there are none.
  final alternateTitles = normalizeAlternateTitles(
    _unionStrings(candidates, 'alternateTitles'),
  );
  if (alternateTitles.isEmpty) {
    body.remove('alternateTitles');
  } else {
    body['alternateTitles'] = alternateTitles;
  }
  body['tagIds'] = _unionStrings(candidates, 'tagIds');
  body['customFields'] = _unionObjects(
    candidates,
    'customFields',
    keyOf: (value) => value is Map && value['fieldId'] is String
        ? value['fieldId']! as String
        : canonicalJson(value),
  );
  body['links'] = _unionObjects(
    candidates,
    'links',
    keyOf: (value) => value is Map && value['id'] is String
        ? value['id']! as String
        : canonicalJson(value),
  );
  body['sourceCitations'] = _unionObjects(
    candidates,
    'sourceCitations',
    keyOf: (value) => value is Map && value['sourceId'] is String
        ? value['sourceId']! as String
        : canonicalJson(value),
  );
  return body;
}

/// The dance body keys no build up to v0.10.0-beta writes, which this build
/// writes only when set (`archiveDanceToJson`); a merge takes each from one
/// copy. With [_postV010DanceUnions] and `formation.improper` they are what
/// tells a copy a newer build wrote from one that cannot know them.
const List<String> _postV010DanceScalars = [
  'meter',
  'musicalKey',
  'interpretedOn',
  'barnesReference',
  // The square fields (ADR-007 §8.1), kept for every form.
  'squareKind',
  'repeatOrder',
  'repeatOrderText',
  'newPartner',
  'newPartnerText',
  'singing',
  'freeForm',
];

/// Like [_postV010DanceScalars], but unioned across copies by a merge.
const List<String> _postV010DanceUnions = ['alternateTitles', 'interpreterIds'];

/// Whether [body] holds a field only a build newer than v0.10.0-beta writes.
/// Such a build knows them all, so what the body leaves out it cleared.
bool _holdsPostV010DanceField(Map<String, Object?> body) {
  if (_postV010DanceScalars.any(body.containsKey)) return true;
  if (_postV010DanceUnions.any(body.containsKey)) return true;
  final formation = body['formation'];
  return formation is Map && formation.containsKey('improper');
}

/// The most recently edited of [candidates] that satisfies [where], ties
/// going to [survivorId] as in [_latestDanceCandidate]; null when none does.
SyncMergeCandidate? _mostRecentDanceCandidate(
  List<SyncMergeCandidate> candidates,
  String survivorId, {
  required bool Function(SyncMergeCandidate candidate) where,
}) {
  final matching = [
    for (final candidate in candidates)
      if (where(candidate)) candidate,
  ];
  return matching.isEmpty ? null : _latestDanceCandidate(matching, survivorId);
}

SyncMergeCandidate _latestDanceCandidate(
  List<SyncMergeCandidate> candidates,
  String survivorId,
) {
  var latest = candidates.first;
  for (final candidate in candidates.skip(1)) {
    final comparison = candidate.blob.updatedAt.compareTo(
      latest.blob.updatedAt,
    );
    if (comparison > 0 ||
        (comparison == 0 &&
            candidate.blob.id == survivorId &&
            latest.blob.id != survivorId)) {
      latest = candidate;
    }
  }
  return latest;
}

List<String> _unionStrings(List<SyncMergeCandidate> candidates, String key) {
  final result = <String>[];
  final seen = <String>{};
  for (final candidate in candidates) {
    final values = candidate.blob.body[key];
    if (values is! List) continue;
    for (final value in values) {
      if (value is String && seen.add(value)) result.add(value);
    }
  }
  return result;
}

List<Object?> _unionObjects(
  List<SyncMergeCandidate> candidates,
  String field, {
  required String Function(Object?) keyOf,
}) {
  final values = <String, ({Object? value, SyncMergeCandidate source})>{};
  for (final candidate in candidates) {
    final raw = candidate.blob.body[field];
    if (raw is! List) continue;
    for (final value in raw) {
      final valueKey = keyOf(value);
      final previous = values[valueKey];
      if (previous == null ||
          _prefersDanceCandidate(
            candidate,
            previous.source,
            candidates.first,
          )) {
        values[valueKey] = (value: value, source: candidate);
      }
    }
  }
  return [for (final entry in values.entries) entry.value.value];
}

bool _prefersDanceCandidate(
  SyncMergeCandidate candidate,
  SyncMergeCandidate other,
  SyncMergeCandidate survivor,
) {
  final comparison = candidate.blob.updatedAt.compareTo(other.blob.updatedAt);
  if (comparison != 0) return comparison > 0;
  if (candidate.blob.id == survivor.blob.id) return true;
  return other.blob.id != survivor.blob.id &&
      candidate.blob.id.compareTo(other.blob.id) < 0;
}

Map<String, Object?> _copySyncBody(Map<String, Object?> body) {
  Object? copy(Object? value) {
    if (value is Map) {
      return {
        for (final entry in value.entries)
          if (entry.key is String) entry.key as String: copy(entry.value),
      };
    }
    if (value is List) return [for (final item in value) copy(item)];
    return value;
  }

  return copy(body) as Map<String, Object?>;
}

/// Pure implementation of the steady-state baseline table.
class SyncMergeEngine {
  const SyncMergeEngine();

  /// Calculates actions for every address named by local state, the baseline,
  /// or any peer. A missing peer entry is absence from that manifest, not a
  /// deletion.
  ///
  /// [decidedAgainst] holds, per whole-collection setting, the wire hashes of
  /// the versions the user chose against on this device (sync-spec §6.6); see
  /// [_wholeCollectionConflict].
  SyncMergePlan plan({
    required Map<SyncRecordAddress, SyncMergeCandidate?> local,
    required Map<SyncRecordAddress, SyncBaselineEntry> baseline,
    required Iterable<Map<SyncRecordAddress, SyncMergeCandidate?>> peers,
    bool freshAttach = false,
    Set<SyncRecordAddress> unresolved = const {},
    Map<SyncRecordAddress, Set<String>> decidedAgainst = const {},
    Map<SyncRecordKind, Map<String, String>> aliases = const {},
  }) {
    final peerMaps = peers.toList(growable: false);
    final addresses = <SyncRecordAddress>{
      ...local.keys,
      ...baseline.keys.map(
        (entry) => (kind: entry.kind, recordId: entry.recordId),
      ),
      for (final peer in peerMaps) ...peer.keys,
    }.toList()..sort(_compareAddress);

    final decisions = <SyncMergeDecision>[];
    final reports = <SyncReport>[];
    for (final address in addresses) {
      if (unresolved.contains(address)) continue;
      final baselineEntry = baseline[address];
      final localCandidate = local[address];
      final remoteCandidates = [for (final peer in peerMaps) ?peer[address]];

      if (baselineEntry != null &&
          localCandidate == null &&
          remoteCandidates.isEmpty) {
        decisions.add(
          SyncMergeDecision(
            address: address,
            action: SyncMergeAction.dropBaseline,
          ),
        );
        continue;
      }

      if (localCandidate == null && remoteCandidates.isEmpty) continue;

      if (localCandidate != null && remoteCandidates.isEmpty) {
        final changed =
            baselineEntry == null ||
            localCandidate.wireHash != baselineEntry.wireHash;
        if (changed) {
          decisions.add(
            SyncMergeDecision(
              address: address,
              action: SyncMergeAction.upload,
              winner: localCandidate,
            ),
          );
        }
        continue;
      }

      if (localCandidate == null) {
        final resolution = _resolve(
          local: null,
          remotes: remoteCandidates,
          baselineEntry: baselineEntry,
          freshAttach: freshAttach,
          decidedAgainst: decidedAgainst[address] ?? const {},
          aliases: aliases,
          address: address,
        );
        if (resolution.conflict != null) {
          decisions.add(
            SyncMergeDecision(
              address: address,
              action: SyncMergeAction.review,
              conflict: resolution.conflict,
            ),
          );
        } else if (resolution.report != null) {
          reports.add(resolution.report!);
          decisions.add(
            SyncMergeDecision(
              address: address,
              action: SyncMergeAction.report,
              report: resolution.report,
            ),
          );
        } else {
          decisions.add(
            SyncMergeDecision(
              address: address,
              action: SyncMergeAction.download,
              winner: resolution.winner,
            ),
          );
        }
        continue;
      }

      final resolution = _resolve(
        local: localCandidate,
        remotes: remoteCandidates,
        baselineEntry: baselineEntry,
        freshAttach: freshAttach,
        decidedAgainst: decidedAgainst[address] ?? const {},
        aliases: aliases,
        address: address,
      );
      if (resolution.conflict != null) {
        decisions.add(
          SyncMergeDecision(
            address: address,
            action: SyncMergeAction.review,
            conflict: resolution.conflict,
          ),
        );
        continue;
      }
      if (resolution.report != null) {
        reports.add(resolution.report!);
        decisions.add(
          SyncMergeDecision(
            address: address,
            action: SyncMergeAction.report,
            report: resolution.report,
          ),
        );
        continue;
      }

      final winner = resolution.winner!;
      if (winner.wireHash == localCandidate.wireHash) {
        final hasDifferentRemote = remoteCandidates.any(
          (candidate) => candidate.wireHash != localCandidate.wireHash,
        );
        decisions.add(
          SyncMergeDecision(
            address: address,
            action: hasDifferentRemote
                ? SyncMergeAction.upload
                : SyncMergeAction.none,
            winner: winner,
          ),
        );
      } else {
        decisions.add(
          SyncMergeDecision(
            address: address,
            action: SyncMergeAction.download,
            winner: winner,
          ),
        );
      }
    }

    return SyncMergePlan(
      decisions: List.unmodifiable(decisions),
      reports: List.unmodifiable(reports),
    );
  }

  _Resolution _resolve({
    required SyncMergeCandidate? local,
    required List<SyncMergeCandidate> remotes,
    required SyncBaselineEntry? baselineEntry,
    required bool freshAttach,
    required Set<String> decidedAgainst,
    required Map<SyncRecordKind, Map<String, String>> aliases,
    required SyncRecordAddress address,
  }) {
    final candidates = [?local, ...remotes];
    final maximumExistence = candidates
        .map((candidate) => candidate.existenceAt)
        .reduce((left, right) => left.isAfter(right) ? left : right);
    final existenceWinners = candidates
        .where((candidate) => candidate.existenceAt == maximumExistence)
        .toList(growable: false);
    final deletedWins = existenceWinners.any(
      (candidate) => candidate.isDeleted,
    );

    if (!freshAttach &&
        baselineEntry == null &&
        local != null &&
        !local.isDeleted &&
        deletedWins &&
        maximumExistence.isAfter(local.existenceAt)) {
      return _Resolution.report(
        SyncReport(
          code: SyncReportCode.unseenLocalCreation,
          kind: local.blob.kind,
          recordId: local.blob.id,
          message:
              'A locally-created record would be resolved out of existence '
              'before any peer observed it.',
        ),
      );
    }

    var contentCandidates = candidates
        .where((candidate) => candidate.isDeleted == deletedWins)
        .toList(growable: false);
    if (baselineEntry != null && local != null) {
      final localIsInWinningState = contentCandidates.contains(local);
      final changedRemotes = contentCandidates
          .where((candidate) => candidate.wireHash != baselineEntry.wireHash)
          .toList(growable: false);
      if (localIsInWinningState &&
          (local.wireHash != baselineEntry.wireHash ||
              changedRemotes.isNotEmpty)) {
        // Baseline classification determines which bodies enter the LWW
        // comparison: an unchanged peer must not erase a local-only edit.
        contentCandidates = [local, ...changedRemotes];
      }
    }
    final wholeCollection = _wholeCollectionConflict(
      local: local,
      contentCandidates: contentCandidates,
      baselineEntry: baselineEntry,
      deletedWins: deletedWins,
      decidedAgainst: decidedAgainst,
      aliases: aliases,
    );
    if (wholeCollection != null) return _Resolution.review(wholeCollection);
    final maximumUpdated = contentCandidates
        .map((candidate) => candidate.updatedAt)
        .reduce((left, right) => left.isAfter(right) ? left : right);
    final updatedWinners = contentCandidates
        .where((candidate) => candidate.updatedAt == maximumUpdated)
        .toList(growable: false);
    // One version is the common case: nothing to compare.
    final contentHashes = updatedWinners.length == 1
        ? const <SyncMergeCandidate, String>{}
        : {
            for (final candidate in updatedWinners)
              candidate: _contentHash(candidate, aliases),
          };
    final hashes = contentHashes.values.toSet();
    var invisibleTie = false;
    // Set when the tied versions are one dance once each is stored as this
    // build stores a dance (below): what every one of them reads as then.
    String? asStoredVisible;
    if (hashes.length > 1) {
      // A live tie goes to the user (§6.3): there is no newer edit to prefer,
      // and any rule that picked one would discard the other without asking.
      // Unless nothing the user is shown differs: then the choice is
      // arbitrary, and is made below the same way on every device.
      // A tie between tombstones offers nothing a user could meaningfully
      // choose between, so it stays a report.
      if (!deletedWins) {
        final visible = updatedWinners
            .map((candidate) => _visibleHash(candidate, aliases))
            .toSet();
        if (visible.length > 1) {
          // Dances that differ only in figures a save on this build would
          // store differently — a borrowed figure one copy holds and the
          // twin the other was upgraded to (ADR-010 §4.6), or a legacy move
          // ID — are one dance: nothing the user could weigh differs once
          // each is stored. Typically one device upgraded with twin tables
          // the other's build lacks, both at the one-tick stamp
          // (`DanceRepository.upgradeBorrowedTwinsInStore`). Settled below
          // without asking, the same way on every device running this build
          // (sync-spec §6.3, amended 2026-12-13; the maintainer's decision
          // that day, "One tick past + auto-resolve"). A build whose twin
          // tables cannot see the two as one still asks.
          final asStored = address.kind == SyncRecordKind.dance
              ? updatedWinners
                    .map(
                      (candidate) => _asStoredVisibleHash(candidate, aliases),
                    )
                    .toSet()
              : const <String>{};
          if (asStored.length != 1) {
            return _Resolution.review(
              _conflict(
                local: local != null && !local.isDeleted ? local : null,
                offered: updatedWinners,
                aliases: aliases,
              ),
            );
          }
          asStoredVisible = asStored.single;
        }
        // The versions also differ in something this build keeps for a newer
        // version and cannot judge. It neither settles the tie — the pick
        // below could keep the copy without the newer field, everywhere — nor
        // asks, since its user would see no difference. It stands aside,
        // keeping its own copy and writing nothing, and leaves the choice to
        // a device that understands the field; that choice then arrives here
        // as a newer version like any other. Decided by Isaac (maintainer) in
        // planning this change (spec §6.7).
        final unseeable = updatedWinners.map(_unseeableHash).toSet();
        if (unseeable.length > 1) {
          final first = updatedWinners.first;
          return _Resolution.report(
            SyncReport(
              code: SyncReportCode.newerRecordFields,
              kind: first.blob.kind,
              recordId: address.recordId,
              peerId: updatedWinners
                  .firstWhere(
                    (candidate) => !identical(candidate, local),
                    orElse: () => first,
                  )
                  .peerId,
              message:
                  'Versions with the same updatedAt differ only in fields a '
                  'newer version of the app syncs; left to a device that '
                  'understands them.',
            ),
          );
        }
        invisibleTie = true;
      }
    }
    if (hashes.length > 1 && !invisibleTie) {
      final first = updatedWinners.first;
      return _Resolution.report(
        SyncReport(
          code: SyncReportCode.equalUpdatedAt,
          kind: first.blob.kind,
          recordId: first.blob.id,
          message:
              'Different record bodies have the same updatedAt; no winner '
              'was selected.',
        ),
      );
    }

    // Among tied copies, keep content every device would keep: the same
    // content when there is one (copies differing only in ids, which are one
    // record), else — a tie in nothing the user is shown — the content whose
    // hash is lowest, since every device holds the same versions whatever
    // ids it files them under. Of the copies holding that content, prefer
    // one already filed under this address — this device's first (nothing to
    // write) — so that every device settles on the surviving id even where
    // its own copy still names a merged-away one; then this device's; then
    // the lowest wire hash, so the pick never depends on peer order.
    //
    // A tie settled as one dance once stored ([asStoredVisible]) keeps, by
    // the same lowest-hash rule, a copy already stored that way when any is:
    // the upgraded body, which no upgrade rewrites again. When none is, the
    // copy kept is not yet as stored: if it still holds a borrowed figure a
    // twin maps fully, the upgrade after the sync pass rewrites it one tick
    // past its stamp — the same body and the same stamp on every device
    // running this build, so they agree again; if it differs only in a
    // legacy move ID, it waits for its next save, the same kept copy on
    // every such device meanwhile.
    final keptFrom = asStoredVisible == null
        ? hashes
        : {
            for (final candidate in updatedWinners)
              if (_visibleHash(candidate, aliases) == asStoredVisible)
                contentHashes[candidate]!,
          };
    final keptBody = hashes.isEmpty
        ? null
        : ((keptFrom.isEmpty ? hashes : keptFrom).toList()..sort()).first;
    final keptBodies =
        updatedWinners
            .where(
              (candidate) =>
                  keptBody == null || contentHashes[candidate] == keptBody,
            )
            .toList()
          ..sort((left, right) {
            int rank(SyncMergeCandidate candidate) =>
                (candidate.blob.id == address.recordId ? 0 : 2) +
                (identical(candidate, local) ? 0 : 1);
            final byRank = rank(left).compareTo(rank(right));
            return byRank != 0
                ? byRank
                : left.wireHash.compareTo(right.wireHash);
          });
    final contentWinner = keptBodies.first;
    // Among tied tombstones, the copy carrying the permanent-deletion mark
    // wins: it is the same deletion, only further along, and taking a plain
    // copy's `deletedAt` would show the record in Recently deleted again.
    // The choice is among deleted copies only, so it never outranks a revival.
    final existenceWinner = existenceWinners.firstWhere(
      (candidate) =>
          candidate.isDeleted && isPermanentlyDeleted(candidate.blob.deletedAt),
      orElse: () => existenceWinners.firstWhere(
        (candidate) => candidate.isDeleted,
        orElse: () => existenceWinners.first,
      ),
    );
    // A tied copy kept from another device is filed as this device would
    // store it — under this address, citing surviving ids — so applying it
    // changes nothing reconciliation would rewrite. Rewriting there would
    // re-stamp it as a new edit and every device would download a version
    // nobody made; and the write is guarded under this address.
    var winnerId = contentWinner.blob.id;
    var winnerBody = contentWinner.blob.body;
    if (updatedWinners.length > 1 && !identical(contentWinner, local)) {
      if (aliases.isNotEmpty) {
        winnerBody = syncResolveComparedReferences(winnerBody, aliases);
      }
      if (winnerId != address.recordId &&
          address.kind != SyncRecordKind.setting) {
        winnerId = address.recordId;
        winnerBody = {...winnerBody, 'id': address.recordId};
      }
    }
    final winner = SyncMergeCandidate.fromBlob(
      SyncRecordBlob(
        v: contentWinner.blob.v,
        kind: contentWinner.blob.kind,
        id: winnerId,
        updatedAt: contentWinner.updatedAt,
        deletedAt: existenceWinner.blob.deletedAt,
        existenceAt: existenceWinner.existenceAt,
        body: winnerBody,
      ),
      peerId: contentWinner.peerId,
    );
    return _Resolution.winner(winner);
  }

  /// A changed/changed conflict on a whole-collection setting, or null.
  ///
  /// The conflict is between every version that changed since the baseline
  /// — this device's and any peer's alike; with no baseline (a fresh attach,
  /// or a key the devices never agreed on) every version counts as changed.
  /// Two or more distinct changed bodies go to review, whichever devices hold
  /// them: two peers that each changed the set while this device held the
  /// agreed one, or held none, would otherwise have the newer set silently
  /// discard the other. A single changed version is an ordinary one-sided
  /// edit and syncs normally.
  ///
  /// A version whose wire hash is in [decidedAgainst] is not counted: the user
  /// already chose against it on this device, and the choice — stamped past
  /// every version on offer — wins last-writer-wins against it. Without this
  /// the choice could not end the conflict, because the baseline advances only
  /// once a peer carries the chosen version, and a peer that has not synced
  /// since, or a leftover manifest that never will, still publishes the old
  /// one. This device's own copy is never dropped.
  SyncMergeConflict? _wholeCollectionConflict({
    required SyncMergeCandidate? local,
    required List<SyncMergeCandidate> contentCandidates,
    required SyncBaselineEntry? baselineEntry,
    required bool deletedWins,
    required Set<String> decidedAgainst,
    required Map<SyncRecordKind, Map<String, String>> aliases,
  }) {
    if (deletedWins || contentCandidates.isEmpty) return null;
    final key = contentCandidates.first.blob;
    if (key.kind != SyncRecordKind.setting ||
        !syncWholeCollectionSettingKeys.contains(key.id)) {
      return null;
    }
    final changed = [
      for (final candidate in contentCandidates)
        if (!candidate.isDeleted &&
            (baselineEntry == null ||
                candidate.wireHash != baselineEntry.wireHash) &&
            (identical(candidate, local) ||
                !decidedAgainst.contains(candidate.wireHash)))
          candidate,
    ];
    if (changed.map((candidate) => candidate.bodyHash).toSet().length < 2) {
      return null;
    }
    return _conflict(
      local: local != null && !local.isDeleted ? local : null,
      offered: changed,
      aliases: aliases,
    );
  }

  /// Builds the user's choice: this device's live copy, plus one candidate
  /// per version that looks different from it and from each other
  /// ([syncUserVisibleContentHash]). Each is the newest copy of what it
  /// shows, ties broken by wire hash, so every pass queues the same rows. The
  /// copies not shown are named in [SyncMergeConflict.copies].
  SyncMergeConflict _conflict({
    required SyncMergeCandidate? local,
    required List<SyncMergeCandidate> offered,
    required Map<SyncRecordKind, Map<String, String>> aliases,
  }) {
    final localVisible = local == null ? null : _visibleHash(local, aliases);
    final byBody = <String, SyncMergeCandidate>{};
    for (final candidate in offered) {
      if (identical(candidate, local)) continue;
      final visible = _visibleHash(candidate, aliases);
      if (visible == localVisible) continue;
      final current = byBody[visible];
      if (current == null ||
          candidate.updatedAt.isAfter(current.updatedAt) ||
          (candidate.updatedAt == current.updatedAt &&
              candidate.wireHash.compareTo(current.wireHash) < 0)) {
        byBody[visible] = candidate;
      }
    }
    final candidates = byBody.values.toList()
      ..sort((left, right) => left.wireHash.compareTo(right.wireHash));
    final shown = {?local?.wireHash, for (final c in candidates) c.wireHash};
    return SyncMergeConflict(
      local: local,
      candidates: List.unmodifiable(candidates),
      copies: Set.unmodifiable({
        for (final candidate in offered)
          if (!shown.contains(candidate.wireHash)) candidate.wireHash,
      }),
    );
  }

  /// Hashes a copy's content as this device would store it: without its own
  /// `id`, and with references to merged-away records ([aliases]) read as the
  /// records they were merged into.
  ///
  /// A peer's copy of a record whose id was merged away (§6.6, `id_aliases`)
  /// is filed under the surviving id but still names its own, and may still
  /// cite merged-away ids: the same content under other ids is one record,
  /// not a tie. A copy kept from another device is filed this way
  /// ([syncResolveComparedReferences]), so applying it rewrites nothing.
  static String _contentHash(
    SyncMergeCandidate candidate,
    Map<SyncRecordKind, Map<String, String>> aliases,
  ) => contentHash(
    Map<String, Object?>.from(
      syncResolveComparedReferences(candidate.blob.body, aliases),
    )..remove('id'),
  );

  /// What the user of this build is shown of [candidate]: drawn from the part
  /// it syncs only, since nothing it keeps for a newer version is shown here
  /// (spec §6.7).
  static String _visibleHash(
    SyncMergeCandidate candidate,
    Map<SyncRecordKind, Map<String, String>> aliases,
  ) => syncUserVisibleContentHash(
    candidate.blob.kind,
    _knownBody(candidate),
    aliases: aliases,
  );

  /// [_visibleHash] of [candidate], a dance, with its figures read as a save
  /// on this build stores them ([danceFiguresJsonAsStored]: move IDs
  /// normalised, borrowed figures a twin maps fully upgraded). Nothing else
  /// in the body is changed, so two copies with equal hashes differ, in what
  /// the user is shown, only in figures a save would make the same.
  static String _asStoredVisibleHash(
    SyncMergeCandidate candidate,
    Map<SyncRecordKind, Map<String, String>> aliases,
  ) {
    final known = _knownBody(candidate);
    return syncUserVisibleContentHash(candidate.blob.kind, {
      ...known,
      if (known.containsKey('figures'))
        'figures': danceFiguresJsonAsStored(known),
    }, aliases: aliases);
  }

  /// The parts of [candidate] this build keeps for a newer version and cannot
  /// show or judge (spec §6.7): its kept parts, or the whole body of a record
  /// it keeps whole.
  static String _unseeableHash(SyncMergeCandidate candidate) {
    final split = _split(candidate);
    return contentHash(
      split.wholeRecord ? candidate.blob.body : (split.retained ?? const {}),
    );
  }

  static Map<String, Object?> _knownBody(SyncMergeCandidate candidate) {
    final split = _split(candidate);
    return split.wholeRecord ? const {} : split.known;
  }

  static SyncBodyPartition _split(SyncMergeCandidate candidate) =>
      partitionInboundRecordBody(
        candidate.blob.kind,
        candidate.blob.body,
        settingsKey: candidate.blob.kind == SyncRecordKind.setting
            ? candidate.blob.id
            : null,
      );

  static int _compareAddress(SyncRecordAddress left, SyncRecordAddress right) {
    final kind = left.kind.index.compareTo(right.kind.index);
    return kind == 0 ? left.recordId.compareTo(right.recordId) : kind;
  }
}

class _Resolution {
  const _Resolution._({this.winner, this.report, this.conflict});

  const _Resolution.winner(SyncMergeCandidate candidate)
    : this._(winner: candidate);

  const _Resolution.report(SyncReport report) : this._(report: report);

  const _Resolution.review(SyncMergeConflict conflict)
    : this._(conflict: conflict);

  final SyncMergeCandidate? winner;
  final SyncReport? report;
  final SyncMergeConflict? conflict;
}
