/// Dance Organiser's `Events` table as programs and venues (#2807).
///
/// Pure functions over `Events` rows, read by the app as the `Dances` rows
/// are (`DanceOrganiserDatabase.events`): the `Programme` parser
/// ([parseDanceOrganiserProgramme]), the `ETime` and `Fee` readers
/// ([parseDanceOrganiserTime], [parseDanceOrganiserFee]), the builder
/// ([buildDanceOrganiserPrograms]) and the venue matcher
/// ([planDanceOrganiserVenues]). `DanceOrganiserImporter` writes what they
/// build.
library;

import 'package:meta/meta.dart';

import '../model/enums.dart';
import '../model/program.dart';
import '../model/venue.dart';
import '../util/pay_format.dart';
import '../util/text_sanitizer.dart';
import 'structured_draft.dart';
import 'title_article.dart';

/// Bounds on one `Programme` value: the text comes from a file the caller
/// picked, so it is untrusted input.
@immutable
class DanceOrganiserProgrammeLimits {
  const DanceOrganiserProgrammeLimits({
    this.maxItems = defaultMaxItems,
    this.maxFieldLength = defaultMaxFieldLength,
    this.maxTextLength = defaultMaxTextLength,
  });

  /// Most items read from one programme. A long weekend festival has a few
  /// hundred lines; more are left out, with a warning.
  static const int defaultMaxItems = 1000;

  /// Longest field kept (a title, a note); a longer one is cut.
  static const int defaultMaxFieldLength = 5000;

  /// Longest programme read; the rest is left out, with a warning.
  static const int defaultMaxTextLength = 200000;

  final int maxItems;
  final int maxFieldLength;
  final int maxTextLength;
}

/// What a `Programme` item is, by its code letter.
enum DanceOrganiserItemKind {
  /// `D|Title|Format|Style`: a dance.
  dance,

  /// `N|text`: a note.
  note,

  /// Any other letter (`O` among them), whose meaning Dance Organiser's help
  /// file does not give: kept as written, never guessed.
  other,
}

/// One item of a `Programme`.
@immutable
class DanceOrganiserProgrammeItem {
  const DanceOrganiserProgrammeItem({
    required this.kind,
    required this.code,
    required this.fields,
  });

  final DanceOrganiserItemKind kind;

  /// The code letter as written (`D`, `N`, `O`…), or `''` for text with no
  /// code.
  final String code;

  /// The `|`-separated fields after the code, trimmed. A note's text is its
  /// one field, `|`s included.
  final List<String> fields;

  /// The text a free-text slot shows for this item: the fields joined.
  String get text => fields.where((f) => f.isNotEmpty).join(' | ');
}

/// The result of [parseDanceOrganiserProgramme].
@immutable
class DanceOrganiserProgramme {
  DanceOrganiserProgramme(
    List<DanceOrganiserProgrammeItem> items, {
    required this.complete,
  }) : items = List.unmodifiable(items);

  final List<DanceOrganiserProgrammeItem> items;

  /// False when a bound left part of the programme out.
  final bool complete;
}

/// The item separators Dance Organiser has written, per its help file: the
/// standard middle dot, the euro sign it switches to when a database's dots
/// were corrupted, and the pair a Windows tablet corrupts the dot into.
const List<String> _separators = ['·', '€', '¡¤'];

/// Splits a `Programme` value into its items.
///
/// The value is a run of items, each a separator then a code letter and its
/// `|`-separated fields: `·N|A note·D|Title|Format|Style`. The separator is
/// the one the value starts with, so a note holding a euro sign is not split
/// at it when the dot is the separator. Text before the first separator (a
/// value that starts with none) is kept as one item with no code. Bounded by
/// [limits]: past [DanceOrganiserProgrammeLimits.maxTextLength] characters or
/// [DanceOrganiserProgrammeLimits.maxItems] items the rest is left out and the
/// result is not [DanceOrganiserProgramme.complete]; a field is cut at
/// [DanceOrganiserProgrammeLimits.maxFieldLength].
DanceOrganiserProgramme parseDanceOrganiserProgramme(
  String? value, {
  DanceOrganiserProgrammeLimits limits = const DanceOrganiserProgrammeLimits(),
}) {
  if (value == null || value.trim().isEmpty) {
    return DanceOrganiserProgramme(const [], complete: true);
  }
  var complete = true;
  var text = value;
  if (text.length > limits.maxTextLength) {
    text = text.substring(0, limits.maxTextLength);
    complete = false;
  }
  final separator = _separators.firstWhere(
    text.startsWith,
    orElse: () =>
        _separators.firstWhere(text.contains, orElse: () => _separators.first),
  );
  final items = <DanceOrganiserProgrammeItem>[];
  for (final raw in text.split(separator)) {
    if (raw.trim().isEmpty) continue;
    if (items.length == limits.maxItems) {
      complete = false;
      break;
    }
    items.add(_item(raw, limits));
  }
  return DanceOrganiserProgramme(items, complete: complete);
}

DanceOrganiserProgrammeItem _item(
  String raw,
  DanceOrganiserProgrammeLimits limits,
) {
  String clean(String s) {
    final t = sanitizeImportedText(s, allowLineBreaks: true).trim();
    return t.length <= limits.maxFieldLength
        ? t
        : t.substring(0, limits.maxFieldLength).trim();
  }

  final bar = raw.indexOf('|');
  final head = (bar < 0 ? raw : raw.substring(0, bar)).trim();
  // A code is one letter; anything else before the first `|` is text.
  if (!RegExp(r'^[A-Za-z]$').hasMatch(head)) {
    return DanceOrganiserProgrammeItem(
      kind: DanceOrganiserItemKind.other,
      code: '',
      fields: [clean(raw)],
    );
  }
  final code = head.toUpperCase();
  final rest = bar < 0 ? '' : raw.substring(bar + 1);
  return switch (code) {
    // A note is free text, which may hold a `|` of its own.
    'N' => DanceOrganiserProgrammeItem(
      kind: DanceOrganiserItemKind.note,
      code: code,
      fields: [clean(rest)],
    ),
    'D' => DanceOrganiserProgrammeItem(
      kind: DanceOrganiserItemKind.dance,
      code: code,
      fields: [for (final f in rest.split('|')) clean(f)],
    ),
    _ => DanceOrganiserProgrammeItem(
      kind: DanceOrganiserItemKind.other,
      code: code,
      fields: [for (final f in rest.split('|')) clean(f)],
    ),
  };
}

/// A dance's identity in Dance Organiser, which keys its `Dances` table on
/// Format, Style and Title (help file, "Duplicate or null key"). Compared
/// ignoring case and surrounding space.
@immutable
class DanceOrganiserDanceKey {
  DanceOrganiserDanceKey(String title, String format, String style)
    : title = _fold(title),
      format = _fold(format),
      style = _fold(style);

  final String title;
  final String format;
  final String style;

  static String _fold(String s) =>
      s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is DanceOrganiserDanceKey &&
      other.title == title &&
      other.format == format &&
      other.style == style;

  @override
  int get hashCode => Object.hash(title, format, style);

  @override
  String toString() => 'DanceOrganiserDanceKey($title|$format|$style)';
}

/// A time of day, or a range, read from an event's `ETime`.
typedef DanceOrganiserTimes = ({int start, int? end});

final RegExp _timePart = RegExp(
  r'^(\d{1,2})(?:[.:](\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?$',
);

/// Reads an event's `ETime` as a start time and an optional end time, in
/// minutes after midnight, or returns null when it is not one.
///
/// It reads what Dance Organiser's help file shows: `7.30-11pm`,
/// `20:00 to 23:00`, `4-5pm`, `21.30 — 21:50`, and a single time. A `.` or
/// `:` separates hours and minutes, and a dash (any of `-`, `–`, `—`) or `to`
/// separates the two times. A start with no am/pm takes the end's when that
/// keeps it before the end (`7.30-11pm` is 19:30), and the other half of the
/// day otherwise (`11-2pm` starts at 11:00), and an end with no am/pm after
/// a start with one is read the same way from the start (`8pm-11` ends at
/// 23:00, `11am-2` at 14:00), except that a range ending at
/// twelve (`9-12pm`, written for nine to midnight as often as nine to noon)
/// is not read unless its start says am or pm. With no am/pm anywhere, the
/// times must read as a 24-hour clock unambiguously: an hour past 12, or a
/// two-digit hour with minutes (`09:30`); a bare `8-11` could be morning or
/// evening and is not read. It reads the same in every locale: the forms it
/// accepts do not vary by one.
DanceOrganiserTimes? parseDanceOrganiserTime(String? value) {
  if (value == null) return null;
  final text = value.trim().toLowerCase().replaceAll(
    RegExp(r'\s*(?:[-–—]|\bto\b)\s*'),
    '-',
  );
  if (text.isEmpty || text.length > 40) return null;
  final parts = text.split('-');
  if (parts.length > 2 || parts.any((p) => p.trim().isEmpty)) return null;
  final read = [for (final p in parts) _timePart.firstMatch(p.trim())];
  if (read.any((m) => m == null)) return null;

  int? to24(RegExpMatch m, String? suffix) {
    final hour = int.parse(m.group(1)!);
    final minute = int.parse(m.group(2) ?? '0');
    if (minute > 59) return null;
    if (suffix == null) return hour > 23 ? null : hour * 60 + minute;
    if (hour < 1 || hour > 12) return null;
    final h = hour % 12 + (suffix.startsWith('p') ? 12 : 0);
    return h * 60 + minute;
  }

  bool reads24(RegExpMatch m) {
    final hour = int.parse(m.group(1)!);
    return hour > 12 || (m.group(1)!.length == 2 && m.group(2) != null);
  }

  final suffixes = [for (final m in read) m!.group(3)];
  if (suffixes.every((s) => s == null) && !read.every((m) => reads24(m!))) {
    return null;
  }
  if (read.length == 1) {
    final start = to24(read[0]!, suffixes[0]);
    return start == null ? null : (start: start, end: null);
  }
  // An end with no am/pm after a start that has one (`8pm-11`) takes the
  // start's half of the day when that keeps it after the start, and the
  // other half otherwise (`11am-2` ends at 14:00), unless it reads as a
  // 24-hour time by itself (`8pm-23:00`).
  final int? end;
  if (suffixes[1] == null && suffixes[0] != null && !reads24(read[1]!)) {
    final startHere = to24(read[0]!, suffixes[0]);
    final same = to24(read[1]!, suffixes[0]);
    if (startHere == null || same == null) return null;
    end = same > startHere
        ? same
        : to24(read[1]!, suffixes[0]!.startsWith('p') ? 'am' : 'pm');
  } else {
    end = to24(read[1]!, suffixes[1]);
  }
  if (end == null) return null;
  // `9-12pm` is written for nine to midnight as often as nine to noon: a
  // twelve o'clock end that the start does not settle is not read.
  if (suffixes[0] == null &&
      suffixes[1] != null &&
      int.parse(read[1]!.group(1)!) == 12) {
    return null;
  }
  int? start;
  if (suffixes[0] != null || suffixes[1] == null) {
    start = to24(read[0]!, suffixes[0]);
  } else {
    final same = to24(read[0]!, suffixes[1]);
    start = same != null && same <= end
        ? same
        : to24(read[0]!, suffixes[1]!.startsWith('p') ? 'am' : 'pm');
  }
  if (start == null) return null;
  return (start: start, end: end);
}

/// A fee read from an event's `Fee`.
typedef DanceOrganiserFee = ({int minorUnits, String currency});

/// Currencies a symbol names without doubt.
const Map<String, String> _symbolCurrencies = {
  '£': 'GBP',
  '€': 'EUR',
  '¥': 'JPY',
};

/// The dollar a country's own currency is, for a `$` fee.
const Map<String, String> _dollarCountries = {
  'US': 'USD',
  'CA': 'CAD',
  'AU': 'AUD',
  'NZ': 'NZD',
};

/// The ISO 4217 codes a fee is read in: the currencies a caller is likely to
/// write. Three letters after an amount that are not one (`80 tbc`, `50 ish`)
/// are text, not a currency.
const Set<String> kDanceOrganiserFeeCurrencies = {
  'USD', 'EUR', 'GBP', 'CAD', 'AUD', 'NZD', 'CHF', 'DKK', 'NOK', 'SEK', //
  'ISK', 'JPY', 'MXN', 'BRL', 'ZAR', 'PLN', 'CZK', 'HUF', 'IEP', 'INR', //
  'SGD', 'HKD', 'ILS',
};

/// Currencies whose amounts are written with a decimal point wherever they
/// are written: a `£25.50` fee reads as twenty-five fifty in a German app too.
const Set<String> _decimalPointCurrencies = {
  'GBP', 'USD', 'CAD', 'AUD', 'NZD', 'JPY', 'CHF', 'INR', 'SGD', 'HKD', //
};

/// Languages that write a decimal comma (`25,50`).
const Set<String> _decimalCommaLanguages = {
  'da', 'de', 'fr', 'nl', 'es', 'it', 'pt', 'sv', 'nb', 'nn', 'no', 'fi', //
  'pl', 'cs', 'ru',
};

/// Reads an event's `Fee` as an amount and a currency, or returns null when
/// it is not exactly one: a symbol or ISO code with a plain amount
/// (`£80`, `€ 120,50`, `GBP 80`, `80 USD`). The code must be one of
/// [kDanceOrganiserFeeCurrencies]. Anything else (`£80 + travel`,
/// `Expenses`, `80 tbc`, a bare `80`) is not read, and the caller keeps the
/// text.
///
/// [locale] (a tag such as `en_US` or `de-DE`: the app's language with the
/// caller's region) settles the two things a fee leaves to its writer: which
/// dollar `$` means (the region's own dollar, and none outside the US,
/// Canada, Australia and New Zealand) and, for a currency not always written
/// with a decimal point, whether `,` is a decimal separator (in a language
/// that writes one, `€25,50` is twenty-five fifty; elsewhere a comma only
/// groups thousands).
DanceOrganiserFee? parseDanceOrganiserFee(
  String? value, {
  required String locale,
}) {
  if (value == null) return null;
  final text = value.trim();
  if (text.isEmpty || text.length > 40) return null;
  final m = RegExp(
    r'^(?:([^\d\s.,]{1,3})\s*([\d.,]+)|([\d.,]+)\s*([^\d\s.,]{1,3}))$',
  ).firstMatch(text);
  if (m == null) return null;
  final mark = (m.group(1) ?? m.group(4))!;
  var amount = (m.group(2) ?? m.group(3))!;
  final tag = locale.replaceAll('-', '_').split('_');
  final language = tag.first.toLowerCase();
  final country = tag.length > 1 ? tag[1].toUpperCase() : '';
  final String? currency;
  if (RegExp(r'^[A-Za-z]{3}$').hasMatch(mark)) {
    currency = mark.toUpperCase();
  } else if (mark == r'$') {
    currency = _dollarCountries[country];
  } else {
    currency = _symbolCurrencies[mark];
  }
  if (currency == null || !kDanceOrganiserFeeCurrencies.contains(currency)) {
    return null;
  }
  if (!_decimalPointCurrencies.contains(currency) &&
      _decimalCommaLanguages.contains(language)) {
    // `1.250,50` → `1,250.50`; `25,50` → `25.50`.
    if (!RegExp(r'^\d{1,3}(\.\d{3})*(,\d+)?$|^\d+(,\d+)?$').hasMatch(amount)) {
      return null;
    }
    amount = amount.replaceAll('.', '').replaceAll(',', '.');
  }
  final minor = parsePayMinorUnits(amount, currency);
  return minor == null ? null : (minorUnits: minor, currency: currency);
}

/// Codes of the [ImportIssue]s building programs raises.
abstract final class DanceOrganiserEventIssueCodes {
  /// A programme was over a bound and only part of it was read.
  static const String programmeIncomplete =
      'dance_organiser_programme_incomplete';

  /// The file had more events than are read; the rest were left out. The
  /// same code the adapter's whole-file warning uses.
  static const String eventsSkipped = 'dance_organiser_events_skipped';
}

/// One event built as a program, with the venue it names, if any.
@immutable
class DanceOrganiserEventPlan {
  const DanceOrganiserEventPlan({required this.program, this.venue});

  /// The program, with its venue as text ([Program.venue]) and no
  /// [Program.venueId]: the importer links a venue when venue records are
  /// on.
  final Program program;

  /// The venue the event names, to be matched or created, or null when it
  /// names none. Its id is fresh: the one it is created under when it
  /// matches no existing venue and is the first event to name it.
  final Venue? venue;
}

/// The result of [buildDanceOrganiserPrograms].
@immutable
class DanceOrganiserEventsBuild {
  DanceOrganiserEventsBuild(
    List<DanceOrganiserEventPlan> events,
    List<ImportIssue> issues,
  ) : events = List.unmodifiable(events),
      issues = List.unmodifiable(issues);

  final List<DanceOrganiserEventPlan> events;
  final List<ImportIssue> issues;
}

/// The words a built program's text is written with: the app passes its
/// localized ones; the defaults are English.
@immutable
class DanceOrganiserEventLabels {
  const DanceOrganiserEventLabels({
    this.time = 'Time',
    this.fee = 'Fee',
    this.untitled = 'Dance Organiser event',
  });

  /// Before an event time that is not read as one, in the notes.
  final String time;

  /// Before a fee that is not read as an amount, in the notes.
  final String fee;

  /// The title of an event with no organisation, event name or venue.
  final String untitled;
}

/// Most events read from one file. Hume's shipped database has 85; a
/// caller's whole career fits many times over.
const int kDanceOrganiserMaxEvents = 20000;

String _cell(Object? value, {int max = 500}) {
  if (value == null || value is bool) return '';
  final s = sanitizeImportedText(
    value is String ? value : '$value',
    allowLineBreaks: false,
  ).trim();
  return s.length <= max ? s : s.substring(0, max).trim();
}

DateTime? _date(Object? value) => switch (value) {
  final DateTime d => DateTime.utc(d.year, d.month, d.day),
  // An extended date/time column reads as text (`2025.03.14 00:00:00…`).
  final String s => switch (DateTime.tryParse(
    s.trim().replaceFirstMapped(
      RegExp(r'^(\d{4})\.(\d{2})\.(\d{2})'),
      (m) => '${m[1]}-${m[2]}-${m[3]}',
    ),
  )) {
    final DateTime d => DateTime.utc(d.year, d.month, d.day),
    null => null,
  },
  _ => null,
};

/// Builds a program for each `Events` row (#2807; the mapping is in
/// `docs/design/imports.md` §8):
///
/// - the title is the event's organisation and event name (`Org: Event`);
/// - `EDate` is the event date, as a calendar date;
/// - `Venue` is the program's venue text (the name alone: the town is
///   device-local on a venue record), and [DanceOrganiserEventPlan.venue]
///   carries it with `Town`, `Postcode`, `WebSite`, `Org` (as sponsor) and
///   the contact (`Contact`, `Phone`, `Email`);
/// - `ETime` is the start and end time when it reads as one
///   ([parseDanceOrganiserTime]); otherwise it goes in the program's notes
///   (and on a new venue as its free-text time);
/// - `Fee` is the pay when it reads as an amount in a currency
///   ([parseDanceOrganiserFee]), and a note otherwise; notes and the fallback
///   title are written with [labels];
/// - `Band` is the band;
/// - `Programme` gives the slots and notes: a dance slot links to
///   [danceIdByKey]'s dance for its (Title, Format, Style), then to the one
///   dance with its title alone unless its exact key is in
///   [unresolvedDanceKeys], and is otherwise a free-text slot holding the
///   title; every note goes into the program's notes, in order
///   (maintainer decision 1 on #2807); any other item is a free-text slot as
///   written.
///
/// An event dated before [today] is Performed, which feeds calling history;
/// a later one, or one with no date, is a Draft (maintainer decision 2 on
/// #2807). [locale] reads the fee. Past [maxEvents] rows the rest are left
/// out, with a warning.
DanceOrganiserEventsBuild buildDanceOrganiserPrograms(
  List<Map<String, Object?>> rows, {
  required Map<DanceOrganiserDanceKey, String> danceIdByKey,
  Set<DanceOrganiserDanceKey> unresolvedDanceKeys = const {},
  required DateTime today,
  required String locale,
  required DateTime now,
  required String Function() newId,
  DanceOrganiserProgrammeLimits limits = const DanceOrganiserProgrammeLimits(),
  int maxEvents = kDanceOrganiserMaxEvents,
  DanceOrganiserEventLabels labels = const DanceOrganiserEventLabels(),
}) {
  final issues = <ImportIssue>[];
  // A title's one dance, for a slot whose format or style differs.
  final byTitle = <String, Set<String>>{};
  for (final e in danceIdByKey.entries) {
    (byTitle[e.key.title] ??= {}).add(e.value);
  }
  final day = DateTime.utc(today.year, today.month, today.day);
  var read = rows;
  if (rows.length > maxEvents) {
    read = rows.sublist(0, maxEvents);
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: DanceOrganiserEventIssueCodes.eventsSkipped,
        message:
            'Only the first $maxEvents of ${rows.length} '
            'events were read.',
      ),
    );
  }
  var incomplete = 0;
  final plans = <DanceOrganiserEventPlan>[];
  for (final row in read) {
    final org = _cell(row['Org']);
    final event = _cell(row['Event']);
    final date = _date(row['EDate']);
    final title = [org, event].where((s) => s.isNotEmpty).join(': ');
    final venueName = _cell(row['Venue']);
    final town = _cell(row['Town']);
    final timeText = _cell(row['ETime']);
    final times = parseDanceOrganiserTime(timeText);
    final feeText = _cell(row['Fee']);
    final fee = parseDanceOrganiserFee(feeText, locale: locale);

    final programme = parseDanceOrganiserProgramme(
      row['Programme'] is String ? row['Programme'] as String : null,
      limits: limits,
    );
    if (!programme.complete) incomplete++;
    final notes = <String>[];
    final slots = <ProgramSlot>[];
    for (final item in programme.items) {
      switch (item.kind) {
        case DanceOrganiserItemKind.note:
          if (item.fields.first.isNotEmpty) notes.add(item.fields.first);
        case DanceOrganiserItemKind.dance:
          final f = [...item.fields, '', '', ''];
          if (f[0].isEmpty) continue;
          final key = DanceOrganiserDanceKey(f[0], f[1], f[2]);
          final sameTitle = byTitle[key.title];
          final danceId =
              danceIdByKey[key] ??
              (!unresolvedDanceKeys.contains(key) &&
                      sameTitle != null &&
                      sameTitle.length == 1
                  ? sameTitle.single
                  : null);
          slots.add(
            ProgramSlot(
              id: newId(),
              position: slots.length,
              danceId: danceId,
              text: danceId == null ? frontTrailingArticle(f[0]) : null,
            ),
          );
        case DanceOrganiserItemKind.other:
          final text = item.text;
          if (text.isEmpty) continue;
          slots.add(
            ProgramSlot(id: newId(), position: slots.length, text: text),
          );
      }
    }

    final hasVenue = venueName.isNotEmpty;
    // Kept on the program whatever happens to the venue: it may be text
    // only, match a venue that is not written to, or be shared with other
    // events.
    if (timeText.isNotEmpty && times == null) {
      notes.add('${labels.time}: $timeText');
    }
    if (feeText.isNotEmpty && fee == null) {
      notes.add('${labels.fee}: $feeText');
    }
    final status = date != null && date.isBefore(day)
        ? ProgramStatus.performed
        : ProgramStatus.draft;
    final program = Program(
      id: newId(),
      title: title.isEmpty
          ? (venueName.isNotEmpty ? venueName : labels.untitled)
          : title,
      eventDate: date,
      // The name alone: a program's venue text is shareable, and the town is
      // device-local on a venue record (`venues.city`).
      venue: hasVenue ? venueName : null,
      band: _cell(row['Band']).isEmpty ? null : _cell(row['Band']),
      notes: notes.join('\n\n'),
      status: status,
      payMinorUnits: fee?.minorUnits,
      payCurrency: fee?.currency,
      startMinute: times?.start,
      endMinute: times?.end,
      slots: slots,
      createdAt: now,
      updatedAt: now,
    );
    plans.add(
      DanceOrganiserEventPlan(
        program: program,
        venue: hasVenue
            ? Venue(
                id: newId(),
                name: venueName,
                city: town,
                postalCode: _cell(row['Postcode']),
                website: _cell(row['WebSite']),
                sponsor: org,
                time: times == null ? timeText : null,
                contact1Name: _cell(row['Contact']),
                contact1Phone: _cell(row['Phone']),
                contact1Email: _cell(row['Email']),
              )
            : null,
      ),
    );
  }
  if (incomplete > 0) {
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: DanceOrganiserEventIssueCodes.programmeIncomplete,
        message: '$incomplete programmes were over a bound; part was read.',
      ),
    );
  }
  return DanceOrganiserEventsBuild(plans, issues);
}

/// A venue's name and town as compared for a match: trimmed, spaces
/// collapsed, case ignored, controls stripped.
String _venueKeyPart(String? s) => sanitizeImportedText(
  s ?? '',
).trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// The match key for [venue]: its name and town (#2807: "deduplicated by
/// name + town"), or null when it has no name.
String? danceOrganiserVenueKey(Venue venue) {
  final name = _venueKeyPart(venue.name);
  if (name.isEmpty) return null;
  return '$name\u0000${_venueKeyPart(venue.city)}';
}

/// How each event's venue resolves: to an existing venue with the same name
/// and town, or to a new one (one per name and town in the file).
@immutable
class DanceOrganiserVenuePlan {
  DanceOrganiserVenuePlan({
    required Map<String, String> existingIdByKey,
    required List<Venue> toCreate,
  }) : existingIdByKey = Map.unmodifiable(existingIdByKey),
       toCreate = List.unmodifiable(toCreate);

  /// Venue key → the id of the existing venue it matched.
  final Map<String, String> existingIdByKey;

  /// One new venue per name and town that matched none, as first met in the
  /// file (its contact and other details from that event).
  final List<Venue> toCreate;

  /// The existing venues matched, by id.
  Set<String> get matchedIds => existingIdByKey.values.toSet();
}

/// Matches each event's venue against [existing] by name and town
/// ([danceOrganiserVenueKey]). An existing venue matches when it is the only
/// live one with that name and town; with two or more, the event gets a new
/// venue rather than a guess between them. Events that share a name and town
/// share one new venue.
DanceOrganiserVenuePlan planDanceOrganiserVenues(
  Iterable<DanceOrganiserEventPlan> events,
  Iterable<Venue> existing,
) {
  final byKey = <String, List<String>>{};
  for (final v in existing) {
    final key = danceOrganiserVenueKey(v);
    if (key != null) (byKey[key] ??= []).add(v.id);
  }
  final matched = <String, String>{};
  final toCreate = <Venue>[];
  final created = <String>{};
  for (final e in events) {
    final venue = e.venue;
    if (venue == null) continue;
    final key = danceOrganiserVenueKey(venue);
    if (key == null) continue;
    final ids = byKey[key];
    if (ids != null && ids.length == 1) {
      matched[key] = ids.single;
    } else if (created.add(key)) {
      toCreate.add(venue);
    }
  }
  return DanceOrganiserVenuePlan(existingIdByKey: matched, toCreate: toCreate);
}
