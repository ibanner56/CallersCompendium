import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../validation/validation.dart';
import 'enums.dart';
import 'event_rule.dart' show normalizeEventRuleIds;
import 'provenance.dart';
import 'stored_timestamp.dart';

const ListEquality<Object?> _listEq = ListEquality<Object?>();

/// One slot in a program.
///
/// Invariant: at least one of [danceId] or [text] is non-null. Both may be
/// set simultaneously — [text] is then a per-slot caller note on a dance
/// slot; alone it is the full slot content (break, waltz, announcement).
@immutable
class ProgramSlot {
  ProgramSlot({
    required this.id,
    required this.position,
    this.danceId,
    this.text,
    this.isPurgedDance = false,
    this.isAlt = false,
    this.guestCaller,
    this.walkthroughMinutes,
    this.danceMinutes,
    this.performedAt,
    String? placeholderSearchId,
  }) : placeholderSearchId =
           danceId == null &&
               (placeholderSearchId?.trim().isNotEmpty ?? false) &&
               !_isBreakToken(text)
           ? placeholderSearchId
           : null {
    if (danceId == null && text == null) {
      throw ArgumentError(
        'a slot requires a danceId, text, or both',
        'danceId/text',
      );
    }
    if (isPurgedDance == true && (danceId != null || text == null)) {
      throw ArgumentError(
        'a purged dance tombstone requires text without a danceId',
        'isPurgedDance',
      );
    }
    if (position < 0) {
      throw ArgumentError.value(position, 'position', 'must be >= 0');
    }
    if (walkthroughMinutes != null && walkthroughMinutes! < 0) {
      throw ArgumentError.value(
        walkthroughMinutes,
        'walkthroughMinutes',
        'must be >= 0',
      );
    }
    if (danceMinutes != null && danceMinutes! < 0) {
      throw ArgumentError.value(danceMinutes, 'danceMinutes', 'must be >= 0');
    }
  }

  final String id;
  final int position;
  final String? danceId;
  final String? text;

  /// Whether this text-only slot preserves the title of a purged dance.
  ///
  /// This marker distinguishes a lossless purge caption from an ordinary
  /// free-text slot such as a break, waltz, or announcement.
  /// `null` preserves the ambiguous text-only shape from pre-v33 storage and
  /// older archives; those values remain literal until explicitly edited.
  final bool? isPurgedDance;

  /// Alternate dance, decided at event time.
  final bool isAlt;

  /// Guest caller for this slot, when someone other than the program's host
  /// caller leads it. Structured (not folded into [text]).
  final String? guestCaller;

  /// Planned walkthrough length in minutes; `>= 0` when present.
  final int? walkthroughMinutes;

  /// Planned dance length in minutes (CC `SetItem.Time`). Structured, distinct
  /// from any free-text timing note in [text]; `>= 0` when present.
  final int? danceMinutes;

  /// Combined planned slot length, when either split duration is present.
  int? get plannedTotalMinutes {
    if (walkthroughMinutes == null && danceMinutes == null) return null;
    return (walkthroughMinutes ?? 0) + (danceMinutes ?? 0);
  }

  /// Set when the slot was actually called; feeds dance calling history
  /// (which is derived by query, never stored on the dance).
  final DateTime? performedAt;

  /// The id of the saved search (#2325) an unfilled placeholder slot is to be
  /// filled from (#2338): a template's slot rule became this slot, and its
  /// label is the slot's [text]. **Fill** opens the picker with that search
  /// loaded, and choosing a dance clears it.
  ///
  /// Only a slot without a dance holds one: the constructor drops it (and a
  /// blank one) when [danceId] is set, so a slot that becomes a dance slot by
  /// any route never keeps a stale reference. Syncs and is kept in backups,
  /// but a shared program file and the PDF carry only the label, because the
  /// recipient cannot hold the caller's saved searches.
  final String? placeholderSearchId;

  /// Whether this slot is an unfilled placeholder: a text slot that remembers
  /// the saved search it is to be filled from ([placeholderSearchId]).
  bool get isPlaceholder => placeholderSearchId != null;

  /// Whether this slot counts toward its dance's calling history ("called
  /// ×N", the Called filter, history rows, last-called, venue repeats and half
  /// stats), before the "Require mark performed" setting is applied.
  ///
  /// A primary dance slot counts as soon as its program contains it (#583's
  /// documented default). An alternate counts only once that slot is marked
  /// performed: listing a dance as a fallback is not calling it (maintainer
  /// ruling, 2026-10-28). The SQL side of the same rule is
  /// `callingHistoryAlternateClause`; the two must agree.
  bool get countsTowardCallingHistory =>
      danceId != null && (!isAlt || performedAt != null);

  /// Whether a bulk mark — **Mark all performed**, or the stamp when a program's
  /// status becomes performed ([Program.stampDanceSlotsPerformed]) — stamps
  /// this slot: an unperformed primary dance slot.
  ///
  /// Alternates are skipped because a bulk stamp would make every unused
  /// alternate count as called (see [countsTowardCallingHistory]); a caller
  /// marks the alternate they actually used by hand.
  bool get isBulkMarkPerformedTarget =>
      danceId != null && !isAlt && performedAt == null;

  /// Whether this slot is one of the dances a program is planned for: every
  /// slot except an alternate and the break. The one definition behind
  /// [Program.plannedDanceCount] and the set-list numbering
  /// ([Program.danceNumbersForSlots]), so a count and the highest number never
  /// disagree (GIG-10).
  bool get isPlannedDance => !isAlt && !isBreak;

  /// Whether this slot is a **break** — the divider the program's first/second
  /// section is derived from ([Program.sectionAtIndex]).
  ///
  /// A break is modelled as a free-text slot (no [danceId]) whose [text],
  /// trimmed and lowercased, equals the canonical [Program.breakSlotText]
  /// token. This is deliberately an exact match on the token so a note like
  /// "breakdown" or "take a break at the pub after" is *not* treated as the
  /// structural break; the one-tap "insert break" affordance writes exactly
  /// this token so callers never have to hand-type it (a hand-typed "Break"
  /// still matches). There is no persisted break slot-kind — recognition is
  /// derived, so introducing it needs no schema migration.
  bool get isBreak {
    final t = text;
    if (danceId != null || isPurgedDance == true || t == null) return false;
    return _isBreakToken(t);
  }

  /// Whether [text] is the break token ([isBreak]'s text test). A break is
  /// never a placeholder (#2338): the constructor drops [placeholderSearchId]
  /// from one, however it arrives (an edit, sync, a backup).
  static bool _isBreakToken(String? text) =>
      text != null &&
      text.trim().toLowerCase() == Program.breakSlotText.toLowerCase();

  /// See [Program.copyWith] for the `clear*`-flag precedent used for the
  /// nullable fields (a set clear flag wins over any value passed for the
  /// same field).
  ProgramSlot copyWith({
    int? position,
    String? danceId,
    String? text,
    bool? isPurgedDance,
    bool? isAlt,
    String? guestCaller,
    int? walkthroughMinutes,
    int? danceMinutes,
    DateTime? performedAt,
    String? placeholderSearchId,
    bool clearGuestCaller = false,
    bool clearWalkthroughMinutes = false,
    bool clearDanceMinutes = false,
    bool clearPerformedAt = false,
    bool clearPlaceholderSearchId = false,
  }) => ProgramSlot(
    id: id,
    position: position ?? this.position,
    danceId: danceId ?? this.danceId,
    text: text ?? this.text,
    isPurgedDance:
        isPurgedDance ??
        (text != null && text != this.text ? false : this.isPurgedDance),
    isAlt: isAlt ?? this.isAlt,
    guestCaller: clearGuestCaller ? null : (guestCaller ?? this.guestCaller),
    walkthroughMinutes: clearWalkthroughMinutes
        ? null
        : (walkthroughMinutes ?? this.walkthroughMinutes),
    danceMinutes: clearDanceMinutes
        ? null
        : (danceMinutes ?? this.danceMinutes),
    performedAt: clearPerformedAt ? null : (performedAt ?? this.performedAt),
    placeholderSearchId: clearPlaceholderSearchId
        ? null
        : (placeholderSearchId ?? this.placeholderSearchId),
  );

  @override
  bool operator ==(Object other) =>
      other is ProgramSlot &&
      other.id == id &&
      other.position == position &&
      other.danceId == danceId &&
      other.text == text &&
      other.isPurgedDance == isPurgedDance &&
      other.isAlt == isAlt &&
      other.guestCaller == guestCaller &&
      other.walkthroughMinutes == walkthroughMinutes &&
      other.danceMinutes == danceMinutes &&
      other.performedAt == performedAt &&
      other.placeholderSearchId == placeholderSearchId;

  @override
  int get hashCode => Object.hash(
    id,
    position,
    danceId,
    text,
    isPurgedDance,
    isAlt,
    guestCaller,
    walkthroughMinutes,
    danceMinutes,
    performedAt,
    placeholderSearchId,
  );
}

/// A primary [ProgramSlot] together with its trailing alternates, produced by
/// [Program.grouped] so builder/perform UIs render alts indented under their
/// primary consistently (`docs/design/ux.md` §4).
@immutable
class ProgramSlotGroup {
  const ProgramSlotGroup({required this.primary, this.alternates = const []});

  /// The primary (non-alt) slot, or — for a leading/orphaned alt with no
  /// preceding primary — that alt itself, kept as a degenerate primary so the
  /// grouping stays total and every slot renders.
  final ProgramSlot primary;

  /// Alternates that follow [primary] in position order.
  final List<ProgramSlot> alternates;

  @override
  bool operator ==(Object other) =>
      other is ProgramSlotGroup &&
      other.primary == primary &&
      _listEq.equals(other.alternates, alternates);

  @override
  int get hashCode => Object.hash(primary, _listEq.hash(alternates));
}

/// [Program.calendarFlag]: the event was cancelled in the calendar (#2354).
const String calendarFlagCancelled = 'cancelled';

/// [Program.calendarFlag]: the event is no longer in the calendar (#2354).
const String calendarFlagMissing = 'missing';

/// A program (set list) for an event.
@immutable
class Program {
  Program({
    required this.id,
    required this.title,
    this.eventDate,
    this.venue,
    this.venueId,
    this.band,
    this.caller,
    this.dancerLevel,
    this.notes = '',
    this.status = ProgramStatus.draft,
    this.hideAlternates = false,
    this.dialectName,
    this.payMinorUnits,
    this.payCurrency,
    this.startMinute,
    this.endMinute,
    this.lessonMinute,
    this.arrivalMinute,
    List<ProgramSlot> slots = const [],
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.archivedAt,
    this.calendarEventKey,
    this.calendarEventFingerprint,
    this.calendarWrittenAt,
    this.calendarFlag,
    this.calendarFeedDigest,
    List<String> eventRuleIds = const [],
    this.provenance,
  }) : eventRuleIds = normalizeEventRuleIds(eventRuleIds),
       slots = List.unmodifiable(
         <ProgramSlot>[...slots]
           ..sort((a, b) => a.position.compareTo(b.position)),
       ) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(title, 'title', 'must be non-empty');
    }
    final pay = payMinorUnits;
    final currency = payCurrency;
    if ((pay == null) != (currency == null)) {
      throw ArgumentError(
        'payMinorUnits and payCurrency must be set together or not at all',
      );
    }
    if (pay != null && pay < 0) {
      throw ArgumentError.value(pay, 'payMinorUnits', 'must be >= 0');
    }
    if (currency != null && !isValidPayCurrency(currency)) {
      throw ArgumentError.value(
        currency,
        'payCurrency',
        'must be three uppercase ASCII letters (ISO 4217)',
      );
    }
    _checkMinuteOfDay(startMinute, 'startMinute');
    _checkMinuteOfDay(endMinute, 'endMinute');
    _checkMinuteOfDay(lessonMinute, 'lessonMinute');
    _checkMinuteOfDay(arrivalMinute, 'arrivalMinute');
  }

  /// The number of minutes in a day: a time of day is `0` (midnight) to
  /// `minutesPerDay - 1` (11:59 pm).
  static const int minutesPerDay = 24 * 60;

  /// Whether [minute] is a time of day this model accepts: a whole number of
  /// minutes after midnight, `0`–`1439`.
  static bool isValidMinuteOfDay(int minute) =>
      minute >= 0 && minute < minutesPerDay;

  static void _checkMinuteOfDay(int? minute, String name) {
    if (minute != null && !isValidMinuteOfDay(minute)) {
      throw ArgumentError.value(minute, name, 'must be 0-1439');
    }
  }

  /// Whether [code] has the shape of an ISO 4217 currency code: exactly three
  /// uppercase ASCII letters. Shape only — the list of assigned codes changes
  /// and is not consulted, so a code this build has never heard of is kept.
  static bool isValidPayCurrency(String code) =>
      RegExp(r'^[A-Z]{3}$').hasMatch(code);

  final String id;
  final String title;
  final DateTime? eventDate;
  final String? venue;

  /// Optional reference to a first-class venue entity (`venues.id`; see
  /// `Venue`). A soft reference — not a DB foreign key — kept independently of
  /// the free-text [venue] label so the two coexist non-destructively: the
  /// display layer prefers a resolvable [venueId], falling back to [venue]
  /// (`docs/design/domain-model.md`). `null` when the program has no linked
  /// venue entity (the default, and every program before schema v14).
  final String? venueId;

  /// The band playing the event.
  final String? band;

  /// The primary/host caller for the event.
  final String? caller;

  /// The event's overall dancer level, kept as nullable free-text for now.
  /// A first-class dance-level enum is a separate concern (ROADMAP 4b.1).
  final String? dancerLevel;

  final String notes;
  final ProgramStatus status;

  /// When true, alternate (`isAlt`) slots are omitted from the program's
  /// **output** — the plain-text set list, PDF and exports (see
  /// [outputGrouped]); the on-screen summary also omits them, except any marked
  /// performed. Per-program and persisted (CC parity:
  /// `SetList_HideALT`). The builder editor and Perform mode ignore this flag
  /// and always show every slot; the stored slots are never mutated.
  final bool hideAlternates;

  /// Name of the dialect Perform uses for this program, or `null` to follow the
  /// application dialect (the default, and every program before schema v37).
  /// Applies to that program's Perform view only — the editor preview, summary
  /// and exports keep the application dialect. A soft reference by name,
  /// resolved with `Dialect.resolveByName` when Perform opens: a name that no
  /// longer resolves silently falls back to the application dialect, so it is
  /// never validated, and not cleared when a dialect is deleted; a rename is
  /// carried to the program by `ProgramRepository.renameDialect`.
  final String? dialectName;

  /// What the caller is paid for this program, in the currency's minor units
  /// (cents for USD, whole yen for JPY), or `null` when no pay is recorded
  /// (the default, and every program before schema v38). Never negative; set
  /// together with [payCurrency] or not at all. Private to the caller's own
  /// bookkeeping but shareable across their devices and in archives; it is not
  /// part of the shared program text, PDF or share files. Besides the caller's
  /// own backup, the programs CSV export (#2333) is the one export that
  /// carries it.
  final int? payMinorUnits;

  /// ISO 4217 code (three uppercase letters) that [payMinorUnits] is
  /// denominated in; `null` exactly when [payMinorUnits] is.
  final String? payCurrency;

  /// When the dance starts, as minutes after midnight (`0`–`1439`), or `null`
  /// when not recorded (the default, and every program before schema v42).
  ///
  /// [startMinute], [endMinute], [lessonMinute] and [arrivalMinute] are
  /// wall-clock times at the hall on [eventDate], with **no time zone**: a
  /// 7:30 pm start stays 7:30 pm wherever the device is. Each is optional on
  /// its own, and each can be set without an [eventDate]. An [endMinute]
  /// earlier than [startMinute] means the next day ([endsNextDay]).
  final int? startMinute;

  /// When the dance ends, as minutes after midnight; see [startMinute].
  final int? endMinute;

  /// When the beginner lesson before the dance starts, as minutes after
  /// midnight; see [startMinute].
  final int? lessonMinute;

  /// When the caller needs to be at the hall, as minutes after midnight; see
  /// [startMinute]. The caller's own logistics: it travels in Device Sync,
  /// backups and program share files, but the set-list text and PDF leave it
  /// out.
  final int? arrivalMinute;

  /// Whether the dance ends on the day after it starts: both [startMinute]
  /// and [endMinute] are set and the end is earlier than the start. An end
  /// equal to the start is the same day.
  bool get endsNextDay {
    final start = startMinute;
    final end = endMinute;
    return start != null && end != null && end < start;
  }

  /// Whether any of the four times is set.
  bool get hasTimes =>
      startMinute != null ||
      endMinute != null ||
      lessonMinute != null ||
      arrivalMinute != null;

  /// Slots, always ordered by position.
  final List<ProgramSlot> slots;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// When the caller archived this program, or `null` when it is not archived
  /// (the default, and every program before schema v42).
  ///
  /// Archiving only hides the program: the Programs list leaves it out unless
  /// "Show archived" is on, and the Add to program sheet never offers it. It
  /// still counts toward every dance's calling history, Last called and the
  /// venue counts, and search still finds it. Unlike [deletedAt] it never
  /// expires. It travels in Device Sync and the caller's own backups, but not in
  /// program share files (`sanitizeProgramForShare`), so a recipient always
  /// gets an unarchived program.
  final DateTime? archivedAt;

  /// The calendar event this program was imported from (#2352): a SHA-256
  /// digest of the event's `UID` and recurrence id (`calendarEventKey` in
  /// `ical_feed.dart`), never the `UID` itself. A later calendar import
  /// matches on it and does not offer the event again. It travels in Device
  /// Sync, so another device recognises the import too, and in the caller's
  /// own backups, but not in share files (`sanitizeProgramForShare`). Null
  /// for a program not imported from a calendar.
  final String? calendarEventKey;

  /// What the calendar import last wrote from the event (#2354): a
  /// per-field hash of its title, date, venue label (the stored venue), and
  /// start and end times (`calendarEventFingerprint`). A later import compares the event's
  /// current fingerprint with it to see what changed upstream. Null for a
  /// program not imported from a calendar, or imported before #2354.
  final String? calendarEventFingerprint;

  /// The [updatedAt] the calendar import last wrote (#2354). While the
  /// program is still a Draft and [updatedAt] still equals it, the caller has
  /// not touched it ([isUntouchedCalendarDraft]), so an upstream change is
  /// offered ticked. Any edit, here or synced from another device, moves
  /// [updatedAt] on.
  final DateTime? calendarWrittenAt;

  /// Why the calendar flags this program (#2354): [calendarFlagCancelled],
  /// [calendarFlagMissing], or null. Stored as a string and read leniently,
  /// so a value a later build adds reads as a generic flag rather than
  /// refusing the program. Never deletes or edits anything: it is a label.
  final String? calendarFlag;

  /// Which calendar this program was imported from (pre-release audit
  /// finding E1-01): a salted digest of the calendar's address
  /// (`CalendarFeedSource` in the app's `calendar_import.dart`), never the
  /// address, which holds a private calendar's secret. A calendar import
  /// compares the program with the calendar only when the digest matches the
  /// address it fetched, so a program from another calendar, or one with no
  /// digest, is never labelled cancelled or "No longer in your calendar" by
  /// it. Travels with [calendarEventKey]: Device Sync and the caller's own
  /// backups, not share files (`sanitizeProgramForShare`). Null for a
  /// program not imported from a calendar, or imported before the digest
  /// was recorded.
  final String? calendarFeedDigest;

  /// The event rules applied to this program (#2340), by id, in the order the
  /// caller added them. Only the caller adds one: duplicating a program, or
  /// importing one from an archive or a share file, applies none, and
  /// [duplicate] does not copy them. A program made from a program template
  /// (New program, or a calendar import's draft from the Default template)
  /// starts with that template's live rules while Event rules is on (#2342):
  /// choosing the template is the caller adding them, and they are copied, so
  /// a later edit to the template changes no program. Creating a program any
  /// other way applies none. An
  /// id whose rule is gone is kept and ignored. It travels in Device Sync and
  /// the caller's own backups, but not in a shared program file or the PDF
  /// (`sanitizeProgramForShare`).
  final List<String> eventRuleIds;

  /// Whether a calendar import created this program and the caller has not
  /// touched it since: still a Draft, and [updatedAt] is the stamp the import
  /// wrote. Conservative on purpose: linking a venue or adding a slot counts.
  bool get isUntouchedCalendarDraft =>
      status == ProgramStatus.draft &&
      calendarWrittenAt != null &&
      calendarWrittenAt == updatedAt;

  /// Import provenance: where this program came from, keyed on
  /// `(source, externalId)`. For a CC `.USR` import the key makes a re-import
  /// dedupe onto the same program rather than create a duplicate. A program
  /// received in a shared file (`json`) records its origin only: re-receiving
  /// it adds a new program (F6). `null` for user-created programs, which never
  /// dedupe. Mirrors [Dance.provenance]; like Dance, it is metadata *about the
  /// import* and is deliberately excluded from value equality (`==`/[hashCode]).
  final Provenance? provenance;

  bool get isDeleted => deletedAt != null;

  /// Whether the program is archived ([archivedAt] is set).
  bool get isArchived => archivedAt != null;

  /// Canonical text of a **break** slot. The one-tap "insert break" affordance
  /// writes exactly this so section derivation ([sectionAtIndex]) keys off it without
  /// the caller hand-typing "break"; [ProgramSlot.isBreak] recognises it
  /// case-insensitively (so a hand-typed "break" still counts).
  static const String breakSlotText = 'Break';

  /// Index into [slots] of the first [ProgramSlot.isBreak] slot, or `null` when
  /// the program has no break. Because [slots] is always position-ordered, this
  /// is the first divider from which numbered sections are derived.
  int? get firstBreakSlotIndex {
    final index = slots.indexWhere((s) => s.isBreak);
    return index < 0 ? null : index;
  }

  /// How many dances the program is planned for: every slot except alternates
  /// ([ProgramSlot.isAlt]) and the break ([ProgramSlot.isBreak]).
  ///
  /// Text-only slots that stand in for a dance ("bouncy", "set ender") and
  /// purged-dance captions are counted; an orphaned leading alternate is not,
  /// because it is still an alternate. [slots]`.length` is the row count, which
  /// this deliberately is not.
  int get plannedDanceCount => plannedDanceCountOf(slots);

  /// [plannedDanceCount] for a working slot list, such as the builder's
  /// unsaved edits, without constructing a [Program].
  static int plannedDanceCountOf(Iterable<ProgramSlot> slots) =>
      slots.where((s) => s.isPlannedDance).length;

  /// How many slots hold [danceId], **alternates included** (N3-6): the
  /// "will I add this twice?" count behind the add-to-program sheet's
  /// "In this program" marker and the builder picker's "in program ×N".
  ///
  /// Deliberately not the calling-history rule, under which an alternate counts
  /// only once performed. Break and free-text slots carry no dance id and never
  /// match, so a text slot that names the dance is not detected.
  int danceSlotCount(String danceId) => danceSlotCountsOf(slots)[danceId] ?? 0;

  /// [danceSlotCount] for every dance in a working slot list, such as the
  /// builder's unsaved edits, without constructing a [Program]. Dances absent
  /// from [slots] are absent from the map.
  static Map<String, int> danceSlotCountsOf(Iterable<ProgramSlot> slots) {
    final counts = <String, int>{};
    for (final slot in slots) {
      final danceId = slot.danceId;
      if (danceId == null) continue;
      counts[danceId] = (counts[danceId] ?? 0) + 1;
    }
    return counts;
  }

  /// The set-list number of each slot in a **position-ordered** [slots] list,
  /// as a parallel list (same length/order): planned dances
  /// ([ProgramSlot.isPlannedDance]) are numbered `1..n`, and alternates and
  /// the break are `null`. The highest number is therefore always
  /// [plannedDanceCountOf] the same slots (GIG-10).
  static List<int?> danceNumbersForSlots(List<ProgramSlot> slots) {
    var number = 0;
    return List<int?>.generate(
      slots.length,
      (i) => slots[i].isPlannedDance ? ++number : null,
      growable: false,
    );
  }

  /// [slots] without the slot at [index]. When that slot is the primary of an
  /// alternate group, its first alternate takes its place as the primary and
  /// any further alternates stay with it (LIFE-10); without this the group's
  /// alternates would silently join the slot above (see
  /// [alternateGroupsForSlots]). Positions are left for the caller to
  /// renumber. Used by cutting a slot; moving a primary takes its alternates
  /// with it instead ([moveAlternateGroup]).
  static List<ProgramSlot> removeSlotPromotingAlternate(
    List<ProgramSlot> slots,
    int index,
  ) {
    final promoted = alternatePromotedByRemoving(slots, index);
    final next = [...slots];
    if (promoted != null) {
      next[promoted] = next[promoted].copyWith(isAlt: false);
    }
    next.removeAt(index);
    return next;
  }

  /// [slots] with the dance of the slot at [index] swapped for [danceId], the
  /// dance it held kept as an alternate in the same group (Perform's **Swap**,
  /// #2346). Positions are left for the caller to renumber.
  ///
  /// The slot keeps its id, note, guest caller, lengths and performed mark,
  /// as the builder's **Replace…** does, so Perform stays on it. Unlike
  /// Replace, the old dance is not dropped. When another member of the
  /// slot's alternate group ([alternateGroupRange]) already holds [danceId]
  /// and is not marked performed, the two members trade dances (the caller
  /// chose one of their alternates); otherwise a new unmarked alternate with
  /// id [alternateId] holding the old dance is inserted just after the slot.
  ///
  /// The dance swapped in is the one being called, so it lands on the
  /// group's primary, which counts toward calling history
  /// ([ProgramSlot.countsTowardCallingHistory]): when the slot is an
  /// alternate (Perform's **Show alternate**), it becomes the group's primary,
  /// moved to the front of the group, and the old primary becomes an
  /// alternate. A group led by a note or a break is the exception: the slot
  /// is swapped in place and stays an alternate, so the note or break never
  /// becomes one. The swapped-out dance always ends on an unmarked
  /// alternate, which does not count.
  ///
  /// Returns [slots] unchanged (as a copy) when the slot holds no dance or
  /// already holds [danceId].
  static List<ProgramSlot> swapSlotDanceKeepingAlternate(
    List<ProgramSlot> slots,
    int index, {
    required String danceId,
    required String alternateId,
  }) {
    RangeError.checkValidIndex(index, slots, 'index');
    final next = [...slots];
    final slot = next[index];
    final old = slot.danceId;
    if (old == null || old == danceId) return next;
    final range = alternateGroupRange(slots, index);
    var traded = false;
    for (var i = range.start; i < range.end; i++) {
      if (i == index) continue;
      final member = next[i];
      if (member.danceId == danceId && member.performedAt == null) {
        next[i] = member.copyWith(danceId: old);
        traded = true;
        break;
      }
    }
    // An alternate is promoted to lead its group, unless the group is led by
    // a note or a break: that is not a dance to demote, and a break must not
    // become an alternate. The slot is then swapped in place, as an
    // alternate.
    final ledByDance = slots[range.start].danceId != null;
    final promote = slot.isAlt && (index == range.start || ledByDance);
    final swapped = slot.copyWith(
      danceId: danceId,
      isAlt: promote ? false : slot.isAlt,
    );
    // The slot leads its group already (a primary, or a leading orphaned
    // alternate, which now plans its run), or stays an alternate: it stays
    // where it is.
    final front = promote && index != range.start ? range.start : index;
    next.removeAt(index);
    if (front != index) {
      // The old primary, now an alternate of the dance being called.
      next[front] = next[front].copyWith(isAlt: true);
    }
    next.insert(front, swapped);
    if (!traded) {
      next.insert(
        front + 1,
        ProgramSlot(
          id: alternateId,
          position: slot.position,
          danceId: old,
          isAlt: true,
        ),
      );
    }
    return next;
  }

  /// The alternate group holding the slot at [index] in a **position-ordered**
  /// [slots] list, as the half-open range `[start, end)`: the group's primary
  /// and every alternate after it, by the rule [grouped] and
  /// [alternateGroupsForSlots] use. An alternate's group is its primary's; a
  /// break, a note, or a leading/orphaned alternate with no primary above it
  /// starts its own group.
  static ({int start, int end}) alternateGroupRange(
    List<ProgramSlot> slots,
    int index,
  ) {
    RangeError.checkValidIndex(index, slots, 'index');
    var start = index;
    while (start > 0 && slots[start].isAlt) {
      start--;
    }
    var end = start + 1;
    while (end < slots.length && slots[end].isAlt) {
      end++;
    }
    return (start: start, end: end);
  }

  /// [slots] with [slot] inserted as a **primary** just before ([after]
  /// false) or just after ([after] true) the alternate group holding the slot
  /// at [index] ([alternateGroupRange]): before the group's primary, or after
  /// its last alternate. Inserting at the raw index instead could land the new
  /// dance among a group's alternates, splitting the group or making its
  /// alternates belong to the new dance (#2339). [slot] is inserted with
  /// `isAlt` cleared. Positions are left for the caller to renumber.
  ///
  /// The one group with no primary is a leading run of orphaned alternates
  /// (`orphaned_alt`, left by marking the first slot as an alternate, or by an
  /// import). Inserting
  /// before it would make the run the new dance's alternates, so the run's
  /// first slot is promoted to a planned primary instead: it loses its ALT
  /// badge, gains a dance number, and is no longer hidden by
  /// `hideAlternates`. The rest of the run stays its alternates.
  static List<ProgramSlot> insertSlotAtGroupBoundary(
    List<ProgramSlot> slots,
    int index,
    ProgramSlot slot, {
    required bool after,
  }) {
    final range = alternateGroupRange(slots, index);
    final next = [...slots];
    if (!after && next[range.start].isAlt) {
      next[range.start] = next[range.start].copyWith(isAlt: false);
    }
    return next
      ..insert(after ? range.end : range.start, slot.copyWith(isAlt: false));
  }

  /// Every alternate group in a **position-ordered** [slots] list, in order,
  /// as the half-open ranges [alternateGroupRange] gives: each primary with
  /// its alternates, and a leading run of orphaned alternates as one group.
  static List<({int start, int end})> alternateGroupRanges(
    List<ProgramSlot> slots,
  ) {
    final ranges = <({int start, int end})>[];
    var i = 0;
    while (i < slots.length) {
      final range = alternateGroupRange(slots, i);
      ranges.add(range);
      i = range.end;
    }
    return ranges;
  }

  /// [slots] with alternate group number [oldGroup] ([alternateGroupRanges])
  /// moved, whole, to group number [newGroup], where [newGroup] is the
  /// insertion index after the removal (Flutter's `onReorderItem`
  /// convention, counted in groups). A primary takes its alternates with it,
  /// and the move cannot land between another group's primary and its
  /// alternates, so no group is split or gains alternates.
  ///
  /// The one group with no primary, a leading run of orphaned alternates,
  /// would join the group above it if it moved down, or gain the moved group
  /// as its primary if one moved above it; its first slot is promoted to a
  /// primary instead, as [insertSlotAtGroupBoundary] does. Positions are left
  /// for the caller to renumber.
  static List<ProgramSlot> moveAlternateGroup(
    List<ProgramSlot> slots,
    int oldGroup,
    int newGroup,
  ) {
    final groups = _groupLists(slots);
    final moved = groups.removeAt(oldGroup);
    groups.insert(newGroup.clamp(0, groups.length), moved);
    return _joinGroups(groups);
  }

  /// [slots] with the alternate at [index] moved to [newIndex] (the
  /// insertion index after the removal) **within its own alternate group**:
  /// both are slot indices among that group's alternates, after its primary.
  /// Positions are left for the caller to renumber.
  static List<ProgramSlot> moveAlternateWithinGroup(
    List<ProgramSlot> slots,
    int index,
    int newIndex,
  ) {
    final range = alternateGroupRange(slots, index);
    if (index <= range.start ||
        newIndex <= range.start ||
        newIndex >= range.end) {
      throw RangeError(
        'moveAlternateWithinGroup: $index -> $newIndex is not within the '
        'alternates of the group [${range.start}, ${range.end})',
      );
    }
    final next = [...slots];
    final item = next.removeAt(index);
    next.insert(newIndex, item);
    return next;
  }

  /// [slots] with the alternate at [index] taken out of its alternate group
  /// and placed at group boundary [gap]: the boundary before group number
  /// [gap] of [alternateGroupRanges] (as [slots] stands, before the move;
  /// taking an alternate out leaves its group in place). With [asAlternate]
  /// it becomes the last alternate of the group just above that boundary
  /// (group `gap - 1`, which must exist); otherwise it becomes a primary of
  /// its own at the boundary. A leading run of orphaned alternates that a new
  /// primary lands above has its first slot promoted, as
  /// [moveAlternateGroup] does. Positions are left for the caller to
  /// renumber.
  static List<ProgramSlot> moveAlternateOutOfGroup(
    List<ProgramSlot> slots,
    int index, {
    required int gap,
    required bool asAlternate,
  }) {
    final ranges = alternateGroupRanges(slots);
    final from = ranges.indexWhere((r) => r.start <= index && index < r.end);
    if (from < 0 || index == ranges[from].start) {
      throw ArgumentError.value(index, 'index', 'is not an alternate');
    }
    RangeError.checkValueInInterval(
      gap,
      asAlternate ? 1 : 0,
      ranges.length,
      'gap',
    );
    final groups = _groupLists(slots);
    final slot = groups[from].removeAt(index - ranges[from].start);
    if (asAlternate) {
      groups[gap - 1].add(slot.copyWith(isAlt: true));
    } else {
      groups.insert(gap, [slot.copyWith(isAlt: false)]);
    }
    return _joinGroups(groups);
  }

  /// [slots] split into its alternate groups, each a growable list.
  static List<List<ProgramSlot>> _groupLists(List<ProgramSlot> slots) => [
    for (final range in alternateGroupRanges(slots))
      slots.sublist(range.start, range.end),
  ];

  /// [groups] joined back into one list, each group kept whole: a group led
  /// by an alternate anywhere but first would join the group above it, so its
  /// first slot is promoted to a primary.
  static List<ProgramSlot> _joinGroups(List<List<ProgramSlot>> groups) => [
    for (var g = 0; g < groups.length; g++)
      for (var i = 0; i < groups[g].length; i++)
        g > 0 && i == 0 && groups[g][i].isAlt
            ? groups[g][i].copyWith(isAlt: false)
            : groups[g][i],
  ];

  /// Index into [slots] of the alternate that
  /// [removeSlotPromotingAlternate] would promote when removing [index], or
  /// `null` when nothing would be promoted: the slot is itself an alternate,
  /// or no alternate follows it.
  static int? alternatePromotedByRemoving(List<ProgramSlot> slots, int index) {
    if (index < 0 || index + 1 >= slots.length) return null;
    if (slots[index].isAlt || !slots[index + 1].isAlt) return null;
    return index + 1;
  }

  /// Whether the program contains a break slot (and therefore has derived
  /// sections).
  bool get hasBreak => firstBreakSlotIndex != null;

  /// The derived numbered section for the slot at [index] in [slots].
  ///
  /// Sections are numbered from 1 and increment after every break. Returns
  /// `null` when there is no break (no sections are defined), for any break
  /// slot itself, and for any out-of-range [index].
  int? sectionAtIndex(int index) {
    if (index < 0 || index >= slots.length) return null;
    if (firstBreakSlotIndex == null || slots[index].isBreak) return null;
    var section = 1;
    for (var i = 0; i < index; i++) {
      if (slots[i].isBreak) section++;
    }
    return section;
  }

  /// Derived numbered section for each slot in a **position-ordered** [slots]
  /// list, as a parallel list (same length/order). Lets callers classify a
  /// working slot list — e.g. the program editor's in-progress edits — without
  /// constructing a [Program]. Uses the same rules as [sectionAtIndex].
  static List<int?> sectionsForSlots(List<ProgramSlot> slots) {
    if (!slots.any((slot) => slot.isBreak)) {
      return List<int?>.filled(slots.length, null, growable: false);
    }
    var section = 1;
    return List<int?>.generate(slots.length, (i) {
      if (slots[i].isBreak) {
        section++;
        return null;
      }
      return section;
    }, growable: false);
  }

  /// The alternate group of each slot in a **position-ordered** [slots] list,
  /// as a parallel list (same length/order): every slot in one group is a
  /// mutually exclusive choice for the same program position. Ids are
  /// consecutive from 0. Uses exactly the rule [grouped] does — an `isAlt` slot
  /// joins the nearest preceding non-alt slot's group (which may be a text-only
  /// slot), and a leading/orphaned alt starts its own group — so the two never
  /// disagree about which slots are alternatives to each other.
  static List<int> alternateGroupsForSlots(List<ProgramSlot> slots) {
    var group = -1;
    return List<int>.generate(slots.length, (i) {
      if (!slots[i].isAlt || group < 0) group++;
      return group;
    }, growable: false);
  }

  /// Groups [slots] into primaries each carrying their trailing alternates,
  /// so builder/perform UIs render an alt indented under its primary
  /// (`docs/design/ux.md` §4). The documented invariant is that an `isAlt`
  /// slot alternates for the nearest preceding non-alt slot in position order.
  ///
  /// This is **total**: it never throws and every slot appears in exactly one
  /// group. A leading/orphaned alt (no preceding primary — a non-blocking
  /// warning surfaced by [validate], not an error) starts its own group as a
  /// degenerate primary so it still renders.
  List<ProgramSlotGroup> get grouped {
    final groups = <ProgramSlotGroup>[];
    var current = <ProgramSlot>[];
    for (final slot in slots) {
      if (!slot.isAlt || current.isEmpty) {
        if (current.isNotEmpty) {
          groups.add(
            ProgramSlotGroup(
              primary: current.first,
              alternates: List.unmodifiable(current.sublist(1)),
            ),
          );
        }
        current = [slot];
      } else {
        current.add(slot);
      }
    }
    if (current.isNotEmpty) {
      groups.add(
        ProgramSlotGroup(
          primary: current.first,
          alternates: List.unmodifiable(current.sublist(1)),
        ),
      );
    }
    return List.unmodifiable(groups);
  }

  /// The [grouped] view used for **output** (plain-text set list, PDF, exports):
  /// identical to [grouped] except that, when [hideAlternates] is set, each
  /// group's [ProgramSlotGroup.alternates] are dropped so only primaries render.
  /// The planned dances keep the same numbers either way: only a
  /// [ProgramSlot.isPlannedDance] primary is numbered, so dropping alternates
  /// changes no number. The builder/Perform UIs use
  /// [grouped] directly and are unaffected by the flag, and so is the program
  /// summary, which also keeps any alternate marked performed.
  List<ProgramSlotGroup> get outputGrouped {
    if (!hideAlternates) return grouped;
    return List.unmodifiable([
      for (final group in grouped)
        // Drop each group's trailing alternates, and drop the group entirely
        // when its primary is itself an alt (a leading/orphaned ALT, which
        // [grouped] keeps as a degenerate primary) so no `isAlt` slot renders.
        if (!group.primary.isAlt) ProgramSlotGroup(primary: group.primary),
    ]);
  }

  /// Runs warning-level validation. Structural invariants are enforced at
  /// construction and never appear here; softer concerns surface as warnings
  /// (mirrors [Dance.validate], per the domain-model "warnings, not hard
  /// errors" philosophy). Currently flags leading/orphaned alternates — an
  /// `isAlt` slot with no preceding non-alt primary — which the builder UI
  /// surfaces so the user can fix the ordering.
  List<ValidationIssue> validate() {
    final issues = <ValidationIssue>[];
    var sawPrimary = false;
    for (final slot in slots) {
      if (slot.isAlt) {
        if (!sawPrimary) {
          // The localized message refers to the slot by its 1-based position
          // (and text, when present) rather than the internal id, which is
          // typically an opaque UUID. The English `message` below stays for
          // diagnostics/tests; the UI renders the localized form from `data`.
          final label = slot.text == null ? '' : ' ("${slot.text}")';
          issues.add(
            ValidationIssue(
              severity: ValidationSeverity.warning,
              code: 'orphaned_alt',
              message:
                  'alternate at position ${slot.position + 1}$label has no '
                  'preceding primary slot',
              data: {'position': slot.position + 1, 'text': slot.text},
            ),
          );
        }
      } else {
        sawPrimary = true;
      }
    }
    return issues;
  }

  /// The `?? this.x` pattern cannot distinguish "leave unchanged" from "set to
  /// null" for nullable fields. To clear a nullable field, pass the matching
  /// `clear*` flag (mirrors the [clearDeletedAt] precedent); a set flag wins
  /// over any value passed for the same field.
  Program copyWith({
    String? title,
    DateTime? eventDate,
    String? venue,
    String? venueId,
    String? band,
    String? caller,
    String? dancerLevel,
    String? notes,
    ProgramStatus? status,
    bool? hideAlternates,
    String? dialectName,
    int? payMinorUnits,
    String? payCurrency,
    int? startMinute,
    int? endMinute,
    int? lessonMinute,
    int? arrivalMinute,
    List<ProgramSlot>? slots,
    DateTime? updatedAt,
    DateTime? deletedAt,
    DateTime? archivedAt,
    String? calendarEventKey,
    String? calendarEventFingerprint,
    DateTime? calendarWrittenAt,
    String? calendarFlag,
    String? calendarFeedDigest,
    List<String>? eventRuleIds,
    Provenance? provenance,
    bool clearEventDate = false,
    bool clearVenue = false,
    bool clearVenueId = false,
    bool clearBand = false,
    bool clearCaller = false,
    bool clearDancerLevel = false,
    bool clearDialectName = false,
    bool clearDeletedAt = false,
    bool clearArchivedAt = false,
    bool clearCalendarEventKey = false,
    bool clearCalendarFlag = false,
    bool clearPay = false,
    bool clearStartMinute = false,
    bool clearEndMinute = false,
    bool clearLessonMinute = false,
    bool clearArrivalMinute = false,
    bool clearProvenance = false,
  }) => Program(
    id: id,
    title: title ?? this.title,
    eventDate: clearEventDate ? null : (eventDate ?? this.eventDate),
    venue: clearVenue ? null : (venue ?? this.venue),
    venueId: clearVenueId ? null : (venueId ?? this.venueId),
    band: clearBand ? null : (band ?? this.band),
    caller: clearCaller ? null : (caller ?? this.caller),
    dancerLevel: clearDancerLevel ? null : (dancerLevel ?? this.dancerLevel),
    notes: notes ?? this.notes,
    status: status ?? this.status,
    hideAlternates: hideAlternates ?? this.hideAlternates,
    dialectName: clearDialectName ? null : (dialectName ?? this.dialectName),
    payMinorUnits: clearPay ? null : (payMinorUnits ?? this.payMinorUnits),
    payCurrency: clearPay ? null : (payCurrency ?? this.payCurrency),
    startMinute: clearStartMinute ? null : (startMinute ?? this.startMinute),
    endMinute: clearEndMinute ? null : (endMinute ?? this.endMinute),
    lessonMinute: clearLessonMinute
        ? null
        : (lessonMinute ?? this.lessonMinute),
    arrivalMinute: clearArrivalMinute
        ? null
        : (arrivalMinute ?? this.arrivalMinute),
    slots: slots ?? this.slots,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    archivedAt: clearArchivedAt ? null : (archivedAt ?? this.archivedAt),
    // Clearing the key clears everything the calendar import keeps with it.
    calendarEventKey: clearCalendarEventKey
        ? null
        : (calendarEventKey ?? this.calendarEventKey),
    calendarEventFingerprint: clearCalendarEventKey
        ? null
        : (calendarEventFingerprint ?? this.calendarEventFingerprint),
    calendarWrittenAt: clearCalendarEventKey
        ? null
        : (calendarWrittenAt ?? this.calendarWrittenAt),
    calendarFlag: clearCalendarEventKey || clearCalendarFlag
        ? null
        : (calendarFlag ?? this.calendarFlag),
    calendarFeedDigest: clearCalendarEventKey
        ? null
        : (calendarFeedDigest ?? this.calendarFeedDigest),
    eventRuleIds: eventRuleIds ?? this.eventRuleIds,
    provenance: clearProvenance ? null : (provenance ?? this.provenance),
  );

  /// Deep copy for "duplicate program": fresh ids everywhere, draft status,
  /// performance history, event date and pay cleared; the times are kept. [newSlotId] mints an id per
  /// copied slot.
  /// Provenance is dropped (the copy is the user's own record, not an import),
  /// mirroring [Dance.duplicate]. The copy is never archived: it is for a new
  /// event, so it belongs in the Programs list even when its source does not.
  /// Nor does it keep [calendarEventKey]: it was not imported from that event,
  /// and a calendar import must keep recognising the original alone.
  Program duplicate({
    required String newId,
    required String Function() newSlotId,
    required DateTime now,
    String? newTitle,
  }) => Program(
    id: newId,
    title: newTitle ?? title,
    // The event date is deliberately not copied, for the same reason as pay
    // below: a duplicate is for a different event. Copying it would put a
    // second calling-history entry on the original's date (LIFE-7).
    venue: venue,
    venueId: venueId,
    band: band,
    caller: caller,
    dancerLevel: dancerLevel,
    notes: notes,
    status: ProgramStatus.draft,
    hideAlternates: hideAlternates,
    dialectName: dialectName,
    // Pay is deliberately not copied: it belongs to one event, and a duplicate
    // is for a different one.
    // The times are copied: the date changes between events, but the
    // schedule usually does not (#2350).
    startMinute: startMinute,
    endMinute: endMinute,
    lessonMinute: lessonMinute,
    arrivalMinute: arrivalMinute,
    slots: [
      for (final s in slots)
        ProgramSlot(
          id: newSlotId(),
          position: s.position,
          danceId: s.danceId,
          text: s.text,
          isPurgedDance: s.isPurgedDance,
          isAlt: s.isAlt,
          guestCaller: s.guestCaller,
          walkthroughMinutes: s.walkthroughMinutes,
          danceMinutes: s.danceMinutes,
          // An unfilled placeholder stays fillable in the copy (#2338).
          placeholderSearchId: s.placeholderSearchId,
        ),
    ],
    createdAt: now,
    updatedAt: now,
  );

  /// Returns a copy in which every **primary dance-linked** slot (`danceId !=
  /// null`, not an alternate) that has no [ProgramSlot.performedAt] is stamped
  /// performed at the first
  /// unused stored timestamp at or after this program's [eventDate] when set,
  /// else at [fallback].
  ///
  /// This backs the "auto-stamp when a program's status becomes performed"
  /// behaviour (issue #356): a program's *status* being performed and its
  /// per-slot calling history should agree, since dance calling history is
  /// derived from per-slot `performedAt` (see [ProgramSlot.performedAt]).
  ///
  /// - **Dance-linked only:** free-text/note/break slots aren't dances and can
  ///   never contribute to calling history, so they're left untouched.
  /// - **Primaries only:** alternate slots are left unstamped, as **Mark all
  ///   performed** leaves them ([ProgramSlot.isBulkMarkPerformedTarget]). The
  ///   maintainer ruled that an alternate counts only once marked performed and
  ///   that Mark all performed skips alternates (2026-10-28); applying the same
  ///   skip here is an inference from that ruling, because this is the same bulk
  ///   stamp reached through the status, not a separately ruled behaviour.
  /// - **Idempotent:** a slot that already has a `performedAt` (e.g. a
  ///   manually-set date) is never overwritten.
  /// - **Pure:** callers choose the timestamp — typically the program's
  ///   [eventDate] when set, else the status-change time — so this stays
  ///   deterministic and Flutter-free. [fallback] must be UTC.
  ///
  /// When nothing needs stamping the same instance is returned unchanged (no
  /// spurious `updatedAt` churn is introduced here; callers manage that).
  Program stampDanceSlotsPerformed({required DateTime fallback}) {
    final stamp = nextStoredTimestamp(
      now: eventDate ?? fallback,
      current: slots.map((s) => s.performedAt),
    );
    var changed = false;
    final next = <ProgramSlot>[];
    for (final s in slots) {
      if (s.isBulkMarkPerformedTarget) {
        next.add(s.copyWith(performedAt: stamp));
        changed = true;
      } else {
        next.add(s);
      }
    }
    if (!changed) return this;
    return copyWith(slots: next);
  }

  @override
  bool operator ==(Object other) =>
      other is Program &&
      other.id == id &&
      other.title == title &&
      other.eventDate == eventDate &&
      other.venue == venue &&
      other.venueId == venueId &&
      other.band == band &&
      other.caller == caller &&
      other.dancerLevel == dancerLevel &&
      other.notes == notes &&
      other.status == status &&
      other.hideAlternates == hideAlternates &&
      other.dialectName == dialectName &&
      other.payMinorUnits == payMinorUnits &&
      other.payCurrency == payCurrency &&
      other.startMinute == startMinute &&
      other.endMinute == endMinute &&
      other.lessonMinute == lessonMinute &&
      other.arrivalMinute == arrivalMinute &&
      _listEq.equals(other.slots, slots) &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.deletedAt == deletedAt &&
      other.archivedAt == archivedAt &&
      other.calendarEventKey == calendarEventKey &&
      other.calendarEventFingerprint == calendarEventFingerprint &&
      other.calendarWrittenAt == calendarWrittenAt &&
      other.calendarFlag == calendarFlag &&
      other.calendarFeedDigest == calendarFeedDigest &&
      _listEq.equals(other.eventRuleIds, eventRuleIds);

  @override
  int get hashCode => Object.hash(id, title, updatedAt);
}
