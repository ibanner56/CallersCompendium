import 'dart:convert';

import '../model/dance.dart';
import '../model/dance_link.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/formation.dart';
import '../model/phrase_structure.dart';
import '../model/step_marks.dart';
import '../taxonomy/cast_vocabulary.dart';
import '../taxonomy/figure_counterparts.dart';
import '../util/text_sanitizer.dart';
import 'author_tokenizer.dart';
import 'beat_implied_balance.dart';
import 'borrowed_figure_reading.dart';
import 'callers_companion_mapping.dart' show callersBoxDanceUrl, ccLinkUrl;
import 'callersbox_figure_dialect.dart';
import 'callersbox_wave_balance.dart';
import 'dedupe.dart' show normalizeTitle;
import 'ecd_figure_parser.dart' show readEcdLineFigures;
import 'figure_parser.dart';
import '../taxonomy/dance_formation_context.dart';
import 'figure_text_scrub.dart';
import 'free_text_entry.dart' show readTypedSquareCall;
import 'formation_set_names.dart';
import 'import_error.dart';
import 'raw_record.dart';
import 'source_adapter.dart';
import 'structured_draft.dart';
import 'while_container.dart'
    show
        everySideFaces,
        parseMeanwhileSide,
        whileConnective,
        whileModifierContainer,
        withUnreadPairsWhole;
import '../taxonomy/contra_taxonomy.dart' show contraTaxonomy;
import '../taxonomy/param_types.dart'
    show
        ParamVocab,
        balanceFormationParam,
        hallEnderFace,
        hallEnderRightHandHigh,
        hallEnderRightHandHighRole2,
        hallFaceWhomParam,
        isAlongHallFacing,
        petronellaTwoPersonParam,
        roryTwoPlacesParam,
        statedFormationText;

/// A [SourceAdapter] that imports dances from **The Caller's Box** (TCB)
/// per-dance JSON, as served by
/// `ibiblio.org/contradance/thecallersbox/dance.php?id=N&format=JSON`
/// (surveyed in `docs/research/callersbox.md`; conventions in
/// `docs/design/imports.md` §1 "CallersBox").
///
/// **Core is I/O-free** — this adapter never fetches the endpoint. It parses a
/// payload *string* that the app layer supplies: the app's by-link import
/// (`buildCallersBoxJsonUrl`) resolves a pasted TCB URL or id to the JSON
/// endpoint and fetches it once.
///
/// ## Scope: figures go through the shared structured parser
/// TCB figure lines are free text of the form `(beats) text` (e.g.
/// `(4) Neighbor balance`). Every line runs through [parseFigureLines]
/// (`figure_parser.dart`): recognised moves become structured taxonomy
/// figures and anything else degrades to a [customFigure] carrying its beats
/// and **canonicalized** text, so `parse` never fails on figure content
/// (a recognizer bug aside, #2998),
/// unless it reads as figures borrowed from English dances
/// ([readTcbBorrowedFigures], ADR-010 §4.4).
/// Compound TCB blocks — a `(beats) text:` parent line followed by indented
/// `(beats)` children summing exactly to the parent's — are read by
/// [_tryParseCompound] before the per-line parse. It collapses the block to
/// one of three readings: a known parent name structures to a single
/// taxonomy figure (children subsumed into its note); an unknown parent whose
/// children ALL structure expands to those children, each keeping its own
/// beats, grouped as one sequence titled with the parent's name where the
/// merge left them whole ([CallersBoxAdapter._groupNamedCompounds]); anything
/// else falls back to one [customFigure] with the parent text and the
/// children in its note, unless the parent reads as figures borrowed from
/// English dances, or the children all read once the dance's lenders read
/// the ones that are still text and make one titled sequence (ADR-010 §4.4,
/// §9). See `docs/design/imports.md`
/// §1 and §"Shared free-text figure parser".
///
/// ## Dialect scrubbing (the headline ask)
/// Each figure line's text is routed through the CORE canonicalization
/// chokepoint [canonicalizeText] with [Dialect.canonical], whose always-on
/// legacy-synonym map rewrites gendered role terms
/// (gents/ladies/larks/robins/ladles/gentlespoons) to canonical role tokens
/// (`role1`/`role2`). Storage is dialect-agnostic; the app renders per the
/// user's active dialect. As a safety net the legacy move term `gypsy` is also
/// substituted to `shoulder round` (TCB already did this globally in Oct 2025).
///
/// ## Permission tiers (honored exactly)
/// - `Permission: full` → phrases/figures imported normally.
/// - anything else (`search`, blank, omitted) → TCB serves only metadata
///   (empty/omitted `phrases`); imported as a **metadata-only** draft (title,
///   formation, notes) with **no** reconstructed figures and a warning issue.
///   Figures are never fabricated for a non-full dance.
///
/// ## Choreographers / metadata
/// Each TCB `Authors[]` name is carried on the draft's `authorNames`; the
/// import pipeline resolves those to real [Choreographer] associations
/// ([Dance.authorIds]) at commit (match-or-create). Author names are no longer
/// folded into [Dance.callingNotes]. `FormationBase` classifies to a
/// [FormationShape] best-effort; a separate `FormationDetail` is normalized
/// into [Formation.detail], while unclassified source text remains there.
/// `Progression` maps best-effort; `PhraseStructure` empty means the default,
/// and a formula followed by a parenthesised note (`4*4*3 (slip jig)`) imports
/// as the formula, the note going into [Dance.callingNotes]. `Status`
/// `deprecated`/`broken` set [Dance.status]. `OtherNames` become
/// [Dance.alternateTitles], and `InterpretedBy` names are carried on the
/// draft's `interpreterNames`, which the pipeline resolves to
/// [Dance.interpreterIds] on a new import or a link (not on a re-import, which
/// takes neither field). `BasedOn` and every
/// `Appearances` entry, with its volume, page, date and other titles, go into
/// the calling notes.
///
/// ## Links
/// [Dance.links] holds the dance's TCB page, each appearance whose address the
/// export carries (a `link`, a whole-URL `lo`, or a ContraDB id), and each
/// entry of the four video lists, labelled with its variant and note
/// ([_buildLinks]). The links do not depend on the permission tier: a
/// metadata-only dance carries them too.
///
/// ## Contract
/// - [discover] decodes the payload once and accepts a single TCB dance object,
///   an array of dances, or an object with a `dances`/`records` array. It
///   throws a discover [ImportError] on a missing/blank/undecodable payload, an
///   empty set, or a payload that is not a TCB dance (no `ID`/`Name`). It emits
///   one [DiscoveredRecord] per dance (`externalId` = TCB `ID`, `label` =
///   `Name`).
/// - [fetch] re-serializes the single dance into a self-contained [RawRecord]
///   (permission + a `sourceVersion` tag carried through) so [parse] never
///   depends on discover state.
/// - [parse] maps one TCB dance JSON → [StructuredDraft]. It throws a parse
///   [ImportError] only when there is no usable dance at all (undecodable / not
///   an object / no `ID` and no `Name`). It never fails on figure content.
class CallersBoxAdapter implements SourceAdapter {
  CallersBoxAdapter();

  @override
  ProvenanceSource get source => ProvenanceSource.callersbox;

  /// The form of every dance this adapter imports: The Caller's Box export
  /// names none, so each is a contra dance (as [Dance]'s default always made
  /// it). A line its reading leaves unrecognized is read as this form's
  /// borrowed figures ([readTcbBorrowedFigures], ADR-010 §4.4).
  static const DanceForm danceForm = DanceForm.contra;

  /// Raw dance elements from the most recent [discover], in order, so [fetch]
  /// can re-serialize a single dance by index. [parse] never consults this.
  final List<Object?> _records = [];

  @override
  Future<List<DiscoveredRecord>> discover(ImportRequest request) async {
    // Reset up front so a failed attempt never leaves stale records fetchable
    // from a prior successful discover on this instance.
    _records.clear();

    final payload = request.payload;
    if (payload == null || payload.trim().isEmpty) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.emptyFile,
        message: 'No Caller\'s Box payload provided to import.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException catch (e) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.notJson,
        message: 'Payload is not valid JSON: ${e.message}',
        cause: e,
      );
    }

    final elements = _extractDanceElements(decoded);
    if (elements == null) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.notCallersBoxDance,
        message:
            'Payload is not a Caller\'s Box dance export: expected a TCB dance '
            'object (with "ID"/"Name"), an array of dances, or an object with '
            'a "dances"/"records" array.',
      );
    }
    // Keep only dance-like elements so a mixed array/wrapper never surfaces a
    // record with a null id/label that would only fail later in parse().
    final dances = elements.where(_looksLikeTcbDance).toList();
    if (dances.isEmpty) {
      throw ImportError(
        stage: ImportStage.discover,
        source: source,
        code: ImportErrorCode.noDanceAtId,
        message:
            'Payload does not contain a Caller\'s Box dance: no element has an '
            '"ID" or "Name".',
      );
    }

    _records.addAll(dances);
    return [
      for (var i = 0; i < dances.length; i++)
        DiscoveredRecord(
          source: source,
          externalId: _externalIdOf(dances[i]),
          label: _nameOf(dances[i]),
          locator: {'index': i},
        ),
    ];
  }

  @override
  Future<RawRecord> fetch(DiscoveredRecord record) async {
    final index = record.locator['index'];
    if (index is! int || index < 0 || index >= _records.length) {
      throw fetchError(
        source,
        'Record locator is missing a valid "index"; re-run discover.',
        externalId: record.externalId,
      );
    }
    final element = _records[index];
    return RawRecord(
      source: source,
      externalId: record.externalId,
      sourceVersion: _sourceVersionOf(element),
      payload: jsonEncode(element),
      contentType: 'application/json',
      permission: _permissionOf(element),
    );
  }

  @override
  StructuredDraft parse(RawRecord raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw.payload);
    } on FormatException catch (e) {
      throw parseError(
        source,
        'Payload is not valid JSON: ${e.message}',
        externalId: raw.externalId,
        cause: e,
      );
    }
    if (decoded is! Map) {
      throw parseError(
        source,
        'Payload is not a Caller\'s Box dance object.',
        externalId: raw.externalId,
      );
    }
    final dance = Map<String, Object?>.from(decoded);

    final title = _sanitizeLine(_asString(dance['Name']));
    final id = _sanitizeLine(_asString(dance['ID']));
    if ((title == null || title.isEmpty) && (id == null || id.isEmpty)) {
      throw parseError(
        source,
        'Caller\'s Box record has no "ID" or "Name".',
        externalId: raw.externalId,
      );
    }
    // A dance with an id but no name is still importable (metadata stub).
    final effectiveTitle = (title != null && title.isNotEmpty)
        ? title
        : 'Caller\'s Box dance $id';

    final issues = <ImportIssue>[];
    final formation = _parseFormation(dance, issues);
    final mixer = _parseMixer(dance, formation);
    final progression = _parseProgression(dance['Progression'], issues);
    final phraseParse = _parsePhraseStructure(dance['PhraseStructure'], issues);
    final phraseStructure = phraseParse.structure;

    final permission = (_asString(dance['Permission'])?.trim() ?? '')
        .toLowerCase();
    final isFull = permission == 'full';
    // Every line is read in the dance's formation, which decides what a
    // trail buddy is (taxonomy v41, #2907; [trailBuddyDancerSet]). A dance
    // whose source states none reads in none, not in the duple improper
    // [_parseFormation] assumes for it.
    final statesFormation = scrubFigureText(
      _asString(dance['FormationBase']) ?? '',
    ).isNotEmpty;
    final figures = isFull
        ? withDanceFormation(
            statesFormation ? formation.shape : null,
            () => _assumeCastShoulders(
              _parseFigures(
                dance['phrases'],
                structure: PhraseStructure.parseOrStandard(phraseStructure),
              ),
            ),
          )
        : const <Figure>[];
    if (!isFull) {
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'callersbox_search_tier',
          message: permission.isEmpty
              ? 'Dance has no "full" permission tier; The Caller\'s Box '
                    'serves only metadata (no figures). Imported as a '
                    'metadata-only stub.'
              : 'Dance permission tier is "$permission" (not "full"); The '
                    'Caller\'s Box serves only metadata (no figures). '
                    'Imported as a metadata-only stub.',
        ),
      );
    }

    return StructuredDraft(
      dance: Dance(
        id: 'callersbox-import',
        title: effectiveTitle,
        form: danceForm,
        formation: formation,
        mixer: mixer,
        progression: progression,
        phraseStructure: phraseStructure,
        figures: figures,
        alternateTitles: _otherTitles(dance, effectiveTitle),
        status: _parseStatus(dance['Status']),
        callingNotes: _buildNotes(dance, phraseNote: phraseParse.note),
        tunes: _sanitizeLineList(_asStringList(dance['Tunes'])),
        links: _buildLinks(dance),
        // The pipeline attaches provenance at commit, derived from `raw`.
        createdAt: _epoch,
        updatedAt: _epoch,
      ),
      raw: raw,
      issues: issues,
      // The Caller's Box exposes `Authors` as an array, but each element can
      // still carry an embedded conjunction (e.g. "Alice Smith & Bob Jones");
      // route every element through the shared splitter (#685) rather than
      // just sanitizing it verbatim.
      authorNames: splitAuthorNames(
        _asStringList(dance['Authors']),
        issues: issues,
      ),
      // `InterpretedBy` joins several people in one element the same way
      // ("Kate Van Winkle Keller and George Fogg"), so it is split alike.
      interpreterNames: splitAuthorNames(
        _asStringList(dance['InterpretedBy']),
        issues: issues,
      ),
    );
  }

  // --- Figures ---------------------------------------------------------------

  /// TCB `phrases` is an array of `{name, figures:[line, ...]}`. Figures are
  /// concatenated across phrases in order; each line is routed through the
  /// shared [parseFigureLine] — recognised moves become structured figures, the
  /// rest fall back to [customFigure]. Section grouping is NOT embedded in the
  /// figure text (labels derive from cumulative beats), so the phrase `name` is
  /// no longer prefixed. Parse-never-fails: any odd line is still imported as
  /// custom.
  ///
  /// The cross-line merge ([_mergeCrossLineFigures]) runs PER-PHRASE: TCB
  /// phrase entries map to the A1/A2/… sections, and the balance+move /
  /// hall+bend pairs it folds are always written within a single phrase entry.
  /// The exceptions are a wave ending a phrase and the balance or slide
  /// opening the next: a bare `form long wave` ([_foldLongWaveAcrossPhrases],
  /// #2331), a balance wave and its Rory O'More slide
  /// ([_foldRoryWaveAcrossPhrases]), one role's 0-beat centre wave and
  /// that role's balance ([_foldCentreWaveAcrossPhrases]), and a 0-beat wave of
  /// four and its balance ([_foldShortWaveAcrossPhrases]). The wave takes no
  /// beats, so folding it forward moves no beat across the boundary.
  ///
  /// [structure] is the dance's phrase structure: a named compound longer
  /// than the phrase it starts in is not grouped ([_groupNamedCompounds]). One
  /// the dance's lenders read is not checked ([_tryParseCompound]).
  List<Figure> _parseFigures(
    Object? phrases, {
    required PhraseStructure structure,
  }) {
    if (phrases is! List) return const [];
    final figures = <Figure>[];
    var previousWaveLines = Map<Figure, _WaveLine>.identity();
    // Lines whose centre wave only T6 batch D's readings structure, for
    // [_promoteRoleCentreWaveBalances]: over the whole dance, since that pass
    // does.
    final batchDCentreWaveLines = Map<Figure, _WaveLine>.identity();
    // Figures from either-or lines: over the whole dance, since the folds
    // across a phrase boundary consult them too ([_foldsAcrossPhrases]).
    final eitherOrFigures = Set<Figure>.identity();
    // Whether the phrase before this one gave figures, so its last figure
    // is `figures.last` ([_foldCentreWaveAcrossPhrases]).
    var previousPhraseHadFigures = false;
    for (final phrase in phrases) {
      final followsFigures = previousPhraseHadFigures;
      previousPhraseHadFigures = false;
      if (phrase is! Map) continue;
      final lines = phrase['figures'];
      if (lines is! List) continue;
      // Preserve the raw line strings (indentation intact): TCB's compound
      // convention is signalled by leading indentation, which `_parseFigureLine`
      // trims away, so grouping must run on the untrimmed lines first.
      final sourceLines = <String>[];
      for (final line in lines) {
        final text = _asString(line);
        if (text == null) continue;
        sourceLines.add(text);
      }
      final rawLines = _rebalanceTenCountGrandRightAndLeft(sourceLines);
      final standaloneSquareThroughs = Map<Figure, String>.identity();
      final namedCompounds = <_NamedCompound>[];
      final promotedFrom = Map<Figure, Figure>.identity();
      final waveLines = Map<Figure, _WaveLine>.identity();
      final roryBalances = Map<Figure, Figure>.identity();
      final passListLines = Map<Figure, Figure>.identity();
      final qualifiedFigures = Set<Figure>.identity();
      // Where this phrase's figures start: the beats of every figure before
      // them, as `deriveSections` will count the dance.
      final phraseStart = figures.fold(0, (sum, f) => sum + f.beats);
      final merged = _fitPassListSequences(
        _groupNamedCompounds(
          _mergeCrossLineFigures(
            _parsePhraseFigures(
              rawLines,
              standaloneSquareThroughs,
              namedCompounds,
              waveLines,
              passListLines,
              batchDCentreWaveLines,
              eitherOrFigures,
              qualifiedFigures,
            ),
            promotedFrom: promotedFrom,
            waveLines: waveLines,
            roryBalances: roryBalances,
            eitherOrFigures: eitherOrFigures,
            qualifiedFigures: qualifiedFigures,
            tracked: (f) =>
                waveLines.containsKey(f) ||
                passListLines.containsKey(f) ||
                standaloneSquareThroughs.containsKey(f) ||
                batchDCentreWaveLines.containsKey(f),
          ),
          namedCompounds,
          structure: structure,
          startBeat: phraseStart,
        ),
        passListLines,
        structure: structure,
        startBeat: phraseStart,
      );
      final phraseFigures = [
        for (final f in merged)
          switch (standaloneSquareThroughs[f]) {
            final text? => beatImpliedBalance(text, f),
            null => f,
          },
      ];
      // An either-or line takes part in no fold across the boundary either
      // ([_foldsAcrossPhrases]).
      if (_foldsAcrossPhrases(figures, phraseFigures, eitherOrFigures)) {
        _foldLongWaveAcrossPhrases(
          figures,
          phraseFigures,
          promotedFrom,
          previousWaveLines,
        );
        _foldRoryWaveAcrossPhrases(figures, phraseFigures, roryBalances);
        if (followsFigures) {
          _foldCentreWaveAcrossPhrases(figures, phraseFigures);
          _foldShortWaveAcrossPhrases(figures, phraseFigures);
        }
      }
      figures.addAll(phraseFigures);
      previousWaveLines = waveLines;
      previousPhraseHadFigures = phraseFigures.isNotEmpty;
    }
    return withUnreadPairsWhole(
      _promoteRoleCentreWaveBalances(figures, batchDCentreWaveLines),
    );
  }

  /// Whether the folds across a phrase boundary may join the last figure of
  /// [figures] and the first of [next]: neither may be from an either-or line
  /// (a custom line with a top-level `//` included, [_isEitherOr]) *(agent's
  /// call, T6 batch D, a review's finding, 2026-12-11)*. A figure with a
  /// batch D note needs no check here: what these folds take from [next] is
  /// a custom balance line, a balanced `form_short_waves` the import never
  /// reads with such a note, or a Rory O'More whose in-phrase fold already
  /// declines one ([_mergeCrossLineFigures]).
  static bool _foldsAcrossPhrases(
    List<Figure> figures,
    List<Figure> next,
    Set<Figure> eitherOrFigures,
  ) {
    if (figures.isEmpty || next.isEmpty) return true;
    return !_isEitherOr(figures.last, eitherOrFigures) &&
        !_isEitherOr(next.first, eitherOrFigures);
  }

  /// Whether [f] is read from an either-or line, custom or not
  /// ([_parseFigureLine] records every figure of one in [eitherOrFigures]).
  static bool _isEitherOr(Figure f, Set<Figure> eitherOrFigures) =>
      eitherOrFigures.contains(f);

  /// A short wave formed at the end of one phrase (`Partner seesaw 1 & 1/4;
  /// form wave of four`) and balanced and slid at the start of the next
  /// (`Balance wave of four (PL,WR)` / `Women slide right (past W)`,
  /// Playground, TCB #7996): the balance folded into the Rory O'More within
  /// its own phrase, so what it says about the wave is carried back to the
  /// forming figure here, as [_foldFormedWaveIntoRory] does when all three
  /// lines share a phrase. [roryBalances] maps each Rory O'More this phrase
  /// folded to its balance line. Only a `form_short_waves` or
  /// `pass_the_ocean` ending the previous phrase, followed by a Rory O'More
  /// opening this one, takes part, and only what
  /// [_foldTrailingBalanceIntoWave] accepts is carried; the balance itself
  /// stays with the Rory O'More. (Hudson, 2026-12-03: the balance states the
  /// wave's hands, so read them rather than guess.)
  static void _foldRoryWaveAcrossPhrases(
    List<Figure> figures,
    List<Figure> next,
    Map<Figure, Figure> roryBalances,
  ) {
    if (figures.isEmpty || next.isEmpty) return;
    final wave = figures.last;
    if (wave.move != 'form_short_waves' && wave.move != 'pass_the_ocean') {
      return;
    }
    final balance = roryBalances[next.first];
    if (balance == null) return;
    final balanced = _foldTrailingBalanceIntoWave(wave, balance);
    if (balanced == null) return;
    final params = Map<String, Object?>.of(balanced.params)
      ..remove('balance')
      ..remove('beats');
    final beats = wave.params['beats'];
    figures[figures.length - 1] = wave.copyWith(
      params: {...params, 'beats': ?beats},
    );
  }

  /// A fold that crosses a phrase boundary (#2331), as
  /// [_foldCentreWaveAcrossPhrases] does for a centre wave: a bare `form long
  /// wave` that ends one phrase, and the balance of that wave that opens the
  /// next, are one figure — never a long-waves figure followed by a second,
  /// balanced one. [figures] holds the earlier phrases (its last figure is the
  /// previous phrase's last); [next] is this phrase's figures, already merged.
  ///
  /// The decision is exactly the in-phrase one ([_foldTrailingBalanceIntoWave]
  /// after [_inCenterFollower]), made on the ORIGINAL balance line: a balance
  /// [_promoteBalanceWaveLines] already turned into `form_long_waves` is looked
  /// up in [promotedFrom] (keyed by the promoted figure, valued by the source
  /// line), because a promoted figure is no longer a balance-wave line to
  /// [_isBalanceWaveLine].
  ///
  /// The wave takes no beats, so the dance's beat total and every surviving
  /// figure's section are unchanged; the folded figure sits where the balance's
  /// beats are, at the start of the later phrase. Only top-level figures take
  /// part: a wave inside a grouped compound is not the phrase's last figure.
  /// Progression is dance-level in TCB, so no per-figure flag is merged.
  ///
  /// A `for all` balance keeps the wave's whole line as text instead
  /// ([_keepForAllWaveLineAsText]), as in the phrase.
  static void _foldLongWaveAcrossPhrases(
    List<Figure> figures,
    List<Figure> next,
    Map<Figure, Figure> promotedFrom,
    Map<Figure, _WaveLine> waveLines,
  ) {
    if (figures.isEmpty || next.isEmpty) return;
    final wave = figures.last;
    if (!_isTcbLongWave(wave) || wave.beats != 0) return;
    final first = next.first;
    final balance = promotedFrom[first] ?? first;
    if (!_isBalanceWaveLine(balance)) return;
    if (_keepForAllWaveLineAsText(figures, wave, balance, waveLines)) return;
    final followed = _inCenterFollower(wave, balance);
    figures[figures.length - 1] = followed;
    if (!_isOceanWaveMove(followed)) return;
    final folded = _foldTrailingBalanceIntoWave(followed, balance);
    if (folded == null && _decidesBareWave(wave, balance)) {
      // As within a phrase: the deciding balance could not be read into the
      // wave, so the wave's line stays text (decision sheet question 67),
      // and so does the balance.
      figures[figures.length - 1] = wave;
      _putWaveLineBackAsText(figures, wave, waveLines);
      return;
    }
    if (folded == null) {
      // Refused: a balance the phrase promoted on its own would be a second
      // long-waves figure straight after this one, so it goes back to text,
      // as it would within a phrase.
      if (_isTcbLongWave(followed) &&
          first.move == 'form_long_waves' &&
          !identical(balance, first)) {
        next[0] = balance;
      }
      return;
    }
    figures.removeLast();
    next[0] = folded;
  }

  /// A 0-beat centre wave that ends one phrase (`Men allemande right 1 & 1/4;
  /// form long wave in center`, dance 953 A1) and the same role's balance of
  /// it that opens the next (`Men balance long wave in center`, A2) are one
  /// figure: the wave leaves the earlier phrase and takes the balance's place
  /// as `form_a_long_wave` with `balance: true` and the balance's beats, while
  /// the clause before it (the allemande) stays where it was. The
  /// maintainer's ruling, 2026-12-11: "in this case the allemande would
  /// remain in B1 but the form long wave would move to the B2 to join the
  /// balance - this is preferable to multiple "form long/short waves" lines
  /// where the first one is a 0 beat form-a-wave figure and the immediately
  /// following line is the same wave but with a balance."
  ///
  /// [figures] holds the earlier phrases, and the caller calls this only
  /// when the phrase just before [next] gave figures, so `figures.last` is
  /// that phrase's last figure; [next] is this phrase's figures, already
  /// merged. The wave takes no beats, so no other figure's section moves.
  /// The decision is the in-phrase fold's ([_foldTrailingBalanceIntoWave]),
  /// and the balance must name the wave's own role (its stated `who`, else
  /// the move's default), so the pair stays apart when the balance is
  /// another role's or names none, when the wave is already balanced, and
  /// when the wave has beats of its own (`(2) Men walk forward; form long
  /// wave in center`, dance 15285). The caller also keeps them apart when an
  /// empty phrase lies between. *(The no-role, own-beats and empty-phrase
  /// limits are agent's calls, 2026-12-11, not the ruling's: each keeps
  /// a pair the ruling did not describe custom rather than guess.)*
  static void _foldCentreWaveAcrossPhrases(
    List<Figure> figures,
    List<Figure> next,
  ) {
    if (figures.isEmpty || next.isEmpty) return;
    final wave = figures.last;
    if (wave.isCustom || wave.move != 'form_a_long_wave' || wave.beats != 0) {
      return;
    }
    final balance = next.first;
    if (!balance.isCustom || !_isBalanceWaveLine(balance)) return;
    final balanceWho = _balanceWaveWho(balance);
    if (balanceWho == null || balanceWho != _centreWaveWho(wave)) return;
    final folded = _foldTrailingBalanceIntoWave(wave, balance);
    if (folded == null) return;
    figures.removeLast();
    next[0] = folded;
  }

  /// A 0-beat wave of four that ends one phrase (`Petronella turn; form wave of
  /// four`, dance 10434 A1) and the balance of it that opens the next (`Balance
  /// wave of four (NR,WL)`, A2) are one figure, in the phrase the balance is
  /// danced in, as [_foldCentreWaveAcrossPhrases] makes of a centre wave (the
  /// maintainer, 27 December 2026: "These should be one figure, included in the
  /// phrase where the balance happens").
  ///
  /// The decision is the in-phrase fold's ([_foldTrailingBalanceIntoWave]), so a
  /// pair it refuses stays two figures. A wave with beats of its own stays in its
  /// phrase, since moving it would move those beats *(agent's call)*.
  ///
  /// The wave may be the last step of a titled block that ends the phrase
  /// (`Right and left by:`, whose last step is `(2) Women pass left; form wave of
  /// four`, dance 6417): the block keeps its title, its beats and its other steps,
  /// where two or more are left to be one.
  static void _foldShortWaveAcrossPhrases(
    List<Figure> figures,
    List<Figure> next,
  ) {
    if (figures.isEmpty || next.isEmpty) return;
    final last = figures.last;
    final block = last.isSequence && last.subFigures.length > 2 ? last : null;
    final wave = block?.subFigures.last ?? last;
    if (wave.move != 'form_short_waves' || wave.beats != 0) return;
    if (!_isBalanceWaveLine(next.first)) return;
    final folded = _foldTrailingBalanceIntoWave(wave, next.first);
    if (folded == null) return;
    figures.removeLast();
    if (block != null) {
      figures.add(
        block.copyWith(
          params: {
            ...block.params,
            'figures': [...block.subFigures]..removeLast(),
          },
        ),
      );
    }
    next[0] = folded;
  }

  /// A centre wave's `who`: the one it states, else the move's default.
  static Object? _centreWaveWho(Figure wave) =>
      wave.params['who'] ??
      contraTaxonomy.resolve(wave.move)?.params['who']?.defaultValue;

  /// Parses one phrase's raw figure lines into figures, collapsing TCB's
  /// compound convention ([_tryParseCompound]) into one or more figures and
  /// routing every other line through the per-line parser unchanged.
  /// [standaloneSquareThroughs] collects the square throughs the per-line
  /// parser leaves for after the merge (see [_parseFigureLine]), and
  /// [namedCompounds] the named blocks emitted as their children, for
  /// [_groupNamedCompounds] to group after the merge. [waveLines] records,
  /// for each line that ends in a bare long wave, that line's figures and its
  /// text (see [_WaveLine]).
  List<Figure> _parsePhraseFigures(
    List<String> rawLines,
    Map<Figure, String> standaloneSquareThroughs,
    List<_NamedCompound> namedCompounds,
    Map<Figure, _WaveLine> waveLines,
    Map<Figure, Figure> passListLines,
    Map<Figure, _WaveLine> batchDCentreWaveLines,
    Set<Figure> eitherOrFigures,
    Set<Figure> qualifiedFigures,
  ) {
    final out = <Figure>[];
    var i = 0;
    while (i < rawLines.length) {
      final compound = _tryParseCompound(rawLines, i);
      if (compound != null) {
        out.addAll(compound.figures);
        if (compound.named case final named?) namedCompounds.add(named);
        i = compound.nextIndex;
        continue;
      }
      out.addAll(
        _parseFigureLine(
          rawLines[i],
          standaloneSquareThroughs,
          waveLines,
          passListLines,
          batchDCentreWaveLines,
          eitherOrFigures,
          qualifiedFigures,
        ),
      );
      i += 1;
    }
    return out;
  }

  /// Attempts to read a TCB **compound figure** starting at [start]: a parent
  /// line `(beats) Name:` (trailing colon; a hole-in-the-wall heading may
  /// leave it out, [_colonlessHoleInTheWall]) followed by one or more lines with
  /// strictly greater leading indentation whose `(beats)` values sum EXACTLY to
  /// the parent's. This is TCB's convention for expressing a named figure as its
  /// component sub-figures (e.g. `(6) Revolving door:` == `(4) Partner star
  /// promenade ½` + `(2) Women allemande right ½`); the children are the
  /// figure's *definition*, not additional choreography.
  ///
  /// On a confident match the block collapses to one of three readings, in
  /// order:
  /// - **Known parent** — the parent name structures to a single taxonomy move
  ///   (e.g. `revolving_door`): emit that ONE structured figure carrying the
  ///   PARENT's beats. The children are subsumed; their (scrubbed)
  ///   decomposition rides along in the figure `note` so nothing the source
  ///   stated is dropped. **Unchanged behaviour.**
  /// - **Unknown parent whose children ALL structure (#295)** — the parent is a
  ///   shorthand the taxonomy does not model but TCB decomposes itself into
  ///   moves we DO have (`flutterwheel` == `allemande ½` + `star promenade ½`):
  ///   emit the CHILDREN, each carrying its OWN stated beats. The exact-sum
  ///   guard below already proves those sum to the parent's, so the section
  ///   total is byte-identical to the collapsed reading. The parent's shorthand
  ///   name is preserved as a `note` on the FIRST child rather than dropped,
  ///   and the block is recorded as a [_NamedCompound] so that, after the
  ///   cross-line merge, [_groupNamedCompounds] can make it one sequence
  ///   titled with that name instead.
  /// - **Anything else** — one [customFigure] with the parent text and the
  ///   parent's beats, children in the note. This is the fallback whenever ANY
  ///   child fails to structure, so a block is never half-structured. A
  ///   block whose children all read once the dance's lenders read the ones
  ///   still unread is one sequence of those children titled with its name
  ///   instead (never the loose children). Failing that, a parent that reads
  ///   as figures borrowed from English dances ([readTcbBorrowedFigures],
  ///   ADR-010 §4.4) is those figures, the children in the first one's note,
  ///   as for a known parent. In a block read as its children, an unread side
  ///   of a child that is a meanwhile may be a lender's figure.
  ///
  /// Returns `null` when [start] is not a compound parent, so the caller parses
  /// the line normally. Tolerant of untrusted input: a missing/non-numeric beat,
  /// no children, a colon with no indented followers, or children that do not
  /// sum to the parent all decline the collapse (safe fallback, never a throw).
  _Compound? _tryParseCompound(List<String> lines, int start) {
    final parent =
        _compoundParent.firstMatch(lines[start]) ??
        _colonlessHoleInTheWall(lines[start]);
    if (parent == null) return null;
    final parentIndent = parent.group(1)!.length;
    final parentBeats = _spanBeats(parent.group(2)!, parent.group(3));
    if (parentBeats == null || parentBeats <= 0) return null;
    final parentText = parent.group(4)!.trim();
    if (parentText.isEmpty) return null;

    // Collect strictly-more-indented `(beats) text` children until the block
    // returns to the parent's column (or a non-beats / non-indented line). We do
    // NOT recurse into deeper nesting — a nested grandchild would double-count
    // and fail the exact-sum guard below, declining the collapse safely.
    final childTexts = <String>[];
    final childBeats = <int>[];
    var childBeatsSum = 0;
    var i = start + 1;
    while (i < lines.length) {
      final child = _indentedBeats.firstMatch(lines[i]);
      if (child == null) break;
      final childIndent = child.group(1)!.length;
      if (childIndent <= parentIndent) break;
      final beats = _spanBeats(child.group(2)!, child.group(3));
      if (beats == null) break;
      childBeatsSum += beats;
      childBeats.add(beats);
      childTexts.add('($beats) ${child.group(4)!.trim()}');
      i += 1;
    }

    // Confidence guard: at least one child, summing EXACTLY to the parent.
    if (childTexts.isEmpty || childBeatsSum != parentBeats) return null;

    final doubleSlice = _doubleSlice(
      parentText,
      childTexts,
      childBeats,
      parentBeats,
    );
    // The parent is a single atomic figure carrying the parent's beats. A
    // recognised parent structures (revolving_door, …); anything else — or a
    // parent that would itself split on `;` — stays ONE custom figure. Never
    // split into the children. Every stored text must go through
    // `scrubFigureText` for consistency with the rest of the importer:
    // `parseFigureLine` already scrubs (both its structured and custom-fallback
    // results), so reuse it directly for the known and unknown-parent cases;
    // only the top-level-`;` case builds its own custom figure and must scrub
    // the raw text itself. Guard the extreme empty-after-scrub case so
    // `customFigure` is never handed empty text (parse-never-fails: decline).
    final Figure base;
    final hole = doubleSlice == null
        ? tcbHoleInTheWall(
            parentText,
            beats: parentBeats,
            steps: HoleInTheWallSteps.read(childTexts),
          )
        : null;
    if (doubleSlice != null) {
      base = doubleSlice;
    } else if (hole != null) {
      // T6 batch E, row 33: the maintainer's own definition of the trade,
      // whatever steps the heading writes under it, which ride along in the
      // note as a known parent's do.
      base = hole;
    } else {
      var parsed = parseFigureLine(
        parentText,
        beats: parentBeats,
        frontEnd: tcbFigureFrontEnd,
      );
      // A parent that reads only by keeping a qualifier as its note (T6 batch
      // D: `Modified right and left through with partner:`, `Right and left
      // through in a triangle:`) is a known parent only when its children do
      // not all read: a block whose children all read stays the sequence
      // titled with its name, as it was before those readings *(agent's
      // call, 2026-12-11; see parseTcbFigureLineWithoutQualifierNotes)*. So is
      // one whose children read with the lenders, since a chain marked modified
      // loses what its steps say (the maintainer, 23 December 2026).
      if (parsed != null && !parsed.isCustom) {
        final plain = parseTcbFigureLineWithoutQualifierNotes(
          parentText,
          beats: parentBeats,
        );
        if (plain != null && plain.isCustom) {
          if (_structuredCompoundChildren(childTexts, childBeats) != null) {
            parsed = plain;
          } else if (_lentCompound(plain, childTexts, childBeats)
              case final f?) {
            return _Compound([f], i);
          }
        }
      }
      if (parsed != null &&
          !parsed.isCustom &&
          !hasTopLevelSeparator(parentText, ';')) {
        // known parent → structured taxonomy move (scrubbed)
        base = _revolvingDoorFromChildren(parsed, childTexts, childBeats);
      } else if (parsed != null && parsed.isCustom) {
        // Unknown parent: prefer TCB's OWN decomposition when every child
        // independently structures (#295) — the shorthand is expressible as moves
        // the taxonomy already has, so emitting the children beats keeping a
        // custom figure whose definition is stranded in a note.
        final children = _structuredCompoundChildren(childTexts, childBeats);
        if (children != null) {
          return _childrenCompound(children, parsed, parentBeats, i);
        }
        // Then the children with the lenders reading the ones still unread, as
        // under a title marked with a qualifier above.
        if (_lentCompound(parsed, childTexts, childBeats) case final f?) {
          return _Compound([f], i);
        }
        // Last, a parent the Caller's Box reading leaves unrecognized may read
        // as figures borrowed from English dances (ADR-010 §4.4), which carry
        // the decomposition as the known parent's figure does.
        final borrowed = readTcbBorrowedFigures(
          parentText,
          beats: parentBeats,
          danceForm: danceForm,
        );
        if (borrowed != null) {
          return _Compound([
            _withDecompositionNote(borrowed.first, childTexts),
            ...borrowed.skip(1),
          ], i);
        }
        base = parsed; // unknown parent → already-scrubbed custom fallback
      } else {
        // A structured parent carrying a top-level `;` (would fan into clauses):
        // keep it whole as one scrubbed custom figure instead of splitting.
        final scrubbed = scrubFigureText(parentText);
        if (scrubbed.isEmpty) {
          if (parsed == null) return null;
          base = parsed;
        } else {
          base = customFigure(
            scrubbed,
            beats: parentBeats,
            origin: CustomOrigin.importGap,
          );
        }
      }
    }

    return _Compound([_withDecompositionNote(base, childTexts)], i);
  }

  /// The block [parent] heads as one sequence titled with its name, its children
  /// read with the lenders where contra leaves one unread, or null. Never the
  /// loose children (the maintainer, 25 December 2026). It is made here, before
  /// the cross-line merge, since a fold with a line beside the block would leave
  /// it loose (agent's call, ADR-010 §9), and so before the check of the
  /// phrase's length, which no block of the corpus fails.
  Figure? _lentCompound(
    Figure parent,
    List<String> childTexts,
    List<int> childBeats,
  ) {
    final children = _structuredCompoundChildren(
      childTexts,
      childBeats,
      borrow: true,
    );
    if (children == null) return null;
    final block = _childrenCompound(children, parent, parent.beats, 0);
    return switch (block.named) {
      final named? => _namedSequence(named, block.figures, 0),
      null => null,
    };
  }

  /// [base] with a compound's source decomposition, its [childTexts]
  /// (scrubbed), as its note, so the definition is not lost, appended to any
  /// note the recognizer already attached.
  static Figure _withDecompositionNote(Figure base, List<String> childTexts) {
    final decomposition = childTexts
        .map((c) => _scrubCompoundChild(c))
        .join('; ');
    final note = [
      if (base.note != null && base.note!.trim().isNotEmpty) base.note!.trim(),
      decomposition,
    ].join(' — ');
    return base.copyWith(note: note);
  }

  /// A `Revolving door:` parent read from the decomposition TCB writes under
  /// it, rather than left at the taxonomy's defaults (role2s by the right,
  /// dropping off partners): the centre `allemande` child names who leads and
  /// by which hand, and the `star_promenade` child whom they carry. For All,
  /// There Exists, Such That (TCB 15816) writes "Partner star promenade 1/2
  /// (MR)" then "Men allemande right 1/2", a revolving door led by the role1s
  /// by the right that drops off partners (Hudson's failure-sheet note,
  /// 2026-12-05); Cup of Joe (9720) carries neighbours. A param the parent
  /// line states itself (`Women revolving door:`) wins over the children, and
  /// a child that does not read, a centre allemande not of one role, or a
  /// star promenade naming the leaders themselves (the taxonomy's role2s when
  /// nothing names them), leaves that param as it was. The centre turn's hand
  /// is taken only when that turn is danced by the leaders. The first centre
  /// allemande danced by one role is read *(all agent's calls)*.
  static Figure _revolvingDoorFromChildren(
    Figure parsed,
    List<String> childTexts,
    List<int> childBeats,
  ) {
    if (parsed.move != 'revolving_door') return parsed;
    final stated = parsed.params;
    String? who;
    String? hand;
    String? whom;
    for (var k = 0; k < childTexts.length; k++) {
      final child = parseFigureLine(
        childTexts[k],
        beats: childBeats[k],
        frontEnd: tcbFigureFrontEnd,
      );
      if (child == null || child.isCustom) continue;
      if (child.move == 'allemande' && who == null) {
        final turner = child.params['who'];
        if (turner == 'role1s' || turner == 'role2s') {
          who = turner as String;
          final turnHand = child.params['hand'];
          if (turnHand is String) hand = turnHand;
        }
      } else if (child.move == 'star_promenade' && whom == null) {
        // A child with no subject states `who: unspecified` (#2789, ruling
        // 2c); `whom` admits no such value, so it stays unstated.
        final carried = child.params['who'];
        if (carried is String && carried != ParamVocab.unspecified) {
          whom = carried;
        }
      }
    }
    final turner = who;
    final leaders = (stated['who'] as String?) ?? who ?? 'role2s';
    if (whom != null && whom == leaders) whom = null;
    // A hand for a centre turn the parent line gives to other dancers says
    // nothing about how the leaders turn.
    if (turner != leaders) hand = null;
    final params = {
      ...parsed.params,
      if (who != null && !stated.containsKey('who')) 'who': who,
      if (hand != null && !stated.containsKey('hand')) 'hand': hand,
      if (whom != null && !stated.containsKey('whom')) 'whom': whom,
    };
    return parsed.copyWith(params: params);
  }

  /// The CallersBox Double-slice records use this exact eight-beat,
  /// two-diagonal definition: forward on the left diagonal, then back on the
  /// other. It maps to the existing diagonal return variant *(user-ruled
  /// 2026-11-24: a double slice is a slice that backs up on a diagonal)*;
  /// near-matches remain the ordinary atomic custom parent.
  ///
  /// The children name whom each diagonal meets: the first and second shadow
  /// (`S1` then `S2`), or a neighbour and the next one (`N1` then `N2`, `N2`
  /// then `N3`, the only neighbour spellings in the corpus). Any other pairing
  /// stays custom. *(Accepting the neighbour
  /// spellings: agent's call.)*
  static Figure? _doubleSlice(
    String parentText,
    List<String> childTexts,
    List<int> childBeats,
    int parentBeats,
  ) {
    final parent = _doubleSliceParent.firstMatch(parentText.trim());
    if (parent == null ||
        parentBeats != 8 ||
        childBeats.length != 2 ||
        childBeats[0] != 4 ||
        childBeats[1] != 4 ||
        childTexts.length != 2) {
      return null;
    }
    final forward = _doubleSliceForward.firstMatch(childTexts[0]);
    final back = _doubleSliceFallBack.firstMatch(childTexts[1]);
    if (forward == null || back == null) return null;
    final first = forward[1]!.toLowerCase();
    final second = back[1]!.toLowerCase();
    final shadows = first == 's1' && second == 's2';
    final neighbours =
        first[0] == 'n' &&
        second[0] == 'n' &&
        int.parse(second.substring(1)) == int.parse(first.substring(1)) + 1;
    if (!shadows && !neighbours) return null;
    return Figure(
      move: 'slice',
      params: {
        'slice': parent.group(1)!.toLowerCase(),
        'return': 'diagonal',
        'beats': parentBeats,
      },
    );
  }

  static final RegExp _doubleSliceParent = RegExp(
    r'^double\s+slice\s+(left|right)$',
    caseSensitive: false,
  );
  static final RegExp _doubleSliceForward = RegExp(
    r'^\(4\)\s+on left diagonal,\s+go forward to (s1|n[12])$',
    caseSensitive: false,
  );
  static final RegExp _doubleSliceFallBack = RegExp(
    r'^\(4\)\s+on other diagonal,\s+fall back to (s2|n[23])$',
    caseSensitive: false,
  );

  /// Makes each named compound block ([_NamedCompound]) one sequence titled
  /// with the block's name, `"flutterwheel - <its figures>"`, in place of its
  /// children emitted one by one with the name as the first child's note.
  ///
  /// It runs AFTER the cross-line merge and groups a block only when every
  /// figure it emitted came through that merge untouched, still adjacent and
  /// in order (the same objects, compared by identity). A fold that consumed
  /// any of them, inside the block or across its edge (a balance line before
  /// it folding into its first child), means the block keeps the flat form
  /// the merge produced. So grouping never costs a fold: the choreography is
  /// exactly what the flat form says, and only its grouping differs.
  ///
  /// A block also stays flat when it cannot be a sequence: longer than the
  /// phrase of [structure] it starts in, counted from [startBeat] (a sequence
  /// must fit that phrase, as the editor requires and `deriveSections` warns,
  /// [sequenceExceedsPhrase]), fewer than two or
  /// more than [kMaxSequenceFigures] figures, a figure that is itself a
  /// sequence, a nested container deeper than the model allows, or a name the
  /// title would have to shorten or rewrite ([normalizeContainerTitle]). The
  /// first-child note says the name in full there, as it always has.
  ///
  /// The sequence carries the block's own [_NamedCompound.beats], which the
  /// compound guard has already proven equal to its children's sum, so the
  /// section totals are unchanged; the first child gets its own note back.
  static List<Figure> _groupNamedCompounds(
    List<Figure> figures,
    List<_NamedCompound> named, {
    required PhraseStructure structure,
    required int startBeat,
  }) {
    if (named.isEmpty) return figures;
    final byFirst = Map<Figure, _NamedCompound>.identity();
    for (final block in named) {
      byFirst[block.emitted.first] = block;
    }
    final out = <Figure>[];
    var beat = startBeat;
    var i = 0;
    while (i < figures.length) {
      final block = byFirst[figures[i]];
      final grouped =
          block == null || block.beats > structure.phraseBeatsAt(beat)
          ? null
          : _namedSequence(block, figures, i);
      if (grouped != null) {
        out.add(grouped);
        beat += grouped.beats;
        i += block!.emitted.length;
        continue;
      }
      out.add(figures[i]);
      beat += figures[i].beats;
      i += 1;
    }
    return out;
  }

  /// [block] as one titled sequence when its figures sit untouched at
  /// [figures] from [start] and it can be a sequence, else `null`. See
  /// [_groupNamedCompounds].
  static Figure? _namedSequence(
    _NamedCompound block,
    List<Figure> figures,
    int start,
  ) {
    final emitted = block.emitted;
    if (emitted.length < 2 || emitted.length > kMaxSequenceFigures) {
      return null;
    }
    if (start + emitted.length > figures.length) return null;
    for (var k = 0; k < emitted.length; k++) {
      if (!identical(figures[start + k], emitted[k])) return null;
    }
    if (normalizeContainerTitle(block.name) != block.name) return null;
    try {
      return Figure.sequence(
        figures: block.children,
        beats: block.beats,
        title: block.name,
      );
    } on ArgumentError {
      // A child the model will not hold in a sequence (another sequence, or
      // a container below a container): keep the block flat.
      return null;
    }
  }

  /// Parses a compound's children into structured figures, or `null` when ANY
  /// child fails to structure — the all-or-nothing guard that keeps a block from
  /// ever being emitted half-structured.
  ///
  /// Each child keeps its OWN source-stated beats (already proven by the
  /// caller's exact-sum guard to total the parent's), and is routed through the
  /// same [parseFigureLines] every other TCB line uses — so a child that is
  /// itself a `;`-compound splits with the source total preserved on its first
  /// clause, exactly as it would as a top-level line.
  ///
  /// With [borrow], a child contra leaves as text goes whole to the dance's
  /// lenders, as a line of its own does ([_lentStep], ADR-010 §4.4). The caller
  /// sets it once contra has left a child unread, under a title contra does not
  /// read or reads only with a qualifier, and before it takes that title with
  /// the qualifier or as a lender's figure (ADR-010 §9). A child that is a
  /// meanwhile with an unread side counts as structured either way;
  /// [_childrenCompound] has the lenders read that side.
  List<Figure>? _structuredCompoundChildren(
    List<String> childTexts,
    List<int> childBeats, {
    bool borrow = false,
  }) {
    final out = <Figure>[];
    for (var i = 0; i < childTexts.length; i++) {
      final text = _beatsPrefix.firstMatch(childTexts[i])?.group(3) ?? '';
      if (text.trim().isEmpty) return null;
      final own = parseFigureLines(
        text.trim(),
        beats: childBeats[i],
        frontEnd: tcbFigureFrontEnd,
        laterClausesShareLineCount: true,
      );
      final parsed = own.any((f) => f.isCustom) && borrow
          ? _lentStep(text.trim(), childBeats[i])
          : own;
      if (parsed == null || parsed.isEmpty || parsed.any((f) => f.isCustom)) {
        return null;
      }
      for (final figure in parsed) {
        if (!isPassListSequence(figure)) {
          out.add(figure);
          continue;
        }
        // A grand right and left or weave the ring child is never a sequence
        // of its own: nothing here knows where it starts, so its fit to the
        // phrase could not be checked ([_fitPassListSequences] sees only
        // top-level lines). A plain grand right and left is its flat run,
        // as before the 2026-12-11 ruling; any other keeps the block on its
        // custom fallback *(agent's call, 2026-12-11: the corpus writes no
        // such child)*.
        final run = grandRightAndLeftFlatRun(figure);
        if (run == null) return null;
        out.addAll(run);
      }
    }
    return out.isEmpty ? null : out;
  }

  /// [text], a compound's child of [beats] beats that contra's grammar leaves
  /// as text, read whole by the dance's lenders as a line of its own is
  /// ([readTcbBorrowedFigures]), or null when they do not read it.
  ///
  /// Null too when the figures they read do not count what the child counts.
  /// The exact-sum guard proved the block's source counts, and a lender's
  /// reading can carry others: English reads `(0) Twos arch, ones lead up`
  /// as a sequence with its own default count, and a second step after a
  /// `;` with a count of its own. Such a child stays unread, so its block
  /// keeps the custom fallback and the section total it had.
  List<Figure>? _lentStep(String text, int beats) {
    final read = readTcbBorrowedFigures(
      text,
      beats: beats,
      danceForm: danceForm,
    );
    if (read == null) return null;
    var counted = 0;
    for (final figure in read) {
      counted += figure.beats;
    }
    return counted == beats ? read : null;
  }

  /// A block read as its [children] (every one structured) under [parsed],
  /// its unread title, of [parentBeats] beats, ending before line
  /// [nextIndex].
  ///
  /// Each unread side of a child that is a meanwhile is read by the dance's
  /// lenders, as a `||` line of its own has its sides read
  /// ([_withBorrowedSides], ADR-010 §4.4). The figures the block puts in the
  /// phrase take every such reading (a block the lenders helped read puts only
  /// its titled sequence there, [_tryParseCompound]). The children kept for the titled
  /// sequence the block may become ([_groupNamedCompounds]) take a side only
  /// where it reads as one figure: a side that reads as a sequence (`Women
  /// set and turn single`) would sit below a meanwhile below that titled
  /// sequence, which is deeper than the model holds, so the block would lose
  /// its title's grouping. There the side stays text, as Re-check leaves it
  /// in the stored sequence.
  _Compound _childrenCompound(
    List<Figure> children,
    Figure parsed,
    int parentBeats,
    int nextIndex,
  ) {
    final emitted = _withParentShorthandNote(
      _withBorrowedSides(children, danceForm),
      parsed,
    );
    final name = (parsed.params['text'] as String? ?? '').trim();
    return _Compound(
      emitted,
      nextIndex,
      named: name.isEmpty
          ? null
          : _NamedCompound(
              name: name,
              beats: parentBeats,
              emitted: emitted,
              children: withBorrowedSides(children, (text, beats) {
                final read = readTcbBorrowedFigures(
                  text,
                  beats: beats,
                  danceForm: danceForm,
                );
                return read == null || read.any((f) => f.isContainer)
                    ? null
                    : read;
              }),
            ),
    );
  }

  /// Preserves the parent shorthand's name (the scrubbed parent text carried by
  /// its custom [parsed] figure) as a `note` on the FIRST emitted child, joined
  /// to any note that child's own recognizer attached.
  ///
  /// The children express the choreography, but the shorthand ("flutterwheel")
  /// is the caller-meaningful NAME of the figure and the only thing the
  /// decomposition would otherwise drop, so it is kept rather than lost.
  static List<Figure> _withParentShorthandNote(
    List<Figure> children,
    Figure parsed,
  ) {
    final shorthand = (parsed.params['text'] as String? ?? '').trim();
    if (shorthand.isEmpty) return children;
    final first = children.first;
    final existing = first.note?.trim();
    final note = (existing == null || existing.isEmpty)
        ? shorthand
        : '$existing — $shorthand';
    return [first.copyWith(note: note), ...children.skip(1)];
  }

  /// Scrubs one `(beats) text` child line for storage in a compound's note,
  /// keeping its beat count but routing the prose through the shared
  /// canonicalization chokepoint (gendered terms → role tokens) so the note
  /// reads dialect-agnostically like every other imported figure text.
  static String _scrubCompoundChild(String childLine) {
    final match = _beatsPrefix.firstMatch(childLine);
    if (match == null) return scrubFigureText(childLine);
    final start = match.group(1)!;
    final endStr = match.group(2);
    final beatsLabel = endStr == null ? start : '$start-$endStr';
    final scrubbed = scrubFigureText(match.group(3)!);
    return scrubbed.isEmpty ? '($beatsLabel)' : '($beatsLabel) $scrubbed';
  }

  /// Parses one TCB figure line `(beats) text` into one or more figures. A
  /// missing prefix or `(0)` means a 0-beat line (a formation label). The
  /// scrubbed dance prose is stored as clean text — section grouping is not
  /// embedded in the text (it derives from beats). Returns an empty list for a
  /// line that is empty after scrubbing (nothing to store).
  ///
  /// A compound line joined by top-level `;` (`do A; then do B`) is split into
  /// one figure per clause by [parseFigureLines], which keeps the whole line
  /// custom unless every clause structures and preserves the source beats total
  /// on the first clause. Single-clause lines behave exactly as before.
  ///
  /// The balance a line's beats imply ([withBeatImpliedBalance], #1975) is
  /// applied here, except to a line that reads as one square through: that one
  /// is recorded in [standaloneSquareThroughs] with its text and given its
  /// balance after the cross-line merge, and only if no balance line folded
  /// into it. Applying it first would stop Fold 1 taking in a balance line
  /// before a square through long enough for its own balance, which main
  /// folds: `(4) Partner balance` + `(12) Square through 4 (…)`.
  ///
  /// A line read as one sequence (a grand right and left or weave the ring,
  /// [grandRightAndLeftFromPassList], [weaveTheRingFromPassList]) is recorded
  /// in [passListLines] with the custom figure the line was before, for
  /// [_fitPassListSequences].
  ///
  /// A line this reading leaves unrecognized (a custom anywhere in it) is read
  /// again as one sequence of its steps ([readTcbSteps]), then as figures
  /// borrowed from English dances ([readTcbBorrowedFigures], ADR-010 §4.4), and the folds after this see that reading in its place.
  List<Figure> _parseFigureLine(
    String line,
    Map<Figure, String> standaloneSquareThroughs, [
    Map<Figure, _WaveLine>? waveLines,
    Map<Figure, Figure>? passListLines,
    Map<Figure, _WaveLine>? batchDCentreWaveLines,
    Set<Figure>? eitherOrFigures,
    Set<Figure>? qualifiedFigures,
  ]) {
    final match = _beatsPrefix.firstMatch(line);
    int beats = 0;
    String text = line.trim();
    if (match != null) {
      final start = int.tryParse(match.group(1)!) ?? 0;
      final endStr = match.group(2);
      if (endStr != null) {
        // A `(START-END)` range gives an absolute, inclusive beat span (TCB uses
        // it for simultaneous / positioned figures, e.g. `(5-16) Hey …`): the
        // duration is END - START + 1 (verified against the corpus, where the
        // common spans land on 4 and 8 beats). Overlapping simultaneous ranges
        // in a phrase can still exceed the phrase total, but that is inherent to
        // the notation and no worse than the previous behaviour, which left the
        // whole prefix in the text (beats 0 + forced custom).
        final end = int.tryParse(endStr) ?? start;
        beats = end >= start ? end - start + 1 : 0;
      } else {
        beats = start;
      }
      text = match.group(3)!.trim();
    }
    // Route through the shared parser: recognised moves become structured
    // figures; the rest fall back to custom. Empty when the line is empty
    // after scrubbing.
    final figures = parseFigureLines(
      text,
      beats: beats,
      frontEnd: tcbFigureFrontEnd,
      laterClausesShareLineCount: true,
    ).map(_preserveBalanceWaveBracketNote).toList();
    if (figures.length == 1 && figures.single.move == 'square_through') {
      standaloneSquareThroughs[figures.single] = text;
      return figures;
    }
    if (passListLines != null &&
        figures.length == 1 &&
        isPassListSequence(figures.single)) {
      passListLines[figures.single] = customFigure(
        scrubFigureText(text),
        beats: beats,
        origin: CustomOrigin.importGap,
      );
    }
    final own = withBeatImpliedBalance(text, figures);
    final out = leavesLineUnread(own)
        ? switch (readTcbSteps(text, beats: beats, danceForm: danceForm)) {
            final read? => [read],
            null =>
              readTcbBorrowedFigures(
                    text,
                    beats: beats,
                    danceForm: danceForm,
                  ) ??
                  switch (readTcbWhileLine(
                    text,
                    beats: beats,
                    danceForm: danceForm,
                  )) {
                    final read? => [read],
                    null => _withBorrowedSides(own, danceForm),
                  },
          }
        : own;
    if (eitherOrFigures != null && hasTopLevelSeparator(text, '//')) {
      eitherOrFigures.addAll(out);
    }
    // A figure only the T6 batch D readers give, with the note they add
    // (`modified`, a formation prefix, a trailing clause), is held out of
    // any fold that would move that note onto another figure
    // ([_mergeCrossLineFigures]).
    if (qualifiedFigures != null &&
        out.any((f) => !f.isCustom && f.note != null)) {
      final plain = withBeatImpliedBalance(
        text,
        parseTcbFigureLinesWithoutQualifierNotes(
          text,
          beats: beats,
        ).map(_preserveBalanceWaveBracketNote).toList(),
      );
      qualifiedFigures.addAll(
        out.where((f) => !f.isCustom && f.note != null && !plain.contains(f)),
      );
    }
    if (batchDCentreWaveLines != null &&
        out.length > 1 &&
        out.last.move == 'form_a_long_wave' &&
        parseTcbFigureLinesWithoutQualifierNotes(
          text,
          beats: beats,
        ).every((f) => f.isCustom)) {
      batchDCentreWaveLines[out.last] = _WaveLine(
        figures: out,
        asText: customFigure(
          scrubFigureText(text),
          beats: beats,
          origin: CustomOrigin.importGap,
        ),
      );
    }
    if (waveLines != null && out.isNotEmpty && _isBareLongWave(out.last)) {
      waveLines[out.last] = _WaveLine(
        figures: out,
        asText: customFigure(
          scrubFigureText(text),
          beats: beats,
          origin: CustomOrigin.importGap,
        ),
      );
    }
    return out;
  }

  /// The maintainer's ruling for a 10-count, four-pass grand right and left
  /// (2026-12-11): "Read them as 2 beats each and hand the extra remainder
  /// back to whatever 6-count figure shares the phrase with them". So when a
  /// phrase holds exactly two top-level lines, a 10-count four-pass grand right
  /// and left (`(10) Grand right and left (P1R;P2L;P3R;P4L)`) and one other
  /// line stating `(6)`, in either order, both
  /// are read as `(8)`: the grand right and left becomes its sequence of four
  /// 2-beat pull-bys, the other figure gets 8 beats, and the phrase total is
  /// unchanged (dance 17836: `(6) N2 C1 corner allemande left 1` / `(10)
  /// Grand right and left (PR;C3L;C2R;C1L) [with N2]`).
  ///
  /// Only that shape is rebalanced *(the coordinator's call, 2026-12-11: three
  /// passes in 8 or 10, 16 over 6 or 7, the `begin with` lines and 5 over 2
  /// stay custom)*. The lines are returned unchanged, and so read as before
  /// (the grand right and left custom), unless: neither line states a span
  /// (a compound's parent and its children are never just two lines of 10 and
  /// 6); the grand right and left reads as a
  /// four-pass sequence at 8 beats; and the other line reads the same at 8
  /// beats as at 6 but for its count, so a line whose count implies a
  /// balance at 8 and not at 6 (`Square through 2`, a box circulate:
  /// [withBeatImpliedBalance]) is left alone. A line that is itself a
  /// balance (`Partner balance`, `Balance the ring`) reads the same at
  /// either count, so it takes the 8. The other line may itself be custom
  /// (`(6) N2 C1 corner allemande left 1`, dance 17836): the ruling hands the
  /// remainder to "whatever" 6-count figure, and a custom figure's count is
  /// as much the dancers' time as any other's *(agent's call, 2026-12-11)*.
  /// Typed entry, CSV import and Re-check read one line, not its phrase entry,
  /// so there the 10-count line stays custom.
  static List<String> _rebalanceTenCountGrandRightAndLeft(List<String> lines) {
    if (lines.length != 2) return lines;
    final prefixes = [for (final l in lines) _beatsPrefix.firstMatch(l)];
    for (var i = 0; i < 2; i++) {
      final m = prefixes[i];
      if (m == null || m.group(2) != null) return lines;
    }
    final counts = [for (final m in prefixes) int.tryParse(m!.group(1)!)];
    final g = counts.indexOf(10);
    if (g == -1 || counts[1 - g] != 6) return lines;
    final grandText = prefixes[g]!.group(3)!.trim();
    final otherText = prefixes[1 - g]!.group(3)!.trim();
    final grand = grandRightAndLeftFromPassList(
      grandText,
      beats: 8,
      progression: false,
      taxonomy: null,
      scrub: null,
    );
    if (grand == null ||
        grand.length != 1 ||
        !grand.single.isSequence ||
        grand.single.subFigures.length != 4) {
      return lines;
    }
    List<Figure> readAt(int beats) => withBeatImpliedBalance(
      otherText,
      parseFigureLines(
        otherText,
        beats: beats,
        frontEnd: tcbFigureFrontEnd,
        laterClausesShareLineCount: true,
      ),
    );
    final six = readAt(6);
    final eight = readAt(8);
    if (six.isEmpty || six.length != eight.length) {
      return lines;
    }
    Figure uncounted(Figure f) =>
        f.copyWith(params: {...f.params}..remove('beats'));
    for (var i = 0; i < six.length; i++) {
      if (uncounted(six[i]) != uncounted(eight[i])) return lines;
    }
    return [
      for (var i = 0; i < 2; i++) '(8) ${i == g ? grandText : otherText}',
    ];
  }

  /// Keeps a grand right and left or weave the ring sequence read from one
  /// line ([passListLines]) only where it fits the phrase it starts in, by the
  /// check [_groupNamedCompounds] makes: its beats no more than
  /// [PhraseStructure.phraseBeatsAt] where it starts, counted from
  /// [startBeat]. One that does not fit becomes the flat run of pull-bys a
  /// plain grand right and left was before the 2026-12-11 ruling
  /// ([grandRightAndLeftFlatRun]), or, for any other such sequence (a weave
  /// the ring, or a grand right and left with a note or hand-only codes, read
  /// only since that ruling), the custom figure the line was before. Either
  /// way the beats are the line's, so the section totals do not change.
  static List<Figure> _fitPassListSequences(
    List<Figure> figures,
    Map<Figure, Figure> passListLines, {
    required PhraseStructure structure,
    required int startBeat,
  }) {
    if (passListLines.isEmpty) return figures;
    final out = <Figure>[];
    var beat = startBeat;
    for (final figure in figures) {
      final asText = passListLines[figure];
      if (asText != null && figure.beats > structure.phraseBeatsAt(beat)) {
        out.addAll(grandRightAndLeftFlatRun(figure) ?? [asText]);
      } else {
        out.add(figure);
      }
      beat += figure.beats;
    }
    return out;
  }

  // --- Cross-line merge (PR3b) -----------------------------------------------

  /// Moves a preceding balance LINE folds into (D1). `swing` takes the balance
  /// as its `prefix`; the rest take it as a `balance: true` flag.
  static const _balanceMergeMoves = {
    'swing',
    'petronella',
    'rory_o_more',
    'box_the_gnat',
    'swat_the_flea',
    // v11 balance+twirl-family move: a preceding balance line folds in as
    // `balance: true` and the summed beats (balance 4 + move 4 = 8) supply the
    // balanced beat count — the same single-source-of-truth pattern box_the_gnat
    // uses, which is why it carries no `paramBeats`. (v12: `star_through` was
    // removed from this set — it now mirrors california_twirl with no balance.)
    'box_circulate',
    // #804: ContraDB folds a preceding balance into square_through as
    // `balance: true`; TCB writes it as a separate figure. Matching ContraDB's
    // shape so both sources produce the same structured figure.
    'square_through',
  };

  /// Ocean/wave moves a TRAILING balance-WAVE line folds into (#577). TCB writes
  /// the pass-the-ocean pattern as the REVERSE of [_balanceMergeMoves]: the move
  /// first, then a `Balance wave …` line. Each move carries a `balance` flag, so
  /// the fold sets `balance: true` and sums the beats (ocean 4 + balance 4 = 8),
  /// the same single-source-of-truth beat pattern the leading-balance folds use.
  ///
  /// `form_long_waves` joined this set at taxonomy v21 (#295), which gave it the
  /// `balance` flag whose absence had previously excluded it. TCB writes the
  /// plural "form long waves" only once in the corpus (dance 2463 *Gypsy Star*
  /// B1, whose `interlocking` balance never folds: [_isBalanceWaveLine]), but
  /// since #2331 the TCB dialect reads the bare singular `form long wave` — a
  /// few hundred corpus lines — as `form_long_waves` too, and this is the fold
  /// its `Balance long wave (…, <role> face in)` line takes.
  static const _trailingBalanceMergeMoves = {
    'pass_the_ocean',
    'form_short_waves',
    'form_a_long_wave',
    'form_long_waves',
  };

  /// [current] with [next]'s `Form facing star …` as its note, or `null`.
  /// The maintainer (2026-12-11): "I imagine the next figure *is* the facing
  /// star, so forming a facing star could just be a note on the preceding
  /// figure"; and of a forming line with its own count, "Leave these
  /// custom", so [next] must take 0 beats and no beat moves. [next] must
  /// also be a custom line of exactly that wording, with at
  /// most one bracket after it ([_formFacingStarLine]) and no top-level `;`,
  /// `||`, `//` or `while`; [current] a structured figure that is not a
  /// container (whose beats are its parts') *(agent's call)*. The caller
  /// also declines an either-or [current], and one an identity-keyed map
  /// tracks for later handling (a bare long wave, a pass list, a square
  /// through), which a copy would drop out of *(agent's call)*.
  ///
  /// The same holds for a 0-count line that only says what shape the dancers
  /// form or which way they face ([isTcbFacingOrFormingStatement]: `Form
  /// lines at sides (ones in center)`, `Individually, face N2`), the
  /// maintainer's ruling on the survey's T5 lines (2026-12-12): a bare
  /// `Face <x>` that [current]'s `endFacing` holds becomes that param
  /// ([tcbWithEndFacing]), anything else its note. Such a line must have no
  /// top-level `;`, `||` or `//` and no `while` *(agent's call, as for the
  /// facing star)*, but for a `||` line whose every side is a facing
  /// ([everySideFaces]). A counted facing line is not this fold's: after a hall
  /// walk it becomes the walk's `face` ender ([_hallFacingLine], #2911), and
  /// after any other figure it stays custom.
  static Figure? _foldFacingStarFormingIntoPrevious(
    Figure current,
    Figure next,
  ) {
    if (current.isCustom ||
        current.isContainer ||
        !next.isCustom ||
        next.beats != 0) {
      return null;
    }
    final text = (next.params['text'] as String? ?? '').trim();
    if (text.isEmpty || text.length > kMaxClauseNote) return null;
    if (!_formFacingStarLine.hasMatch(text)) {
      if (!isTcbFacingOrFormingStatement(text) ||
          hasTopLevelSeparator(text, ';') ||
          (hasTopLevelSeparator(text, '||') &&
              !everySideFaces(splitTopLevel(text, '||'))) ||
          hasTopLevelSeparator(text, '//') ||
          _whileWord.hasMatch(text)) {
        return null;
      }
      final faced = tcbWithEndFacing(current, text);
      if (faced != null) return faced;
    }
    final note = '${text[0].toLowerCase()}${text.substring(1)}';
    return current.copyWith(note: combineFigureNotes(current.note, note));
  }

  static final RegExp _whileWord = RegExp(r'\bwhile\b', caseSensitive: false);

  /// `Form (a) facing star`, then at most one `(…)` or `[…]`, and nothing
  /// else: the corpus's forms (`Form facing star (MR, WL, free hand to
  /// neighbor)`, `Form facing star [with N2]`). Anchored at both ends, so a
  /// line with a top-level `;`, `||`, `//` or `while` never matches.
  static final RegExp _formFacingStarLine = RegExp(
    r'^form\s+(?:a\s+)?facing\s+star(?:\s*(?:\([^()]*\)|\[[^\[\]]*\]))?$',
    caseSensitive: false,
  );

  static bool _untracked(Figure _) => false;

  /// Folds figures that The Caller's Box writes as separate lines into a single
  /// structured move, flipping PR3a's neutral cross-line values to real ones:
  ///  - a balance LINE immediately preceding a swing / petronella /
  ///    rory_o_more / box_the_gnat / swat_the_flea / box_circulate /
  ///    square_through folds into that move (swing → `prefix: 'balance'`;
  ///    the others → `balance: true`, upgrading rory's neutral `false`) —
  ///    but only when the merged figure balances the same dancers in the same
  ///    formation the balance line did ([_balanceMatchesMove]): a stated
  ///    subject must equal the move's, a ring balance folds only into
  ///    petronella, and a balance-WAVE line only into a wave move; a balance
  ///    in a shape folds into nothing ([balanceStatesShape]);
  ///  - a bend-the-line LINE immediately following a structured down/up the hall
  ///    folds in as `ender: 'bendTheLine'` (upgrading the neutral `'none'`).
  ///  - a `Form cozy line`, `Form cloverleaf`, or right-hand-high-and-turn-
  ///    alone LINE immediately following a structured down/up the hall folds
  ///    in as `ender: 'cozy'`, `'cloverleaf'`, `'rightHandHigh'` or
  ///    `'rightHandHighRole2'`, and a whole `"Tag the line"` as
  ///    `'slidingDoors'` ([_hallEnderLine]);
  ///  - a balance-WAVE LINE immediately following a `pass_the_ocean` /
  ///    `form_short_waves` / `form_a_long_wave` / `form_long_waves` folds into
  ///    that move as `balance: true` with the summed beats (#577 — the reverse
  ///    pattern of the leading-balance fold above);
  ///    except that when a slide follows that balance on a `pass_the_ocean`
  ///    or `form_short_waves`, the balance and slide become a balanced
  ///    Rory O'More after the wave ([_foldFormedWaveIntoRory]);
  ///  - a `<role> go forward` line immediately followed by a
  ///    `<role> bring back partner|neighbor` line of the same role folds into
  ///    one `give_and_take`
  ///    ([_foldGoForwardIntoGiveAndTake]).
  ///
  /// Adjacency-consume: a single left-to-right walk that advances past the
  /// lines it merges (two, or three for a meltdown or a formed wave's Rory
  /// O'More), so each line is consumed at most once, only immediately-adjacent
  /// lines fold, and a balance/bend line with no mergeable neighbour is kept as
  /// its own figure (choreography is never dropped). Merged beats are the SUM of
  /// the two consumed lines (source timing preserved). The caller passes one
  /// phrase's figures, so these folds never cross a section boundary (the
  /// caller's [_foldLongWaveAcrossPhrases], [_foldRoryWaveAcrossPhrases],
  /// [_foldCentreWaveAcrossPhrases] and [_foldShortWaveAcrossPhrases] are the
  /// ones that do).
  ///
  /// A FINAL pass ([_promoteBalanceWaveLines], #295) then maps the balance-wave
  /// lines that NO fold claimed onto the wave-formation move they balance. It
  /// deliberately runs last so it can only ever see leftovers: every balance
  /// that belongs to a following action (Fold 1) or a preceding wave (Fold 4)
  /// has already been consumed, so the promotion can never steal one.
  ///
  /// **Every fold preserves BOTH figures' notes** ([combineFigureNotes]), not
  /// just the survivor's. A fold builds the merged figure by `copyWith`-ing the
  /// figure that survives, so the consumed one's note would otherwise be
  /// silently dropped — and since the `;`-clause note fallback
  /// ([parseFigureLines]) now puts source prose on structured figures, that is
  /// reachable: `Balance the ring; face up` structures to
  /// `balance_the_ring` + the note `face up`, is still a balance LINE, and folds
  /// into a following petronella. Losing the note there would make structuring
  /// cost information the custom fallback kept. Folds 2/3/4 consume only CUSTOM
  /// lines, which carry no note, so the propagation is defence in depth there.
  ///
  /// A figure read from an either-or line (`Partner balance // Neighbor
  /// balance`, [eitherOrFigures]) takes part in no fold: its note names the
  /// other choices for that line alone, so it must not move onto the figure
  /// it would fold into *(agent's call, T6 batch D, 2026-12-11)*.
  static List<Figure> _mergeCrossLineFigures(
    List<Figure> figures, {
    Map<Figure, Figure>? promotedFrom,
    Map<Figure, _WaveLine> waveLines = const {},
    Map<Figure, Figure>? roryBalances,
    Set<Figure> eitherOrFigures = const {},
    Set<Figure> qualifiedFigures = const {},
    bool Function(Figure) tracked = _untracked,
  }) {
    // A copy: a fold that joins two lines writes the result in place.
    figures = List.of(figures);
    final merged = <Figure>[];
    var i = 0;
    while (i < figures.length) {
      var current = figures[i];
      final next = i + 1 < figures.length ? figures[i + 1] : null;
      final third = i + 2 < figures.length ? figures[i + 2] : null;
      if (_isEitherOr(current, eitherOrFigures) ||
          (next != null && _isEitherOr(next, eitherOrFigures))) {
        merged.add(current);
        i += 1;
        continue;
      }
      // An either-or figure takes part in no fold, the third line of a
      // three-line fold included. A figure read with a batch D note
      // (`modified`, a formation prefix, a trailing clause) may take in the
      // line beside it, but is never folded away into another figure, which
      // would then wear its note.
      final thirdEitherOr =
          third != null && _isEitherOr(third, eitherOrFigures);
      final currentHeld = qualifiedFigures.contains(current);
      final nextHeld = next != null && qualifiedFigures.contains(next);
      if (next != null) {
        // A 0-count `Form facing star` line, or one that only says what
        // shape the dancers form or which way they face, is a note on the
        // figure before it (or its `endFacing`); a counted one stays custom
        // (the maintainer, 2026-12-11 and 2026-12-12).
        final formed = tracked(current)
            ? null
            : _foldFacingStarFormingIntoPrevious(current, next);
        if (formed != null) {
          if (currentHeld) qualifiedFigures.add(formed);
          merged.add(formed);
          i += 2;
          continue;
        }
        if (third != null && !thirdEitherOr && !currentHeld && !nextHeld) {
          final meltdown = _foldMeltdownSetupIntoSwing(
            current,
            next,
            figures[i + 2],
          );
          if (meltdown != null) {
            merged.add(meltdown);
            i += 3;
            continue;
          }
        }
        // Fold 1: balance line → following mergeable move.
        if (!currentHeld && _isBalanceLine(current)) {
          final folded = _foldBalanceIntoMove(current, next);
          if (folded != null) {
            merged.add(folded);
            i += 2;
            continue;
          }
        }
        // TCB writes a meltdown swing as adjacent right shoulder-round and
        // swing lines. This is a source-specific composition, not a generic
        // shoulder-round/swing grammar.
        final meltdown = currentHeld
            ? null
            : _foldShoulderRoundIntoSwing(current, next);
        if (meltdown != null) {
          merged.add(meltdown);
          i += 2;
          continue;
        }
        // TCB's Rory O'More is a balance-wave line followed immediately by a
        // slide. Promote the pair before the generic balance-wave promotion so
        // the wave is not left as a separate formation figure.
        final rory = currentHeld
            ? null
            : _foldBalanceWaveIntoRory(current, next);
        if (rory != null) {
          roryBalances?[rory] = current;
          merged.add(rory);
          i += 2;
          continue;
        }
        // TCB writes a give and take as two lines, `Men go forward` /
        // `Men bring back partner`.
        final giveAndTake = currentHeld
            ? null
            : _foldGoForwardIntoGiveAndTake(current, next);
        if (giveAndTake != null) {
          merged.add(giveAndTake);
          i += 2;
          continue;
        }
        // Fold 2: structured hall → following bend-the-line line.
        if (!nextHeld && _isHall(current) && _isBendLine(next)) {
          merged.add(_foldEnderIntoHall(current, next, 'bendTheLine'));
          i += 2;
          continue;
        }
        // TCB writes the cozy, cloverleaf and right-hand-high hall enders as
        // their own adjacent line too.
        if (!nextHeld && _isHall(current)) {
          final ender = _hallEnderLine(next);
          if (ender != null) {
            final folded = _foldEnderIntoHall(current, next, ender.$1);
            merged.add(
              folded.copyWith(note: combineFigureNotes(folded.note, ender.$2)),
            );
            i += 2;
            continue;
          }
        }
        // TCB writes a hall's closing turn to face someone as a counted line
        // of its own, `(2) Face neighbor` (taxonomy v41, #2911).
        if (!nextHeld && _isHall(current)) {
          final faced = _foldFacingIntoHall(current, next);
          if (faced != null) {
            merged.add(faced);
            i += 2;
            continue;
          }
          // And a bend the line with a facing after it, `(2) Bend the line;
          // face up`: the bend, with the facing as its note (#2911).
          final bendNote = _bendLineFacingNote(next);
          if (bendNote != null) {
            final folded = _foldEnderIntoHall(current, next, 'bendTheLine');
            merged.add(
              folded.copyWith(note: combineFigureNotes(folded.note, bendNote)),
            );
            i += 2;
            continue;
          }
        }
        // TCB writes the turn-alone hall ender as its own adjacent line.
        if (!nextHeld &&
            _isHall(current) &&
            next.move == 'turn_alone' &&
            _sameEffectiveWho(current, next)) {
          merged.add(_foldEnderIntoHall(current, next, 'turnAlone'));
          i += 2;
          continue;
        }
        // Fold 3: structured hall → following "turn as couples" line. TCB frames
        // the down-hall/up-hall figure with a turn-as-couples at the far end
        // (e.g. #1 A2: "go down the hall / neighbor turn as couples / go up the
        // hall / bend the line"). turn_as_couples has no taxonomy move (custom;
        // tracked on #295), but it IS a valid hall `ender` — fold it in so the
        // hall carries `ender: turnCouple` and the standalone custom is removed.
        if (!nextHeld && _isHall(current) && _isTurnAsCouplesLine(next)) {
          final folded = _foldEnderIntoHall(current, next, 'turnCouple');
          merged.add(
            folded.copyWith(
              note: combineFigureNotes(folded.note, _beforeClosingTurn(next)),
            ),
          );
          i += 2;
          continue;
        }
        // Fold 4: structured ocean/wave move → following balance-WAVE line
        // (#577). TCB writes pass-the-ocean as `(4) Pass the ocean` /
        // `(4) Balance wave of four`, the REVERSE of Fold 1 — the balance
        // trails the move. Fold the trailing balance-wave into the ocean/wave
        // figure's `balance: true` with the summed beats (4 + 4 = 8). The
        // predicate is deliberately narrow (a balance-WAVE line, not a bare
        // dancer balance) so a `Partner balance` destined for a following swing
        // is never stolen here — that pairing folds via Fold 1 instead.
        //
        // A bare long wave followed by a balance that says `in center` is
        // the centre wave (#2331, the follower decides). The wave is replaced
        // before the fold is tried; when the fold refuses that balance, the
        // wave's line stays text instead (decision sheet question 67, below),
        // stating neither the centre wave's defaults nor the long waves (or,
        // where the line cannot be found whole, the bare long waves).
        //
        // A `for all` balance after a bare long wave keeps both lines as text,
        // as `form long wave for all in center` already is (maintainer
        // ruling, 2026-11-23): the wave's line is put back as text here and
        // the balance is left for the next pass, where it stays text.
        if (_keepForAllWaveLineAsText(
          merged,
          current,
          next,
          waveLines,
          pending: true,
        )) {
          i += 1;
          continue;
        }
        final unfollowed = current;
        current = _inCenterFollower(current, next);
        // Two TCB long-wave lines in a row are one forming: `form long wave
        // (release left hands)` then `(0) Form long wave (P4R,P5L, women face
        // in)` (dance 15461, #2331 follow-up), never two long-waves figures.
        // The joined figure takes the second line's place, so the balance
        // after both still folds into it.
        final joinedWaves = currentHeld
            ? null
            : _foldLongWaveLines(current, next);
        if (joinedWaves case final both?) {
          figures[i + 1] = both;
          i += 1;
          continue;
        }
        if (!nextHeld &&
            _isOceanWaveMove(current) &&
            _isBalanceWaveLine(next)) {
          // Forming line, balance and slide: the wave is formed, then
          // balanced and slid as a Rory O'More, as the last two lines read
          // without the forming line before them.
          if (third != null && !thirdEitherOr) {
            final formed = _foldFormedWaveIntoRory(
              current,
              next,
              figures[i + 2],
            );
            if (formed != null) {
              merged
                ..add(formed.wave)
                ..add(formed.rory);
              i += 3;
              continue;
            }
          }
          final folded = _foldTrailingBalanceIntoWave(current, next);
          if (folded != null) {
            merged.add(folded);
            i += 2;
            continue;
          }
        }
        // The in-centre balance that would decide the bare wave could not
        // be read into it: the wave's line stays text (decision sheet
        // question 67), and the balance is left for the next pass, where it
        // stays text too.
        if (_decidesBareWave(unfollowed, next)) {
          if (_putWaveLineBackAsText(
            merged,
            unfollowed,
            waveLines,
            pending: true,
          )) {
            i += 1;
            continue;
          }
          current = unfollowed;
        }
      }
      merged.add(current);
      i += 1;
    }
    return _promoteBalanceWaveLines(merged, promotedFrom: promotedFrom);
  }

  /// A balance line: the structured `balance` / `balance_the_ring` moves, or a
  /// custom figure whose scrubbed text leads with "balance" (the varied
  /// non-dancer forms `Balance diamond` / `Balance long wave` /
  /// `Balance wave of four`; `X balance`, `Balance ring` and `X balance (hand)`
  /// already recognise as structured balance / balance_the_ring).
  static bool _isBalanceLine(Figure f) {
    if (f.move == 'balance' || f.move == 'balance_the_ring') return true;
    if (!f.isCustom) return false;
    final words = _figureWords(f);
    return words.isNotEmpty && words.first == 'balance';
  }

  /// A structured ocean/wave move that accepts a trailing balance-wave fold
  /// (#577): every id in [_trailingBalanceMergeMoves]. Each carries a `balance`
  /// flag.
  static bool _isOceanWaveMove(Figure f) =>
      !f.isCustom && _trailingBalanceMergeMoves.contains(f.move);

  /// Formation qualifiers The Caller's Box uses for waves the taxonomy has NO
  /// model for, or whose reading is undecided: `Balance intersecting waves of
  /// four`, `Balance circular wave`. A balance line carrying one of these is
  /// not a balance of the wave a preceding line formed — it names a DIFFERENT
  /// formation — so neither the trailing-balance fold nor the balance-a-wave
  /// promotion may claim it (prefer-custom: the qualifier would be silently
  /// dropped from a structured figure that then asserts something the source
  /// never said).
  ///
  /// `interlocking` was in this set until the maintainer ruled (2026-12-09)
  /// that interlocking long waves are `form_a_long_wave` with `in`, no `out`
  /// and a balance. That balance still names a different formation from any
  /// wave a preceding line formed, so it still never folds
  /// ([_isInterlockingLongWavesBalance]); it is read on its own, over the
  /// whole dance ([_interlockingLongWavesBalance]).
  ///
  /// Measured when the guard was added (#718): of the corpus lines carrying
  /// one of the three qualifiers it then held, exactly **1** was being folded
  /// and losing the word (dance 2463 *Gypsy Star* B1); the rest already fell
  /// to custom on both paths.
  static const _unmodeledWaveQualifiers = {'intersecting', 'circular'};

  /// `Balance interlocking long waves …`: the line [_interlockingLongWavesBalance]
  /// reads. It names the two interlocking waves in the centre, not the wave
  /// a preceding line formed, so no fold may claim it, exactly as when
  /// `interlocking` was an unmodeled qualifier.
  static bool _isInterlockingLongWavesBalance(List<String> words) =>
      words.contains('interlocking');

  /// A balance-WAVE line: a custom figure whose scrubbed text leads with
  /// "balance" — or with a known dancer-set prefix followed by "balance"
  /// (`Men balance long wave`, `role1s balance long wave`) — AND names a wave
  /// (`Balance wave of four`, `Balance the wave`, `Balance long wave`). This is
  /// deliberately NARROWER than [_isBalanceLine]: a bare dancer balance
  /// (`Partner balance`, `Neighbor balance`) must NOT fold into a preceding
  /// ocean/wave, because it belongs to the FOLLOWING move (e.g. a swing) via
  /// Fold 1. Structured `balance` / `balance_the_ring` moves are excluded too —
  /// the balance-wave forms fall through to custom. A line naming an unmodeled
  /// formation ([_unmodeledWaveQualifiers]) is excluded as well, so the fold
  /// and the promotion agree about exactly which wordings they are willing to
  /// represent, and so is an interlocking-long-waves balance
  /// ([_isInterlockingLongWavesBalance]), which only its own reading takes.
  static bool _isBalanceWaveLine(Figure f) {
    if (!f.isCustom) {
      return f.move == 'form_short_waves' && f.params['balance'] == true;
    }
    final words = _figureWords(f).map(_stripEdgePunctuation).toList();
    if (words.isEmpty) return false;
    // Accept an optional leading dancer-set word (e.g. "role1s balance long
    // wave in center"); the scrubber already canonicalized "Men" → "role1s".
    final balanceIdx = _tcbDancerPrefixes.contains(words.first) ? 1 : 0;
    if (words.length <= balanceIdx || words[balanceIdx] != 'balance') {
      return false;
    }
    if (words.any(_unmodeledWaveQualifiers.contains)) return false;
    if (_isInterlockingLongWavesBalance(words)) return false;
    return words.any((w) => w == 'wave' || w == 'waves');
  }

  /// The dancer-set prefix of a balance-wave line (after text scrubbing), or
  /// `null` when the line is bare (`Balance long wave …`).
  static String? _balanceWaveWho(Figure f) {
    final words = _figureWords(f).map(_stripEdgePunctuation).toList();
    if (words.isEmpty) return null;
    return _tcbDancerPrefixes.contains(words.first) ? words.first : null;
  }

  /// Dancer-set words that [scrubFigureText] produces for role/couple prefixes
  /// in TCB figure lines (`Men` → `role1s`, `Women` → `role2s`, `Ones` →
  /// `ones`, `Twos` → `twos`), and since taxonomy v40 the third and fourth
  /// couples (`Threes`, `Fours`), and since v41 the fifth (`Fives`, #2907).
  static const _tcbDancerPrefixes = {
    'role1s',
    'role2s',
    'ones',
    'twos',
    'threes',
    'fours',
    'fives',
  };

  /// A bend-the-line line: a custom figure whose scrubbed text is "bend the
  /// line" (or the bare "bend" / "bend line" shorthands). Bend never recognises
  /// as a structured move, so it is always custom here.
  static bool _isBendLine(Figure f) =>
      f.isCustom && _isBendWords(_figureWords(f));

  /// `bend`, `bend line` or `bend the line`, exactly.
  static bool _isBendWords(List<String> words) {
    if (words.isEmpty || words.first != 'bend') return false;
    return words.length == 1 ||
        (words.length == 2 && words[1] == 'line') ||
        (words.length == 3 && words[1] == 'the' && words[2] == 'line');
  }

  /// The note a `Bend the line; face <x>` line keeps when it folds into the
  /// hall walk before it as `ender: bendTheLine` (#2911), or null. Every
  /// clause after the bend must be a facing ([_wholeLineFacingRe] or a
  /// `<dancers> face …` statement, [isTcbFacingOrFormingStatement] without a
  /// shape): the maintainer (2026-12-13) ruled `Bend the line; face …` in.
  /// Anything else after the bend (`Bend the line; pass through across (PR);
  /// face up`), or a `||`, `//` or `while`, leaves the line its own figure.
  static String? _bendLineFacingNote(Figure line) {
    if (!line.isCustom) return null;
    final text = (line.params['text'] as String? ?? '').trim();
    if (text.isEmpty ||
        text.length > kMaxClauseNote ||
        !hasTopLevelSeparator(text, ';') ||
        hasTopLevelSeparator(text, '||') ||
        hasTopLevelSeparator(text, '//') ||
        _whileWord.hasMatch(text)) {
      return null;
    }
    final clauses = [for (final c in splitTopLevel(text, ';')) c.trim()];
    final bend = clauses.first
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (!_isBendWords(bend)) return null;
    final rest = clauses.skip(1).toList();
    if (rest.isEmpty ||
        rest.any(
          (c) =>
              !isTcbFacingOrFormingStatement(c) ||
              RegExp(r'^form\b', caseSensitive: false).hasMatch(c),
        )) {
      return null;
    }
    final note = rest.join('; ');
    return '${note[0].toLowerCase()}${note.substring(1)}';
  }

  /// [hall] with the counted facing [line] after it as its `face` ender
  /// ([_hallFacingLine]), or null when [line] is no such line.
  static Figure? _foldFacingIntoHall(Figure hall, Figure line) {
    final facing = _isHall(hall) ? _hallFacingLine(hall, line) : null;
    if (facing == null) return null;
    final folded = _foldEnderIntoHall(hall, line, hallEnderFace);
    return folded.copyWith(
      params: {...folded.params, hallFaceWhomParam: ?facing.whom},
      note: combineFigureNotes(folded.note, facing.note),
    );
  }

  /// Whom a counted `Face <x>` line after a hall walk faces, and the note it
  /// keeps, or null when [line] is not such a line (#2911). The maintainer
  /// (2026-12-13): the line folds into [hall] as its `face` ender, whom it
  /// faces is a dancer, and a line that names none folds too, its words the
  /// note.
  ///
  /// * The whole line turns: `Face …`, `Individually, face …`, `All face …`
  ///   ([_wholeLineFacingRe]). A line where part of it turns (`As couples,
  ///   ones face out`, `ones face down, others face up`) stays its own
  ///   figure, since the ender would say the whole line turned (the
  ///   maintainer, 2026-12-13, of `As couples, ones face out`).
  /// * It has a count. A 0-count facing is the 0-count fold's
  ///   ([_foldFacingStarFormingIntoPrevious]), which runs first.
  /// * [hall] states no ender of its own, only the neutral `none` its line
  ///   reads as *(agent's call: a fold never overwrites a stated ender)*.
  /// * No top-level `;`, `||` or `//`, no `while`, and no `and` (`face each
  ///   other and fall back` is a move).
  ///
  /// Whom: a dancer the line names, read as a courtesy turn's `face N2` is
  /// (`neighbor` → `neighbors`, `N2` → `nextNeighbors`, `woman two` →
  /// `twosRole2`), and `neighbor N2` as `N2` *(agent's call)*. A line naming
  /// no dancer (`Face center of line of four`, `Individually, face across`)
  /// leaves whom unstated and keeps its words as the note, as does a line
  /// that says more than whom (`Individually, …`).
  static ({String? whom, String? note})? _hallFacingLine(
    Figure hall,
    Figure line,
  ) {
    if (!line.isCustom || line.beats <= 0) return null;
    final ender = hall.params['ender'];
    if (ender != null && ender != 'none') return null;
    final text = (line.params['text'] as String? ?? '').trim();
    if (text.isEmpty ||
        text.length > kMaxClauseNote ||
        hasTopLevelSeparator(text, ';') ||
        hasTopLevelSeparator(text, '||') ||
        hasTopLevelSeparator(text, '//') ||
        _whileWord.hasMatch(text) ||
        _andWordRe.hasMatch(text)) {
      return null;
    }
    final m = _wholeLineFacingRe.firstMatch(text);
    if (m == null || isAlongHallFacing(m[2]!)) return null;
    final note = '${text[0].toLowerCase()}${text.substring(1)}';
    final whom = _hallFaceDancer(hall.move, m[2]!.trim().toLowerCase());
    return (whom: whom, note: whom == null || m[1] != null ? note : null);
  }

  /// `Face <x>`, optionally led by `Individually,`, `All` or `Everyone`
  /// (group 1); group 2 is `<x>`.
  static final RegExp _wholeLineFacingRe = RegExp(
    r'^(individually,?\s+|all\s+|everyone\s+)?face\s+(\S.{0,80})$',
    caseSensitive: false,
  );

  static final RegExp _andWordRe = RegExp(r'\band\b', caseSensitive: false);

  /// `neighbor N2`: the second neighbor, which TCB also writes as `N2`.
  static final RegExp _neighborNumberRe = RegExp(r'^neighbou?r\s+(n\d)$');

  /// The dancer [words] names, when it is a value [move]'s `faceWhom` holds.
  static String? _hallFaceDancer(String? move, String words) {
    final numbered = _neighborNumberRe.firstMatch(words)?[1] ?? words;
    // Through [tcbPassPerson], so `TB` names whom the dance's formation says
    // (#2907): this runs inside the formation zone [_parseFigures] sets.
    final value = tcbPassPerson(numbered) ?? resolveDancerSetPhrase(numbered);
    if (value == null || value == ParamVocab.unspecified || move == null) {
      return null;
    }
    final choices = contraTaxonomy
        .resolve(move)
        ?.params[hallFaceWhomParam]
        ?.choices;
    return choices != null && choices.contains(value) ? value : null;
  }

  /// A "turn as couples" line: a standalone figure whose scrubbed text ENDS with
  /// "turn as couples" (optionally led by a dancer set, e.g. "neighbor turn as
  /// couples"). A structured turn_as_couples is also eligible for the hall
  /// ender fold; other figures are never claimed here.
  static bool _isTurnAsCouplesLine(Figure f) {
    if (f.move == 'turn_as_couples') return true;
    if (!f.isCustom) return false;
    final w = _figureWords(f);
    final n = w.length;
    if (n < 3) return false;
    return w[n - 3] == 'turn' && w[n - 2] == 'as' && w[n - 1] == 'couples';
  }

  /// What a [_isTurnAsCouplesLine] line of several steps has before its turn, or
  /// null: `"Tag the line": as couples, trade while facing down; N3 neighbor
  /// turn as couples` (dance 16776).
  static String? _beforeClosingTurn(Figure line) {
    if (!line.isCustom) return null;
    final text = '${line.params['text'] ?? ''}';
    final end = text.lastIndexOf(';');
    return end < 1 ? null : text.substring(0, end).trim();
  }

  static bool _isHall(Figure f) =>
      f.move == 'down_the_hall' || f.move == 'up_the_hall';

  /// The hall ender a following Caller's Box line states, with the note it
  /// keeps, or null. Four shapes, each the hall's existing ender:
  ///
  /// * `Form cozy line[: <how>]` is `cozy`;
  /// * `Form cloverleaf[: <how>]` is `cloverleaf`;
  /// * `<dancer> right hand high and left hand low || <dancer> turn alone`
  ///   is `rightHandHigh`, which is that pair of actions, or
  ///   `rightHandHighRole2` when the dancer raising the hand is a role2
  ///   (taxonomy v42, #3191);
  /// * `"Tag the line"` in full ([_tagTheLineRe]) is `slidingDoors` (the
  ///   maintainer, 27 December 2026: "Tag the line is the 'sliding doors'
  ///   ender").
  ///
  /// The name is the last one's note, since a dance's calling notes use it (`In
  /// the B1 "tag the line" move, left-hand couple goes in front`, dance 10175).
  /// The couples trading and each dancer turning alone is what the ender says,
  /// and goes; `(Face center; pass through two across)` is another way to the
  /// same places, and stays beside the name *(agent's calls)*.
  ///
  /// A shape's words after the colon say how it is made, which the ender does
  /// not, so they are the note; the hand-high line's own words are its note,
  /// since they say which of the two dancers of the role raises the hand. A
  /// left hand high is not this ender, and stays its own figure.
  static (String, String?)? _hallEnderLine(Figure line) {
    if (line.isCustom) {
      final text = '${line.params['text'] ?? ''}'.trim();
      if (_tagTheLineRe.firstMatch(text) case final tag?) {
        return ('slidingDoors', '${tag[1]}${tag[2] ?? ''}');
      }
      final shape = _hallEnderShapeRe.firstMatch(text);
      if (shape == null) return null;
      final how = shape[2]?.trim();
      final ender = shape[1]!.toLowerCase().startsWith('cozy')
          ? 'cozy'
          : 'cloverleaf';
      return (ender, how == null || how.isEmpty ? null : how);
    }
    if (line.move != 'meanwhile' || line.subFigures.length != 2) return null;
    final hand = line.subFigures.where(
      (f) =>
          f.isCustom &&
          _rightHandHighRe.hasMatch('${f.params['text'] ?? ''}'.trim()),
    );
    final turn = line.subFigures.where((f) => f.move == 'turn_alone');
    if (hand.length != 1 || turn.length != 1) return null;
    final text = '${hand.single.params['text']}'.trim();
    return (_rightHandHighEnder(text), text);
  }

  /// `Form cozy line` / `Form cloverleaf`, group 1 the shape, group 2 what
  /// follows a colon. Bounded, no nesting.
  static final RegExp _hallEnderShapeRe = RegExp(
    r'^form\s+(?:a\s+)?(cozy\s+line|cloverleaf)(?:\s*:\s*(.{1,300}))?$',
    caseSensitive: false,
  );

  /// A whole tag the line, which leaves the line facing the other way, in the two
  /// wordings the Caller's Box has (dances 10175 and 4367): group 1 is the name,
  /// group 2 the second's brackets. One that ends another way is not the ender:
  /// `… trade while facing down` with no turn alone (18636), a `1/2` (17596) or a
  /// `Modified` one (16172).
  static final RegExp _tagTheLineRe = RegExp(
    r'^"?(tag the line)"?(?:: as couples, trade while facing (?:down|up); '
    r'individually, turn alone|'
    r'( \(face center; pass through two across\)); face (?:down|up))$',
    caseSensitive: false,
  );

  /// One dancer's `right hand high and left hand low`.
  static final RegExp _rightHandHighRe = RegExp(
    r'^[a-z0-9 ]{1,40}\sright\s+hand\s+high\s+and\s+left\s+hand\s+low$',
    caseSensitive: false,
  );

  /// The right-hand-high ender [text], a [_rightHandHighRe] line, states: the
  /// role2's for "Woman one" (scrubbed to `role2 one`) or "W1" (kept as
  /// written), else the plain one, for a role1 and as the default for a line that
  /// names no role ("Twos right hand high …"; the maintainer's ruling,
  /// 2026-12-24). A line naming both roles takes the default too (agent's call).
  static String _rightHandHighEnder(String text) =>
      _role2DancerRe.hasMatch(text) && !_role1DancerRe.hasMatch(text)
      ? hallEnderRightHandHighRole2
      : hallEnderRightHandHigh;

  static final RegExp _role1DancerRe = RegExp(
    r'\b(?:role1s?|M[LR]?[0-9]?)\b',
    caseSensitive: false,
  );
  static final RegExp _role2DancerRe = RegExp(
    r'\b(?:role2s?|W[LR]?[0-9]?)\b',
    caseSensitive: false,
  );

  /// Fold-1 targets whose balance is a balance of a RING (petronella) or of a
  /// WAVE (Rory O'More, box circulate). Every other target in
  /// [_balanceMergeMoves] (swing, box the gnat, swat the flea, square through)
  /// is a SUBJECT move: its folded figure renders `<who> balance & <move>`
  /// (swing via `prefix`, the rest via `balance: true`), so it claims the
  /// balance was danced by the move's `who`.
  static const _ringBalanceMoves = {'petronella'};
  static const _waveBalanceMoves = {'rory_o_more', 'box_circulate'};

  /// Whether folding [balance] into [move] keeps WHO and WHAT is balanced, so
  /// the merged figure claims no balance the source did not describe. [move]
  /// is already known to be in [_balanceMergeMoves].
  ///
  ///  * A dancer balance with a STATED subject (`Partner balance`,
  ///    `Neighbor balance (RH)`, `Ones balance`) folds only into a move whose
  ///    effective `who` (explicit, else the taxonomy default) is the SAME set.
  ///    `Neighbor balance` / `Partner swing` stay two figures, and so does
  ///    `Partner balance` / `Petronella` — a petronella's `who` (contra v41)
  ///    defaults to everyone, whose balance is the whole ring's. `Partner
  ///    balance` / `Partner two-person petronella turn` folds: the pair that
  ///    turns is the pair that balanced.
  ///  * A bare `Balance` (the recognizer ASSUMED its subject —
  ///    [Figure.assumedSubject]) folds only into a ring or wave move, whose
  ///    render names no balancing subject. Folded into a swing it would render
  ///    `partners balance & swing`: a partner balance the source never stated.
  ///  * `Balance ring` / `Balance the ring` folds only into petronella, whose
  ///    balance IS the ring's, and only one the whole ring dances: a bare
  ///    `Balance` and a ring balance stay their own figures before `Partner
  ///    two-person petronella turn` or `Ones petronella turn` (contra v41). Folded into a swing it would turn the whole
  ///    ring's balance into the swing pair's.
  ///  * A custom balance line naming a WAVE (`Balance wave of four (NR,WL)`,
  ///    `Balance long wave (NR, women face in)`) folds only into a wave move.
  ///    Folded into a swing it would erase the wave's sides, centre and hands,
  ///    claim the swing pair's balance, and — for `Balance wave of four` /
  ///    `Ones swing` — lose the twos' balance outright. It stays its own figure
  ///    instead, which [_promoteBalanceWaveLines] maps onto the wave-formation
  ///    move with `balance: true` when it can decode the line. A box circulate
  ///    has no field for the pair it holds, which is its note
  ///    ([tcbCirculateBalanceNote]).
  ///  * A custom balance line naming the ring folds only into petronella.
  ///  * Any other custom balance line names a formation we do not identify,
  ///    so it never folds: merging would drop the formation word and assert a
  ///    balance of a different set. Nor does a `balance` that states its
  ///    shape (`Balance diamond`, taxonomy v41).
  static bool _balanceMatchesMove(Figure balance, Figure move) {
    final target = move.move;
    // A petronella is a ring move only while the whole ring turns (contra
    // v41): one by a pair, or by some of the dancers, names its subject.
    final ring = _ringBalanceMoves.contains(target) && _isRingPetronella(move);
    final ringOrWave = ring || _waveBalanceMoves.contains(target);
    if (balance.move == 'balance') {
      // A balance in a shape (taxonomy v41, #2809) names a formation no
      // merged figure keeps, so it never folds.
      if (balanceStatesShape(balance)) return false;
      if (balance.assumedSubject) return ringOrWave;
      final balanceWho = balance.params['who'];
      final moveWho = _effectiveWho(move);
      return balanceWho != null && moveWho != null && balanceWho == moveWho;
    }
    if (balance.move == 'balance_the_ring') return ring;
    if (!balance.isCustom) return false;
    final words = _figureWords(balance).map(_stripEdgePunctuation).toSet();
    if (words.contains('wave') || words.contains('waves')) {
      return _waveBalanceMoves.contains(target);
    }
    // Fold only a formation we positively identify; an unknown one
    // (`Balance diamond`) stays its own figure.
    if (words.contains('ring')) return ring;
    return false;
  }

  /// Whether [move] is a petronella the whole ring dances: no `who` but
  /// everyone, and not two-person (contra v41).
  static bool _isRingPetronella(Figure move) =>
      _effectiveWho(move) == 'everyone' &&
      move.params[petronellaTwoPersonParam] != true;

  /// Returns [move] with the preceding [balance] folded in, or `null` when
  /// [move] is not a mergeable target (leaving both as separate figures) or
  /// already carries the balance (guarding against a double-fold of a
  /// single-line "balance and swing" / meltdown swing / already-balanced move).
  static Figure? _foldBalanceIntoMove(Figure balance, Figure move) {
    if (!_balanceMergeMoves.contains(move.move)) return null;
    // Subject/formation guard (see [_balanceMatchesMove]): fold only when the
    // merged figure balances exactly who and what the balance line did.
    if (!_balanceMatchesMove(balance, move)) return null;

    final beats = _sumBeats(balance, move);
    // `N3 women balance` before `N3 women swing; …` says `with N3` once.
    final said = move.note?.split('; ').contains(balance.note) ?? false;
    var note = said ? move.note : combineFigureNotes(move.note, balance.note);
    if (move.move == 'box_circulate') {
      note = combineFigureNotes(
        note,
        tcbCirculateBalanceNote(balance, _effectiveWho(move)),
      );
    }
    // v25 (#870): thread the balance line's `hand` into the merged figure when
    // the balance states one, the move accepts a handedness param, and the move
    // did not already state one. A balance with `(RH)` folded into
    // `box_the_gnat` sets `hand: right`; with `(LH)` it sets `hand: left`. The
    // convergence-point normalisation (DanceRepository._normaliseMoveIds) then
    // re-routes the move id if the hand contradicts the alias pin.
    final balanceHand = balance.params['hand'];
    if (move.move == 'swing') {
      final prefix = move.params['prefix'];
      if (prefix != null && prefix != 'none') return null;
      return move.copyWith(
        params: {...move.params, 'prefix': 'balance', 'beats': ?beats},
        note: combineFigureNotes(note, balanceHandNote(balanceHand, null)),
      );
    }

    if (move.params['balance'] == true) return null;
    // v25 (#870): thread the balance's hand only when the resolved merge
    // target actually declares the appropriate handedness param. Querying the
    // taxonomy (one source of truth) rather than maintaining a hardcoded move
    // list that would drift every time a move gains or loses a hand slot.
    final mergeTargetDef = contraTaxonomy.resolve(move.move);
    final handParam = move.move == 'form_long_waves' ? 'whomHand' : 'hand';
    final targetAcceptsHand =
        mergeTargetDef != null && mergeTargetDef.params.containsKey(handParam);
    final threadHand =
        !move.params.containsKey(handParam) &&
        balanceHand != null &&
        balanceHand != 'unspecified' &&
        targetAcceptsHand;
    return move.copyWith(
      params: {
        ...move.params,
        'balance': true,
        'beats': ?beats,
        if (threadHand) handParam: balanceHand,
      },
      // A stated hand the merged move cannot hold stays as a note (#2810).
      note: threadHand
          ? note
          : combineFigureNotes(
              note,
              balanceHandNote(balanceHand, move.params[handParam]),
            ),
    );
  }

  static Figure? _foldShoulderRoundIntoSwing(
    Figure shoulderRound,
    Figure swing,
  ) {
    if (shoulderRound.move != 'shoulder_round' || swing.move != 'swing') {
      return null;
    }
    if (shoulderRound.params['shoulder'] != 'right' &&
        shoulderRound.params['shoulder'] != null) {
      return null;
    }
    final shoulderWho = _effectiveWho(shoulderRound);
    final swingWho = _effectiveWho(swing);
    if (shoulderWho != null && swingWho != null && shoulderWho != swingWho) {
      return null;
    }
    final prefix = swing.params['prefix'];
    if (prefix != null && prefix != 'none') return null;
    return swing.copyWith(
      params: {
        ...swing.params,
        'prefix': 'meltdown',
        'beats': ?_sumBeats(shoulderRound, swing),
      },
      note: combineFigureNotes(swing.note, shoulderRound.note),
    );
  }

  /// TCB dance 19800 includes a two-beat simultaneous setup immediately before
  /// the six-beat shoulder round and eight-beat swing. Consume that setup with
  /// the pair so the resulting meltdown keeps the source phrase at 16 beats.
  static Figure? _foldMeltdownSetupIntoSwing(
    Figure setup,
    Figure shoulderRound,
    Figure swing,
  ) {
    if (!_isMeltdownSetup(setup)) return null;
    final folded = _foldShoulderRoundIntoSwing(shoulderRound, swing);
    if (folded == null) return null;
    final beats = _sumBeats(setup, shoulderRound, swing);
    return folded.copyWith(
      params: {...folded.params, 'beats': beats},
      note: combineFigureNotes(folded.note, setup.note),
    );
  }

  /// The Caller's Box's cast-back convention (taxonomy v40, #770): a role's
  /// cast that states no shoulder is over the role's usual one, role2s right
  /// and role1s left ([castBackShoulderForWho]), as a chain assumes a role's
  /// hand. The maintainer's ruling limits it to this adapter: other sources,
  /// typed text and a re-check of stored lines leave an unstated shoulder
  /// unstated. Recurses into containers, so a `||` side is covered.
  static List<Figure> _assumeCastShoulders(List<Figure> figures) => [
    for (final figure in figures) _assumeCastShoulder(figure),
  ];

  static Figure _assumeCastShoulder(Figure figure) {
    if (figure.isContainer) {
      final children = figure.subFigures;
      final mapped = _assumeCastShoulders(children);
      var changed = false;
      for (var i = 0; i < children.length; i++) {
        if (!identical(children[i], mapped[i])) changed = true;
      }
      return changed
          ? figure.copyWith(params: {...figure.params, 'figures': mapped})
          : figure;
    }
    if (figure.move != 'cast') return figure;
    final direction = figure.params['direction'];
    if (direction != null && direction != ParamVocab.unspecified) {
      return figure;
    }
    final shoulder = castBackShoulderForWho(figure.params['who']);
    if (shoulder == null) return figure;
    return figure.copyWith(params: {...figure.params, 'direction': shoulder});
  }

  static bool _isMeltdownSetup(Figure figure) {
    if (figure.beats != 2) return false;
    final words = figure.isMeanwhile
        ? figure.subFigures.expand(_figureWords).toList()
        : figure.isCustom
        ? _figureWords(figure)
        : const <String>[];
    // Since taxonomy v40 (#770) the "Women cast back" side reads as a
    // structured `cast`, so it no longer leaves its words behind. A cast back
    // is one that travels neither up nor down the set.
    final castSide =
        figure.isMeanwhile &&
        figure.subFigures.any(
          (f) =>
              f.move == 'cast' &&
              f.params['direction'] != 'up' &&
              f.params['direction'] != 'down',
        );
    // Since taxonomy v41 (#2808) the "Men go forward" side reads as a
    // forward and back by that role, going forward only.
    final forwardSide =
        figure.isMeanwhile && figure.subFigures.any(_goesForwardOnly);
    return (castSide || (words.contains('cast') && words.contains('back'))) &&
        (forwardSide || (words.contains('go') && words.contains('forward')));
  }

  /// Whether [f] is a forward and back that goes forward only.
  static bool _goesForwardOnly(Figure f) =>
      (f.move == 'forward_and_back' || f.move == 'long_lines') &&
      f.params['goBack'] == false;

  static Object? _effectiveWho(Figure figure) {
    final explicit = figure.params['who'];
    if (explicit != null) return explicit;
    return contraTaxonomy.resolve(figure.move)?.params['who']?.defaultValue;
  }

  static bool _sameEffectiveWho(Figure first, Figure second) {
    final firstWho = _effectiveWho(first);
    final secondWho = _effectiveWho(second);
    return firstWho == null || secondWho == null || firstWho == secondWho;
  }

  static Figure? _foldBalanceWaveIntoRory(Figure balanceWave, Figure slide) {
    if (!_isBalanceWaveLine(balanceWave)) {
      return null;
    }
    final form = tcbBalanceWaveAsFormMove(balanceWave);
    // `Balance wave of four (PR,?L)` / `Slide right (past P)` (dance 4571): codes
    // that don't all decode are the Rory O'More's note.
    final codes = form == null ? _waveOfFourCodes(balanceWave) : null;
    if (codes == null && form?.move != 'form_short_waves') return null;
    // A Rory O'More has no param for a diagonal wave, so a diagonal balance
    // (`Balance right diagonal wave of four`) keeps its own figure.
    if (form != null && form.params.containsKey('axis')) return null;
    final slideDirection = _slideAlongSetDirection(slide);
    final longSlide = slideDirection == null ? _longSlide(slide) : null;
    final direction = slideDirection ?? longSlide?.slide;
    if (direction == null) return null;
    // One role's slide alone is read only where the balance does not
    // disagree: the role in the centre, joining the hand it slides toward.
    // A balance naming another centre or hand keeps the group's `twoPlaces`
    // reading (from review, 2026-12-03).
    var who = longSlide?.who;
    var twoPlaces = longSlide?.twoPlaces;
    if (who != null) {
      final center = form?.params['center'];
      final centerHand = form?.params['centerHand'];
      if ((center != null && center != who) ||
          (centerHand != null && centerHand != direction)) {
        // A couple is not one of `twoPlaces`' choices: the pair is not this
        // Rory O'More. The wave reads on its own, and the slide stays custom
        // ([_oneRoleSlideAsRory] refuses it for the same disagreement).
        if (who == 'ones' || who == 'twos') return null;
        twoPlaces = who;
        who = null;
      }
    }
    return slide.copyWith(
      move: 'rory_o_more',
      params: {
        'balance': true,
        'slide': direction,
        'who': ?who,
        roryTwoPlacesParam: ?twoPlaces,
        'beats': ?_sumBeats(balanceWave, slide),
      },
      note: combineFigureNotes(
        longSlide == null ? slide.note : longSlide.note,
        codes ?? form?.note,
      ),
    );
  }

  /// TCB's longer slide across the set, written after a balance-wave line:
  /// `Slide left, women slide two places (M past N, W past (N;W))` ("Leap of
  /// Faith", TCB #1797). It reaches here as custom text with the role already
  /// scrubbed to `role2s`. Its dancers fill a Rory O'More's `twoPlaces`
  /// (taxonomy v40) and the bracket is kept as the note. Only the two roles
  /// and `ends`, `twoPlaces`' own choices, match; anything else, or any other
  /// wording, returns `null` and the line stays custom.
  ///
  /// The shorter spelling that names only the sliding group
  /// ([_groupSlideRe]), `Women slide right (past W)`, is that group's slide
  /// alone: the Rory O'More's `who` is the role, and nobody else moves
  /// ([_groupSlideWho]). A group spelling that cannot be read that way keeps
  /// the `twoPlaces` reading.
  ///
  /// `;` clauses after the slide that only say which way the dancers face or what
  /// they form join the note: `Women slide right (past W); face next; form
  /// diamond` (dance 10465).
  ///
  /// Read as the slide of a balance-wave pair ([_foldBalanceWaveIntoRory]).
  /// A group's own slide standing alone is read by [_oneRoleSlideAsRory]
  /// (maintainer's ruling, 2026-12-10); the longer slide alone stays custom.
  static ({String slide, String? twoPlaces, String? who, String? note})?
  _longSlide(Figure f) {
    if (!f.isCustom) return null;
    final text = f.params['text'];
    if (text is! String) return null;
    final [line, ...after] = [
      for (final clause in splitTopLevel(text, ';')) clause.trim(),
    ];
    if (!after.every(isTcbFacingOrFormingStatement)) return null;
    final long = _longSlideRe.firstMatch(line);
    final group = long == null ? _groupSlideRe.firstMatch(line) : null;
    if (long == null && group == null) return null;
    final slide = long != null ? long[1]! : group![2]!;
    final named = (long != null ? long[2]! : group![1]!).toLowerCase();
    final note = (long ?? group)![3]?.trim();
    // `(past N) (to P)` matches as one bracket holding `past N) (to P`; a
    // note whose brackets do not balance is declined, not kept garbled.
    if (note != null && !_bracketsBalance(note)) return null;
    final who = group == null ? null : _groupSlideWho(named, note);
    // A couple's slide that is not its own has no `twoPlaces` reading: that
    // param holds the roles and the ends only.
    if (who == null && (named == 'ones' || named == 'twos')) return null;
    return (
      slide: slide.toLowerCase(),
      twoPlaces: who == null ? named : null,
      who: who,
      note: combineFigureNotes(
        note == null || note.isEmpty ? null : note,
        after.isEmpty ? null : after.join('; '),
      ),
    );
  }

  /// The `who` of a group's slide alone, or `null` when [group] and [note]
  /// do not say it.
  ///
  /// `Women slide right (past W)` after `Balance wave of four (NL,WR)`
  /// (Renewal, TCB #10679): the women are the wave's centres, holding the
  /// hand they slide toward, and slide past each other while the men stay
  /// where they are. The maintainer chose (2026-12-03) to record it as a
  /// Rory O'More whose `who` is that role, replacing the 2026-11-24
  /// `twoPlaces` reading of this spelling. Read for the two roles, with
  /// no bracket, `past each other`, or a bracket naming a dancer of the same
  /// role (`past W`, `past N2W`, `past W1`), and since 2026-12-10 for the
  /// ones and twos, whose bracket names their partner (`Ones slide right
  /// (past P)`, the Rory O'More that couple dances in the centre, from the
  /// survey row the maintainer ruled on); `ends`, which `who` cannot name,
  /// and a bracket naming anyone else (`past N`) keep `twoPlaces`, as does a
  /// balance naming another centre or hand ([_foldBalanceWaveIntoRory])
  /// *(agent's calls)*.
  static String? _groupSlideWho(String group, String? note) {
    final letter = switch (group) {
      'role1s' => 'M',
      'role2s' => 'W',
      // A couple slides past its own partner (`Ones slide right (past P)`).
      'ones' || 'twos' => 'P',
      _ => null,
    };
    if (letter == null) return null;
    if (note == null || note.isEmpty) return group;
    if (note.toLowerCase() == 'past each other') return group;
    final past = _pastSameRoleRe.firstMatch(note);
    if (past == null || past[1]!.toUpperCase() != letter) return null;
    return group;
  }

  /// `past W`, `past N2W`, `past W1`, `past P`: a group's slide bracket
  /// naming one dancer of a role, or the partner, optionally by neighbour or
  /// couple number.
  static final RegExp _pastSameRoleRe = RegExp(
    r'^past\s+(?:N\d?\s*)?([MWP])\d?$',
    caseSensitive: false,
  );

  /// A slide naming only the group that slides, `Men slide right (past M)`
  /// after `Balance wave of four (NL,MR)` (Rick O'Shay's Hay, TCB #6185), or
  /// a couple's (`Ones slide right (past P)`). Read by [_groupSlideWho] as
  /// that group's slide alone.
  static final RegExp _groupSlideRe = RegExp(
    r'^(role1s|role2s|ones|twos|ends) slide (left|right)(?: \((.*)\))?$',
    caseSensitive: false,
  );

  /// Whether every `)` in [text] closes an earlier `(` and none is left open.
  static bool _bracketsBalance(String text) {
    var depth = 0;
    for (final c in text.split('')) {
      if (c == '(') depth++;
      if (c == ')' && --depth < 0) return false;
    }
    return depth == 0;
  }

  static final RegExp _longSlideRe = RegExp(
    r'^slide (left|right), (role1s|role2s|ends) (?:slide )?(?:two|2) places'
    r'(?: \((.*)\))?$',
    caseSensitive: false,
  );

  /// The Caller's Box's two-line give and take: `(4) Men go forward` then
  /// `(4) Men bring back partner` (or `neighbor`). One role walks across the
  /// set and brings the other role's dancer back to its own side, which is
  /// `give_and_take` with that role as `who` and the brought-back dancers as
  /// `whom`, over both lines' beats. *(Hudson, 2026-11-24: "some of these are
  /// probably just give+take"; reading every such pair as one is the agent's
  /// call, measured on the corpus.)*
  ///
  /// Both lines must say exactly that, with the same role on both, so a `Men
  /// go forward` that ends otherwise stays as it was. The second line is
  /// custom; the first is a forward and back by that role going forward only,
  /// with no note (taxonomy v41 reads it as the `custom` formation `role1s`),
  /// or custom text saying so.
  static Figure? _foldGoForwardIntoGiveAndTake(Figure forward, Figure back) {
    if (!back.isCustom) return null;
    final role = _goForwardRole(forward);
    final bring = _bringBackRe.firstMatch(_customText(back));
    if (role == null || bring == null) return null;
    if (role != bring[1]!.toLowerCase()) return null;
    return Figure(
      move: 'give_and_take',
      params: {
        'who': role,
        'whom': bring[2]!.toLowerCase() == 'partner' ? 'partners' : 'neighbors',
        'beats': ?_sumBeats(forward, back),
      },
      note: combineFigureNotes(forward.note, back.note),
    );
  }

  /// The role that goes forward alone in [f] (`role1s` for `Men go
  /// forward`), or null.
  static String? _goForwardRole(Figure f) {
    if (f.isCustom) {
      return _goForwardRe.firstMatch(_customText(f))?[1]!.toLowerCase();
    }
    // A note (`with two-step`, `(…)`) says more than the custom text the
    // fold read before v41 accepted.
    if (f.move != 'forward_and_back' ||
        f.params['goBack'] != false ||
        f.note != null) {
      return null;
    }
    final words = statedFormationText(f.params)?.toLowerCase();
    return words == 'role1s' || words == 'role2s' ? words : null;
  }

  static String _customText(Figure f) {
    final text = f.params['text'];
    return text is String ? text.trim() : '';
  }

  static final RegExp _goForwardRe = RegExp(
    r'^(role1s|role2s)\s+go\s+forward$',
    caseSensitive: false,
  );
  static final RegExp _bringBackRe = RegExp(
    r'^(role1s|role2s)\s+bring\s+back\s+(partner|neighbor)$',
    caseSensitive: false,
  );

  /// A short wave formed on its own line, then balanced and slid
  /// (`Neighbor do si do 1 & 1/4; form wave of four` / `Balance wave of four
  /// (NR,WL)` / `Slide right (past N)`, TCB #18142): the forming figure, with
  /// what the balance line says about the wave (codes that don't all decode are
  /// also the Rory O'More's note, dance 10052), and a balanced Rory O'More
  /// ([_foldBalanceWaveIntoRory]) for the last two lines. Without this the
  /// balance folded into the wave ([_foldTrailingBalanceIntoWave]) and the
  /// slide stood alone, so a two-place slide stayed custom. Only a short wave
  /// or pass the ocean, the waves a Rory O'More is read from; both folds
  /// must accept their lines, or this returns `null` and they run as before.
  static ({Figure wave, Figure rory})? _foldFormedWaveIntoRory(
    Figure wave,
    Figure balance,
    Figure slide,
  ) {
    if (wave.move != 'form_short_waves' && wave.move != 'pass_the_ocean') {
      return null;
    }
    final balanced = _foldTrailingBalanceIntoWave(wave, balance);
    if (balanced == null) return null;
    final rory = _foldBalanceWaveIntoRory(balance, slide);
    if (rory == null) return null;
    final params = Map<String, Object?>.of(balanced.params)
      ..remove('balance')
      ..remove('beats');
    final beats = wave.params['beats'];
    return (
      wave: wave.copyWith(params: {...params, 'beats': ?beats}),
      rory: rory,
    );
  }

  /// Returns [wave] with the TRAILING [balance] wave line folded in as
  /// `balance: true` and the summed beats (#577), or `null` when [wave] already
  /// carries the balance (guarding against a double-fold of an ocean/wave figure
  /// that was already balanced upstream) or when the balance line names a dancer
  /// set that DISAGREES with the wave's `who` — folding in that case would
  /// silently assert the wrong choreography (prefer-custom). [wave] is a
  /// confirmed ocean/wave move ([_isOceanWaveMove]) and [balance] a confirmed
  /// balance-wave line ([_isBalanceWaveLine]).
  ///
  /// The balance line often states hands the forming line did not
  /// (`Pass the ocean` / `(4) Balance wave of four (NR,WL)`), so any param the
  /// line's annotation decodes to ([tcbBalanceWaveAsFormMove]) and the wave figure
  /// does NOT already carry is folded in as well (#295) — otherwise the merge
  /// would silently discard detail the source stated. Only param sets with an
  /// identical meaning on both moves are transferred (see
  /// [_compatibleFormParams]); an existing value is never overwritten. A wave
  /// that already states its `center` or `centerHand` refuses a balance that
  /// decodes to a different one (`null`): they describe different waves.
  /// `sides` is not compared, because a balance writes the forming line's
  /// `with N2` dancers as `N`; only an `SRN` balance, whose sides no `N`
  /// explains, must agree. What an undecoded line says after the balance
  /// itself becomes the figure's note ([_balanceWaveLeftover]), or refuses
  /// the fold when the wave cannot hold it. A forming line's note that only
  /// names who is in the center (`form wave of four (men in center)`, dance
  /// 1000) goes once the balance has put them in `center`.
  static Figure? _foldTrailingBalanceIntoWave(Figure wave, Figure balance) {
    if (wave.params['balance'] == true) return null;
    // Dancer-prefix mismatch guard (#872): if the balance line names a specific
    // dancer set (e.g. "role1s balance long wave") and the wave's effective
    // `who` names a DIFFERENT set, they describe different choreography —
    // refuse the fold and leave the custom in place. Effective who: the figure's
    // explicit param first, then the taxonomy default (e.g. `form_a_long_wave`
    // defaults to `role2s`). A move with no `who` param at all (e.g.
    // `pass_the_ocean`) yields null and the guard short-circuits.
    final balanceWho = _balanceWaveWho(balance);
    // A `who` of `unspecified` (#2331: a bare `form long wave`) states no
    // facing, so there is nothing to disagree with — the guard is skipped
    // rather than falling back to the taxonomy default, which would compare
    // against a facing the source never stated.
    final statedWho = wave.params['who'];
    final waveWho = statedWho == ParamVocab.unspecified
        ? null
        : statedWho ??
              contraTaxonomy.resolve(wave.move)?.params['who']?.defaultValue;
    if (balanceWho != null && waveWho != null && balanceWho != waveWho) {
      return null;
    }
    final beats = _sumBeats(wave, balance);
    final whole = tcbBalanceWaveAsFormMove(balance);
    // A balance of the wave just formed that says more than a wave figure holds
    // (`…; form wave of four with N3` / `Balance wave of four (SRN3R,2CL)`,
    // dance 14181) is that wave balanced, with what it does hold in its fields
    // and the rest as its note ([_partOfSameWave]).
    final decoded = whole ?? _partOfSameWave(wave, balance);
    // A bare long wave takes only what the balance states in long-wave
    // terms: a decoded long-wave hold, or a generic `Balance [the] [long]
    // wave[s]` with nothing else. Any other word — a dancer prefix, `for
    // all`, a wave of four's holds — says more than the bare wave can hold,
    // so the balance stays text (#2331).
    if (_isTcbLongWave(wave) &&
        decoded?.move != 'form_long_waves' &&
        !_isGenericBalanceWaveLine(balance)) {
      return null;
    }
    // A long wave whose forming line stated holds (`form long wave (P2L,
    // P3R)`, #2331 follow-up) and a balance that states its own must agree:
    // the two lines' holds are one set, at most two pairs by opposite hands,
    // and one facing. Disagreeing, the fold would keep one line's holds and
    // drop the other's, so the balance stays text.
    Map<String, Object?>? longWaveHolds;
    if (_isTcbLongWave(wave) && decoded?.move == 'form_long_waves') {
      longWaveHolds = _mergeLongWaveHolds(wave.params, decoded!.params);
      if (longWaveHolds == null) return null;
    }
    // A custom balance line whose annotation neither decodes nor is this wave's
    // own ([_partOfSameWave]), like `Balance long wave (PR,WL)` after `Pass the
    // ocean` (dance 494), would lose that annotation in the fold. Refuse, so the
    // line stays custom with its text intact.
    if (decoded == null &&
        balance.isCustom &&
        _hasAnnotation(balance) &&
        !_isOwnHandCodeOnCentreWave(wave, balance)) {
      return null;
    }
    final extra = decoded == null
        ? const <String, Object?>{}
        : _compatibleFormParams(wave.move, decoded);
    // A wave that already states who is in its centre and with which hand
    // (`Pass the ocean (to wave of four (NR,WL))`), followed by a balance
    // stating a different centre or hand, describes two different waves:
    // folding would keep one and drop the other, so refuse. `sides` is not
    // compared: a balance line writes the current neighbours as `N` after a
    // forming line that said `with N2`, and the forming line wins there, as
    // it always has.
    for (final key in const ['center', 'centerHand', 'axis']) {
      if (wave.params.containsKey(key) &&
          extra.containsKey(key) &&
          wave.params[key] != extra[key]) {
        return null;
      }
    }
    // A decoded param the wave cannot take would be dropped by the fold
    // (`Form long wave in center` then `Balance long wave (twos face in)`, or
    // `Pass the ocean` then `Balance long wave (1R)`): the balance stays text
    // instead, so no word of the source is lost. Only for the readings of
    // #3023, which were text before; a balance that already read before it
    // keeps folding as it did, dropping what the wave cannot take
    // *(agent's call: the pinned behaviour of those folds is not this change's
    // to alter; rejected: refusing every lossy fold)*.
    if (decoded != null &&
        _isCodeReadingOf3023(decoded) &&
        decoded.params.keys.any(
          (k) => k != 'balance' && k != 'beats' && !extra.containsKey(k),
        )) {
      return null;
    }
    // A forming line that kept its facing as a note (`Form long wave (twos
    // face in)`, whose `who` stays unspecified) and a balance that states one
    // too are two statements of one fact: the balance stays text.
    if (decoded != null &&
        _isCodeReadingOf3023(decoded) &&
        wave.move == 'form_long_waves' &&
        (wave.note ?? '').contains(' face ') &&
        decoded.params['who'] != null &&
        decoded.params['who'] != ParamVocab.unspecified) {
      return null;
    }
    // `SRN` names the sides as the same-role dancers, which no `N` rewrite
    // explains away (the wave's sides are the neighbours `N` stands for): a
    // wave that states other sides than the balance's `SRN` is another wave.
    final waveSides = wave.params['sides'];
    if (extra['sides'] == 'sameRoles' &&
        waveSides != null &&
        waveSides != 'sameRoles') {
      return null;
    }
    // A diagonal balance (`Balance right diagonal wave of four`) folds only
    // into a figure that can hold its `axis`: `pass_the_ocean` has none, so
    // folding there would drop the diagonal.
    if (decoded?.params['axis'] != null && !extra.containsKey('axis')) {
      return null;
    }
    // A balance line that says more than the balance itself (`Balance long
    // wave in center and slide left`) decodes to nothing, and the fold would
    // otherwise keep only `balance: true`: the words after the balance are
    // kept as a note instead (the maintainer's ruling, 2026-11-28: lose no
    // word of the source). A line the wave cannot hold all of stays text.
    String? leftover;
    if (decoded == null && balance.isCustom) {
      final rest = _balanceWaveLeftover(wave, balance);
      if (rest == null) return null;
      leftover = rest.isEmpty ? null : rest;
    }
    final balanceNote = combineFigureNotes(
      leftover,
      decoded?.note ?? balance.note,
    );
    // `form wave of four (men in center)` before `Balance wave of four (NR,ML)`
    // (dance 1000): the centre the balance fills in is what the note said.
    final formed = wave.note == '${extra['center']} in center'
        ? Figure(
            move: wave.move,
            params: wave.params,
            progression: wave.progression,
          )
        : wave;
    return formed.copyWith(
      params: {
        ...wave.params,
        for (final e in extra.entries)
          if (!wave.params.containsKey(e.key) ||
              wave.params[e.key] == ParamVocab.unspecified)
            e.key: e.value,
        ...?longWaveHolds,
        'balance': true,
        'beats': ?beats,
      },
      note: combineFigureNotes(formed.note, balanceNote),
    );
  }

  /// Whether the decoded balance [f] reads a code that was text before #3023:
  /// a facing alone or a couple's hold on a long wave, or `SRN` sides or a
  /// corner centre on a wave of four.
  static bool _isCodeReadingOf3023(Figure f) {
    if (f.move == 'form_long_waves') {
      const couples = {'ones', 'twos'};
      return f.params['whom'] == null ||
          couples.contains(f.params['whom']) ||
          couples.contains(f.params['whom2']);
    }
    return f.move == 'form_short_waves' &&
        (f.params['sides'] == 'sameRoles' ||
            f.params['center'] == 'firstCorners' ||
            f.params['center'] == 'secondCorners');
  }

  /// Whether [balance] is the centre wave's own role balancing it with a
  /// one-hand code (`Women balance long wave in center (WL)` after the
  /// women's `form long wave in center`, dance 18022): the role must be the
  /// wave's `who` ([_centreWaveWho]) and the code's dancer that role or left
  /// out, as [tcbRoleWaveBalance] reads it. Such a line folds, and the code is
  /// kept as the note in its brackets ([_balanceWaveLeftover]). The
  /// maintainer's ruling, 2026-12-11: "Yes", keep the code as the note. A
  /// two-hand code (`(R;L)`) and one naming other dancers still refuse the
  /// fold.
  static bool _isOwnHandCodeOnCentreWave(Figure wave, Figure balance) {
    if (wave.move != 'form_a_long_wave' || !balance.isCustom) return false;
    final m = _roleBalanceInCentreWaveRe.firstMatch(_customText(balance));
    if (m == null || m[3] == null) return false;
    final who = m[1]!.toLowerCase();
    if (who != _centreWaveWho(wave)) return false;
    final codeDancer = m[2]?.toLowerCase();
    return codeDancer == null ||
        codeDancer.isEmpty ||
        tcbWaveRoleCodes[codeDancer] == who;
  }

  /// What a custom balance-wave line says after the balance of [wave]
  /// itself: `''` when nothing, or `null` when the line says something about
  /// the wave that [wave] cannot hold, so the fold must refuse.
  ///
  /// The head taken off is one fixed phrase ([_balanceWaveHead]): a dancer,
  /// `balance`, `[the|a] [long|short|ocean] wave[s] [of four]`, then
  /// `in [the] center`. Each part but the dancer must be something [wave]
  /// states: `long` only on a long wave, `short` or `of four` only on a short
  /// wave or pass the ocean, `in center` only on the centre wave. The dancer
  /// is the fold's dancer guard's to judge where [wave]'s move has a `who`:
  /// the guard compares it, and that `who` states it. A move without one
  /// (`pass_the_ocean`) still takes the balance, and keeps the dancer word as
  /// the note's first part (decision sheet question 66), in its canonical
  /// token (`role2s`), so the note shows it in the reader's dialect as every
  /// note's role words are (`FigureRenderer.renderFreeText`). A
  /// line whose head is not that phrase, or whose rest is longer than a `;`
  /// clause's note may be ([kMaxClauseNote], so the combined note's own cap
  /// never cuts it), also refuses. The rest loses only the punctuation that
  /// joined it: `Balance long wave in center and slide left` leaves `and
  /// slide left`; `Balance wave of four, then slide left` leaves `then slide
  /// left`.
  static String? _balanceWaveLeftover(Figure wave, Figure balance) {
    final match = _balanceWaveHead.firstMatch(_customText(balance));
    if (match == null) return null;
    final move = wave.move;
    final isLong = move == 'form_a_long_wave' || move == 'form_long_waves';
    final size = match.group(2)?.toLowerCase();
    if (size == 'long' && !isLong) return null;
    if ((size == 'short' || match.group(3) != null) && isLong) return null;
    if (match.group(4) != null && move != 'form_a_long_wave') return null;
    final rest = match
        .group(5)!
        .replaceFirst(RegExp(r'^[\s,;:.!\-–—]+'), '')
        .trimRight();
    final dancer = match.group(1)?.replaceAll(',', '');
    final note =
        dancer != null && contraTaxonomy.resolve(move)?.params['who'] == null
        ? combineFigureNotes(dancer, rest) ?? ''
        : rest;
    if (note.length > kMaxClauseNote) return null;
    return note;
  }

  /// A balance-wave line's head: group 1 a dancer (with its comma), then
  /// `balance`, an article, group 2 the wave's size, `wave[s]`, group 3
  /// `of four`, group 4 `in [the] center`; group 5 is everything after it.
  static final RegExp _balanceWaveHead = RegExp(
    r'^(?:((?:role1s|role2s|ones|twos|threes|fours),?)\s+)?balance'
    r'(?:\s+(?:the|a))?'
    r'(?:\s+(long|short|ocean))?'
    r'\s+waves?\b'
    r'(\s+of\s+four\b)?'
    r'(\s+in(?:\s+the)?\s+(?:center|centre)\b)?'
    r'(.*)$',
    caseSensitive: false,
    dotAll: true,
  );

  /// A TCB `form long wave` not yet balanced (#2331): a bare one
  /// ([_isBareLongWave]) or one whose line stated holds, `form long wave
  /// (P2L,P3R, women face in)` (#2331 follow-up). The dialect always writes
  /// its `who`, `unspecified` when the line states no facing; ContraDB's own
  /// `form long waves` names none, which keeps that figure on its old path.
  static bool _isTcbLongWave(Figure f) =>
      !f.isCustom &&
      f.move == 'form_long_waves' &&
      f.params.containsKey('who') &&
      f.params['balance'] != true &&
      f.params.keys.every(_tcbLongWaveKeys.contains);

  static const _tcbLongWaveKeys = {'who', 'whom', 'whomHand', 'whom2', 'beats'};

  /// One figure for two consecutive TCB long-wave lines ([_isTcbLongWave]),
  /// their holds and facing together ([_mergeLongWaveHolds]), beats summed and
  /// notes kept; null when either is not one or their holds disagree.
  static Figure? _foldLongWaveLines(Figure first, Figure second) {
    if (!_isTcbLongWave(first) || !_isTcbLongWave(second)) return null;
    final holds = _mergeLongWaveHolds(first.params, second.params);
    if (holds == null) return null;
    final beats = _sumBeats(first, second);
    return first.copyWith(
      params: {...first.params, ...holds, 'beats': ?beats},
      note: combineFigureNotes(first.note, second.note),
    );
  }

  /// The holds and facing of a long wave [wave] and of its balance [balance]
  /// together, or null when they disagree. A hold is a pair and the hand that
  /// holds it; the two lines may name the pairs in either order, and a line
  /// may name one hold the other does not. Together they must be at most two
  /// different pairs, by opposite hands. The wave's own first pair stays
  /// `whom`. A stated facing on both must be the same.
  static Map<String, Object?>? _mergeLongWaveHolds(
    Map<String, Object?> wave,
    Map<String, Object?> balance,
  ) {
    Map<String, String> holdsOf(Map<String, Object?> p) {
      final whom = p['whom'];
      final hand = p['whomHand'];
      if (whom is! String || hand is! String) return const {};
      final whom2 = p['whom2'];
      return {
        whom: hand,
        if (whom2 is String && whom2 != ParamVocab.unspecified)
          whom2: hand == 'right' ? 'left' : 'right',
      };
    }

    final waveHolds = holdsOf(wave);
    final holds = <String, String>{...waveHolds};
    for (final MapEntry(key: pair, value: hand) in holdsOf(balance).entries) {
      final had = holds[pair];
      if (had != null && had != hand) return null;
      holds[pair] = hand;
    }
    if (holds.length > 2) return null;
    if (holds.length == 2 && holds.values.toSet().length != 2) return null;

    final waveWho = wave['who'];
    final balanceWho = balance['who'];
    final whoStated = waveWho != null && waveWho != ParamVocab.unspecified;
    final balanceWhoStated =
        balanceWho != null && balanceWho != ParamVocab.unspecified;
    if (whoStated && balanceWhoStated && waveWho != balanceWho) return null;

    if (holds.isEmpty) {
      return {'who': whoStated ? waveWho : balanceWho ?? waveWho};
    }
    final first = waveHolds.isNotEmpty
        ? waveHolds.keys.first
        : holds.keys.first;
    final second = holds.keys.where((k) => k != first).firstOrNull;
    return {
      'whom': first,
      'whomHand': holds[first],
      'whom2': ?second,
      'who': whoStated ? waveWho : balanceWho ?? waveWho,
    };
  }

  /// A bare `form long wave` as the TCB dialect reads it (#2331):
  /// `form_long_waves` whose only stated param, beats aside, is `who:
  /// unspecified`. The line's own beats (`(4) form long wave` on a line of
  /// its own) and a note (`release right hands`) do not change that; any
  /// stated hold, facing or balance does.
  static bool _isBareLongWave(Figure f) =>
      !f.isCustom &&
      f.move == 'form_long_waves' &&
      f.params['who'] == ParamVocab.unspecified &&
      f.params.keys.every((k) => k == 'who' || k == 'beats');

  /// A custom balance line that is exactly `Balance [the] [long] wave[s]`:
  /// no dancer, no locator, no annotation — nothing a fold would drop.
  static bool _isGenericBalanceWaveLine(Figure f) {
    if (!f.isCustom) return false;
    final text = f.params['text'];
    if (text is! String) return false;
    return _genericBalanceWave.hasMatch(text.trim());
  }

  static final RegExp _genericBalanceWave = RegExp(
    r'^balance(?:\s+the)?(?:\s+long)?\s+waves?[.]?$',
    caseSensitive: false,
  );

  /// The in-centre follower (#2331, maintainer ruling): a bare long wave
  /// followed by a balance that says the wave is `in center` is the centre
  /// wave, `form_a_long_wave`, exactly as `form long wave in center` reads.
  /// Returns [wave] unchanged in every other case. The result carries no
  /// params but the wave's own beats (the centre wave's own defaults, as the
  /// shared recognizer gives `form long wave in center`), so today's
  /// centre-wave fold then decides the pair. The one exception is a balance
  /// that names a role (`Men balance long wave in center`): that role forms
  /// the centre wave, so it is the result's `who` and the fold then balances
  /// it (maintainer ruling 2026-11-24). A role's balance with more on its line
  /// (`Men balance long wave in center and slide left`), which the fold
  /// refuses, leaves [wave] unchanged too, so the wave states no role or
  /// balance the source did not.
  static Figure _inCenterFollower(Figure wave, Figure balance) {
    if (!_isBareLongWave(wave) || !_isBalanceWaveLine(balance)) return wave;
    // `for all … in center` is not the centre wave some dancers form; the wave
    // stays as it is, and the fold refuses the balance (#2331 follow-up).
    if (_isForAllBalance(balance)) return wave;
    if (!_saysInCenter(balance)) return wave;
    // A role on the balance (`Men balance long wave in center`) is the role
    // that forms the centre wave and balances it (maintainer ruling
    // 2026-11-24: the bare `form long wave` before it is the same wave). Only
    // a line with nothing else on it names the role here: one with more words
    // or an annotation is refused, below.
    final text = balance.isCustom ? _customText(balance) : '';
    // A role's in-centre balance with more on its line (`Men balance long
    // wave in center and slide left`) is refused by the fold and stays text.
    // The centre wave's defaults would state a role (the robins) and a balance
    // the source does not, ahead of the larks' own balance line, so the bare
    // wave is left as it was here, and its line then stays text
    // ([_decidesBareWave], decision sheet question 67).
    final roleMatch = _roleCentreWaveBalanceRe.firstMatch(text);
    if (roleMatch == null && _roleCentreWaveBalanceLeadRe.hasMatch(text)) {
      return wave;
    }
    final role = roleMatch?.group(1)?.toLowerCase();
    return Figure(
      move: 'form_a_long_wave',
      params: {'who': ?role, 'beats': ?wave.params['beats']},
      note: wave.note,
      progression: wave.progression,
      assumedSubject: role == null,
      walkthroughOverride: wave.walkthroughOverride,
      wordingOverride: wave.wordingOverride,
    );
  }

  /// `<role> balance [the] long wave[s] in [the] center` and nothing else;
  /// group 1 is the role.
  static final RegExp _roleCentreWaveBalanceRe = RegExp(
    r'^(role1s|role2s)\s+balance\s+(?:the\s+)?long\s+waves?\s+in\s+(?:the\s+)?center[.]?$',
    caseSensitive: false,
  );

  /// The start of [_roleCentreWaveBalanceRe], a comma after the role allowed,
  /// with anything after it: a role's in-centre balance that says more.
  static final RegExp _roleCentreWaveBalanceLeadRe = RegExp(
    r'^(?:role1s|role2s),?\s+balance\s+(?:the\s+)?long\s+waves?\s+in\s+(?:the\s+)?center\b',
    caseSensitive: false,
  );

  /// A bare long wave followed by `Balance long wave for all …` (#2331
  /// follow-up, maintainer ruling 2026-11-23): both lines stay text. `for all`
  /// names everyone in the one wave, which neither long-wave move can say, and
  /// the sister wording `…; form long wave for all in center` is already text.
  /// Dance 1033: `Partner allemande left 3/4 (in center); form long wave` +
  /// `Balance long wave for all in center`.
  ///
  /// Puts the wave's whole source line back as one custom figure: the line's
  /// earlier figures are taken off the end of [out] (they must still be there,
  /// unchanged), and the line's text is added in their place. [pending] says
  /// the wave itself is not yet in [out] (the in-phrase merge); otherwise it
  /// is [out]'s last figure (the cross-phrase fold). Returns false, changing
  /// nothing, when the follower is not a `for all` balance-wave line or the
  /// line's figures cannot be found intact; the in-centre follower then leaves
  /// the wave as it is and the fold refuses the `for all` balance, so the
  /// balance still stays text, `in center` or not.
  static bool _keepForAllWaveLineAsText(
    List<Figure> out,
    Figure wave,
    Figure balance,
    Map<Figure, _WaveLine> waveLines, {
    bool pending = false,
  }) {
    if (!_isBareLongWave(wave) || !_isForAllBalance(balance)) return false;
    return _putWaveLineBackAsText(out, wave, waveLines, pending: pending);
  }

  /// Puts [wave]'s whole source line back as one custom figure: the line's
  /// earlier figures are taken off the end of [out] (they must still be
  /// there, unchanged), and the line's text is added in their place.
  /// [pending] says the wave itself is not yet in [out] (the in-phrase
  /// merge); otherwise it is [out]'s last figure (the cross-phrase fold).
  /// Returns false, changing nothing, when the line's figures cannot be
  /// found intact.
  static bool _putWaveLineBackAsText(
    List<Figure> out,
    Figure wave,
    Map<Figure, _WaveLine> waveLines, {
    bool pending = false,
  }) {
    final line = waveLines[wave];
    if (line == null || !identical(line.figures.last, wave)) return false;
    final placed = pending ? line.figures.length - 1 : line.figures.length;
    if (out.length < placed) return false;
    for (var k = 0; k < placed; k++) {
      if (!identical(out[out.length - placed + k], line.figures[k])) {
        return false;
      }
    }
    out
      ..removeRange(out.length - placed, out.length)
      ..add(line.asText);
    return true;
  }

  /// A balance-wave line that says `for all`.
  static bool _isForAllBalance(Figure balance) {
    if (!_isBalanceWaveLine(balance)) return false;
    final words = _figureWords(balance).map(_stripEdgePunctuation).toList();
    for (var i = 0; i + 1 < words.length; i++) {
      if (words[i] == 'for' && words[i + 1] == 'all') return true;
    }
    return false;
  }

  /// Whether [balance] is the in-centre balance that decides a bare long
  /// wave ([wave], [_isBareLongWave]) under #2331: a balance-wave line that
  /// says `in [the] center` and not `for all` ([_inCenterFollower]). When it
  /// cannot be read into the wave, the wave's line stays text rather than
  /// taking the centre wave's defaults, or a role the line does not state
  /// (decision sheet question 67: the maintainer's note, "When the deciding
  /// line can't be read, leave as a custom figure", governs where it is more
  /// specific than the option's wording). Where the line cannot be found
  /// whole, the wave stays the bare long waves, stating no role, as the
  /// option's wording has it.
  static bool _decidesBareWave(Figure wave, Figure balance) =>
      _isBareLongWave(wave) &&
      _isBalanceWaveLine(balance) &&
      !_isForAllBalance(balance) &&
      _saysInCenter(balance);

  /// Whether a balance-wave line says `in [the] center`.
  static bool _saysInCenter(Figure balance) {
    final words = _figureWords(balance).map(_stripEdgePunctuation).toList();
    for (var i = 0; i + 1 < words.length; i++) {
      if (words[i] != 'in') continue;
      final j = words[i + 1] == 'the' ? i + 2 : i + 1;
      if (j < words.length && words[j] == 'center') return true;
    }
    return false;
  }

  /// Whether a custom figure's text carries a `()` or `[]` annotation.
  static bool _hasAnnotation(Figure f) {
    final text = f.params['text'];
    return text is String && (text.contains('(') || text.contains('['));
  }

  /// The params of a decoded balance-wave line that mean the same thing on
  /// [waveMove], or empty when the two vocabularies do not line up.
  ///
  /// `form_short_waves` and `pass_the_ocean` share one param schema
  /// (`center`/`centerHand`/`sides`), so a short-wave decode transfers to
  /// either; a diagonal's `axis` transfers only to `form_short_waves`. A long-wave decode (`whom`/`whomHand`/`whom2`/`who`) transfers
  /// only to `form_long_waves`; `form_a_long_wave`'s `who` means something
  /// different (which pair dances IN to the centre), so nothing is transferred
  /// there. A wave value of `unspecified` (the bare `form long wave`'s `who`)
  /// is a slot the source left open, so the decode fills it.
  static Map<String, Object?> _compatibleFormParams(
    String waveMove,
    Figure decoded,
  ) {
    const shortWaveKeys = {'center', 'centerHand', 'sides', 'axis'};
    const longWaveKeys = {'who', 'whom', 'whomHand', 'whom2'};
    final Set<String> keys;
    if (decoded.move == 'form_short_waves' &&
        (waveMove == 'form_short_waves' || waveMove == 'pass_the_ocean')) {
      // `axis` is `form_short_waves`' own; `pass_the_ocean` has no such
      // param, so a diagonal does not transfer there.
      keys = waveMove == 'form_short_waves'
          ? shortWaveKeys
          : shortWaveKeys.difference(const {'axis'});
    } else if (decoded.move == 'form_long_waves' &&
        waveMove == 'form_long_waves') {
      keys = longWaveKeys;
    } else {
      return const {};
    }
    return {
      for (final e in decoded.params.entries)
        if (keys.contains(e.key)) e.key: e.value,
    };
  }

  static Figure _foldEnderIntoHall(
    Figure hall,
    Figure enderLine,
    String ender,
  ) {
    final beats = _sumBeats(hall, enderLine);
    return hall.copyWith(
      params: {...hall.params, 'ender': ender, 'beats': ?beats},
      note: combineFigureNotes(hall.note, enderLine.note),
    );
  }

  // --- Balance-a-wave promotion (#295) ---------------------------------------
  //
  // The Caller's Box writes "balance an existing wave" as its own figure line
  // (`(4) Balance wave of four (NR,WL)`, `(4) Balance long wave (NR, women face
  // in)`) — 4,613 corpus lines, the single largest custom bucket. There is no
  // `balance_the_wave` move and we are not adding one: per the ratified model, a
  // wave that is balanced IS the wave-FORMATION move carrying its `balance`
  // flag, so such a line maps onto that move. This is a 1-line → 1-figure
  // mapping (the line keeps its own beats); no extra 0-beat form figure is ever
  // emitted. Three exceptions, applied later over the whole dance: a role's or
  // couple's `balance long wave in center` that nothing claimed becomes a
  // plain `balance` ([_promoteRoleCentreWaveBalances]), because
  // `form_a_long_wave` would assert the role stepping in, and so does a
  // `balance wave of two`, a subject's ([tcbRoleBalanceInWaveOfTwo]) or the
  // pair its code names ([tcbPairBalanceInWaveOfTwo]), a wave no move holds;
  // and a wave of four's whose dancers don't all read is everyone's, with its
  // shape and codes as the note ([_balanceInNamedShape], which also reads the
  // waves whose fields hold only part of the line).
  //
  // Runs AFTER the fold walk, over leftovers only, so:
  //  * a balance that belongs to a FOLLOWING wave action (`Balance wave of
  //    four` then a Rory O'More or box circulate) has already been consumed by
  //    Fold 1 and is never seen here. A balance wave before a swing / box the
  //    gnat / swat the flea / petronella is NOT consumed — Fold 1 refuses it
  //    ([_balanceMatchesMove]), because folding would erase the wave and hand
  //    its balance to the move's pair — so it reaches this promotion; and
  //  * a balance that follows an explicitly-formed wave has already been folded
  //    into that figure by Fold 4, so exactly one form figure results.
  //
  // Fidelity: the whole line must be accounted for. A wave size we do not model
  // (`wave of three/six/…`; a wave of two is the plain balance above), an
  // exotic formation (`intersecting` /
  // `circular`), or an annotation we cannot fully decode leaves the line
  // CUSTOM here (prefer-custom) rather than dropping the detail TCB stated.
  // Interlocking long waves are read by their own pass over the whole dance
  // ([_interlockingLongWavesBalance]), never here.

  /// Maps the balance-wave lines no fold claimed onto their wave-formation move.
  /// Every other figure passes through byte-identical (list identity is not
  /// preserved — the caller always builds a fresh list anyway).
  ///
  /// [promotedFrom], when given, records each promoted figure (key, by
  /// identity) against the balance line it replaced, so the cross-phrase
  /// long-wave fold ([_foldLongWaveAcrossPhrases]) can decide on the line.
  static List<Figure> _promoteBalanceWaveLines(
    List<Figure> figures, {
    Map<Figure, Figure>? promotedFrom,
  }) {
    final out = <Figure>[];
    for (final figure in figures) {
      if (!_isBalanceWaveLine(figure)) {
        out.add(figure);
        continue;
      }
      // Never promote next to a wave-FORMING line we failed to structure: the
      // source already states the forming, so emitting a form figure beside it
      // would double the formation. Leave both custom here.
      final previous = out.isEmpty ? null : out.last;
      if (previous != null && _isUnstructuredWaveFormingLine(previous)) {
        out.add(figure);
        continue;
      }
      // Nor a long-wave balance right after a TCB long wave that did not take
      // it (#2331): the fold refused it, so promoting would put a second
      // long-waves figure straight after the first. It stays text.
      final promoted = tcbBalanceWaveAsFormMove(figure);
      if (previous != null &&
          _isTcbLongWave(previous) &&
          promoted?.move == 'form_long_waves') {
        out.add(figure);
        continue;
      }
      if (promoted != null && promotedFrom != null) {
        promotedFrom[promoted] = figure;
      }
      out.add(promoted ?? figure);
    }
    return out;
  }

  /// `Men balance long wave in center` on its own line, which no fold and no
  /// wave-formation promotion claimed, becomes `balance` with that role and
  /// the note `long wave in center`, and since the 2026-12-10 survey the
  /// ones' or twos' too, with a one-hand code as `hand` (`Ones balance long
  /// wave in center (1R)`, [tcbRoleWaveBalance]): the role in the centre wave
  /// balances where it stands, and a balance moves nobody, so no forming is asserted.
  /// It does not map onto a
  /// wave-formation move: `form_a_long_wave` defaults `in: true` and would
  /// assert the role stepping in. The free-text dialect already reads
  /// `Women balance long wave in center` the same way. *(Hudson, 2026-11-24, on
  /// the walk-forward long waves: "try it and see"; this reading is the
  /// agent's call, measured on the corpus.)*
  ///
  /// It runs over the whole dance, after the per-phrase merge, so the figure
  /// before a phrase's first line is the previous phrase's last. The line
  /// stays custom straight after a `form_a_long_wave` that the fold refused
  /// it for (the role differs from the wave's, the line carries a code other
  /// than the role's own one-hand code, or the wave has beats of its own and
  /// ends the previous phrase, or an empty phrase lies between them,
  /// [_foldCentreWaveAcrossPhrases]); straight
  /// after the same role's wave already balanced it is that role's balance
  /// again (dance 4483, `Ones balance long wave in center (1R)` twice)
  /// *(agent's call, 2026-12-11: it was read so before the first one folded
  /// in)*. It also stays custom
  /// after a wave-forming line the importer could not structure, and after a
  /// `form long wave` that stayed the side-of-set long waves ([_isTcbLongWave]:
  /// one that states holds is the long waves across the set, never a centre
  /// wave, maintainer ruling 2026-11-24, so a centre-wave balance after it
  /// contradicts it). After a
  /// bare `form long wave` in the same phrase, or one with no beats ending the
  /// previous phrase, the in-centre follower has already made the pair the
  /// role's centre wave, balanced ([_inCenterFollower]); a bare wave that
  /// carries its own beats and ends the previous phrase is not folded across
  /// the boundary, so its balance reaches here and stays custom.
  ///
  /// The same pass reads, after every fold has had its line, a subject's
  /// `balance wave of two` ([tcbRoleBalanceInWaveOfTwo]), a wave of two named
  /// by its pair ([tcbPairBalanceInWaveOfTwo]), a group's own
  /// slide alone ([_oneRoleSlideAsRory]), everyone's balance in interlocking
  /// long waves ([_interlockingLongWavesBalance]) and a balance that names its
  /// shape ([_balanceInNamedShape]), and the two balance readings on
  /// each side of a `||` meanwhile ([_meanwhileRoleBalances]). A centre wave
  /// whose clause names no dancers takes the subject of the clause before it
  /// in the dialect (`Men allemande left 1 & 3/4; form long wave in center`,
  /// `_tcbCentreWaveTakesSubject`), so the men's balance after it folds,
  /// also from the next phrase ([_foldCentreWaveAcrossPhrases]).
  ///
  /// A line whose centre wave only T6 batch D reads (`Hands-across star left
  /// 7/8 [with N3]; form long wave of men in center`, dances 4379 and 5825),
  /// [batchDCentreWaveLines], goes back to the text it was when the
  /// meanwhile after it has a side, the same role's centre-wave balance, that
  /// the wave would leave custom and that read before, after the text: so the
  /// reading never turns a structured balance into text *(agent's call,
  /// 2026-12-11, under the coordinator's rule that no structured figure may
  /// be lost; reading the side into the wave was the alternative, rejected as
  /// a change to the 2026-12-10 meanwhile-side rule above)*.
  static List<Figure> _promoteRoleCentreWaveBalances(
    List<Figure> figures, [
    Map<Figure, _WaveLine> batchDCentreWaveLines = const {},
  ]) {
    final out = <Figure>[];
    for (final f in figures) {
      var previous = out.isEmpty ? null : out.last;
      if (previous != null &&
          batchDCentreWaveLines.containsKey(previous) &&
          _sideReadsOnlyAfterText(f, previous) &&
          _putWaveLineBackAsText(out, previous, batchDCentreWaveLines)) {
        previous = out.last;
      }
      out.add(
        readTcbLineAfter(f, previous) ??
            _meanwhileRoleBalances(f, previous) ??
            f,
      );
    }
    return [for (final f in out) withoutUnstatedWaveBalance(f)];
  }

  /// Whether a side of the meanwhile [f] is a centre-wave balance that
  /// [wave] leaves custom and that reads after a line of text.
  static bool _sideReadsOnlyAfterText(Figure f, Figure wave) =>
      f.move == meanwhileMove &&
      f.subFigures.any(
        (side) =>
            _roleBalanceInCentreWave(side, wave) == null &&
            _roleBalanceInCentreWave(side, null) != null,
      );

  /// The sides of a `||` meanwhile (`Women balance long wave in center (L;R)
  /// || Men balance wave of two (R;L)`, dance 2478) take the two balance
  /// readings a line takes on its own: [_roleBalanceInCentreWave] and
  /// [tcbRoleBalanceInWaveOfTwo]. Returns `null` when no side changes.
  ///
  /// The figure before each side is [previous], the figure before the
  /// meanwhile, never a sibling: the sides happen at the same time, so none
  /// of them comes before another. So a side's centre-wave balance straight
  /// after the same role's `form long wave in center`, not yet balanced,
  /// stays custom, as it
  /// would at the top level (dance 11689, `Men walk forward; form long wave
  /// in center` / `Men balance long wave in center || Women shift left`).
  /// *(Agent's call, 2026-12-10. The alternative, no figure before a side,
  /// would make that balance a figure beside the wave it belongs to.)* A side
  /// neither reads is then read as a line of its own ([_sideAsLine]). The
  /// interlocking-waves reading is not applied to a side: no corpus side was
  /// measured for it.
  static Figure? _meanwhileRoleBalances(Figure f, Figure? previous) {
    if (f.move != meanwhileMove) return null;
    var changed = false;
    final read = <Figure>[];
    for (final side in f.subFigures) {
      final balance = readTcbLineAfter(side, previous, side: true);
      if (balance != null) changed = true;
      read.add(balance ?? side);
    }
    if (!changed) return null;
    return f.copyWith(
      params: {...f.params, 'figures': List<Figure>.unmodifiable(read)},
    );
  }

  /// `Balance interlocking long waves [in center] [(<holds>)]` on its own line
  /// becomes `form_a_long_wave` with `in: true`, `out: false` and
  /// `balance: true` (maintainer ruling, 2026-12-09: interlocking long waves
  /// are that existing figure, not a balance formation). It keeps the line's
  /// own beats.
  ///
  /// `who` is `everyone`: both roles stand in the interlocking waves, and the
  /// move's default (`role2s`) would say only one role forms the wave. The
  /// holds (`(role1s (R;L), role2s (L;R))`, `(ML)`) have no param on this
  /// move, so they are kept as the note, in the source's words. *(This `who`
  /// and note reading is the agent's call, not the maintainer's.)*
  ///
  /// It runs over the whole dance, so the figure before a phrase's first line
  /// is the previous phrase's last. The line stays custom when a dancer
  /// leads it (`Men balance interlocking long waves`: one role cannot balance
  /// both waves), when it says anything else, and straight after a figure
  /// that forms a wave ([_isOceanWaveMove]) or a custom line that leads with
  /// `form` and names a wave ([_isUnstructuredWaveFormingLine]): the source
  /// has already stated a forming there, and a second one would double it.
  /// That is the case of dance 2463 *Gypsy Star* B1, `form long waves in
  /// center` / `Balance interlocking long waves in center`.
  ///
  /// A line that leads with the walk, `Walk forward; form interlocking long
  /// waves in center`, or a `||` branch that says it (`Men walk forward; form
  /// interlocking long waves`), does not stop it: TCB writes the walk before
  /// nearly every interlocking balance, and the ruling's `in: true` is that
  /// step in. The walk's own line stays as it was, so the stepping in is
  /// stated twice there; the maintainer chose to keep `in: true` there
  /// (2026-12-09, on #2815).
  static Figure? _interlockingLongWavesBalance(Figure f, Figure? previous) {
    if (!f.isCustom) return null;
    if (previous != null &&
        (_isOceanWaveMove(previous) ||
            _isUnstructuredWaveFormingLine(previous))) {
      return null;
    }
    final m = _interlockingLongWavesBalanceRe.firstMatch(_customText(f));
    if (m == null) return null;
    final holds = m[1]?.trim();
    return Figure(
      move: 'form_a_long_wave',
      params: {
        'who': 'everyone',
        'in': true,
        'out': false,
        'balance': true,
        'beats': f.beats,
      },
      note: combineFigureNotes(
        f.note,
        holds == null || holds.isEmpty ? null : holds,
      ),
      progression: f.progression,
      walkthroughOverride: f.walkthroughOverride,
      wordingOverride: f.wordingOverride,
    );
  }

  /// The whole line, with at most one bracket of holds, which may itself
  /// hold one level of brackets (`(role1s (R;L), role2s (L;R))`). Bounded, as
  /// imported text is untrusted.
  static final RegExp _interlockingLongWavesBalanceRe = RegExp(
    r'^balance\s+interlocking\s+long\s+waves(?:\s+in\s+(?:the\s+)?center)?'
    r'(?:\s*\(((?:[^()]|\([^()]{0,20}\)){1,80})\))?$',
    caseSensitive: false,
  );

  static Figure? _roleBalanceInCentreWave(Figure f, Figure? previous) {
    if (!f.isCustom ||
        (previous != null &&
            (_isTcbLongWave(previous) ||
                _isUnstructuredWaveFormingLine(previous)))) {
      return null;
    }
    final m = _roleBalanceInCentreWaveRe.firstMatch(_customText(f));
    if (m == null) return null;
    // After a centre wave, only a second balance by the role that formed
    // and balanced it reads (dance 4483: `Ones balance long wave in center
    // (1R)` twice after the ones' wave, the first folded into it).
    if (previous?.move == 'form_a_long_wave' &&
        (previous!.params['balance'] != true ||
            _centreWaveWho(previous) != m[1]!.toLowerCase())) {
      return null;
    }
    return tcbRoleWaveBalance(f, m, 'long wave in center');
  }

  /// `role1s balance long wave in center`, and since the 2026-12-10 survey
  /// the ones' or twos' (`Ones balance long wave in center (1R)`), with a
  /// one-hand code (maintainer, "Parser fix"). A two-hand code (`(R;L)`) is
  /// kept after the note, as on a wave of two (maintainer, 2026-12-10). A
  /// numbered neighbour on the code (`(N1WL)`) is not read here, and the line
  /// stays custom *(agent's call: only the subject's own codes were asked
  /// for on this wave)*.
  static final RegExp _roleBalanceInCentreWaveRe = RegExp(
    r'^(role1s|role2s|ones|twos)\s+balance\s+long\s+wave\s+in\s+center'
    r'(?:\s*\(\s*(?:([12mw]?)([rl])|([rl]\s*;\s*[rl]))\s*\))?$',
    caseSensitive: false,
  );

  /// `Women slide right (past W)` on its own line, which no balance-wave fold
  /// took ([_foldBalanceWaveIntoRory]): the maintainer's ruling, 2026-12-10,
  /// that a one-role slide reads as that role's Rory O'More. It is the same
  /// figure the fold makes of the slide, with `who` the role (or couple,
  /// `Ones slide right (past P)`), the bracket as the note, and `balance:
  /// false` stated, because the move's default is a balance and this line
  /// has none. A slide [_longSlide] does not read as one group's own
  /// (`past N`, `past M` on the role2s' slide) stays custom, and so does one
  /// straight after a wave whose stated centre is other dancers (`Balance
  /// wave of four (NR,WL)` / `Ones slide left (past P)`), which the fold
  /// refused for that disagreement *(agent's call)*.
  static Figure? _oneRoleSlideAsRory(Figure f, Figure? previous) {
    if (!f.isCustom) return null;
    final slide = _longSlide(f);
    final who = slide?.who;
    if (slide == null || who == null) return null;
    final center = previous?.params['center'];
    if (center != null && center != who) return null;
    return f.copyWith(
      move: 'rory_o_more',
      params: {
        'balance': false,
        'slide': slide.slide,
        'who': who,
        'beats': ?(f.beats > 0 ? f.beats : null),
      },
      note: slide.note,
    );
  }

  /// A custom figure whose text leads with "form" and names a wave — a
  /// wave-forming line the recognizer could not structure (`form new wave, all
  /// facing other direction`, `form diagonal wave of four`, …). Words are
  /// compared with edge punctuation stripped, because [_figureWords] splits on
  /// whitespace only ("wave," must still count as "wave").
  static bool _isUnstructuredWaveFormingLine(Figure f) {
    if (!f.isCustom) return false;
    final words = _figureWords(f).map(_stripEdgePunctuation).toList();
    return words.isNotEmpty &&
        words.first == 'form' &&
        words.any((w) => w == 'wave' || w == 'waves');
  }

  static final RegExp _edgePunctuation = RegExp(r'^[^a-z0-9]+|[^a-z0-9]+$');

  static String _stripEdgePunctuation(String w) =>
      w.replaceAll(_edgePunctuation, '');

  /// TCB's slide line is not a shared figure grammar, but its direction is
  /// unambiguous when it is the immediate survivor of a balance-wave fold.
  static String? _slideAlongSetDirection(Figure f) {
    if (!f.isCustom && f.move == 'slide_along_set') {
      final value = f.params['slide'];
      return value is String && (value == 'left' || value == 'right')
          ? value
          : null;
    }
    if (!f.isCustom) return null;
    final words = _figureWords(f).map(_stripEdgePunctuation).toList();
    if (words.length != 4 && words.length != 5) return null;
    if (words[0] != 'slide' ||
        (words[1] != 'left' && words[1] != 'right') ||
        words[2] != 'along' ||
        (words.length == 4
            ? words[3] != 'set'
            : words[3] != 'the' || words[4] != 'set')) {
      return null;
    }
    return words[1];
  }

  /// Adds a supported balance-wave bracket note before cross-line folds run.
  /// Balance-wave promotion happens after those folds, so the note must already
  /// be on the custom source figure for either fold direction to preserve it.
  static Figure _preserveBalanceWaveBracketNote(Figure f) {
    if (!f.isCustom || !_isBalanceWaveLine(f)) return f;
    final text = f.params['text'];
    if (text is! String) return f;
    final note = tcbBalanceWaveBracketNote(text);
    return note == null
        ? f
        : f.copyWith(note: combineFigureNotes(f.note, note));
  }

  /// Sum of the figures' beats, or `null` when none of them stores a count (so
  /// a merged beats-free pair does not gain a spurious `0`). A stored 0 is
  /// kept: it is a later clause of a counted `;` line, sharing that line's
  /// count, and a missing count would read as the move's default (#2602).
  static int? _sumBeats(Figure a, Figure b, [Figure? c]) {
    final figures = [a, b, ?c];
    final total = figures.fold(0, (sum, f) => sum + f.beats);
    return total > 0 || figures.any((f) => f.params.containsKey('beats'))
        ? total
        : null;
  }

  /// The lowercased, punctuation-split words of a custom figure's stored text
  /// (empty for a structured figure, which has no `text` param).
  static List<String> _figureWords(Figure f) {
    final text = f.params['text'];
    if (text is! String) return const [];
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[(){}\[\]]'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  // --- Formation -------------------------------------------------------------

  Formation _parseFormation(
    Map<String, Object?> dance,
    List<ImportIssue> issues,
  ) {
    final base = scrubFigureText(_asString(dance['FormationBase']) ?? '');
    final extra = scrubFigureText(_asString(dance['FormationDetail']) ?? '');
    final combined = [base, extra].where((s) => s.isNotEmpty).join(' — ');
    final sourceDetail = combined.isEmpty ? null : scrubFigureText(combined);

    if (base.isEmpty) {
      return Formation(
        FormationShape.dupleImproper,
        detail: extra.isEmpty ? null : extra,
      );
    }

    final lower = base.toLowerCase();
    FormationShape? shape;
    // Set shapes first: "Proper Triplet (231)" is a triplet, not a duple proper.
    final set = classifyFormationSetName(lower);
    if (lower.contains('becket')) {
      shape = _becketShape(dance['Direction'], lower, issues);
    } else if (set != null) {
      return Formation(
        set.shape,
        detail: joinFormationDetail(set.qualifier, extra),
      );
    } else if (lower == 'duple minor - progressed improper') {
      shape = FormationShape.progressedImproper;
    } else if (lower == 'duple minor - reverse progression improper') {
      shape = FormationShape.reverseProgressionImproper;
    } else if (lower.contains('improper')) {
      shape = FormationShape.dupleImproper;
    } else if (lower.contains('indecent')) {
      shape = FormationShape.dupleIndecent;
    } else if (lower.contains('proper')) {
      shape = FormationShape.dupleProper;
    } else if (lower.contains('triple')) {
      shape = FormationShape.tripleMinor;
    } else if (lower.contains('four facing four') ||
        lower.contains('four face four')) {
      shape = FormationShape.fourFaceFour;
    } else if (lower.contains('three facing three') ||
        lower.contains('three face three')) {
      shape = FormationShape.threeFaceThree;
    } else if (lower.contains('sicilian')) {
      shape = FormationShape.sicilianCircle;
    } else if (lower.contains('scatter')) {
      shape = FormationShape.scatterMixer;
    } else if (lower.contains('grid')) {
      shape = FormationShape.grid;
    } else if (lower.contains('circle')) {
      shape = FormationShape.circleMixer;
    } else if (lower.contains('longways')) {
      shape = FormationShape.longways;
    }

    if (shape == null) {
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.warning,
          code: 'callersbox_formation_unclassified',
          message:
              'Formation "${sourceDetail ?? base}" did not classify to a known '
              'shape; kept as detail on "other".',
        ),
      );
      return Formation(FormationShape.other, detail: sourceDetail);
    }
    return Formation(shape, detail: extra.isEmpty ? null : extra);
  }

  /// Whether a Caller's Box record is a **mixer** (dancers change partners each
  /// time through), set when EITHER the source's `Mixer?` field reads `"Yes"`
  /// OR the mapped [FormationShape] is [FormationShape.circleMixer] or
  /// [FormationShape.scatterMixer].
  ///
  /// The formation-based inference exists because the source omits `Mixer?` on
  /// some dances whose formation name already implies it: over the 24,107-file
  /// mirror, 21 Circle Mixer and 18 Scatter Mixer dances have a blank `Mixer?`
  /// despite the formation — a data-entry omission we correct on import.
  ///
  /// [FormationShape.sicilianCircle] is DELIBERATELY excluded from the
  /// inference. A Sicilian Circle is a circle formation but usually NOT a mixer:
  /// 589 of the corpus's Sicilian Circles are correctly not mixers, so inferring
  /// mixer from that shape would mislabel them wholesale — the exact opposite
  /// error the Circle/Scatter inference fixes. A Sicilian Circle that *is* a
  /// mixer still gets flagged, but via its explicit `Mixer? == "Yes"`, not the
  /// formation.
  ///
  /// The `Mixer?` truthiness test is exact: the corpus contains only `""`
  /// (19,686 records) and `"Yes"` (830) — no `"1"`, no `"true"`. Input is
  /// trimmed and compared case-insensitively for robustness, but the vocabulary
  /// is not widened beyond what the source actually uses.
  bool _parseMixer(Map<String, Object?> dance, Formation formation) {
    final flag = _asString(dance['Mixer?'])?.trim().toLowerCase();
    if (flag == 'yes') return true;
    // NOTE (issue #732): this inference is intentionally scoped to The Caller's
    // Box and is NOT applied by the ContraDB adapter, which has no first-class
    // mixer category to read. A Caller's Companion `.USR` reads its own stated
    // mixer types instead (#1972: `Type` "Circle Mixer"/"Scatter Mixer", a
    // square's `SubType` "Mixer, …"), not an inference from the shape; the CC
    // text export keeps its earlier mapping and leaves `mixer` false.
    return formation.shape == FormationShape.circleMixer ||
        formation.shape == FormationShape.scatterMixer;
  }

  /// Resolves Becket rotation. The CW/CCW indicator lives in the separate
  /// top-level `Direction` JSON field, so prefer it when present; fall back to
  /// scanning the formation text for feeds that inline the direction; default
  /// to [FormationShape.becketCw] when neither says otherwise.
  static FormationShape _becketShape(
    Object? direction,
    String lower,
    List<ImportIssue> issues,
  ) {
    final dir = _asString(direction)?.trim();
    if (dir != null && dir.isNotEmpty) {
      switch (dir.toLowerCase()) {
        case 'ccw':
          return FormationShape.becketCcw;
        case 'cw':
          return FormationShape.becketCw;
      }
      issues.add(
        ImportIssue(
          severity: ImportIssueSeverity.info,
          code: 'callersbox_direction_unmapped',
          message:
              'Direction "$dir" is not "CW" or "CCW"; defaulted Becket to '
              'clockwise.',
        ),
      );
    }
    return (lower.contains('ccw') || lower.contains('counter'))
        ? FormationShape.becketCcw
        : FormationShape.becketCw;
  }

  Progression _parseProgression(Object? raw, List<ImportIssue> issues) {
    final text = _asString(raw)?.trim();
    if (text == null || text.isEmpty) return Progression.single;
    switch (text.toLowerCase()) {
      case 'none':
        return Progression.none;
      case 'single':
        return Progression.single;
      case 'double':
        return Progression.double;
      case 'triple':
        return Progression.triple;
      case 'quadruple':
        return Progression.quadruple;
    }
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.info,
        code: 'callersbox_progression_unmapped',
        message:
            'Progression "$text" is not a standard tier; recorded as "other".',
      ),
    );
    return Progression.other;
  }

  // --- Phrase structure ------------------------------------------------------

  /// One trailing parenthesised note after a formula, as in Hardiman the
  /// Fiddler's `4*4*3 (slip jig)`: group 1 is the formula, group 2 the note.
  /// The note may not contain parentheses, so a nested or a repeated group
  /// does not match and the value stays unreadable.
  static final RegExp _trailingNote = RegExp(r'^(.*\S)\s*\(([^()]*)\)$');
  static final RegExp _whitespaceRun = RegExp(r'\s+');

  /// The stored structure for a Caller's Box `PhraseStructure` field, and the
  /// note that came after its formula, if any.
  ///
  /// A value the model's grammar accepts is kept as given, trimmed. Otherwise a
  /// single trailing `( … )` note is split off and what remains must itself
  /// parse (bounds included): the structure is then the bare formula, so no
  /// free text reaches the stored (synced, deduplicated) format, and the note
  /// is returned for the calling notes ([_buildNotes]). A note that is empty
  /// once cleaned is dropped; the formula still imports. A value that is still
  /// unreadable gets the warning and the standard structure, and no note.
  ({String structure, String? note}) _parsePhraseStructure(
    Object? raw,
    List<ImportIssue> issues,
  ) {
    final text = _asString(raw)?.trim();
    if (text == null || text.isEmpty) return (structure: '', note: null);
    try {
      // Validate against the model's grammar; keep the raw form when valid.
      PhraseStructure.parse(text);
      return (structure: text, note: null);
    } on FormatException {
      // Not a formula as written: fall through to a formula plus a note.
    }
    final split = _trailingNote.firstMatch(text);
    if (split != null) {
      final formula = split.group(1)!.trim();
      try {
        PhraseStructure.parse(formula);
        // Control and bidi characters go first, so the whitespace around one
        // collapses with the rest instead of leaving a double space; a newline
        // would otherwise be deleted outright by the single-line sanitizer.
        // (A line or paragraph separator, U+2028/U+2029, is removed rather
        // than spaced by the sanitizer, so it can join the words around it.)
        final note = sanitizeImportedText(
          split.group(2)!,
        ).replaceAll(_whitespaceRun, ' ').trim();
        return (structure: formula, note: note.isEmpty ? null : note);
      } on FormatException {
        // Still unreadable without the note: warn below.
      }
    }
    issues.add(
      ImportIssue(
        severity: ImportIssueSeverity.warning,
        code: 'callersbox_phrase_structure_unreadable',
        message:
            'PhraseStructure "$text" is not "phrases*bars*beatsPerBar" or is larger '
            'than supported; default structure used.',
      ),
    );
    return (structure: '', note: null);
  }

  // --- Notes -----------------------------------------------------------------

  /// [phraseNote] is the note that followed the formula in `PhraseStructure`
  /// ([_parsePhraseStructure]), already cleaned.
  String _buildNotes(Map<String, Object?> dance, {String? phraseNote}) {
    final parts = <String>[];

    // Author and interpreter names are resolved to Choreographer associations
    // by the import pipeline (Dance.authorIds, Dance.interpreterIds); they are
    // carried on the draft's authorNames and interpreterNames and
    // deliberately NOT folded into the notes here. OtherNames likewise go to
    // Dance.alternateTitles ([_otherTitles]).
    final callingNotes = _asStringList(dance['CallingNotes']);
    if (callingNotes.isNotEmpty) {
      parts.add(callingNotes.join('\n'));
    }

    final music = _asStringList(dance['Music']);
    if (music.isNotEmpty) {
      parts.add('Music: ${music.join(', ')}');
    }

    if (phraseNote != null) {
      parts.add('Phrase structure note: $phraseNote');
    }

    final basedOn = _asStringList(dance['BasedOn']);
    if (basedOn.isNotEmpty) {
      parts.add('Based on: ${basedOn.join('; ')}');
    }

    final status = _unmappedStatus(dance['Status']);
    if (status != null) {
      parts.add('Status: $status');
    }

    final appearances = _formatAppearances(dance['Appearances']);
    if (appearances.isNotEmpty) {
      parts.add('Appears in: $appearances');
    }

    parts.add('Imported from The Caller\'s Box.');
    // Multi-line sanitize: strips control/bidi/format spoofing characters from
    // the assembled free-text notes while preserving the newline structure of
    // the joined sections (issue #444).
    return sanitizeImportedText(parts.join('\n\n')).trim();
  }

  /// Every appearance in [raw], formatted by [_formatAppearance] and joined
  /// for the calling notes. The notes list them all, linked or not: most
  /// carry no address the JSON export resolves ([_appearanceUrl]).
  String _formatAppearances(Object? raw) {
    if (raw is! List) return '';
    return [
      for (final item in raw)
        if (item is Map) ?_formatAppearance(item),
    ].join('; ');
  }

  /// One TCB `Appearances` entry as text, or null when it names no source:
  /// the source, its volume and number (`American Dance Circle 1999 Mar`), the
  /// page, the date, the names the dance appeared under there, and TCB's own
  /// notes on the entry (`Garbled`, `With pictures`). Each part is read when
  /// it is a string, number or boolean (or a list of them, for `altnames` and
  /// `notes`); any other value is skipped.
  static String? _formatAppearance(Map<Object?, Object?> item) {
    final source = _asString(item['source'])?.trim();
    if (source == null || source.isEmpty) return null;
    String? part(String key) {
      final value = _asString(item[key])?.trim();
      return value == null || value.isEmpty ? null : value;
    }

    final issue = [?part('vol'), ?part('no')].join(' ');
    final page = part('p');
    final date = part('date');
    final altNames = _asStringList(item['altnames']);
    final notes = _asStringList(item['notes']);
    final details = [
      if (page != null) 'p. $page',
      ?date,
      if (altNames.isNotEmpty) 'as ${altNames.map((n) => '"$n"').join(', ')}',
      ...notes,
    ];
    return [
      source,
      if (issue.isNotEmpty) ' $issue',
      if (details.isNotEmpty) ' (${details.join('; ')})',
    ].join();
  }

  // --- Other titles ----------------------------------------------------------

  /// TCB `OtherNames`, sanitized, as [Dance.alternateTitles], leaving out any
  /// that only repeat [title] as [normalizeTitle] compares titles (case,
  /// spacing, punctuation, diacritics and a leading article aside). The [Dance]
  /// constructor then drops repeats and applies the length and count bounds
  /// ([normalizeAlternateTitles]).
  static List<String> _otherTitles(Map<String, Object?> dance, String title) {
    final own = normalizeTitle(title);
    return [
      for (final name in _sanitizeLineList(_asStringList(dance['OtherNames'])))
        if (normalizeTitle(name) != own) name,
    ];
  }

  // --- Status ----------------------------------------------------------------

  /// TCB `Status` as a [DanceStatus]: `Deprecated` (the author disavows the
  /// dance) and `Broken` (it does not work as written) are the two values
  /// [DanceStatus] mirrors; blank, and any other value, is
  /// [DanceStatus.active]. Matched case-insensitively: the export writes them
  /// in lower case.
  static DanceStatus _parseStatus(Object? raw) =>
      switch (_asString(raw)?.trim().toLowerCase()) {
        'deprecated' => DanceStatus.deprecated,
        'broken' => DanceStatus.broken,
        _ => DanceStatus.active,
      };

  /// A non-blank TCB `Status` that [_parseStatus] does not map, kept for the
  /// calling notes so it is not lost; null otherwise.
  static String? _unmappedStatus(Object? raw) {
    final text = _asString(raw)?.trim();
    if (text == null || text.isEmpty) return null;
    if (_parseStatus(text) != DanceStatus.active) return null;
    return text;
  }

  // --- Links -----------------------------------------------------------------

  /// The dance's links: its page on The Caller's Box, each video in the four
  /// video lists, and each appearance whose address the JSON carries
  /// ([_appearanceUrl]), in that order. Only an `http`/`https` URL passing
  /// [ccLinkUrl] is kept, and a URL is linked once, at its first occurrence,
  /// its scheme ignored: so a video an appearance also cites stays a video. Link ids are
  /// placeholders: the import pipeline gives every link a fresh id at commit.
  List<DanceLink> _buildLinks(Map<String, Object?> dance) {
    final linked = <String>{};
    final links = <DanceLink>[];
    void add(LinkKind kind, String? url, String? label) {
      // `http://` and `https://` name the same page here: TCB lists one video
      // both ways (an `http` appearance, an `https` video, TCB #16691).
      if (url == null || !linked.add(url.replaceFirst(_httpScheme, ''))) {
        return;
      }
      final cleanLabel = _sanitizeLine(label);
      links.add(
        DanceLink(
          id: 'callersbox-link-${links.length}',
          kind: kind,
          url: url,
          label: cleanLabel,
        ),
      );
    }

    add(
      LinkKind.source,
      callersBoxDanceUrl(_asString(dance['ID'])),
      "The Caller's Box",
    );
    for (final (key, prefix) in _videoLists) {
      for (final entry in _asStringList(dance[key])) {
        final video = _parseVideoEntry(entry, prefix: prefix);
        if (video == null) continue;
        add(LinkKind.video, video.url, video.label);
      }
    }
    final appearances = dance['Appearances'];
    if (appearances is List) {
      for (final item in appearances) {
        if (item is! Map) continue;
        add(LinkKind.source, _appearanceUrl(item), _formatAppearance(item));
      }
    }
    return links;
  }

  /// The four TCB video lists, in the order their links are added, each with
  /// the label prefix that says what the video shows: the dance as written,
  /// danced virtually (TCB's `Virtual?` adaptations for dancing apart), a
  /// variant, or a variant danced virtually.
  static const List<(String, String?)> _videoLists = [
    ('Videos', null),
    ('VirtualVideos', 'Virtual'),
    ('VariantVideos', 'Variant'),
    ('VariantVirtualVideos', 'Virtual variant'),
  ];

  /// The scheme stripped from a URL's de-duplication key in [_buildLinks], so
  /// `http` and `https` count as one URL.
  static final RegExp _httpScheme = RegExp('^https?://', caseSensitive: false);

  /// One TCB video entry, `URL [{variant}] [<note> text] [<r> mark]`, read
  /// as the link's URL and label. The URL is the first word, kept only when
  /// [ccLinkUrl] accepts it. `{…}` describes how a variant differs, and
  /// `<note>` is TCB's note on the video (`with walkthrough`); both go into
  /// the label after [prefix]. Any other `<tag>` (TCB's undocumented `<r>`
  /// mark, `+`/`s`/`-`, which its own page does not show) is dropped with
  /// its text.
  static ({String url, String? label})? _parseVideoEntry(
    String entry, {
    String? prefix,
  }) {
    final trimmed = entry.trim();
    final space = trimmed.indexOf(_whitespaceRun);
    final url = ccLinkUrl(space < 0 ? trimmed : trimmed.substring(0, space));
    if (url == null) return null;
    var rest = space < 0 ? '' : trimmed.substring(space);
    final variantMatch = _videoVariant.firstMatch(rest);
    final variant = variantMatch?.group(1)?.trim();
    if (variantMatch != null) {
      rest = rest.replaceRange(variantMatch.start, variantMatch.end, ' ');
    }
    final notes = <String>[];
    // Text before the first tag reads as a note; each `<note>` adds its own.
    var tag = 'note';
    var start = 0;
    for (final m in _videoTag.allMatches(rest)) {
      if (tag == 'note') notes.add(rest.substring(start, m.start).trim());
      tag = m.group(1)!.toLowerCase();
      start = m.end;
    }
    if (tag == 'note') notes.add(rest.substring(start).trim());
    final note = notes.where((n) => n.isNotEmpty).join('; ');
    final head = [
      ?prefix,
      if (variant != null && variant.isNotEmpty) variant,
    ].join(': ');
    final label = head.isEmpty
        ? note
        : note.isEmpty
        ? head
        : '$head ($note)';
    return (url: url, label: label.isEmpty ? null : label);
  }

  static final RegExp _videoVariant = RegExp(r'\{([^{}]*)\}');
  static final RegExp _videoTag = RegExp(r'<([A-Za-z]+)>');

  /// The address of a TCB appearance, when the JSON export carries one: its
  /// `link`, or a `lo` that is a whole URL. A ContraDB appearance's `lo` is
  /// the dance's ContraDB id, so it becomes that dance's ContraDB page. Any
  /// other `lo` is relative to an address TCB keeps for the source on its
  /// server and does not export (a PDF's `#page=37`, a file name), so it
  /// gives no link; the appearance stays in the calling notes.
  static String? _appearanceUrl(Map<Object?, Object?> item) {
    final link = ccLinkUrl(_asString(item['link']));
    if (link != null) return link;
    final lo = _asString(item['lo'])?.trim();
    if (lo == null || lo.isEmpty) return null;
    final absolute = ccLinkUrl(lo);
    if (absolute != null) return absolute;
    final source = _asString(item['source'])?.trim().toLowerCase();
    if (source == 'website contradb.com' && _contraDbId.hasMatch(lo)) {
      return 'https://contradb.com/dances/$lo';
    }
    return null;
  }

  static final RegExp _contraDbId = RegExp(r'^[0-9]{1,9}$');

  // --- Top-level shape helpers ----------------------------------------------

  /// Normalizes the decoded payload to a flat list of dance elements, or `null`
  /// when the root is not a recognizable Caller's Box shape.
  static List<Object?>? _extractDanceElements(Object? decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map) {
      final dances = decoded['dances'];
      if (dances is List) return dances;
      final records = decoded['records'];
      if (records is List) return records;
      // A bare object is a single dance only when it looks like a TCB dance.
      if (_looksLikeTcbDance(decoded)) return [decoded];
      return null;
    }
    return null;
  }

  static bool _looksLikeTcbDance(Object? element) {
    if (element is! Map) return false;
    final id = _asString(element['ID'])?.trim();
    final name = _asString(element['Name'])?.trim();
    return (id != null && id.isNotEmpty) || (name != null && name.isNotEmpty);
  }

  static String? _externalIdOf(Object? element) {
    if (element is! Map) return null;
    final id = _sanitizeLine(_asString(element['ID']));
    if (id != null && id.isNotEmpty) return id;
    final name = _sanitizeLine(_asString(element['Name']));
    if (name != null && name.isNotEmpty) {
      return 'name:${name.toLowerCase()}';
    }
    return null;
  }

  static String? _nameOf(Object? element) {
    if (element is! Map) return null;
    return _sanitizeLine(_asString(element['Name']));
  }

  static String? _permissionOf(Object? element) {
    if (element is! Map) return null;
    return _asString(element['Permission'])?.trim();
  }

  static String _sourceVersionOf(Object? element) {
    if (element is Map) {
      final downloaded = _asString(element['download_date'])?.trim();
      if (downloaded != null && downloaded.isNotEmpty) return downloaded;
    }
    return 'thecallersbox-json';
  }

  static String? _asString(Object? value) {
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    return null;
  }

  static List<String> _asStringList(Object? value) {
    if (value is! List) return const [];
    final out = <String>[];
    for (final item in value) {
      final s = _asString(item)?.trim();
      if (s != null && s.isNotEmpty) out.add(s);
    }
    return out;
  }

  /// Sanitizes a single-line imported string (title, author, formation detail),
  /// stripping control, bidi-override and invisible/format characters as well as
  /// embedded tab/newline/CR (issue #444). The title also feeds external-id
  /// derivation (`name:<lowercased title>`), so removing line breaks here keeps
  /// those ids stable. Returns null for null/blank/all-stripped input.
  static String? _sanitizeLine(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final clean = sanitizeImportedText(trimmed, allowLineBreaks: false).trim();
    return clean.isEmpty ? null : clean;
  }

  /// Applies [_sanitizeLine] to every entry, dropping any that sanitize to
  /// empty (used for author/tune name lists).
  static List<String> _sanitizeLineList(List<String> values) => [
    for (final v in values) ?_sanitizeLine(v),
  ];

  static final RegExp _beatsPrefix = RegExp(
    r'^\s*\((\d+)(?:-(\d+))?\)\s*(.*)$',
    dotAll: true,
  );

  /// A TCB compound-figure PARENT line: `(beats) Name:` with a trailing colon.
  /// Group 1 is the leading indentation (used to scope the children), group 2
  /// the beat count (or the START of a `(START-END)` span), group 3 the optional
  /// span END, group 4 the figure name (colon and surrounding space stripped).
  /// Single-line (no `dotAll`) so the trailing-colon anchor is exact.
  ///
  /// The `(START-END)` span is accepted for the same reason [_beatsPrefix]
  /// accepts it — TCB uses it for positioned/simultaneous figures, and a
  /// compound parent can carry one (`(7-12) [Top two couples] Neighbor
  /// flutterwheel:`). Without it such a block was not recognised as a compound
  /// at all, so the parent AND its children were both emitted and the section
  /// beats were double-counted.
  static final RegExp _compoundParent = RegExp(
    r'^(\s*)\((\d+)(?:-(\d+))?\)\s*(\S.*?):\s*$',
  );

  /// [_compoundParent]'s groups without the colon, for
  /// [_colonlessHoleInTheWall].
  static final RegExp _colonlessParent = RegExp(
    r'^(\s*)\((\d+)(?:-(\d+))?\)\s*(\S.*?)\s*$',
  );

  /// A hole-in-the-wall heading written without its colon (TCB 975, 10153:
  /// `(8) Hole-in-the-wall trade with neighbor` over its indented steps) is a
  /// compound parent as one with the colon is, so its steps are the heading's
  /// note and not figures of their own *(agent's call: only this heading, as
  /// any other colonless line with indented lines under it reads as it
  /// always has)*. The children must still sum to its beats.
  static RegExpMatch? _colonlessHoleInTheWall(String line) {
    if (!line.toLowerCase().contains('hole-in-the-wall')) return null;
    final m = _colonlessParent.firstMatch(line);
    if (m == null) return null;
    return tcbHoleInTheWall(m.group(4)!, beats: 0) == null ? null : m;
  }

  /// A `(beats) text` line with its leading indentation captured (group 1), used
  /// to detect a compound's indented CHILD lines. Group 2 is the beat count (or
  /// span START), group 3 the optional span END, group 4 the prose.
  static final RegExp _indentedBeats = RegExp(
    r'^(\s*)\((\d+)(?:-(\d+))?\)\s*(.*)$',
    dotAll: true,
  );

  /// The duration a `(START)` / `(START-END)` beat prefix denotes: the plain
  /// count, or the inclusive span `END - START + 1` (the same rule
  /// [_parseFigureLine] applies). Returns `null` for an unparseable start, and
  /// `0` for a backwards span (defensive: untrusted input, never a throw).
  static int? _spanBeats(String startStr, String? endStr) {
    final start = int.tryParse(startStr);
    if (start == null) return null;
    if (endStr == null) return start;
    final end = int.tryParse(endStr) ?? start;
    return end >= start ? end - start + 1 : 0;
  }

  static final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(
    0,
    isUtc: true,
  );
}

/// The result of reading a TCB compound figure: the [figures] the parent + its
/// indented children map to — exactly one when the block collapses to the
/// parent (known parent, or an unstructurable decomposition) or is one titled
/// sequence of children the dance's lenders helped read, or the structured
/// children when TCB's own decomposition is preferred (#295) — and [nextIndex],
/// the index of the first line AFTER the consumed block, so the caller resumes
/// there. [named] is set for the #295 reading, whose block
/// [CallersBoxAdapter._groupNamedCompounds] may make one titled sequence.
class _Compound {
  const _Compound(this.figures, this.nextIndex, {this.named});

  final List<Figure> figures;
  final int nextIndex;
  final _NamedCompound? named;
}

/// A compound block read as its structured children (#295), remembered so it
/// can become one sequence titled [name] after the cross-line merge, or at
/// once when the dance's lenders helped read it.
///
/// [emitted] are the exact figure objects the block put in the phrase (the
/// first carrying [name] as its note); [children] are the same figures with
/// the first's own note, for the sequence, and with a side of a meanwhile
/// left as text where the lenders read it as a sequence
/// ([CallersBoxAdapter._childrenCompound]). [beats] is the parent line's
/// count.
class _NamedCompound {
  const _NamedCompound({
    required this.name,
    required this.beats,
    required this.emitted,
    required this.children,
  });

  final String name;
  final int beats;
  final List<Figure> emitted;
  final List<Figure> children;
}

/// The moves a preceding balance folds into ([CallersBoxAdapter]'s Fold 1),
/// shared with Caller's Companion's comma split so both sources fold the same
/// moves (#1975).
const Set<String> balanceFoldMoves = CallersBoxAdapter._balanceMergeMoves;

/// The note that keeps a balance's stated [hand] when the move it folds into
/// cannot hold it (a swing has no hand) or already states [heldHand]: "right
/// hand". Null when the balance states no hand or the move holds the same one,
/// so nothing is noted twice (#2810). Shared with Caller's Companion's comma
/// split, which folds the same way.
String? balanceHandNote(Object? hand, Object? heldHand) =>
    hand is String && hand != 'unspecified' && hand != heldHand
    ? '$hand hand'
    : null;

/// A TCB line whose figures end in a bare long wave: those [figures], in
/// order, and the line as one custom figure, [asText] — what the line reads as
/// when it is kept as text ([CallersBoxAdapter._keepForAllWaveLineAsText]).
class _WaveLine {
  const _WaveLine({required this.figures, required this.asText});

  final List<Figure> figures;
  final Figure asText;
}

/// Whether [balance] is a `balance` that states the shape it is danced in
/// (taxonomy v41, #2809): a balance in a diamond or a star is not the
/// balance of whatever figure follows it, so no fold may claim it. Nor may
/// one whose subset's shape is its note (`Partner balance diamond`, #2809's
/// follow-ups), which a fold would move onto another figure.
bool balanceStatesShape(Figure balance) {
  if (balance.move != 'balance') return false;
  final formation = balance.params[balanceFormationParam];
  return (formation != null && formation != ParamVocab.unspecified) ||
      isSubsetShapeBalance(balance);
}

/// [balance] as [tcbBalanceWaveInPart] reads it, when [wave] is the wave it names:
/// a wave of four after `form_short_waves` or `pass_the_ocean`, a long wave after
/// `form_long_waves`. Null otherwise.
Figure? _partOfSameWave(Figure wave, Figure balance) {
  final part = tcbBalanceWaveInPart(balance)?.wave;
  final named = wave.move == 'pass_the_ocean' ? 'form_short_waves' : wave.move;
  return part?.move == named ? part : null;
}

/// The words in brackets of [balance], a wave of four's that [_balanceInNamedShapeRe]
/// takes, or null for any other line.
String? _waveOfFourCodes(Figure balance) {
  final text = balance.params['text'];
  if (!balance.isCustom || text is! String) return null;
  final named = _balanceInNamedShapeRe.firstMatch(text.trim())?[1];
  if (named == null || !named.toLowerCase().startsWith('wave of four')) {
    return null;
  }
  final codes = [
    for (final m in _bracketWordsRe.allMatches(named)) (m[1] ?? m[2])!.trim(),
  ];
  return codes.isEmpty ? null : codes.join('; ');
}

final RegExp _bracketWordsRe = RegExp(r'\(([^()]+)\)|\[([^\[\]]+)\]');

/// [figures] with each unread side of a meanwhile read on its own as
/// figures borrowed from another form ([withBorrowedSides]), as
/// [readTcbBorrowedFigures] reads a line.
List<Figure> _withBorrowedSides(List<Figure> figures, DanceForm? danceForm) =>
    withBorrowedSides(
      figures,
      (text, beats) =>
          readTcbBorrowedFigures(text, beats: beats, danceForm: danceForm),
    );

/// [line], a line the Caller's Box reading of one line left as text, as that
/// import reads it in its pass over the whole dance, after the figure
/// [previous]: a group's balance in a centre wave or a wave of two, a group's
/// own slide, everyone's balance in interlocking long waves, or a balance that
/// names its shape. Null where that pass leaves it as text. A [side] of a
/// meanwhile takes only the readings a side was measured for, and [previous] is
/// then the figure before the meanwhile.
Figure? readTcbLineAfter(Figure line, Figure? previous, {bool side = false}) {
  if (side) {
    return CallersBoxAdapter._roleBalanceInCentreWave(line, previous) ??
        tcbRoleBalanceInWaveOfTwo(line) ??
        _sideAsLine(line, previous);
  }
  return CallersBoxAdapter._roleBalanceInCentreWave(line, previous) ??
      CallersBoxAdapter._interlockingLongWavesBalance(line, previous) ??
      tcbRoleBalanceInWaveOfTwo(line) ??
      tcbPairBalanceInWaveOfTwo(line) ??
      CallersBoxAdapter._oneRoleSlideAsRory(line, previous) ??
      _balanceInNamedShape(line, previous);
}

/// A balance that names the shape it is danced in, where no wave figure holds every
/// word of it. The maintainer's ruling, 25 December 2026: read "Only when the shape
/// is one we support". The shapes are the long wave, the wave of four (with the
/// diagonal it states, if any) and the big ring, whose balance is a
/// `balance_the_ring` with the shape as its note *(which shapes those are: agent's
/// call)*; a circular wave of four, a wave of seven, intersecting waves and a
/// diagonal wave that does not say which diagonal stay text.
///
/// A wave's is the wave figure balanced, with only what its fields don't hold as the
/// note ([tcbBalanceWaveInPart]). A wave of four whose dancers don't all read
/// (`Balance wave of four (PL,?R)`, dance 352) is everyone's balance instead, with
/// the shape and the codes as the note.
///
/// A balance straight after a wave figure it could not be joined to
/// ([_partOfSameWave]) stays text, such as `Balance long wave (PR,WL)` after `Pass
/// the ocean` (dance 494), so one balanced wave is never two figures; straight after
/// a wave already balanced it is a second balance (dance 11168). One
/// whose codes all read ([tcbBalanceWaveAsFormMove]) is not read here: it is text
/// because it disagrees with the wave before it, or follows a line that forms one
/// and stayed text.
Figure? _balanceInNamedShape(Figure line, Figure? previous) {
  final text = line.params['text'];
  if (!line.isCustom || text is! String) return null;
  if (tcbBalanceWaveAsFormMove(line) != null) return null;
  if (previous != null &&
      CallersBoxAdapter._isOceanWaveMove(previous) &&
      previous.params['balance'] != true) {
    return null;
  }
  final part = tcbBalanceWaveInPart(line);
  if (part != null && part.standsAlone) return part.wave;
  final shape = _balanceInNamedShapeRe.firstMatch(text.trim())?[1];
  if (shape == null) return null;
  final ring = shape.toLowerCase().startsWith('big ring');
  return line.copyWith(
    move: ring ? 'balance_the_ring' : 'balance',
    params: {
      if (!ring) 'who': 'everyone',
      'beats': ?(line.beats > 0 ? line.beats : null),
    },
    note: combineFigureNotes(shape, line.note),
  );
}

/// Group 1 a big ring, or a wave of four and the brackets after it, which it must
/// have. Bounded, no nesting.
final RegExp _balanceInNamedShapeRe = RegExp(
  r'^balance\s+((?:big\s+ring|'
  r'(?:(?:right|left)\s+diagonal\s+)?wave\s+of\s+four(?=\s*[(\[]))'
  r'(?:\s*(?:\([^()]{1,120}\)|\[[^\[\]]{1,120}\])){0,3})$',
  caseSensitive: false,
);

/// [text], a Caller's Box line `A while B` that nothing reads whole, as the two
/// at once, where both read: `Neighbor do-si-do while ones arch` (dance 19804) is
/// a do si do beside ECD's arch. The maintainer's ruling, 23 December 2026: the
/// import splits a `while` only then, since most of these lines describe one
/// motion (`"Tag the line": as couples, trade while facing down; …`). Null for any
/// other line.
///
/// `;` clauses after it that only say which way the dancers face or what they
/// form are the pair's note: `In long lines, go forward and back while partner
/// roll away (W roll L, M side-step R); face left diagonal with shadow` (dance
/// 2504).
Figure? readTcbWhileLine(
  String text, {
  required int beats,
  required DanceForm? danceForm,
}) {
  final [line, ...after] = splitTopLevel(text, ';');
  final endings = [for (final clause in after) scrubFigureText(clause)];
  if (hasTopLevelSeparator(line, '||') ||
      !endings.every(isTcbFacingOrFormingStatement)) {
    return null;
  }
  final sides = [
    for (final side
        in splitTopLevelOnWord(line, whileConnective) ?? const <String>[])
      ?parseMeanwhileSide(
        side,
        taxonomy: null,
        scrub: null,
        frontEnd: tcbFigureFrontEnd,
      ),
  ];
  if (sides.length != 2) return null;
  final read = _withBorrowedSides([
    whileModifierContainer(sides, beats: beats) ??
        Figure.meanwhile(figures: sides, beats: beats),
  ], danceForm).single;
  if (leavesLineUnread([read])) return null;
  return endings.isEmpty ? read : read.copyWith(note: endings.join('; '));
}

/// [side], a side of a meanwhile left as text, as the import reads the same words
/// on a line of their own after the figure [previous], where that gives one figure
/// or one sequence ([readTcbSteps]): `Men slide right (past M) || Women slide left
/// (past W)` is two Rory O'Mores (dance 244), and `Twos lead up; turn as couples` up
/// the hall ending with the turn (dance 1235). The maintainer's ruling, 23 December
/// 2026. Null for a list of passes ([isPassListSequence]), which a side has no count
/// to divide among.
Figure? _sideAsLine(Figure side, Figure? previous) {
  final text = side.params['text'];
  if (!side.isCustom ||
      side.customOrigin != CustomOrigin.importGap ||
      text is! String) {
    return null;
  }
  var read = parseFigureLines(text, frontEnd: tcbFigureFrontEnd);
  // Steps the import joins into one figure (`lead up; turn as couples`).
  if (read.length > 1) read = CallersBoxAdapter._mergeCrossLineFigures(read);
  if (read case [final figure] when !figure.isCustom) {
    return isPassListSequence(figure) ? null : figure;
  }
  return CallersBoxAdapter._oneRoleSlideAsRory(side, previous) ??
      readTcbSteps(text, beats: 0, danceForm: DanceForm.contra);
}

/// [text], a Caller's Box line of several `;` steps that its own reading leaves as
/// text, as one sequence of them: `Ones lead down through twos; separate; cast up to
/// place` (dance 985). The maintainer's ruling, 26 December 2026: "Import as one
/// sequence". Null unless every step reads, as contra's or as a borrowed figure, and
/// where there are more than a sequence holds.
///
/// A step that names no dancers is danced by the last couples or role named, where it
/// reads so: the ones cast up. Partners, neighbors and two groups named together are
/// not carried on, as the next step may not be theirs: `Partner swing (in center);
/// change places` (dance 17511) does not say who changes places *(agent's call)*. A
/// clause that only says which way the dancers face goes with the step before it, as
/// such a line of no beats does. Steps the import joins into one figure across lines
/// (`Ones lead up (past twos); turn alone`, dance 18263) are that figure.
///
/// The first step holds the line's [beats] and the others 0, as a line's later figures
/// do. A contra sequence is always the sum of its steps (ADR-006 §5.5), so with no
/// counts the dance editor would give each step its move's usual one and make an
/// 8-beat line 16 *(agent's call; rejected: a sequence with a count of its own, which
/// contra does not have and version 1.0 would change on the next save)*.
///
/// The whole line stays text *(agent's call)* where a step
///
/// * forms a wave: the next line balances it, which joins a wave formed on a line of
///   its own but not a step, so the dance would hold the wave twice (`Ones cast off;
///   go forward; form long wave in center`, then `Balance long wave in center`, dance
///   10701);
/// * is a facing the English grammar makes a figure of its own, beside a contra
///   figure (`Middle couple face up; ladies chain to neighbor`, dance 6565);
/// * is a walk that leaves its dancers in the note (`Men turn single right; walk
///   forward to neighbor`, dance 5915).
Figure? readTcbSteps(
  String text, {
  required int beats,
  required DanceForm? danceForm,
}) {
  final clauses = splitTopLevel(text, ';');
  if (clauses.length < 2) return null;
  // English alone may read the whole of a line whose steps don't all read here
  // (`Face neighbor; clap (…)`, dance 18837).
  final steps =
      _readTcbSteps(clauses, danceForm) ??
      readTcbBorrowedFigures(text, beats: 0, danceForm: danceForm);
  if (steps == null || steps.length < 2) return null;
  final joined = CallersBoxAdapter._mergeCrossLineFigures(steps);
  // A sequence can't hold a sequence, nor a side's sequence a meanwhile.
  if (joined.length > kMaxSequenceFigures || joined.any((f) => f.isContainer)) {
    return null;
  }
  if (joined case [final figure]) {
    return beats > 0
        ? figure.copyWith(params: {...figure.params, 'beats': beats})
        : figure;
  }
  return Figure.sequence(
    beats: beats,
    figures: [
      for (final (i, step) in joined.indexed)
        step.copyWith(params: {...step.params, 'beats': i == 0 ? beats : 0}),
    ],
  );
}

/// [clauses] for [readTcbSteps], each read on its own as one step, or null where one
/// doesn't read or the line is to stay text.
List<Figure>? _readTcbSteps(List<String> clauses, DanceForm? danceForm) {
  Figure? read(String clause) {
    final own = parseFigureLines(clause, frontEnd: tcbFigureFrontEnd);
    final figures = leavesLineUnread(own)
        ? readTcbBorrowedFigures(clause, beats: 0, danceForm: danceForm)
        : own;
    if (figures == null || figures.length != 1) return null;
    final step = figures.single;
    return step.isContainer ||
            step.move == 'ecd_face' ||
            _waveMoves.contains(step.move)
        ? null
        : step;
  }

  final steps = <Figure>[];
  String? dancers;
  for (final raw in clauses) {
    final clause = scrubFigureText(raw);
    if (steps.isNotEmpty) {
      final faced = CallersBoxAdapter._foldFacingStarFormingIntoPrevious(
        steps.last,
        customFigure(clause, beats: 0),
      );
      if (faced != null) {
        steps.last = faced;
        continue;
      }
    }
    final named = _stepDancersRe.firstMatch(clause);
    final step =
        (named == null && dancers != null ? read('$dancers $clause') : null) ??
        read(clause);
    if (step == null ||
        dancers != null && (step.note?.startsWith('$dancers ') ?? false)) {
      return null;
    }
    steps.add(step);
    if (named != null) dancers = named[2] == null ? named[1] : null;
  }
  return steps;
}

/// The couples or role a step names, and whether it names others with them (`Twos and
/// threes turn alone; …`, dance 8143), which are not carried on.
final RegExp _stepDancersRe = RegExp(
  r'^(ones|twos|threes|role1s|role2s)\b(,| and\b)?',
  caseSensitive: false,
);

const _waveMoves = {'form_short_waves', 'form_long_waves', 'form_a_long_wave'};

/// [f] with `balance: false` on a long wave in the center, its own or that of a
/// side or a step, whose line states no balance. The move's default is a balance,
/// and the Caller's Box writes one on the next line: without this, dance 331's
/// `Men walk forward; form long wave in center || Women stay` balanced the wave,
/// and so did the line after it. The import runs it last, once a balance has been
/// joined to the wave it belongs to.
Figure withoutUnstatedWaveBalance(Figure f) {
  var changed = false;
  final read = <Figure>[];
  for (final part in f.subFigures) {
    final stated = withoutUnstatedWaveBalance(part);
    if (!identical(stated, part)) changed = true;
    read.add(stated);
  }
  final unstated =
      f.move == 'form_a_long_wave' && !f.params.containsKey('balance');
  if (!changed && !unstated) return f;
  return f.copyWith(
    params: {
      ...f.params,
      if (changed) 'figures': List<Figure>.unmodifiable(read),
      if (unstated) 'balance': false,
    },
  );
}

/// [line], a stored line the Caller's Box reading of one line leaves as text, as
/// that import reads it after the figure [previous] once it has joined the lines
/// that belong together: a balance of a wave where it stands (`Balance wave of
/// four (NR,WL)`), then what [readTcbLineAfter] reads. Null where it stays text,
/// and where the import joins it to [previous], which a stored line cannot do.
/// Null too for `Balance wave of four (PR,?L)` before its slide, the figure
/// [next] (dance 4571): it would be a balance beside the Rory O'More it is part
/// of.
Figure? readTcbStoredLineAfter(Figure line, Figure? previous, Figure? next) {
  final lines = [?previous, line];
  final joined = CallersBoxAdapter._mergeCrossLineFigures(lines);
  if (joined.length != lines.length) return null;
  final read = joined.last;
  if (!read.isCustom) return read;
  if (next != null &&
      CallersBoxAdapter._foldBalanceWaveIntoRory(line, next) != null) {
    return null;
  }
  return readTcbLineAfter(line, previous);
}

/// Adds [line], the figures one line of a contra dance gave the ContraDB,
/// Caller's Companion, spreadsheet or Dance Organiser import, or the app's
/// **Add figures from text** sheet, to [figures]. A line left as text
/// that only says which way the dancers face (`Face partner`,
/// [isTcbFacingStatement]) is folded into the figure above it where the
/// Caller's Box import folds one: with no count, as that figure's `endFacing`
/// or note; with one, only as a hall walk's `face` ender. A line that also
/// holds a note, a progression mark or an author's phrase label is not folded,
/// so none is lost, nor is one that only one of the two leaves out of the
/// count. The
/// figure above may be the last of the phrase before *(agent's call: one of
/// the corpus's facing lines with no count starts a phrase after a figure,
/// dance 16919's)*.
void addContraLine(List<Figure> figures, List<Figure> line) {
  if (figures.isNotEmpty &&
      line.length == 1 &&
      line.single.isCustom &&
      isTcbFacingStatement(line.single.params['text'] as String? ?? '') &&
      line.single.note == null &&
      !line.single.progression &&
      line.single.phraseLabel == null &&
      line.single.isUncounted == figures.last.isUncounted) {
    final folded =
        CallersBoxAdapter._foldFacingStarFormingIntoPrevious(
          figures.last,
          line.single,
        ) ??
        CallersBoxAdapter._foldFacingIntoHall(figures.last, line.single);
    if (folded != null) {
      figures.last = folded;
      return;
    }
  }
  figures.addAll(line);
}

/// Whether [text] says `turn right` or `turn left`, which in a Caller's Box line turns
/// the dancers (`Partner lead down; turn right`, dance 15495; `Turn left (in place)`,
/// dance 18122), where the English grammar reads a hand turn.
bool isTcbBodyTurn(String text) => _bodyTurnRe.hasMatch(text);

final RegExp _bodyTurnRe = RegExp(
  r'\bturn (?:left|right)\b',
  caseSensitive: false,
);

/// The figures [text], a Caller's Box line of [beats] beats (its `(beats)`
/// prefix taken off) that the import's own reading left unrecognized, gives
/// as every text import reads such a line ([readUnreadLine]), or null when
/// it gives none: as figures borrowed from another form into a dance of
/// [danceForm] (ADR-010 §4.4): `(8) Siding` in a contra dance is ECD's
/// siding. An English line is read as an import reads one
/// ([readEcdLineFigures]: no ring of dancers, no meter, since a Caller's Box
/// dance states neither for the English grammar to count by); a contra line
/// by the Caller's Box reading itself; a square line as a square call's name
/// ([readTypedSquareCall], ADR-010 §9), which is how a square dance's line is
/// read too, though this import makes every dance a contra. A borrowed
/// reading is taken only when the whole line reads as the lending form's
/// figures and none of them is shadowed in the dance; a line of a dance of
/// no known form is never read again.
///
/// Nor is a line that only says which way the dancers face or what shape
/// they form ([isTcbFacingOrFormingStatement], `Form facing star …`): the
/// Caller's Box import's own rulings place it: as the figure before it's
/// note or `endFacing`, a hall walk's `face` ender (#2911), or custom text
/// (the maintainer, 2026-12-11 and 2026-12-12). ECD's
/// standalone `face` step would otherwise read `(0) Face neighbor` ahead of
/// them *(agent's call, 2026-12-13: those rulings were made for this
/// import's facing lines and are kept; rejected: borrowing ECD's face here,
/// which would undo them)*.
List<Figure>? readTcbBorrowedFigures(
  String text, {
  required int beats,
  required DanceForm? danceForm,
  FigureCounterparts? counterparts,
}) {
  final scrubbed = scrubFigureText(text);
  if (isTcbFacingOrFormingStatement(scrubbed) ||
      CallersBoxAdapter._formFacingStarLine.hasMatch(scrubbed)) {
    return null;
  }
  return readUnreadLine(
    danceForm,
    line: text,
    counterparts: counterparts,
    (grammar) => switch (grammar.form) {
      DanceForm.ecd =>
        isTcbBodyTurn(scrubbed) ? null : readEcdLineFigures(text, beats: beats),
      DanceForm.contra => withBeatImpliedBalance(
        text,
        parseFigureLines(
          text,
          beats: beats,
          frontEnd: tcbFigureFrontEnd,
          laterClausesShareLineCount: true,
        ),
      ),
      // No square grammar yet (ADR-007 §9, phase 3): the line is read by the
      // square-call name reader, or not at all.
      DanceForm.square => [
        ?readTypedSquareCall(
          text,
          beats: beats,
          registry: (counterparts ?? shippedCounterparts).registry,
        ),
      ],
    },
  );
}
