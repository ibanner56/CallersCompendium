/// Data classification for every field the application persists.
///
/// Design: `docs/dev/data-classification.md`. This registry is the **single
/// source of truth**: the developer doc is checked against it, and any code that
/// decides whether a field may leave the device reads [EgressClass] from here
/// rather than carrying a second, drifting allow-list.
///
/// ## Why a registry and not doc comments
///
/// Before this file the privacy boundary was prose: `Choreographer` carried a
/// comment saying its `email`/`location` "MUST NOT be emitted in any shareable
/// export". Nothing enforced it, and nothing could answer the same question for
/// the 22 columns of `venues`. A registry is checkable — see
/// `test/privacy/data_classification_coverage_test.dart`, which fails when a
/// schema column has no entry.
///
/// ## Vocabulary
///
/// Field categories use the **W3C Data Privacy Vocabulary (DPV) v2.3**, pinned.
/// DPV is a W3C Community Group Report published under the W3C Software and
/// Document License 2023, which permits reproducing its definitions with
/// attribution — unlike a paywalled standard, every contributor can read the
/// vocabulary they are being asked to tag against. See the design doc for the
/// full rationale, and for why ISO/IEC 19944-1:2020 was evaluated and rejected.
///
/// DPV term URIs are given relative to two namespaces:
/// - `pd:` — <https://w3id.org/dpv/pd#> (personal data categories)
/// - `dpv:` — <https://w3id.org/dpv#> (core vocabulary)
///
/// Two fields we hold have no DPV equivalent, so they use house terms in a
/// `cc:` namespace ([DpvTerm.deceasedFlag], [DpvTerm.websiteUrl]). DPV
/// explicitly sanctions this: the personal-data extension is published
/// separately so that adopters may use other vocabularies or define their own.
library;

import 'package:meta/meta.dart';

/// A data category, expressed as a W3C DPV v2.3 term where one exists.
///
/// [path] is the term's ancestry **with DPV's top-level bucket omitted** —
/// `Tracking` above `Contact`, and `External` above `Identifying`, are
/// container names that mislead a reader of our docs more than they inform
/// (an app whose headline promise is "no tracking" should not print a table
/// filing a venue's city under `Tracking`). The leaf term and its meaningful
/// ancestors are kept verbatim, so the mapping back to DPV stays exact.
enum DpvTerm {
  /// A person's name. DPV: `External → Identifying → Name`.
  name('pd:Name', ['Identifying', 'Name']),

  /// An email address. DPV: `Tracking → Contact → EmailAddress`.
  emailAddress('pd:EmailAddress', ['Contact', 'EmailAddress']),

  /// A telephone number. DPV: `Tracking → Contact → TelephoneNumber`.
  telephoneNumber('pd:TelephoneNumber', ['Contact', 'TelephoneNumber']),

  /// A physical address, undecomposed. DPV places this under two parents:
  /// `Tracking → Contact → PhysicalAddress` and
  /// `Tracking → Location → PhysicalAddress`. [path] follows the `Contact`
  /// branch, which is how the address block is used here.
  physicalAddress('pd:PhysicalAddress', ['Contact', 'PhysicalAddress']),

  /// A street line. DPV: `… → PhysicalAddress → Street`.
  street('pd:Street', ['Contact', 'PhysicalAddress', 'Street']),

  /// A city. DPV: `… → PhysicalAddress → City`.
  city('pd:City', ['Contact', 'PhysicalAddress', 'City']),

  /// A state, province or region. DPV: `… → PhysicalAddress → Region`.
  region('pd:Region', ['Contact', 'PhysicalAddress', 'Region']),

  /// A postal code. DPV: `… → PhysicalAddress → PostalCode`.
  postalCode('pd:PostalCode', ['Contact', 'PhysicalAddress', 'PostalCode']),

  /// A freeform locality — DPV defines this as "city, village, town, portion of
  /// a city as a location", which is exactly the shape of a hand-typed
  /// "Portland, OR". DPV: `… → PhysicalAddress → Locality`.
  locality('pd:Locality', ['Contact', 'PhysicalAddress', 'Locality']),

  /// A country. DPV: `Tracking → Location → Country`.
  country('pd:Country', ['Location', 'Country']),

  /// Personal data that does not decompose into a narrower term above — used
  /// for freeform fields a user may fill with anything, including details about
  /// a person.
  unclassifiedPersonal('dpv:PersonalData', ['PersonalData']),

  /// Information about financial income. DPV: `Financial → Transactional →
  /// Income` (`pd:Income`, "Information about financial income e.g. for
  /// individual or household or family"; verified in DPV v2.3 `pd`).
  income('pd:Income', ['Financial', 'Transactional', 'Income']),

  /// Data that is not about an identifiable person: dance choreography,
  /// structural fields, app configuration.
  nonPersonal('dpv:NonPersonalData', ['NonPersonalData']),

  /// **House term.** Whether a person is deceased. DPV v2.3 has no equivalent
  /// (verified against all 235 `pd:` terms). Ordinary personal data under GDPR
  /// Art. 4(1) rather than an Art. 9 special category, but about a person who
  /// cannot exercise any rights over it.
  deceasedFlag('cc:DeceasedFlag', ['DeceasedFlag']),

  /// **House term.** A website URL. DPV v2.3 has no equivalent (verified
  /// against all 235 `pd:` terms). Names an organisation's public page far more
  /// often than an individual's.
  websiteUrl('cc:WebsiteUrl', ['WebsiteUrl']);

  const DpvTerm(this.uri, this.path);

  /// The term's namespaced URI, e.g. `pd:EmailAddress`.
  final String uri;

  /// The term's ancestry with DPV's top-level bucket omitted; see [DpvTerm].
  final List<String> path;

  /// Whether this term denotes personal data. [websiteUrl] is deliberately
  /// **not** personal: it names an organisation's public page far more often
  /// than an individual's, and the classification that governs it is
  /// [EgressClass], not personhood.
  bool get isPersonalData => this != nonPersonal && this != websiteUrl;

  /// The rendered path used by the developer doc, e.g.
  /// `Contact → PhysicalAddress → City`.
  String get displayPath => path.join(' → ');
}

/// Whose data this is.
///
/// **No published taxonomy supplies this axis**, and it is the one that matters
/// most here: DPV, GDPR and the app-store vocabularies all assume the data
/// subject is the person using the app. In Caller's Compendium the sensitive
/// data is overwhelmingly about people who have never touched it — the contact
/// for a hall, the choreographer of a dance — who cannot consent to a transfer
/// they do not know exists.
enum DataSubject {
  /// Not about a person at all: a dance's title, a figure's beat count.
  none,

  /// About the person using the app.
  appUser,

  /// About someone who does not use the app and has no relationship with it:
  /// venue contacts, choreographers, callers and bands named on a program.
  thirdParty,
}

/// Whether a field may leave the device, and by which route.
///
/// This is the decision every export, share and sync path must consult. It is
/// deliberately about the *route*, not about sensitivity: two fields can both
/// be personal data and still differ here.
///
/// **A known gap: the device's own backup.** The operating system's backup
/// (Android's backup to the user's Google account and its phone-to-phone
/// transfer, an iCloud or computer backup) is not a route the app takes, and
/// today the app does not opt out of it. So it copies the whole database,
/// [deviceScoped] values included, and the pre-migration safety copies in
/// `db_backups` beside it (pre-release audit finding PRIV-03; the privacy
/// policy says so in section 2). This is a gap against [deviceScoped]'s
/// absolute rule, recorded here, not a narrowing of it. Where a note says a
/// value is never backed up or never restored from a backup, it means the
/// app's own backup file. Of what a device backup copies, the app undoes only
/// the Device Sync identity: on Android and iOS, start-up erases
/// `sync_device_id`, and turns Device Sync off if it was on, in a library it
/// recognises as restored from a device backup. That needs the library to have
/// started on such a build before the backup was taken
/// (`app/lib/src/sync/restored_copy_check.dart`, sync-spec §3.3).
enum EgressClass {
  /// May travel by any route the user chooses, including infrastructure the
  /// project operates: file export, share sheet, and device sync.
  shareable,

  /// Must never reach project-operated infrastructure. May leave only by a
  /// transfer the user deliberately initiates between their own devices, or in
  /// a local backup file they control.
  ///
  /// Two recorded exceptions, kept in the entries' notes rather than as a
  /// class of their own, each needing a tick from the user for that one
  /// export:
  ///
  /// * the venue contact columns (`venues.contact*`) go to another person when
  ///   the user ticks them in the pre-share consent dialog;
  /// * the venue address columns (`venues.address1` … `venues.plus4`) go into
  ///   a calendar (.ics) export when the user ticks "Include the venue's
  ///   address" (maintainer decision, issue draft review, 2026-11-22, #2351).
  ///   No other share or export path offers it.
  ///
  /// See those entries in `field_registry.dart`.
  ///
  /// The recovery copy that the "data too old to open" screen shares on a phone
  /// or tablet (`app/lib/src/data/recovery_copy.dart`, pre-release audit
  /// finding F-01) is such a transfer: the user sends it to their own computer
  /// to update it with an older release, and restores the backup that release
  /// exports. It carries shareable columns, the [deviceLocal] columns a backup
  /// carries, shareable settings, and a [deviceLocal] setting only when a
  /// backup carries it; never [deviceScoped], [protocolIdentifier],
  /// [storeAddress] or [derived] data, nor a setting the registry does not
  /// know. The maintainer decided the route and its settings rule (2026-11-27,
  /// the audit's decision sheet, question 39); the rest of the rule, and who
  /// decided each part, is in `recovery_copy.dart`.
  deviceLocal,

  /// Never transmitted by any route, because the value is meaningless or
  /// actively wrong on another device — a window position, a per-device marker,
  /// a per-installation key.
  ///
  /// Distinct from [deviceLocal]: that is withheld because of what it
  /// *contains*, this because of what it *means*. The difference is
  /// behavioural, not editorial — [deviceLocal] data may still move by a direct
  /// device-to-device transfer, while this must not travel by any route at all.
  ///
  /// **"Any route" is absolute, and deliberately so.** An identifier a protocol
  /// must put on the wire in order to function is therefore *not* this class,
  /// however device-specific it is. A draft of Device Sync read "transmitted"
  /// as "transmitted as record content" so that a sync device ID could be
  /// `deviceScoped` and still travel in a request path; that was rejected,
  /// because it makes egress depend on which part of a request a value lands in
  /// rather than on the classification, and because the ruling on #923 turns on
  /// the absolute reading. Such an identifier takes a class of its own —
  /// see `docs/design/sync.md`.
  deviceScoped,

  /// Never transmitted at all. Rebuildable from other fields on arrival, so
  /// sending it would be redundant as well as risky.
  derived,

  /// An opaque value the protocol must transmit — for routing, or as a cache
  /// validator — only to the store it came from, and which is never taken as
  /// this device's own.
  ///
  /// Its members carry no user data by construction: random bytes a device
  /// minted (this device's id, or a peer's as the store lists it), or a
  /// server-issued hash of data that server already holds (a manifest's
  /// `ETag`). See the class table in `docs/design/sync.md`.
  protocolIdentifier,

  /// The address of a shared store on the configured endpoint — in effect a
  /// path on the sync server, which is how the server handles it.
  ///
  /// **This is not access-control data**, and a value in this class must not be
  /// described as a credential, a key, a password or a secret. Users are
  /// allowed and expected to hand it to another person so two people can sync
  /// together; ADR-004 supports that case explicitly. That the server currently
  /// addresses a store by presenting the value in an `Authorization: Bearer`
  /// header is a transport mechanic, not a classification.
  ///
  /// The value may be user-chosen, so it may carry personal content — which is
  /// why it is not [protocolIdentifier], whose guarantee is that its members
  /// carry no user data by construction. It may travel only to the configured
  /// endpoint; the server and any proxy must never retain it recoverably or
  /// write it to a log; and it must never be adopted from a peer. Those rules
  /// hold for an address as much as they would for a secret, on their own
  /// reasons: a share location is not confidential, but it is also not
  /// something to scatter through logs the operator has no use for, and
  /// adopting a peer's address silently repoints this device at another store.
  /// Local persistence is governed by the field's storage classification.
  storeAddress,
}

/// The classification of one persisted field.
@immutable
class DataClassification {
  const DataClassification({
    required this.term,
    required this.subject,
    required this.egress,
    this.note,
    this.isIdentity = false,
    this.notInShareFiles = false,
  }) : assert(
         !notInShareFiles || egress == EgressClass.shareable,
         'Only a shareable field can be left out of share files: every other '
         'class already keeps a field out of them.',
       );

  /// The data category.
  final DpvTerm term;

  /// Whose data this is.
  final DataSubject subject;

  /// Whether, and by what route, the field may leave the device.
  final EgressClass egress;

  /// Whether this field is a record or relational identity and must never be
  /// rewritten as content.
  final bool isIdentity;

  /// Whether a [EgressClass.shareable] field holding the caller's own data is
  /// deliberately withheld from the share files a caller sends to another
  /// caller (a dance or program share bundle), while Device Sync and the
  /// caller's own backups still carry it.
  ///
  /// Not set on structural fields the archive format never writes at all
  /// (such as `existence_at`, or a figure's `updated_at` in a share bundle's
  /// `userFigures`): those are left out of every archive, not withheld from
  /// share files.
  ///
  /// Egress class cannot say this: [EgressClass.deviceLocal] would stop sync,
  /// which these fields need. So the field stays shareable, this flag records
  /// the exception, and the share bundles leave it out: the share sanitizers
  /// (`app/lib/src/export/share_sanitization.dart`) strip the program and
  /// dance fields, and the archive's share-only `userFigures` writer
  /// (`archiveUserFigureToJson`) never writes a figure's notes. The app's
  /// share-file egress test (`app/test/privacy/share_bundle_egress_test.dart`)
  /// derives its checks from this flag: a flagged field without a probe, or
  /// one found in a share bundle that carries its record, fails it.
  ///
  /// A share import leaves the field out too, whatever the file holds (maintainer
  /// decision, 2026-12-23, #3231).
  /// `test/privacy/share_import_ingress_test.dart` derives that check from this
  /// flag as well.
  ///
  /// It says nothing about Device Sync, backups or the CSV exports: the
  /// dances CSV keeps the rating and the programs CSV keeps pay.
  ///
  /// Maintainer decision: the audit's decision sheet, question 70 (pre-release
  /// audit finding PRIV-06), 2026-11-29.
  final bool notInShareFiles;

  /// Why this classification. A reviewer should not have to guess why a
  /// personal-data field is [EgressClass.shareable].
  ///
  /// Required, as a non-empty trimmed string, in the three `compendium_core`
  /// registries (`fieldClassifications`, `settingsClassifications`,
  /// `settingsPrefixClassifications`), on every entry that is not
  /// [EgressClass.shareable], every entry whose [subject] is not
  /// [DataSubject.none], and every [DataSubject.thirdParty] entry with no
  /// exemption (`data_classification_note_test.dart` fails without it). Only a
  /// shareable entry about nobody may omit it, and the app-user preference
  /// settings that share one note-free classification (`preferenceSettingKeys`),
  /// which are exempt rather than noted. The server package's own registry is
  /// not checked.
  final String? note;

  @override
  bool operator ==(Object other) =>
      other is DataClassification &&
      other.term == term &&
      other.subject == subject &&
      other.egress == egress &&
      other.notInShareFiles == notInShareFiles &&
      other.note == note;

  @override
  int get hashCode => Object.hash(term, subject, egress, notInShareFiles, note);

  @override
  String toString() =>
      'DataClassification(${term.uri}, ${subject.name}, ${egress.name})';
}
