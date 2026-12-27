/// Imports dances from Colin Hume's **Dance Organiser**, whose data is one
/// Microsoft Access database, `DanceOrg.mdb` (#2806).
///
/// This library is pure Dart and reads no Access file itself: the app reads
/// the database's tables with the `mdb_reader` package, on a background
/// isolate, and hands their rows to [DanceOrganiserAdapter] through a
/// [DanceOrganiserDatabaseReader]. Each `Dances` row is mapped by
/// [mapDanceOrganiserDance], a pure function over the row's column map, so the
/// mapping is tested without a database.
///
/// The column meanings come from Dance Organiser's own help file (6.103),
/// read for this work. What it does not settle is left unmapped.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/dance_link.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/formation.dart';
import '../model/source_citation.dart';
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/taxonomy_registry.dart' show shippedTaxonomies;
import '../util/text_sanitizer.dart';
import '../util/uuid.dart';
import 'author_tokenizer.dart';
import 'callersbox_adapter.dart' show addContraLine;
import 'callers_companion_mapping.dart' show ccLinkUrl;
import 'ecd_formation.dart';
import 'formation_set_names.dart';
import 'callersbox_wave_balance.dart' show withoutWaveBalanceReading;
import 'free_text_entry.dart';
import 'import_error.dart';
import 'raw_record.dart';
import 'rtf_text.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';
import 'title_article.dart';

/// The tables of a Dance Organiser database this import reads, as rows of
/// column name → value (`mdb_reader`'s `Table.getData()` shape: text and memo
/// columns are `String`, integers `int`, yes/no columns `bool`, dates
/// `DateTime`, and a blank cell `null`).
@immutable
class DanceOrganiserDatabase {
  DanceOrganiserDatabase({
    required List<Map<String, Object?>> dances,
    List<Map<String, Object?>> events = const [],
    this.eventsLeftOut = 0,
    this.eventsUnreadable = false,
  }) : dances = List.unmodifiable(dances),
       events = List.unmodifiable(events);

  /// The `Dances` table, in table order.
  final List<Map<String, Object?>> dances;

  /// The `Events` table, in table order, or empty when the file has none
  /// (#2807). Built into programs by `buildDanceOrganiserPrograms`.
  final List<Map<String, Object?>> events;

  /// Events past the reader's cap, not read. The dances are read whatever
  /// the events hold.
  final int eventsLeftOut;

  /// Whether the `Events` table could not be read at all (damaged). The
  /// dances still are.
  final bool eventsUnreadable;
}

/// Why a file could not be read as a Dance Organiser database.
enum DanceOrganiserReadFailure {
  /// Not a readable Access database (not one at all, or damaged).
  notAccessDatabase,

  /// An encrypted or encoded Access database.
  encrypted,

  /// An Access database with no `Dances` table.
  noDancesTable,

  /// Past [DanceOrganiserAdapter.maxDances] dances, or otherwise too large.
  tooLarge,
}

/// Thrown by a [DanceOrganiserDatabaseReader] for a file it cannot read. The
/// reader turns its own library's exceptions into this, so the adapter never
/// sees them.
class DanceOrganiserReadException implements Exception {
  const DanceOrganiserReadException(this.failure, [this.detail = '']);

  final DanceOrganiserReadFailure failure;

  /// A diagnostic for logs only; never shown (it can echo file content).
  final String detail;

  @override
  String toString() =>
      'DanceOrganiserReadException(${failure.name}'
      '${detail.isEmpty ? '' : ': $detail'})';
}

/// Reads a Dance Organiser database's tables from the file's [bytes]. Throws
/// [DanceOrganiserReadException] for a file it cannot read.
typedef DanceOrganiserDatabaseReader =
    Future<DanceOrganiserDatabase> Function(Uint8List bytes);

/// The `Dances` columns this import reads. A row's other columns are not
/// carried past discovery.
const List<String> kDanceOrganiserDanceColumns = [
  'Title',
  'Author',
  'Format',
  'Style',
  'Rhythm',
  'Lvl',
  'Collection',
  'KeySig',
  'Music',
  'Notes',
  'Instructions',
  'Footer',
  'Called',
  'Tempo',
  'Timing',
  'Barnes',
];

/// The key of the custom field a dance's Dance Organiser level (`Lvl`, 1–9
/// on a scale the caller defines in Dance Organiser) is kept in. Never mapped
/// onto the caller's difficulty levels (maintainer decision 2 on #2806).
const String kDanceOrganiserLevelFieldKey = 'dance_organiser_level';

/// The label the level field is created with.
const String kDanceOrganiserLevelFieldLabel = 'Dance Organiser level';

/// The placeholder [CustomFieldValue.fieldId] the mapper writes for the level.
/// The mapper runs at plan time, before the field exists, so
/// [DanceOrganiserImporter] resolves it to a real field (found or created)
/// before any dance is written. A placeholder that reached the repository
/// would be refused (`unknown custom field`), so a path that skips the
/// importer fails closed.
const String kDanceOrganiserLevelPlaceholder = 'dance-organiser-field:level';

/// Prefix of the placeholder [SourceCitation.sourceId] for a dance's
/// `Collection`; the rest is the collection's title, resolved by
/// [DanceOrganiserImporter] to a matched or created published source.
const String kDanceOrganiserSourcePlaceholderPrefix = 'dance-organiser-source:';

/// The collection title behind a placeholder source id, or null when
/// [sourceId] is not one.
String? danceOrganiserSourceTitleOf(String sourceId) =>
    sourceId.startsWith(kDanceOrganiserSourcePlaceholderPrefix)
    ? sourceId.substring(kDanceOrganiserSourcePlaceholderPrefix.length)
    : null;

/// [ImportIssue.code]s the mapping raises.
abstract final class DanceOrganiserIssueCodes {
  /// The row's Style and Format do not say whether it is a contra, an English
  /// dance or a square; it is drafted as a contra with both kept in its notes,
  /// and the caller decides in review.
  static const String formUndecided = 'dance_organiser_form_undecided';

  /// The Format names no formation this app has; it is kept as the
  /// formation's detail.
  static const String unmappedFormation = 'dance_organiser_unmapped_formation';

  /// The instructions could not be read in full (damaged or over a bound);
  /// what was read is kept.
  static const String instructionsIncomplete =
      'dance_organiser_instructions_incomplete';

  /// A whole-file warning: the file has more events than are read.
  static const String eventsSkipped = 'dance_organiser_events_skipped';

  /// A whole-file warning: the `Events` table could not be read; the
  /// dances were.
  static const String eventsUnreadable = 'dance_organiser_events_unreadable';
}

/// Longest text kept from one memo column (Music, Notes, Footer). A real
/// dance's are a few lines; a longer one is cut, not refused.
const int kDanceOrganiserMaxMemoLength = 20000;

/// Longest text kept from one text column (Title, Format, Style…). Dance
/// Organiser's are at most 40 characters wide.
const int kDanceOrganiserMaxTextLength = 200;

/// The `Events` columns the import reads (#2807). `Prv` (a private event),
/// `Acknowledged` (the band acknowledged the programme) and `Updated` (the
/// dances' called counts were updated from it) are confirmed by Dance
/// Organiser's help file but have no home in a program, so they are not read.
const List<String> kDanceOrganiserEventColumns = [
  'EDate',
  'Event',
  'Org',
  'Venue',
  'Town',
  'Postcode',
  'ETime',
  'Fee',
  'Contact',
  'Phone',
  'Email',
  'WebSite',
  'Band',
  'Programme',
];

/// The Dance Organiser identity (Title, Format, Style, as written) of the
/// dance [raw] was fetched from, or null when [raw] is not a Dance
/// Organiser record.
({String title, String format, String style})? danceOrganiserIdentityOf(
  RawRecord raw,
) {
  if (raw.contentType != DanceOrganiserAdapter.contentType) return null;
  try {
    final decoded = jsonDecode(raw.payload);
    final row = decoded is Map ? decoded['row'] : null;
    if (row is! Map) return null;
    String cell(String column) =>
        _text(row[column], kDanceOrganiserMaxTextLength);
    return (title: cell('Title'), format: cell('Format'), style: cell('Style'));
  } on FormatException {
    return null;
  }
}

/// What the review's filters read about one row (maintainer decision 1 on
/// #2806): whether it has instructions, how often it was called, and its
/// Format and Style as written. `Called` is read for the filter only and is
/// never imported.
@immutable
class DanceOrganiserRowFacts {
  const DanceOrganiserRowFacts({
    required this.hasInstructions,
    required this.called,
    required this.format,
    required this.style,
  });

  final bool hasInstructions;
  final int called;

  /// The Format and Style, trimmed, or `''` when blank.
  final String format;
  final String style;

  static DanceOrganiserRowFacts ofRow(Map<String, Object?> row) =>
      DanceOrganiserRowFacts(
        hasInstructions: _instructionsText(
          row['Instructions'],
        ).text.trim().isNotEmpty,
        called: _int(row['Called']) ?? 0,
        format: _text(row['Format'], kDanceOrganiserMaxTextLength),
        style: _text(row['Style'], kDanceOrganiserMaxTextLength),
      );

  Map<String, Object?> toJson() => {
    'hasInstructions': hasInstructions,
    'called': called,
    'format': format,
    'style': style,
  };

  static DanceOrganiserRowFacts? fromJson(Object? json) {
    if (json is! Map) return null;
    final has = json['hasInstructions'];
    final called = json['called'];
    final format = json['format'];
    final style = json['style'];
    if (has is! bool ||
        called is! int ||
        format is! String ||
        style is! String) {
      return null;
    }
    return DanceOrganiserRowFacts(
      hasInstructions: has,
      called: called,
      format: format,
      style: style,
    );
  }
}

/// The review's filters (maintainer decision 1 on #2806). A filter that is
/// null (or an empty set) does not narrow; every one that is set must hold.
@immutable
class DanceOrganiserFilter {
  const DanceOrganiserFilter({
    this.hasInstructions = false,
    this.minCalled,
    this.formats = const {},
    this.styles = const {},
  });

  /// Only rows with instructions.
  final bool hasInstructions;

  /// Only rows called at least this many times.
  final int? minCalled;

  /// Only rows whose Format is one of these (as written).
  final Set<String> formats;

  /// Only rows whose Style is one of these (as written).
  final Set<String> styles;

  bool get isEmpty =>
      !hasInstructions &&
      minCalled == null &&
      formats.isEmpty &&
      styles.isEmpty;

  bool matches(DanceOrganiserRowFacts facts) =>
      (!hasInstructions || facts.hasInstructions) &&
      (minCalled == null || facts.called >= minCalled!) &&
      (formats.isEmpty || formats.contains(facts.format)) &&
      (styles.isEmpty || styles.contains(facts.style));
}

/// The indices into [rows] that [filter] matches. A null entry (a row whose
/// facts could not be read) never matches. An empty filter matches nothing:
/// the review never selects every row by itself.
Set<int> danceOrganiserRowsMatching(
  List<DanceOrganiserRowFacts?> rows,
  DanceOrganiserFilter filter,
) {
  if (filter.isEmpty) return const {};
  return {
    for (final (i, facts) in rows.indexed)
      if (facts != null && filter.matches(facts)) i,
  };
}

/// The filter facts a Dance Organiser [raw] record carries, or null when it is
/// not one this adapter fetched.
DanceOrganiserRowFacts? danceOrganiserFactsOf(RawRecord raw) {
  if (raw.contentType != DanceOrganiserAdapter.contentType) return null;
  try {
    final decoded = jsonDecode(raw.payload);
    return decoded is Map
        ? DanceOrganiserRowFacts.fromJson(decoded['facts'])
        : null;
  } on FormatException {
    return null;
  }
}

/// The result of [mapDanceOrganiserDance].
@immutable
class DanceOrganiserDanceMapping {
  const DanceOrganiserDanceMapping({
    required this.dance,
    required this.authorNames,
    required this.issues,
    required this.formDecided,
  });

  final Dance dance;
  final List<String> authorNames;
  final List<ImportIssue> issues;

  /// False when the Style and Format did not say which form the dance is in
  /// ([DanceOrganiserIssueCodes.formUndecided]).
  final bool formDecided;
}

/// Maps one `Dances` [row] to a draft dance (`docs/design/imports.md`, the
/// Dance Organiser section, holds the table this follows):
///
/// - `Title` → title, a trailing article fronted as Dance Organiser files it
///   ("Phoenix, The" → "The Phoenix").
/// - `Author` → choreographers, by name, resolved at commit.
/// - `Style` and `Format` → the form: "American" is a contra (a square when
///   its Format is a square), "Playford" an English dance. Any other style
///   leaves the form undecided: the draft is a contra, its Style and Format
///   are kept in its notes, and a [DanceOrganiserIssueCodes.formUndecided]
///   issue asks the caller to decide in review.
/// - `Format` → formation, by the shapes Dance Organiser names; an unknown
///   one is kept as the formation's detail.
/// - `Rhythm` → meter, as written; `KeySig` → key; `Music` → tunes, a line
///   each.
/// - `Lvl` → the [kDanceOrganiserLevelPlaceholder] custom field.
/// - `Collection` → a cited published source.
/// - `Notes` → calling notes, each URL in it (bare, or Dance Organiser's
///   `Link="…"`) a source link instead.
/// - `Instructions` (RTF) → plain text ([rtfToPlainText]) → figures: each
///   phrase-labelled line (`A1:`) is split at its sentences and read by the
///   free-text figure parser ([parseFreeTextFigureEntry]); what it cannot
///   read stays a custom figure. Lines before the first label (Dance
///   Organiser's heading of format and tunes, a set-up) go to the notes.
/// - `Footer` → notes.
/// - `Barnes` → an English dance's Barnes reference; another form's goes to
///   the notes. `Tempo` (a metronome marking) → an English dance's tempo when
///   it is a whole number from 30 to 300; any other value, or another form's,
///   goes to the notes as "Tempo: N". `Timing` (minutes the dance takes) goes
///   to the notes.
/// - `Called` is not imported; the other flag columns are not read.
///
/// [newId] mints link ids (tests pass a deterministic one).
DanceOrganiserDanceMapping mapDanceOrganiserDance(
  Map<String, Object?> row, {
  String Function()? newId,
}) {
  final issues = <ImportIssue>[];
  final rawTitle = _text(row['Title'], kDanceOrganiserMaxTextLength);
  if (rawTitle.isEmpty) {
    throw const FormatException('a Dance Organiser dance has no title');
  }
  final title = frontTrailingArticle(rawTitle);
  final format = _text(row['Format'], kDanceOrganiserMaxTextLength);
  final style = _text(row['Style'], kDanceOrganiserMaxTextLength);

  final decided = danceOrganiserFormOf(format: format, style: style);
  final form = decided ?? DanceForm.contra;
  final notes = <String>[];
  if (decided == null) {
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: DanceOrganiserIssueCodes.formUndecided,
        message:
            'Style "$style" with Format "$format" names no form; drafted as a '
            'contra with both kept in the notes.',
      ),
    );
    notes.add(
      [
        if (style.isNotEmpty) 'Style: $style',
        if (format.isNotEmpty) 'Format: $format',
      ].join('\n'),
    );
  }
  final formation = danceOrganiserFormationOf(format, form, issues);

  final meter = _text(row['Rhythm'], kDanceOrganiserMaxTextLength);
  final key = _text(row['KeySig'], kDanceOrganiserMaxTextLength);
  final tunes = [
    for (final line in _memo(row['Music']).split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];

  // Instructions → figures, with the unlabelled heading lines as notes.
  final instructions = _instructionsText(row['Instructions']);
  if (!instructions.complete) {
    issues.add(
      const ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: DanceOrganiserIssueCodes.instructionsIncomplete,
        message: 'The instructions could not be read in full.',
      ),
    );
  }
  // A trail buddy reads by the formation the file states, not the one
  // assumed for a dance whose Format is empty (#2907).
  final read = withDanceFormation(
    format.trim().isEmpty ? null : formation.shape,
    () => _readInstructions(instructions.text, form, formation, meter),
  );
  if (read.preamble.isNotEmpty) notes.add(read.preamble.join('\n'));

  // Notes: URLs become links, the rest stays a note.
  final mintLinkId = newId ?? uuidV4;
  final noteText = _memo(row['Notes']);
  final links = <DanceLink>[];
  final linked = <String>{};
  final keptNote = noteText.replaceAllMapped(_noteLink, (m) {
    // A bare address ends where the sentence's punctuation starts: that
    // stays in the note.
    final (address, trailing) = m.group(1) != null
        ? (m.group(1)!, '')
        : _splitTrailingPunctuation(m.group(2)!);
    final url = ccLinkUrl(address);
    if (url == null) return m.group(0)!;
    if (linked.add(url)) {
      links.add(DanceLink(id: mintLinkId(), kind: LinkKind.source, url: url));
    }
    return trailing;
  }).trim();
  if (keptNote.isNotEmpty) notes.add(keptNote);

  final footer = _memo(row['Footer']);
  if (footer.isNotEmpty) notes.add(footer);

  final barnes = _text(row['Barnes'], kDanceOrganiserMaxTextLength);
  final keepsBarnes = formHasBarnesReference(form);
  if (barnes.isNotEmpty && !keepsBarnes) notes.add('Barnes: $barnes');
  // An English dance's tempo, when the column holds a whole number in
  // range (`danceTempoFromImport`); anything else goes to the notes as it
  // did before the field existed (#2969), so nothing the file states is lost.
  final rawTempo = row['Tempo'];
  final tempo = formHasTempo(form)
      ? danceTempoFromImport(_int(rawTempo) ?? rawTempo)
      : null;
  final notedTempo = _int(rawTempo) ?? _intText(rawTempo);
  if (tempo == null && notedTempo != null && notedTempo > 0) {
    notes.add('Tempo: $notedTempo');
  }
  final timing = _text(row['Timing'], kDanceOrganiserMaxTextLength);
  if (timing.isNotEmpty && timing != '0') notes.add('Timing: $timing');

  final level = _int(row['Lvl']) ?? _intText(row['Lvl']);
  final collection = _text(row['Collection'], kDanceOrganiserMaxTextLength);

  final dance = Dance(
    id: 'dance-organiser-draft',
    title: title,
    form: form,
    formation: formation,
    figures: read.figures,
    callingNotes: notes.where((n) => n.trim().isNotEmpty).join('\n\n'),
    meter: meter,
    musicalKey: key,
    barnesReference: keepsBarnes ? barnes : '',
    tempo: tempo,
    tunes: tunes,
    links: links,
    sourceCitations: [
      if (collection.isNotEmpty)
        SourceCitation(
          sourceId: '$kDanceOrganiserSourcePlaceholderPrefix$collection',
        ),
    ],
    customFields: [
      if (level != null && level > 0)
        CustomFieldValue(
          fieldId: kDanceOrganiserLevelPlaceholder,
          value: level,
        ),
    ],
    createdAt: DateTime.utc(1970),
    updatedAt: DateTime.utc(1970),
  );
  return DanceOrganiserDanceMapping(
    dance: dance,
    authorNames: splitAuthorNames([
      _text(row['Author'], kDanceOrganiserMaxTextLength),
    ], issues: issues),
    issues: issues,
    formDecided: decided != null,
  );
}

/// The form a Dance Organiser [style] and [format] decide, or null when they
/// do not: "American" is a contra, or a square when [format] is a square;
/// "Playford" is an English dance. Compared ignoring case and surrounding
/// space. Any other style (Dance Organiser's own "General", "Scottish",
/// "Patter, Phrased"…) decides nothing: it is never guessed.
DanceForm? danceOrganiserFormOf({
  required String format,
  required String style,
}) {
  switch (style.trim().toLowerCase()) {
    case 'american':
      return _isSquare(format.trim().toLowerCase())
          ? DanceForm.square
          : DanceForm.contra;
    case 'playford':
      return DanceForm.ecd;
  }
  return null;
}

bool _isSquare(String lower) => lower == 'square' || lower == 'squares';

/// The formation a Dance Organiser [format] names for a dance of [form]. A
/// format this app has no shape for, or one [form] does not offer, is kept
/// as an `other` formation's detail, with a
/// [DanceOrganiserIssueCodes.unmappedFormation] issue.
Formation danceOrganiserFormationOf(
  String format,
  DanceForm form,
  List<ImportIssue> issues,
) {
  final lower = format.trim().toLowerCase().replaceAll(_spaces, ' ');
  if (lower.isEmpty) return Formation(offeredFormationShapes(form).first);
  // An English "Longways duple" is a duple minor. The format says nothing of
  // improper, and an English dance records that apart from the shape, so it
  // is not read in from contra's duple improper.
  if (form == DanceForm.ecd &&
      lower.contains('duple') &&
      !lower.contains('improper') &&
      !lower.contains('becket')) {
    return const Formation(FormationShape.dupleMinor);
  }
  final contra = _contraFormationOf(lower);
  Formation? result;
  if (contra != null) {
    result = switch (form) {
      DanceForm.contra => contra,
      DanceForm.ecd => ecdFormationFromContra(contra),
      DanceForm.square => null,
    };
  }
  result ??= switch ((form, lower)) {
    (DanceForm.ecd, _) => _ecdOnlyFormationOf(lower),
    (DanceForm.square, final l) when _isSquare(l) => const Formation(
      FormationShape.square,
    ),
    (DanceForm.square || DanceForm.ecd, 'circle') => const Formation(
      FormationShape.circle,
    ),
    _ => null,
  };
  if (result != null && offeredFormationShapes(form).contains(result.shape)) {
    return result;
  }
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.info,
      code: DanceOrganiserIssueCodes.unmappedFormation,
      message: 'Format "$format" is kept as the formation\'s detail.',
    ),
  );
  return Formation(FormationShape.other, detail: format.trim());
}

/// The contra shape a format names, or null.
Formation? _contraFormationOf(String lower) {
  if (lower.contains('becket')) {
    return Formation(
      lower.contains('ccw') || lower.contains('counter')
          ? FormationShape.becketCcw
          : FormationShape.becketCw,
    );
  }
  final set = classifyFormationSetName(lower);
  if (set != null) {
    return Formation(set.shape, detail: set.qualifier);
  }
  if (lower.contains('triple')) {
    return const Formation(FormationShape.tripleMinor);
  }
  if (lower.contains('duple')) {
    if (lower.contains('improper')) {
      return const Formation(FormationShape.dupleImproper);
    }
    if (lower.contains('proper')) {
      return const Formation(FormationShape.dupleProper);
    }
    // Dance Organiser's "Longways duple" says no more; an American contra in
    // one is a duple improper, the shape a new contra starts on.
    return const Formation(FormationShape.dupleImproper);
  }
  if (lower.contains('sicilian')) {
    return const Formation(FormationShape.sicilianCircle);
  }
  if (lower == 'circle mixer' || lower == 'mixer') {
    return const Formation(FormationShape.circleMixer);
  }
  if (lower == 'scatter mixer') {
    return const Formation(FormationShape.scatterMixer);
  }
  if (lower == '3 facing 3' || lower == 'three facing three') {
    return const Formation(FormationShape.threeFaceThree);
  }
  if (lower == '4 facing 4' || lower == 'four facing four') {
    return const Formation(FormationShape.fourFaceFour);
  }
  if (lower == 'longways' || lower == 'longways for as many as will') {
    return const Formation(FormationShape.longways);
  }
  if (_couples.firstMatch(lower) case final m?) {
    return switch (int.parse(m.group(1)!)) {
      3 => const Formation(FormationShape.triplet),
      4 => const Formation(FormationShape.quadruplet),
      _ => null,
    };
  }
  return null;
}

/// The English shapes a format names that contra has none for, or null.
Formation? _ecdOnlyFormationOf(String lower) {
  if (_couples.firstMatch(lower) case final m?) {
    return switch (int.parse(m.group(1)!)) {
      2 => const Formation(FormationShape.twoCoupleSet),
      3 => const Formation(FormationShape.threeCoupleLongways),
      4 => const Formation(FormationShape.fourCoupleLongways),
      5 => const Formation(FormationShape.fiveCoupleLongways),
      6 => const Formation(FormationShape.sixCoupleLongways),
      _ => null,
    };
  }
  if (_isSquare(lower)) return const Formation(FormationShape.square);
  return null;
}

/// "3 Couples", "4 couple", "2 Couples longways".
final RegExp _couples = RegExp(r'^([2-6]) couples?\b');

final RegExp _spaces = RegExp(r'\s+');

/// A URL in the Notes: Dance Organiser's `Link="…"` form, or a bare http(s)
/// address (which ends at whitespace, as Dance Organiser reads one).
final RegExp _noteLink = RegExp(
  r'''Link="([^"\r\n]*)"|(https?://[^\s"]+)''',
  caseSensitive: false,
);

/// [url] split into the address and the sentence punctuation after it: a
/// trailing `.`, `,`, `;`, `:`, `!`, `?`, `'`, `]`, or a `)` the address did
/// not open.
(String, String) _splitTrailingPunctuation(String url) {
  var end = url.length;
  while (end > 0) {
    final c = url[end - 1];
    if ('.,;:!?\']'.contains(c)) {
      end--;
    } else if (c == ')' &&
        '('.allMatches(url.substring(0, end)).length <
            ')'.allMatches(url.substring(0, end)).length) {
      end--;
    } else {
      break;
    }
  }
  return (url.substring(0, end), url.substring(end));
}

/// A phrase label at a line's start: `A1`, `B2`, Dance Organiser's `A1/2`
/// for two phrases, then `:` (or `.`, `)`) or space, then the line.
final RegExp _phraseLabel = RegExp(
  r'^([A-D][1-4](?:\s*/\s*[1-4])?)(?:\s*[:.)]\s*|\s+)(\S.*)$',
);

/// A sentence end inside a phrase line: Dance Organiser's instructions end
/// each four- or eight-bar phrase with a full stop.
final RegExp _sentenceEnd = RegExp(r'(?<=\.)\s+(?=\S)');

({List<Figure> figures, List<String> preamble}) _readInstructions(
  String text,
  DanceForm form,
  Formation formation,
  String meter,
) {
  final figures = <Figure>[];
  final preamble = <String>[];
  var labelled = false;
  final taxonomy = shippedTaxonomies.forForm(form);
  // An English dance's bar ranges count in its meter only when it is one
  // (`3/4`); Dance Organiser's Rhythm is usually a tune type ("Reel").
  final ecdMeter = RegExp(r'^\d+/\d+$').hasMatch(meter.trim())
      ? meter.trim()
      : null;
  for (final raw in text.split('\n')) {
    final line = sanitizeImportedText(
      raw.replaceAll('\t', ' ').replaceAll('\u00A0', ' '),
      allowLineBreaks: false,
    ).trim();
    if (line.isEmpty) continue;
    final match = _phraseLabel.firstMatch(line);
    if (match == null && !labelled) {
      preamble.add(line);
      continue;
    }
    labelled = true;
    final body = match == null ? line : match.group(2)!;
    for (final sentence in body.split(_sentenceEnd)) {
      final clause = sentence.trim();
      if (clause.isEmpty) continue;
      // As typed entry reads a line of a dance of [form], another form's
      // figures included (ADR-010 §4.4).
      // Not as a Caller's Box balance-wave line (#3023): this import has no
      // figure-before-it check, and no ruling reads that wording here.
      final parsed = withoutWaveBalanceReading(
        () => parseFreeTextFigureEntry(
          _withoutFinalStop(clause),
          taxonomy: taxonomy,
          danceForm: form,
          formationShape: formation.shape,
          formationDetail: formation.detail,
          meter: ecdMeter,
        ),
      );
      final read = parsed.isNotEmpty
          ? parsed
          : [customFigure(clause, origin: CustomOrigin.importGap)];
      if (form == DanceForm.contra) {
        // A line that only says which way the dancers face joins the figure
        // before it, as from every other import.
        final facing = readContraFacingLine(_withoutFinalStop(clause), read);
        addContraLine(figures, facing == null ? read : [facing]);
      } else {
        figures.addAll(read);
      }
    }
  }
  return (figures: figures, preamble: preamble);
}

/// [clause] without the full stop that ends Dance Organiser's phrases, so
/// the parser reads `Circle left ¾` rather than `Circle left ¾.`.
String _withoutFinalStop(String clause) =>
    clause.endsWith('.') && !clause.endsWith('..')
    ? clause.substring(0, clause.length - 1).trimRight()
    : clause;

RtfText _instructionsText(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    return const RtfText('', complete: true);
  }
  if (looksLikeRtf(value)) return rtfToPlainText(value);
  // Plain text (a hand-edited database): bounded like the RTF reader's output.
  final limit = const RtfTextLimits().maxOutputLength;
  return value.length <= limit
      ? RtfText(
          value.replaceAll('\r\n', '\n').replaceAll('\r', '\n'),
          complete: true,
        )
      : RtfText(value.substring(0, limit), complete: false);
}

String _text(Object? value, int max) {
  // A yes/no cell where text is expected holds no text to keep.
  if (value == null || value is bool) return '';
  final s = sanitizeImportedText(
    value is String ? value : '$value',
    allowLineBreaks: false,
  ).trim();
  return s.length <= max ? s : s.substring(0, max).trim();
}

String _memo(Object? value) {
  if (value is! String) return '';
  final s = sanitizeImportedText(
    value.replaceAll('\r\n', '\n').replaceAll('\r', '\n'),
  ).trim();
  return s.length <= kDanceOrganiserMaxMemoLength
      ? s
      : s.substring(0, kDanceOrganiserMaxMemoLength).trim();
}

int? _int(Object? value) => switch (value) {
  final int i => i,
  final double d when d.isFinite && d == d.roundToDouble() => d.toInt(),
  final BigInt b when b.isValidInt => b.toInt(),
  _ => null,
};

int? _intText(Object? value) =>
    value is String ? int.tryParse(value.trim()) : null;

/// The [SourceAdapter] for a Dance Organiser database (#2806).
///
/// ## Input
/// The file's bytes on `ImportRequest.options['bytes']`, read by the
/// injected [DanceOrganiserDatabaseReader] (the app's runs `mdb_reader` on a
/// background isolate).
///
/// ## Identity and provenance
/// None. A Dance Organiser dance has no id of its own beyond its Format,
/// Style and Title, and every user's file starts with Hume's shipped
/// repertoire, so the import follows the spreadsheet import (#2329): the
/// dances are the caller's own and record no provenance
/// ([RawRecord.recordsProvenance] false), and dedupe is by title and author.
class DanceOrganiserAdapter implements SourceAdapter, BatchWarningSource {
  DanceOrganiserAdapter({required this.reader});

  /// Reads the file's tables (the app's runs `mdb_reader` on a background
  /// isolate; tests pass rows).
  final DanceOrganiserDatabaseReader reader;

  /// [RawRecord.contentType] of this adapter's records, by which the review
  /// recognises them ([danceOrganiserFactsOf]).
  static const String contentType = 'application/x-dance-organiser-dance+json';

  /// Most dances read from one file. Hume's shipped repertoire is about
  /// 3,000; a file past this is refused as too large.
  static const int maxDances = 50000;

  DanceOrganiserDatabase? _discovered;

  /// The database [discover] last read, or null before one has run or after
  /// one failed. #2807 reads its events from it.
  DanceOrganiserDatabase? get discoveredDatabase => _discovered;

  @override
  ProvenanceSource get source => ProvenanceSource.manual;

  List<ImportIssue> _batchWarnings = const [];

  /// Warnings about the file's events from the last [discover] (#2807):
  /// some left out past the cap, or the table unreadable. Shown above the
  /// review; the dances are read either way.
  @override
  List<ImportIssue> get batchWarnings => _batchWarnings;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    _discovered = null;
    _batchWarnings = const [];
    final bytes = request.options['bytes'];
    if (bytes is! Uint8List || bytes.isEmpty) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.emptyFile,
        message: 'No Dance Organiser database was provided.',
      );
    }
    final DanceOrganiserDatabase database;
    try {
      database = await reader(bytes);
    } on DanceOrganiserReadException catch (e) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: switch (e.failure) {
          DanceOrganiserReadFailure.notAccessDatabase =>
            ImportErrorCode.notAccessDatabase,
          DanceOrganiserReadFailure.encrypted =>
            ImportErrorCode.encryptedDatabase,
          DanceOrganiserReadFailure.noDancesTable =>
            ImportErrorCode.notDanceOrganiserDatabase,
          DanceOrganiserReadFailure.tooLarge => ImportErrorCode.fileTooLarge,
        },
        message: 'The file is not a readable Dance Organiser database: $e',
      );
    }
    if (database.dances.length > maxDances) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.fileTooLarge,
        message: 'That file is too large to import.',
      );
    }
    _discovered = database;
    _batchWarnings = [
      if (database.eventsLeftOut > 0)
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: DanceOrganiserIssueCodes.eventsSkipped,
          message: '${database.eventsLeftOut} events were left out.',
        ),
      if (database.eventsUnreadable)
        const ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: DanceOrganiserIssueCodes.eventsUnreadable,
          message: 'The Events table could not be read.',
        ),
    ];
    return [
      for (final (i, row) in database.dances.indexed)
        DiscoveredRecord(
          source: source,
          label: _text(row['Title'], kDanceOrganiserMaxTextLength).isEmpty
              ? null
              : frontTrailingArticle(
                  _text(row['Title'], kDanceOrganiserMaxTextLength),
                ),
          locator: {'row': i},
        ),
    ];
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    final index = record.locator['row'];
    final database = _discovered;
    if (database == null ||
        index is! int ||
        index < 0 ||
        index >= database.dances.length) {
      throw fetchError(source, 'Record locator is stale; re-run discover.');
    }
    final row = database.dances[index];
    return RawRecord(
      source: source,
      payload: jsonEncode({
        'row': {
          for (final column in kDanceOrganiserDanceColumns)
            if (row.containsKey(column)) column: _jsonSafe(row[column]),
        },
        'facts': DanceOrganiserRowFacts.ofRow(row).toJson(),
      }),
      contentType: contentType,
      recordsProvenance: false,
    );
  }

  @override
  StructuredDraft parse(RawRecord raw) {
    final Map<String, Object?> row;
    try {
      final decoded = jsonDecode(raw.payload);
      if (decoded is! Map || decoded['row'] is! Map) {
        throw parseError(source, 'Payload is not a Dance Organiser dance.');
      }
      row = (decoded['row'] as Map).map((k, v) => MapEntry('$k', v));
    } on FormatException {
      throw parseError(source, 'Payload is not valid Dance Organiser JSON.');
    }
    final DanceOrganiserDanceMapping mapping;
    try {
      mapping = mapDanceOrganiserDance(row);
    } on FormatException catch (e) {
      throw parseError(source, e.message);
    }
    return StructuredDraft(
      dance: mapping.dance,
      raw: raw,
      issues: mapping.issues,
      authorNames: mapping.authorNames,
    );
  }
}

Object? _jsonSafe(Object? value) => switch (value) {
  null || String() || int() || bool() => value,
  final double d => d.isFinite ? d : null,
  final DateTime d => d.toIso8601String(),
  final BigInt b => b.isValidInt ? b.toInt() : b.toString(),
  _ => '$value',
};
