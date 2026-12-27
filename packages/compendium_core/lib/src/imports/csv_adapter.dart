/// The spreadsheet (CSV) import source (#2329): one dance per row, read
/// through a column mapping the caller chose.
library;

import 'package:meta/meta.dart';

import '../csv/csv_name_list.dart';
import '../csv/csv_reader.dart';
import '../csv/csv_writer.dart' show guardCsvFormula;
import '../dialect/canonicalize.dart' show canonicalizeText;
import '../dialect/dialect.dart' show Dialect;
import '../dialect/dialects_by_form.dart';
import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/figure_line.dart';
import '../model/formation.dart';
import '../model/partial_date.dart';
import '../model/phrase_structure.dart' show PhraseStructure;
import '../model/bar_timing.dart' show BarTiming;
import '../model/step_marks.dart';
import '../model/tune_place.dart' show withNeededPhraseLabels;
import '../taxonomy/figure_counterparts.dart';
import '../taxonomy/taxonomy.dart' show Taxonomy;
import '../taxonomy/taxonomy_registry.dart' show TaxonomyRegistry;
import '../storage/shareable_text.dart' show normalizeShareableText;
import '../taxonomy/param_types.dart' show ParamKind, ParamSpec;
import 'author_tokenizer.dart';
import 'borrowed_figure_reading.dart';
import 'callersbox_adapter.dart' show addContraLine;
import 'callersbox_figure_dialect.dart'
    show isTcbFacingStatement, splitTopLevel;
import 'ecd_bars.dart'
    show ecdBeatsPerBar, ecdMeterForBars, ecdPhraseStructureFor;
import 'ecd_figure_parser.dart' show ecdRingDancers, readEcdLineFigures;
import 'ecd_formation.dart' show ecdFormationFromContra;
import 'figure_front_end_fan_out.dart';
import 'figure_line_text.dart'
    show opensFigureLine, opensHeading, readFigureLineText, readStepMarks;
import 'figure_text_scrub.dart' show scrubFigureText;
import 'free_text_entry.dart' show maxFreeTextEntryLength, readTypedSquareCall;
import 'phrase_label_text.dart';
import 'raw_record.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';
import 'while_container.dart' show withUnreadWhileWhole;

/// What one spreadsheet column is read as.
enum CsvColumnTarget {
  /// The column is left out.
  ignore,
  title,
  authors,

  /// When the dance was composed, as the export writes a date: `1951`,
  /// `1951-03` or `1951-03-14`.
  composed,

  /// The people who interpreted the dance, read as [authors] are.
  interpreters,

  /// When the dance was interpreted, written as [composed] is.
  interpreted,
  form,
  formation,
  progression,
  level,

  /// Whether the dance is a mixed-level dance: a yes or no cell.
  mixedLevel,
  status,
  mixer,

  /// The star rating, a whole number from 1 to 5.
  rating,
  tags,
  tunes,
  meter,
  key,

  /// An English dance's Barnes reference (`formHasBarnesReference`).
  barnesReference,

  /// An English dance's tempo (`formHasTempo`): a cell of digits only, from
  /// 30 to 300 beats per minute (`danceTempoFromImport`).
  tempo,

  /// An English dance's stated beats per bar (`formHasBeatsPerBar`, #2970):
  /// a cell of digits only, from 1 to 12 (`danceBeatsPerBarFromImport`).
  beatsPerBar,
  hook,
  callingNotes,
  walkthrough,

  /// One cell of figures: one figure per line, or `;`-separated parts when
  /// the cell has no line breaks.
  figures,

  /// One phrase's figures (`A1`, `A2`, `B1`, `B2`…), in
  /// [CsvColumnMapping.phrase] order.
  figurePhrase,

  /// An existing custom field, [CsvColumnMapping.customFieldId].
  customField,

  /// A custom field the commit creates, named [CsvColumnMapping.newFieldLabel]
  /// and typed [CsvColumnMapping.newFieldType].
  newCustomField,
}

/// How one column is read. Use the named constructors.
@immutable
class CsvColumnMapping {
  const CsvColumnMapping(this.target)
    : phrase = null,
      customFieldId = null,
      newFieldLabel = null,
      newFieldType = null,
      labelled = false;

  /// Calling notes that keep the column's header in front of each value
  /// (`Music: Reel`), so a value from a text file's label that no field takes
  /// still says what it was (#2330).
  const CsvColumnMapping._labelledNotes()
    : target = CsvColumnTarget.callingNotes,
      phrase = null,
      customFieldId = null,
      newFieldLabel = null,
      newFieldType = null,
      labelled = true;

  const CsvColumnMapping.phrase(String this.phrase)
    : target = CsvColumnTarget.figurePhrase,
      customFieldId = null,
      newFieldLabel = null,
      newFieldType = null,
      labelled = false;

  const CsvColumnMapping.customField(String this.customFieldId)
    : target = CsvColumnTarget.customField,
      phrase = null,
      newFieldLabel = null,
      newFieldType = null,
      labelled = false;

  const CsvColumnMapping.newCustomField(
    String this.newFieldLabel,
    CustomFieldType this.newFieldType,
  ) : target = CsvColumnTarget.newCustomField,
      phrase = null,
      customFieldId = null,
      labelled = false;

  static const ignore = CsvColumnMapping(CsvColumnTarget.ignore);

  /// See [CsvColumnMapping._labelledNotes].
  static const labelledNotes = CsvColumnMapping._labelledNotes();

  final CsvColumnTarget target;
  final String? phrase;
  final String? customFieldId;
  final String? newFieldLabel;
  final CustomFieldType? newFieldType;

  /// For [CsvColumnTarget.callingNotes]: each value is kept as
  /// `Header: value`.
  final bool labelled;

  @override
  bool operator ==(Object other) =>
      other is CsvColumnMapping &&
      other.target == target &&
      other.phrase == phrase &&
      other.customFieldId == customFieldId &&
      other.newFieldLabel == newFieldLabel &&
      other.newFieldType == newFieldType &&
      other.labelled == labelled;

  @override
  int get hashCode => Object.hash(
    target,
    phrase,
    customFieldId,
    newFieldLabel,
    newFieldType,
    labelled,
  );
}

/// The words a cell may use for each closed field, folded by [csvFold]: the
/// app fills these from its labels in the UI language and in English, so a
/// sheet in either language reads. Core knows only the enum names.
@immutable
class CsvValueVocabulary {
  const CsvValueVocabulary({
    this.forms = const {},
    this.formations = const {},
    this.improperFormations = const {},
    this.progressions = const {},
    this.statuses = const {},
    this.yes = const {},
    this.no = const {},
    this.beatWords = const {},
    this.barWords = const {},
    this.notCountedEndings = const {},
    this.levels = const {},
    this.dialects,
    this.ecdSetWords,
  });

  final Map<String, DanceForm> forms;
  final Map<String, FormationShape> formations;

  /// Reads the words this app's export writes in an English formation's detail
  /// for what its set states beyond its shape, such as `8 couples` (ADR-009
  /// §8.4), back into its fields; any other formation comes back as it is. Null
  /// leaves the words in the detail.
  final Formation Function(Formation formation)? ecdSetWords;

  /// Formation names with the improper flag an English dance can carry
  /// (`Longways improper`), read as that shape with the flag set.
  final Map<String, FormationShape> improperFormations;
  final Map<String, Progression> progressions;
  final Map<String, DanceStatus> statuses;
  final Set<String> yes;
  final Set<String> no;

  /// The words a figure line's trailing count uses for beats, folded
  /// (`beats`, `schläge`…), so this app's own export in any language reads
  /// back: `(16 beats)`.
  final Set<String> beatWords;

  /// What a count left out of the dance's total ends with, folded: `, not
  /// counted` in `(16 beats, not counted)` ([readStepMarks]).
  final Set<String> notCountedEndings;

  /// The dialect each form's figures are worded in, as this app's export
  /// writes them in the importing caller's active dialect. A figure line that
  /// does not read in full as written is read again with that dialect's role
  /// words ([canonicalizeText]): `follows chain` in a Leads/Follows export is
  /// a `role2s` chain. So is a side of a contra line's meanwhile. Null reads
  /// lines as written only.
  final DialectsByForm? dialects;

  /// The words the same count uses for bars (an English dance's export),
  /// folded. A count in bars is read off the line and set in beats by the
  /// beats per bar the row's Beats per bar cell states, else the single meter
  /// its Meter cell states (English rows only); otherwise it is left to the
  /// figure's default.
  final Set<String> barWords;

  /// The caller's configured difficulty levels, by folded name (their own
  /// label and the built-in name in each language) → level id.
  final Map<String, String> levels;
}

/// Everything the caller chose in the map-columns step, carried on
/// [ImportRequest.options] under [CsvAdapter.mappingOption].
@immutable
class CsvImportMapping {
  CsvImportMapping({
    required this.separator,
    required this.hasHeader,
    required List<CsvColumnMapping> columns,
    this.vocabulary = const CsvValueVocabulary(),
    Map<String, CustomFieldDef> existingFields = const {},
    this.defaultForm,
  }) : columns = List.unmodifiable(columns),
       existingFields = Map.unmodifiable(existingFields);

  final String separator;
  final bool hasHeader;

  /// The type of a row whose Type is empty or unread: the caller's answer in
  /// the mapping step. A formation only an English dance has (a shape only it
  /// is offered, or one stated improper) makes the row English instead, and a
  /// form that can't hold the row's shape gives way to contra, except English,
  /// which reads a contra shape as its own. Null leaves such a row a contra
  /// unless its formation makes it English.
  final DanceForm? defaultForm;

  /// One entry per column, in order; a column past the end is ignored.
  final List<CsvColumnMapping> columns;
  final CsvValueVocabulary vocabulary;

  /// The caller's custom fields, by id, so a value can be typed.
  final Map<String, CustomFieldDef> existingFields;
}

/// Prefix of the placeholder tag id a draft carries for a tag named in the
/// sheet; [CsvImporter] resolves or creates the tag at commit and rewrites it,
/// as `kCcUserFieldIdPrefix` does for Caller's Companion user fields. A
/// placeholder that reaches the repository is refused, so a path that skips
/// the importer fails closed.
const String kCsvTagPlaceholderPrefix = 'csv-tag:';

/// Prefix of the placeholder field id a draft carries for a value of a
/// [CsvColumnTarget.newCustomField] column; the suffix is the column index.
const String kCsvNewFieldPlaceholderPrefix = 'csv-field:';

/// Issue code: a value that did not fit its field was kept in the calling
/// notes (#2329: "never dropped").
const String kCsvValueKeptInNotes = 'csv_value_kept_in_notes';

/// Issue code (info): a formation cell said `Becket` with no direction, so it
/// was read as Becket (CW), as the other importers read it.
const String kCsvBecketAssumedClockwise = 'csv_becket_assumed_cw';

/// [value] folded for matching a cell against a vocabulary: trimmed, lower
/// case, inner whitespace collapsed.
String csvFold(String value) =>
    value.trim().toLowerCase().replaceAll(_whitespace, ' ');

final RegExp _whitespace = RegExp(r'\s+');

/// A cell RFC 4180 must quote.
final RegExp _needsQuotes = RegExp('[",\r\n]');

/// Between tunes in a tunes cell, besides a comma: a line break or a
/// semicolon. Only the comma can be escaped (`\,`), as the export writes it.
const Set<String> _tuneSeparators = {'\n', ';'};

/// A line break of any style.
final RegExp _lineBreak = RegExp(r'\r\n|\r|\n');

/// A phrase label as the export writes one: the label and exactly two spaces.
final RegExp _exportLabel = RegExp(r'^\s*(?:[A-Za-z][0-9]{1,2}|[ABC]) {2}\S');

/// [cell]'s `;`-parts, outside brackets ([splitTopLevel]), so a hey's
/// `(PR;WL;NR;ML)` stays whole; at every `;` when a bracket is left open,
/// which would otherwise hide the rest of the cell in one part.
List<String> _cellParts(String cell) {
  var depth = 0;
  for (final c in cell.split('')) {
    if (c == '(' || c == '[') depth++;
    if ((c == ')' || c == ']') && depth > 0) depth--;
  }
  return depth == 0 ? splitTopLevel(cell, ';') : cell.split(';');
}

/// A leading beat count in brackets, as Caller's Companion writes one: `(8)`.
final RegExp _leadingBeats = RegExp(r'^\(\s*(\d{1,4})\s*\)\s*');

/// The existing field a new-field [column] will reuse at commit, as
/// [CsvImporter] matches one: the first of the same type and folded label.
CustomFieldDef? _existingFieldNamed(
  CsvImportMapping mapping,
  CsvColumnMapping column,
) {
  final label = csvFold(column.newFieldLabel!);
  return mapping.existingFields.values
      .where((f) => f.type == column.newFieldType && csvFold(f.label) == label)
      .firstOrNull;
}

/// A trailing count as this app's own export writes one, in any language and
/// with or without the progression mark: `(16 beats)`, `(16 Schläge) ¶`,
/// `(1½ bars)`. The count is group 1 (a half only for bars); the
/// unit is group 2; [CsvValueVocabulary.beatWords] says which units are beats.
final RegExp _trailingCount = RegExp(
  r'\s*\((\d{1,4}½?|½)\s*([^()\d½]{1,20})\)\s*(¶)?\s*$',
);

/// Reads a CSV the caller saved from a spreadsheet, one dance per row, through
/// the [CsvImportMapping] on the request (#2329).
///
/// A dance from the caller's own file records **no provenance**, as for a
/// hand-typed dance (maintainer decision on #2329): every [RawRecord] it makes
/// has [RawRecord.recordsProvenance] `false` and no external id, so dedupe uses
/// the fuzzy title-and-author tier only. [source] is an in-memory label only;
/// no provenance value is added for it.
///
/// Figures go through the shared fan-out ([parseFigureLinesFanOut]); a line it
/// cannot read becomes an unrecognized figure with its text. Authors go
/// through [splitAuthorNames]. A value that does not fit its field (an unknown
/// formation, text in a number field) is kept in the calling notes with a
/// [kCsvValueKeptInNotes] issue, never dropped.
class CsvAdapter implements SourceAdapter {
  CsvAdapter();

  /// The [ImportRequest.options] key that carries the [CsvImportMapping].
  static const String mappingOption = 'csvMapping';

  CsvImportMapping? _mapping;
  List<String> _header = const [];

  @override
  ProvenanceSource get source => ProvenanceSource.manual;

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    final mapping = request.options[mappingOption];
    if (mapping is! CsvImportMapping) {
      throw ArgumentError('a CSV import needs a column mapping');
    }
    _mapping = mapping;
    final rows = readCsv(request.payload ?? '', separator: mapping.separator);
    _header = mapping.hasHeader && rows.isNotEmpty ? rows.first : const [];
    final body = mapping.hasHeader ? rows.skip(1) : rows;
    final titleColumn = mapping.columns.indexWhere(
      (c) => c.target == CsvColumnTarget.title,
    );
    final records = <DiscoveredRecord>[];
    var rowNumber = mapping.hasHeader ? 1 : 0;
    for (final row in body) {
      rowNumber++;
      if (row.every((cell) => cell.trim().isEmpty)) continue;
      records.add(
        DiscoveredRecord(
          source: source,
          label: titleColumn >= 0 && titleColumn < row.length
              ? row[titleColumn].trim()
              : null,
          locator: {'row': rowNumber, 'cells': row},
        ),
      );
    }
    return records;
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    final cells = (record.locator['cells']! as List).cast<String>();
    return RawRecord(
      source: source,
      payload: encodeCsvRowForRecord(cells),
      contentType: 'text/csv',
      sourceVersion: 'row ${record.locator['row']}',
      recordsProvenance: false,
    );
  }

  @override
  StructuredDraft parse(RawRecord raw) {
    final mapping = _mapping;
    if (mapping == null) {
      throw StateError('parse before discover');
    }
    final cells = readCsv(raw.payload).firstOrNull ?? const <String>[];
    return csvRowToDraft(cells, mapping, raw: raw, header: _header);
  }
}

/// One row as the RFC 4180 text a [RawRecord] carries.
@visibleForTesting
String encodeCsvRowForRecord(List<String> cells) => [
  for (final cell in cells)
    cell.contains(_needsQuotes) ? '"${cell.replaceAll('"', '""')}"' : cell,
].join(',');

/// The draft for one row's [cells] read through [mapping]. [header] names the
/// columns in the notes a value that did not fit is kept under.
///
/// [counterparts] is the shipped counterparts ([shippedCounterparts]) unless
/// a test gives others: which forms lend to the row's dance, in what order,
/// and which of their figures it shadows.
StructuredDraft csvRowToDraft(
  List<String> cells,
  CsvImportMapping mapping, {
  required RawRecord raw,
  List<String> header = const [],
  @visibleForTesting FigureCounterparts? counterparts,
}) {
  final vocab = mapping.vocabulary;
  final issues = <ImportIssue>[];
  final keptNotes = <String>[];
  String? title;
  final authors = <String>[];
  final interpreters = <String>[];
  PartialDate? composedOn;
  PartialDate? interpretedOn;
  bool? mixedLevel;
  int? rating;
  // The Barnes reference and its column: a form without one keeps it in the
  // notes, and the form may come from a later column.
  (int, String)? barnes;
  // The tempo likewise, with its column and the cell as written.
  (int, String, int)? tempo;
  // And the stated beats per bar.
  (int, String, int)? beatsPerBar;
  DanceForm? form;
  Formation? formation;
  Progression? progression;
  String? levelId;
  // Single-valued targets a column has already filled: a second column for
  // the same one keeps its value in the notes rather than overwriting.
  final filled = <Object>{};
  DanceStatus? status;
  bool? mixer;
  final tagNames = <String>[];
  final tunes = <String>[];
  var meter = '';
  var key = '';
  var hook = '';
  final notes = <String>[];
  var walkthrough = '';
  final figureLines = <_FigureLine>[];
  final phraseLines = <String, List<_FigureLine>>{};
  final customValues = <CustomFieldValue>[];

  String columnName(int i) => i < header.length && header[i].trim().isNotEmpty
      ? header[i].trim()
      : '#${i + 1}';

  void keep(int i, String value) {
    keptNotes.add('${columnName(i)}: $value');
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: kCsvValueKeptInNotes,
        message: 'column ${i + 1} value did not fit; kept in calling notes',
        // The column number only: the value and the header are the sheet's
        // own text, which an issue's data never carries.
        data: {'column': i + 1},
      ),
    );
  }

  num? number(String value) => parseCsvNumber(value, mapping.separator);

  bool? yesNo(String value) {
    final f = csvFold(value);
    if (vocab.yes.contains(f) ||
        const {'yes', 'true', '1', 'x', 'y'}.contains(f)) {
      return true;
    }
    if (vocab.no.contains(f) || const {'no', 'false', '0', 'n'}.contains(f)) {
      return false;
    }
    return null;
  }

  for (var i = 0; i < cells.length && i < mapping.columns.length; i++) {
    final column = mapping.columns[i];
    final value = unguardCsvFormula(cells[i].trim());
    if (value.isEmpty) continue;
    // A choice cell with nothing visible in it is an empty cell: it fills
    // nothing and is not kept in the notes.
    final choiceCell = switch (column.target) {
      CsvColumnTarget.newCustomField => column.newFieldType,
      CsvColumnTarget.customField =>
        mapping.existingFields[column.customFieldId]?.type,
      _ => null,
    };
    if (choiceCell == CustomFieldType.choice &&
        normalizeShareableText(value).trim().isEmpty) {
      continue;
    }
    final single = switch (column.target) {
      CsvColumnTarget.form ||
      CsvColumnTarget.formation ||
      CsvColumnTarget.progression ||
      CsvColumnTarget.level ||
      CsvColumnTarget.status ||
      CsvColumnTarget.mixer ||
      CsvColumnTarget.meter ||
      CsvColumnTarget.key ||
      CsvColumnTarget.hook ||
      CsvColumnTarget.walkthrough ||
      CsvColumnTarget.composed ||
      CsvColumnTarget.interpreted ||
      CsvColumnTarget.mixedLevel ||
      CsvColumnTarget.rating ||
      CsvColumnTarget.barnesReference ||
      CsvColumnTarget.tempo ||
      CsvColumnTarget.beatsPerBar ||
      CsvColumnTarget.title => column.target,
      CsvColumnTarget.customField => column.customFieldId,
      // A new field is the one commit will give it: an existing field of that
      // name and type, else one shared by every new column of that name and
      // type. Two existing fields stay two, whatever their names.
      CsvColumnTarget.newCustomField =>
        _existingFieldNamed(mapping, column)?.id ??
            (csvFold(column.newFieldLabel!), column.newFieldType!),
      _ => null,
    };
    if (single != null && filled.contains(single)) {
      keep(i, value);
      continue;
    }
    // A value that does not fit (kept in the notes) leaves the field to a
    // later column; only one that is used fills it.
    final keptBefore = keptNotes.length;
    switch (column.target) {
      case CsvColumnTarget.ignore:
        break;
      case CsvColumnTarget.title:
        title ??= value;
      case CsvColumnTarget.authors:
        authors.addAll(
          splitAuthorNames([value], issues: issues, backslashEscapes: true),
        );
      case CsvColumnTarget.interpreters:
        interpreters.addAll(
          splitAuthorNames([value], issues: issues, backslashEscapes: true),
        );
      case CsvColumnTarget.composed:
        final date = _partialDateOf(value);
        if (date == null) {
          keep(i, value);
        } else {
          composedOn = date;
        }
      case CsvColumnTarget.interpreted:
        final date = _partialDateOf(value);
        if (date == null) {
          keep(i, value);
        } else {
          interpretedOn = date;
        }
      case CsvColumnTarget.mixedLevel:
        final b = yesNo(value);
        if (b == null) {
          keep(i, value);
        } else {
          mixedLevel = b;
        }
      case CsvColumnTarget.rating:
        final n = number(value);
        if (n == null || n != n.roundToDouble() || n < 1 || n > 5) {
          keep(i, value);
        } else {
          rating = n.toInt();
        }
      case CsvColumnTarget.barnesReference:
        // One the dance would cut short is kept whole in the notes.
        if (value.length > kMaxBarnesReferenceLength) {
          keep(i, value);
        } else {
          barnes = (i, value);
        }
      case CsvColumnTarget.tempo:
        // Anything but a whole number in range is kept in the notes.
        final bpm = danceTempoFromImport(value);
        if (bpm == null) {
          keep(i, value);
        } else {
          tempo = (i, value, bpm);
        }
      case CsvColumnTarget.beatsPerBar:
        // Likewise: anything but a whole number from 1 to 12 is kept.
        final beats = danceBeatsPerBarFromImport(value);
        if (beats == null) {
          keep(i, value);
        } else {
          beatsPerBar = (i, value, beats);
        }
      case CsvColumnTarget.form:
        final f = csvFormOf(value, vocab);
        if (f == null) {
          keep(i, value);
        } else {
          form = f;
        }
      case CsvColumnTarget.formation:
        final f = _formationOf(value, vocab, issues);
        if (f == null) {
          keep(i, value);
        } else {
          formation = f;
        }
      case CsvColumnTarget.progression:
        final p =
            vocab.progressions[csvFold(value)] ??
            _byName(Progression.values, value);
        if (p == null) {
          keep(i, value);
        } else {
          progression = p;
        }
      case CsvColumnTarget.level:
        final id = vocab.levels[csvFold(value)];
        if (id == null) {
          keep(i, value);
        } else {
          levelId = id;
        }
      case CsvColumnTarget.status:
        final s =
            vocab.statuses[csvFold(value)] ??
            _byName(DanceStatus.values, value);
        if (s == null) {
          keep(i, value);
        } else {
          status = s;
        }
      case CsvColumnTarget.mixer:
        final b = yesNo(value);
        if (b == null) {
          keep(i, value);
        } else {
          mixer = b;
        }
      case CsvColumnTarget.tags:
        tagNames.addAll(splitNameList(value));
      case CsvColumnTarget.tunes:
        tunes.addAll(splitNameList(value, extraSeparators: _tuneSeparators));
      case CsvColumnTarget.meter:
        meter = value;
      case CsvColumnTarget.key:
        key = value;
      case CsvColumnTarget.hook:
        hook = value;
      case CsvColumnTarget.callingNotes:
        notes.add(column.labelled ? '${columnName(i)}: $value' : value);
      case CsvColumnTarget.walkthrough:
        walkthrough = value;
      // A figures cell keeps its first line's indent, against which a note's
      // is measured ([_figureLinesOf]).
      case CsvColumnTarget.figures:
        figureLines.addAll(
          _figureLinesOf(unguardCsvFormula(cells[i].trimRight()), vocab),
        );
      case CsvColumnTarget.figurePhrase:
        // Two columns for one phrase add up rather than overwrite.
        (phraseLines[column.phrase!] ??= []).addAll(
          _figureLinesOf(unguardCsvFormula(cells[i].trimRight()), vocab),
        );
      case CsvColumnTarget.customField:
        final def = mapping.existingFields[column.customFieldId];
        final typed = def == null
            ? null
            : _typedValue(def, value, yesNo, number);
        if (def == null || typed == null) {
          keep(i, value);
        } else {
          customValues.add(CustomFieldValue(fieldId: def.id, value: typed));
        }
      case CsvColumnTarget.newCustomField:
        final type = column.newFieldType!;
        final typed = switch (type) {
          CustomFieldType.number => number(value),
          CustomFieldType.boolean => yesNo(value),
          // A new choice field takes its choices from the values it meets.
          CustomFieldType.text || CustomFieldType.choice => value,
        };
        if (typed == null) {
          keep(i, value);
        } else {
          customValues.add(
            CustomFieldValue(
              fieldId: '$kCsvNewFieldPlaceholderPrefix$i',
              value: typed,
            ),
          );
        }
    }
    if (single != null && keptNotes.length == keptBefore) filled.add(single);
  }

  if (title == null || title.trim().isEmpty) {
    throw const FormatException('a row needs a title');
  }
  // A row that gives no type is English when its formation says so: a shape
  // only an English dance is offered (`Duple minor`, `Two-couple set`), or
  // one stated improper, as only an English dance records it
  // ([formHasImproperFlag]). Otherwise it takes the type the caller chose for
  // such rows where that type can hold its formation, then contra. An English
  // choice holds any: English sheets write `Improper` and `Becket` too, and
  // such a row's formation is read as the English one it names, below. A
  // square holds no Becket or improper formation, so such a row stays contra.
  final shape = formation?.shape;
  final chosen = mapping.defaultForm;
  final danceForm =
      form ??
      (_englishOnly(shape) || (formation?.improper ?? false)
          ? DanceForm.ecd
          : null) ??
      (chosen != null &&
              (chosen == DanceForm.ecd ||
                  shape == null ||
                  offeredFormationShapes(chosen).contains(shape))
          ? chosen
          : null) ??
      DanceForm.contra;
  // A row whose type was not stated but taken as English reads its contra
  // formation as the English one it names, as the other imports read it
  // (`Improper` is a duple minor, improper). A row that states English keeps
  // its shape as written, so the app's own export of an English dance not yet
  // migrated from a contra shape (ADR-006 §12, F5) comes back as it was.
  if (form == null && danceForm == DanceForm.ecd && formation != null) {
    formation = ecdFormationFromContra(formation);
  }
  if (danceForm == DanceForm.ecd && formation != null) {
    formation = vocab.ecdSetWords?.call(formation) ?? formation;
  }
  // Only an English dance keeps a Barnes reference; another form's is kept in
  // the notes rather than dropped by the dance.
  if (barnes case (
    final i,
    final value,
  ) when !formHasBarnesReference(danceForm)) {
    keep(i, value);
    barnes = null;
  }
  if (tempo case (final i, final value, _) when !formHasTempo(danceForm)) {
    keep(i, value);
    tempo = null;
  }
  if (beatsPerBar case (
    final i,
    final value,
    _,
  ) when !formHasBeatsPerBar(danceForm)) {
    keep(i, value);
    beatsPerBar = null;
  }
  final statedBeatsPerBar = beatsPerBar?.$3;

  for (final phrase in phraseLines.keys.toList()..sort()) {
    // Each phrase's column is headed by its label, as a line of its own.
    figureLines
      ..add(_stepLine(phrase))
      ..addAll(phraseLines[phrase]!);
  }
  // A count in bars is read in beats only by a beats per bar the row states
  // (#2970), or else a meter it states, one bar length throughout (an
  // English dance's `3/4`, `6/8`), as the export counted them. The sheet
  // holds no phrase structure, which the export counted the bars by where
  // there is neither, or where its phrases differ in meter, so without one
  // stated here the count is left to the figure's default rather than
  // guessed.
  final stated = ecdBeatsPerBar(meter);
  final timing = danceForm != DanceForm.ecd
      ? null
      : statedBeatsPerBar != null
      ? BarTiming.fixed(statedBeatsPerBar)
      : stated.stated
      ? BarTiming.fixed(stated.beatsPerBar)
      : null;
  // The meter a line's bar range is read by: one naming the stated beats
  // per bar where the row gives one ([ecdMeterForBars]), else the row's.
  final barsMeter = statedBeatsPerBar == null
      ? meter
      : ecdMeterForBars(
          meter,
          PhraseStructure.standard,
          beatsPerBar: statedBeatsPerBar,
        );
  // An English row's lines are read by the ECD grammar, as an English dance
  // reads a typed line, so `partners set` is a set, not a contra custom.
  final english = danceForm == DanceForm.ecd
      ? (
          ringDancers: ecdRingDancers(
            formation?.shape ?? offeredFormationShapes(danceForm).first,
            detail: formation?.detail,
          ),
          meter: barsMeter,
        )
      : null;
  final dialect = vocab.dialects?.forForm(danceForm);
  // [text] as [reader] reads it, as written or in the caller's dialect.
  List<Figure> inDialect(
    String text,
    List<Figure> Function(String text) reader,
  ) {
    final figures = reader(text);
    if (dialect == null || !figures.any((f) => f.isCustom)) return figures;
    // Read again in the caller's dialect, taken only when it reads in full,
    // so a line that read as written never changes.
    final again = reader(canonicalizeText(text, dialect));
    return again.any((f) => f.isCustom) ? figures : again;
  }

  // Whether [_figuresOf] drops the label a line starts with: an English dance's
  // is read off before the line is, and what follows one in brackets is the
  // step's words.
  var labelled = danceForm != DanceForm.ecd;

  // [text] read with the ECD grammar when [english] is given, else contra's.
  List<Figure> readAs(
    String text,
    ({int? ringDancers, String meter})? english,
  ) => inDialect(
    text,
    (text) => _figuresOf(
      text,
      vocab,
      timing: timing,
      english: english,
      labelled: labelled,
    ),
  );

  List<Figure> read(String text) {
    final figures = readAs(text, english);
    // A meanwhile's sides are read in the caller's dialect too (the maintainer,
    // 23 December 2026), which [inDialect] asks only for a line that is text.
    if (danceForm != DanceForm.contra ||
        dialect == null ||
        !leavesLineUnread(figures)) {
      return figures;
    }
    final again = _figuresOf(
      canonicalizeText(text, dialect),
      vocab,
      timing: timing,
      labelled: labelled,
    );
    // A line that reads in full there is one reading, not sides to match: the
    // app words a box circulate and a long wave with a `while` of their own
    // (`balance & box circulate - leads cross while follows loop left`).
    if (!leavesLineUnread(again)) return again;
    // A line that is one text there is one here, in the sheet's words, and not
    // two sides of text (`leads allemande left 1 to place while follows orbit
    // clockwise ½`). One with a `;` keeps its sides here, since a step of it read
    // on its own would no longer be beside the other side (`leads allemande right
    // 3/4; finish in N1 neighbor's place while follows cast right`); it is one
    // text in the end where neither side reads ([unreadWhileWhole]).
    if (!text.contains(';') && again.length == 1 && again.single.isCustom) {
      return _figuresOf(
        text,
        vocab,
        timing: timing,
        unread: true,
        labelled: labelled,
      );
    }
    return _withUnreadSidesOf(figures, again, dialect) ?? figures;
  }

  // A line the dance's own grammar leaves unread is read with a lending
  // form's, and kept as that form's figures when the whole line
  // reads and none is shadowed in this dance (ADR-010 §4.4): a contra row's
  // `siding` is ECD's siding. The lender's reading counts bars and reads the
  // caller's dialect as the row's own does ([timing], [dialect]), as the
  // export writes a borrowed figure: by the row's stated meter, in the
  // dance's dialect. An English line read for a contra row has no ring of
  // dancers to count a circle's places by.
  //
  // A square row's own reading is a square call's name, as every text
  // import reads one ([readSquareDanceLine], ADR-010 §9), and the square
  // lender reads a line the same way: its count read off as the row's own
  // reading reads one ([_figuresOf]), its name in the caller's dialect as
  // well as the canonical one. A square row's line its own reading leaves
  // unread goes to its lenders, contra then English, as in every import.
  final squareRegistry = (counterparts ?? shippedCounterparts).registry;
  List<Figure>? readWith(Taxonomy grammar, String text) =>
      switch (grammar.form) {
        DanceForm.ecd => readAs(text, (ringDancers: null, meter: barsMeter)),
        DanceForm.contra => readAs(text, null),
        // No square grammar yet (ADR-007 §9, phase 3).
        DanceForm.square => _figuresOf(
          text,
          vocab,
          timing: timing,
          squareCall: (dialect: dialect, registry: squareRegistry),
          labelled: labelled,
        ),
      };
  List<Figure> readOrBorrowSides(String text) {
    List<Figure>? reader(Taxonomy grammar) => readWith(grammar, text);
    final figures =
        readSquareDanceLine(danceForm, reader, counterparts: counterparts) ??
        switch (danceForm) {
          DanceForm.contra || DanceForm.ecd => read(text),
          // Of contra's reading only what fits a square dance
          // ([squareDanceOwnFigures]): contra's figures come through the
          // contra lender below, as borrowed figures (the maintainer, 14
          // December 2026, #2903: this importer moves to the common rule
          // with the flip).
          DanceForm.square => squareDanceOwnFigures(
            read(text),
            () => _figuresOf(text, vocab, timing: timing, unread: true).single,
          ),
        };
    if (!leavesLineUnread(figures)) return figures;
    final borrowed = readUnreadLine(
      danceForm,
      line: text,
      counterparts: counterparts,
      reader,
    );
    if (borrowed != null && !isBorrowedFacingLine(danceForm, borrowed)) {
      return borrowed;
    }
    // A square row's sides stay as they were read (ADR-010 §9, "Per-side
    // borrowing in every import").
    if (danceForm != DanceForm.contra) return figures;
    // A contra row's line that is not borrowed whole has each unread side of
    // a meanwhile (`A || B`, `A while B`) read the same way on its own by
    // the dance's lenders ([withBorrowedSides]): as an English line, as
    // written and then in the caller's dialect as the line is ([inDialect]),
    // then as a square call's name. The side's count is the one it holds,
    // which is none where the meanwhile holds the line's; the line's phrase
    // label, count and progression mark were read off before it was split.
    // The row's own grammar has read the line by now, as written and in the
    // caller's dialect ([read]).
    return withBorrowedSides(
      figures,
      (side, beats) => readUnreadLine(
        danceForm,
        line: side,
        counterparts: counterparts,
        (grammar) => switch (grammar.form) {
          DanceForm.ecd => inDialect(
            side,
            (side) => readEcdLineFigures(side, beats: beats, meter: barsMeter),
          ),
          // No square grammar yet (ADR-007 §9, phase 3).
          DanceForm.square => [
            ?readTypedSquareCall(
              side,
              beats: beats,
              dialect: dialect,
              registry: squareRegistry,
            ),
          ],
          // Contra lends a contra row nothing.
          DanceForm.contra => const [],
        },
      ),
    );
  }

  // [read], the reading of [text], with a `while` line neither side of which
  // reads as one text, in the row's words.
  List<Figure> unreadWhileWhole(List<Figure> read, String text) =>
      withUnreadWhileWhole(
        read,
        text,
        () => _figuresOf(
          text,
          vocab,
          timing: timing,
          unread: true,
          labelled: labelled,
        ).single,
        alone: readOrBorrowSides,
      );
  List<Figure> readOrBorrow(String text) =>
      unreadWhileWhole(readOrBorrowSides(text), text);

  // Only an English dance keeps its source's phrase labels (ADR-014 §6), so
  // there they are read off a line before the line is. In another form
  // [_figuresOf] drops them.
  final keepsLabels = danceForm == DanceForm.ecd;

  /// Whether a one-line cell that opens with a mark is a list of figures: a
  /// part after the first is one the app knows.
  bool listsFigures(_FigureLine line) =>
      line.rows != null &&
      (line.parts ?? const <String>[])
          .skip(1)
          .any(
            (part) =>
                !opensFigureLine(part) &&
                readOrBorrow(
                  keepsLabels
                      ? splitEnglishPhraseLabel(part, codesArePhrases: true).$2
                      : part,
                ).any((figure) => !figure.isCustom),
          );

  final entries = [
    for (final line in figureLines)
      if (listsFigures(line))
        ..._partLines(line.parts!)
      else if (keepsLabels)
        ..._atPhraseLabels(line, vocab)
      else
        line,
  ];
  final codesArePhrases = keepsLabels
      ? englishCodesArePhrases([
          for (final entry in entries)
            if (entry.rows case final rows?)
              opensHeading(rows.first) ? null : const []
            else
              entry.parts ?? [entry.text],
        ])
      : const <bool>[];
  final figures = <Figure>[];
  // The label on a line or in a heading that the next step is under.
  String? above;
  for (final (i, line) in entries.indexed) {
    // The phrase label [text] starts with, where the dance keeps labels, and the
    // rest of it.
    (String?, String) labelOf(String text) =>
        !keepsLabels || line.marks.phraseLabel != null
        ? (null, text)
        : splitEnglishPhraseLabel(text, codesArePhrases: codesArePhrases[i]);

    // [read], its first figure with the phrase label [own], or the one it is
    // under.
    List<Figure> under(String? own, List<Figure> read) => keepsLabels
        ? withStepMarksOn(read, uncounted: false, phraseLabel: own ?? above)
        : read;

    List<Figure> step(List<Figure> read) {
      if (read.isNotEmpty) above = null;
      return read;
    }

    List<Figure> readPart(String part) {
      if (phraseLabelAlone(part) case final alone?) {
        above = alone;
        return const [];
      }
      final (own, words) = labelOf(part);
      return step(under(own, readOrBorrow(words)));
    }

    if (line.rows case final rows?) {
      // The words of a heading, a comment or a caption are the caller's, so
      // their role words are read in the caller's dialect, as a figure's are.
      final read = readFigureLineText(
        rows,
        0,
        words: (text) => canonicalizeText(text, dialect ?? Dialect.canonical),
      );
      if (read?.line case final written?) {
        figures.add(written);
        if (written.lineKind == FigureLineKind.heading) {
          above = phraseLabelOfHeading(written.lineText) ?? above;
        }
      }
      continue;
    }
    if (phraseLabelAlone(line.text) case final alone?) {
      above = alone;
      continue;
    }
    labelled = !keepsLabels && line.marks.phraseLabel == null;
    final (own, words) = labelOf(line.text);
    final unmarked = _withNote(switch ((readOrBorrowSides(words), line.parts)) {
      // A one-line cell read whole that reads with a custom reads part by
      // part, as before. One that reads in full stays whole, though it may
      // give fewer figures than parts: a clause read as a note (`…; face
      // down`) is the reading the line means. So does a `while` line of two
      // unread sides: a step of one read as a part (`leads allemande right
      // 3/4; finish in N1 neighbor's place while follows cast right`) would no
      // longer be beside the other side.
      (final whole, final parts?) when whole.any((f) => f.isCustom) => [
        for (final part in parts) ...readPart(part),
      ],
      (final whole, _) => step(under(own, unreadWhileWhole(whole, words))),
    }, line.note);
    final read = line.marks == _noMarks
        ? unmarked
        : withStepMarksOn(
            unmarked,
            uncounted: line.marks.uncounted,
            phraseLabel:
                line.marks.phraseLabel ?? unmarked.firstOrNull?.phraseLabel,
          );
    if (danceForm == DanceForm.contra) {
      addContraLine(figures, _withFacingRoles(read, dialect));
    } else {
      figures.addAll(read);
    }
  }

  final callingNotes = [...notes, ...keptNotes].join('\n\n');
  final dance = Dance(
    id: 'csv-draft',
    title: title.trim(),
    form: danceForm,
    // A row with no readable formation starts on the shape a new dance of its
    // form starts on, as the editor offers it: a contra's duple improper, an
    // English dance's duple minor, a square's square.
    formation: formation ?? Formation(offeredFormationShapes(danceForm).first),
    progression: progression ?? Progression.single,
    figures: figures,
    hook: hook,
    callingNotes: callingNotes,
    walkthrough: walkthrough,
    meter: meter,
    musicalKey: key,
    // A stated beats per bar sets the phrases' too, as an import writes them
    // for a stated meter ([ecdPhraseStructureFor]: `4*8*3`, or the standard
    // structure at two), so the count and the phrases agree (#2970). The
    // sheet holds no phrase structure of its own. A row stating only a meter
    // keeps the standard structure, as it always has.
    phraseStructure: statedBeatsPerBar == null
        ? ''
        : ecdPhraseStructureFor(
            const [],
            beatsPerBar: statedBeatsPerBar,
            meterStated: true,
          ),
    status: status ?? DanceStatus.active,
    difficultyLevelId: levelId,
    mixer: mixer ?? false,
    mixedLevel: mixedLevel ?? false,
    rating: rating,
    composedOn: composedOn,
    interpretedOn: interpretedOn,
    barnesReference: barnes?.$2 ?? '',
    tempo: tempo?.$3,
    beatsPerBar: statedBeatsPerBar,
    tunes: tunes,
    tagIds: [
      for (final name in {...tagNames}) '$kCsvTagPlaceholderPrefix$name',
    ],
    customFields: customValues,
    createdAt: DateTime.utc(1970),
    updatedAt: DateTime.utc(1970),
  );
  final hasLabels = figures.any((figure) => figure.phraseLabel != null);
  final draft = StructuredDraft(
    dance: hasLabels && english == null
        ? dance.copyWith(
            figures: withNeededPhraseLabels(
              figures,
              dance.isFreeForm ? null : dance.phraseStructure,
            ),
          )
        : dance,
    raw: raw,
    issues: issues,
    authorNames: authors,
    interpreterNames: interpreters,
    labelledFigures: hasLabels && english != null
        ? withoutEmptyLines(figures)
        : null,
  );
  // Every step counts until the person importing says otherwise.
  return draft.leavingOut(const {});
}

/// A date cell as the export writes one (`1951`, `1951-03`, `1951-03-14`),
/// or `null`.
PartialDate? _partialDateOf(String value) {
  try {
    return PartialDate.parse(value.trim());
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
}

/// Between a formation's shape and its free-text detail, as this app writes
/// a formation in every language (`commonFormationWithDetail`):
/// `Duple minor, improper — first corners cross`.
const String _formationDetailSeparator = ' — ';

/// The formation a cell names: a shape (or an English dance's shape marked
/// improper), optionally followed by [_formationDetailSeparator] and a
/// detail. `null` when the shape is not one the vocabulary knows.
Formation? _formationOf(
  String value,
  CsvValueVocabulary vocab,
  List<ImportIssue> issues,
) {
  final whole = _shapeOf(value, vocab, issues);
  if (whole != null) return whole;
  final at = value.indexOf(_formationDetailSeparator);
  if (at <= 0) return null;
  final shape = _shapeOf(value.substring(0, at), vocab, issues);
  if (shape == null) return null;
  final detail = value.substring(at + _formationDetailSeparator.length).trim();
  return detail.isEmpty
      ? shape
      : Formation(shape.shape, improper: shape.improper, detail: detail);
}

Formation? _shapeOf(
  String value,
  CsvValueVocabulary vocab,
  List<ImportIssue> issues,
) {
  final folded = csvFold(value);
  final improper = vocab.improperFormations[folded];
  if (improper != null) return Formation(improper, improper: true);
  final shape =
      vocab.formations[folded] ?? _byName(FormationShape.values, value);
  if (shape != null) return Formation(shape);
  // A bare "Becket" is Becket (CW), as every other importer reads it
  // (`callers_companion_mapping`, `callersbox_adapter`,
  // `dance_organiser_adapter`); the sheet did not say which way, so say so.
  if (folded == 'becket') {
    issues.add(
      const ImportIssue(
        severity: ImportIssueSeverity.info,
        code: kCsvBecketAssumedClockwise,
        message:
            'Formation "Becket" does not say clockwise or '
            'counterclockwise; read as Becket (CW).',
      ),
    );
    return const Formation(FormationShape.becketCw);
  }
  return null;
}

/// The form a Type cell names, or null when it names none: the caller's
/// label for a form in the vocabulary's languages, its name (`ecd`), or
/// `English`. The mapping step asks for [CsvImportMapping.defaultForm] when
/// some row's Type reads as none.
DanceForm? csvFormOf(String value, CsvValueVocabulary vocab) =>
    vocab.forms[csvFold(value)] ??
    _byName(DanceForm.values, value) ??
    // The short name callers write for an English dance, in any language's
    // sheet, as `ECD` is read by its name.
    (csvFold(value) == 'english' ? DanceForm.ecd : null);

/// Whether [shape] is offered an English dance and no other
/// ([offeredFormationShapes]): a duple minor, a two-couple set or a three- to
/// six-couple longways set.
bool _englishOnly(FormationShape? shape) =>
    shape != null &&
    offeredFormationShapes(DanceForm.ecd).contains(shape) &&
    !offeredFormationShapes(DanceForm.contra).contains(shape) &&
    !offeredFormationShapes(DanceForm.square).contains(shape);

/// A figure line and its note; [parts] are the `;`-parts of a one-line cell
/// read whole, to read instead if the whole does not read in full. [rows] are
/// the lines of a heading, a comment or a diagram written as this app's
/// export writes one ([readFigureLineText]), whose words are read once the
/// row's dialect is known; the text and note are then empty.
/// [marks] are the step's own, read off its text ([readStepMarks]).
typedef _FigureLine = ({
  String text,
  String? note,
  List<String>? parts,
  List<String>? rows,
  _StepMarks marks,
});

typedef _StepMarks = ({bool uncounted, String? phraseLabel});

const _StepMarks _noMarks = (uncounted: false, phraseLabel: null);

_FigureLine _stepLine(
  String text, {
  String? note,
  List<String>? parts,
  _StepMarks marks = _noMarks,
}) => (text: text, note: note, parts: parts, rows: null, marks: marks);

/// The [rows] of a heading, a comment or a diagram.
_FigureLine _markedLine(List<String> rows, {List<String>? parts}) =>
    (text: '', note: null, parts: parts, rows: rows, marks: _noMarks);

/// The [parts] of a one-line cell, a line each.
List<_FigureLine> _partLines(List<String> parts) => [
  for (final part in parts)
    opensFigureLine(part) ? _markedLine([part]) : _stepLine(part),
];

/// The figure lines in one figures cell: one per line, or the `;`-separated
/// parts of a cell with no line breaks. A heading, a comment or a diagram
/// written as this app's export writes one is one entry, in either.
///
/// A line indented further than the figure line above it is that figure's
/// note, as this app's own export writes a note (`    end facing down`), not
/// a figure of its own, when the figure line ends with the count the export
/// gives every figure (`(16 beats)`) and the indented line has none. Any
/// other indented line is a figure: a card that indents a phrase's next
/// figure under the first (`A1  Circle left` then `    Pass through`) keeps
/// both.
///
/// Where one figure line is all there is but headings, comments and diagrams, it
/// is a list of its parts, as a cell with no line breaks is. A phrase label on a
/// line of its own is no figure line. Not one that ends
/// with a count as the export writes it: the export joins a free-text step's own
/// `;` there too.
List<_FigureLine> _figureLinesOf(String cell, CsvValueVocabulary vocab) {
  if (!cell.contains('\n') && !cell.contains('\r')) {
    // A step with a mark is one this app wrote, so its line is read whole.
    final step = _readExportMarks(cell, vocab);
    if (step.uncounted || step.phraseLabel != null) {
      return [
        _stepLine(
          step.line.trim(),
          marks: (uncounted: step.uncounted, phraseLabel: step.phraseLabel),
        ),
      ];
    }
    final parts = _partsOf(cell);
    if (opensFigureLine(cell)) {
      // `— Part 1 —; swing` starts with a whole heading, so it is a list.
      if (parts.length > 1 && opensHeading(parts.first)) {
        return _partLines(parts);
      }
      // `» All home; and rest` is one comment. Where a part after the first is
      // a figure the app knows, the cell is a list ([csvRowToDraft]).
      return [
        _markedLine([cell], parts: parts),
      ];
    }
    // The export's own line (`A1  partner swing; cast down (8 beats)`, a
    // dance whose figures are that one line) is read whole, so its count is
    // the line's (#2602); not several labelled lines joined by `;`, nor a line
    // that does not read whole, which reads part by part as before.
    if (_exportLabel.hasMatch(cell) &&
        _endsWithExportCount(cell, vocab) &&
        !_cellParts(
          cell,
        ).skip(1).any((part) => startsLikePhraseLabel(part.trimLeft()))) {
      // Whether it reads whole is known only once the row's form and dialect
      // are ([csvRowToDraft]'s figures), so its parts go with it.
      return [_stepLine(cell.trim(), parts: parts)];
    }
    return _partLines(parts);
  }
  final written = cell.split(_lineBreak);
  // A line that is all there is but phrase labels reads as it does alone.
  final filled = written.where((line) => line.trim().isNotEmpty).toList();
  final others = filled.where((line) => phraseLabelAlone(line) == null);
  if (others.length == 1 && filled.length > 1) {
    return [
      for (final line in filled)
        if (phraseLabelAlone(line) != null)
          _stepLine(line.trim())
        else
          ..._figureLinesOf(line.trim(), vocab),
    ];
  }
  final lines = <_FigureLine>[];
  var figureIndent = 0;
  var figureCounted = false;
  for (var i = 0; i < written.length; i++) {
    final line = written[i];
    if (line.trim().isEmpty) continue;
    final indent = line.length - line.trimLeft().length;
    final underFigure =
        lines.isNotEmpty && figureCounted && indent > figureIndent;
    // The export indents no step of the dance's own, and only those have marks,
    // so a figure's note that looks like it has them is words.
    final step = underFigure
        ? (line: line, uncounted: false, phraseLabel: null)
        : _readExportMarks(line.trim(), vocab);
    final text = step.line.trim();
    final counted = _endsWithExportCount(text, vocab);
    // Before the marks below, since a figure's note may start with one.
    if (underFigure && !counted) {
      final figure = lines.last;
      lines.last = _stepLine(
        figure.text,
        note: _joinNotes(figure.note, text),
        marks: figure.marks,
      );
      continue;
    }
    // A heading, a comment or a diagram, and any note of its own. An indented
    // line after it that is not marked as its note is a figure.
    if (readFigureLineText(written, i, words: _asWritten) case final read?) {
      lines.add(_markedLine(written.sublist(i, read.end)));
      figureCounted = false;
      i = read.end - 1;
      continue;
    }
    figureIndent = indent;
    figureCounted = counted;
    lines.add(
      _stepLine(
        text,
        marks: (uncounted: step.uncounted, phraseLabel: step.phraseLabel),
      ),
    );
  }
  final steps = [
    for (final (i, line) in lines.indexed)
      if (line.rows == null && phraseLabelAlone(line.text) == null) i,
  ];
  if (steps case [final at] when lines.length > 1) {
    final text = lines[at].text;
    if (!_endsWithExportCount(text, vocab)) {
      lines.replaceRange(at, at + 1, _partLines(_partsOf(text)));
    }
  }
  return lines;
}

/// An English dance's [line], or a line for each piece of it that starts with a
/// phrase label of its own (`A1 lead up; B1 set`).
List<_FigureLine> _atPhraseLabels(_FigureLine line, CsvValueVocabulary vocab) {
  if (line.rows != null || line.parts != null || line.marks != _noMarks) {
    return [line];
  }
  final pieces = splitAtPhraseLabels(
    line.text,
    endsWithCount: (text) => _endsWithExportCount(text, vocab),
  );
  return [
    for (final piece in pieces.take(pieces.length - 1)) _stepLine(piece),
    _stepLine(pieces.last, note: line.note),
  ];
}

/// [line], or, where it is one text that only says which way the dancers face in
/// the role words of [dialect] (`leads face down` in a Leads/Follows caller's
/// sheet), that text with its roles named as every import stores them, so that
/// [addContraLine] knows it.
List<Figure> _withFacingRoles(List<Figure> line, Dialect? dialect) {
  if (dialect == null || line.length != 1 || !line.single.isCustom) return line;
  final figure = line.single;
  final text = canonicalizeText(
    figure.params['text'] as String? ?? '',
    dialect,
  );
  return isTcbFacingStatement(text)
      ? [
          figure.copyWith(params: {...figure.params, 'text': text}),
        ]
      : line;
}

/// The `;`-parts of a one-line [cell], without the blank ones.
List<String> _partsOf(String cell) => [
  for (final part in _cellParts(cell))
    if (part.trim().isNotEmpty) part.trim(),
];

String _asWritten(String text) => text;

/// [readStepMarks] in the languages of [vocab], and only where what is left
/// ends with a count as this app's export writes one. In a source's own line,
/// such as a name in brackets before `go twice (2 times)`, they are words.
({String line, bool uncounted, String? phraseLabel}) _readExportMarks(
  String line,
  CsvValueVocabulary vocab,
) {
  final step = readStepMarks(line, notCounted: vocab.notCountedEndings);
  return _endsWithExportCount(step.line.trimRight(), vocab)
      ? step
      : (line: line, uncounted: false, phraseLabel: null);
}

/// Whether [line] ends with a count as this app's export writes one, in beats
/// or bars (`(16 beats)`, `(1½ bars) ¶`). A line past
/// [maxFreeTextEntryLength] is not looked at ([_figuresOf]).
bool _endsWithExportCount(String line, CsvValueVocabulary vocab) {
  if (line.length > maxFreeTextEntryLength) return false;
  final trail = _trailingCount.firstMatch(line);
  return trail != null && _isCount(trail, vocab);
}

/// Whether a [_trailingCount] match is a count in beats (a whole number) or
/// bars, rather than some other bracket (`(3 places)`).
bool _isCount(RegExpMatch trail, CsvValueVocabulary vocab) {
  final unit = csvFold(trail.group(2)!);
  final beats =
      int.tryParse(trail.group(1)!) != null &&
      (vocab.beatWords.contains(unit) || unit == 'beat' || unit == 'beats');
  final bars = vocab.barWords.contains(unit) || unit == 'bar' || unit == 'bars';
  return beats || bars;
}

/// [figures] with [note] added to the last of them: a line the fan-out reads
/// as several figures has its note after the last.
List<Figure> _withNote(List<Figure> figures, String? note) {
  if (note == null || figures.isEmpty) return figures;
  final last = figures.last;
  return [
    ...figures.take(figures.length - 1),
    last.copyWith(note: _joinNotes(last.note, note)),
  ];
}

String _joinNotes(String? earlier, String note) =>
    earlier == null || earlier.trim().isEmpty ? note : '$earlier; $note';

/// One figure line through the shared fan-out, with a leading phrase label,
/// a leading `(8)` count, or this app's own trailing `(16 beats) ¶` read off
/// first. An English dance's line has had its label read off already, so it is
/// not [labelled]: what it starts with now may be a dancer.
///
/// A line longer than typed entry takes ([maxFreeTextEntryLength]) is kept as
/// its text without being read: the figure parser's work grows faster than the
/// line, and no real figure line is that long (pre-release audit SEC-04).
///
/// A `;` line's one count rides on its first clause, and its later clauses
/// store 0 (`laterClausesShareLineCount`, #2602). A line whose clauses state
/// counts of their own keeps each on its clause's figure, where the fan-out
/// reads one plain figure per clause ([_clauseCountedFigures]).
///
/// With [squareCall], the line, its count read off as above, is read as a
/// square call's name ([readTypedSquareCall], ADR-010 §9) in that dialect and
/// with that registry's square taxonomy, and gives no figure when it is
/// none.
///
/// With [unread], the line is not read at all: it is kept whole as an
/// unread custom line with its count and progression mark read off as
/// above, as the fan-out keeps a line it cannot read. A square row's line
/// whose contra reading does not fit a square dance is its own reading's
/// so ([squareDanceOwnFigures]).
List<Figure> _figuresOf(
  String line,
  CsvValueVocabulary vocab, {
  BarTiming? timing,
  ({int? ringDancers, String meter})? english,
  ({Dialect? dialect, TaxonomyRegistry registry})? squareCall,
  bool unread = false,
  bool labelled = true,
}) {
  if (line.length > maxFreeTextEntryLength) {
    return squareCall != null
        ? const []
        : [customFigure(line, origin: CustomOrigin.importGap)];
  }
  var text = labelled ? splitSourcePhraseLabel(line).$2 : line;
  if (english != null) {
    // An English line whose clauses state their own counts is read clause by
    // clause, each its own line, as Caller's Companion's English import reads
    // `(4) X (4) Y` (splitCcEcdCountedLine); a progression mark ending the
    // line goes on its last figure.
    var body = text.trimRight();
    final marked = body.endsWith('¶');
    if (marked) body = body.substring(0, body.length - 1).trimRight();
    final clauses = splitTopLevel(body, ';');
    if (_clausesStateOwnCounts(clauses, vocab)) {
      final figures = [
        for (final clause in clauses)
          ..._figuresOf(
            clause,
            vocab,
            timing: timing,
            english: english,
            labelled: labelled,
          ),
      ];
      if (marked && figures.isNotEmpty) {
        figures.last = figures.last.copyWith(progression: true);
      }
      return figures;
    }
  }
  final counted = english != null || squareCall != null || unread
      ? null
      : _clauseCountedFigures(text, vocab, timing: timing);
  if (counted != null) return counted;
  var beats = 0;
  var progression = false;
  final lead = _leadingBeats.firstMatch(text);
  if (lead != null) {
    beats = int.parse(lead.group(1)!);
    text = text.substring(lead.end);
  }
  final trail = _trailingCount.firstMatch(text);
  final unit = trail == null ? null : csvFold(trail.group(2)!);
  final count = trail == null ? null : int.tryParse(trail.group(1)!);
  // Beats are whole; a half count (`1½ bars`) is only ever bars.
  final isBeats =
      count != null &&
      unit != null &&
      (vocab.beatWords.contains(unit) || unit == 'beat' || unit == 'beats');
  final isBars =
      unit != null &&
      (vocab.barWords.contains(unit) || unit == 'bar' || unit == 'bars');
  // The last count of a meanwhile that starts with the group's is its last
  // side's, which the reader takes ([parseFigureLinesFanOut]).
  final sideHasTrailing =
      isBeats && beats > 0 && count != beats && sideBreak.hasMatch(text);
  // Only a count in beats or bars (this app's own export) is read off; any
  // other trailing bracket, `(3 places)`, is part of the figure.
  if (trail != null && (isBeats || isBars) && !sideHasTrailing) {
    // A line whose two counts disagree is text (the maintainer, 25 December
    // 2026), with the last as its beats, as typed entry keeps one and as this
    // app exports it: `(8) neighbor swing (16) (16 beats)`.
    if (isBeats && beats > 0 && count != beats) {
      final both = '${lead!.group(0)}${text.substring(0, trail.start)}';
      return [
        customFigure(
          scrubFigureText(both),
          beats: count,
          progression: trail.group(3) != null,
          origin: CustomOrigin.importGap,
        ),
      ];
    }
    // A count in bars is read in beats by the row's stated beats per bar or
    // meter ([timing]); one it
    // cannot be read by is left to the line's leading count, or the figure's
    // default.
    if (isBeats) {
      beats = count;
    } else {
      beats = _barsAsBeats(_halfBars(trail.group(1)!), timing) ?? beats;
    }
    progression = trail.group(3) != null;
    text = text.substring(0, trail.start);
  } else if (text.trimRight().endsWith('¶')) {
    progression = true;
    text = text.trimRight();
    text = text.substring(0, text.length - 1);
  }
  (:text, :beats) = takeCountAfter(text, beats);
  final read = text.trim().isEmpty ? line : text;
  if (unread) {
    return [
      customFigure(
        scrubFigureText(read),
        beats: beats,
        progression: progression,
        origin: CustomOrigin.importGap,
      ),
    ];
  }
  if (squareCall != null) {
    final call = readTypedSquareCall(
      read,
      beats: beats,
      dialect: squareCall.dialect,
      registry: squareCall.registry,
    );
    return [?call?.copyWith(progression: progression)];
  }
  final figures = english != null
      ? readEcdLineFigures(
          read,
          beats: beats,
          progression: progression,
          ringDancers: english.ringDancers,
          meter: english.meter,
        )
      : parseFigureLinesFanOut(
          read,
          beats: beats,
          progression: progression,
          laterClausesShareLineCount: true,
        );
  return figures.isEmpty
      ? [customFigure(line, beats: beats, origin: CustomOrigin.importGap)]
      : figures;
}

/// [again], a line's reading in the caller's [dialect], where it reads a side
/// of the meanwhile [figures], the line's reading as written, does not: each
/// side it leaves unread is [figures]' own, in the caller's words. Null where
/// that side of [figures] does not hold the same words, as where the two split
/// the line at different places, and for a titled sequence, whose last step this
/// app words with a `while`: `Spin the top - partner allemande right ½ and leads
/// allemande left ¾ while follows orbit clockwise ¼` has no two sides.
List<Figure>? _withUnreadSidesOf(
  List<Figure> figures,
  List<Figure> again,
  Dialect dialect,
) {
  bool isMeanwhile(List<Figure> read) =>
      read.length == 1 && read.single.isMeanwhile;
  if (!isMeanwhile(figures) || !isMeanwhile(again)) return null;
  final written = figures.single.subFigures;
  final sides = [...again.single.subFigures];
  for (final (i, side) in sides.indexed) {
    if (!leavesLineUnread([side])) continue;
    final text = written.elementAtOrNull(i)?.params['text'];
    if (text is! String ||
        canonicalizeText(text, dialect) != side.params['text'] ||
        i == 0 && text.contains(' - ')) {
      return null;
    }
    sides[i] = written[i];
  }
  return [
    again.single.copyWith(
      params: {
        ...again.single.params,
        'figures': List<Figure>.unmodifiable(sides),
      },
    ),
  ];
}

/// [text], a `;` line whose clauses state counts of their own
/// ([_clausesStateOwnCounts]), with each clause's count in beats on its own
/// figure; `null` for any other line, which [_figuresOf] reads as before.
///
/// Each clause's count is taken off its text, the line is read by the fan-out
/// as any line is, and each count is then put back on its clause's figure.
/// Only a count leading the first clause is the line's, which a later clause
/// with no count of its own shares (it stores 0), as in `(8) Partner swing;
/// cast down`; one ending the first clause is that clause's own, so the
/// others are given none. A clause counted in bars is read in beats by the
/// row's stated meter ([_barsAsBeats]); where it cannot be (no meter, or one
/// naming several, a contra, a half bar that is not a whole number of beats, or
/// a count out of range) it is given none, its count left in its text, where
/// the fan-out keeps it as a note.
///
/// That needs one figure per clause (a custom keeps its whole line as one), and
/// every count within the beats range: any other line (a clause kept as a
/// note, a walk-forward fold into one figure, a `||` line, which is one
/// container, a count over 64) is `null` too, so it reads exactly as it did
/// before #2602's follow-ups. A trailing progression mark is the line's.
List<Figure>? _clauseCountedFigures(
  String text,
  CsvValueVocabulary vocab, {
  BarTiming? timing,
}) {
  var body = text.trimRight();
  final progression = body.endsWith('¶');
  if (progression) body = body.substring(0, body.length - 1).trimRight();
  final clauses = splitTopLevel(body, ';');
  if (!_clausesStateOwnCounts(clauses, vocab)) return null;
  final counts = <int?>[];
  final inBars = <bool>[];
  final rests = <String>[];
  for (final clause in clauses) {
    final count = _clauseCount(clause, vocab);
    var beats = count?.beats;
    if (count?.halfBars case final halfBars?) {
      beats = _barsAsBeats(halfBars, timing);
    }
    final own = beats != null && beats > 0;
    if (own && !_beatsSpec.validate(beats)) return null;
    counts.add(own ? beats : null);
    inBars.add(count != null && !own && count.halfBars != null);
    rests.add(own ? count!.rest : clause);
  }
  final lineBeats = _leadingBeats.hasMatch(clauses.first)
      ? counts.first ?? 0
      : 0;
  final figures = parseFigureLinesFanOut(
    rests.join('; '),
    beats: lineBeats,
    progression: progression,
    laterClausesShareLineCount: true,
  );
  if (figures.length != clauses.length) {
    return null;
  }
  return [
    for (final (i, figure) in figures.indexed)
      if (counts[i] case final beats?)
        figure.copyWith(params: {...figure.params, 'beats': beats})
      else if (inBars[i])
        figure.copyWith(params: {...figure.params}..remove('beats'))
      else
        figure,
  ];
}

/// The beats range a count must fall in to be put on a figure, as the
/// taxonomy checks one the parser reads.
const ParamSpec _beatsSpec = ParamSpec(ParamKind.beats, defaultValue: 8);

/// The count [clause] states, leading (`(8) …`) or trailing (`… (8 beats)`,
/// `… (2 bars)`), with the rest of the clause: `beats` is null for a count in
/// bars, which `halfBars` holds instead. Null when the clause states none.
({int? beats, int? halfBars, String rest})? _clauseCount(
  String clause,
  CsvValueVocabulary vocab,
) {
  final lead = _leadingBeats.firstMatch(clause);
  if (lead != null) {
    return (
      beats: int.parse(lead.group(1)!),
      halfBars: null,
      rest: clause.substring(lead.end).trim(),
    );
  }
  final trail = _trailingCount.firstMatch(clause);
  if (trail == null || trail.group(3) != null || !_isCount(trail, vocab)) {
    return null;
  }
  final unit = csvFold(trail.group(2)!);
  final isBeats =
      vocab.beatWords.contains(unit) || unit == 'beat' || unit == 'beats';
  return (
    beats: isBeats ? int.parse(trail.group(1)!) : null,
    halfBars: isBeats ? null : _halfBars(trail.group(1)!),
    rest: clause.substring(0, trail.start).trim(),
  );
}

/// A count of bars as written (`2`, `1½`, `½`) in half bars.
int _halfBars(String count) {
  final half = count.endsWith('½');
  final whole = half ? count.substring(0, count.length - 1) : count;
  return (whole.isEmpty ? 0 : int.parse(whole)) * 2 + (half ? 1 : 0);
}

/// [halfBars] in beats, by [timing] (the row's stated meter, see
/// [csvRowToDraft]'s figures); null when the row states none, the bars are not
/// a whole number of beats, or the beats are outside the beats range.
int? _barsAsBeats(int halfBars, BarTiming? timing) {
  final beats = timing?.beatsForHalfBars(0, halfBars);
  return beats != null && beats > 0 && _beatsSpec.validate(beats)
      ? beats
      : null;
}

/// Whether [clauses] (two or more, none empty) state counts of their own: a
/// later clause opens with a count, an earlier one ends with one, or the line
/// both opens and ends with one. One count leading the first clause or ending
/// the last is the line's own count, shared by its clauses. A count of 0 says
/// nothing either way.
bool _clausesStateOwnCounts(List<String> clauses, CsvValueVocabulary vocab) {
  if (clauses.length < 2 || clauses.any((c) => c.isEmpty)) return false;
  bool leads(String c) {
    final lead = _leadingBeats.firstMatch(c);
    return lead != null && int.parse(lead.group(1)!) > 0;
  }

  bool ends(String c) {
    if (_leadingBeats.hasMatch(c)) return false;
    final count = _clauseCount(c, vocab);
    return count != null && (count.beats == null || count.beats! > 0);
  }

  final last = clauses.length - 1;
  for (var i = 0; i < clauses.length; i++) {
    if (i > 0 && leads(clauses[i])) return true;
    if (i < last && ends(clauses[i])) return true;
  }
  return leads(clauses.first) && ends(clauses[last]);
}

T? _byName<T extends Enum>(List<T> values, String raw) {
  final f = csvFold(raw).replaceAll(' ', '');
  for (final v in values) {
    if (v.name.toLowerCase() == f) return v;
  }
  return null;
}

Object? _typedValue(
  CustomFieldDef def,
  String value,
  bool? Function(String) yesNo,
  num? Function(String) number,
) => switch (def.type) {
  CustomFieldType.text => value,
  CustomFieldType.number => number(value),
  CustomFieldType.boolean => yesNo(value),
  // A choice matches its option ignoring case, surrounding space and Unicode
  // form (a decomposed `café` is the option `café`), and is stored as the
  // field spells it.
  CustomFieldType.choice =>
    (def.choices ?? const <String>[])
        .where((c) => _choiceKey(c) == _choiceKey(value))
        .firstOrNull,
};

/// [value] as a choice cell is compared with an option: [csvFold] over the
/// spelling the repository stores ([normalizeShareableText]).
String _choiceKey(String value) => csvFold(normalizeShareableText(value));

/// Spaces a spreadsheet groups digits with: a space, a no-break space and a
/// narrow no-break space.
const String _groupingSpaces = ' \u00a0\u202f';

/// A number with `.` or a space between groups of three digits and `,` before
/// the decimals: `1.234,5`, `3,5`, `1 000`, `1.000`. A leading group never
/// starts with 0, so `0.500` is not grouped (it is a half).
final RegExp _continentalNumber = RegExp(
  '^[+-]?(?:[1-9]\\d{0,2}([.$_groupingSpaces])\\d{3}(?:\\1\\d{3})*|\\d+)(?:,\\d+)?\$',
);

/// A number cell as [separator] says the sheet writes it. In a `;` sheet (the
/// one Excel saves in Danish, German, French and Dutch) a `,` is the decimal
/// mark and `.` or a space groups thousands, so `3,5` is 3.5 and `1.000` is
/// 1000; a `,` before exactly three digits is still a decimal mark there
/// (`1,000` is 1). A value that is neither that nor a plain number, such as
/// `1,234.5`, is `null` rather than a guess. In any other sheet it reads as
/// [parseFiniteNumber] does.
num? parseCsvNumber(String raw, String separator) {
  if (separator != ';') return parseFiniteNumber(raw);
  final value = raw.trim();
  if (!_continentalNumber.hasMatch(value)) return parseFiniteNumber(value);
  return parseFiniteNumber(
    value.replaceAll(RegExp('[.$_groupingSpaces]'), '').replaceAll(',', '.'),
  );
}

/// [value] with the leading apostrophe this app's own export puts before a
/// formula-like cell ([guardCsvFormula]) taken off again, so its export reads
/// back as it was written. An apostrophe before anything else is kept.
String unguardCsvFormula(String value) {
  if (value.length < 2 || value[0] != "'") return value;
  final rest = value.substring(1);
  return guardCsvFormula(rest) == value ? rest : value;
}
