import 'dart:convert';

import '../imports/figure_parser.dart' show truncateOnRuneBoundary;
import '../model/dance.dart' show kMaxAlternateTitleLength;
import 'sync_record_kind.dart';

/// The most UTF-16 code units a title, name or other short field may hold and
/// still be sent (spec §6.9).
const int maxSyncShortTextLength = 500;

/// The most UTF-16 code units notes and other long text may hold and still be
/// sent (spec §6.9). The same as a walkthrough's own limit in the app.
const int maxSyncLongTextLength = 20000;

/// The longest web link that may be sent, on its own or inside other text.
const int maxSyncLinkLength = 2048;

/// The longest run of base64 characters, with nothing else between them, that
/// may be sent outside a link. No word is this long, and a picture or file
/// written out as text is one far longer run, or many full lines of one.
const int maxSyncUnbrokenRun = 200;

/// Which length limit a wire field's text is held to.
enum SyncTextLimit {
  short(maxSyncShortTextLength),

  /// A dance's other titles, which the app already held to their own limit.
  otherTitle(kMaxAlternateTitleLength),
  link(maxSyncLinkLength),
  long(maxSyncLongTextLength);

  const SyncTextLimit(this.maxLength);

  final int maxLength;
}

/// The limit of every wire path that can hold text. For a list the limit is
/// each item's, and for a JSON value it is each string's in it.
///
/// Permission and licence text is long although it is usually brief: it comes
/// from an import, so the user cannot shorten it.
const Map<SyncRecordKind, Map<String, SyncTextLimit>> syncTextLimits = {
  SyncRecordKind.dance: {
    'id': SyncTextLimit.short,
    'title': SyncTextLimit.short,
    'authorIds': SyncTextLimit.short,
    'form': SyncTextLimit.short,
    'formation.shape': SyncTextLimit.short,
    'formation.detail': SyncTextLimit.short,
    'formation.fields': SyncTextLimit.long,
    'progression': SyncTextLimit.short,
    'phraseStructure': SyncTextLimit.short,
    'figures': SyncTextLimit.long,
    'hook': SyncTextLimit.long,
    'callingNotes': SyncTextLimit.long,
    'walkthrough': SyncTextLimit.long,
    'meter': SyncTextLimit.short,
    'musicalKey': SyncTextLimit.short,
    'alternateTitles': SyncTextLimit.otherTitle,
    'barnesReference': SyncTextLimit.short,
    'squareKind': SyncTextLimit.short,
    'repeatOrder': SyncTextLimit.short,
    'repeatOrderText': SyncTextLimit.short,
    'newPartner': SyncTextLimit.short,
    'newPartnerText': SyncTextLimit.short,
    'status': SyncTextLimit.short,
    'difficultyLevelId': SyncTextLimit.short,
    'tunes': SyncTextLimit.short,
    'customFields.fieldId': SyncTextLimit.short,
    'customFields.value': SyncTextLimit.long,
    'tagIds': SyncTextLimit.short,
    'links.id': SyncTextLimit.short,
    'links.kind': SyncTextLimit.short,
    'links.url': SyncTextLimit.link,
    'links.targetDanceId': SyncTextLimit.short,
    'links.label': SyncTextLimit.short,
    'sourceCitations.sourceId': SyncTextLimit.short,
    'sourceCitations.page': SyncTextLimit.short,
    'sourceCitations.number': SyncTextLimit.short,
    'provenance.source': SyncTextLimit.short,
    'provenance.externalId': SyncTextLimit.short,
    'provenance.importedAt': SyncTextLimit.short,
    'provenance.permission': SyncTextLimit.long,
    'provenance.license': SyncTextLimit.long,
    'provenance.sourceVersion': SyncTextLimit.short,
    'composedOn': SyncTextLimit.short,
    'interpreterIds': SyncTextLimit.short,
    'interpretedOn': SyncTextLimit.short,
    'revisedOn': SyncTextLimit.short,
    'createdAt': SyncTextLimit.short,
    'updatedAt': SyncTextLimit.short,
    'deletedAt': SyncTextLimit.short,
  },
  SyncRecordKind.program: {
    'id': SyncTextLimit.short,
    'title': SyncTextLimit.short,
    'eventDate': SyncTextLimit.short,
    'venue': SyncTextLimit.short,
    'venueId': SyncTextLimit.short,
    'band': SyncTextLimit.short,
    'caller': SyncTextLimit.short,
    'dancerLevel': SyncTextLimit.short,
    'notes': SyncTextLimit.long,
    'status': SyncTextLimit.short,
    'dialectName': SyncTextLimit.short,
    'payCurrency': SyncTextLimit.short,
    'archivedAt': SyncTextLimit.short,
    'calendarEventKey': SyncTextLimit.short,
    'calendarEventFingerprint': SyncTextLimit.short,
    'calendarWrittenAt': SyncTextLimit.short,
    'calendarFlag': SyncTextLimit.short,
    'calendarFeedDigest': SyncTextLimit.short,
    'eventRuleIds': SyncTextLimit.short,
    'slots.id': SyncTextLimit.short,
    'slots.danceId': SyncTextLimit.short,
    'slots.text': SyncTextLimit.long,
    'slots.guestCaller': SyncTextLimit.short,
    'slots.performedAt': SyncTextLimit.short,
    'slots.placeholderSearchId': SyncTextLimit.short,
    'provenance.source': SyncTextLimit.short,
    'provenance.externalId': SyncTextLimit.short,
    'provenance.importedAt': SyncTextLimit.short,
    'provenance.permission': SyncTextLimit.long,
    'provenance.license': SyncTextLimit.long,
    'provenance.sourceVersion': SyncTextLimit.short,
    'createdAt': SyncTextLimit.short,
    'updatedAt': SyncTextLimit.short,
    'deletedAt': SyncTextLimit.short,
  },
  SyncRecordKind.choreographer: {
    'id': SyncTextLimit.short,
    'name': SyncTextLimit.short,
    'website': SyncTextLimit.link,
    'notes': SyncTextLimit.long,
    'email': SyncTextLimit.short,
    'location': SyncTextLimit.short,
  },
  SyncRecordKind.tag: {'id': SyncTextLimit.short, 'name': SyncTextLimit.short},
  SyncRecordKind.publishedSource: {
    'id': SyncTextLimit.short,
    'title': SyncTextLimit.short,
    'author': SyncTextLimit.short,
    'url': SyncTextLimit.link,
    'notes': SyncTextLimit.long,
  },
  SyncRecordKind.customFieldDef: {
    'id': SyncTextLimit.short,
    'key': SyncTextLimit.short,
    'label': SyncTextLimit.short,
    'type': SyncTextLimit.short,
    'choices': SyncTextLimit.short,
  },
  SyncRecordKind.difficultyLevel: {
    'id': SyncTextLimit.short,
    'label': SyncTextLimit.short,
  },
  SyncRecordKind.venue: {
    'id': SyncTextLimit.short,
    'name': SyncTextLimit.short,
    'address1': SyncTextLimit.short,
    'address2': SyncTextLimit.short,
    'city': SyncTextLimit.short,
    'stateProv': SyncTextLimit.short,
    'country': SyncTextLimit.short,
    'postalCode': SyncTextLimit.short,
    'plus4': SyncTextLimit.short,
    'website': SyncTextLimit.link,
    'sponsor': SyncTextLimit.short,
    'eventName': SyncTextLimit.short,
    'time': SyncTextLimit.short,
    'genericSchedule': SyncTextLimit.long,
    'price': SyncTextLimit.short,
    'notes': SyncTextLimit.long,
    'contact1Name': SyncTextLimit.short,
    'contact1Phone': SyncTextLimit.short,
    'contact1Email': SyncTextLimit.short,
    'contact2Name': SyncTextLimit.short,
    'contact2Phone': SyncTextLimit.short,
    'contact2Email': SyncTextLimit.short,
    'provenance.source': SyncTextLimit.short,
    'provenance.externalId': SyncTextLimit.short,
    'provenance.importedAt': SyncTextLimit.short,
    'provenance.permission': SyncTextLimit.long,
    'provenance.license': SyncTextLimit.long,
    'provenance.sourceVersion': SyncTextLimit.short,
  },
  SyncRecordKind.setting: {
    'id': SyncTextLimit.short,
    'value': SyncTextLimit.long,
    'updatedAt': SyncTextLimit.short,
    'deletedAt': SyncTextLimit.short,
    'existenceAt': SyncTextLimit.short,
  },
  SyncRecordKind.glossaryEntry: {
    'id': SyncTextLimit.short,
    'kind': SyncTextLimit.short,
    'name': SyncTextLimit.short,
    'definition': SyncTextLimit.long,
    'description': SyncTextLimit.long,
    'keywords': SyncTextLimit.short,
    'notes': SyncTextLimit.long,
    'payload': SyncTextLimit.long,
    'createdAt': SyncTextLimit.short,
  },
  SyncRecordKind.figureNote: {
    'id': SyncTextLimit.short,
    'notes': SyncTextLimit.long,
  },
  SyncRecordKind.eventRule: {
    'id': SyncTextLimit.short,
    'savedSearchId': SyncTextLimit.short,
    'quantifier': SyncTextLimit.short,
    'scope': SyncTextLimit.short,
    'nickname': SyncTextLimit.short,
  },
};

/// The path of the first text in [body] that is too long to send, or that
/// holds what looks like encoded data; null when there is none (spec §6.9).
///
/// A path [syncTextLimits] does not name, from a newer version of the app, is
/// held to the long limit, since this build cannot tell what it is. The result
/// is always a path the table names, or the name of the top-level field the
/// text is in, so it never repeats a key the user wrote.
String? firstOverLimitSyncTextPath(
  SyncRecordKind kind,
  Map<String, Object?> body,
) => _firstOver(kind, body, '', '', SyncTextLimit.long);

/// [value] is at [path]; [named] is what to report for text found in it.
String? _firstOver(
  SyncRecordKind kind,
  Object? value,
  String path,
  String named,
  SyncTextLimit inherited,
) {
  switch (value) {
    case String():
      // Text that is itself JSON holds what the user wrote in pieces: each
      // piece counts, not the size of the whole.
      if (_nestedJson(kind, path, value) case final nested?) {
        return _firstOver(kind, nested, path, named, inherited);
      }
      return _overLimit(value, inherited) ? named : null;
    case List():
      for (final item in value) {
        final over = _firstOver(kind, item, path, named, inherited);
        if (over != null) return over;
      }
    case Map():
      for (final MapEntry(:key, value: child) in value.entries) {
        final childPath = path.isEmpty ? '$key' : '$path.$key';
        final limit = syncTextLimits[kind]![childPath];
        final childNamed = path.isEmpty || limit != null ? childPath : named;
        // A key can be the user's own words: a setting keyed by a name.
        if (path.isNotEmpty && _overLimit('$key', SyncTextLimit.long)) {
          return named;
        }
        final over = _firstOver(
          kind,
          child,
          childPath,
          childNamed,
          limit ?? inherited,
        );
        if (over != null) return over;
      }
  }
  return null;
}

/// Whether [id] is over the limits, as a record's id.
bool isOverSyncTextLimit(String id) => _overLimit(id, SyncTextLimit.short);

/// [body] with every text [firstOverLimitSyncTextPath] would refuse cut to
/// [maxSyncUnbrokenRun] code units, or [body] itself when there is none.
///
/// Only for a deleted record the app has no way to open and shorten
/// (`publishableDeletedBlob`, spec §6.9).
Map<String, Object?> cutOverLimitSyncText(
  SyncRecordKind kind,
  Map<String, Object?> body,
) => firstOverLimitSyncTextPath(kind, body) == null
    ? body
    : Map<String, Object?>.from(
        _cut(kind, body, '', SyncTextLimit.long) as Map,
      );

Object? _cut(
  SyncRecordKind kind,
  Object? value,
  String path,
  SyncTextLimit inherited,
) {
  switch (value) {
    case String():
      if (_nestedJson(kind, path, value) case final nested?) {
        return jsonEncode(_cut(kind, nested, path, inherited));
      }
      return _overLimit(value, inherited)
          // Without trailing space, as a store writes text it receives.
          ? truncateOnRuneBoundary(value, maxSyncUnbrokenRun).trimRight()
          : value;
    case List():
      return [for (final item in value) _cut(kind, item, path, inherited)];
    case Map():
      return <String, Object?>{
        for (final MapEntry(:key, value: child) in value.entries)
          if (path.isEmpty ? '$key' : '$path.$key' case final childPath)
            path.isNotEmpty && _overLimit('$key', SyncTextLimit.long)
                ? truncateOnRuneBoundary('$key', maxSyncUnbrokenRun)
                : '$key': _cut(
              kind,
              child,
              childPath,
              syncTextLimits[kind]![childPath] ?? inherited,
            ),
      };
    default:
      return value;
  }
}

/// The object or list [text] is the JSON of, where a field's text may be JSON:
/// a glossary entry's payload, and the settings kept as a JSON string. Null
/// anywhere else, so text a person typed is never read as anything but text.
Object? _nestedJson(SyncRecordKind kind, String path, String text) {
  final mayNest = switch (kind) {
    SyncRecordKind.glossaryEntry => path == 'payload',
    SyncRecordKind.setting => path == 'value',
    _ => false,
  };
  if (!mayNest || !(text.startsWith('{') || text.startsWith('['))) return null;
  try {
    return jsonDecode(text);
  } on FormatException {
    // diagnostics: silent — not JSON after all, so it is checked as plain text.
    return null;
  }
}

bool _overLimit(String text, SyncTextLimit limit) =>
    text.length > limit.maxLength ||
    (text.length > maxSyncUnbrokenRun && _looksEncoded(text, limit));

/// A link's characters are ASCII, so prose without spaces that follows one,
/// such as Japanese, is not part of it.
final RegExp _link = RegExp(
  r'(?:https?://|www\.)[\x21-\x7E]+',
  caseSensitive: false,
);

/// Whether [text] holds a link of more than [maxSyncLinkLength], or a run of
/// more than [maxSyncUnbrokenRun] base64 characters that is not part of a link.
bool _looksEncoded(String text, SyncTextLimit limit) {
  // The whole of a link field is a link, with or without its scheme.
  if (limit == SyncTextLimit.link) return false;
  var start = 0;
  for (final match in _link.allMatches(text)) {
    if (match.end - match.start > maxSyncLinkLength) return true;
    if (_hasLongRun(text, start, match.start)) return true;
    start = match.end;
  }
  return _hasLongRun(text, start, text.length);
}

/// Encoders break their output into lines, usually of 64 or 76 characters. A
/// line at least this long with no space inside it carries its run to the next.
const int _wrappedLineLength = 60;

/// Whether `text[start..end]` holds a run of more than [maxSyncUnbrokenRun]
/// base64 characters.
///
/// Some stretch of that many must be at least seven in eight letters or digits:
/// a drawn line, a table border or tablature is mostly marks. A stretch, not the
/// whole run, because a blank area in a picture encodes as a long row of `/`.
/// Spaces and `>` around a wrapped line, and empty lines, are how text is
/// indented and quoted, so they do not end a run.
bool _hasLongRun(String text, int start, int end) {
  if (end - start <= maxSyncUnbrokenRun) return false;
  var run = 0;
  // Whether each of the run's last characters was a letter or digit.
  const window = maxSyncUnbrokenRun + 1;
  final recent = List<bool>.filled(window, false);
  var words = 0;
  var line = 0;
  var lineIsRun = true;
  var afterBlank = false;
  for (var index = start; index < end; index++) {
    final unit = text.codeUnitAt(index);
    final atLineStart = line == 0 && lineIsRun;
    switch (unit) {
      case 0x0A || 0x0D || 0x2028 || 0x2029:
        if (!atLineStart && (!lineIsRun || line < _wrappedLineLength)) {
          run = 0;
          words = 0;
        }
        line = 0;
        lineIsRun = true;
        afterBlank = false;
        continue;
      case 0x20 || 0x09:
        afterBlank = !atLineStart;
        continue;
      case 0x3E when atLineStart:
        continue;
    }
    if (afterBlank) {
      run = 0;
      words = 0;
      lineIsRun = false;
      afterBlank = false;
    }
    final word =
        (unit >= 0x30 && unit <= 0x39) ||
        (unit >= 0x41 && unit <= 0x5A) ||
        (unit >= 0x61 && unit <= 0x7A);
    // + / = and base64url's - and _
    final mark =
        unit == 0x2B ||
        unit == 0x2F ||
        unit == 0x3D ||
        unit == 0x2D ||
        unit == 0x5F;
    if (word || mark) {
      final slot = run % window;
      if (run >= window && recent[slot]) words--;
      recent[slot] = word;
      if (word) words++;
      run++;
      line++;
      if (run >= window && words * 8 >= window * 7) return true;
    } else {
      run = 0;
      words = 0;
      lineIsRun = false;
    }
  }
  return false;
}
