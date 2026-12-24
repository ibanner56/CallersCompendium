import 'package:compendium_core/compendium_core.dart';

/// Privacy classification for fields persisted by Athenaeum.
///
/// This registry describes server persistence. W11's upload allow-list remains
/// generated from the shared client registries.
const Map<String, DataClassification> serverFieldClassifications = {
  'stores.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'HMAC-derived store address; plaintext sync IDs are never persisted.',
  ),
  'stores.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'stores.created_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'stores.last_seen': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'stores.bytes_used': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'manifests.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'manifests.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'manifests.device_id': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.protocolIdentifier,
    isIdentity: true,
    note: 'Opaque routing identifier; never adopted from a peer.',
  ),
  'manifests.etag': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'manifests.written_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'manifests.body': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note: 'Contains only the protocol manifest, not record content.',
  ),
  'manifest_refs.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'Copy of manifests.id_key; the GC index is keyed per store.',
  ),
  'manifest_refs.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'manifest_refs.device_id': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.protocolIdentifier,
    isIdentity: true,
    note:
        'Copy of manifests.device_id, so it is the same linkable routing '
        'identifier (§7.3) and is classified identically.',
  ),
  'manifest_refs.hash': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'A blob hash already present in the shareable manifests.body it was '
        'read from; indexing it discloses nothing the body does not.',
  ),
  'indexed_manifests.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'indexed_manifests.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'indexed_manifests.device_id': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.protocolIdentifier,
    isIdentity: true,
    note:
        'Copy of manifests.device_id, so it is the same linkable routing '
        'identifier (§7.3) and is classified identically.',
  ),
  'indexed_manifests.etag': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
    note:
        'Copy of manifests.etag, recording which body the index was read '
        'from; classified as the value it copies.',
  ),
  'blob_refs.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'blob_refs.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'blob_refs.hash': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'blob_refs.size': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.shareable,
  ),
  'blob_refs.uploaded_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'deletion_jobs.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'deletion_jobs.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'Identifies the epoch directory awaiting filesystem cleanup.',
  ),
  'deletion_jobs.queued_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'blob_deletion_jobs.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'blob_deletion_jobs.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'blob_deletion_jobs.hash': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'blob_deletion_jobs.queued_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'suspended_stores.number': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'A counter that names the row to the operator, so nobody has to keep '
        'the sync ID; derived from nothing.',
  ),
  'suspended_stores.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Same peppered store key as stores.id_key; kept until the operator '
        'lifts the suspension, so a refused sync ID stays refused.',
  ),
  'suspended_stores.suspended_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'When the operator suspended the sync ID; kept with the row.',
  ),
  'break_glass_access.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Peppered pseudonymous store key; eligible after 30 days and nulled by '
        'the next hourly sweep.',
  ),
  'break_glass_access.accessed_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'Retained audit timestamp without a linkable store key.',
  ),
  'break_glass_reads.kind': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Whether a break-glass read was a manifest or a blob; retained with '
        'the timestamp after the linkable columns are nulled.',
  ),
  'break_glass_reads.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Same peppered store key as break_glass_access.id_key; nulled with it '
        'by the sweep after 30 days.',
  ),
  'break_glass_reads.epoch': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'Random store epoch read; nulled with id_key after 30 days.',
  ),
  'break_glass_reads.device_id': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Random per-connection device ID whose manifest was read. Unlike the '
        'protocolIdentifier copies in manifest_refs and indexed_manifests, '
        'this audit copy is never served or used to route a request, so it is '
        'deviceScoped; nulled with id_key after 30 days.',
  ),
  'break_glass_reads.hash': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Hash of the blob read, never its content. Nulled with id_key after 30 '
        'days because a content hash can confirm a guessed record.',
  ),
  'break_glass_reads.accessed_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'Retained audit timestamp without a linkable store key.',
  ),
  'diagnostic_events.status': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'diagnostic_events.id_key': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Peppered pseudonymous store key; eligible after 30 days and removed by '
        'the next hourly sweep.',
  ),
  'diagnostic_events.hash': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
  ),
  'diagnostic_events.recorded_at': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note:
        'Diagnostic event timestamp; eligible after 30 days and removed by the '
        'next hourly sweep.',
  ),
  'blob_files.body': DataClassification(
    term: DpvTerm.unclassifiedPersonal,
    subject: DataSubject.thirdParty,
    egress: EgressClass.shareable,
    note:
        'Opaque record payload stored by content hash; may contain third-party '
        'data and is intentionally shareable through Device Sync.',
  ),
  'config.pepper': DataClassification(
    term: DpvTerm.nonPersonal,
    subject: DataSubject.none,
    egress: EgressClass.deviceScoped,
    note: 'Deployment secret; required at startup and never persisted.',
  ),
};

const List<String> serverConfigurationFields = ['config.pepper'];
