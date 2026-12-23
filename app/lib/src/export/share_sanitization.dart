import 'package:compendium_core/compendium_core.dart';

import '../data/venue_label.dart';

/// Redacts a [Choreographer]'s private personal data for inclusion in a
/// **shareable** export (any program/dance share path).
///
/// The authority for what may leave the device is the classification registry
/// (`packages/compendium_core/lib/src/privacy/field_registry.dart`), not a
/// prose rule on the model. Three choreographer columns are classified
/// [EgressClass.deviceLocal] there and are therefore cleared here:
///
/// * `email` and `location` — private contact data for someone who does not
///   use this app and cannot consent to a transfer (registry
///   `choreographers.email` / `choreographers.location`).
/// * `deceased` — "personal data about someone who cannot exercise any rights
///   over it" (registry `choreographers.deceased`). This flag used to be
///   preserved as public attribution; the registry says otherwise and the
///   registry wins (issue #853).
///
/// The public attribution fields (`name`, `website`, `notes`) and
/// identity/timestamps are preserved — all are classified `shareable`.
///
/// `deceased` is non-nullable and defaults to `false`, so redaction means
/// setting it `false` rather than clearing it. The archive codec emits the key
/// unconditionally, so a shared record always reads `"deceased": false` —
/// which carries no information about the real person.
///
/// These fields remain intact in the user's own full-DB snapshot/backup: that
/// path serializes the unsanitized records, and `deviceLocal` withholds a field
/// from a *shareable* export, not from the owner's own restorable copy.
///
/// It is intentionally a top-level, reusable function (not private to any one
/// builder): the program-share bundle uses it today, and the forthcoming
/// dance-share path (issue #298) must apply the identical redaction rather than
/// re-deriving an inline copyWith that could silently drift.
Choreographer sanitizeChoreographerForShare(Choreographer choreographer) =>
    choreographer.copyWith(
      clearEmail: true,
      clearLocation: true,
      deceased: false,
    );

/// Withholds the caller's private evaluation of a [Dance] from a **share
/// file**: the curatorial star rating (`dances.rating`).
///
/// The rating stays `shareable` in the registry because Device Sync and Backup
/// carry it, by the maintainer's decision (R2-out2-export, 2026-10-30): "sync
/// and Backup keep them; share files drop them". Egress class cannot express
/// that split, so the strip lives here, in the share bundles, rather than in
/// the archive codec's share mode, which the import-side re-encodes also use.
/// The registry records the split with `notInShareFiles` instead: on this
/// field, on every field [sanitizeProgramForShare] strips, and on a figure's
/// notes, which the archive's share-only figure writer leaves out.
/// `test/privacy/share_bundle_egress_test.dart` checks each flagged field is
/// absent from every share bundle that carries its record. An import drops the
/// same fields from a file that carries them anyway (#3231).
///
/// The dances CSV export (#2332) is the one output a user sends on that keeps
/// the rating, by the maintainer's decision; it reads the rating from the
/// unsanitised dance and does not call this, so this stays the strip for every
/// share file.
///
/// English formation fields left on a dance an older build moved to another
/// form (`Formation.fieldsJson`) go too: nothing shows them there, and they
/// would only make the recipient's older app warn of a newer file.
Dance sanitizeDanceForShare(Dance dance) {
  final inert =
      dance.form != DanceForm.ecd && dance.formation.fieldsJson != null;
  if (dance.rating == null && !inert) return dance;
  return dance.copyWith(
    clearRating: true,
    formation: inert ? dance.formation.withoutEcdFields() : null,
  );
}

/// Withholds the caller's private business details of a [Program] from a
/// **share file**: pay (amount and currency), the Perform dialect name, and
/// whether the caller archived it (the maintainer's decision when archiving
/// was added, 2026-11-18, recorded in #2218: sync and backups keep it, share
/// files drop it), so a
/// recipient always gets a program that shows in their list.
/// The calendar event key a calendar import stored (#2352) goes too: the
/// recipient has no such calendar, and the key is a digest of a third party's
/// event identifier (registry `programs.calendar_event_key`).
/// The event rules applied to it (#2340) go as well: they are the caller's own
/// planning aids and cite rules the recipient does not have (registry
/// `programs.event_rule_ids`).
/// See [sanitizeDanceForShare] for why this is not an egress class.
///
/// An unfilled placeholder's saved-search reference (#2338,
/// `program_slots.placeholder_search_id`) goes too, leaving its label as the
/// slot's text: the recipient cannot hold the caller's saved searches.
///
/// It is [sanitizeProgramForCsv] with pay removed as well, so the two cannot
/// drift apart: besides the owner's backup, the programs CSV is the one export
/// that keeps pay.
Program sanitizeProgramForShare(Program program) =>
    sanitizeProgramForCsv(program).copyWith(clearPay: true);

/// What the programs CSV export (#2333) withholds from a [Program]: the
/// Perform dialect name, the archived state, the calendar event identifier
/// the applied event rules (#2340) and every placeholder's saved-search
/// reference (#2338), as a share file does, but **not** pay. Ruling 2
/// (maintainer,
/// feature triage, 2026-11-22) keeps pay in the CSV, since it is the caller's
/// own record of their gigs.
Program sanitizeProgramForCsv(Program program) => program.copyWith(
  clearDialectName: true,
  clearArchivedAt: true,
  clearCalendarEventKey: true,
  eventRuleIds: const [],
  slots: program.slots.any((slot) => slot.isPlaceholder)
      ? [
          for (final slot in program.slots)
            slot.isPlaceholder
                ? slot.copyWith(clearPlaceholderSearchId: true)
                : slot,
        ]
      : null,
);

/// The six contact-person PII fields on a [Venue] (the two contacts' name,
/// phone, and email). These identify a specific person to reach about the
/// venue, so they are treated as private and are OMIT-BY-DEFAULT in any
/// shareable export, surviving only through an explicit opt-in. Used as the
/// allow-list keys for [sanitizeVenueForShare] and to drive the pre-share
/// consent dialog.
///
/// These are not the only venue fields withheld from a share — the postal
/// address block is withheld too — but they are the only ones the user can opt
/// back in. See [sanitizeVenueForShare] for the full boundary.
enum VenueContactField {
  contact1Name,
  contact1Phone,
  contact1Email,
  contact2Name,
  contact2Phone,
  contact2Email,
}

/// The subset of [VenueContactField]s that are actually populated (non-null) on
/// [venue]. The consent dialog uses this to decide whether to prompt at all and
/// which rows to offer — an empty result means there is no contact PII to leak,
/// so no dialog is shown.
Set<VenueContactField> populatedVenueContactFields(Venue venue) => {
  if (venue.contact1Name != null) VenueContactField.contact1Name,
  if (venue.contact1Phone != null) VenueContactField.contact1Phone,
  if (venue.contact1Email != null) VenueContactField.contact1Email,
  if (venue.contact2Name != null) VenueContactField.contact2Name,
  if (venue.contact2Phone != null) VenueContactField.contact2Phone,
  if (venue.contact2Email != null) VenueContactField.contact2Email,
};

/// Redacts a [Venue]'s private personal data for inclusion in a **shareable**
/// export (the program-share bundle and the program PDF today; the forthcoming
/// dance-share path must REUSE this helper rather than re-deriving the
/// redaction).
///
/// Share/export is a privacy boundary, and the authority for where it falls is
/// the classification registry
/// (`packages/compendium_core/lib/src/privacy/field_registry.dart`). Thirteen
/// venue columns are classified [EgressClass.deviceLocal] there, in two groups
/// that are redacted differently:
///
/// **Contact people — opt-in.** The six [VenueContactField]s
/// (`contact1Name/Phone/Email`, `contact2Name/Phone/Email`) are enforced via an
/// **allow-list**: every one *not* present in [include] is cleared. Because
/// [include] defaults to the empty set, a caller that forgets the argument
/// still gets full redaction — PII can only survive through an explicit,
/// positive [include] entry, populated only from the pre-share consent dialog.
///
/// **Postal address — cleared unless [includeAddress].** `address1`,
/// `address2`, `city`, `stateProv`, `country`, `postalCode` and `plus4` are
/// classified `deviceLocal` (registry `venues.address1` … `venues.plus4`, DPV
/// `street`/`city`/`region`/`country`/`postalCode`, subject `thirdParty`), and
/// the registry's own venues note puts it plainly: *"a hall's identity is
/// public, its address book is not."* Program share files, Export JSON and the
/// PDF never pass [includeAddress], so for them the address is always cleared
/// with no opt-in. The one exception is the calendar export (#2351): the
/// maintainer decided (issue draft review, 2026-11-22) that the user may tick
/// "Include the venue's address" for that one export, and only then does it
/// pass `includeAddress: true`. The flag defaults to `false`, so a caller that
/// forgets the argument still gets full redaction, as with [include].
///
/// This corrects a real leak (issue #853). This helper previously kept the
/// address block, reasoning that "a dance hall's address is effectively
/// public"; that prose contradicted the registry, and nothing enforced either
/// side, so every `.ccshare` bundle and every exported program PDF carried a
/// venue's full street address off the device. The registry is the boundary and
/// the prose was wrong.
///
/// The venue-*descriptive* fields (`name`, `website`, `sponsor`, `eventName`,
/// `time`, `genericSchedule`, `price`, `notes`) are kept — all classified
/// `shareable`, the same rationale by which a choreographer's public
/// name/website/notes are kept in [sanitizeChoreographerForShare].
///
/// As with the choreographer helper, this withholds fields from a *shareable*
/// export only; the user's own full-DB snapshot/backup still carries them.
Venue sanitizeVenueForShare(
  Venue venue, {
  Set<VenueContactField> include = const {},
  bool includeAddress = false,
}) => venue.copyWith(
  clearAddress1: !includeAddress,
  clearAddress2: !includeAddress,
  clearCity: !includeAddress,
  clearStateProv: !includeAddress,
  clearCountry: !includeAddress,
  clearPostalCode: !includeAddress,
  clearPlus4: !includeAddress,
  clearContact1Name: !include.contains(VenueContactField.contact1Name),
  clearContact1Phone: !include.contains(VenueContactField.contact1Phone),
  clearContact1Email: !include.contains(VenueContactField.contact1Email),
  clearContact2Name: !include.contains(VenueContactField.contact2Name),
  clearContact2Phone: !include.contains(VenueContactField.contact2Phone),
  clearContact2Email: !include.contains(VenueContactField.contact2Email),
);

/// Whether [venue] has any part of a postal address set — what decides
/// whether the calendar export asks about including it (#2351).
bool venueHasAddress(Venue venue) => [
  venue.address1,
  venue.address2,
  venue.city,
  venue.stateProv,
  venue.country,
  venue.postalCode,
  venue.plus4,
].any((part) => part != null && part.trim().isNotEmpty);

/// Returns a shallow copy of [venuesById] with the entry for [venueId] (when
/// present) replaced by its [sanitizeVenueForShare] form for the [include] set;
/// every other entry is preserved. A `null` [venueId], or one that is not in
/// the map, returns [venuesById] unchanged.
///
/// The rule is one primitive, [sanitizeVenueForShare], called by whoever
/// renders — never a second redaction implementation. The share bundle and
/// `buildProgramPdf` each call it themselves on the venue they draw, so a
/// caller passes the raw venue; this map-level wrapper exists for label
/// resolution ([resolveSanitizedVenueLabelParts]).
Map<String, Venue> venuesWithSanitizedContact(
  Map<String, Venue> venuesById,
  String? venueId, {
  Set<VenueContactField> include = const {},
}) {
  if (venueId == null) return venuesById;
  final venue = venuesById[venueId];
  if (venue == null) return venuesById;
  return {
    ...venuesById,
    venueId: sanitizeVenueForShare(venue, include: include),
  };
}

/// Resolves a venue label after applying the share/export privacy boundary.
///
/// Unlike [resolveVenueLabelParts], this is safe for printed or shareable
/// output: a linked venue's postal address is removed before its display label
/// is computed, while an unlinked free-text venue remains unchanged.
String? resolveSanitizedVenueLabelParts(
  String? venueId,
  String? venue,
  Map<String, Venue> venuesById,
) => resolveVenueLabelParts(
  venueId,
  venue,
  venuesWithSanitizedContact(venuesById, venueId),
);

/// The user's own new figures (#1023) that [dances] use, attached, each found
/// through [userFigureFor]: what a share bundle carries so the receiver can
/// add them (plan C12). A figure [userFigureFor] can't find (gone, or not on
/// this device) is left out; its uses still carry their lines. None without
/// [userFigureFor].
///
/// The archive writes each one without its notes ([archiveUserFigureToJson]):
/// they are shareable, but a share bundle leaves them out by design (plan C12;
/// the registry's note on `user_glossary_entries.notes` says why).
List<UserGlossaryEntry> userFiguresForShare(
  Iterable<Dance> dances,
  UserGlossaryEntry? Function(String id)? userFigureFor,
) {
  if (userFigureFor == null) return const [];
  return [
    for (final id in userFigureIdsUsedBy([
      for (final dance in dances)
        if (dance.figuresSource case DecodedFigures(:final figures)) ...figures,
    ]))
      if (userFigureFor(id) case final entry?
          when entry.kind == UserGlossaryEntryKind.customFigure)
        entry,
  ];
}
