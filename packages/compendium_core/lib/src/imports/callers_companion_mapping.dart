import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../model/custom_field.dart';
import '../model/dance.dart';
import '../model/dance_link.dart';
import '../model/difficulty_level.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/ecd_formation_fields.dart';
import '../model/formation.dart';
import '../model/partial_date.dart';
import '../model/source_citation.dart';
import '../taxonomy/dance_vocabulary.dart';
import '../taxonomy/figure_counterparts.dart';
import '../taxonomy/taxonomy.dart' show Taxonomy;
import '../util/text_sanitizer.dart';
import '../util/uuid.dart';
import 'author_tokenizer.dart';
import 'beat_implied_balance.dart';
import 'borrowed_figure_reading.dart';
import 'callersbox_adapter.dart' show addContraLine;
import 'callers_companion_comma_split.dart';
import 'callers_companion_title_tail.dart';
import 'callers_companion_user_fields.dart';
import 'ecd_bars.dart';
import 'ecd_figure_parser.dart';
import 'ecd_formation.dart';
import 'figure_front_end_fan_out.dart';
import 'figure_parser.dart';
import 'figure_text_scrub.dart';
import 'formation_set_names.dart';
import 'free_text_entry.dart' show readTypedSquareCall;
import 'structured_draft.dart';
import 'title_article.dart';
import 'while_container.dart' show withUnreadWhileWhole;

/// The reusable Caller's Companion (CC) → Compendium mapping layer.
///
/// This file is deliberately **source-agnostic**: it knows nothing about *how*
/// a CC dance was obtained. [CallersCompanionTextAdapter] builds a
/// [CcDanceRecord] by parsing CC's "copy formatted dance" clipboard/text
/// export; the FileMaker-12 `.USR` binary reader (`callers_companion_usr_*`)
/// builds the *same* [CcDanceRecord] — its figure body joined from the CC
/// `Phrase` table — and reuses [mapCallersCompanionDance] verbatim. Keep this
/// unit free of text-parsing (or binary-parsing) specifics so both callers can
/// share it.
///
/// The mapping mirrors the CC schema surveyed in
/// `docs/research/callers-companion.md` (§"Schema-level addendum": `Dance`
/// fields `Name`, `Author*`, `Type`, `Formation`, `Level`, `Progression`,
/// `Music`, `DateComposed`/`DateRevised`, and the free-text body — from the
/// `Phrase` table in a real `.USR`, or the `A1`/`A2`/`B1`/`B2`/`C1`/`C2`
/// sections as a fallback), and follows the import design in
/// `docs/design/imports.md` §2 (Caller's Companion migration): **each body line
/// is routed through the shared free-text fan-out** ([parseFigureLinesFanOut])
/// — recognised moves structure into taxonomy figures, and anything the fan-out
/// cannot canonicalize degrades to an honest [CustomOrigin.importGap] `custom`
/// (parse-never-fails, never invents structure). One CC-only retry sits on top:
/// a missed line with a hyphenated hand (`Left-hand allemande`) is read again
/// with the bare side (see [_retryHyphenatedHand]).

/// The Caller's Companion figure-text front-end. CC's `(beats) text` body lines
/// are the user's personal free text and never carry TCB paren/annotation
/// notation, so its front-end is the neutral [canonicalFigureFrontEnd]. It is
/// the lowest-precedence tier of the free-text fan-out
/// ([figureFanOutFrontEnds]: ContraDB > TCB > CC); exposed as its own named,
/// independently-callable [FigureFrontEnd] so the fan-out can select it by name.
///
/// Nothing CC-specific belongs on this front-end: free-text entry, call-button
/// seeding and the reparse upgrade fan out across it too, so a CC-only reading
/// placed here would change them. That is why the hyphenated-hand retry
/// ([_retryHyphenatedHand], #1908) lives in [mapCallersCompanionDance] instead.
const FigureFrontEnd callersCompanionFigureFrontEnd = canonicalFigureFrontEnd;

/// One free-text body section of a CC dance (e.g. `A1`, `B2`).
///
/// [label] is the section name when known (`A1`/`A2`/`B1`/`B2`/`C1`/`C2`), or
/// `null` for lines that appeared before/without any section header. [lines]
/// are the raw body lines exactly as authored (typically `(16) Partner balance
/// and swing`, but any free text is accepted — the mapping never requires a
/// beats prefix).
@immutable
class CcBodySection {
  CcBodySection({this.label, List<String> lines = const []})
    : lines = List.unmodifiable(lines);

  /// Section label (`A1`/`A2`/`B1`/`B2`/`C1`/`C2`), or `null` when ungrouped.
  final String? label;

  /// Raw body lines, in order, verbatim.
  final List<String> lines;
}

/// A source-agnostic parsed Caller's Companion dance: the substantive user data
/// from one CC `Dance` record, independent of whether it came from the
/// clipboard text export or the binary `.USR`.
///
/// All scalar fields are the raw source strings (or `null`/absent) — the
/// mapping owns interpreting them into the typed model. [body] preserves the
/// free-text transcription grouped by section.
@immutable
class CcDanceRecord {
  CcDanceRecord({
    this.name,
    List<String> authors = const [],
    this.type,
    this.subType,
    this.formation,
    this.formationFamily,
    this.contraForm,
    this.direction,
    this.formationOther,
    this.fromUsrColumns = false,
    this.level,
    this.progression,
    this.progressionOther,
    this.music,
    this.notes,
    this.callingNotes,
    this.otherNotes,
    this.from,
    this.reference,
    this.pageNumber,
    this.callersBoxId,
    List<String> sourceUrls = const [],
    List<String> videoUrls = const [],
    this.composed,
    this.revised,
    this.rating,
    List<CcUserField> userFields = const [],
    List<CcBodySection> body = const [],
  }) : sourceUrls = List.unmodifiable(sourceUrls),
       videoUrls = List.unmodifiable(videoUrls),
       authors = List.unmodifiable(authors),
       userFields = List.unmodifiable(userFields),
       body = List.unmodifiable(body);

  /// CC `Name` — the dance title, and in some libraries a date (and the
  /// tune's key and meter) padded onto its end, which the mapping takes off
  /// ([splitCcNameTail]). `null`/blank means "no title supplied".
  final String? name;

  /// CC `Author1`/`Author2` display names, in order. Names only — CC exports no
  /// stable author id, and this mapping never creates Choreographer records
  /// (see [mapCallersCompanionDance]).
  final List<String> authors;

  /// CC `Type` (e.g. "Contra", "Square").
  final String? type;

  /// CC `SubType` (e.g. "Keeper, H S H S", "Mixer, H H S S" on a square).
  final String? subType;

  /// A single formation string (e.g. "Improper", "Becket", "Proper"), as the
  /// CC text export gives it. Not read for a `.USR` record
  /// ([fromUsrColumns]), which carries the separate columns below.
  final String? formation;

  /// CC `Formation`: the shape family ("Duple Minor", "Four Facing Four",
  /// "Triple Minor", "Triplet", "Square", "Other").
  final String? formationFamily;

  /// CC `ContraForm`: how a duple minor starts ("Improper", "Becket",
  /// "Proper", "Indecent").
  final String? contraForm;

  /// CC `Direction`: a Becket's rotation ("CW"/"CCW"), or "Rev" for a
  /// reverse-progression improper.
  final String? direction;

  /// CC `FormationOther`: the caller's own description of the start
  /// ("Long Waves, R-hand to Neighbor", "Five couple horseshoe").
  final String? formationOther;

  /// Whether this record was read from a `.USR`'s columns
  /// (`ccDanceRecordFromColumns`), so its formation comes from
  /// [formationFamily], [contraForm], [direction] and [formationOther] and its
  /// mixer flag from [type] and [subType] (#1972). The text export's records
  /// leave it false and keep the single [formation] string.
  final bool fromUsrColumns;

  /// CC `Level` (e.g. "Beginner", "Intermediate", "Advanced", "Mixed").
  final String? level;

  /// CC `Progression` (e.g. "Single", "Double").
  final String? progression;

  /// CC `ProgressionOther` beside a stated [progression]: its detail, which
  /// the app has no field for, so it goes to the calling notes (#1974).
  final String? progressionOther;

  /// CC `Music` — free-text tune/music note.
  final String? music;

  /// Any additional free-text notes (e.g. CC `Credits`), if the source has
  /// them. Folded into the dance's calling notes.
  final String? notes;

  /// CC `CallingNotes`: the caller's own notes, first in the calling notes
  /// (#1974).
  final String? callingNotes;

  /// CC `NotesOther`: history, variations, attribution. Added to the calling
  /// notes under "Other notes:" (#1974).
  final String? otherNotes;

  /// CC `From`: where the caller found the dance, a source that is not a link.
  /// Added at the bottom of the calling notes as "Source:" (#1974).
  final String? from;

  /// CC `Reference`: a published source (book) the dance appears in; cited
  /// with [pageNumber] (#1974).
  final String? reference;

  /// CC `PageNumber`: the page of [reference].
  final String? pageNumber;

  /// CC `CallersBox_id`: the dance's id on The Caller's Box, kept as a source
  /// link to its page (#1974).
  final String? callersBoxId;

  /// CC `SourceURL`: source links (#1974).
  final List<String> sourceUrls;

  /// CC `VideoURL` … `VideoURL5`: video links (#1974).
  final List<String> videoUrls;

  /// CC `DateComposed`, as a raw string (`YYYY`, `YYYY-MM`, or `YYYY-MM-DD`).
  final String? composed;

  /// CC `DateRevised`, as a raw string (same shapes as [composed]).
  final String? revised;

  /// CC `Rating`, as a raw source string (typically `"1".."5"`, sometimes a
  /// star glyph run or blank). Interpreted best-effort onto the model's closed
  /// `1..5` scale by [mapCallersCompanionDance]; out-of-range values are
  /// dropped with a warning rather than clamped.
  final String? rating;

  /// CC `UserDefined_1..3` user-defined fields, each a (label, value) pair.
  /// CC lets a caller define up to three custom columns (with `*_Name`
  /// labels). [mapCallersCompanionDance] maps each non-empty one to a text
  /// custom-field value under a key derived from its label (see
  /// `planCcUserFields`); the definition behind it is created or matched at
  /// commit by `CallersCompanionUsrImporter`, not here.
  final List<CcUserField> userFields;

  /// The free-text transcription body, grouped by CC section.
  final List<CcBodySection> body;
}

/// A Caller's Companion user-defined field: the caller's own label (from CC's
/// `UserDefined_N_Name`, or a synthesised fallback) and the value stored in
/// `UserDefined_N`.
@immutable
class CcUserField {
  const CcUserField({
    required this.label,
    required this.value,
    this.labelWasBlank = false,
  });
  final String label;
  final String value;

  /// Whether the source had no UserDefined_N_Name, so [label] is a name the
  /// reader made up. [mapCallersCompanionDance] notes it on the draft.
  final bool labelWasBlank;
}

/// The result of [mapCallersCompanionDance]: a [Dance] draft plus the non-fatal
/// [ImportIssue]s raised while mapping (unresolved author, unmapped level,
/// etc.). The dance carries no provenance — the [ImportPipeline] attaches that
/// at commit — and its id/timestamps are placeholders the pipeline reassigns.
@immutable
class CcDanceMapping {
  CcDanceMapping({
    required this.dance,
    List<ImportIssue> issues = const [],
    List<String> authorNames = const [],
    this.difficultyLevelLabel,
  }) : issues = List.unmodifiable(issues),
       authorNames = List.unmodifiable(authorNames);

  final Dance dance;
  final List<ImportIssue> issues;

  /// CC author display names (trimmed, blanks dropped), in order. The
  /// [ImportPipeline] resolves these to [Choreographer] associations at commit;
  /// this mapping never fabricates ids.
  final List<String> authorNames;

  final String? difficultyLevelLabel;
}

/// Placeholder title used when a CC record supplies no name. Parsing never
/// fails on a missing title (`docs/design/imports.md`, parse-never-fails); a
/// [ImportIssue] is raised instead so the review queue can prompt for a real
/// one.
const String ccUntitledDanceTitle = "Untitled Caller's Companion dance";

/// Remembers the figures each body line parsed to, so a library that says
/// `(8) Partner swing` four thousand times parses it once.
///
/// Keyed on the **trimmed raw line, beats prefix included**: a line's figures —
/// including how a compound `(4,12)` prefix is allocated across them — are a
/// pure function of that text under the default taxonomy and dialect, which is
/// what [mapCallersCompanionDance] parses with. (A caller that ever parsed with
/// another taxonomy or dialect must not share a cache with one that did not.)
/// Sharing the cached [Figure]s between dances is safe: [Figure] is immutable,
/// with unmodifiable params.
///
/// Only a line's reading with contra's or English's grammar is kept. A
/// square dance's own reading of a line (a square call's name,
/// [readSquareDanceLine], and of contra's reading only what fits a square
/// dance, [squareDanceOwnFigures]), and what a line the dance's own reading
/// leaves unread then gives ([readUnreadLine]: figures borrowed from another
/// form, the whole line or, in a contra dance, an unread side of a
/// meanwhile, [withBorrowedSides]) depend on the dance's form, which a
/// contra and a square dance's lines do not key, so they are worked out
/// again for each dance from the cached contra reading: a contra dance's
/// borrowed reading of a line or of a side never reaches a square dance's,
/// nor a square dance's borrowed reading a contra dance's.
///
/// Bounded, because the input is untrusted: a file can hold far more distinct
/// lines than any real library. Past [maxEntries] new lines are simply parsed
/// each time; nothing already cached is evicted or changed.
class CcFigureLineCache {
  CcFigureLineCache({this.maxEntries = defaultMaxEntries});

  /// Sized for a large real library (a Caller's Box-scale corpus of ~20,000
  /// dances has ~14,500 distinct lines) with room to spare, while capping what
  /// a hostile file can make this hold.
  static const int defaultMaxEntries = 50000;

  final int maxEntries;
  final Map<String, List<Figure>> _figuresByLine = <String, List<Figure>>{};

  /// An English dance's lines, kept apart: the same text reads differently
  /// in an English dance (ADR-006 W6), and differently again in a ring of
  /// another size (a `half way` circle turns 2 places of 4, 3 of 6) or a tune
  /// of another meter (`1-4` is 8 beats in 2/2, 12 in 3/4), so each is keyed
  /// by the ring size and the beats in a bar its dance gives too.
  final Map<(String, int?, int?), List<Figure>> _ecdFiguresByLine =
      <(String, int?, int?), List<Figure>>{};

  /// How many distinct lines are remembered, of either kind.
  int get length => _figuresByLine.length + _ecdFiguresByLine.length;

  /// The figures [line] parsed to, or null if it has not been remembered.
  /// [ecd] selects an English dance's lines, read in a ring of [ringDancers]
  /// with [beatsPerBar] beats in a bar.
  List<Figure>? lookup(
    String line, {
    bool ecd = false,
    int? ringDancers,
    int? beatsPerBar,
  }) => ecd
      ? _ecdFiguresByLine[(line, ringDancers, beatsPerBar)]
      : _figuresByLine[line];

  /// The figures [line] of a contra or square dance parsed to, or null.
  List<Figure>? operator [](String line) => lookup(line);

  /// Remembers [figures] for [line] unless the cache is full. [ecd] marks an
  /// English dance's line, read in a ring of [ringDancers] with [beatsPerBar]
  /// beats in a bar.
  void remember(
    String line,
    List<Figure> figures, {
    bool ecd = false,
    int? ringDancers,
    int? beatsPerBar,
  }) {
    if (length >= maxEntries) return;
    final kept = List<Figure>.unmodifiable(figures);
    if (ecd) {
      _ecdFiguresByLine[(line, ringDancers, beatsPerBar)] = kept;
    } else {
      _figuresByLine[line] = kept;
    }
  }
}

/// Maps a source-agnostic [CcDanceRecord] into a [Dance] draft and the issues
/// raised while doing so. **Never throws on content** — a missing title, an
/// unmapped level/formation, or an unparseable date all surface as
/// [ImportIssue]s, and every body line becomes a structured or [customMove]
/// figure via [parseFigureLinesFanOut], or [parseEcdFigureLine] for a dance
/// whose Type is English (the parse-never-fails invariant), or, where that
/// reading leaves a line unrecognized, as every text import reads such a
/// line ([readUnreadLine]): as figures borrowed from another form (ADR-010
/// §4.4), the whole line or, failing that in a contra dance, each unread
/// side of a meanwhile ([withBorrowedSides]). A square dance's own reading
/// is a square call's name, as every text import reads one
/// ([readSquareDanceLine], ADR-010 §9), and of contra's grammar only what
/// fits a square dance ([squareDanceOwnFigures]); any other line goes to
/// its lenders, contra then English, and comes in as their figures only
/// where squares have no counterpart for them (`California twirl` is
/// contra's, `swing partner` stays text, squares having a swing of their
/// own). This is the single unit both the text adapter and the `.USR`
/// reader call.
///
/// [counterparts] is the shipped counterparts ([shippedCounterparts]) unless
/// a test gives others: which forms lend to the dance, in what order, and
/// which of their figures it shadows.
///
/// The draft's identity is disposable: [newId] (default [uuidV4]) and
/// [timestamp] (default the Unix epoch) exist only so a valid [Dance] can be
/// constructed — the pipeline reassigns id/`createdAt`/`updatedAt` at commit.
///
/// [lineCache], when given, is consulted and filled per body line (see
/// [CcFigureLineCache]); it changes what parsing costs, never what it returns.
CcDanceMapping mapCallersCompanionDance(
  CcDanceRecord record, {
  String Function()? newId,
  DateTime? timestamp,
  CcFigureLineCache? lineCache,
  bool englishDances = false,
  @visibleForTesting FigureCounterparts? counterparts,
}) {
  final squareRegistry = (counterparts ?? shippedCounterparts).registry;
  final issues = <ImportIssue>[];
  final now = timestamp ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  // Title — placeholder + warning when absent (never throw). Sanitized
  // single-line so control/bidi/format spoofing chars never reach storage
  // (issue #444). CC files titles library-style ("Baby Rose, The"); the
  // article goes back to the front (#1976). A date a library padded onto
  // the end of the Name ("Jack's Maggot   1702") comes off it first: a plain
  // year becomes the composed date below, and anything more is kept in the
  // notes ([splitCcNameTail]).
  // The split sanitizes both parts, so the title and the tail are clean.
  final nameSplit = splitCcNameTail(record.name ?? '');
  final rawName = nameSplit.title;
  final nameTail = nameSplit.tail;
  final String title;
  if (rawName.isEmpty) {
    title = ccUntitledDanceTitle;
    issues.add(
      const ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'cc_missing_title',
        // Both the pasted text and a `.USR` row reach here (#1976).
        message:
            'The dance had no title; imported as '
            '"$ccUntitledDanceTitle". Edit it before committing.',
      ),
    );
  } else {
    title = frontTrailingArticle(rawName);
  }

  // Authors — collected as display names for the pipeline to resolve to
  // Choreographer associations (match-or-create) at commit. This mapping
  // routes every raw author field (whether it's the text adapter's single
  // "by X" line or the .usr reader's Author1/Author2 columns) through the
  // ONE shared canonical splitter (#685) so a combined "Alice and Bob" string
  // and a pre-split ["Alice", "Bob"] array both normalize identically. Never
  // fabricates ids; blank/duplicate names are dropped.
  // "And Others" credits nobody: it becomes a note, not an author (#1976).
  final (:fields, :hadOthers) = peelUnnamedOthers(record.authors);
  final authorNames = splitAuthorNames(fields, issues: issues);

  // Level → shipped difficulty-level id (+ mixedLevel), best-effort.
  final (
    id: difficultyLevelId,
    mixed: mixedLevel,
    label: difficultyLevelLabel,
  ) = _mapLevel(
    record.level,
    issues,
  );

  // A `.USR` carries the formation in separate columns, and its formation
  // types and mixer SubTypes are read into the formation and the mixer flag
  // (#1972); the text export gives one formation string.
  final usr = record.fromUsrColumns;

  // Type → DanceForm, best-effort; unknown types are preserved as a note.
  // A file the person says holds English dances reads every dance as English,
  // whatever its Type says (Hudson, 19 November 2026: a Caller's Companion
  // library often types its English dances "Contra"), a square included: an
  // English library's squares are English dances in a square set, such as
  // Newcastle (the maintainer, 26 November 2026).
  final (mappedForm, typeNote) = _mapForm(
    record.type,
    issues,
    typeIsFormation: usr,
  );
  final form =
      englishDances &&
          (mappedForm == DanceForm.contra || mappedForm == DanceForm.square)
      ? DanceForm.ecd
      : mappedForm;
  // An unknown Type was read as English, not "imported as a contra": its
  // note still keeps the Type.
  if (form != mappedForm) {
    issues.removeWhere((issue) => issue.code == 'cc_unmapped_type');
  }

  // Formation → FormationShape, preserving unmapped text as detail. An
  // English dance takes the ECD shape its contra shape names (ADR-006 W6). A
  // square dance takes a square's shape (ADR-007 §8.1,
  // [_mapSquareDanceFormation]; pre-release audit finding B-02).
  final formation = form == DanceForm.ecd
      ? _mapEcdFormation(
          record,
          usr,
          issues,
          squareType: mappedForm == DanceForm.square,
        )
      : form == DanceForm.square
      ? _mapSquareDanceFormation(record, usr, issues)
      : usr
      ? _mapFormationColumns(record, issues)
      : _mapFormation(record.formation, issues);
  // A CC mixer is a Type ("Circle Mixer", "Scatter Mixer") or a square's
  // SubType ("Mixer, H H S S"). An English circle mixer keeps the flag on
  // its circle, since ECD has no circle-mixer shape.
  // The text export has no mixer Type, so an English dance or a square there
  // is a mixer when its formation says so ("Circle mixer"), not for a circle
  // alone: neither has a circle-mixer shape to keep it in.
  final mixer = usr
      ? _isCcMixer(record)
      : (form == DanceForm.ecd || form == DanceForm.square) &&
            _ccMixerWord.hasMatch(_sanitizeLine(record.formation) ?? '');
  // A square's SubType also names its repeat order ("Keeper, H S H S"), the
  // way American Country Dances On-Line files its squares (ADR-007 §8.1),
  // and a square read as English keeps it.
  final repeatOrder = mappedForm == DanceForm.square
      ? ccSquareRepeatOrder(record.subType)
      : SquareRepeatOrder.unstated;

  // Progression → Progression enum, best-effort.
  final progression = _mapProgression(record.progression, issues);

  // Dates → PartialDate, warning (and skipping) unparseable values.
  // A plain year after the title is the composed date when the DateComposed
  // column gives none. The tail is kept in the notes unless that year is the
  // dance's composed date, so a tail that says more is never lost.
  final composedColumn = (record.composed ?? '').trim();
  final tailYear = nameTail == null ? null : ccNameTailPlainYear(nameTail);
  final tailDate = tailYear == null ? null : _tryPartialDate(tailYear);
  final composedOn = composedColumn.isEmpty
      ? tailDate
      : _mapDate(record.composed, 'composed', issues);
  final titleNote =
      nameTail == null || (tailDate != null && composedOn?.year == tailYear)
      ? null
      : 'From the title: $nameTail';
  final revisedOn = _mapDate(record.revised, 'revised', issues);

  // Rating → 1..5 star scale, best-effort; out-of-range → warning + unset.
  final rating = _mapRating(record.rating, issues);

  // CC user-defined fields → text custom-field values. The value's fieldId is a
  // placeholder the importer resolves to a real definition at commit.
  // Sanitized as the calling-notes path always was (#444): a label becomes a
  // display name and a value free text, so control, bidi-override and invisible
  // characters are stripped from both.
  final userFieldPlan = planCcUserFields([
    for (final field in record.userFields)
      CcUserField(
        label: _sanitizeLine(field.label) ?? '',
        value: sanitizeImportedText(field.value).trim(),
        labelWasBlank: field.labelWasBlank,
      ),
  ]);
  issues.addAll(userFieldPlan.issues);
  // A user field labelled "Tempo" (in any case) on an English dance is its
  // tempo when the value is a whole number from 30 to 300
  // (`danceTempoFromImport`, #2969), and then is not kept as a custom field
  // as well. Any other value, or another form's, stays a custom field, as
  // before the field existed, so nothing the file states is lost. Only the
  // first such field that reads is taken.
  final tempoUserField = formHasTempo(form)
      ? userFieldPlan.fields.firstWhereOrNull(
          (field) =>
              field.label.toLowerCase() == 'tempo' &&
              danceTempoFromImport(field.value) != null,
        )
      : null;

  // Notes: the caller's own calling notes, Music, an unmapped-type note, any
  // extra source notes, the other notes, an "and others" credit (#1976), and
  // last the non-link source, as the Caller's Box and ContraDB importers end
  // with "Imported from …" (#1974).
  final notes = _joinNotes([
    if ((record.callingNotes ?? '').trim().isNotEmpty)
      record.callingNotes!.trim(),
    if ((record.music ?? '').trim().isNotEmpty)
      'Music: ${record.music!.trim()}',
    ?titleNote,
    ?typeNote,
    if ((record.progressionOther ?? '').trim().isNotEmpty)
      'Progression: ${record.progressionOther!.trim()}',
    if ((record.notes ?? '').trim().isNotEmpty) record.notes!.trim(),
    if ((record.otherNotes ?? '').trim().isNotEmpty)
      'Other notes: ${record.otherNotes!.trim()}',
    if (hadOthers)
      authorNames.isEmpty
          ? 'Choreography: others, not named'
          : 'Choreography: ${authorNames.join(', ')} and others',
    if ((record.from ?? '').trim().isNotEmpty) 'Source: ${record.from!.trim()}',
  ]);

  // Links: source and video URLs, and the dance's Caller's Box page (#1974).
  // A URL the file repeats is linked once.
  final mintLinkId = newId ?? uuidV4;
  final callersBoxUrl = callersBoxDanceUrl(record.callersBoxId);
  final linked = <String>{?callersBoxUrl};
  final links = <DanceLink>[
    for (final url in record.sourceUrls.map(ccLinkUrl).nonNulls)
      if (linked.add(url))
        DanceLink(id: mintLinkId(), kind: LinkKind.source, url: url),
    if (callersBoxUrl != null)
      DanceLink(
        id: mintLinkId(),
        kind: LinkKind.source,
        url: callersBoxUrl,
        label: "The Caller's Box",
      ),
    for (final url in record.videoUrls.map(ccLinkUrl).nonNulls)
      if (linked.add(url))
        DanceLink(id: mintLinkId(), kind: LinkKind.video, url: url),
  ];

  // A published source: its id is a placeholder the importer resolves to a
  // matched or created [PublishedSource] at commit, as for user fields.
  final reference = _sanitizeLine(record.reference);
  final citations = [
    if (reference != null)
      SourceCitation(
        sourceId: ccPublishedSourcePlaceholderId(reference),
        page: _sanitizeLine(record.pageNumber),
      ),
  ];

  // Body → figures (design §2). An English dance's lines go to the ECD
  // grammar instead ([_ecdLineFigures]); the rest of this comment is contra's
  // and square's path. Each `(beats) text` line has its leading beats
  // prefix peeled off ([splitCcBeatPrefix], which accepts a lone `(16)` or a
  // compound `(4,12)`) and is then routed through the shared free-text FAN-OUT
  // ([parseFigureLinesFanOut]): the line is attempted against each source
  // front-end in precedence order (ContraDB > TCB > CC) and the best structuring
  // wins. A compound prefix's total is applied per [_allocateCompoundBeats] —
  // kept whole on a single figure, distributed across a clean split. Every line
  // with content after scrubbing is retained — recognised moves structure into
  // taxonomy figures, the rest as [CustomOrigin.importGap] customs
  // (parse-never-fails); a line that is empty after scrubbing yields nothing
  // (nothing to store). The fan-out applies the core `scrubFigureText`
  // chokepoint internally, and the TCB attempt `;`-splits a compound line into
  // multiple figures. A line the fan-out misses gets one more attempt from
  // [_retryHyphenatedHand], and then may split at its commas
  // ([splitCallersCompanionCommaLine]). Section labels are NOT embedded in the
  // figure text (they derive from cumulative beats), so the section label is
  // not prefixed.
  // An English dance's tune meter and key, from the Music text ("Key: G,
  // Meter: 2/2"); a leading bar range counts in bars of that meter.
  // A meter or key the Music does not state may follow the date padded onto
  // the Name ("Gypsy Round, The      1979    Am 3/4").
  final music = form == DanceForm.ecd
      ? _ccEcdMeterAndKey(record.music, nameTail)
      : (meter: '', key: '');
  final meter = music.meter;
  final barBeats = ecdBeatsPerBar(meter);
  var countedBarsUnstated = false;
  final figures = <Figure>[];
  // Each section's label and the beats its figures count, from which an
  // English dance's named phrases are found ([ecdPhraseStructureFor]).
  final sectionBeats = <EcdSectionBeats>[];
  // An English line is read by the ECD grammar, never as a contra move
  // (ADR-006 §5.1), so its cache entry is kept apart from contra's. Each
  // reading is the line's in a dance of that form, cached as such.
  final ecd = form == DanceForm.ecd;
  final ring = ecd
      ? ecdRingDancers(formation.shape, detail: formation.detail)
      : null;
  final bar = ecd ? barBeats.beatsPerBar : null;
  // [line] read as a line of an English dance in a ring of [ringDancers]
  // dancers, with the meter's [beatsPerBar].
  List<Figure> readEnglish(String line, {int? ringDancers, int? beatsPerBar}) {
    final cached = lineCache?.lookup(
      line,
      ecd: true,
      ringDancers: ringDancers,
      beatsPerBar: beatsPerBar,
    );
    if (cached != null) return cached;
    // `(4) First corners trade by right  (4) Second corners trade by
    // right`: each count starts a figure of its own, and each piece is
    // read as a line of its own.
    final read = [
      for (final piece in splitCcEcdCountedLine(
        line,
        beatsPerBar: barBeats.beatsPerBar,
      ))
        ..._ecdPieceFigures(piece, ringDancers: ringDancers, meter: meter),
    ];
    lineCache?.remember(
      line,
      read,
      ecd: true,
      ringDancers: ringDancers,
      beatsPerBar: beatsPerBar,
    );
    return read;
  }

  // [line] read as a line of a contra or square dance.
  List<Figure> readContra(String line) {
    final cached = lineCache?.lookup(line);
    if (cached != null) return cached;
    final prefix = splitCcBeatPrefix(line);
    final first = parseFigureLinesFanOut(
      prefix.text,
      beats: prefix.beats,
      laterClausesShareLineCount: true,
    );
    final produced =
        _retryHyphenatedHand(prefix.text, prefix.beats, first) ?? first;
    // A line that names several figures separated by commas is split only
    // when it did not read whole, or read with a note holding its last piece
    // (#1975); the split shares out the beats itself.
    final split =
        produced.any((f) => f.isCustom) ||
            noteSwallowsPieces(prefix.text, produced)
        ? splitCallersCompanionCommaLine(
            prefix.text,
            beats: prefix.beats,
            parts: prefix.parts,
          )
        : null;
    final allocated = withBeatImpliedBalance(
      prefix.text,
      split ?? _allocateCompoundBeats(produced, prefix.parts),
    );
    lineCache?.remember(line, allocated);
    return allocated;
  }

  // [line] read as a square call's name ([readTypedSquareCall], ADR-010 §9),
  // after its `(8)` count, which the call takes, as [readContra] reads it.
  List<Figure> readSquare(String line) {
    final prefix = splitCcBeatPrefix(line);
    return [
      ?readTypedSquareCall(
        prefix.text,
        beats: prefix.beats,
        registry: squareRegistry,
      ),
    ];
  }

  // [text], one unread side of a contra dance's meanwhile, read on its own
  // by the dance's lenders as a line its own reading leaves unread is
  // ([readUnreadLine]), each given the side's words and [beats] (none: the
  // meanwhile holds the line's count) where a line's count is read off its
  // `(8)` prefix. The English reading is the one every import reads a side
  // with ([readEcdLineFigures]), not this import's reading of a line
  // ([_ecdLineFigures]), which would make one sequence, with one `4` for
  // its note, of the side `Women set (4); turn single right (4)`:
  // [readEcdLineFigures] reads those words as two figures, which is no
  // side, and it stays text here as in the other imports. It has no ring of
  // dancers and no meter, as a contra dance gives it neither. Never cached:
  // a side is not a line ([CcFigureLineCache]).
  List<Figure>? readSide(String text, int beats) => readUnreadLine(
    form,
    line: text,
    counterparts: counterparts,
    (grammar) => switch (grammar.form) {
      DanceForm.ecd => readEcdLineFigures(text, beats: beats),
      // No square grammar yet (ADR-007 §9, phase 3).
      DanceForm.square => [
        ?readTypedSquareCall(text, beats: beats, registry: squareRegistry),
      ],
      // Contra lends a contra dance nothing.
      DanceForm.contra => const [],
    },
  );

  // [side], one side of a `while` line, read as a line of its own.
  List<Figure> readAlone(String side) {
    final own = ecd
        ? readEnglish(side, ringDancers: ring, beatsPerBar: bar)
        : readContra(side);
    return leavesLineUnread(own) ? readSide(side, 0) ?? own : own;
  }

  for (final section in record.body) {
    final firstFigure = figures.length;
    for (final rawLine in section.lines) {
      final line = form == DanceForm.contra
          ? _withCountInFront(rawLine.trim())
          : rawLine.trim();
      if (line.isEmpty) continue;
      // The bars are counted after a `(8)` prefix, so look past it too, in
      // every piece the line is read as.
      if (ecd &&
          !barBeats.stated &&
          splitCcEcdCountedLine(line, beatsPerBar: barBeats.beatsPerBar).any(
            (piece) => splitEcdBarRange(splitCcBeatPrefix(piece).text) != null,
          )) {
        countedBarsUnstated = true;
      }
      // [line] read as a line of a dance of [grammar]'s form.
      List<Figure>? readAs(Taxonomy grammar) => switch (grammar.form) {
        DanceForm.ecd => readEnglish(line, beatsPerBar: barBeats.beatsPerBar),
        DanceForm.contra => readContra(line),
        // No square grammar yet (ADR-007 §9, phase 3).
        DanceForm.square => readSquare(line),
      };
      // The line kept whole as text.
      Figure asText() {
        final prefix = splitCcBeatPrefix(line);
        return customFigure(
          scrubFigureText(prefix.text),
          beats: prefix.beats,
          origin: CustomOrigin.importGap,
        );
      }

      // A square dance's own reading is a square call's name, as every text
      // import reads one ([readSquareDanceLine], ADR-010 §9); of contra's
      // grammar it keeps only what fits a square dance, contra's stand still
      // and a line's split into unread sides ([squareDanceOwnFigures]), so
      // contra's figures come only through the contra lender, as borrowed
      // figures (the maintainer, 14 December 2026, #2903: these importers
      // move to the common rule with the flip).
      final own =
          readSquareDanceLine(form, readAs, counterparts: counterparts) ??
          switch (form) {
            DanceForm.ecd => readEnglish(
              line,
              ringDancers: ring,
              beatsPerBar: bar,
            ),
            DanceForm.contra => readContra(line),
            DanceForm.square => squareDanceOwnFigures(readContra(line), asText),
          };
      // A line the dance's own reading leaves unrecognized is read as every
      // text import reads one ([readUnreadLine]): as a lending form's line,
      // kept as that form's figures when the whole line reads and none is
      // shadowed in the dance (ADR-010 §4.4): a contra dance's `(8) Siding`
      // is ECD's siding. A contra dance gives an English reading no ring of
      // dancers to count a circle's places by. A contra dance's line that
      // is not borrowed whole has each unread side of a meanwhile (`A || B`,
      // `A while B`) read the same way on its own ([withBorrowedSides]), and a
      // `while` line neither side of which reads is one text. A
      // square dance's sides stay as they were read (ADR-010 §9, "Per-side
      // borrowing in every import").
      // A contra dance's line that only says which way the dancers face is
      // not borrowed ([isBorrowedFacingLine]).
      var read = own;
      if (leavesLineUnread(own)) {
        final borrowed = readUnreadLine(
          form,
          line: line,
          counterparts: counterparts,
          readAs,
        );
        if (borrowed != null && !isBorrowedFacingLine(form, borrowed)) {
          read = borrowed;
        } else if (form == DanceForm.contra) {
          read = withBorrowedSides(own, readSide);
        }
        read = withUnreadWhileWhole(read, line, asText, alone: readAlone);
      }
      if (form == DanceForm.contra) {
        addContraLine(figures, read);
      } else {
        figures.addAll(read);
      }
    }
    final beats = figures
        .skip(firstFigure)
        .fold(0, (sum, figure) => sum + figure.beats);
    sectionBeats.add((
      label: section.label,
      beats: beats,
      // The figures count every count the lines state, and no more: a count
      // lost in a line kept as text, or a figure's default count where its
      // line states none, leaves the section's bars unknown.
      counted:
          form == DanceForm.ecd &&
          beats ==
              section.lines.fold(
                0,
                (sum, line) => sum + ecdStatedBeats(line, barBeats.beatsPerBar),
              ),
    ));
  }

  final dance = Dance(
    id: (newId ?? uuidV4)(),
    title: title,
    form: form,
    formation: formation,
    progression: progression,
    mixer: mixer,
    repeatOrder: repeatOrder,
    figures: figures,
    callingNotes: notes,
    difficultyLevelId: difficultyLevelId,
    mixedLevel: mixedLevel,
    rating: rating,
    links: links,
    sourceCitations: citations,
    tempo: tempoUserField == null
        ? null
        : danceTempoFromImport(tempoUserField.value),
    customFields: [
      for (final field in userFieldPlan.fields)
        if (!identical(field, tempoUserField))
          CustomFieldValue(
            fieldId: ccUserFieldPlaceholderId(field.key, field.label),
            value: field.value,
          ),
    ],
    composedOn: composedOn,
    revisedOn: revisedOn,
    meter: meter,
    musicalKey: music.key,
    phraseStructure: form == DanceForm.ecd
        ? ecdPhraseStructureFor(
            sectionBeats,
            beatsPerBar: barBeats.beatsPerBar,
            meterStated: barBeats.stated,
          )
        : '',
    createdAt: now,
    updatedAt: now,
  );
  // A meter kept but not stated names meters of different bars (#2365).
  if (countedBarsUnstated && meter.isNotEmpty) {
    issues.add(
      const ImportIssue(
        severity: ImportIssueSeverity.info,
        code: 'cc_bars_meter_mixed',
        message:
            'The dance counts in bars but its Music names meters of '
            'different bar lengths; each bar was counted as 2 beats.',
      ),
    );
  } else if (countedBarsUnstated) {
    issues.add(
      const ImportIssue(
        severity: ImportIssueSeverity.info,
        code: 'cc_bars_meter_unstated',
        message:
            'The dance counts in bars but its Music states no meter; each '
            'bar was counted as 2 beats.',
      ),
    );
  }

  return CcDanceMapping(
    dance: dance,
    issues: issues,
    authorNames: authorNames,
    difficultyLevelLabel: difficultyLevelLabel,
  );
}

/// The parsed result of peeling a body line's leading beats prefix: the [beats]
/// total, the ordered per-move [parts] the prefix stated, and the residual
/// [text].
///
/// [parts] is empty for a bare/absent or malformed prefix and single-element for
/// a lone `(16)`; it holds one entry per comma-separated group for a compound
/// `(4,12)`. The allocation step ([_allocateCompoundBeats]) uses it to decide
/// whether the total rides on one figure or is distributed across a clean split.
typedef CcBeatPrefix = ({int beats, List<int> parts, String text});

/// Longest digit run we will read for a single beat group. Mirrors the 4-digit
/// inline-beat cap in `free_text_entry.dart` (`_maxInlineBeatDigits`): anything
/// longer is not treated as a beat count, so a hostile/absurd value can never
/// overflow an int or drive downstream duration math off the rails. Full OWASP
/// limits for the CC tables are #561's job; this mirrors the existing spirit.
const int _maxCcBeatDigits = 4;

/// A leading beats prefix: a lone `(16)` or a compound `(4,12)` / `(4, 12)`
/// (whitespace-tolerant), each group a bounded digit run. A prefix that is
/// absent or malformed (`()`, `(x)`, `(4,)`, `(,12)`) simply does not match and
/// is left as ordinary text.
final RegExp _ccBeatPrefix = RegExp(
  '^\\(\\s*(\\d{1,$_maxCcBeatDigits}(?:\\s*,\\s*\\d{1,$_maxCcBeatDigits})*)\\s*\\)'
  '\\s*(.*)\$',
);

/// [line] with a count written after it put in front, where every reader looks
/// for one: `Circle Left (8 beats)` is `(8) Circle Left` ([takeCountAfter]).
String _withCountInFront(String line) {
  final prefix = splitCcBeatPrefix(line);
  final counted = takeCountAfter(prefix.text, prefix.beats);
  if (counted.text == prefix.text) return line;
  final count = prefix.beats == 0
      ? '(${counted.beats}) '
      : line.substring(0, line.length - prefix.text.length);
  return '$count${counted.text}';
}

/// Splits a body line's leading beats prefix from its text.
///
/// Accepts a lone `(16)`, a **compound** `(4,12)` / `(4, 12)` (whitespace-
/// tolerant, each group ≤ 4 digits), and a bare/absent prefix (beats `0`). A
/// **malformed** prefix (`()`, `(x)`, `(4,)`, `(,12)`) does not match and is
/// treated as ordinary text — the whole line is returned with beats `0` and no
/// parts. Never throws (`parse-never-fails`).
///
/// The returned [CcBeatPrefix.beats] is the **sum** of a compound prefix's
/// [CcBeatPrefix.parts] (`(4,12)` → `16`, parts `[4, 12]`); how that total is
/// applied to the resulting figure(s) — kept whole for a single move or
/// distributed across a clean split — is decided by [_allocateCompoundBeats].
@visibleForTesting
CcBeatPrefix splitCcBeatPrefix(String line) {
  final match = _ccBeatPrefix.firstMatch(line);
  if (match == null) return (beats: 0, parts: const <int>[], text: line);
  final parts = [
    for (final g in match.group(1)!.split(',')) int.parse(g.trim()),
  ];
  final total = parts.fold<int>(0, (sum, p) => sum + p);
  final text = match.group(2)!.trim();
  // An empty text after a lone "(16)" keeps the beats but stores the original
  // line so nothing is silently dropped.
  return (beats: total, parts: parts, text: text.isEmpty ? line : text);
}

/// Applies a compound prefix's per-move [parts] to the [figures] the fan-out
/// produced for one body line.
///
/// **Compound-beat semantics (#560).** A compound prefix `(a,b,…)` states the
/// per-move beats of a single source line whose **sum** is the line's total:
/// - a line that structures as a **single** figure (the common case — e.g.
///   `(4,12) neighbors balance and swing` is one swing with a balance prefix)
///   carries the **total** (the sum is already on that lone figure, so it is
///   left untouched);
/// - a line that the fan-out cleanly **splits** into exactly as many non-custom
///   figures as there are parts has each part **distributed** to the
///   corresponding figure, in order;
/// - **any other case** (part-count ≠ figure-count, or a custom fallback) keeps
///   the fan-out's own allocation, which rides the total on the first figure
///   (the shared splitter's Option A). That is always lossless w.r.t. the
///   cumulative total — it never invents an allocation the source did not state.
List<Figure> _allocateCompoundBeats(List<Figure> figures, List<int> parts) {
  if (parts.length < 2 ||
      figures.length != parts.length ||
      figures.any((f) => f.isCustom)) {
    return figures;
  }
  return [
    for (var i = 0; i < figures.length; i++) _withBeats(figures[i], parts[i]),
  ];
}

/// Returns [figure] with its beats set to [beats], preserving the convention
/// that a `0` (absent) count is not stored in `params`.
Figure _withBeats(Figure figure, int beats) {
  final params = {...figure.params};
  if (beats > 0) {
    params['beats'] = beats;
  } else {
    params.remove('beats');
  }
  return figure.copyWith(params: params);
}

/// One `left-hand`/`right-hand` token, matched case-insensitively, with the
/// word after it (if any) captured but not consumed, so a second token is
/// still counted. Punctuation between them is skipped, since the parser strips
/// it from the token's edge (`right-hand, lady` reads as `right-hand lady`).
final RegExp _hyphenatedHand = RegExp(
  r'\b(left|right)-hand\b(?=(?:[.,;:!]*\s+(\S+))?)',
  caseSensitive: false,
);

/// The punctuation the parser strips from each word's edges.
final RegExp _edgePunct = RegExp(r'^[.,;:!]+|[.,;:!]+$');

/// Whether [word], the word after a `<side>-hand` token, makes that token
/// name something other than a hand: a diagonal (`on right-hand diagonal`) or
/// a dancer by position (square dance's `right-hand lady`, `left-hand
/// neighbor`). The word is scrubbed on its own, its edge punctuation dropped,
/// and looked up in [dancerWords], so `lady`/`lark` count through their role
/// tokens.
///
/// Any dancer word counts, not only role nouns, so `left-hand partner
/// allemande` stays custom too: a hand followed by a dancer can be either
/// that dancer by position or that dancer by that hand, and the line does not
/// say which.
bool _qualifiesNextWord(String? word) {
  if (word == null) return false;
  final read = scrubFigureText(word).toLowerCase().replaceAll(_edgePunct, '');
  return read == 'diagonal' || dancerWords.containsKey(read);
}

/// Caller's Companion's catch-all for a hyphenated hand (#1908): re-reads a
/// body line the fan-out missed with its `<side>-hand` token as the bare side,
/// so `Left-hand allemande` reads as `Left allemande` does. Returns the retried
/// figures, or null to keep [first].
///
/// Taken only when [first] is a miss (so a line that structures today keeps
/// its reading and its note's words), the line has exactly one such token and
/// it does not qualify the next word ([_qualifiesNextWord]), and the retry is
/// one plain figure with no note whose `hand` is that side. The hand check
/// rules out readings that take the side as something else (`left circle`
/// reads it as a direction, `left star promenade` as the center's hand), and the
/// next-word check rules out a side that belongs to a diagonal or a dancer,
/// which the hand check cannot see (`allemande your right lady` reads as
/// `role2s`, hand right). A note would hold the rewritten words rather than
/// the line's own.
///
/// CC-only by design; see [callersCompanionFigureFrontEnd].
List<Figure>? _retryHyphenatedHand(String text, int beats, List<Figure> first) {
  if (first.isEmpty || !first.every((f) => f.isCustom)) return null;
  final hands = _hyphenatedHand.allMatches(text).take(2).toList();
  if (hands.length != 1) return null;
  final hand = hands.single;
  if (_qualifiesNextWord(hand[2])) return null;
  final side = hand[1]!;
  final retried = parseFigureLinesFanOut(
    text.replaceRange(hand.start, hand.end, side),
    beats: beats,
  );
  if (retried.length != 1) return null;
  final f = retried.single;
  if (f.isCustom || f.isContainer || f.note != null) return null;
  return f.params['hand'] == side.toLowerCase() ? retried : null;
}

/// Reads a CC `Level` into a shipped difficulty-level id, the mixed-level
/// flag, and the label the pipeline matches against the receiver's levels.
///
/// CC's `Level` is a multi-select and stores each checked value on its own
/// line (#1973). One value (or several that are the same step) maps to a
/// shipped level as before, `Easy` to Beginner. Several steps name a level of
/// their own, "Easy/Intermediate", lowest first on CC's scale
/// ([ccLevelScale]); it is left unset here, with a [ccNewLevelIssueCode] issue,
/// and the pipeline reuses a level of that name while the `.USR` importer
/// creates one that does not exist yet.
({String? id, bool mixed, String? label}) _mapLevel(
  String? raw,
  List<ImportIssue> issues,
) {
  final values = [
    for (final value in (raw ?? '').split(_lineBreak))
      if (value.trim().isNotEmpty) value.trim(),
  ];
  if (values.isEmpty) return (id: null, mixed: false, label: null);
  // Joined, not raw: a message or label never carries a line break.
  final written = values.join('/');
  if (written.toLowerCase().contains('mix')) {
    return (id: null, mixed: true, label: written);
  }
  final steps = <int>{};
  for (final value in values) {
    final step = _ccLevelStep(value);
    if (step == null) {
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'cc_unmapped_level',
          message: 'Level "$written" is unrecognized; left unspecified.',
        ),
      );
      return (id: null, mixed: false, label: written);
    }
    steps.add(step);
  }
  if (steps.length == 1) {
    final id = switch (steps.single) {
      0 || 1 => DifficultyLevel.beginnerId,
      2 => DifficultyLevel.intermediateId,
      _ => DifficultyLevel.advancedId,
    };
    return (id: id, mixed: false, label: values.first);
  }
  final name = ([...steps]..sort()).map((s) => ccLevelScale[s]).join('/');
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.info,
      code: ccNewLevelIssueCode,
      message: 'Level "$name" is added as a difficulty level of its own.',
      // Safe to show: built only from [ccLevelScale]'s own names.
      data: {'level': name},
    ),
  );
  return (id: null, mixed: false, label: name);
}

final RegExp _lineBreak = RegExp(r'\r\n|\r|\n');

/// Caller's Companion's level scale, lowest first (#1973). A combined level
/// is named from these and placed among the receiver's levels by them
/// ([ccLevelScaleKey]).
const List<String> ccLevelScale = [
  'Beginner',
  'Easy',
  'Intermediate',
  'Advanced',
];

/// The key two level names match on when a CC combined level is reused
/// (#1973): case and spacing are ignored, so a hand-made "easy / intermediate"
/// is the imported "Easy/Intermediate".
String ccLevelNameKey(String label) =>
    label.replaceAll(RegExp(r'\s+'), '').toLowerCase();

/// The [ImportIssue] code on a draft whose CC level combines several steps
/// and names a level that is not resolved yet (#1973).
const String ccNewLevelIssueCode = 'cc_new_level';

/// The step on [ccLevelScale] a CC level value names, or null. The synonyms
/// are the ones a single value has always mapped.
int? _ccLevelStep(String value) => switch (value.toLowerCase()) {
  'beginner' || 'novice' || 'basic' => 0,
  'easy' => 1,
  'intermediate' || 'medium' || 'moderate' => 2,
  'advanced' || 'hard' || 'challenging' || 'difficult' || 'expert' => 3,
  _ => null,
};

/// Where [level] sits on [ccLevelScale], or null when it says nothing about
/// that: the shipped levels by id (whatever they are now called), and a level
/// named from scale steps ("Easy/Intermediate") at the middle of its span.
double? ccLevelScaleKey(DifficultyLevel level) {
  switch (level.id) {
    case DifficultyLevel.beginnerId:
      return 0;
    case DifficultyLevel.intermediateId:
      return 2;
    case DifficultyLevel.advancedId:
      return 3;
  }
  final steps = <int>[];
  for (final part in level.label.split('/')) {
    final index = ccLevelScale.indexWhere(
      (step) => step.toLowerCase() == part.trim().toLowerCase(),
    );
    if (index < 0) return null;
    steps.add(index);
  }
  steps.sort();
  return (steps.first + steps.last) / 2;
}

/// Returns whether [raw] still names [level] in the receiver's active
/// vocabulary. Legacy aliases are accepted only while a shipped entry retains
/// its shipped label; a renamed shipped entry must not silently absorb the old
/// meaning.
bool callersCompanionDifficultyLabelMatches(
  String? raw,
  DifficultyLevel level,
) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (value.isEmpty) return false;
  if (value == level.label.trim().toLowerCase()) return true;
  final shipped = DifficultyLevel.knownForId(level.id);
  if (shipped == null ||
      level.label.trim().toLowerCase() != shipped.label.toLowerCase()) {
    return false;
  }
  return switch (level.id) {
    DifficultyLevel.beginnerId => {
      'beginner',
      'easy',
      'novice',
      'basic',
    }.contains(value),
    DifficultyLevel.intermediateId => {
      'intermediate',
      'medium',
      'moderate',
    }.contains(value),
    DifficultyLevel.advancedId => {
      'advanced',
      'hard',
      'challenging',
      'difficult',
      'expert',
    }.contains(value),
    _ => false,
  };
}

/// [line] split before each count in brackets (`(4)`) or bar range in
/// brackets (`(5-8)`) that comes after its start and is followed by words:
/// `(4) First Corner Set  (4) Turn single right` is two pieces, each read as
/// a line of its own with its own count. Only a line that itself starts with
/// a count (`(4)`, `(1-2)`, `1-4`, after a section label `A1`) is split, since
/// only there do its counts lead their figures: in `Set (4) Turn single (2)`
/// each count follows its figure, and a split would give it to the next one.
/// A count that ends a piece (`… into (6) (3-4) Ladies …`) stays with the
/// words before it. A line with no such count is one piece, itself. A prefix that counts the whole line,
/// the total of the counts after it (`(16) 1-4 partners set (5-8) turn
/// single` at two beats a bar, [beatsPerBar]), is dropped rather than read
/// as the first piece's count, when the first piece starts with a bar range
/// of its own and the line splits at a further bracketed range (`(5-8)`).
/// Over a line that does not split (`(16) 1-4 circle left (8) circle
/// right`) the prefix is kept in its text.
///
/// The English path only: a contra line keeps its single-line reading
/// (comma splitting, [splitCallersCompanionCommaLine]).
List<String> splitCcEcdCountedLine(String line, {int beatsPerBar = 2}) {
  if (!_ccLeadingCount.hasMatch(line)) return [line];
  var source = line;
  final prefix = splitCcBeatPrefix(line);
  // Only when the first piece has a count of its own, a bar range: in
  // `(4) X  (4) Y` the prefix is X's.
  if (prefix.beats > 0 &&
      splitEcdBarRange(prefix.text) != null &&
      // The pattern the line is then split by: a line counted in bars
      // splits only at further ranges.
      _ccMidLineRange.hasMatch(prefix.text) &&
      ecdStatedBeats(prefix.text, beatsPerBar) == prefix.beats) {
    source = prefix.text;
  }
  // A line counted in bars splits only at its further bar ranges: a count in
  // beats inside it (`(5-8) join R hands (5) then L hands (6)`) or right
  // after its range (`1-4 (6) circle left`) is part of its words.
  final inBars = splitEcdBarRange(splitCcBeatPrefix(source).text) != null;
  final raw = source
      .split(inBars ? _ccMidLineRange : _ccMidLineCount)
      .map((piece) => piece.trim())
      .where((piece) => piece.isNotEmpty);
  // A piece with no words of its own (a section label, `A1 (1-4) …`, or
  // only counts) is part of the piece after it.
  final pieces = <String>[];
  var carry = '';
  for (final piece in raw) {
    final joined = carry.isEmpty ? piece : '$carry $piece';
    if (_ccPieceHasWords(piece)) {
      pieces.add(joined);
      carry = '';
    } else {
      carry = joined;
    }
  }
  if (carry.isNotEmpty) {
    if (pieces.isEmpty) return [line];
    pieces[pieces.length - 1] = '${pieces.last} $carry';
  }
  return pieces.isEmpty ? [line] : pieces;
}

/// Whether [piece] has words besides a section label (`A1`) and its counts.
bool _ccPieceHasWords(String piece) => _ccPieceWord.hasMatch(
  piece.replaceFirst(_ccLeadingLabel, '').replaceAll(_ccCounts, ' '),
);

final RegExp _ccLeadingLabel = RegExp(
  r'^\s*[A-Da-d]\d{0,2}(?:\s*&\s*[A-Da-d]?\d{1,2})?\b',
);

/// The count a line's text starts with, after an optional section label
/// (`A1`, `a1`, `A1&A2`, `A1:`, as [splitEcdBarRange] takes them): a count or
/// compound count in brackets (`(4)`, `(4,4)`), or a bar range alone or in
/// brackets (`1-4`, `(5-8)`).
final RegExp _ccLeadingCount = RegExp(
  r'^\s*(?:(?:[ABCD][1-4]?|[abcd][1-4])'
  r'(?:\s*&\s*[ABCDabcd]?[1-4])?(?:\s*:\s+|\s+))?'
  r'(?:\(\s*\d{1,4}(?:\s*(?:,\s*\d{1,4}|[-–—]\s*\d{1,3}))*\s*\)'
  r'|\d{1,3}\s*[-–—]\s*\d{1,3}(?![\w/]|[.-]\d))',
);
final RegExp _ccCounts = RegExp(r'[(\[][^)\]]*[)\]]|\d+');
final RegExp _ccPieceWord = RegExp('[A-Za-z]');

/// A gap before a bracketed count (`(4)`) or bar range (`(5-8)`) followed by
/// a space and a word, not at the start of the line. A word that says what
/// else the number counts, so that it is no count of beats (`circle (3)
/// hands round`, `cast (2) places`, `slip (8) steps`, `lead up (2) doubles`,
/// `hey for three (3) dancers`, `turn (1) and a half`), keeps the number in
/// the words ([_ccCountedWords]).
final RegExp _ccMidLineCount = RegExp(
  r'(?<=\S)\s+(?=\(\s*\d{1,3}(?:\s*[-–—]\s*\d{1,3})?\s*\)\s+'
  '(?!$_ccCountedWords)[A-Za-z])',
  caseSensitive: false,
);

/// [_ccMidLineCount] for a bracketed bar range only.
final RegExp _ccMidLineRange = RegExp(
  r'(?<=\S)\s+(?=\(\s*\d{1,3}\s*[-–—]\s*\d{1,3}\s*\)\s+'
  '(?!$_ccCountedWords)[A-Za-z])',
  caseSensitive: false,
);

/// The words after a bracketed number that say it counts something other
/// than beats, as a pattern: hands, places, steps, doubles, dancers and the
/// like, or the half or quarter of a turn. The words added for steps and
/// dancers leave out those that start figures: a dancer word (`(4) Ladies
/// cross`) and the singular of a step (`(8) Slip left`, `(8) Double figure
/// eight`, `(4) Step right`). Some of the older words can start one too
/// (`Hands across`, `Change places`, `Couples cross`), so a count before such
/// a figure stays in the words of the piece before it: the line is not split
/// there, though it still splits at its other counts.
const String _ccCountedWords =
    r'(?:hands?|places?|times?|couples?|bars?|beats?|changes?|steps|slips'
    r'|doubles|singles|dancers?|people|persons?|rounds|circuits?'
    r'|and\s+(?:a\s+)?(?:half|quarter))\b';

/// The figures of one [piece] of an English line ([splitCcEcdCountedLine]),
/// read as a whole line is: its `(8)` prefix, then [_ecdLineFigures].
List<Figure> _ecdPieceFigures(String piece, {int? ringDancers, String? meter}) {
  final prefix = splitCcBeatPrefix(piece);
  return _ecdLineFigures(
    prefix.text,
    prefix.beats,
    prefix.parts,
    line: piece,
    ringDancers: ringDancers,
    meter: meter,
  );
}

/// The figures of one body line of an English dance, read by the ECD grammar
/// ([parseEcdFigureLine]). A compound prefix (`(4,4)`) whose parts match the
/// steps of the sequence the line reads, and add up to its count (a bar range
/// may count it otherwise), keeps each part on its step, as
/// [_allocateCompoundBeats] does for contra's split figures; otherwise the
/// total is the figure's span. None of contra's other retries apply: they
/// read contra's grammar.
///
/// A prefix count (`(6)`, `(4,4)`) that disagrees with the line's bar range
/// keeps the whole [line] as text, prefix included, with the bars' count:
/// the bars win, and the disagreement stays visible, as for a count written
/// after the range ([ecdRestStatesBeats]).
List<Figure> _ecdLineFigures(
  String text,
  int beats,
  List<int> parts, {
  required String line,
  int? ringDancers,
  String? meter,
}) {
  final bars = beats > 0 ? ecdBarCount(text, meter: meter) : null;
  if (bars != null && bars.beats != beats) {
    return [
      customFigure(
        scrubFigureText(line),
        beats: bars.beats,
        origin: CustomOrigin.importGap,
      ),
    ];
  }
  final figure = parseEcdFigureLine(
    text,
    beats: beats,
    ringDancers: ringDancers,
    meter: meter,
  );
  if (figure == null) return const [];
  if (parts.length >= 2 &&
      figure.isSequence &&
      figure.subFigures.length == parts.length &&
      parts.every((part) => part >= 0 && part <= 64) &&
      // A bar range counts the line over the prefix (the bars are the
      // count), and parts that no longer add up to it would contradict it.
      parts.fold(0, (sum, part) => sum + part) == figure.params['beats']) {
    final steps = [
      for (var i = 0; i < parts.length; i++)
        _withBeats(figure.subFigures[i], parts[i]),
    ];
    return [
      figure.copyWith(
        params: {...figure.params, 'figures': List<Figure>.unmodifiable(steps)},
      ),
    ];
  }
  return [figure];
}

/// An English dance's meter and key: each from its [music] text
/// ([ccMusicMeterAndKey]) or, when that states none, from what its Name's
/// [nameTail] says after the date ([ccNameTailAfterDate]).
({String meter, String key}) _ccEcdMeterAndKey(
  String? music,
  String? nameTail,
) {
  final fromMusic = ccMusicMeterAndKey(music);
  if (nameTail == null ||
      (fromMusic.meter.isNotEmpty && fromMusic.key.isNotEmpty)) {
    return fromMusic;
  }
  final fromTitle = ccMusicMeterAndKey(ccNameTailAfterDate(nameTail));
  return (
    meter: fromMusic.meter.isNotEmpty ? fromMusic.meter : fromTitle.meter,
    key: fromMusic.key.isNotEmpty ? fromMusic.key : fromTitle.key,
  );
}

/// The tune [music] text's meter (`2/2`, `6/8`) and key (`G`, `Dm`, `Bb`),
/// each `''` when it does not state one. Caller's Companion keeps both in its
/// free-text Music field, written `Key: G, Meter: 2/2`, `Key D Meter 3/4` or
/// `Em 6/8`. A number after a track, disc or page word (`Track 3/4 of CD`) is
/// no meter, and an opening `A` before a meter and a word in lower case or a
/// kind of tune (`A 3/2 hornpipe`, `A 3/2 Hornpipe`) is the article, not the
/// key, which such a text may give as `in G`: `A 6/8` alone, or
/// `A 6/8 Trad.`, still reads key A. A meter after its own word
/// (`Meter 3/2 of Playford`) is always the meter. A text naming meters of
/// different bars (`Meter: 3/4 and 6/8`, #2365) keeps them as written, from
/// the first to the last (`3/4 and 6/8`), which [ecdBeatsPerBar] reads as
/// stating no meter; meters of the same bar (`2/2 or 6/8`) keep the first.
/// Bounded to [kMaxMusicLabelLength] characters each.
({String meter, String key}) ccMusicMeterAndKey(String? music) {
  final text = music ?? '';
  // A meter its own word names (`Meter 3/2 of Playford`) and every other
  // meter; a track or disc number (`Track 3/4 of CD`, `CD 2/3`) is no meter.
  final meters = _ccMeters(text);
  final key =
      _ccKeyWord.firstMatch(text) ??
      // `A 3/2 hornpipe` is a hornpipe, not one in A; it may say `in G`.
      (_ccArticle.hasMatch(text)
          ? _ccInKey.firstMatch(text)
          : _ccLeadingKey.firstMatch(text));
  String clip(String value) => value.length > kMaxMusicLabelLength
      ? value.substring(0, kMaxMusicLabelLength)
      : value;
  return (
    meter: _ccMeterText(text, meters),
    key: key == null ? '' : clip(key.group(1)!),
  );
}

/// Every meter in a Music [text] the bars can be counted by, in text order:
/// a meter its own word names, and any other the track and disc words leave
/// (`track 3/12` is no meter either way).
List<RegExpMatch> _ccMeters(String text) {
  final byStart = <int, RegExpMatch>{
    for (final match in _ccMeter.allMatches(text)) _ccMeterStart(match): match,
    // Keyed where the numbers start, so the numbers of a named meter, found
    // bare too, are one meter.
    for (final match in _ccNamedMeter.allMatches(text))
      _ccMeterStart(match): match,
  };
  final starts = byStart.keys.toList()..sort();
  return [
    for (final start in starts)
      if (ecdBeatsPerBar(_ccMeterOf(byStart[start]!)).stated) byStart[start]!,
  ];
}

String _ccMeterOf(RegExpMatch match) => '${match.group(1)}/${match.group(2)}';

/// Where [match]'s meter numbers start: after its word, for a named meter.
int _ccMeterStart(RegExpMatch match) =>
    match.start + match.group(0)!.indexOf(match.group(1)!);

/// The meter [meters] state in [text]: the first, when they all count the
/// same beats per bar; otherwise the text from the first to the last, as the
/// source wrote it, which states none ([ecdBeatsPerBar]). `''` for none, or
/// for meters of different bars too far apart to keep whole, since a clipped
/// text could lose all but one and read as stating it.
String _ccMeterText(String text, List<RegExpMatch> meters) {
  if (meters.isEmpty) return '';
  final first = _ccMeterOf(meters.first);
  if (ecdBeatsPerBar(meters.map(_ccMeterOf).join(' ')).stated) return first;
  final written = text
      .substring(_ccMeterStart(meters.first), meters.last.end)
      .trim();
  return written.length > kMaxMusicLabelLength ? '' : written;
}

/// A meter, but not a number after a word that numbers a recording or page
/// (`Track 3/4`, `CD #2/3`, `p. 3/4`) or one followed by `of` (`3/4 of CD 2`
/// counts tracks, not beats). One scan, with bounded look-arounds, so a long
/// Music text costs no more than a short one per character.
final RegExp _ccMeter = RegExp(
  // A digit first, so the word check runs only where a number starts.
  r'(?<![\d/])(?=\d)'
  r'(?<!\b(?:tracks?|trk|tr|cds?|discs?|disks?|side|vol|volume|no|nr|number|page|pg|p)'
  r'\s{0,3}[.:#]?\s{0,3}#?\s{0,3})'
  r'(\d{1,2})\s{0,3}/\s{0,3}(\d{1,2})(?![\d/])(?!\s{1,3}of\b)',
  caseSensitive: false,
);

/// A meter after its own word (`Meter: 3/2`, `Time 6/8`), whatever follows.
final RegExp _ccNamedMeter = RegExp(
  r'\b(?:meter|metre|time(?:\s{1,3}signature)?)\s{0,3}:?\s{0,3}'
  r'(\d{1,2})\s{0,3}/\s{0,3}(\d{1,2})(?![\d/])',
  caseSensitive: false,
);

/// A Music text that opens with the article `A` before a meter and a word in
/// lower case or a kind of tune (`A 3/2 hornpipe`, `A 6/8 Jig in G`), where
/// `A` names no key.
final RegExp _ccArticle = RegExp(
  r'^\s*A\s+\d{1,2}\s*/\s*\d{1,2}\s+'
  r'(?:[a-z]|(?:Hornpipe|Jig|Slip [Jj]ig|Reel|Waltz|Polka|March|Minuet|Air|'
  r'Strathspey|Rant|Tune|Dance|Bourr[eé]e|Gavotte|Sarabande|Slide|Triple|'
  r'Mazurka|Schottische)\b)',
);

/// A key: its note, then `m`, `minor` or `major` when it says (`E minor`,
/// `G Minor`).
///
/// The key patterns bound each run of spaces, as the meter's do: two
/// unbounded runs side by side backtrack over every split of a long run of
/// spaces in a Music text, which has no length cap.
const String _ccKey =
    r'([A-G](?:b|#|♭|♯)?(?:\s{0,3}(?:[Mm]inor|[Mm]ajor)\b|m(?![A-Za-z]))?)';
final RegExp _ccKeyWord = RegExp(
  '\\bkey\\s{0,3}:?\\s{0,3}$_ccKey(?![A-Za-z])',
  caseSensitive: false,
);

/// The key a tune is `in` (`A 6/8 jig in G`).
final RegExp _ccInKey = RegExp('\\bin\\s{1,3}$_ccKey(?![A-Za-z])');
final RegExp _ccLeadingKey = RegExp('^\\s{0,8}$_ccKey\\s{0,3}[,;]?\\s{1,3}\\d');

(DanceForm, String?) _mapForm(
  String? raw,
  List<ImportIssue> issues, {
  bool typeIsFormation = false,
}) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (value.isEmpty) return (DanceForm.contra, null);
  if (value.contains('contra')) return (DanceForm.contra, null);
  if (value.contains('square')) return (DanceForm.square, null);
  // Formation types, read into the formation instead when it is built from the
  // `.USR` columns (#1972); the text export keeps them as a note.
  if (typeIsFormation && _ccFormationTypes.contains(value)) {
    return (DanceForm.contra, null);
  }
  if (value.contains('english') || value == 'ecd') {
    return (DanceForm.ecd, null);
  }
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.info,
      code: 'cc_unmapped_type',
      message:
          'Type "${raw!.trim()}" is unrecognized; imported as a contra and '
          'preserved in the notes.',
    ),
  );
  return (DanceForm.contra, 'Type: ${raw.trim()}');
}

/// CC `Type` values that name a formation rather than a dance form.
const Set<String> _ccFormationTypes = {
  'circle mixer',
  'scatter mixer',
  'longways',
  'sicilian circle',
};

/// The repeat order a Caller's Companion square `SubType` names, such as
/// "Keeper, H S H S" or "Mixer, H H S S": the part after the first comma, its
/// spaces dropped, read as `HHSS` or `HSHS`. Anything else, or no SubType, is
/// [SquareRepeatOrder.unstated]: the SubType's wording past those two is not
/// known well enough to guess at.
SquareRepeatOrder ccSquareRepeatOrder(String? subType) {
  final comma = subType?.indexOf(',') ?? -1;
  if (subType == null || comma < 0) return SquareRepeatOrder.unstated;
  final order = subType
      .substring(comma + 1)
      .replaceAll(RegExp(r'\s+'), '')
      .toUpperCase();
  return switch (order) {
    'HHSS' => SquareRepeatOrder.headsHeadsSidesSides,
    'HSHS' => SquareRepeatOrder.headsSidesHeadsSides,
    _ => SquareRepeatOrder.unstated,
  };
}

bool _isCcMixer(CcDanceRecord r) {
  final type = r.type?.trim().toLowerCase() ?? '';
  final subType = r.subType?.trim().toLowerCase() ?? '';
  return type == 'circle mixer' ||
      type == 'scatter mixer' ||
      subType.startsWith('mixer');
}

/// [f] with [detail] appended to its own detail.
Formation _withDetail(Formation f, String? detail) {
  if (detail == null) return f;
  return Formation(
    f.shape,
    detail: f.detail == null ? detail : '${f.detail}; $detail',
  );
}

/// The formation from a `.USR`'s separate columns (#1972). `Type` and the
/// `Formation` family decide the shape; a duple minor's `ContraForm` and
/// `Direction` refine it; `FormationOther` is the detail. A family or start
/// outside the values CC offers is read as the text export's single string
/// would be, so it keeps that reading or is preserved as text.
Formation _mapFormationColumns(CcDanceRecord r, List<ImportIssue> issues) {
  String low(String? v) => v?.trim().toLowerCase() ?? '';
  final type = low(r.type);
  final family = low(r.formationFamily);
  final contraForm = low(r.contraForm);
  final direction = low(r.direction);
  final other = _sanitizeLine(r.formationOther);
  final detail = (other == null || other.isEmpty) ? null : other;

  if (type == 'circle mixer') {
    return Formation(FormationShape.circleMixer, detail: detail);
  }
  if (type == 'scatter mixer') {
    return Formation(FormationShape.scatterMixer, detail: detail);
  }
  if (type == 'longways') {
    return Formation(FormationShape.longways, detail: detail);
  }
  // Caller's Companion has no Sicilian circle family: a library gives one
  // the Sicilian Circle Type, beside the Duple Minor family it fills in by
  // default, so the Type names the shape.
  if (type == 'sicilian circle') {
    return Formation(FormationShape.sicilianCircle, detail: detail);
  }
  switch (family) {
    case 'four facing four':
      return Formation(FormationShape.fourFaceFour, detail: detail);
    case 'triplet':
      return Formation(FormationShape.triplet, detail: detail);
    case 'triple minor':
      // No triple-minor shape per start, so the start is the detail.
      final start = _sanitizeLine(r.contraForm);
      final parts = [?start, ?detail].where((p) => p.isNotEmpty);
      return Formation(
        FormationShape.tripleMinor,
        detail: parts.isEmpty ? null : parts.join('; '),
      );
    case 'square':
      return Formation(
        FormationShape.other,
        detail: detail == null ? 'Square' : 'Square; $detail',
      );
    case 'other':
      return Formation(FormationShape.other, detail: detail ?? 'Other');
    case '' when contraForm.isEmpty && detail != null:
      // Only the caller's own description: read it as the text export reads
      // its single string, as before #1972.
      return _mapFormation(r.formationOther, issues);
    case '' || 'duple minor':
      break;
    default:
      return _withDetail(_mapFormation(r.formationFamily, issues), detail);
  }
  final FormationShape shape;
  switch (contraForm) {
    case 'becket':
      shape = direction == 'ccw'
          ? FormationShape.becketCcw
          : FormationShape.becketCw;
    case 'indecent':
      shape = FormationShape.dupleIndecent;
    case 'proper':
      shape = FormationShape.dupleProper;
    case 'improper' || '':
      // No start stated defaults to improper, as the single-string path does.
      shape = direction == 'rev'
          ? FormationShape.reverseProgressionImproper
          : FormationShape.dupleImproper;
    default:
      return _withDetail(_mapFormation(r.contraForm, issues), detail);
  }
  return Formation(shape, detail: detail);
}

/// An English dance's formation: the contra shape the source gives, as the
/// ECD shape it names ([ecdFormationFromContra]). With [squareType] it is a
/// square set (or the circle of a big circle), which a square dance takes
/// too.
///
/// Improper when, and only when, the source says so, on every shape but a
/// square set (below) and a circle or scatter mixer, whose Improper is
/// Caller's Companion's default:
/// contra reads a formation that states no start as improper, but an ECD
/// dance's improper flag defaults to proper (ADR-006 §9.2 point 2), so an
/// unstated start is left proper. A square set keeps a stated start in its
/// detail instead, as it keeps the rest of what the source said. A text
/// export's "Duple Minor", which names no contra shape, is ECD's duple minor.
Formation _mapEcdFormation(
  CcDanceRecord record,
  bool usr,
  List<ImportIssue> issues, {
  required bool squareType,
}) {
  final issuesBefore = issues.length;
  final formation = _mapEcdShape(record, usr, issues);
  final family = usr ? (_sanitizeLine(record.formationFamily) ?? '') : '';
  final text = usr ? '' : (_sanitizeLine(record.formation) ?? '');
  final own = usr ? _sanitizeLine(record.formationOther) : null;
  final start = usr ? _sanitizeLine(record.contraForm) : null;
  final direction = usr ? _sanitizeLine(record.direction) : null;
  // A `.USR` with no family and no start is read from the caller's own
  // description (#1972). There the word "square" names the set only when the
  // description starts with it or names no other shape: "Sicilian circle;
  // square through to start" is a Sicilian circle, while "Four couples in a
  // square, improper" is a square set, since a start word is not a shape
  // (pre-release audit finding B-06). The text export's single string still
  // takes any "square" (implementer's call, as the finding is about `.USR`
  // own words only).
  final ownMentionsSquare =
      usr &&
      family.isEmpty &&
      start == null &&
      _ccSquareWord.hasMatch(own ?? '');
  final squareFamily = usr
      ? family.toLowerCase() == 'square' ||
            (ownMentionsSquare &&
                (!_namesShapeBesidesStart(own!) ||
                    _ccStartsWithSquare.hasMatch(own)))
      : _ccSquareWord.hasMatch(text);
  if (!squareType && !squareFamily) {
    // A description that mentions a square but names another shape keeps its
    // words in the detail, as it did while the word made it a square set.
    if (!ownMentionsSquare) return formation;
    final detail = formation.detail;
    if (detail != null && detail.contains(own!)) return formation;
    return formation.copyWith(detail: detail == null ? own : '$detail; $own');
  }
  // A square in a big circle keeps the circle, which squares use for it
  // (ADR-007 §8.1), and what the source said of it ("Big circle, Kentucky
  // running set", a start) stays in the detail, which the circle's own
  // reading leaves empty (pre-release audit finding B-02).
  if (formation.shape == FormationShape.circle) {
    final detail = formation.detail;
    final words = [?start, ?direction, if (text.isNotEmpty) text, ?own].where(
      (w) => w.toLowerCase() != 'circle' && !(detail?.contains(w) ?? false),
    );
    if (words.isEmpty) return formation;
    return formation.copyWith(detail: [?detail, ...words].join('; '));
  }
  // Otherwise it is danced in a square set: ECD's square shape. What the
  // source said of its formation, past the word "Square" the shape now
  // carries, stays as the detail, so a formation the importer did not know
  // is kept, as its warning says, and one it now places raises none.
  if (squareFamily) {
    final added = issues.sublist(issuesBefore)
      ..removeWhere((issue) => issue.code == 'cc_unmapped_formation');
    issues
      ..removeRange(issuesBefore, issues.length)
      ..addAll(added);
  }
  final parts = <String>[
    if (family.isNotEmpty && family.toLowerCase() != 'square') family,
    ?start,
    ?direction,
    if (text.isNotEmpty && text.toLowerCase() != 'square') text,
    if (own != null && own.toLowerCase() != 'square') own,
  ];
  return Formation(
    FormationShape.square,
    detail: parts.isEmpty ? null : parts.join('; '),
  );
}

/// A formation text that names a square ("Square", "Square set").
final RegExp _ccSquareWord = RegExp(r'\bsquares?\b', caseSensitive: false);

/// A square dance's formation, one of [squareFormationShapes] (ADR-007
/// §8.1; pre-release audit finding B-02): a square set, as an English square
/// set is read ([_mapEcdFormation]), when the source names a square or no
/// shape at all (a blank formation, a start alone, a duple minor); a circle
/// for a big circle; otherwise `other`, such as a hexagon, with the source's
/// words as the detail. A square has no improper flag
/// (`formHasImproperFlag`), so a stated start stays in the detail.
Formation _mapSquareDanceFormation(
  CcDanceRecord record,
  bool usr,
  List<ImportIssue> issues,
) {
  final set = _mapEcdFormation(
    record,
    usr,
    issues,
    squareType: true,
  ).copyWith(improper: false);
  if (set.shape != FormationShape.square) return set;
  final family = usr ? (_sanitizeLine(record.formationFamily) ?? '') : '';
  final words = usr
      ? (_sanitizeLine(record.formationOther) ?? '')
      : (_sanitizeLine(record.formation) ?? '');
  if (family.toLowerCase() == 'square' || _ccSquareWord.hasMatch(words)) {
    return set;
  }
  final named = _mapEcdShape(record, usr, <ImportIssue>[]).shape;
  // A start alone is a duple minor, or a duple shape ECD has no twin for.
  // `_mapFormation` reads a start word before a shape word, so words such as
  // "Sicilian circle, improper" read as a start too; their shape word still
  // names the shape: a big circle's circle, or `other`.
  if (const {
    FormationShape.dupleMinor,
    FormationShape.dupleIndecent,
    FormationShape.reverseProgressionImproper,
  }.contains(named)) {
    if (!_namesShapeBesidesStart(words)) return set;
    final value = words.toLowerCase();
    final bigCircle =
        value.contains('circle') &&
        !value.contains('sicilian') &&
        classifyFormationSetName(value) == null;
    return Formation(
      bigCircle ? FormationShape.circle : FormationShape.other,
      detail: set.detail,
    );
  }
  return Formation(FormationShape.other, detail: set.detail);
}

/// Whether [text] names a formation shape, not only a start: "Sicilian
/// circle" or "longways" does, whatever start word is beside it ("Sicilian
/// circle, improper"), and "improper" or "proper" alone does not. It looks
/// for the shape words `_mapFormation` reads, anywhere in the text, so "Four
/// couples in a square; circle left to start" names a circle too.
bool _namesShapeBesidesStart(String text) {
  final value = text.toLowerCase();
  return classifyFormationSetName(value) != null ||
      _ccShapeWord.hasMatch(value);
}

/// The shape words `_mapFormation` reads besides a set name, past which a
/// start word ("proper", "improper", "indecent") names no shape.
final RegExp _ccShapeWord = RegExp('becket|triple|sicilian|circle|longways');

/// A formation text that starts by naming a square ("Square of four couples,
/// proper").
final RegExp _ccStartsWithSquare = RegExp(
  r'^\s*squares?\b',
  caseSensitive: false,
);

/// A formation text that names a mixer ("Circle mixer").
final RegExp _ccMixerWord = RegExp(r'\bmixer\b', caseSensitive: false);

/// The ECD shape [record]'s contra shape names ([ecdFormationFromContra]).
/// A contra circle mixer is an ECD circle, since ECD has no circle-mixer
/// shape; whether the dance mixes is its Type's to say ([_isCcMixer]), not
/// the formation's, since the text export reads any "circle" as a circle
/// mixer.
Formation _mapEcdShape(
  CcDanceRecord record,
  bool usr,
  List<ImportIssue> issues,
) => _withEcdStart(record, usr, _mapEcdSet(record, usr, issues));

Formation _mapEcdSet(CcDanceRecord record, bool usr, List<ImportIssue> issues) {
  final text = (_sanitizeLine(record.formation) ?? '').toLowerCase();
  if (!usr && text == 'duple minor') {
    return const Formation(FormationShape.dupleMinor);
  }
  final source = usr
      ? _mapFormationColumns(record, issues)
      : _mapFormation(record.formation, issues);
  final statesImproper = usr
      ? (record.contraForm?.trim().toLowerCase() ?? '') == 'improper' ||
            (_sanitizeLine(record.formationOther) ?? '').toLowerCase().contains(
              'improper',
            )
      : text.contains('improper');
  final mapped = ecdFormationFromContra(source);
  if (source.shape == FormationShape.circleMixer) {
    return mapped.copyWith(shape: FormationShape.circle);
  }
  // ECD has no scatter-mixer shape either: an English scatter mixer is
  // `other`, its words the detail; whether it mixes is its Type's to say
  // (implementer's call; rejected: a shape the source does not name).
  if (source.shape == FormationShape.scatterMixer) {
    final detail = source.detail;
    return Formation(
      FormationShape.other,
      detail: detail == null ? 'Scatter mixer' : 'Scatter mixer; $detail',
    );
  }
  if (source.shape == FormationShape.becketCw ||
      source.shape == FormationShape.becketCcw) {
    return _ecdBecket(record, usr, mapped);
  }
  if (source.shape == FormationShape.dupleImproper && !statesImproper) {
    return mapped.copyWith(improper: false);
  }
  // A stated "Improper" is kept on every shape, not only a duple minor's:
  // a triplet, a quadruplet or an Other formation marked Improper lost it,
  // since only a duple shape carries a start. Which couples are improper is
  // not said, and the flag says no more than that (ADR-009 §1.3). A start the source states otherwise (Proper,
  // Becket, Indecent) wins over the word in its description.
  if (statesImproper &&
      !mapped.improper &&
      !_statesOtherStart(record, usr, source)) {
    return mapped.copyWith(improper: true);
  }
  return mapped;
}

/// [mapped], a Becket as English records it, with the fields that say more
/// than its longways shape does (ADR-009 D7): its minor set, and which way it
/// progresses.
///
/// The words that name it are read whole or not at all ([_becketWordsOf]): ones
/// that say more than a Becket, a direction and a set stay in the detail, and
/// state no direction, and no minor set unless they name the set.
Formation _ecdBecket(CcDanceRecord record, bool usr, Formation mapped) {
  final column =
      usr && (record.contraForm?.trim().toLowerCase() ?? '') == 'becket';
  final naming = !usr
      ? _sanitizeLine(record.formation) ?? ''
      : [record.contraForm, record.formationFamily, record.formationOther]
            .map((text) => _sanitizeLine(text) ?? '')
            .firstWhere(
              (text) => text.toLowerCase().contains('becket'),
              orElse: () => '',
            );
  final read = _becketWordsOf(naming);
  // The caller's own words beside a Becket start may name its direction or
  // set too. They are in the detail whatever they say.
  final own = column ? _sanitizeLine(record.formationOther) ?? '' : '';
  final set =
      classifyFormationSetName(naming.toLowerCase()) ??
      classifyFormationSetName(own.toLowerCase());
  final fields = EcdFormationFields.ofFormation(mapped);
  final (size, minor) = switch (set?.shape) {
    FormationShape.tripleMinor => (EcdSetSize.many, EcdMinorSet.three),
    FormationShape.triplet => (EcdSetSize.of(3), EcdMinorSet.none),
    FormationShape.quadruplet => (EcdSetSize.of(4), EcdMinorSet.none),
    _ when read.whole => (EcdSetSize.many, EcdMinorSet.two),
    _ => (fields.setSize, EcdMinorSet.unspecified),
  };
  final direction = switch (usr
      ? record.direction?.trim().toLowerCase()
      : null) {
    'ccw' => EcdBecket.counterclockwise,
    'cw' => EcdBecket.clockwise,
    _ => read.direction ?? _becketWordsOf(own).direction,
  };
  final detail = mapped.detail;
  return fields
      .copyWith(
        setSize: size,
        minorSet: minor,
        becket: () =>
            direction ?? (column ? EcdBecket.clockwise : EcdBecket.unspecified),
      )
      .toFormation(
        detail: read.whole || (detail?.contains(naming) ?? false)
            ? detail
            : [?detail, naming].join('; '),
      );
}

/// Whether [text] says nothing but a Becket, one direction and a set, and the
/// direction it says. Words that say anything else, or both directions, give
/// none: "Becket; ladies turn clockwise" is not a Becket's direction.
({bool whole, EcdBecket? direction}) _becketWordsOf(String text) {
  var rest = text.toLowerCase();
  final ccw = _ccwWords.hasMatch(rest);
  rest = rest.replaceAll(_ccwWords, ' ');
  final cw = _cwWords.hasMatch(rest);
  rest = rest.replaceAll(_cwWords, ' ').replaceAll(_becketSetWords, ' ');
  final whole = !(ccw && cw) && !_letterOrDigit.hasMatch(rest);
  return (
    whole: whole,
    direction: !whole
        ? null
        : ccw
        ? EcdBecket.counterclockwise
        : cw
        ? EcdBecket.clockwise
        : null,
  );
}

final RegExp _ccwWords = RegExp(
  r'\b(?:ccw|(?:counter|anti)[\s\-\u2010-\u2015]*clockwise)\b',
);
final RegExp _cwWords = RegExp(r'\b(?:cw|clockwise)\b');
final RegExp _becketSetWords = RegExp(
  r'\b(?:becket|(?:duple|triple)\s+minor|triplet|quadruplet|formation|set)\b',
);
final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// [formation] with a `.USR`'s Becket or Indecent start, where the set it was
/// read as does not say it: only a duple minor's start is in its shape. The word
/// goes first in its detail (implementer's call), where on a longways set it is
/// a Becket ([EcdFormationFields.ofFormation]). Proper goes without saying, and Improper is
/// the flag, or Caller's Companion's default.
Formation _withEcdStart(CcDanceRecord record, bool usr, Formation formation) {
  final start = usr ? _sanitizeLine(record.contraForm) : null;
  final low = start?.toLowerCase();
  if (low != 'becket' && low != 'indecent') return formation;
  if (formation.shape == FormationShape.dupleIndecent) return formation;
  final direction = record.direction?.trim().toUpperCase();
  if (formation.fields.becket != null) {
    // A plain longways set whose own words start "Becket" goes the way
    // `Direction` says; [_ecdBecket] has read it already for any other.
    if (low != 'becket' ||
        formation.fieldsJson != null ||
        (direction != 'CCW' && direction != 'CW')) {
      return formation;
    }
    return formation.copyWith(
      detail: ecdDetailWithBecket(
        formation.detail,
        direction == 'CCW' ? EcdBecket.counterclockwise : EcdBecket.clockwise,
      ),
    );
  }
  final longways = formation.shape == FormationShape.longways;
  // On a longways set the words are read, and "Becket" alone is clockwise.
  final word =
      low == 'becket' &&
          (direction == 'CCW' || (direction == 'CW' && !longways))
      ? '$start $direction'
      : start!;
  final detail = formation.detail;
  // `Other` is the importer's own word for a set with no description.
  if (detail == null ||
      (_sanitizeLine(record.formationOther) == null && detail == 'Other')) {
    return formation.copyWith(detail: word);
  }
  // A triple minor's detail may start with the start already.
  final rest = formation.shape == FormationShape.tripleMinor
      ? detail.replaceFirst(RegExp('^${RegExp.escape(start!)}(?:; |\$)'), '')
      : detail;
  if (!longways && rest.toLowerCase().contains(word.toLowerCase())) {
    return formation;
  }
  return formation.copyWith(detail: rest.isEmpty ? word : '$word; $rest');
}

/// Whether [record] states a start other than improper: a `.USR`
/// `ContraForm` that is not empty or "Improper", or a shape that carries its
/// own start.
bool _statesOtherStart(CcDanceRecord record, bool usr, Formation source) {
  if (usr) {
    final stated = record.contraForm?.trim().toLowerCase() ?? '';
    if (stated.isNotEmpty && stated != 'improper') return true;
  }
  return const {
    FormationShape.dupleProper,
    FormationShape.dupleIndecent,
    FormationShape.becketCw,
    FormationShape.becketCcw,
  }.contains(source.shape);
}

Formation _mapFormation(String? raw, List<ImportIssue> issues) {
  final trimmed = _sanitizeLine(raw) ?? '';
  if (trimmed.isEmpty) return const Formation(FormationShape.dupleImproper);
  final value = trimmed.toLowerCase();
  // Order matters: check the more specific tokens first.
  if (value.contains('becket')) {
    return const Formation(FormationShape.becketCw);
  }
  // Set shapes before the start words: "Proper Triplet" is a triplet.
  final set = classifyFormationSetName(value);
  if (set != null) {
    return Formation(
      set.shape,
      detail: joinFormationDetail(set.qualifier, null),
    );
  }
  if (value.contains('indecent')) {
    return const Formation(FormationShape.dupleIndecent);
  }
  if (value.contains('improper')) {
    return const Formation(FormationShape.dupleImproper);
  }
  if (value.contains('proper') && value.contains('triple')) {
    return const Formation(FormationShape.tripleMinor);
  }
  if (value.contains('proper')) {
    return const Formation(FormationShape.dupleProper);
  }
  if (value.contains('triple')) {
    return const Formation(FormationShape.tripleMinor);
  }
  if (value.contains('sicilian')) {
    return const Formation(FormationShape.sicilianCircle);
  }
  if (value.contains('circle')) {
    return const Formation(FormationShape.circleMixer);
  }
  if (value.contains('longways')) {
    return const Formation(FormationShape.longways);
  }
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.warning,
      code: 'cc_unmapped_formation',
      message:
          'Formation "$trimmed" is unrecognized; preserved as free-text '
          'detail.',
    ),
  );
  return Formation(FormationShape.other, detail: trimmed);
}

Progression _mapProgression(String? raw, List<ImportIssue> issues) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (value.isEmpty) return Progression.single;
  if (value.contains('none') || value == 'no') return Progression.none;
  if (value.contains('single') || value == '1' || value == '1x') {
    return Progression.single;
  }
  if (value.contains('double') || value == '2' || value == '2x') {
    return Progression.double;
  }
  if (value.contains('triple') || value == '3' || value == '3x') {
    return Progression.triple;
  }
  if (value.contains('quad') || value == '4' || value == '4x') {
    return Progression.quadruple;
  }
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.info,
      code: 'cc_unmapped_progression',
      message:
          'Progression "${raw!.trim()}" is unrecognized; defaulted to single.',
    ),
  );
  return Progression.single;
}

/// Upper bound on a date string we will attempt to parse. Real composed/revised
/// values are short (`"2004"`, `"15 March 2004"`); anything longer is treated as
/// unparseable rather than fed to the regexes. Defense-in-depth against
/// pathological imported input (the anchored patterns below are already
/// linear-time / ReDoS-safe, but bounding the length keeps work trivial).
const int _kMaxDateLength = 64;

/// English month names and common abbreviations → month number (1–12).
/// Lower-cased keys; lookups lower-case their input. Includes the `sept`
/// abbreviation in addition to the canonical `sep`.
const Map<String, int> _ccMonthNames = {
  'january': 1,
  'jan': 1,
  'february': 2,
  'feb': 2,
  'march': 3,
  'mar': 3,
  'april': 4,
  'apr': 4,
  'may': 5,
  'june': 6,
  'jun': 6,
  'july': 7,
  'jul': 7,
  'august': 8,
  'aug': 8,
  'september': 9,
  'sep': 9,
  'sept': 9,
  'october': 10,
  'oct': 10,
  'november': 11,
  'nov': 11,
  'december': 12,
  'dec': 12,
};

/// Builds a [PartialDate] via the validating constructor, returning `null`
/// (rather than throwing) for any calendar-invalid combination (e.g. `Feb 30`,
/// month 13). Callers treat `null` as "unparseable" and fall through.
PartialDate? _tryPartialDate(int year, [int? month, int? day]) {
  try {
    return PartialDate(year, month, day);
  } on ArgumentError {
    return null;
  }
}

/// Maps a CC composed/revised date string onto a [PartialDate], accepting the
/// common human/locale shapes observed in Caller's Companion exports and
/// degrading to year-only precision when only the year is safely recoverable.
///
/// Input is untrusted (imported `.USR`/CC data): the string is length-bounded,
/// every pattern is anchored and non-backtracking (ReDoS-safe), and every
/// candidate is validated through the [PartialDate] constructor. Any
/// interpretation that relied on an assumption (US month/day ordering, or a
/// year-only reduction) is surfaced as an [ImportIssue] rather than applied
/// silently. Anything still unparseable emits a warning and returns `null`.
PartialDate? _mapDate(String? raw, String which, List<ImportIssue> issues) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;

  if (value.length <= _kMaxDateLength) {
    // 1. Canonical ISO: YYYY / YYYY-MM / YYYY-MM-DD. A shape match that fails
    // validation (e.g. 2004-13) falls through to the warning rather than being
    // reduced to a year — a malformed but date-shaped value is surfaced loudly.
    if (RegExp(r'^\d{4}(-\d{2}(-\d{2})?)?$').hasMatch(value)) {
      try {
        return PartialDate.parse(value);
      } on FormatException {
        // fall through
      } on ArgumentError {
        // well-shaped but invalid (e.g. 2004-13) — fall through
      }
    }

    // 2. Month-name formats (unambiguous → full precision).
    final named = _parseMonthNameDate(value);
    if (named.matched) {
      if (named.date != null) return named.date;
      // Recognized shape but calendar-invalid (e.g. Feb 30) — warn, do not
      // silently reduce a malformed date to its year.
      return _unparsedDate(value, which, issues);
    }

    // 3. Numeric slash/dot/hyphen dates with a clear 4-digit year.
    final numeric = _parseNumericDate(value, which, issues);
    if (numeric.matched) {
      if (numeric.date != null) return numeric.date;
      return _unparsedDate(value, which, issues);
    }

    // 4. Year-only degrade: only reached when the value did not look like a
    // fuller date shape. A single standalone 4-digit year is recoverable.
    final yearOnly = _parseYearOnly(value, which, issues);
    if (yearOnly != null) return yearOnly;
  }

  return _unparsedDate(value, which, issues);
}

/// Emits the standard `cc_unparsed_date` warning and returns `null`.
PartialDate? _unparsedDate(
  String value,
  String which,
  List<ImportIssue> issues,
) {
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.warning,
      code: 'cc_unparsed_date',
      message:
          'Could not parse the $which date "$value" (expected e.g. YYYY, '
          'YYYY-MM, YYYY-MM-DD, "March 2004", "15 March 2004", or a numeric '
          'date with a 4-digit year); left unset.',
      data: {'field': which},
    ),
  );
  return null;
}

/// Result of a shape-specific date parse: [matched] is whether the value looked
/// like this shape at all (so the caller knows whether to try the next, looser
/// layer), and [date] is the validated result (null when the shape matched but
/// was calendar-invalid — the caller then warns rather than degrading).
typedef _DateParse = ({bool matched, PartialDate? date});

const _DateParse _noMatch = (matched: false, date: null);

/// Parses month-name shapes. Case-insensitive. Accepts:
/// `March 2004` / `Mar 2004` / `March, 2004` (month precision), and
/// `March 15, 2004` / `Mar 15 2004` / `15 March 2004` / `15 Mar 2004`
/// (day precision). Returns [matched] false when no known month name leads the
/// shape (so an unknown word like `Smarch 2004` can still degrade to its year);
/// returns matched with a null date for a recognized-but-invalid date.
_DateParse _parseMonthNameDate(String value) {
  // "<name> [day,] year"  e.g. "March 2004", "March 15, 2004", "Mar 15,2004".
  // The separator between the name/day/year tokens is either whitespace or a
  // comma (with optional surrounding whitespace), so a comma without a space
  // (`March 15,2004`) is accepted; a missing separator (`March 152004`) is not.
  final nameFirst = RegExp(
    r'^([A-Za-z]{3,9})\.?(?:\s*,\s*|\s+)(?:(\d{1,2})(?:\s*,\s*|\s+))?(\d{4})$',
  ).firstMatch(value);
  if (nameFirst != null) {
    final month = _ccMonthNames[nameFirst.group(1)!.toLowerCase()];
    if (month == null) return _noMatch;
    final year = int.parse(nameFirst.group(3)!);
    final dayStr = nameFirst.group(2);
    final day = dayStr == null ? null : int.parse(dayStr);
    return (matched: true, date: _tryPartialDate(year, month, day));
  }

  // "<day> <name> <year>"  e.g. "15 March 2004", "15 Mar 2004".
  final dayFirst = RegExp(
    r'^(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})$',
  ).firstMatch(value);
  if (dayFirst != null) {
    final month = _ccMonthNames[dayFirst.group(2)!.toLowerCase()];
    if (month == null) return _noMatch;
    final year = int.parse(dayFirst.group(3)!);
    final day = int.parse(dayFirst.group(1)!);
    return (matched: true, date: _tryPartialDate(year, month, day));
  }
  return _noMatch;
}

/// Parses purely-numeric slash/dot/hyphen dates that carry a single clear
/// 4-digit year. Returns [matched] false when the value is not a numeric date
/// shape at all; matched with a null date when it is but cannot resolve to a
/// valid date (e.g. a `2004-2005` range, `13/14/2004`, `2/31/2004`).
///
/// Ordering rules (year is always the 4-digit component):
/// - `YYYY[sep]M[sep]D` (year first) → Y/M/D by position.
/// - `M[sep]YYYY` → month precision; `YYYY[sep]M` → month precision.
/// - `A[sep]B[sep]YYYY` (year last): if exactly one of A,B is >12 it must be the
///   day (deterministic); the other is the month. If both ≤12 the ordering is
///   genuinely ambiguous → assume US MM/DD and emit an info `cc_date_assumed_mdy`
///   issue so the assumption is auditable, never silent.
_DateParse _parseNumericDate(
  String value,
  String which,
  List<ImportIssue> issues,
) {
  final parts = RegExp(
    r'^(\d{1,4})[/.\-](\d{1,4})(?:[/.\-](\d{1,4}))?$',
  ).firstMatch(value);
  if (parts == null) return _noMatch;

  final a = parts.group(1)!;
  final b = parts.group(2)!;
  final c = parts.group(3);

  bool isYear(String s) => s.length == 4;

  if (c == null) {
    // Two components: month + 4-digit year, in either order.
    if (isYear(a) && !isYear(b)) {
      return (matched: true, date: _tryPartialDate(int.parse(a), int.parse(b)));
    }
    if (isYear(b) && !isYear(a)) {
      return (matched: true, date: _tryPartialDate(int.parse(b), int.parse(a)));
    }
    return (matched: true, date: null);
  }

  // Three components. Require exactly one 4-digit year, first or last.
  final yearFirst = isYear(a) && !isYear(b) && !isYear(c);
  final yearLast = isYear(c) && !isYear(a) && !isYear(b);

  if (yearFirst) {
    // Y/M/D by position.
    return (
      matched: true,
      date: _tryPartialDate(int.parse(a), int.parse(b), int.parse(c)),
    );
  }
  if (yearLast) {
    final year = int.parse(c);
    final first = int.parse(a);
    final second = int.parse(b);
    if (first > 12 && second <= 12) {
      // first is the day.
      return (matched: true, date: _tryPartialDate(year, second, first));
    }
    if (second > 12 && first <= 12) {
      // second is the day.
      return (matched: true, date: _tryPartialDate(year, first, second));
    }
    if (first <= 12 && second <= 12) {
      // Genuinely ambiguous — assume US MM/DD ordering and flag it.
      final date = _tryPartialDate(year, first, second);
      if (date != null) {
        issues.add(
          ImportIssue(
            severity: ImportIssueSeverity.info,
            code: 'cc_date_assumed_mdy',
            message:
                'Ambiguous $which date "$value" was interpreted as MM/DD '
                '(US ordering): ${date.serialize()}. Verify if the source '
                'used day-first ordering.',
            data: {'field': which},
          ),
        );
      }
      return (matched: true, date: date);
    }
    // Both >12: cannot be a valid month/day pair.
    return (matched: true, date: null);
  }
  return (matched: true, date: null);
}

/// Recovers a year-only [PartialDate] when the year is the *only* number in the
/// value (e.g. `Spring 2004`, `c. 2004`, `2004?`), emitting an info
/// `cc_date_reduced_precision` issue to record that no finer precision was
/// available. Requires exactly one run of digits and that it is a 4-digit year,
/// so a value that still carries other numeric components (a partially-parseable
/// or malformed fuller date, or a `2004-2005` range) is *not* silently reduced —
/// the caller warns instead. Uses only simple digit-run matching (no lookbehind).
PartialDate? _parseYearOnly(
  String value,
  String which,
  List<ImportIssue> issues,
) {
  final runs = RegExp(r'\d+').allMatches(value).toList();
  if (runs.length != 1) return null;
  final token = runs.single.group(0)!;
  if (token.length != 4) return null;
  final year = int.parse(token);
  final date = _tryPartialDate(year);
  if (date == null) return null;
  issues.add(
    ImportIssue(
      severity: ImportIssueSeverity.info,
      code: 'cc_date_reduced_precision',
      message:
          'Recovered only the year $year from the $which date "$value"; '
          'no month or day was present to parse.',
      data: {'field': which, 'year': year},
    ),
  );
  return date;
}

String _joinNotes(List<String> parts) =>
    // Multi-line sanitize (issue #444): strip control/bidi/format spoofing
    // characters from the assembled notes while preserving legitimate newlines.
    sanitizeImportedText(parts.where((p) => p.isNotEmpty).join('\n')).trim();

/// Sanitizes a single-line imported string (title, author, formation detail),
/// stripping control, bidi-override and invisible/format characters plus any
/// embedded tab/newline/CR (issue #444). Returns null for null/blank/all-
/// stripped input.
String? _sanitizeLine(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  final clean = sanitizeImportedText(trimmed, allowLineBreaks: false).trim();
  return clean.isEmpty ? null : clean;
}

/// Maps CC `Rating` onto the model's closed `1..5` star scale, best-effort.
///
/// Accepts a leading integer (`"4"`, `"4 stars"`) or a run of star glyphs
/// (`"★★★"`). Blank/absent → `null` (unrated, no issue). A value that parses to
/// a number outside `1..5` is dropped with a warning rather than clamped, so an
/// invalid rating never silently becomes a misleading one.
int? _mapRating(String? raw, List<ImportIssue> issues) {
  final value = raw?.trim() ?? '';
  if (value.isEmpty) return null;

  int? parsed;
  final leadingInt = RegExp(r'^-?\d+').firstMatch(value);
  if (leadingInt != null) {
    parsed = int.tryParse(leadingInt.group(0)!);
  } else {
    final stars = RegExp('[★*]').allMatches(value).length;
    if (stars > 0) parsed = stars;
  }

  if (parsed == null) {
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'cc_unparsed_rating',
        message: 'Could not read the rating "$value"; left unrated.',
      ),
    );
    return null;
  }
  if (parsed < 1 || parsed > 5) {
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'cc_rating_out_of_range',
        message: 'Rating "$value" is outside the 1–5 scale; left unrated.',
      ),
    );
    return null;
  }
  return parsed;
}

/// The prefix of the placeholder source id [mapCallersCompanionDance] gives a
/// CC `Reference`, which `CallersCompanionUsrImporter` resolves at commit.
const String kCcPublishedSourceIdPrefix = 'cc-published-source:';

/// The placeholder source id for the CC reference titled [title].
String ccPublishedSourcePlaceholderId(String title) =>
    '$kCcPublishedSourceIdPrefix$title';

/// The title carried by a placeholder source id, or null for a real id.
String? ccPublishedSourceTitleOf(String sourceId) =>
    sourceId.startsWith(kCcPublishedSourceIdPrefix)
    ? sourceId.substring(kCcPublishedSourceIdPrefix.length)
    : null;

/// The longest link kept from an imported file; longer is not a real link.
const int _maxCcLinkLength = 2048;

/// [raw] as a link to keep, or null: only an `http`/`https` URL with a host
/// and no whitespace, control or invisible characters, so CC's empty `http://`
/// placeholder and anything that is not a web link are dropped (imported text
/// is untrusted).
String? ccLinkUrl(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty || trimmed.length > _maxCcLinkLength) return null;
  if (trimmed.contains(RegExp(r'\s')) ||
      sanitizeImportedText(trimmed, allowLineBreaks: false) != trimmed) {
    return null;
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }
  if (uri.host.isEmpty) return null;
  return trimmed;
}

/// The Caller's Box page of the dance with the id [raw], or null when [raw] is
/// not a plain number.
String? callersBoxDanceUrl(String? raw) {
  final id = raw?.trim() ?? '';
  if (!_callersBoxIdRe.hasMatch(id)) return null;
  return 'https://ibiblio.org/contradance/thecallersbox/dance.php?id=$id';
}

final RegExp _callersBoxIdRe = RegExp(r'^[0-9]{1,9}$');
