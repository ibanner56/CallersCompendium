import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../model/figure.dart';
import '../taxonomy/ecd_taxonomy.dart';
import '../taxonomy/cast_vocabulary.dart';
import '../taxonomy/container_destination.dart';
import 'flag_words.dart';
import '../taxonomy/dance_vocabulary.dart'
    show displayDirectionPhrases, displayFacingPhrases;
import '../taxonomy/gate_facing.dart';
import '../taxonomy/mirror_figures.dart';
import '../taxonomy/move_def.dart';
import '../taxonomy/unset_flag.dart';
import '../taxonomy/param_opposites.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/square_taxonomy.dart' show squareRoleTokenWords;
import '../taxonomy/taxonomy.dart';
import '../taxonomy/user_figure_definition.dart';
import '../taxonomy/user_figure_use.dart';
import '../util/inline_emphasis.dart';
import '../util/text_sanitizer.dart';
import 'dialect.dart';
import 'ecd_display.dart';
import 'discouraged_terms.dart';
import 'substitution.dart';
import 'wording_conditions.dart';

/// The canonical role tokens recognized specially everywhere (rendering and
/// canonicalization). Singular and plural forms of the two contra roles.
const Set<String> roleTokens = {'role1', 'role2', 'role1s', 'role2s'};

final RegExp _placeholder = RegExp(r'\{(\w+)\}');

/// A run of whitespace, collapsed to one space.
final RegExp _whitespaceRun = RegExp(r'\s+');

/// Placeholder syntax of a USER-authored wording template. A leading `!`
/// (`{!hand}`) forces the slot to display even when it would otherwise be
/// hidden; the captured key keeps the `!` so it is its own slot key.
final RegExp _wordingPlaceholder = RegExp(r'\{(!?\w+)\}');

String _slotBase(String key) => key.startsWith('!') ? key.substring(1) : key;

Set<String> _wordingSlotNames(String wording) => _wordingPlaceholder
    .allMatches(wording)
    .map((match) => _slotBase(match[1]!))
    .toSet();

/// A word break in a camelCase token: before a capital that follows a
/// lowercase letter, or before a capital that starts a word after a
/// one-letter capital word (`inARing` -> "in a ring", v39). Keep in step with
/// the app's `humanizeToken`.
final RegExp _camelBoundary = RegExp(
  r'(?<=[a-z])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])',
);

/// Shape of the single-dancer identity tokens ([ParamVocab.singleDancers],
/// and ECD's [ecdFifthCoupleDancers]) — one couple (`ones` … `fives`) × one
/// role. Unlike
/// [roleTokens] these are COMPOUND, so a whole-token membership test never
/// matches them and the embedded role would never be substituted (issue
/// #832).
final RegExp _singleDancerShape = RegExp(
  r'^(ones|twos|threes|fours|fives)(Role[12])$',
);

/// The ordinal each [_singleDancerShape] couple reads as.
const Map<String, String> _singleDancerOrdinals = {
  'ones': 'first',
  'twos': 'second',
  'threes': 'third',
  'fours': 'fourth',
  'fives': 'fifth',
};

/// A display template's computed slots and literal sentence structure.
typedef _DisplayTemplate = ({Map<String, String> slots, String template});
typedef _AssembledTemplate = ({Set<String> slots, String text});

/// Signature of a DISPLAY-ONLY base-line renderer (see
/// [FigureRenderer._displayBaseRenderers]). Computes the slots for a move that
/// adopts ContraDB's `words()` sentence structure verbatim. Never invoked for
/// the canonical render (which keeps expanding `renderTemplate`).
typedef _DisplayBaseRenderer =
    _DisplayTemplate Function(
      FigureRenderer r,
      MoveDef def,
      Map<String, Object?> params,
      Dialect dialect,
      bool verbose,
      bool decimals,
    );

/// Expands a display template in one pass.
///
/// Slot values are inserted as literal output and are never scanned again for
/// placeholders. This is deliberate: callers may eventually provide the
/// template text, but they can only control literal surrounding text, never
/// substitution values. An unknown slot is empty, and an optional bracketed
/// group is omitted when all of its slots are empty. A conditional group
/// (`wording_conditions.dart`) shows the wording [evaluate] picks; with no
/// [evaluate], no condition holds. The final whitespace collapse keeps
/// omitted slots from leaving double spaces or dangling separators.
String _assembleDisplayTemplate(
  _DisplayTemplate displayTemplate, {
  bool Function(WordingCondition condition)? evaluate,
}) {
  final slots = displayTemplate.slots;
  final template = displayTemplate.template;
  var index = 0;

  // A `!name` key falls back to the plain slot when nothing was forced (e.g.
  // slots owned by a display base renderer).
  String valueOf(String key) => slots[key] ?? slots[_slotBase(key)] ?? '';

  final nodes = parseStoredWording(template);
  if (nodes != null) {
    return FigureRenderer._collapseSpaces(
      assembleWordingNodes(nodes, valueOf, evaluate ?? (_) => false).text,
    );
  }
  // Not well formed (only a template written in code can reach here): the
  // lenient reading, as before conditions.

  String substitute(String source) => source.replaceAllMapped(
    _wordingPlaceholder,
    (match) => valueOf(match[1]!),
  );

  _AssembledTemplate parse({required bool stopAtClose}) {
    final output = StringBuffer();
    final names = <String>{};
    while (index < template.length) {
      final char = template[index];
      if (char == ']' && stopAtClose) break;
      if (char == '[') {
        index++;
        final group = parse(stopAtClose: true);
        if (index < template.length && template[index] == ']') index++;
        names.addAll(group.slots);
        final allEmpty =
            group.slots.isNotEmpty &&
            group.slots.every((name) => valueOf(name).isEmpty);
        if (!allEmpty) output.write(group.text);
        continue;
      }
      final nextOpen = template.indexOf('[', index);
      final nextClose = stopAtClose ? template.indexOf(']', index) : -1;
      final next = [if (nextOpen >= 0) nextOpen, if (nextClose >= 0) nextClose];
      final end = next.isEmpty
          ? template.length
          : next.reduce((a, b) => a < b ? a : b);
      final literal = template.substring(index, end);
      output.write(substitute(literal));
      names.addAll(
        _wordingPlaceholder.allMatches(literal).map((match) => match[1]!),
      );
      index = end;
    }
    return (slots: names, text: output.toString());
  }

  return FigureRenderer._collapseSpaces(parse(stopAtClose: false).text);
}

_DisplayTemplate _displayTemplate(Map<String, String> slots, String template) =>
    (slots: slots, template: template);

/// Where a move's `balance` flag renders relative to the terse base line, per
/// ContraDB `libfigure` word order. [leading] prepends the "balance &" prefix
/// to the whole line (ContraDB emits the balance token before any subject);
/// [afterWho] splices it in front of the move name (ContraDB emits the subject,
/// then balance, then the move).
enum _BalancePlacement { leading, afterWho }

/// Renders figures to text in two flavors: canonical (dialect-free, feeds
/// search/FTS) and display (a chosen [Dialect] applied). Pure functions —
/// golden-tested.
class FigureRenderer {
  FigureRenderer(this.taxonomy, {this.userFigures = UserFigureCatalog.empty});

  final Taxonomy taxonomy;

  /// The user's own figures (#1023): a use of one renders live from its
  /// definition here, on every path, canonical included. A use whose figure
  /// is absent from the catalog, or which cannot render live, shows the line
  /// it stored, as every build does.
  final UserFigureCatalog userFigures;

  /// Canonical text for [figure]: role tokens stay as `role1`/`role2`, no
  /// dialect. Used to build the search index.
  ///
  /// This is the ONE invariant: its output is persisted to
  /// `dance_figures.canonicalText` / `dance_fts` and is the dedupe key, so it
  /// must stay byte-for-byte stable. One input besides the figure: an
  /// attached use of a figure of your own (#1023) renders from its definition
  /// in [userFigures], so its canonical text follows that definition, and
  /// every renderer writing the index must be given the live figures (the
  /// dance repository reads them as it indexes). It passes
  /// `forCanonical: true`, which bypasses every display-only polish (silenced
  /// defaults, subject omission, dancer-set singularization, shoulder
  /// injection) that [render] /
  /// [renderSummary] apply. As a result `render(figure, Dialect.canonical)`
  /// legitimately diverges from `renderCanonical(figure)`.
  String renderCanonical(Figure figure) =>
      _render(figure, Dialect.canonical, forCanonical: true);

  /// Display text for [figure] under [dialect] (roles + move names mapped).
  ///
  /// DISPLAY-ONLY [decimals]: renders turn amounts as decimals (`0.75`) instead
  /// of fraction glyphs (`¾`) — the opt-in "Show turns as decimals" preference
  /// (#368). Never applied to [renderCanonical], so canonical text stays stable.
  String render(Figure figure, Dialect dialect, {bool decimals = false}) =>
      _render(figure, dialect, decimals: decimals);

  /// A verbose, spoken-friendly rendering of [figure] under [dialect] for
  /// assistive tech (accessibility baseline "Robust"; figure-taxonomy.md §5.4).
  ///
  /// Distinct from [render]: it expands compressed notation glyphs into
  /// spelled-out words so a screen reader announces figures cleanly (e.g.
  /// `neighbors allemande left 1½` becomes `neighbors allemande left one and a
  /// half times`). Move names, roles/dancers, hands, places, directions and
  /// free text already read as words, so they render exactly as in [render] —
  /// keeping the verbose form dialect-aware and identical in wording except for
  /// the glyph-free counts. This is surfaced only via `Semantics` labels; the
  /// visible on-screen text stays terse.
  String renderVerbose(Figure figure, Dialect dialect) =>
      _render(figure, dialect, verbose: true);

  /// Display summary for [figure] under [dialect]: the terse [render] (or
  /// [renderVerbose], when [verbose]) text plus the ContraDB-parity secondary
  /// modifiers the terse `renderTemplate` deliberately omits — down/up-the-hall
  /// and zig-zag `ender`, hey `length`, the `balance` flag (a "balance &"
  /// prefix), long-lines `goBack`, and Rory O'More's `twoPlaces`. These params otherwise render as nothing
  /// (enders, balance) or drop information (hey length, hall direction), so a
  /// caller reading the summary loses information ContraDB's params→description
  /// rendering surfaces.
  ///
  /// This is a display-only path layered on top of [_render]; [renderCanonical]
  /// (which feeds storage/search/dedupe) never calls it and stays byte-for-byte
  /// unchanged. The appended wording is copied verbatim from ContraDB's
  /// `libfigure` (`param.js`/`figure.js`), except `bendTheLine` — a
  /// CallersBox-origin ender not present in ContraDB — which uses CallersBox's
  /// own "bend the line" phrasing (see `docs/research/callersbox.md`), the
  /// `face` ender (taxonomy v41, #2911), "and turn to face" plus whom in
  /// [dialect]'s words, the `rightHandHigh` and `rightHandHighRole2` enders
  /// (taxonomy v42), which put who raises the hand before ContraDB's words, and a
  /// Rory O'More's `twoPlaces` (taxonomy v40), which ContraDB does not have.
  /// The modifier phrases are fixed structural vocabulary, so they are
  /// dialect-independent, except `twoPlaces`, a `face` ender's dancer and
  /// the right-hand-high enders, which name dancers in
  /// [dialect]'s words; the rest of the dialect-aware part is the [_render]
  /// base, which already maps roles and move names under [dialect].
  String renderSummary(
    Figure figure,
    Dialect dialect, {
    bool verbose = false,
    bool decimals = false,
  }) => _renderSummary(
    figure,
    dialect,
    verbose: verbose,
    decimals: decimals,
    canonicalizeDiscouragedTerms: false,
  );

  /// Display summary with supported discouraged terms converted for read-only
  /// canonical wording. This separate API preserves the overridable
  /// [renderSummary] signature for downstream renderer spies/subclasses.
  String renderSummaryWithCanonicalDiscouragedTerms(
    Figure figure,
    Dialect dialect, {
    bool verbose = false,
    bool decimals = false,
  }) => _renderSummary(
    figure,
    dialect,
    verbose: verbose,
    decimals: decimals,
    canonicalizeDiscouragedTerms: true,
  );

  /// [renderSummary] (or, with [canonicalDiscouragedTerms],
  /// [renderSummaryWithCanonicalDiscouragedTerms]) plus what a **comparison**
  /// line needs so that two figures that differ only in a param the summary
  /// leaves out still read differently (#3119 F27, the maintainer's option
  /// A): a hey's second pair (`pass2`), as " - then partners pass left".
  /// An unstated pair adds nothing, so the line reads as the summary does.
  ///
  /// Display only, and only for a comparison such as [diffFigures]': the
  /// summary every other screen shows, and the lines the figure reader reads
  /// back, are unchanged. Calls the overridable summary methods, so a
  /// renderer subclass's summary carries through.
  String renderComparisonSummary(
    Figure figure,
    Dialect dialect, {
    bool decimals = false,
    bool canonicalDiscouragedTerms = false,
  }) {
    final summary = canonicalDiscouragedTerms
        ? renderSummaryWithCanonicalDiscouragedTerms(
            figure,
            dialect,
            decimals: decimals,
          )
        : renderSummary(figure, dialect, decimals: decimals);
    final extra = _comparisonDetail(figure, dialect);
    return extra.isEmpty ? summary : '$summary - $extra';
  }

  /// The words [renderComparisonSummary] adds for [figure], or ''.
  String _comparisonDetail(Figure figure, Dialect dialect) {
    if (figure.isCustom || figure.isContainer) return '';
    if (taxonomy.resolve(figure.move)?.id != 'hey') return '';
    final params = taxonomy.effectiveParams(figure);
    final pass2 = params['pass2'];
    // Only a named pair: the `unspecified` default and a `*` wildcard add
    // nothing, so the sentinel's word is never written (#295).
    if (pass2 is! String || !ParamVocab.pairDancerSets.contains(pass2)) {
      return '';
    }
    final who = 'then ${_displayGroup(pass2, dialect)}';
    // The second pass is by the other shoulder; an unstated or wildcard
    // shoulder names none.
    return switch (params['shoulder']) {
      'right' => '$who pass left',
      'left' => '$who pass right',
      _ => who,
    };
  }

  String _renderSummary(
    Figure figure,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    required bool canonicalizeDiscouragedTerms,
  }) {
    final override = figure.isCustom
        ? null
        : _renderWordingOverride(
            figure,
            dialect,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          );
    // The override, meanwhile and sequence branches return without going
    // through [_render], so they add a container's title themselves.
    String titled(String line) => _withContainerTitle(
      line,
      figure,
      dialect,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    );
    // So do they a container's destination (#2875), which a wording override
    // replaces as it replaces the rest of the line.
    String dest(String line) => _withContainerDestination(
      line,
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      forCanonical: false,
    );
    if (override != null) return titled(override);
    if (figure.isMeanwhile) {
      final children = figure.subFigures;
      if (children.isEmpty) return titled(meanwhileMove);
      final sides = children
          .map(
            (child) => _withChildNote(
              _renderSummary(
                child,
                dialect,
                verbose: verbose,
                decimals: decimals,
                canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
              ),
              child,
              dialect,
              canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            ),
          )
          .join(' while ');
      return titled(dest(sides));
    }
    if (figure.isSequence) {
      final children = figure.subFigures;
      if (children.isEmpty) return titled(sequenceMove);
      return titled(
        dest(
          _sequenceLine(
            children,
            _withEcdStarReturn(children, [
              for (final child in children)
                _renderSummary(
                  child,
                  dialect,
                  verbose: verbose,
                  decimals: decimals,
                  canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
                ),
            ]),
            dialect,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
        ),
      );
    }
    // A wording set aside for the default line (a mirror figure's, #2829)
    // takes the default line's balance and suffix too.
    var wordingSetAside = false;
    final base = _render(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      onWordingSetAside: () => wordingSetAside = true,
    );
    if (!figure.isCustom &&
        !wordingSetAside &&
        _resolvedMoveWording(figure, dialect) != null &&
        !figure.isMeanwhile) {
      return base;
    }
    if (figure.isCustom) return base;
    final def = taxonomy.resolve(figure.move);
    if (def == null) return base;
    final params = taxonomy.effectiveParams(figure);
    final normalizedMove = Taxonomy.normalizeV35MoveId(figure.move);
    var out = base;
    // Balance flag → a "balance &" (visual) / "balance and" (verbose) prefix,
    // positioned per ContraDB's per-move word order (see [_balancePlacement]).
    // box_circulate is special (ratified decision): ContraDB models it with a
    // default-TRUE balance (`balance_true`), so its summary shows the balance
    // prefix BY DEFAULT. We keep the taxonomy default false (canonical stays
    // byte-stable) and instead treat an *unset* balance as shown here, checking
    // the raw `figure.params` so an explicit `balance:false` still suppresses.
    // The rule lives in [unsetFlagReading], so a search agrees with the line.
    final showBalance =
        params['balance'] == true ||
        (!figure.params.containsKey('balance') &&
            unsetFlagReading(taxonomy, figure.move, 'balance') == true);
    if (showBalance) {
      final placement = normalizedMove == 'pull_by'
          ? (_isUnspecified(params['who'])
                ? _BalancePlacement.leading
                : _BalancePlacement.afterWho)
          : _balancePlacement[normalizedMove];
      if (placement != null) {
        final connective = _renderPrefix('balance', verbose);
        if (placement == _BalancePlacement.leading) {
          // ContraDB emits the balance token first (before any subject).
          out = '$connective $out';
        } else {
          // after-who: the balance token follows the subject and immediately
          // precedes the move name, so splice it in front of the move token.
          // The move name is normalized the same way [_render] normalizes the
          // base line (`_collapseSpaces`) so a dialect substitution with stray
          // double spaces still matches; if it somehow can't be located we fall
          // back to the leading form rather than silently dropping the balance.
          final alias = taxonomy.aliases[figure.move];
          final displayName = alias?.displayName ?? def.displayName;
          final moveName = _collapseSpaces(
            _renderMoveName(
              def.id,
              displayName,
              params,
              dialect,
              false,
              figure.move,
            ),
          );
          out = out.contains(moveName)
              ? out.replaceFirst(moveName, '$connective $moveName')
              : '$connective $out';
        }
      }
    }
    final suffix = _summarySuffix(figure.move, params, verbose, dialect);
    return suffix.isEmpty ? out : '$out$suffix';
  }

  /// The trailing secondary-modifier clause (connective included) appended by
  /// [renderSummary] for [moveId], or the empty string when nothing is
  /// surfaced. Hall and zig-zag enders other than `none`, long lines'
  /// direction, and a Rory O'More's `twoPlaces` produce a clause; a hey's
  /// length is already on its display base line, so it adds none. A Rory
  /// O'More's `twoPlaces` (taxonomy v40) names, in [dialect]'s words, who
  /// slides two places across the set: ", robins 2 places". A star
  /// promenade's center (taxonomy v41) does the same: ", larks by the left in
  /// the center" ([_starPromenadeCenterClause]).
  String _summarySuffix(
    String moveId,
    Map<String, Object?> params,
    bool verbose,
    Dialect dialect,
  ) {
    switch (moveId) {
      case 'rory_o_more':
        final twoPlaces = params[roryTwoPlacesParam];
        if (twoPlaces is! String || twoPlaces == ParamVocab.unspecified) {
          return '';
        }
        return ', ${_displayGroup(twoPlaces, dialect)} 2 places';
      case 'star_promenade':
        return _starPromenadeCenterClause(params, dialect);
      case 'down_the_hall':
      case 'up_the_hall':
        // ContraDB `upOrDownTheHallWords`: `words(..., sfacing, "and", sender)`.
        final ender = params['ender'];
        if (ender == hallEnderFace) {
          // v41 (#2911): whom the line turns to face is a dancer, named in
          // [dialect]'s words as a courtesy turn's `endFacing` is. Unstated,
          // the clause ends at "face"; the importer keeps the source's own
          // words ("face center of line of four") as the figure's note.
          final whom = params[hallFaceWhomParam];
          return (whom == null || _isUnspecified(whom))
              ? ' and turn to face'
              : ' and turn to face ${_displaySubject(whom, dialect)}';
        }
        if (ender == hallEnderRightHandHigh ||
            ender == hallEnderRightHandHighRole2) {
          // v42 (#3191): who raises the hand, in [dialect]'s words, before
          // ContraDB's wording, which names no one.
          final role = ender == hallEnderRightHandHigh ? 'role1' : 'role2';
          return ' and ${_roleTerm(role, dialect)} '
              'right hand high, left hand low';
        }
        final label = ender is String ? _hallEnderLabels[ender] : null;
        return label == null ? '' : ' and $label';
      case 'zig_zag':
        // ContraDB `zigZagWords`: a comma precedes the allemande ender only.
        final ender = params['ender'];
        if (ender == 'ring') return ' into a ring';
        if (ender == 'allemande') return ', trailing two catching hands';
        return '';
      case 'long_lines':
        // ContraDB `longLinesWords` always renders the direction: `forward`
        // when `goBack` is false, else `forward & back` (spoken "and"). The
        // param is always shown by ContraDB, so parity surfaces it in both the
        // default and non-default case.
        return params['goBack'] == false
            ? ' forward'
            : (verbose ? ' forward and back' : ' forward & back');
      case 'hey':
        // The hey display base line (see [_displayBaseRenderers]) already
        // carries the length — the "half"/"full" word inline and the partial
        // lengths' "until someone meets…" clause — mirroring ContraDB
        // `heyWords`. Appending anything here would duplicate it, so (like
        // `revolving_door`) no extra summary clause is added.
        return '';
      case 'revolving_door':
        // The revolving_door display base line (see [_displayBaseRenderers])
        // already renders ContraDB's full "…and drop off <whom> on other side"
        // outcome, so no extra summary clause is appended (it would duplicate).
        return '';
      default:
        return '';
    }
  }

  /// A star promenade's center (taxonomy v41, #2789):
  /// `, <center> by the <centerHand> in the center`, the wording the Caller's
  /// Box import used to write as a note, so a figure whose note was moved into
  /// the params reads as before (the maintainer's decision 3). It keeps the
  /// hand with the dancers who hold it, away from the subject (#843). An
  /// unstated hand drops `by the <hand>`; an unstated center leaves
  /// `, <hand> hands in the center` (this wording is the implementing
  /// session's call: decision 3 does not cover a hand without a center, which
  /// free text states); with neither there is no clause. Not in the canonical
  /// text (decision 5).
  String _starPromenadeCenterClause(
    Map<String, Object?> params,
    Dialect dialect,
  ) {
    String? stated(Object? value) =>
        value is String && value != ParamVocab.unspecified ? value : null;
    final center = stated(params['center']);
    final hand = stated(params['centerHand']);
    if (center == null) {
      return hand == null ? '' : ', $hand hands in the center';
    }
    final dancers = _displayGroup(center, dialect);
    return hand == null
        ? ', $dancers in the center'
        : ', $dancers by the $hand in the center';
  }

  /// Renders [figure]. When [forCanonical] is true (only [renderCanonical]),
  /// every display-only polish is bypassed so the search/dedupe text stays
  /// stable; when false ([render]/[renderVerbose]/[renderSummary]) the
  /// ContraDB-parity display transforms — silenced default direction/facing,
  /// omitted default subject, singularized positional dancer sets, and the
  /// shoulder_round shoulder injection — are applied.
  ///
  /// A titled container's line, canonical included, opens with its title
  /// ([_withContainerTitle]); every path through here gets it, so a
  /// container branch below never adds it itself.
  String _render(
    Figure figure,
    Dialect dialect, {
    bool verbose = false,
    bool decimals = false,
    bool forCanonical = false,
    bool canonicalizeDiscouragedTerms = false,
    void Function()? onWordingSetAside,
    String? givenWording,
  }) => _withContainerTitle(
    _renderUntitled(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      forCanonical: forCanonical,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      onWordingSetAside: onWordingSetAside,
      givenWording: givenWording,
    ),
    figure,
    dialect,
    canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
  );

  /// [_render] without a container's title.
  ///
  /// [onWordingSetAside] is called when the dialect's move wording resolved
  /// but the line read the default way instead (a mirror figure whose worded
  /// line lost the move name), so [renderSummary] dresses it as a default
  /// line.
  ///
  /// [givenWording] is read in place of the wording [dialect] has for the
  /// figure ([_ownGerundive]).
  String _renderUntitled(
    Figure figure,
    Dialect dialect, {
    bool verbose = false,
    bool decimals = false,
    bool forCanonical = false,
    bool canonicalizeDiscouragedTerms = false,
    void Function()? onWordingSetAside,
    String? givenWording,
  }) {
    if (figure.isCustom) {
      final live = _renderUserFigure(
        figure,
        dialect,
        givenWording: givenWording,
        verbose: verbose,
        decimals: decimals,
        forCanonical: forCanonical,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      );
      if (live != null) return live;
      final text = (figure.params['text'] as String?)?.trim() ?? '';
      if (text.isEmpty) return customMove;
      return canonicalizeDiscouragedTerms
          ? renderFreeTextWithCanonicalDiscouragedTerms(text, dialect)
          : renderFreeText(text, dialect);
    }
    if (figure.isMeanwhile) {
      final override = !forCanonical
          ? _renderWordingOverride(
              figure,
              dialect,
              canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            )
          : null;
      if (override != null) return override;
      // A meanwhile container (#590) renders its concurrent sides joined by a
      // fixed structural separator. `renderCanonical` (forCanonical) MUST stay
      // byte-stable across runs — it is the dedupe/FTS key — so it always
      // joins with the structural move id (`' meanwhile '`), side order
      // preserved, never varying with `dialect`.
      //
      // The human-facing display renders (`render`/`renderVerbose`/
      // `renderSummary`, i.e. `!forCanonical`) instead use the caller-facing
      // "A while B" idiom (#594) — the Caller's Box / ContraDB convention for
      // simultaneity. 3+ sides chain the same separator ("A while B while
      // C"): simple, deterministic, and matches the 2-side form.
      final sides = figure.subFigures;
      if (sides.isEmpty) return meanwhileMove;
      final rendered = sides.map((side) {
        final line = _render(
          side,
          dialect,
          verbose: verbose,
          decimals: decimals,
          forCanonical: forCanonical,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        );
        return forCanonical
            ? line
            : _withChildNote(
                line,
                side,
                dialect,
                canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
              );
      });
      return _withContainerDestination(
        rendered.join(forCanonical ? ' $meanwhileMove ' : ' while '),
        figure,
        dialect,
        verbose: verbose,
        decimals: decimals,
        forCanonical: forCanonical,
      );
    }
    if (!forCanonical) {
      final override = _renderWordingOverride(
        figure,
        dialect,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      );
      if (override != null) return override;
    }
    if (figure.isSequence) {
      // A sequence renders its children in order as one line. Like the other
      // containers, `renderCanonical` joins them with the structural id
      // (`' sequence '`) so the dedupe/FTS key never varies with `dialect`;
      // display renders read as an English list: "A and B", "A, B, and C".
      final children = figure.subFigures;
      if (children.isEmpty) return sequenceMove;
      final rendered = [
        for (final child in children)
          _render(
            child,
            dialect,
            verbose: verbose,
            decimals: decimals,
            forCanonical: forCanonical,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
      ];
      return _withContainerDestination(
        forCanonical
            ? rendered.join(' $sequenceMove ')
            : _sequenceLine(
                children,
                _withEcdStarReturn(children, rendered),
                dialect,
                canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
              ),
        figure,
        dialect,
        verbose: verbose,
        decimals: decimals,
        forCanonical: forCanonical,
      );
    }
    if (figure.isModifier) {
      final children = figure.subFigures;
      if (children.isEmpty) return modifierMove;
      final core = forCanonical
          ? _render(
              children.first,
              dialect,
              verbose: verbose,
              decimals: decimals,
              forCanonical: true,
            )
          : _withChildNote(
              _renderSummary(
                children.first,
                dialect,
                verbose: verbose,
                decimals: decimals,
                canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
              ),
              children.first,
              dialect,
              canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            );
      final modifiers = children.skip(1).map((child) {
        final line = _renderModifierChild(
          child,
          dialect,
          verbose: verbose,
          decimals: decimals,
          forCanonical: forCanonical,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        );
        return forCanonical
            ? line
            : _withChildNote(
                line,
                child,
                dialect,
                canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
              );
      });
      String dest(String line) => _withContainerDestination(
        line,
        figure,
        dialect,
        verbose: verbose,
        decimals: decimals,
        forCanonical: forCanonical,
      );
      if (forCanonical) {
        return dest([core, ...modifiers].join(' $modifierMove '));
      }
      final renderedModifiers = modifiers.toList();
      if (renderedModifiers.isEmpty) return dest(core);
      return dest('$core, ${_andList(renderedModifiers)}');
    }

    final def = taxonomy.resolve(figure.move);
    if (def == null) {
      // Unknown move: fall back to the raw id so nothing is silently lost.
      return figure.move;
    }

    final params = taxonomy.effectiveParams(figure);
    // DISPLAY-ONLY base-line reword: a handful of moves adopt ContraDB's
    // `words()` sentence structure verbatim (not a suffix), so the whole terse
    // line is rebuilt rather than expanded from `renderTemplate`. Gated behind
    // `!forCanonical` so `renderCanonical` keeps expanding the template and
    // stays byte-for-byte stable — EXCEPT for the three moves below that have
    // explicit canonical overrides.
    if (!forCanonical) {
      final wording =
          givenWording ?? _resolvedMoveWording(figure, dialect, def.id, params);
      if (_isUsableMoveWording(wording)) {
        final displayBase = _displayBaseFor(figure, def);
        final wordingSlots = _renderTemplateSlots(
          figure,
          def,
          params,
          dialect,
          verbose,
          decimals,
          forCanonical: false,
          includeSilencedDefaults: true,
        );
        // A mirror figure's split (v41, #2829), the whole "ones split
        // twos"; empty on a figure that is not mirrored or names no center.
        // Marked, so the line can tell whether the wording placed it: a
        // `{center}` in a branch that did not apply places nothing.
        if (mirrorSideParams.containsKey(def.id)) {
          final split = _mirrorSplitWords(def, params, dialect, false);
          wordingSlots[mirrorCenterParam] = split.isEmpty
              ? ''
              : '$_mirrorSplitSentinel$split$_mirrorSplitSentinel';
        }
        // An ECD slot reads in a wording as it does in the default line
        // ("back to place", a set's unsaid right).
        if (isEcdMove(def.id)) {
          for (final name in [...wordingSlots.keys]) {
            final words = ecdSlotWords(
              def.id,
              name,
              params,
              forCanonical: false,
              placeOfWords: _ecdPlaceOfWords(
                def,
                params,
                dialect,
                verbose,
                decimals,
                forCanonical: false,
              ),
              endFacingWords: _ecdEndFacingWords(
                def,
                params,
                dialect,
                verbose,
                decimals,
                forCanonical: false,
              ),
            );
            if (words != null) wordingSlots[name] = words;
          }
        }
        // `{!name}` slots: recompute with every hiding rule lifted and expose
        // the result under the `!name` key. Slots owned by a display base
        // renderer have no forced form and read as their plain slot.
        final forcedNames = _wordingPlaceholder
            .allMatches(wording!)
            .map((match) => match[1]!)
            .where((key) => key.startsWith('!'))
            .map(_slotBase)
            .toSet();
        if (forcedNames.isNotEmpty) {
          final forcedSlots = _renderTemplateSlots(
            figure,
            def,
            params,
            dialect,
            verbose,
            decimals,
            forCanonical: false,
            includeSilencedDefaults: true,
            forceAll: true,
          );
          for (final name in forcedNames) {
            var value = forcedSlots[name];
            // A forced ECD slot reads in ECD's words too, unless those words
            // hide it (a set to the right), which forcing lifts.
            if (value != null && isEcdMove(def.id)) {
              final words = ecdSlotWords(
                def.id,
                name,
                params,
                forCanonical: false,
                placeOfWords: _ecdPlaceOfWords(
                  def,
                  params,
                  dialect,
                  verbose,
                  decimals,
                  forCanonical: false,
                ),
                endFacingWords: _ecdEndFacingWords(
                  def,
                  params,
                  dialect,
                  verbose,
                  decimals,
                  forCanonical: false,
                ),
              );
              if (words != null && words.isNotEmpty) value = words;
              // A set's both-sides flag forced (#2850) is never its name.
              if (def.id == 'ecd_set' && name == ecdSetBothSidesParam) {
                value = ecdSetBothSidesForcedWords(params);
              }
            }
            if (value != null) wordingSlots['!$name'] = value;
          }
        }
        final displayTemplate = displayBase != null
            ? _displayTemplate({
                ...wordingSlots,
                ...displayBase(
                  this,
                  def,
                  params,
                  dialect,
                  verbose,
                  decimals,
                ).slots,
              }, wording)
            : _displayTemplate(wordingSlots, wording);
        final subjects = {
          for (final MapEntry(key: name, value: spec) in _moveWordingSubjects(
            def,
          ).entries)
            name: WordingSubject(
              spec,
              spec == null ? displayTemplate.slots[name] : params[name],
            ),
        };
        // `{article}` agrees with the word that follows it in THIS wording,
        // not in the default one: a hey wording saved before the direction
        // moved after the move still reads `{article} {where} {length}`, and
        // must say "an along half hey", not "a along half hey". Conditions
        // still test the default line's article.
        final hasArticle = displayTemplate.slots.containsKey('article');
        final worded = _resolveArticles(
          _assembleDisplayTemplate(
            (
              slots: hasArticle
                  ? {...displayTemplate.slots, 'article': _articleSentinel}
                  : displayTemplate.slots,
              template: wording,
            ),
            evaluate: (condition) =>
                evaluateWordingCondition(condition, subjects),
          ),
        );
        // A mirror figure (v41, #2829; ECD's mirror moves in ECD v2, which
        // have no split) judged by what the wording rendered,
        // not by the slots it names, since a branch may not apply: a line
        // that did not place the split shows it after a comma, as the default
        // line does, and one that did not show the move name ("mirror
        // allemande") would lose the mirror, so the default line reads
        // instead.
        final placedSplit = worded.contains(_mirrorSplitSentinel);
        final unmarked = worded.replaceAll(_mirrorSplitSentinel, '');
        // Spaces collapsed, as the assembled line's already are: a dialect
        // name with stray double spaces still counts as shown.
        final moveWords = _collapseSpaces(displayTemplate.slots['move'] ?? '');
        final keepsMirror =
            !readsAsMirror(def.id, params) ||
            (moveWords.isNotEmpty && unmarked.contains(moveWords));
        if (keepsMirror && givenWording != null) {
          // A gerundive wording (#2996) is the whole text: no split, "single
          // file" or dancers are added to it.
          final line = isEcdMove(def.id) ? ecdWordingLine(unmarked) : unmarked;
          return figure.assumedSubject
              ? _spliceAssumedSubjectMarker(line)
              : _stripSubjectMark(line);
        }
        if (keepsMirror) {
          final line = placedSplit
              ? unmarked
              : _withMirrorSplit(unmarked, def, params, dialect, false);
          final displayLine = def.id == 'circle' && params['singleFile'] == true
              ? (figure.assumedSubject
                    ? (line.trimLeft().startsWith('single file ')
                          ? line
                          : 'single file $line')
                    : _singleFileCircleLine(
                        line,
                        params['who'],
                        dialect,
                        wording,
                      ))
              : (def.id == 'star' || def.id == 'circle') &&
                    !figure.assumedSubject
              ? _withCircleStarWho(line, params['who'], dialect, wording)
              : isEcdMove(def.id)
              ? ecdWordingLine(line)
              : line;
          return figure.assumedSubject
              ? _spliceAssumedSubjectMarker(displayLine)
              : _stripSubjectMark(displayLine);
        }
        onWordingSetAside?.call();
      }
      final displayBase = _displayBaseFor(figure, def);
      if (displayBase != null) {
        final line = _withMirrorSplit(
          _assembleDisplayTemplate(
            _withoutSideStatedByName(
              displayBase(this, def, params, dialect, verbose, decimals),
              figure,
              def,
              params,
              dialect,
            ),
          ),
          def,
          params,
          dialect,
          false,
        );
        // Base lines tag the subject's exact end with [_subjectMarkSentinel]
        // (via [_subjectWho]); splice the marker there when the subject was
        // assumed, otherwise drop the sentinel so the output is unchanged.
        return figure.assumedSubject
            ? _spliceAssumedSubjectMarker(line)
            : _stripSubjectMark(line);
      }
    }
    // CANONICAL overrides (taxonomy v27, issue #749): three moves that include
    // grip or singleFile tokens in their FTS-indexed canonical text. These run
    // only when forCanonical is true; the display path above handles the
    // non-canonical case via _displayBaseRenderers.
    //
    // `star` uses the same renderer as display: it has no direction silencing
    // and no assumed marker. Its display-only `who` (v41, #3022) is removed
    // from the params the canonical call passes, below.
    //
    // `promenade` and `circle` are NOT un-gated from the display entry because
    // the display entry applies direction silencing and subject omission that
    // would degrade ordinary-promenade FTS (e.g. "partners promenade across"
    // would lose `who` and `where` from the search index). The canonical blocks
    // below use dedicated logic for each move.
    if (forCanonical) {
      if (def.id == 'star') {
        // Canonical mirrors the display entry for star: no display-only polish
        // exists, so the same word-order applies to both paths. Its `who`
        // (v41, #3022) is display-only, so canonical text and the search
        // index stay as they were.
        final canonicalLine = _assembleDisplayTemplate(
          _displayBaseRenderers['star']!(
            this,
            def,
            {...params}..remove('who'),
            Dialect.canonical,
            false,
            false,
          ),
        );
        return canonicalLine;
      }
      if (def.id == 'promenade') {
        // Canonical (v30 #989): unlike display, canonical NEVER silences a
        // concrete default — that is the whole point of this block (see the
        // class comment above: "who ... across" stays even at the `across`
        // default, so the FTS index reflects the stated direction). The
        // rotation `direction` follows the same rule: it is suppressed ONLY at
        // the `unspecified` sentinel (meaning "not stated" — the same
        // suppression `destination` already gets), never merely for equalling
        // its own default. This is why a plain, all-default promenade still
        // renders "partners promenade across" (turn's default is a real value,
        // not the sentinel, so it now ALSO appears: "partners promenade
        // counterclockwise across").
        //
        // singleFile drops `who` (importer artefact, no choreographic
        // content) — unchanged from v29 (#921).
        //
        // v30 (#989) re-gated the destination clause from `singleFile==true`
        // to `dir != 'across'` (see the taxonomy doc comment on
        // `promenade.destination`). A stored `destination` on a
        // `dir=='across'` figure (reachable from pre-v30 singleFile+across
        // imports) is KEPT but no longer rendered — an accepted, deliberate
        // data-shape divergence, not a migration.
        final dirRaw = params['where'];
        final dir = _displayScalar(dirRaw);
        final turnRaw = params['direction'];
        final turn = _isUnspecified(turnRaw) ? '' : _displayScalar(turnRaw);
        final destRaw = params['destination'];
        final dest =
            (dirRaw == 'across' || _isUnspecified(destRaw) || destRaw == null)
            ? ''
            : 'to ${_displayScalar(destRaw)}';
        if (params['singleFile'] == true) {
          return _collapseSpaces(
            [
              'single file promenade',
              turn,
              dir,
              dest,
            ].where((s) => s.isNotEmpty).join(' '),
          );
        }
        final whoRaw = params['who'];
        final who = _renderValue(
          'who',
          whoRaw,
          def.params['who'],
          Dialect.canonical,
          verbose,
          decimals,
          true,
        );
        return _collapseSpaces(
          [
            who,
            'promenade',
            turn,
            dir,
            dest,
          ].where((s) => s.isNotEmpty).join(' '),
        );
      }
      if (def.id == 'circle' && params['singleFile'] == true) {
        // Canonical: "single file promenade {left|right} {places} (circle,
        // {clockwise|counterclockwise})" — phrased as "promenade" to match TCB
        // source text; the parenthetical retains "circle" in the FTS index so
        // this figure is findable by "circle" searches.
        //
        // v30 (#989): `direction` now renders its raw stored value
        // (`left`/`right`) instead of being substituted to a spin word — but
        // the spin word is NOT dropped from the index: it moves into the
        // parenthetical (widened from "(circle)" to "(circle, clockwise)"),
        // preserving the TCB source's own wording ("single file promenade
        // clockwise …", `_singleFileCircleRecognizer` in
        // `callersbox_figure_dialect.dart`) as a searchable token.
        // Clockwise = left (contra convention: circling left travels
        // clockwise).
        final turnRaw = params['direction'];
        final turn = _displayScalar(turnRaw);
        final spinWord = turnRaw == 'left'
            ? 'clockwise'
            : turnRaw == 'right'
            ? 'counterclockwise'
            : turn; // tolerant-decode fallback
        final places = _ringPlaces(params['places']);
        return _collapseSpaces(
          [
            'single file promenade',
            turn,
            places,
            spinWord.isEmpty ? '(circle)' : '(circle, $spinWord)',
          ].where((s) => s.isNotEmpty).join(' '),
        );
      }
    }
    // Aliases render under their own name (a "see saw" is not shown as
    // "do si do"); dialect move substitution is still keyed canonically.
    final slots = _renderTemplateSlots(
      figure,
      def,
      params,
      dialect,
      verbose,
      decimals,
      forCanonical: forCanonical,
    );
    final template = forCanonical
        ? def.renderTemplate
        : _displayRenderTemplates[def.id] ?? def.renderTemplate;
    final String line;
    if (isEcdMove(def.id)) {
      // ECD's own wording and optional groups (ADR-006 §6.3). A side the
      // display move name's `%S` already states stays empty
      // ([_renderTemplateSlots]); its ECD words ("by the right") would say it
      // again.
      final statedSide = forCanonical
          ? null
          : _sideStatedByMoveName(figure, def, params, dialect);
      for (final name in [...slots.keys]) {
        if (name == statedSide) continue;
        final words = ecdSlotWords(
          def.id,
          name,
          params,
          forCanonical: forCanonical,
          placeOfWords: _ecdPlaceOfWords(
            def,
            params,
            dialect,
            verbose,
            decimals,
            forCanonical: forCanonical,
          ),
          endFacingWords: _ecdEndFacingWords(
            def,
            params,
            dialect,
            verbose,
            decimals,
            forCanonical: forCanonical,
          ),
        );
        if (words != null) slots[name] = words;
      }
      line = expandEcdTemplate(
        ecdTemplateFor(def.id, template, params),
        slots,
        params,
      );
    } else {
      line = _collapseSpaces(
        template.replaceAllMapped(
          _placeholder,
          (match) => slots[match[1]!] ?? '',
        ),
      );
    }
    // DISPLAY-ONLY: flag a subject the import parser DEFAULTED (the source
    // omitted it) with a non-authoritative "(assumed)" marker, so fabricated
    // choreography never reads as source-stated fact (#460). The marker is
    // spliced at the sentinel emitted next to the subject above; the search/
    // dedupe (canonical) render never emits the sentinel and stays byte-stable.
    final split = _withMirrorSplit(line, def, params, dialect, forCanonical);
    return (!forCanonical && figure.assumedSubject)
        ? _spliceAssumedSubjectMarker(split)
        : _stripSubjectMark(split);
  }

  /// The words of the selector a `placeOf` destination names ("first
  /// corners"), in [dialect]'s terms, for [ecdSlotWords]; empty for any other
  /// destination (ECD v2, #2860).
  String _ecdPlaceOfWords(
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
    bool verbose,
    bool decimals, {
    required bool forCanonical,
  }) => params['destination'] == 'placeOf'
      ? _renderValue(
          ecdDestinationOfParam,
          params[ecdDestinationOfParam],
          def.params[ecdDestinationOfParam],
          dialect,
          verbose,
          decimals,
          forCanonical,
        )
      : '';

  /// The words of the selector a [ecdEndFacingDancer] facing faces ("first
  /// corners"), in [dialect]'s terms, for [ecdSlotWords]; empty for any
  /// other facing (ECD v2, #2861).
  String _ecdEndFacingWords(
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
    bool verbose,
    bool decimals, {
    required bool forCanonical,
  }) => params['endFacing'] == ecdEndFacingDancer
      ? _renderValue(
          ecdEndFacingWhomParam,
          params[ecdEndFacingWhomParam],
          def.params[ecdEndFacingWhomParam],
          dialect,
          verbose,
          decimals,
          forCanonical,
        )
      : '';

  /// [lines], a sequence's display lines for [children], with an ECD star
  /// that ends the sequence back in place by a stated hand, after a star of
  /// the same dancers, worded as its return: "right hands across and back by
  /// the left" (ADR-006 §7.3).
  /// Display only, and only for a step with no wording override of its own:
  /// the canonical text keeps the star whole.
  List<String> _withEcdStarReturn(List<Figure> children, List<String> lines) {
    // Only a star that follows a star of the same dancers and states no
    // extent of its own, so the words leave nothing it states unsaid.
    if (children.length < 2) return lines;
    final last = children.last;
    final before = children[children.length - 2];
    final places = last.params['places'];
    if (last.move != 'ecd_star' ||
        before.move != 'ecd_star' ||
        last.wordingOverride != null ||
        last.params['destination'] != 'place' ||
        (places != null && places != ParamVocab.unspecified) ||
        !const DeepCollectionEquality().equals(
          last.params['who'] ?? const [ParamVocab.unspecified],
          before.params['who'] ?? const [ParamVocab.unspecified],
        )) {
      return lines;
    }
    final words = ecdStarReturn(last.params['hand']);
    if (words == null) return lines;
    return [...lines.take(lines.length - 1), words];
  }

  /// Whether the dancer list [who]'s token at [i] is a bare role after a
  /// head, side, end or middle dancer by role (`[headRole1s, role2s]`). It is
  /// shown as "the robins", because the ECD line reader carries the head,
  /// side, end or middle over `and` to a bare role word ("head larks and
  /// robins" is the head larks and the head robins), and the words must read
  /// back as the figure.
  static bool _afterPlacedRole(List<Object?> who, int i) =>
      i > 0 &&
      (who[i] == 'role1s' || who[i] == 'role2s') &&
      const {
        'headRole1s',
        'headRole2s',
        'sideRole1s',
        'sideRole2s',
        'endRole1s',
        'endRole2s',
        'middleRole1s',
        'middleRole2s',
      }.contains(who[i - 1]);

  /// [parts] as an English list, with a serial comma from three on: `A`,
  /// `A and B`, `A, B, and C`. Shared by a modifier's modifiers and a
  /// sequence's children. Fixed structural vocabulary, like " while ".
  static String _andList(List<String> parts) => switch (parts.length) {
    0 => '',
    1 => parts.single,
    2 => '${parts.first} and ${parts.last}',
    _ => '${parts.take(parts.length - 1).join(', ')}, and ${parts.last}',
  };

  /// The display line of a sequence: [lines], its [children]'s display
  /// renders, as an [_andList], each with its child's note after it.
  ///
  /// A step whose subject is the previous step's says it once: "ones balance
  /// and swing", not "ones balance and ones swing". Only a plain repeat is
  /// dropped — both steps state the same `who` (an assumed one keeps its
  /// marker), are taxonomy figures, and both lines begin with that subject, in
  /// either number ("neighbor balance", "neighbors dance in") — so
  /// a line the subject does not lead, or one worded by an override that does
  /// not start with it, is left whole. Display only: the canonical render
  /// joins every step in full.
  String _sequenceLine(
    List<Figure> children,
    List<String> lines,
    Dialect dialect, {
    required bool canonicalizeDiscouragedTerms,
  }) {
    final shown = <String>[];
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      if (i > 0) {
        final prefixes = _sharedSubjectPrefixes(
          children[i - 1],
          children[i],
          dialect,
        );
        final previous = lines[i - 1];
        final prefix = prefixes
            .where((p) => line.startsWith(p) && line.length > p.length)
            .firstOrNull;
        if (prefix != null && prefixes.any(previous.startsWith)) {
          line = line.substring(prefix.length);
        }
      }
      shown.add(
        _withChildNote(
          line,
          children[i],
          dialect,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        ),
      );
    }
    return _andList(shown);
  }

  /// The `"<subject> "` forms a line may open with when [previous] and [step]
  /// are both taxonomy figures that state the same subject, else none. Both
  /// numbers are offered: a subject reads singular before a move ("neighbor
  /// balance") but plural before a plural verb ("neighbors dance in"), and
  /// either step may be of either kind.
  Set<String> _sharedSubjectPrefixes(
    Figure previous,
    Figure step,
    Dialect dialect,
  ) {
    bool plain(Figure f) => !f.isCustom && !f.isContainer && !f.assumedSubject;
    if (!plain(previous) || !plain(step)) return const {};
    final who = step.params['who'];
    // An ECD `who` is a list (ADR-006 §5.2): the same list, said once.
    if (who is List && isEcdMove(step.move) && isEcdMove(previous.move)) {
      final before = previous.params['who'];
      if (before is! List ||
          !const ListEquality<Object?>().equals(who, before)) {
        return const {};
      }
      final subject = _renderValue(
        'who',
        who,
        const ParamSpec(ParamKind.dancerList, defaultValue: null),
        dialect,
        false,
        false,
        false,
      );
      return subject.isEmpty ? const {} : {'$subject '};
    }
    if (who is! String || who != previous.params['who']) return const {};
    return {
      for (final plural in [false, true])
        if (_displaySubject(who, dialect, plural: plural) case final subject
            when subject.isNotEmpty)
          '$subject ',
    };
  }

  /// [line], the display text of [child], a side of a meanwhile or a part of
  /// a modifier or sequence, with [child]'s own note after it in brackets: `robins
  /// allemande right once (1 1/2) while larks orbit`. A top-level figure's
  /// note has a line of its own on every surface, but a child has no row of
  /// its own, so without this its note would be shown nowhere outside the
  /// editor. The note is free text: its role words are shown in [dialect]
  /// and its emphasis marks are dropped: this plain line has no way to draw
  /// them, which the app's figure rows do for a top-level note. Display only:
  /// [renderCanonical] never carries a note.
  String _withChildNote(
    String line,
    Figure child,
    Dialect dialect, {
    required bool canonicalizeDiscouragedTerms,
  }) {
    final note = child.note?.trim();
    if (note == null || note.isEmpty) return line;
    final shown = parseInlineEmphasis(note)
        .map(
          (span) => canonicalizeDiscouragedTerms
              ? renderFreeTextWithCanonicalDiscouragedTerms(span.text, dialect)
              : renderFreeText(span.text, dialect),
        )
        .join();
    return '$line ($shown)';
  }

  String _renderModifierChild(
    Figure figure,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    required bool forCanonical,
    required bool canonicalizeDiscouragedTerms,
  }) {
    if (forCanonical) {
      return _render(
        figure,
        dialect,
        verbose: verbose,
        decimals: decimals,
        forCanonical: true,
      );
    }
    final override = figure.isCustom
        ? null
        : _renderWordingOverride(
            figure,
            dialect,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          );
    // As in [_renderSummary]: these branches skip [_render], so they add a
    // container's title and destination themselves.
    String titled(String line) => _withContainerTitle(
      line,
      figure,
      dialect,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    );
    String dest(String line) => _withContainerDestination(
      line,
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      forCanonical: false,
    );
    if (override != null) return titled(override);
    if (figure.isMeanwhile) {
      final children = figure.subFigures;
      if (children.isEmpty) return titled(meanwhileMove);
      final rendered = [
        _withChildNote(
          _renderGerundive(
            children.first,
            dialect,
            verbose: verbose,
            decimals: decimals,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
          children.first,
          dialect,
          canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        ),
        for (final child in children.skip(1))
          _withChildNote(
            _renderSummary(
              child,
              dialect,
              verbose: verbose,
              decimals: decimals,
              canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            ),
            child,
            dialect,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
      ];
      return titled(dest(rendered.join(' while ')));
    }
    if (figure.isSequence) {
      final children = figure.subFigures;
      if (children.isEmpty) return titled(sequenceMove);
      return titled(
        dest(
          _sequenceLine(
            children,
            [
              for (final child in children)
                _renderGerundive(
                  child,
                  dialect,
                  verbose: verbose,
                  decimals: decimals,
                  canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
                ),
            ],
            dialect,
            canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
          ),
        ),
      );
    }
    return _renderGerundive(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    );
  }

  String _renderGerundive(
    Figure figure,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    bool canonicalizeDiscouragedTerms = false,
  }) {
    final own = _ownGerundive(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    );
    if (own != null) return own;
    final rendered = _renderSummary(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
    );
    if (figure.isCustom || figure.isContainer) return rendered;
    final def = taxonomy.resolve(figure.move);
    if (def == null) return rendered;
    final ecdLine = _ecdModifierLine(
      figure,
      dialect,
      rendered,
      (keys) => _renderSummary(
        figure.copyWith(
          params: {...figure.params}..removeWhere((k, _) => keys.contains(k)),
        ),
        dialect,
        verbose: verbose,
        decimals: decimals,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      ),
    );
    if (ecdLine != null) return ecdLine;
    final displayName =
        taxonomy.aliases[figure.move]?.displayName ?? def.displayName;
    // The needle must be built from the same params the summary line was
    // rendered from — the EFFECTIVE ones. `%S` move names (`pass_by` → "pass
    // by %S shoulders") expand from the shoulder param, and with the shoulder
    // left to its default the raw-params needle expands `%S` to nothing and
    // never matches the rendered line.
    final renderedName = _renderMoveName(
      def.id,
      displayName,
      taxonomy.effectiveParams(figure),
      dialect,
      false,
      figure.move,
    );
    final hasDialectMoveSubstitution = dialect.moves.containsKey(
      _listedAsMove(figure.move) ? figure.move : def.id,
    );
    final isTakeOnly =
        def.id == 'give_and_take' && figure.params['give'] == false;
    // A two-person petronella (contra v41) reads "ones doing a two-person
    // petronella", so the word before the name goes with it.
    final twoPerson =
        def.id == 'petronella' &&
        figure.params[petronellaTwoPersonParam] == true;
    final mirrored = readsAsMirror(def.id, taxonomy.effectiveParams(figure));
    final sourceName = isTakeOnly
        ? 'take'
        : twoPerson
        ? 'two-person $renderedName'
        // A mirror arm turn's line names no move: `ecdTemplateFor` says
        // "mirror arm" ("neighbor mirror arm"), under a dialect's wording too.
        : mirrored &&
              def.id == 'ecd_arm_turn' &&
              !rendered.contains(renderedName)
        ? '$mirrorSide arm'
        : renderedName;
    if (sourceName.isEmpty || !rendered.contains(sourceName)) {
      return _gerundiveRenderedFallback(figure.move, rendered);
    }
    return _gerundiveStayPut(
      figure,
      def,
      rendered.replaceFirst(
        sourceName,
        isTakeOnly
            ? 'taking'
            : twoPerson
            ? 'doing a $sourceName'
            // A mirror figure (taxonomy v41, #2829): the fixed gerunds below
            // replace the whole name and would drop the word "mirror", and a
            // dialect name's first word is now "mirror" itself. An English
            // one gets here when [_ecdModifierLine] does not word it: under
            // a dialect's wording for the movement (the name then takes the
            // movement's rule, "turning by mirror hands"), or under a
            // dialect's own name its rule does not know ("turning mirror
            // wheel"). Never contra's "doing a" (the maintainer's ruling of
            // 13 December 2026); a siding, named as a gerund already, reads
            // as named ("ones lead, neighbor swirly mirror side").
            : mirrored
            ? (isEcdMove(def.id)
                  ? _ecdModifierWordings[def.id]?.call(sourceName) ??
                        (def.id == 'ecd_siding'
                            ? sourceName
                            : 'turning $sourceName')
                  : 'doing a $sourceName')
            : hasDialectMoveSubstitution
            ? _gerundiveDialectMoveName(renderedName)
            : _gerundiveMoveName(figure.move, def.id, renderedName),
      ),
    );
  }

  /// [figure] as the caller worded it for a modifier's child (#2996), or null
  /// when they did not, or when that wording can't be used here: the app's own
  /// reading is shown then, so a bad one never blanks a line.
  ///
  /// It is [dialect]'s gerundive wording for the move ([gerundWordingKey]) or,
  /// for a figure of the user's own, the dialect's, else the figure's
  /// ([UserFigureDefinition.gerundTemplate]). It replaces the whole text, so
  /// nothing a summary adds follows it. A figure with a wording of its own in
  /// the dance keeps that.
  String? _ownGerundive(
    Figure figure,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    required bool canonicalizeDiscouragedTerms,
  }) {
    if (figure.isContainer) return null;
    final String wording;
    if (figure.isCustom) {
      final use = userFigureUseOf(figure);
      final definition = use == null ? null : userFigures[use.id]?.definition;
      if (definition == null) return null;
      final given = userFigureGerund(dialect, use!.id, definition);
      if (given == null) return null;
      return _renderUserFigure(
        figure,
        dialect,
        verbose: verbose,
        decimals: decimals,
        forCanonical: false,
        canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
        givenWording: given,
      );
    } else {
      final target = taxonomy.resolve(figure.move)?.id;
      if (target == null) return null;
      // As for a plain wording, an alias with its own dialect name takes only
      // its own.
      final moveId = _listedAsMove(figure.move) ? figure.move : target;
      final given = dialect.moveWordings[gerundWordingKey(moveId)];
      if (!_isUsableMoveWording(given) ||
          !_wordingFitsMove(moveId, given!) ||
          !_wordingFitsParams(
            moveId,
            taxonomy.effectiveParams(figure),
            given,
          ) ||
          _renderWordingOverride(
                figure,
                dialect,
                canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
              ) !=
              null) {
        return null;
      }
      wording = given;
    }
    var setAside = false;
    final line = _render(
      figure,
      dialect,
      verbose: verbose,
      decimals: decimals,
      canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
      onWordingSetAside: () => setAside = true,
      givenWording: wording,
    );
    return setAside || line.trim().isEmpty ? null : line;
  }

  /// How an English movement whose name is not a verb reads as a
  /// modifier's child (#2945, the maintainer's rulings of 13 December 2026):
  /// "ones lead up, turning single", not "turn singling". Returns null for a
  /// movement [_ecdModifierWordings] does not list, for a figure the dialect
  /// words itself (a wording of the dialect's for the move, or the figure's
  /// own override), and for one whose line is not as its rule expects: those
  /// take the general rule, as before. A mirror figure takes its movement's
  /// rule too, not contra's "doing a" (the maintainer's ruling of 13
  /// December 2026): "turning mirror shoulder round".
  ///
  /// [without] renders the figure with the named params unstated. The rule
  /// works on the movement's own words, the line without its dancers (and a
  /// forward and back's formation), and keeps those before them: "twos
  /// turning right hands across", "lines of three going up a double and
  /// back".
  String? _ecdModifierLine(
    Figure figure,
    Dialect dialect,
    String rendered,
    String Function(Set<String> keys) without,
  ) {
    final rule = _ecdModifierWordings[figure.move];
    if (rule == null) return null;
    if (figure.wordingOverride != null ||
        _resolvedMoveWording(figure, dialect) != null) {
      return null;
    }
    final keys = _ecdModifierLeadParams[figure.move] ?? const {'who'};
    var prefix = '';
    var words = rendered;
    if (keys.any(figure.params.containsKey)) {
      final bare = without(keys);
      if (bare.isNotEmpty && bare != rendered && rendered.endsWith(' $bare')) {
        prefix = rendered
            .substring(0, rendered.length - bare.length)
            // A star's dancers end with a comma ("twos, left hands across"),
            // and a hey's or a right and left through's with their own verb
            // ("ones dance a right and left through"). The modifier's words
            // bring their own: "ones with a right and left through".
            .replaceFirst(_ecdLeadTail, ' ');
        words = bare;
      }
    }
    final worded = rule(words);
    return worded == null ? null : '$prefix$worded';
  }

  /// What closes the dancers' words before a movement's own, when the
  /// modifier wording replaces it ([_ecdModifierLine]).
  static final RegExp _ecdLeadTail = RegExp(r'(?:,| dance(?: a)?) $');

  /// The params [_ecdModifierLine] keeps before a movement's modifier
  /// wording, where not only `who`.
  static const Map<String, Set<String>> _ecdModifierLeadParams = {
    'ecd_forward_and_back': {'who', 'formation'},
  };

  /// The English movements [_ecdModifierLine] words, by move ID. Each takes
  /// the movement's own words (its display line without the dancers) and
  /// gives them as a modifier's child reads, or null when they are not as the
  /// rule expects. The movements whose name only changes to its -ing form
  /// are in [_explicitGerundives] instead; a test checks that every English
  /// movement is in one table or the other. A circle and a siding are in
  /// both: the rule here words only a stated step or a mirror, and gives
  /// null otherwise, so the -ing form there reads.
  static final Map<String, String? Function(String)> _ecdModifierWordings = {
    // -ing on each verb of the name.
    'ecd_honor': (w) =>
        _replaceWords(w, _stepAndHonor, (_) => 'stepping and honoring'),
    // Its line names no turn: "arm right" reads "arming right". A mirror
    // one, "mirror arm", reads as a mirror hand turn does.
    'ecd_arm_turn': (w) =>
        _replaceWords(w, _mirrorArm, (_) => 'turning by mirror arms') ??
        _replaceWords(w, _armWord, (_) => 'arming'),
    // "turning by the right hand", "turning by mirror hands".
    'ecd_hand_turn': (w) =>
        _replaceWords(w, _mirrorHandTurn, (_) => 'turning by mirror hands') ??
        _replaceWords(
          w,
          _handTurn,
          (m) => 'turning by the ${m[1] == null ? '' : '${m[1]} '}hand',
        ),
    // A siding is named as a gerund already ([_explicitGerundives]); a
    // mirror one says its shoulders after it, as a mirror hand turn says its
    // hands: "straight siding by mirror shoulders".
    'ecd_siding': (w) => _replaceWords(
      w,
      _mirrorSiding,
      (m) => m[0]!.replaceFirst('mirror siding', 'siding by mirror shoulders'),
    ),
    // A stated step replaces "circle" in its line (§7.3): "slip left" reads
    // "slipping left". A circle with no step is in [_explicitGerundives].
    'ecd_circle': (w) =>
        _replaceWords(w, _circleStep, (m) => '${m[1] ?? ''}${m[2]}ping'),
    // A balance before it, or after it, takes the -ing too.
    'ecd_box_the_gnat': (w) => _replaceWords(
      w,
      _boxTheGnat,
      (m) => '${m[1] == null ? '' : 'balancing and '}boxing the gnat',
    ),
    'ecd_swat_the_flea': (w) => _replaceWords(
      w,
      _swatTheFlea,
      (m) => '${m[1] == null ? '' : 'balancing and '}swatting the flea',
    ),
    'ecd_form_short_wave': (w) => _formingWaves(w, 'short'),
    'ecd_form_long_wave': (w) => _formingWaves(w, 'long'),
    // A verb before the movement's own words.
    'ecd_shoulder_round': (w) => 'turning $w',
    'ecd_star': (w) => 'turning $w',
    'ecd_contra_corners': (w) => 'turning $w',
    'ecd_forward_and_back': (w) => 'going $w',
    // "with a" before a named figure ([ecdArticledFigures], which the line
    // reader skips an article before). The chevron has its own wording below.
    for (final id in ecdArticledFigures)
      if (id != 'chevron') 'ecd_$id': (w) => _withFigure(w, article: true),
    'ecd_rights_and_lefts': (w) => _withFigure(w, article: false),
    // The ruling is "with a chevron": the explanation after the colon, which
    // the movement's own line gives, is left out.
    'ecd_chevron': (w) {
      final colon = w.indexOf(':');
      if (colon <= 0) return null;
      return 'with a ${w.substring(0, colon)}';
    },
  };

  static final RegExp _stepAndHonor = RegExp(r'\bstep and honor\b');
  static final RegExp _armWord = RegExp(r'^arm\b');
  static final RegExp _mirrorArm = RegExp(r'^mirror arm(?: turn)?\b');
  static final RegExp _mirrorHandTurn = RegExp(r'^mirror hand turn\b');
  // A siding's style may come first ("straight mirror siding"); nothing
  // else, so a destination's own words are left alone.
  static final RegExp _mirrorSiding = RegExp(r'^(?:\S+ )?mirror siding\b');
  static final RegExp _circleStep = RegExp(r'^(single file )?(slip|skip)\b');
  static final RegExp _handTurn = RegExp(r'^(?:(\S+)-)?hand turn\b');
  static final RegExp _boxTheGnat = RegExp(r'^(balance and )?box the gnat\b');
  static final RegExp _swatTheFlea = RegExp(r'^(balance and )?swat the flea\b');
  static final RegExp _andBalance = RegExp(r'\band balance\b');
  static final RegExp _changesOf = RegExp(r'^\S+ (?:slow )?changes of ');
  static final RegExp _vowelStart = RegExp(r'^[aeiou]');

  /// The English movement IDs that have a modifier wording of their own,
  /// in either table. A test checks that it holds every English movement.
  @visibleForTesting
  static Set<String> get ecdModifierWordingIds => {
    ..._explicitGerundives.keys.where((id) => id.startsWith('ecd_')),
    ..._ecdModifierWordings.keys,
  };

  static String? _replaceWords(
    String words,
    RegExp pattern,
    String Function(Match) replace,
  ) => pattern.hasMatch(words)
      ? words.replaceFirstMapped(pattern, replace)
      : null;

  /// "forming short waves", with a balance after it "and balancing".
  static String? _formingWaves(String words, String kind) {
    final name = 'form $kind waves';
    if (!words.contains(name)) return null;
    return words
        .replaceFirst(name, 'forming $kind waves')
        .replaceFirst(_andBalance, 'and balancing');
  }

  /// "with" before a named figure, and "a" too unless its words already open
  /// with an article or a count of changes ("3 changes of a circular hey", "3
  /// slow changes of a circular hey").
  static String _withFigure(String words, {required bool article}) {
    if (!article ||
        words.startsWith('a ') ||
        words.startsWith('an ') ||
        _changesOf.hasMatch(words)) {
      return 'with $words';
    }
    return 'with ${_vowelStart.hasMatch(words) ? 'an' : 'a'} $words';
  }

  /// A roll away without a half sashay ends its display line with the
  /// guiding dancer's clause, ", larks stay put" (taxonomy v41, #2736); as a
  /// modifier it reads ", larks staying put", as the move name reads "rolling
  /// away". Only a line that ends with that clause changes, and never a
  /// figure's own wording override, which is left as written.
  String _gerundiveStayPut(Figure figure, MoveDef def, String line) {
    if (def.id != 'roll_away' ||
        figure.wordingOverride != null ||
        taxonomy.effectiveParams(figure)['halfSashay'] != false ||
        !line.endsWith(_stayPutSuffix)) {
      return line;
    }
    return '${line.substring(0, line.length - _stayPutSuffix.length)}'
        ' staying put';
  }

  static const String _stayPutSuffix = ' stay put';

  String _gerundiveDialectMoveName(String renderedName) {
    final words = renderedName.split(' ');
    if (words.isEmpty) return renderedName;
    final first = words.removeAt(0);
    final stem = first.endsWith('e') && !first.endsWith('ee')
        ? first.substring(0, first.length - 1)
        : first;
    words.insert(0, '${stem}ing');
    return words.join(' ');
  }

  // Display names are not necessarily verb phrases: several taxonomy moves
  // are named after a figure, formation, or destination. Keep those forms
  // explicit instead of attaching `-ing` to an arbitrary final token.
  static const Map<String, String> _explicitGerundives = {
    'arch_and_dive': 'arching and diving',
    'balance_the_ring': 'balancing the ring',
    'box_the_gnat': 'boxing the gnat',
    'box_circulate': 'circulating the box',
    'butterfly_whirl': 'doing a butterfly whirl',
    'california_twirl': 'doing a California twirl',
    'circular_hey': 'doing a circular hey',
    'contra_corners': 'doing contra corners',
    'cross_trails': 'crossing trails',
    'dolphin_hey': 'doing a dolphin hey',
    'down_the_hall': 'going down the hall',
    'do_si_do': 'doing-si-do',
    'fall_back': 'falling back',
    'facing_star': 'doing a facing star',
    'figure_8': 'doing a figure 8',
    'form_a_long_wave': 'forming a long wave',
    'form_long_waves': 'forming long waves',
    'form_short_waves': 'forming short waves',
    'give_and_take': 'giving and taking',
    'hey': 'doing a hey',
    'hey_for_three': 'doing a hey for three',
    'lead_up_the_center': 'leading up the center',
    'long_lines': 'forming long lines',
    'grand_chain': 'doing a grand chain',
    'forward_and_back': 'going forward and back',
    'sq_forward_and_back': 'going forward and back',
    'mad_robin': 'doing a mad robin',
    'pass_through': 'passing through',
    'pass_the_ocean': 'passing the ocean',
    'pass_by': 'passing by',
    'petronella': 'doing a petronella',
    'poussette': 'doing a poussette',
    'revolving_door': 'doing a revolving door',
    'roll_away': 'rolling away',
    'right_left_through': 'passing right left through',
    'rory_o_more': "doing a Rory O'More",
    'set': 'setting',
    'slide': 'sliding',
    // Reached only when a custom wording puts `{move}` whole in the line;
    // the default line is handled by [_gerundiveRenderedFallback].
    'slide_along_set': 'sliding along the set',
    'slice': 'taking',
    'square_through': 'squaring through',
    'star_promenade': 'doing a star promenade',
    'star_through': 'starring through',
    'stand_still': 'standing still',
    'star': 'starring',
    'starburst': 'doing a starburst',
    'turn_single': 'turning single',
    'turn_alone': 'turning alone',
    'trade_the_wave': 'trading the wave',
    'turn_as_couples': 'turning as couples',
    'up_the_hall': 'going up the hall',
    'pull_by': 'pulling by',
    // Aliases must retain their authored wording rather than inheriting the
    // resolved target's gerund (for example, see_saw -> do_si_do).
    'meltdown_swing': 'doing a meltdown swing',
    'pull_by_dancers': 'pulling by',
    'pull_by_direction': 'pulling by',
    'see_saw': 'seesawing',
    'swat_the_flea': 'swatting the flea',
    // English movements (ADR-006). `bend_line` and `siding` are named as
    // gerunds already, so they read as named ("up a double and back,
    // bending the line", not "bending the lining"); `set` and `clap`
    // double their last consonant.
    'ecd_bend_line': 'bending the line',
    'ecd_siding': 'siding',
    'ecd_set': 'setting',
    'ecd_clap': 'clapping',
    // The rest of English (#2945, the maintainer's rulings of 13 December
    // 2026). Movements worded otherwise are in [_ecdModifierWordings], and
    // a test checks that no English movement is left to the general rule.
    'ecd_set_and_link': 'setting and linking',
    'ecd_turn_single': 'turning single',
    'ecd_turn_alone': 'turning alone',
    'ecd_two_hand_turn': 'two-hand turning',
    'ecd_swing': 'swinging',
    'ecd_gate': 'gating',
    'ecd_hand_cast': 'hand casting',
    'ecd_orbit': 'orbiting',
    'ecd_balance': 'balancing',
    'ecd_balance_ring': 'balancing the ring',
    'ecd_circle': 'circling',
    'ecd_chain': 'chaining',
    'ecd_tandem_reel': 'tandem reeling',
    'ecd_cross': 'crossing',
    'ecd_fall_back': 'falling back',
    'ecd_pass_through': 'passing through',
    'ecd_promenade': 'promenading',
    'ecd_poussette': 'poussetting',
    'ecd_arch': 'arching',
    'ecd_rollaway': 'rolling away',
    'ecd_change_places': 'changing places',
    'ecd_pull_by': 'pulling by',
    'ecd_lead': 'leading',
    'ecd_cast': 'casting',
    'ecd_galop': 'galoping',
    'ecd_spiral': 'spiraling',
    'ecd_face': 'facing',
    // Not ruled on with the rest: the author's calls, on the same pattern.
    'ecd_turn_as_couples': 'turning as a couple',
  };

  String _gerundiveMoveName(
    String moveId,
    String resolvedMoveId,
    String displayName,
  ) {
    final explicit = _explicitGerundives[moveId];
    if (explicit != null) return explicit;
    // Keep the resolved id in the signature so callers cannot accidentally
    // discard alias identity when selecting a future target-specific mapping.
    final resolvedExplicit = _explicitGerundives[resolvedMoveId];
    if (resolvedExplicit != null) return resolvedExplicit;
    final words = displayName.split(' ');
    if (words.isEmpty) return displayName;
    final last = words.removeLast();
    final stem = last.endsWith('e') && !last.endsWith('ee')
        ? last.substring(0, last.length - 1)
        : last;
    words.add('${stem}ing');
    return words.join(' ');
  }

  static final RegExp _forwardWord = RegExp(r'\bforward\b');

  String _gerundiveRenderedFallback(String moveId, String rendered) {
    // Its display line spells the name around the side ("slide left along
    // set"), so the name is not found whole and only the verb changes.
    if (moveId == 'slide_along_set') {
      return rendered.replaceFirst(RegExp(r'\bslide\b'), 'sliding');
    }
    // Its display line reads "forward & back", or "forward" alone, not its
    // name "forward and back"; the direction takes the verb.
    if (moveId == 'forward_and_back' || moveId == 'sq_forward_and_back') {
      return rendered.replaceFirst(_forwardWord, 'going forward');
    }
    if (moveId != 'zig_zag') return rendered;
    // A veer (half a place, #2919) has no zig or zag: "veering left with
    // partner".
    if (rendered.startsWith(_veerWord)) {
      return rendered.replaceFirst(_veerWord, 'veering');
    }
    // Every zig and zag takes the verb, the last after "and" and any before it
    // after a comma (v41, #2705): "zigging left, zagging right and zigging
    // left". Two words, every line before v41, read "zigging left and zagging
    // right" as they always have.
    final count = _zigZagWord.allMatches(rendered).length;
    var index = 0;
    return rendered.replaceAllMapped(_zigZagWord, (match) {
      final i = index++;
      final gerund = '${match[2]}ging';
      if (i == 0) return '${match[1]}$gerund';
      return i == count - 1 ? ' and $gerund' : ', $gerund';
    });
  }

  /// A zig or zag word of the zig-zag's display line, with the space before
  /// it (group 1) and the word (group 2).
  static final RegExp _zigZagWord = RegExp(r'(\s*)\b(zig|zag)\b');

  /// The verb that starts a veer's display line (#2919).
  static final RegExp _veerWord = RegExp(r'^veer\b');

  Map<String, String> _renderTemplateSlots(
    Figure figure,
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
    bool verbose,
    bool decimals, {
    required bool forCanonical,
    bool includeSilencedDefaults = false,
    bool forceAll = false,
  }) {
    final alias = taxonomy.aliases[figure.move];
    final displayName = alias?.displayName ?? def.displayName;
    // Params pinned by an alias are baked into its display name, so they must
    // not be rendered a second time as a template token. The v34 pull-by
    // aliases are the exception, and DISPLAY-ONLY: their pins (`who:
    // neighbors`, `where: along`) only keep a not-yet-normalised figure
    // VALID, and their display name is the bare "pull by", so blanking the
    // slot would make the un-normalised figure display differently from its
    // normalised form (`neighbor pull by right` vs `pull by right`). Skip the
    // pin for any move id normalisation would rewrite, but only on the
    // display path: `renderCanonical` must keep blanking the pin so a
    // pre-0.4.0 row's canonical text stays byte-identical to what it always
    // was (`pull by right`), not the fresh-import derivation of the same
    // params: applying this exception on both paths would change
    // renderCanonical for existing rows without a versioned index rebuild.
    final isUnnormalisedLegacyAlias =
        Taxonomy.normalizeV35MoveId(figure.move) != figure.move;
    final pinned = !forCanonical && isUnnormalisedLegacyAlias
        ? const <String, Object?>{}
        : alias?.pinnedParams ?? const <String, Object?>{};
    // Only the default line drops it: a dialect wording (which passes
    // [includeSilencedDefaults]) that writes the slot out keeps it as written.
    final statedSide = forCanonical || includeSilencedDefaults
        ? null
        : _sideStatedByMoveName(figure, def, params, dialect);
    final slots = <String, String>{};
    for (final match in _placeholder.allMatches(def.renderTemplate)) {
      final name = match[1]!;
      if (slots.containsKey(name)) continue;
      if (name == 'move') {
        slots[name] = _renderMoveName(
          def.id,
          displayName,
          params,
          dialect,
          forCanonical,
          figure.move,
        );
        continue;
      }
      if (!forceAll && pinned.containsKey(name)) {
        slots[name] = '';
        continue;
      }
      // The display move name already states this side (`%S`).
      if (!forCanonical && !forceAll && name == statedSide) {
        slots[name] = '';
        continue;
      }
      // `chain.hand` (#976): silenced on BOTH paths — not display-only, unlike
      // every other entry in this loop — when it equals the side [who]
      // already implies (`chainHandForWho`). A stated hand that CONTRADICTS
      // the role reading still renders, hyphenated (`left-hand`/`right-hand`,
      // matching ContraDB's `shand + "-hand"`). This cannot go through
      // `_isDisplaySilenced`/`_silencedDefaultParams`: that mechanism compares
      // against a fixed per-move value (the spec default or a literal), not a
      // sibling param, and `chain`'s one slot there already holds `where`.
      // See the taxonomy's v28 note for why
      // silencing canonical text too is the deliberate exception here.
      if (def.id == 'chain' && name == 'hand') {
        final rawHand = params[name];
        if (rawHand is! String || rawHand == ParamVocab.unspecified) {
          slots[name] = '';
          continue;
        }
        final who = params['who'];
        final impliedHand = who is String ? chainHandForWho(who) : null;
        // `forceAll` (a `{!hand}` slot in a custom wording) shows the stored
        // hand even when the role already implies it.
        slots[name] = !forceAll && rawHand == impliedHand
            ? ''
            : '$rawHand-hand';
        continue;
      }
      // A contra corners' fraction (v41, #2847), on BOTH paths, like
      // `chain.hand` above: half reads `halfway` after the move ("ones contra
      // corners halfway"); full, the default and the only amount before v41,
      // reads as nothing, so every full contra corners keeps the canonical
      // text it always had and needs no index rebuild. `{!fraction}` in a
      // custom wording shows nothing on a full one either: there is no word
      // to show that the plain line does not already mean.
      if (def.id == 'contra_corners' && name == contraCornersFractionParam) {
        slots[name] = params[name] == 'half' ? 'halfway' : '';
        continue;
      }
      // A mirror figure's side (v41, #2829; ECD's mirror moves in ECD v2)
      // reads as "mirror" before the move name ([_renderMoveName]), on every
      // path, so its slot is empty.
      if (name == mirrorSideParamOf(def.id) && params[name] == mirrorSide) {
        slots[name] = '';
        continue;
      }
      // Display-only omission of a param whose value equals its silenced
      // default (direction/facing) or the move's default subject.
      if (!forCanonical &&
          !includeSilencedDefaults &&
          _isDisplaySilenced(def, name, params[name])) {
        slots[name] = '';
        continue;
      }
      // A balance's shape (contra v41, ECD v2; #2809) reads as a phrase, and
      // a `custom` one as its own words.
      if (name == balanceFormationParam &&
          (def.id == 'balance' || def.id == 'ecd_balance')) {
        slots[name] = _balanceShapeWords(params, dialect);
        continue;
      }
      // A `custom` formation reads its sibling words (#2808).
      if (name == 'formation' &&
          params[name] == forwardAndBackCustomFormation &&
          def.params.containsKey(forwardAndBackFormationTextParam)) {
        slots[name] = _customFormationWords(params, dialect);
        continue;
      }
      // A fraction reads its sibling amount while it is `other` (#2120).
      final value = def.params[name]?.kind == ParamKind.fraction
          ? _renderFraction(
              name,
              params,
              def.params[name],
              dialect,
              verbose,
              decimals,
              forCanonical: forCanonical,
            )
          : _renderValue(
              name,
              params[name],
              def.params[name],
              dialect,
              verbose,
              decimals,
              forCanonical,
            );
      // DISPLAY-ONLY: tag the exact end of the primary subject token as it is
      // emitted, so an assumed marker can be spliced at the subject's true
      // position rather than by searching the finished line (which misfires
      // when a move name or dialect substitution repeats the subject word).
      // The sentinel is stripped again below unless the subject was defaulted.
      if (!forCanonical && name == 'who' && value.isNotEmpty) {
        slots[name] =
            '${value.replaceAll(_subjectMarkSentinel, '')}'
            '$_subjectMarkSentinel';
        continue;
      }
      slots[name] = value;
    }
    return slots;
  }

  /// Whether [template] is a well-formed STORED wording template
  /// ([parseStoredWording]): its brackets and braces close, each brace holds a
  /// slot name or a condition marker, and each condition reads. Whether its
  /// conditions fit a move or figure is checked where that is known
  /// ([wordingConditionsFit]).
  static bool isValidMoveWordingTemplate(String template) {
    final trimmed = template.trim();
    if (trimmed.isEmpty || trimmed.length > kMaxMoveWordingLength) {
      return false;
    }
    return parseStoredWording(trimmed) != null;
  }

  static bool _isUsableMoveWording(String? wording) =>
      wording != null && isValidMoveWordingTemplate(wording);

  /// Whether [wording], a well-formed stored template for [moveId], tests
  /// only what the move has, as each test allows.
  bool _wordingFitsMove(String moveId, String wording) {
    final def = taxonomy.resolve(moveId);
    final nodes = parseStoredWording(wording);
    if (def == null || nodes == null) return false;
    return wordingConditionsFit(nodes, _moveWordingSubjects(def));
  }

  static final Expando<Map<String, ParamSpec?>> _moveSubjectsMemo = Expando();

  /// What a wording template for [def] may test, with each name's spec: the
  /// move's parameters, and every other slot its templates offer (such as a
  /// long wave's `subject`), which is only text. Memoized per move.
  Map<String, ParamSpec?> _moveWordingSubjects(MoveDef def) =>
      _moveSubjectsMemo[def] ??= {
        ...def.params,
        for (final slot in {
          ...moveWordingSlots(def.id),
          for (final branch in moveWordingBranchIds(def.id))
            ...moveWordingBranchSlots(def.id, branch),
        })
          if (!def.params.containsKey(slot)) slot: null,
      };

  static const Map<String, Map<String, Set<String>>> _moveWordingBranchSlots = {
    'form_a_long_wave': {
      'inOnly': {'subject', 'balance'},
      'outOnly': {'other', 'balance'},
      'inAndOut': {'other', 'subject', 'balance'},
      'neither': {'subject', 'move', 'balance'},
    },
    'promenade': {
      'ordinary': {'who', 'move', 'direction', 'where', 'destination'},
      'singleFile': {'prefix', 'move', 'direction', 'where', 'destination'},
    },
  };

  static const Map<String, String> _moveWordingDefaultBranches = {
    'form_a_long_wave': 'inOnly',
    'promenade': 'ordinary',
  };

  /// The dialect's wording for [figure], or null when it has none that
  /// applies. One still as the editor started it is none
  /// ([isStartingMoveWording]).
  String? _resolvedMoveWording(
    Figure figure,
    Dialect dialect, [
    String? canonicalMoveId,
    Map<String, Object?>? effectiveParams,
  ]) {
    final moveId = canonicalMoveId ?? taxonomy.resolve(figure.move)?.id;
    if (moveId == null) return null;
    // An alias with its own dialect name ([MoveAlias.listedAsMove])
    // takes only the dialect's wording for itself, never its target's.
    if (_listedAsMove(figure.move)) {
      final aliasWording = dialect.moveWordings[figure.move];
      return _isUsableMoveWording(aliasWording) &&
              _wordingFitsMove(figure.move, aliasWording!) &&
              !isStartingMoveWording(figure.move, aliasWording)
          ? aliasWording
          : null;
    }
    final params = effectiveParams ?? taxonomy.effectiveParams(figure);
    final branch = _moveWordingBranch(moveId, params);
    if (branch != null) {
      final branchWording = dialect.moveWordingBranches[moveId]?[branch];
      if (_isCompleteBranchWording(moveId, branch, branchWording) &&
          _wordingFitsMove(moveId, branchWording!)) {
        // One still as the editor started it says what the default line does.
        return branchWording;
      }
      if (branch != _moveWordingDefaultBranches[moveId]) return null;
    }
    final legacy = dialect.moveWordings[moveId];
    if (!_isUsableMoveWording(legacy) || !_wordingFitsMove(moveId, legacy!)) {
      return null;
    }
    if (isStartingMoveWording(moveId, legacy)) return null;
    return _wordingFitsParams(moveId, params, legacy) ? legacy : null;
  }

  /// Whether [wording], for the whole move [moveId], can describe a figure
  /// with these [params].
  static bool _wordingFitsParams(
    String moveId,
    Map<String, Object?> params,
    String wording,
  ) {
    // A roll away without a half sashay (taxonomy v41, #2736) is a different
    // figure from the one a wording saved before v41 was written for: one
    // that does not say who stays put would show the line as a plain roll
    // away, so the default line, which does, is shown instead.
    if (moveId == 'roll_away' &&
        params['halfSashay'] == false &&
        !_wordingSlotNames(wording).contains('stayPut')) {
      return false;
    }
    // A veer, half a zig zag (#2919), is one slide and no zag, which no zig
    // zag wording describes: every one says "zig … zag …". The default line,
    // "veer left with partner", is shown instead (the agent's call, as for the
    // roll away above; rejected: a wording branch of its own, which a dialect
    // would have to write before a veer read right).
    if (moveId == 'zig_zag' && params['places'] == halfPlaceValue) {
      return false;
    }
    // A loop, a cast of 0 places (v41), comes back to its own place, which a
    // cast wording written for a cast that travels does not say: it would
    // show "back" or "0 places". The default line, "role1s cast right", is
    // shown instead (the agent's call, as for the veer above).
    if (moveId == 'cast' && params['places'] == 0) return false;
    return true;
  }

  static bool _isCompleteBranchWording(
    String moveId,
    String branch,
    String? wording,
  ) {
    if (!_isUsableMoveWording(wording)) return false;
    final required = _moveWordingBranchSlots[moveId]?[branch];
    if (required == null) return false;
    final used = _wordingSlotNames(wording!);
    return required.every(used.contains);
  }

  static String? _moveWordingBranch(
    String moveId,
    Map<String, Object?> params,
  ) {
    switch (moveId) {
      case 'form_a_long_wave':
        final inFlag = params['in'] == true;
        final outFlag = params['out'] == true;
        if (inFlag && outFlag) return 'inAndOut';
        if (outFlag) return 'outOnly';
        if (inFlag) return 'inOnly';
        return 'neither';
      case 'promenade':
        return params['singleFile'] == true ? 'singleFile' : 'ordinary';
      default:
        return null;
    }
  }

  /// What a wording template for [moveId] may test in [dialect], and the
  /// words each value is written with there: the move's parameters and the
  /// other slots its templates offer ([_moveWordingSubjects]). Empty for a
  /// move this taxonomy does not know.
  WordingVocabulary moveWordingVocabulary(String moveId, Dialect dialect) {
    final def = taxonomy.resolve(moveId);
    if (def == null) return WordingVocabulary(const []);
    // An alias listed as a move (`long_lines`) words its pinned params into
    // its name, so they are neither slots nor conditions of its wordings.
    final pinned = _listedAsMove(moveId)
        ? taxonomy.aliases[moveId]!.pinnedParams
        : const <String, Object?>{};
    return WordingVocabulary([
      for (final MapEntry(key: name, value: spec) in _moveWordingSubjects(
        def,
      ).entries)
        if (!pinned.containsKey(name))
          WordingName(
            name,
            spec,
            spec == null ? const [] : _wordingValueWords(name, spec, dialect),
          ),
    ]);
  }

  /// What a wording template for the figure of your own [definition] may
  /// test in [dialect] ([UserFigureDefinition.wordingSubjects]), with each
  /// value's words: a choice by its label, shown in [dialect] as stored
  /// labels are, and every other kind as a built-in figure's is.
  WordingVocabulary userFigureWordingVocabulary(
    UserFigureDefinition definition,
    Dialect dialect,
  ) => WordingVocabulary([
    for (final MapEntry(key: name, value: spec)
        in definition.wordingSubjects.entries)
      WordingName(name, spec, switch (spec?.kind) {
        null => const [],
        ParamKind.choice => _distinctValueWords([
          for (final choice
              in definition.param(name)?.choices ?? const <UserFigureChoice>[])
            WordingValueWords(
              choice.id,
              renderFreeText(choice.label, dialect).trim(),
            ),
        ]),
        _ => _wordingValueWords('value', spec!, dialect),
      }),
  ]);

  /// The words of each value of [spec] in [dialect], for a condition: the
  /// word a value is shown with first, then others it may be typed as. A
  /// number has none but a rotation's `once` and `twice`.
  List<WordingValueWords> _wordingValueWords(
    String name,
    ParamSpec spec,
    Dialect dialect,
  ) {
    final List<String> domain;
    switch (spec.kind) {
      case ParamKind.rotation:
        return const [
          WordingValueWords(1, 'once'),
          WordingValueWords(2, 'twice'),
        ];
      case ParamKind.places ||
          ParamKind.number ||
          ParamKind.beats ||
          ParamKind.text:
      case ParamKind.flag:
        return const [];
      // A list of dancers (ECD's `who`) has no single word a condition could
      // test; per-form wording conditions are ADR-006's W4.
      case ParamKind.dancerList:
        return const [];
      case ParamKind.dancerSet || ParamKind.dancerPair:
        domain = spec.choices ?? ParamVocab.dancerSets;
      case ParamKind.handedness || ParamKind.shoulder:
        domain = spec.choices ?? ParamVocab.sides;
      case ParamKind.spinDirection:
        domain = spec.choices ?? ParamVocab.spins;
      case ParamKind.fraction:
        domain = spec.choices ?? ParamVocab.fractions;
      case ParamKind.direction:
        domain = spec.choices ?? ParamVocab.directions;
      case ParamKind.choice:
        domain = spec.choices ?? const [];
    }
    final dancers =
        spec.kind == ParamKind.dancerSet || spec.kind == ParamKind.dancerPair;
    return _distinctValueWords([
      for (final token in domain)
        if (token != ParamVocab.unspecified)
          if (dancers)
            _dancerValueWords(token, dialect)
          else
            WordingValueWords(token, choiceWords(token, dialect), [
              _humanize(token),
              _renderValue(name, token, spec, dialect, false, false, false),
            ]),
    ]);
  }

  /// A dancer token's words: its role term (plural, then singular), its
  /// single-dancer term ("first Lark"), or its dialect substitution, then
  /// its plain name and singular subject ("neighbors", "neighbor").
  WordingValueWords _dancerValueWords(String token, Dialect dialect) {
    if (token == 'role1s' || token == 'role2s') {
      final term = dialect.roles[token.substring(0, token.length - 1)];
      return WordingValueWords(token, _roleTerm(token, dialect), [
        ?term?.singular,
      ]);
    }
    final single = _singleDancerTerm(token, dialect);
    if (single != null) return WordingValueWords(token, single);
    final humanized = _humanize(token);
    final named = _humanizeDancer(token);
    return WordingValueWords(
      token,
      dialect.dancers[token] ?? _squareRoleWords(token, dialect) ?? named,
      // The canonical words still read in a condition, singular and plural, so
      // one written before `nextNeighbors` displayed as "second neighbors"
      // keeps its meaning. The display's own plural is listed too, for the
      // dialect whose substitution replaced it as the shown word.
      [
        humanized,
        named,
        ?_singularDancerSets[token],
        if (humanized != named && humanized.endsWith('s'))
          humanized.substring(0, humanized.length - 1),
      ],
    );
  }

  /// [values] with each word belonging to one value only: an other word two
  /// values share, or one that is another value's shown word, is dropped,
  /// so it can never read as the wrong value. Two values shown with the
  /// same word keep it, and a condition using it is refused as having two
  /// readings.
  static List<WordingValueWords> _distinctValueWords(
    List<WordingValueWords> values,
  ) {
    String key(String word) => _collapseSpaces(word).toLowerCase();
    final shown = <String, int>{};
    final all = <String, int>{};
    for (final v in values) {
      shown.update(key(v.word), (n) => n + 1, ifAbsent: () => 1);
      for (final word in {key(v.word), ...v.alsoWords.map(key)}) {
        all.update(word, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return [
      for (final v in values)
        WordingValueWords(v.value, v.word, [
          for (final word in {...v.alsoWords})
            if (key(word).isNotEmpty &&
                key(word) != key(v.word) &&
                !shown.containsKey(key(word)) &&
                all[key(word)] == 1)
              word,
        ]),
    ];
  }

  /// Returns the fixed branch IDs supported by [moveId].
  List<String> moveWordingBranchIds(String moveId) {
    final canonicalMoveId = taxonomy.resolve(moveId)?.id ?? moveId;
    return _moveWordingBranchSlots[canonicalMoveId]?.keys.toList() ?? const [];
  }

  /// Returns the complete slot contract for a supported branch.
  Set<String> moveWordingBranchSlots(String moveId, String branch) {
    final canonicalMoveId = taxonomy.resolve(moveId)?.id ?? moveId;
    return _moveWordingBranchSlots[canonicalMoveId]?[branch] ?? const {};
  }

  /// Returns the display template for a supported branch.
  String? moveWordingBranchTemplate(String moveId, String branch) {
    final def = taxonomy.resolve(moveId);
    final canonicalMoveId = def?.id;
    final branches = canonicalMoveId == null
        ? null
        : _moveWordingBranchSlots[canonicalMoveId];
    if (canonicalMoveId == null ||
        branches == null ||
        !branches.containsKey(branch)) {
      return null;
    }
    final base = _displayBaseRenderers[canonicalMoveId];
    if (base == null) return null;
    final figure = _representativeBranchFigure(canonicalMoveId, branch);
    final params = taxonomy.effectiveParams(figure);
    return base(this, def!, params, Dialect.canonical, false, false).template;
  }

  /// Whether [wording], as a dialect stores it, is still the text the editor
  /// starts a wording of [moveId] (or of its [branch]) from.
  ///
  /// Such a wording holds nothing of the caller's own, so every line reads as
  /// if there were none (the maintainer's ruling of 23 December 2026, #2996).
  /// For a whole move that takes setting it aside ([_resolvedMoveWording]): a
  /// wording replaces the words a summary adds ("balance &", an ender), and
  /// takes "-ing" as a modifier ("mad robining") in place of the movement's
  /// own form. An untouched branch already says what the default line does.
  bool isStartingMoveWording(String moveId, String wording, {String? branch}) =>
      (_startingWordingsMemo[taxonomy] ??= {}).putIfAbsent(
        (moveId, branch),
        () {
          final template = branch == null
              ? moveWordingTemplate(moveId)
              : moveWordingBranchTemplate(moveId, branch);
          if (template == null) return null;
          // Stored, a condition is held by meaning, whatever the dialect.
          return checkWording(
            template,
            moveWordingVocabulary(moveId, Dialect.canonical),
          ).stored;
        },
      ) ==
      wording.trim();

  /// The stored form of each starting text [isStartingMoveWording] has read,
  /// by move and branch; null for a move with none. Kept per taxonomy, all it
  /// depends on, because the app makes a new renderer for many builds.
  static final Expando<Map<(String, String?), String?>> _startingWordingsMemo =
      Expando();

  /// [dialect] without the move wordings still as the editor started them
  /// ([isStartingMoveWording]), which change no line, so saving one only
  /// keeps a copy that a later build could no longer tell from the caller's
  /// own words. A move worded by branch goes only when every branch is
  /// untouched: the others stay beside one the caller changed, so the editor
  /// still shows them filled in. It also stays beside a wording of the whole
  /// move, which would otherwise apply again.
  Dialect withoutStartingMoveWordings(Dialect dialect) {
    final wordings = {
      for (final MapEntry(key: id, value: wording)
          in dialect.moveWordings.entries)
        if (!isStartingMoveWording(id, wording)) id: wording,
    };
    final branches = {
      for (final MapEntry(key: id, value: own)
          in dialect.moveWordingBranches.entries)
        if (wordings.containsKey(id) ||
            !own.entries.every(
              (b) => isStartingMoveWording(id, b.value, branch: b.key),
            ))
          id: own,
    };
    if (wordings.length == dialect.moveWordings.length &&
        branches.length == dialect.moveWordingBranches.length) {
      return dialect;
    }
    return dialect.copyWith(
      moveWordings: wordings,
      moveWordingBranches: branches,
    );
  }

  /// Returns the slots omitted by a branch template.
  Set<String> moveWordingBranchMissingSlots(
    String moveId,
    String branch,
    String wording,
  ) {
    final used = _wordingSlotNames(wording);
    return moveWordingBranchSlots(moveId, branch).difference(used);
  }

  static Figure _representativeBranchFigure(String moveId, String branch) {
    switch (moveId) {
      case 'form_a_long_wave':
        return Figure(
          move: moveId,
          params: {
            'in': branch == 'inOnly' || branch == 'inAndOut',
            'out': branch == 'outOnly' || branch == 'inAndOut',
          },
        );
      case 'promenade':
        return Figure(
          move: moveId,
          params: {'singleFile': branch == 'singleFile'},
        );
      default:
        return Figure(move: moveId);
    }
  }

  /// The shipped display template's slots for [moveId], used by the editor's
  /// wording legend and preview.
  Set<String> moveWordingSlots(String moveId) {
    final template = moveWordingTemplate(moveId);
    if (template == null) return const {};
    final slots = <String>{};
    for (final match in _placeholder.allMatches(template)) {
      final slot = match[1]!;
      if (moveId == 'hey' && slot == 'shoulder_clause') {
        slots.add('shoulder');
      }
      slots.add(slot);
    }
    // A mirror figure's split (taxonomy v41, #2829): "ones split twos". The
    // default line appends it after a comma, so it is in no template; a
    // wording may place it, and need not ([isOptionalMoveWordingSlot]).
    if (mirrorSideParams.containsKey(taxonomy.resolve(moveId)?.id)) {
      slots.add(mirrorCenterParam);
    }
    return slots;
  }

  /// Whether a wording of [moveId] may leave [slot] out without being
  /// incomplete: `{move}`, and a mirror move's `{center}`, whose split a
  /// wording without it shows after a comma, as the default line does.
  bool isOptionalMoveWordingSlot(String moveId, String slot) =>
      slot == 'move' ||
      (slot == mirrorCenterParam &&
          mirrorSideParams.containsKey(taxonomy.resolve(moveId)?.id));

  /// Starting wordings that differ from the move's default display template.
  /// `slide_along_set` reads "slide left along set", spelling the name around the side; a wording seeded with
  /// those literal words would ignore a dialect's own name for the move and a
  /// copied figure's new name, so the editor and a copy start from `{move}
  /// {slide}` instead, as they always have. A caller who wants the default
  /// order in a wording of their own writes `slide {slide} along set`.
  static const Map<String, String> _moveWordingSeedTemplates = {
    'slide_along_set': '{move} {slide}',
  };

  /// Returns the available slots omitted by a custom wording template.
  Set<String> moveWordingMissingSlots(String moveId, String wording) {
    final used = _wordingSlotNames(wording);
    final missing = moveWordingSlots(moveId).difference(used);
    if (moveId == 'hey' &&
        (used.contains('shoulder') || used.contains('shoulder_clause'))) {
      missing.removeAll({'shoulder', 'shoulder_clause'});
    }
    return missing;
  }

  /// Returns missing wording slots that must be acknowledged before saving.
  Set<String> moveWordingErrorMissingSlots(String moveId, String wording) =>
      moveWordingMissingSlots(moveId, wording)
        ..removeWhere((slot) => isOptionalMoveWordingSlot(moveId, slot));

  /// Formats wording slots for the editor, including hey's interchangeable
  /// shoulder forms as one choice.
  List<String> moveWordingSlotLabels(String moveId, Iterable<String> slots) {
    final labels = <String>[];
    var hasShoulderChoice = false;
    for (final slot in slots) {
      if (moveId == 'hey' &&
          (slot == 'shoulder' || slot == 'shoulder_clause')) {
        if (!hasShoulderChoice) {
          labels.add('{shoulder}/{shoulder_clause}');
          hasShoulderChoice = true;
        }
      } else {
        labels.add('{$slot}');
      }
    }
    return labels;
  }

  /// The starting template for a wording of [moveId]: the default display
  /// template, including the display-specific sentence structure where one
  /// exists, except where [_moveWordingSeedTemplates] keeps `{move}` whole.
  String? moveWordingTemplate(String moveId) {
    final def = taxonomy.resolve(moveId);
    if (def == null) return null;
    // An alias with its own dialect name that pins params starts from the
    // line it shows: its target's template without the pinned slots, which
    // its name already says. So long lines starts from its name alone
    // (`{move}`, the formation being pinned), and pass by (taxonomy v40) from
    // `{who} {move} {where}`, the pinned pass type being in no template. One
    // that pins nothing (`hand cast`) shows every slot its target does, so it
    // starts from the target's template below, where `{move}` is its name.
    final listedPins = _listedAsMove(moveId)
        ? taxonomy.aliases[moveId]!.pinnedParams
        : const <String, Object?>{};
    if (listedPins.isNotEmpty) {
      return def.renderTemplate
          .replaceAllMapped(
            _placeholder,
            (m) => listedPins.containsKey(m[1]) ? '' : m[0]!,
          )
          .replaceAll(_whitespaceRun, ' ')
          .trim();
    }
    final canonicalMoveId = def.id;
    final seed = _moveWordingSeedTemplates[canonicalMoveId];
    if (seed != null) return seed;
    final base = _displayBaseRenderers[canonicalMoveId];
    if (base == null) {
      final template =
          _displayRenderTemplates[canonicalMoveId] ?? def.renderTemplate;
      return isEcdMove(canonicalMoveId)
          ? ecdTemplateAsWording(template)
          : template;
    }
    final figure = Figure(move: canonicalMoveId);
    final params = taxonomy.effectiveParams(figure);
    return base(this, def, params, Dialect.canonical, false, false).template;
  }

  /// [line], the text of [figure], opened with the container's title when
  /// [figure] is a titled container: `"<title> - <line>"`, so a group the
  /// caller knows by a name ("flutterwheel") shows that name beside the
  /// figures it is made of. [line] unchanged for an untitled container and
  /// for every ordinary figure.
  ///
  /// The title is free text, shown as a top-level note's text is: role words
  /// in [dialect] (canonical tokens under [Dialect.canonical], so the
  /// canonical line, and with it the search index, carries the title in a
  /// dialect-free form). It is a name, so it keeps no emphasis marks and is
  /// never parsed for them. Stored containers had no title before this, so
  /// adding it to the canonical line changes no existing index row.
  String _withContainerTitle(
    String line,
    Figure figure,
    Dialect dialect, {
    required bool canonicalizeDiscouragedTerms,
  }) {
    final title = figure.containerTitle;
    if (title == null) return line;
    final shown = canonicalizeDiscouragedTerms
        ? renderFreeTextWithCanonicalDiscouragedTerms(title, dialect)
        : renderFreeText(title, dialect);
    return '$shown - $line';
  }

  /// [line], a container's whole line, followed by where the group ends, its
  /// stated destination (ECD taxonomy v2, #2875): ", ending improper",
  /// ", into a line of four", ", to first corners' place". The words are a
  /// movement's ([ecdDestinationPhrase], ADR-006 §6.4), and canonical text
  /// keeps them too, so the group's end is found by typing it. A container
  /// with no destination, as every one stored before v2, reads exactly as
  /// before, so no index row changes.
  ///
  /// Read whatever [taxonomy] this renderer has: the repository and export
  /// render with `shippedTaxonomies.anyForm`, whose form is contra's
  /// (`container_destination.dart`).
  String _withContainerDestination(
    String line,
    Figure figure,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    required bool forCanonical,
  }) {
    final destination = containerDestinationOf(figure);
    if (destination == null) return line;
    final params = figure.params;
    final placeOfWords = destination == 'placeOf'
        ? _renderValue(
            ecdDestinationOfParam,
            params[ecdDestinationOfParam],
            containerDestinationSpecs[ecdDestinationOfParam],
            dialect,
            verbose,
            decimals,
            forCanonical,
          )
        : '';
    final words = ecdDestinationPhrase(
      destination,
      params: params,
      placeOfWords: placeOfWords,
    );
    return words.isEmpty ? line : '$line, $words';
  }

  String? _renderWordingOverride(
    Figure figure,
    Dialect dialect, {
    bool canonicalizeDiscouragedTerms = false,
  }) {
    final text = figure.wordingOverride?.trim();
    if (text == null || text.isEmpty) return null;
    return canonicalizeDiscouragedTerms
        ? renderFreeTextWithCanonicalDiscouragedTerms(text, dialect)
        : renderFreeText(text, dialect);
  }

  /// The non-authoritative marker spliced after an ASSUMED subject in the
  /// display render (#460). Fixed structural vocabulary (like "balance &"),
  /// dialect-independent, and never emitted by [renderCanonical].
  static const String _assumedSubjectMarker = '(assumed)';

  /// Render-internal sentinel emitted immediately after the PRIMARY subject
  /// token (see the `who` branch of [_render] and [_subjectWho]) so the assumed
  /// marker can be spliced at the subject's exact position instead of by
  /// searching the finished line. String search is unreliable: a move name or
  /// a custom dialect substitution can repeat the subject word (e.g.
  /// `moves: {'box_circulate': 'partner circulate'}` renders the move name
  /// before the subject), which would land the marker on the wrong span. U+FDD0
  /// is a permanent Unicode *noncharacter* — guaranteed never to be valid text —
  /// so it cannot collide with real rendered content and is always safe to
  /// strip. It is emitted only on display renders and always removed before
  /// [_render] returns, so it never leaks into output or the canonical text.
  static const String _subjectMarkSentinel = '\uFDD0';

  /// DISPLAY-ONLY subject render for [_displayBaseRenderers] base lines: renders
  /// the primary subject (`who`) via [_displaySubject] and tags its exact end
  /// with [_subjectMarkSentinel] so [_render] can splice the assumed marker
  /// precisely. Any sentinel already present in the subject (only reachable via
  /// malformed input) is stripped first; an empty subject emits no sentinel.
  /// Base renderers run only on display renders, so tagging here is always safe;
  /// [_render] drops the sentinel when the subject is not assumed, leaving
  /// non-assumed output byte-for-byte unchanged.
  String _subjectWho(Map<String, Object?> params, Dialect dialect) =>
      _subjectToken(params['who'], dialect);

  /// [_subjectWho] for an arbitrary subject [value]. The unspecified sentinel
  /// is omitted only for consumers whose grammar treats it like `null`; other
  /// non-null values are always surfaced.
  String _subjectToken(
    Object? value,
    Dialect dialect, {
    bool omitUnspecified = false,
    bool plural = false,
  }) {
    if (omitUnspecified && _isUnspecified(value)) return '';
    final subject = _displaySubject(
      value,
      dialect,
      plural: plural,
    ).replaceAll(_subjectMarkSentinel, '');
    return subject.isEmpty ? subject : '$subject$_subjectMarkSentinel';
  }

  /// A wording of a circle or star that does not place `{who}`, which every
  /// wording saved before v41 is, still names who does it, in front: left out,
  /// the line would read as everyone's. A wording that places it keeps it
  /// where it put it. An assumed subject keeps its own marker, so it is left
  /// alone.
  String _withCircleStarWho(
    String line,
    Object? who,
    Dialect dialect,
    String wording,
  ) {
    final words = _stripSubjectMark(_circleStarWho(who, dialect));
    if (words.isEmpty || _wordingSlotNames(wording).contains('who')) {
      return line;
    }
    return _stripSubjectMark(line).startsWith('$words ')
        ? line
        : '$words $line';
  }

  /// A single-file circle's line: "single file" before the move, after who.
  String _singleFileCircleLine(
    String line,
    Object? who,
    Dialect dialect,
    String wording,
  ) {
    final words = _stripSubjectMark(_circleStarWho(who, dialect));
    final bare = _stripSubjectMark(line).trimLeft();
    final subject = words.isNotEmpty && bare.startsWith('$words ') ? words : '';
    final rest = subject.isEmpty ? bare : bare.substring(words.length + 1);
    final single = rest.startsWith('single file ') ? rest : 'single file $rest';
    final body = subject.isEmpty ? single : '$subject $single';
    return _withCircleStarWho(body, who, dialect, wording);
  }

  /// A circle's or star's `who` (contra v41, #3022): nothing while it is the
  /// whole set, which the bare move already says, so a figure stored before
  /// the param reads as it always has.
  String _circleStarWho(Object? who, Dialect dialect) =>
      who == null || who == 'everyone'
      ? ''
      : _subjectToken(who, dialect, omitUnspecified: true);

  /// Splices [_assumedSubjectMarker] at the sentinel marking the subject's true
  /// end, then removes any residual sentinels. When no sentinel is present (the
  /// subject rendered empty or was omitted) the line is returned with sentinels
  /// stripped and NO marker — never a dangling marker. Never used by the
  /// canonical render, so search/dedupe text stays byte-stable.
  String _spliceAssumedSubjectMarker(String line) {
    final idx = line.indexOf(_subjectMarkSentinel);
    if (idx < 0) return _stripSubjectMark(line);
    final head = line.substring(0, idx);
    final tail = line.substring(idx + _subjectMarkSentinel.length);
    return _stripSubjectMark('$head $_assumedSubjectMarker$tail');
  }

  /// Removes every [_subjectMarkSentinel] from [line] (fast no-op path when
  /// none is present) so display output never leaks the internal sentinel.
  String _stripSubjectMark(String line) => line.contains(_subjectMarkSentinel)
      ? line.replaceAll(_subjectMarkSentinel, '')
      : line;

  /// Whether the template token [name] of [def] is omitted in the DISPLAY path
  /// because [value] equals a silenced default. Two ContraDB-parity rules:
  ///
  /// - set-direction / facing silencing: the param is omitted when it equals
  ///   the move's silenced value — its spec default, or the literal the entry
  ///   names (ContraDB `stringParamSetDirectionSilencingDefault` and the
  ///   `march_forward` "forward" default). Enumerated per move in
  ///   [_silencedDefaultParams].
  /// - default-subject omission: `who` is omitted when it equals the move's
  ///   `who` default, for the moves in [_omitDefaultSubject] (ContraDB
  ///   `upOrDownTheHallWords` `who === "everyone" ? "" : swho`, plus
  ///   star_promenade's default-subject omission).
  bool _isDisplaySilenced(MoveDef def, String name, Object? value) {
    if (name == 'who' && _omitDefaultSubject.contains(def.id)) {
      return value == def.params['who']?.defaultValue;
    }
    final silenced = _silencedDefaultParams[def.id];
    if (silenced != null && silenced.param == name) {
      return value == (silenced.value ?? def.params[name]?.defaultValue);
    }
    return false;
  }

  /// Whether [moveId] is an alias a dialect names on its own
  /// ([MoveAlias.listedAsMove]).
  bool _listedAsMove(String moveId) =>
      taxonomy.aliases[moveId]?.listedAsMove ?? false;

  String _renderMoveName(
    String moveId,
    String displayName,
    Map<String, Object?> params,
    Dialect dialect, [
    bool forCanonical = false,
    String? figureMove,
  ]) {
    // Display path: fall back to a built-in `%S` move-name override (e.g.
    // shoulder_round → "%S shoulder round") when the dialect provides none, so
    // the shoulder word surfaces even under the canonical/identity dialect.
    // ContraDB `gyreWords` expands `%S` to the shoulder side. Never applied to
    // the canonical render (the search/dedupe text keeps the bare move name).
    //
    // [figureMove] is the figure's own id. An alias with its own dialect name
    // ([MoveAlias.listedAsMove]) takes only that, never its target's.
    //
    // A mirror figure (v41, #2829; ECD's mirror moves in ECD v2) reads
    // "mirror" before the name on every path, canonical included, as a
    // mirror gate does ("mirror gate"); its side slot is left empty
    // ([_renderTemplateSlots]). An ECD arm turn's line shows no name, so
    // its template says the word instead (`ecdTemplateFor`).
    // The built-in `%S` names only exist to show the side, so a mirror skips
    // them ("mirror pass by", not "mirror pass by shoulders"); a dialect's own
    // name still applies.
    final mirrored = readsAsMirror(moveId, params);
    final mirror = mirrored ? '$mirrorSide ' : '';
    final builtIn = forCanonical || mirrored
        ? const <String, String>{}
        : _displayMoveNameOverrides;
    if (figureMove != null && _listedAsMove(figureMove)) {
      return mirror +
          _applyMoveSubstitution(
            dialect.moves[figureMove] ?? builtIn[figureMove],
            displayName,
            params,
          );
    }
    final substitution = dialect.moves[moveId] ?? builtIn[moveId];
    return mirror + _applyMoveSubstitution(substitution, displayName, params);
  }

  /// [line] with a mirror figure's split appended (v41, #2829): ", ones
  /// split twos" in display, " ones split twos" in canonical text, so the
  /// words are searchable. Unchanged for a figure that is not mirrored or
  /// names no center, so no other figure's canonical text moves.
  String _withMirrorSplit(
    String line,
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
    bool forCanonical,
  ) {
    final words = _mirrorSplitWords(def, params, dialect, forCanonical);
    if (words.isEmpty) return line;
    return forCanonical ? '$line $words' : '$line, $words';
  }

  /// "ones split twos" for a mirrored figure of [def] whose center has an
  /// inverse, else empty. The split pair is derived, never stored
  /// ([mirrorSplit]).
  String _mirrorSplitWords(
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
    bool forCanonical,
  ) {
    if (!isMirrored(def.id, params)) return '';
    final pair = mirrorSplit(params);
    if (pair == null) return '';
    String name(String token) => forCanonical
        ? _renderValue(
            mirrorCenterParam,
            token,
            def.params[mirrorCenterParam],
            dialect,
            false,
            false,
            true,
          )
        : _displaySubject(token, dialect, plural: true);
    return '${name(pair.center)} split ${name(pair.split)}';
  }

  /// DISPLAY-ONLY rendering of a single dancer/role [token] for the
  /// [_displayBaseRenderers] base lines: role tokens map to the dialect role
  /// term (canonical token when unmapped), single-dancer identities take
  /// [_singleDancerTerm] (substitution, else `<ordinal> <role>`),
  /// [Dialect.dancers] substitutions win next, then positional dancer sets read
  /// as the PR1 singular subject (`partners` → `partner`), else the token
  /// humanizes. Mirrors the display-path branch of [_renderValue]; never used
  /// by the canonical render.
  String _displayDancer(String token, Dialect dialect) {
    if (roleTokens.contains(token)) return _roleTerm(token, dialect);
    final single = _singleDancerTerm(token, dialect);
    if (single != null) return single;
    final substitution = dialect.dancers[token];
    if (substitution != null) return substitution;
    return _singularDancerSets[token] ??
        _squareRoleWords(token, dialect) ??
        _humanizeDancer(token);
  }

  /// DISPLAY-ONLY rendering of a dancer/role [token] as a PLURAL group noun,
  /// for clauses whose verb agrees with the group (hey's `meetTarget`:
  /// "until neighbors meet"). Like [_displayDancer] but WITHOUT the singular
  /// subject collapse (`neighbors` stays `neighbors`, not `neighbor`), mirroring
  /// ContraDB `dancerSubstitution` which keeps the plural term. Role tokens,
  /// single-dancer identities and [Dialect.dancers] substitutions win first (a
  /// single-dancer identity names one dancer, so it has no plural form to keep).
  String _displayGroup(String token, Dialect dialect) {
    if (roleTokens.contains(token)) return _roleTerm(token, dialect);
    final single = _singleDancerTerm(token, dialect);
    if (single != null) return single;
    final substitution = dialect.dancers[token];
    if (substitution != null) return substitution;
    return _squareRoleWords(token, dialect) ?? _humanizeDancer(token);
  }

  /// DISPLAY-ONLY: renders a dancer/role subject [value] of any type for the
  /// [_displayBaseRenderers] base lines. A `String` routes through
  /// [_displayDancer]; a non-null non-`String` (which
  /// [Taxonomy.effectiveParams] passes through uncoerced) is surfaced via
  /// best-effort [_humanize] rather than silently blanked — malformed
  /// imported/user data must be visible, not hidden. `null` renders empty so
  /// the caller can drop the connective.
  ///
  /// [plural] is for a subject a plural verb agrees with ("neighbors take
  /// right hands"): it routes through [_displayGroup], which keeps
  /// `neighbors` plural. The singular `neighbor` reads only as a caller's
  /// prefix to a move ("neighbor swing"), not as the subject of "take".
  String _displaySubject(
    Object? value,
    Dialect dialect, {
    bool plural = false,
  }) {
    if (value == null) return '';
    if (value is String) {
      return plural
          ? _displayGroup(value, dialect)
          : _displayDancer(value, dialect);
    }
    return _humanize(value.toString());
  }

  /// DISPLAY-ONLY: best-effort humanization of a non-dancer scalar param
  /// [value] (e.g. a hand side) for the [_displayBaseRenderers] base lines.
  /// Unknown non-null values are surfaced, not blanked; `null` renders empty.
  static String _displayScalar(Object? value) =>
      value == null ? '' : _humanize(value.toString());

  /// Whether [value] is the [ParamVocab.unspecified] sentinel — i.e. the source
  /// stated nothing for this param (issue #295). Base lines drop the whole
  /// clause in that case instead of writing the word "unspecified".
  static bool _isUnspecified(Object? value) => value == ParamVocab.unspecified;

  /// A circle's or star's `places` (taxonomy v39): a count as "N places", and
  /// the [ParamVocab.unspecified] sentinel, which both admit, as nothing, so an
  /// unstated distance reads "circle left". Any other value humanizes, which
  /// surfaces malformed data rather than hiding it. Used by the display
  /// entries and the canonical single-file circle, which bypass the template's
  /// own sentinel handling in [_renderValue].
  static String _ringPlaces(Object? value) =>
      value is int ? _formatPlaces(value) : _displayChoice(value);

  /// DISPLAY-ONLY: a `choice` param for the base lines, rendering the
  /// [ParamVocab.unspecified] sentinel as nothing and otherwise humanizing
  /// (so an unexpected imported value is still surfaced, never hidden).
  static String _displayChoice(Object? value) =>
      _isUnspecified(value) ? '' : _displayScalar(value);

  /// DISPLAY-ONLY: the trailing " - and balance" clause the wave-FORMATION base
  /// lines append for a truthy `balance` (issue #296, product wording shared by
  /// `form_long_waves` and `form_short_waves`). A wildcard `'*'` keeps the
  /// clause visible rather than silently dropping the flag; anything else — the
  /// default `false` included — renders nothing, so canonical/FTS text and every
  /// unbalanced figure are unaffected.
  static String _balanceSuffix(Object? balance) => balance == true
      ? ' - and balance'
      : balance == '*'
      ? ' - and *'
      : '';

  /// DISPLAY-ONLY: the "other pair" for a subject [value], mirroring ContraDB
  /// `dance.js` `invertPair` (`app/javascript/libfigure/dance.js` @13f38a5).
  /// ContraDB inverts only the four-dancer pairings it can name
  /// (role1s↔role2s, ones↔twos, firstCorners↔secondCorners) and returns
  /// "others" for an empty/undefined subject; it throws on any other value
  /// (e.g. `partners`, `neighbors`). We never throw — an out-of-domain or
  /// non-string subject renders the same "others" fallback ContraDB uses for
  /// the empty case, so a clause never emits a bogus pair. The inverted token
  /// is mapped through [_displayDancer] so it stays dialect-aware and plural.
  String _invertPair(Object? value, Dialect dialect) {
    final other = value is String ? invertPairDancerSet(value) : null;
    return other == null ? 'others' : _displayDancer(other, dialect);
  }

  /// DISPLAY-ONLY: who a hey's ricochets name, as ContraDB `heyWords` does:
  /// `starting` for `rico1`/`rico3` is the pair in `pass1`, else the pair in
  /// `pass2`, and `other` for `rico2`/`rico4` is the pair opposite it.
  ///
  /// When neither pass is a pair (`partners`, `neighbors`, a single dancer …)
  /// ContraDB prefixes an error and leaves the starting pair's ricochets blank
  /// ("Error (…) - … - ____ ricochet"), but already calls the other pair
  /// "others", its inversion of an empty pair. The app keeps the starting
  /// dancers' word, tagged as the line's subject is ([_subjectToken]), and the
  /// same "others", as [_invertPair] names any pair it cannot invert:
  /// repeating the starting dancers' word for the other pair would make
  /// `rico1` and `rico2` read alike, and the line could not be read back
  /// (#2121).
  ({String starting, String other}) _heyRicochetSubjects(
    Map<String, Object?> params,
    Dialect dialect,
  ) {
    for (final pass in [params['pass1'], params['pass2']]) {
      if (_isPairToken(pass)) {
        return (
          starting: _displaySubject(pass, dialect),
          other: _invertPair(pass, dialect),
        );
      }
    }
    return (
      starting: _subjectToken(params['pass1'], dialect, plural: true),
      other: 'others',
    );
  }

  /// DISPLAY-ONLY: the dancers a hey's ricochet [flag] (`rico1` … `rico4`)
  /// names in its display line, for a label beside the flag: "robins" for the
  /// `rico1` of a hey the robins start, under larks/robins.
  ///
  /// [params] are read as they stand. Pass a figure's
  /// [Taxonomy.effectiveParams], so a pass it leaves out is the one its line
  /// reads. A search row or a matrix column states only what it asks for, so a
  /// pass missing there may be anyone's: null when that leaves the dancers
  /// open, and for any other [flag].
  String? heyRicochetDancers(
    String flag,
    Map<String, Object?> params,
    Dialect dialect,
  ) {
    final other = switch (flag) {
      'rico1' || 'rico3' => false,
      'rico2' || 'rico4' => true,
      _ => null,
    };
    if (other == null || params['pass1'] == null) return null;
    if (!_isPairToken(params['pass1']) && !params.containsKey('pass2')) {
      return null;
    }
    final subjects = _heyRicochetSubjects(params, dialect);
    final dancers = _stripSubjectMark(
      other ? subjects.other : subjects.starting,
    );
    return dancers.isEmpty ? null : dancers;
  }

  /// DISPLAY-ONLY: the DEFAULT label for a single-dancer identity [token]
  /// (`onesRole1` …), as `<ordinal> <role singular>` — e.g. `first lark`
  /// under larks/robins, `first role1` under the canonical dialect. Returns
  /// `null` for every other token, so callers can chain it ahead of their own
  /// fallback. Mirrors ContraDB's `chooser_dancer` "first/second
  /// gentlespoon/ladle" naming (`app/javascript/libfigure/chooser.js`
  /// @13f38a5), extended to the third and fourth couples (v39) and, for ECD,
  /// the fifth ([ecdFifthCoupleDancers], ECD v2). The ordinal (ones→first,
  /// twos→second, threes→third, fours→fourth, fives→fifth) is fixed
  /// structural vocabulary; the role word is the active dialect's role term.
  ///
  /// DELIBERATELY IGNORES [Dialect.dancers]: this is the wording a token reads
  /// as with NO substitution set. The dialect editor labels its substitution
  /// rows with it, and must show the default rather than echoing the override
  /// the user is editing in the adjacent field. Rendering callers want
  /// [_singleDancerTerm], which lets a substitution win.
  static String? singleDancerDefaultTerm(String token, Dialect dialect) {
    final match = _singleDancerShape.firstMatch(token);
    if (match == null) return null;
    final ordinal = _singleDancerOrdinals[match[1]]!;
    final role = match[2]!.toLowerCase(); // Role1 -> role1
    return '$ordinal ${_roleTerm(role, dialect)}';
  }

  /// DISPLAY-ONLY label for a single-dancer identity [token]: a
  /// [Dialect.dancers] substitution wins, else [singleDancerDefaultTerm].
  /// `null` for every other token.
  ///
  /// THE one single-dancer path for the display renderer — every site that used
  /// to fall through to [_humanize] for these compound tokens (issue #832)
  /// calls this. Consulting the substitution map makes the `<ordinal> <role>`
  /// construction the DEFAULT rather than the only outcome, matching
  /// [_displayDancer]/[_displayGroup], which have always let a substitution win.
  static String? _singleDancerTerm(String token, Dialect dialect) =>
      _singleDancerShape.hasMatch(token)
      ? (dialect.dancers[token] ?? singleDancerDefaultTerm(token, dialect))
      : null;

  /// DISPLAY-ONLY: label for a single-dancer identity [value], via
  /// [_singleDancerTerm]. A value that does not match the
  /// `(ones|twos|threes|fours|fives)(Role1|Role2)` shape falls back to [_displayDancer] so unknown
  /// values are still surfaced, not blanked.
  String _singleDancerLabel(Object? value, Dialect dialect) {
    if (value is! String) return _displaySubject(value, dialect);
    return _singleDancerTerm(value, dialect) ?? _displayDancer(value, dialect);
  }

  /// Display name for [moveId] under [dialect] for the dance editor / figure
  /// rows: applies [Dialect.moves] substitution (with `%S` shoulder/hand
  /// injection from [params]) when present, otherwise the taxonomy display name
  /// (alias-aware). Under [Dialect.canonical] this is the plain display name.
  ///
  /// Companion to [displayToken]; both are the display-only, single-item core
  /// API the editor uses so the editor never shows canonical vocabulary unless
  /// the active dialect is canonical. Storage stays canonical regardless.
  String displayMoveName(
    String moveId,
    Dialect dialect, {
    Map<String, Object?> params = const {},
  }) {
    final def = taxonomy.resolve(moveId);
    final alias = taxonomy.aliases[moveId];
    final displayName = alias?.displayName ?? def?.displayName ?? moveId;
    // Move substitutions are keyed by the canonical move id, except for an
    // alias with its own dialect name ([MoveAlias.listedAsMove]).
    final canonicalId = _listedAsMove(moveId) ? moveId : def?.id ?? moveId;
    // Trimmed so a %S substitution with a missing side word never surfaces a
    // stray leading/trailing space in the editor's move field.
    return _applyMoveSubstitution(
      dialect.moves[canonicalId],
      displayName,
      params,
    ).trim();
  }

  /// The forms this renderer prints for every dancer and role token under
  /// [dialect]: each dancer token's singular subject form ("neighbor"), its
  /// group form ("neighbors"), and the dialect's role terms in both numbers,
  /// with the dialect's dancer substitutions in place of the plain forms
  /// where it has them. Words a move's wording supplies itself, such as the
  /// "others" of an inverted pair, are not among them. Lower-cased and without blanks; for display
  /// that sets dancers apart in a rendered line (calling cards), never for
  /// parsing.
  Set<String> dancerTerms(Dialect dialect) => {
    for (final token in [
      ...roleTokens,
      ...ParamVocab.dancerSets,
      ...ecdFifthCoupleDancers,
    ])
      for (final term in [
        _displayDancer(token, dialect),
        _displayGroup(token, dialect),
      ])
        if (term.trim().isNotEmpty) term.trim().toLowerCase(),
  };

  /// Display string for a single vocabulary [token] under [dialect], for use in
  /// the dance editor's param choices/labels. Role tokens render as the
  /// dialect's role term (canonical token when unmapped); single-dancer
  /// identities (`twosRole2`) take [_singleDancerTerm]; [ParamKind.dancerSet]
  /// / [ParamKind.dancerPair] tokens use [Dialect.dancers] (else humanized);
  /// every other token (structural params such as `shoulder`, `direction`) is
  /// humanized. Under [Dialect.canonical] the result equals the plain humanized
  /// / canonical form, except for a single-dancer identity, which reads
  /// `second role2` (its canonical-vocabulary default) rather than the raw
  /// `twos role2` — issue #832.
  ///
  /// The single-dancer branch is NOT spec-gated, mirroring [roleTokens]: these
  /// are a closed structural vocabulary, so the label is right whatever
  /// spec (or none) the caller has to hand.
  static String displayToken(String token, ParamSpec? spec, Dialect dialect) {
    if (roleTokens.contains(token)) return _roleTerm(token, dialect);
    final single = _singleDancerTerm(token, dialect);
    if (single != null) return single;
    if (spec != null &&
        (spec.kind == ParamKind.dancerSet ||
            spec.kind == ParamKind.dancerPair)) {
      final substitution = dialect.dancers[token];
      if (substitution != null) return substitution;
    }
    return _squareRoleWords(token, dialect) ?? _humanizeDancer(token);
  }

  /// `%S` with a hyphen written against it (`%S-`, `-%S`), or bare. Only the
  /// hyphen: a bracket or quote has a partner that would be left unpaired.
  static final RegExp _sideWithJoiner = RegExp(r'%S-?|-%S');

  static String _applyMoveSubstitution(
    String? substitution,
    String displayName,
    Map<String, Object?> params,
  ) {
    if (substitution == null) return displayName;
    if (!substitution.contains('%S')) return substitution;
    // %S injects the figure's shoulder/hand side word; an unstated side
    // (`unspecified`) injects nothing, never the word.
    final side = params['shoulder'] ?? params['hand'];
    // A mirror (v41) is no one side: the name reads "mirror" before it
    // instead ([_renderMoveName]). Nor is a turn single toward or away from
    // the partner (ECD v2, #2829), whose own slot words it.
    if (_namesOneSide(side)) {
      return substitution.replaceAll('%S', side as String);
    }
    // No side: drop `%S` with the joiner written against it, so "%S-hand
    // balance" reads "hand balance", not "-hand balance".
    return substitution
        .replaceAll(_sideWithJoiner, '')
        .replaceAll(_whitespaceRun, ' ')
        .trim();
  }

  /// The param whose side a `%S` in [figure]'s DISPLAY move name already
  /// states (`shoulder`, else `hand`: the one [_applyMoveSubstitution] reads),
  /// or null when the name has no `%S`, the line does not show the move name,
  /// or the side is unstated. The default
  /// line then leaves that param's own slot empty, so a dialect name such as
  /// "%S hand balance" reads "neighbor right hand balance", not "... balance
  /// right hand" (#2810 follow-up). A dialect wording keeps every slot it
  /// writes out: it chose where the side goes. Never on the canonical path,
  /// which applies no move-name substitution.
  String? _sideStatedByMoveName(
    Figure figure,
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
  ) {
    final String? substitution;
    if (_listedAsMove(figure.move)) {
      substitution =
          dialect.moves[figure.move] ?? _displayMoveNameOverrides[figure.move];
    } else {
      substitution = dialect.moves[def.id] ?? _displayMoveNameOverrides[def.id];
    }
    if (substitution == null || !substitution.contains('%S')) return null;
    // A line that never shows the move name (ECD's "{hand} hands across",
    // "arm {hand}") would lose the side altogether.
    if (!def.renderTemplate.contains('{move}')) return null;
    final name = params['shoulder'] != null ? 'shoulder' : 'hand';
    return _namesOneSide(params[name]) ? name : null;
  }

  /// Whether [side], a `shoulder` or `hand` value, is one a `%S` move name
  /// can state: not unstated, not a mirror (v41), and not a turn single
  /// toward or away from the partner (ECD v2, #2829), which name no side.
  static bool _namesOneSide(Object? side) =>
      side is String &&
      side != ParamVocab.unspecified &&
      side != mirrorSide &&
      side != ecdTowardPartner &&
      side != ecdAwayFromPartner;

  /// The [_displayBaseRenderers] whose `hand`/`shoulder` slot is the bare
  /// side on the main line, which a `%S` move name can take over
  /// ([_sideStatedByMoveName]). Every other base line words the side inside
  /// a phrase ("take {hand} hands", "passing … by {shoulder}") that would
  /// not read with it removed, so it keeps its slot.
  static const Set<String> _baseLinesWithBareSide = {
    'balance',
    'star',
    'pass_through',
  };

  /// [base] with the slot of the side a `%S` move name states emptied, for
  /// the base lines in [_baseLinesWithBareSide].
  _DisplayTemplate _withoutSideStatedByName(
    _DisplayTemplate base,
    Figure figure,
    MoveDef def,
    Map<String, Object?> params,
    Dialect dialect,
  ) {
    if (!_baseLinesWithBareSide.contains(def.id)) return base;
    final side = _sideStatedByMoveName(figure, def, params, dialect);
    if (side == null || !base.slots.containsKey(side)) return base;
    return (slots: {...base.slots, side: ''}, template: base.template);
  }

  /// The display (or, with [forCanonical], canonical) words for one param
  /// [value] of a move.
  ///
  /// [userFigure] marks a value for a figure of your own, whose template
  /// supplies its own words around a slot ("face {where}", "on the {where}"),
  /// so built-in phrasing such as [_displayDirection]'s is not applied.
  String _renderValue(
    String name,
    Object? value,
    ParamSpec? spec,
    Dialect dialect,
    bool verbose,
    bool decimals,
    bool forCanonical, {
    bool userFigure = false,
  }) {
    if (value == null) return '';
    // The `unspecified` sentinel means the SOURCE STATED NOTHING, so it renders
    // as nothing — in the canonical render too. This is what lets an additive
    // param sit in a `renderTemplate` (`mad_robin.direction`/`whom`,
    // `butterfly_whirl.who`/`direction`; issue #295) while every figure that
    // leaves it unset keeps a byte-identical canonical/FTS/dedupe key. Gated on
    // the spec explicitly admitting the sentinel, so a free-`text` param whose
    // value happens to be the word "unspecified" still renders verbatim.
    if (value == ParamVocab.unspecified &&
        (spec?.choices?.contains(ParamVocab.unspecified) ?? false)) {
      return '';
    }
    if (value is String && roleTokens.contains(value)) {
      return _roleTerm(value, dialect);
    }
    // A list of dancers (ECD's `who`, ADR-006 §5.2): each token as a dancer
    // set, joined as an English list; `unspecified` says nothing.
    if (spec?.kind == ParamKind.dancerList) {
      if (value is! List) return _humanize(value.toString());
      final tokenSpec = ParamSpec(
        ParamKind.dancerSet,
        defaultValue: null,
        choices: spec!.choices,
      );
      return _andList([
        for (final (i, token) in value.indexed)
          if (_renderValue(
                name,
                token,
                tokenSpec,
                dialect,
                verbose,
                decimals,
                forCanonical,
              )
              case final String words when words.isNotEmpty)
            _afterPlacedRole(value, i) ? 'the $words' : words,
      ]);
    }
    if (!forCanonical && !userFigure && spec?.kind == ParamKind.direction) {
      return _displayDirection(value);
    }
    // Swing's `prefix` modifier reads as a natural phrase in front of the move
    // ("balance & swing" / "meltdown swing"); `none` renders to nothing.
    if (spec?.kind == ParamKind.choice && name == 'prefix' && value is String) {
      return _renderPrefix(value, verbose);
    }
    if (value is String &&
        (spec?.kind == ParamKind.dancerSet ||
            spec?.kind == ParamKind.dancerPair)) {
      // Display-only: a single-dancer identity reads as its substitution, else
      // `<ordinal> <role term>` (issue #832). GATED ON !forCanonical — the
      // canonical render must keep emitting the humanized raw token
      // ("twos role2"), because that text is persisted to
      // `dance_figures.canonicalText` / `dance_fts` and is the dedupe key.
      // Changing it would be a migration + derived rebuild, not a display fix.
      if (!forCanonical) {
        final single = _singleDancerTerm(value, dialect);
        if (single != null) return single;
      }
      final substitution = dialect.dancers[value];
      if (substitution != null) return substitution;
      // Display-only: positional dancer sets read as singular subjects
      // (`neighbors` → `neighbor`). Role tokens are handled above and never
      // singularized; the canonical render keeps the plural token.
      if (!forCanonical) {
        final singular = _singularDancerSets[value];
        if (singular != null) return singular;
      }
    }
    if (spec?.kind == ParamKind.rotation && value is num) {
      return verbose
          ? _formatRotationVerbose(value)
          : _formatRotation(value, decimals: decimals);
    }
    if (spec?.kind == ParamKind.fraction && value is String && verbose) {
      return _formatFractionVerbose(value);
    }
    // Half a place (`zig_zag.places`, #2919).
    if (spec?.kind == ParamKind.places && value == halfPlaceValue) {
      return 'half a place';
    }
    if (spec?.kind == ParamKind.places && value is int) {
      // `circular_hey.changes` counts changes, not places around a ring.
      if (name == 'changes') return value == 1 ? '1 change' : '$value changes';
      return _formatPlaces(value);
    }
    if (value is num) return _formatNumber(value);
    if (value is bool) {
      if (!value) return '';
      return (userFigure ? null : taxonomyFlagWords[name]) ?? name;
    }
    return _squareRoleWords(value.toString(), dialect) ??
        _humanize(value.toString());
  }

  /// The words of a token in [squareRoleSelectorWords], one that names a role ("head larks" or
  /// "lark's place" with larks and robins; ADR-007 §5.5), with the dialect's
  /// role terms, or null
  /// for any other token. Under the canonical dialect the role token stays.
  static String? _squareRoleWords(String token, Dialect dialect) =>
      squareRoleTokenWords(token, (role) => _roleTerm(role, dialect));

  /// The words a picker shows for [token], a value of a param that is not a
  /// dancer: the dialect's role term where the value names a role
  /// ("robin right hand high", "lark's place"), else the token
  /// humanized.
  static String choiceWords(String token, Dialect dialect) =>
      _squareRoleWords(token, dialect) ?? _humanize(token);

  /// Formats swing's `prefix` choice as a modifier that reads naturally in
  /// front of the move name in the render template `{who} {prefix} {move}`:
  /// `balance & swing` (visual) / `balance and swing` (verbose),
  /// `meltdown swing`, and nothing for `none`. The `&`/`and` connective lives
  /// here because it joins the prefix to the following move token.
  static String _renderPrefix(String value, bool verbose) {
    switch (value) {
      case 'none':
        return '';
      case 'balance':
        return verbose ? 'balance and' : 'balance &';
      case 'meltdown':
        return 'meltdown';
      default:
        return _humanize(value);
    }
  }

  static String _roleTerm(String token, Dialect dialect) {
    final plural = token.endsWith('s');
    final baseId = plural ? token.substring(0, token.length - 1) : token;
    final term = dialect.roles[baseId];
    if (term == null) return token; // canonical: render the token itself
    return plural ? term.plural : term.singular;
  }

  /// The canonical line a use of a figure of your own renders to from its
  /// definition, or null when it cannot render live (see
  /// [_renderUserFigure]). What a use's stored line is refreshed to.
  String? renderUserFigureCanonical(Figure figure) => _renderUserFigure(
    figure,
    Dialect.canonical,
    verbose: false,
    decimals: false,
    forCanonical: true,
  );

  /// Renders a use of a figure of your own (#1023) from its definition, or
  /// returns null so the caller shows the stored line instead: when [figure]
  /// holds no readable use, the use is detached ([UserFigureUse.attached]),
  /// its figure is not in [userFigures] or no longer decodes, or an argument
  /// is outside its parameter's values (a choice since removed, say).
  ///
  /// Outside the canonical path, [dialect]'s name and wording for the figure
  /// ([dialectUserFigureName], [dialectUserFigureWording]) stand in for its
  /// own.
  ///
  /// The template's slots are filled first, in one pass that never rescans
  /// a value, so an argument can never inject a slot; the assembled line is
  /// then rendered in [dialect] as free text is, so a dialect's role word
  /// can never add a slot or a group either. Text, choice and flag slots are
  /// filled with their canonical words and rendered with the line; the
  /// other kinds render through [_renderValue], already in [dialect].
  String? _renderUserFigure(
    Figure figure,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    required bool forCanonical,
    bool canonicalizeDiscouragedTerms = false,
    String? givenWording,
  }) {
    final use = userFigureUseOf(figure);
    if (use == null || !use.attached) return null;
    final view = userFigures[use.id];
    final definition = view?.definition;
    if (view == null || definition == null) return null;
    final slots = <String, String>{};
    final subjects = <String, WordingSubject>{};
    for (final param in definition.params) {
      final value = use.args.containsKey(param.key)
          ? use.args[param.key]
          : param.defaultValue;
      final spec = param.specIn(definition.form);
      if (value != null && !spec.validate(value)) return null;
      subjects[param.key] = WordingSubject(spec, value);
      slots[param.key] = _renderUserFigureValue(
        param,
        definition.form,
        value,
        dialect,
        verbose: verbose,
        decimals: decimals,
        forCanonical: forCanonical,
      );
      if (ParamOpposites.coverage(param.kind) != OppositeCoverage.none) {
        final opposite = ParamOpposites.of(param.kind, value);
        final oppositeSpec = param.bareSpecIn(definition.form);
        subjects[userFigureOppositeSlot(param.key)] = WordingSubject(
          oppositeSpec,
          opposite,
        );
        slots[userFigureOppositeSlot(param.key)] = opposite == null
            ? ''
            : _renderValue(
                'value',
                opposite,
                oppositeSpec,
                dialect,
                verbose,
                decimals,
                forCanonical,
                userFigure: true,
              );
      }
    }
    // A dialect may name and word the figure its own way (#1023, plan C8),
    // under `userFigure:<id>` in its moves and wordings. Never on the
    // canonical path, which stores lines and builds the index. Every
    // canonical render reads [Dialect.canonical] today, which holds no such
    // keys, so the `forCanonical` checks are defensive: they keep that true
    // should a canonical render ever take another dialect.
    slots[userFigureMoveSlot] =
        (forCanonical ? null : dialectUserFigureName(dialect, use.id)) ??
        view.name;
    final beats = figure.params['beats'];
    final beatsValue = beats is int ? beats : definition.defaultBeats;
    slots[userFigureBeatsSlot] = _formatNumber(beatsValue);
    subjects[userFigureMoveSlot] = WordingSubject(
      null,
      slots[userFigureMoveSlot],
    );
    subjects[userFigureBeatsSlot] = WordingSubject(
      const ParamSpec(ParamKind.beats, defaultValue: null),
      beatsValue,
    );
    final template =
        givenWording ??
        (forCanonical
            ? null
            : dialectUserFigureWording(dialect, use.id, definition)) ??
        definition.template;
    final line = _assembleDisplayTemplate(
      _displayTemplate(slots, template),
      evaluate: (condition) => evaluateWordingCondition(condition, subjects),
    );
    if (line.isEmpty) return null;
    return canonicalizeDiscouragedTerms
        ? renderFreeTextWithCanonicalDiscouragedTerms(line, dialect)
        : renderFreeText(line, dialect);
  }

  static final RegExp _lineBreaks = RegExp(r'\r\n|[\r\n\u2028\u2029]');

  String _renderUserFigureValue(
    UserFigureParam param,
    String form,
    Object? value,
    Dialect dialect, {
    required bool verbose,
    required bool decimals,
    required bool forCanonical,
  }) {
    if (value == null) return '';
    switch (param.kind) {
      case ParamKind.choice:
        return param.choiceLabel(value) ?? '';
      case ParamKind.text:
        // One line: a break reads as a space, not as nothing.
        return sanitizeImportedText(
          (value as String).replaceAll(_lineBreaks, ' '),
          allowLineBreaks: false,
        );
      case ParamKind.flag:
        if (value != true) return '';
        return param.label ?? param.key;
      default:
        // A neutral name, so no user key reaches the renderer's name-based
        // wording (a choice named `prefix`, places named `changes`).
        return _renderValue(
          'value',
          value,
          param.specIn(form),
          dialect,
          verbose,
          decimals,
          forCanonical,
          userFigure: true,
        );
    }
  }

  /// Free-text (notes, hooks, custom figures): apply role-term substitution
  /// with case preservation. Move-name substitution does not apply to prose.
  /// The compiled substitutor is cached per [Dialect] value (see
  /// [_displaySubstitutors]), so repeated renders do not recompile it.
  ///
  /// To also convert known discouraged spellings at display time, use
  /// [renderFreeTextWithCanonicalDiscouragedTerms]. Stored text is never
  /// changed.
  String renderFreeText(String text, Dialect dialect) =>
      _substitutorsFor(dialect).roles.apply(text);

  /// Converts only the supported discouraged terms, without applying role-token
  /// substitution.
  String renderDiscouragedTerms(String text, Dialect dialect) =>
      _substitutorsFor(dialect).discouraged.apply(text);

  /// Applies discouraged-term conversion and the existing role-token display
  /// substitution to free text in one display-only operation.
  String renderFreeTextWithCanonicalDiscouragedTerms(
    String text,
    Dialect dialect,
  ) => _substitutorsFor(dialect).merged.apply(text);

  /// Display substitutors per [Dialect] value. Callers build a fresh
  /// [FigureRenderer] (and often an equal [Dialect]) per call, so the memo is
  /// static and keyed by value rather than held on an instance. Per isolate.
  /// Cleared when it passes [_maxDisplaySubstitutors] so editing a custom
  /// dialect cannot grow it without bound.
  static final Map<Dialect, _DisplaySubstitutors> _displaySubstitutors = {};
  static const int _maxDisplaySubstitutors = 16;

  static _DisplaySubstitutors _substitutorsFor(Dialect dialect) {
    final cached = _displaySubstitutors[dialect];
    if (cached != null) return cached;
    if (_displaySubstitutors.length >= _maxDisplaySubstitutors) {
      _displaySubstitutors.clear();
    }
    return _displaySubstitutors[dialect] = _DisplaySubstitutors(dialect);
  }

  static Map<String, String> _roleDisplayTerms(Dialect dialect) => {
    for (final entry in dialect.roles.entries) ...{
      entry.key: entry.value.singular, // role1 -> Lark
      '${entry.key}s': entry.value.plural, // role1s -> Larks
    },
  };

  /// The built-in discouraged terms, displayed in [dialect]: a role term in
  /// its dialect wording, a move name as itself. The meanings are shared with
  /// glossary canonicalization (`discouraged_terms.dart`).
  ///
  /// [dialect]'s own role words that hold one ([claimedRoleWords]) are shown
  /// as written, possessives included, as glossary canonicalization keeps
  /// them: in a dialect whose role1 is "Raven", "ravens" means that dialect's
  /// role1, not the table's role2s. Longest match wins, so a claimed phrase
  /// such as "lady birds" is kept whole while "lady" alone still reads by the
  /// table.
  static Map<String, String> _discouragedDisplayTerms(Dialect dialect) => {
    for (final e in discouragedTermMeanings.entries)
      e.key: switch (e.value) {
        (canonical: final token, possessive: final possessive)
            when roleTokens.contains(token) =>
          possessive
              ? possessiveSpelling(_roleTerm(token, dialect))
              : _roleTerm(token, dialect),
        (canonical: final name, possessive: _) => name,
      },
    for (final word in claimedRoleWords(dialect))
      // The forms the table's own keys take: plain, `'` and `'s`/`’s`.
      for (final form in [word, "$word'", "$word's", '$word’s']) form: form,
  };

  /// Human phrasing for a set-relative facing token, shared by the derived
  /// rotation-gate ending facing (issue #294) and swing's `endFacing` clause
  /// (issue #543). An unexpected value humanizes rather than blanking,
  /// surfacing malformed data. The phrases are [displayFacingPhrases], which
  /// the figure readers share so a displayed facing reads back (#2121).
  static String _gateFacingPhrase(String facing) =>
      displayFacingPhrases[facing] ?? _humanize(facing);

  /// DISPLAY-ONLY phrasing of a set direction (`ParamKind.direction`), shared
  /// by every move that shows one: a diagonal reads "on right diagonal" and a
  /// facing direction reads "facing in", so a direction never runs into the
  /// hand or shoulder beside it ("pull by right on left diagonal", "pull by
  /// right facing in"). `across` and `along` read as themselves. The
  /// canonical render keeps the humanized token ("right diagonal"), so the
  /// FTS/dedupe text is unchanged. An unexpected value humanizes. The phrases
  /// are [displayDirectionPhrases], which the figure readers share so a
  /// displayed direction reads back (#2121).
  static String _displayDirection(Object? value) => value is String
      ? displayDirectionPhrases[value] ?? _humanize(value)
      : _displayScalar(value);

  /// Swing `endFacing` values that render an ending-facing clause (issue #543).
  /// The default `in` (across) is deliberately ABSENT — a default swing renders
  /// exactly as before. Restricting to this allow-list means any unknown or
  /// tolerantly-decoded token renders no clause rather than being injected into
  /// the display line.
  static const Set<String> _swingRenderedEndFacings = {
    'out',
    'up',
    'down',
    'along',
  };

  /// The DISPLAY-ONLY " facing …" clause a swing appends for a non-default
  /// [endFacing] (issue #543), or the empty string for the default `in`, an
  /// unknown token, or a non-String value. The wording reuses
  /// [displayFacingPhrases] ("up the hall" / "down the hall" / "out of the set" /
  /// "along the set").
  static String _swingEndFacingClause(Object? endFacing) {
    if (endFacing is! String || !_swingRenderedEndFacings.contains(endFacing)) {
      return '';
    }
    return ', end facing ${_gateFacingPhrase(endFacing)}';
  }

  /// ContraDB `libfigure` down/up-the-hall ender wording
  /// (`param.js` `stringParamDownTheHallEnder`), keyed by our taxonomy token.
  /// `none` is intentionally absent (renders no clause). `bendTheLine` is a
  /// CallersBox-origin ender absent from ContraDB, so it uses CallersBox's
  /// "bend the line" wording (`docs/research/callersbox.md`). `face` (v41,
  /// #2911), also CallersBox-origin, is absent too: its clause names a dancer,
  /// so [_summarySuffix] builds it, as it does the two right-hand-high
  /// enders' (v42).
  static const Map<String, String> _hallEnderLabels = {
    'turnCouple': 'turn as a couple',
    'turnAlone': 'turn alone',
    'circle': 'bend into a ring',
    'cozy': 'form a cozy line',
    'cloverleaf': 'bend into a cloverleaf',
    'threadNeedle': 'thread the needle',
    'slidingDoors': 'slide doors',
    'bendTheLine': 'bend the line',
  };

  /// ContraDB `libfigure` hey-length wording is emitted inline by
  /// [_summarySuffix] (compact parenthetical on screen, "half hey"/"full hey"
  /// or the "until…" clause when spoken), so no lookup table is needed here.

  /// DISPLAY-ONLY: the single template param, per move, whose value is omitted
  /// when it equals the silenced value — the move's taxonomy default when
  /// [value] is `null`, else the literal given. Mirrors ContraDB's per-param
  /// `stringParamSetDirectionSilencingDefault(<default>)`
  /// (`app/javascript/libfigure/param.js` @13f38a5) for the `where`
  /// (set direction) params, and the `facing`/`march_forward` "forward" default
  /// for the hall moves. A non-silenced value still renders. `cross_trails` is
  /// intentionally absent — it is out of PR1 scope. `pass_through`'s default
  /// direction silencing is handled by its `_displayBaseRenderers` entry (which
  /// also handles the shoulder), so it is intentionally absent here. The
  /// canonical render is never affected (it keeps `everyone down the hall
  /// forward`, `pull by along right`, etc.).
  static const Map<String, ({String param, String? value})>
  _silencedDefaultParams = {
    // ContraDB set_direction_along → silences 'along'. Since taxonomy v35
    // `pull_by.where` DEFAULTS to the `unspecified` sentinel (which renders
    // as nothing on its own), while the v35 sweep synthesised an explicit
    // `where: along` onto every migrated `pull_by_direction`; so the silenced
    // value here is the literal `along`, not the spec default.
    'pull_by': (param: 'where', value: 'along'),
    // ContraDB set_direction_across/acrossish → silences default 'across'.
    'right_left_through': (param: 'where', value: null),
    'chain': (param: 'where', value: null),
    'promenade': (param: 'where', value: null),
    // A square's promenade goes counter-clockwise unless the source says
    // otherwise (ADR-007 §12.4), so only a clockwise one says which way.
    'sq_promenade': (param: 'direction', value: null),
    // ContraDB march_forward → silences the "forward" facing default.
    'down_the_hall': (param: 'facing', value: null),
    'up_the_hall': (param: 'facing', value: null),
  };

  /// DISPLAY-ONLY: moves whose `who` subject is omitted when it equals the
  /// move's `who` default. Mirrors ContraDB `upOrDownTheHallWords`
  /// (`who === "everyone" ? "" : swho`) for the hall moves, ContraDB's
  /// `everyone`-omitting subject rendering for `turn_alone`/`rory_o_more`, and
  /// star_promenade's subject omission (ContraDB drops the gentlespoons subject
  /// there). This omission is NOT generalized to other subjects. A non-default
  /// `who` still renders.
  ///
  /// **star_promenade's entry no longer describes a ROLE-subject omission**
  /// (taxonomy v26, #843). Its `who` now means the dancer you PICK UP on the
  /// side, so the norm for a Caller's Box import is a RELATIONSHIP value
  /// (`neighbors`/`partners`) — which is non-default and therefore renders.
  /// The `role1s` default it silences is the residue of the old ContraDB
  /// reading rather than the common case. ContraDB star promenades import as
  /// this move again since taxonomy v41 (#2789), but with `who: unspecified`
  /// (ContraDB never says whom the dancers pick up), which renders as nothing
  /// whatever this set says; their subject is shown as the center instead
  /// ([_summarySuffix]). The entry is kept so a figure that really does carry
  /// the default subject renders as it always did.
  static const Set<String> _omitDefaultSubject = {
    'down_the_hall',
    'up_the_hall',
    'turn_alone',
    'rory_o_more',
    'star_promenade',
  };

  /// DISPLAY-ONLY built-in move-name overrides applied when the active dialect
  /// supplies no substitution, so the wording surfaces even under the
  /// canonical/identity dialect. `%S` expands to the figure's shoulder/hand
  /// side (see [_applyMoveSubstitution]). ContraDB `gyreWords` renders the
  /// shoulder via the same `%S` expansion (`neighbor right shoulder round`).
  /// The canonical render keeps the bare `{move}` display name.
  static const Map<String, String> _displayMoveNameOverrides = {
    'shoulder_round': '%S shoulder round',
    // ContraDB `figureGenericWords` always emits every non-who/bal/beats param,
    // so the shoulder appears unconditionally. `%S` expands to the side word
    // ("right" / "left" / "*"); ContraDB `stringParamShoulders` appends
    // "shoulders" making "right shoulders" etc. The canonical render keeps the
    // bare `{move}` display name (template: `{who} {move}`).
    'pass_by': 'pass by %S shoulders',
  };

  /// DISPLAY-ONLY word order for moves whose `renderTemplate` reads well as
  /// search text but not as a call. Each entry holds exactly the slots of the
  /// move's `renderTemplate`, rearranged, so the slots are computed as before
  /// and only their order changes; the canonical render keeps
  /// `renderTemplate`, so the FTS/dedupe text is unchanged and needs no index
  /// rebuild.
  static const Map<String, String> _displayRenderTemplates = {
    // The hand belongs to the pull, and a direction follows it: "pull by right
    // across", not "pull by across right" (canonical: `{who} {move} {where}
    // {hand}`).
    'pull_by': '{who} {move} {hand} {where}',
  };

  /// DISPLAY-ONLY singular forms for the positional dancer-set vocabulary that
  /// otherwise humanizes to a `partner`/`neighbor`/`shadow` plural. A figure's
  /// subject reads as a singular dancer in display (`neighbors` → `neighbor`),
  /// while the canonical render keeps the plural token — except a subject a
  /// plural verb agrees with, which stays plural ("neighbors take right
  /// hands"; [_displaySubject]'s `plural`). Role tokens
  /// (`role1s`/`role2s`) and the group tokens `everyone`/`ones`/`twos`/
  /// `threes`/`fours`/`centers`/`firstCorners`/`secondCorners`/`sameRoles` are
  /// intentionally absent — they are never singularized.
  static const Map<String, String> _singularDancerSets = {
    'partners': 'partner',
    'neighbors': 'neighbor',
    'shadows': 'shadow',
    'secondShadows': 'second shadow',
    'prevNeighbors': 'prev neighbor',
    'nextNeighbors': 'second neighbor',
    'thirdNeighbors': 'third neighbor',
    'fourthNeighbors': 'fourth neighbor',
    // v41 (#2907).
    'fifthNeighbors': 'fifth neighbor',
    'oppositeNeighbors': 'opposite neighbor',
    'trailBuddies': 'trail buddy',
    'prevPartners': 'prev partner',
    'nextPartners': 'next partner',
    'thirdPartners': 'third partner',
    'fourthPartners': 'fourth partner',
    'fifthPartners': 'fifth partner',
  };

  /// The words a `custom` formation (taxonomy v41: a forward and back's,
  /// #2808, or a balance's shape, #2809, via [_balanceShapeWords]) shows in
  /// the formation's place, on one line, as a text param renders,
  /// with its role tokens in [dialect]'s words as a custom figure's text has
  /// them ([renderFreeText]: the Caller's Box importer stores `role2s` for
  /// its `Women`); empty when it states none, so the line is the move alone
  /// rather than the word "custom".
  String _customFormationWords(Map<String, Object?> params, Dialect dialect) {
    final words = statedFormationText(params);
    if (words == null) return '';
    return renderFreeText(
      sanitizeImportedText(
        words.replaceAll(_lineBreaks, ' '),
        allowLineBreaks: false,
      ),
      dialect,
    );
  }

  /// A balance's shape (contra v41, ECD v2; #2809) as [balanceFormationWords]
  /// words it, except that a `custom` shape's words are shown as a forward and
  /// back's are ([_customFormationWords]): on one line, with their role tokens
  /// in [dialect]'s words.
  String _balanceShapeWords(Map<String, Object?> params, Dialect dialect) =>
      params[balanceFormationParam] == balanceFormationCustom
      ? _customFormationWords(params, dialect)
      : balanceFormationWords(params);

  /// The display base renderer for [figure], whose move resolves to [def].
  ///
  /// `long_lines` takes none although `forward_and_back`, its target since
  /// taxonomy v39, has one: it keeps the line it had as a move, "long lines"
  /// from its template with the direction added by [renderSummary]. Nor does
  /// `pass_by` (v40), whose target is `pass_through`, nor `balance_the_ring`
  /// (v41), whose target is `balance`.
  ///
  /// `hand_cast` (taxonomy v40), an alias of `gate` listed as a move, takes
  /// `gate`'s renderer under its own id and name, so it reads "hand cast" with
  /// a gate's wording around it ("neighbor hand cast ½ to face up"), and a
  /// dialect's name for it, never one for `gate`, applies.
  static _DisplayBaseRenderer? _displayBaseFor(Figure figure, MoveDef def) {
    // `pass_by` (an alias of `pass_through` since v40) likewise keeps the
    // line it had as a move: its template with "pass by %S shoulders". So
    // does `balance_the_ring` (an alias of `balance` since v41): its pins
    // are its name, "balance the ring", which the balance line would say
    // again ("everyone balance in a ring").
    if (figure.move == 'long_lines' ||
        figure.move == 'pass_by' ||
        figure.move == 'balance_the_ring') {
      return null;
    }
    final base = _displayBaseRenderers[def.id];
    if (figure.move != 'hand_cast' || base == null) return base;
    final aliasId = figure.move;
    return (r, def, params, dialect, verbose, decimals) => base(
      r,
      MoveDef(
        id: aliasId,
        displayName:
            r.taxonomy.aliases[aliasId]?.displayName ?? def.displayName,
        params: def.params,
        renderTemplate: def.renderTemplate,
      ),
      params,
      dialect,
      verbose,
      decimals,
    );
  }

  /// DISPLAY-ONLY base-line renderers that adopt ContraDB `libfigure`
  /// (`app/javascript/libfigure/figure.js` @13f38a5) `words()` sentence
  /// structure verbatim for moves whose display wording is a base-line
  /// restructure (not a trailing suffix). Consulted in [_render] only when
  /// `!forCanonical`; the canonical render keeps expanding `renderTemplate`, so
  /// the dedupe/FTS text stays byte-for-byte stable. Dancer/role tokens map
  /// through [_displayDancer] (dialect-aware + PR1 singularization), or
  /// [_displayGroup] where a plural verb agrees with them; move names through
  /// [_renderMoveName].
  static final Map<String, _DisplayBaseRenderer> _displayBaseRenderers = {
    // Forward and back (taxonomy v39): the formation, then the direction,
    // as long lines reads in its summary: "lines of three forward & back",
    // "in a ring forward" when `goBack` is false. The direction is part of
    // the terse line here, so [renderSummary] appends nothing. A dialect name
    // for the move replaces "forward & back"; "forward" alone is a direction
    // word, not the move's name, and is never substituted.
    'forward_and_back': (r, def, params, dialect, verbose, decimals) {
      // A `custom` formation (taxonomy v41, #2808) reads its words in the
      // formation's place: "lines of eight forward & back".
      final formation = params['formation'] == forwardAndBackCustomFormation
          ? r._customFormationWords(params, dialect)
          : r._renderValue(
              'formation',
              params['formation'],
              def.params['formation'],
              dialect,
              verbose,
              decimals,
              false,
            );
      final move = params['goBack'] == false
          ? 'forward'
          : r._renderMoveName(
              def.id,
              verbose ? def.displayName : 'forward & back',
              params,
              dialect,
            );
      return _displayTemplate({
        'formation': formation,
        'move': move,
      }, '{formation} {move}');
    },
    // A square's forward and back (ADR-007 §12.4) reads as contra's does:
    // "heads forward" when `goBack` is false. A dialect name for the move
    // replaces "forward and back" only.
    'sq_forward_and_back': (r, def, params, dialect, verbose, decimals) {
      final move = params['goBack'] == false
          ? 'forward'
          : r._renderMoveName(def.id, def.displayName, params, dialect);
      return _displayTemplate({
        'who': r._subjectWho(params, dialect),
        'move': move,
      }, '{who} {move}');
    },
    // Swing (issue #543). Reproduces the terse `{who} {prefix} {move}` line
    // (byte-identical to the template expansion) and appends an ending-facing
    // clause ONLY when `endFacing` is non-default. The default `in` (across)
    // renders exactly as before — no clause — so the overwhelming majority of
    // swings stay uncluttered. The clause is DISPLAY-ONLY (this map is consulted
    // only when `!forCanonical`), so the canonical render keeps expanding
    // `renderTemplate` (which omits `endFacing`) and stays byte-for-byte stable.
    // `endFacing` is allow-listed here (out/up/down/along); `in`, an unknown token, or
    // a non-String value all render NO clause (never injected), consistent with
    // the taxonomy's tolerant-decode contract.
    'swing': (r, def, params, dialect, verbose, decimals) {
      final swho = r._subjectWho(params, dialect);
      final prefixRaw = params['prefix'];
      final prefix = _renderPrefix(
        prefixRaw is String ? prefixRaw : 'none',
        verbose,
      );
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      // Join with spaces exactly like the `{who} {prefix} {move}` template;
      // The assembler collapses the runs (and an empty `none` prefix) and handles
      // the subject sentinel, so the `in` case matches today verbatim.
      return _displayTemplate({
        'who': swho,
        'prefix': prefix,
        'move': move,
        'end_facing': _swingEndFacingClause(params['endFacing']),
      }, '{who} {prefix} {move}{end_facing}');
    },
    // Balance (#2810): the terse `{who} {move}` line, with the stated hand
    // after it ("neighbor balance right hand"). `balance.hand` (taxonomy v25)
    // is not in the move's `renderTemplate`, so this is DISPLAY-ONLY and
    // `renderCanonical` (the persisted FTS/dedupe text) is unchanged. The
    // `unspecified` default — most balances state no hand — renders no
    // clause, so an unstated hand reads exactly as before. Any other value
    // humanizes, surfacing malformed data rather than hiding it. The slot
    // holds the bare side, so a dialect wording can phrase it its own way
    // (`[with {hand} hands]`).
    //
    // The shape (taxonomy v41, #2809) follows the hand ("everyone balance
    // right hand in a star"), worded as on the canonical line.
    'balance': (r, def, params, dialect, verbose, decimals) {
      final hand = params['hand'];
      return _displayTemplate({
        'who': r._subjectWho(params, dialect),
        'move': r._renderMoveName(def.id, def.displayName, params, dialect),
        'hand': _isUnspecified(hand) ? '' : _displayScalar(hand),
        'formation': r._balanceShapeWords(params, dialect),
      }, '{who} {move}[ {hand} hand][ {formation}]');
    },
    // Give-and-take's `give` flag changes the spoken move name. The canonical
    // template keeps the full "give & take" vocabulary; display omits "give &"
    // for take-only figures.
    'give_and_take': (r, def, params, dialect, verbose, decimals) {
      final who = r._subjectWho(params, dialect);
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final verb = params['give'] == false ? 'take' : move;
      final whom = r._displaySubject(params['whom'], dialect);
      return _displayTemplate({
        'who': who,
        'move': move,
        'verb': verb,
        'whom': whom,
      }, '{who} {verb} {whom}');
    },
    // ContraDB's figure-eight wording puts the fraction before the move and
    // expands above/below into the direction plus the opposite pair.
    'figure_8': (r, def, params, dialect, verbose, decimals) {
      final who = r._subjectWho(params, dialect);
      final half = r._renderFraction(
        'fraction',
        params,
        def.params['fraction'],
        dialect,
        verbose,
        decimals,
      );
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final direction = params['where'];
      final directionWho = params['who'] ?? def.params['who']?.defaultValue;
      final directionClause = switch (direction) {
        'above' => 'up between ${r._invertPair(directionWho, dialect)}',
        'below' => 'down between ${r._invertPair(directionWho, dialect)}',
        'across' => 'across',
        null || 'none' || ParamVocab.unspecified => '',
        _ => _displayChoice(direction),
      };
      final lead = params['lead'] == 'onesRole2'
          ? ''
          : r._displaySubject(params['lead'], dialect);
      // A double figure 8 (`double`): "ones lead a double half figure 8 up
      // between twos, twos cast down the outside". The cast mirrors the first
      // pass (up -> down, down -> up) and names the same pair the between
      // clause does, `others` included; across casts "to follow". With no
      // direction stated there is nothing to mirror, so no cast clause.
      final isDouble = params['double'] == true;
      final castWay = switch (direction) {
        'above' => 'down the outside',
        'below' => 'up the outside',
        'across' => 'to follow',
        _ => '',
      };
      final cast = isDouble && castWay.isNotEmpty
          ? '${r._invertPair(directionWho, dialect)} cast $castWay'
          : '';
      return _displayTemplate({
        'who': who,
        'double': isDouble ? 'lead a double' : '',
        'half': half,
        'move': move,
        'direction': directionClause,
        'cast': cast,
        'lead': lead.isEmpty ? '' : '$lead leading',
      }, '{who} {double} {half} {move} {direction}[, {cast}][, {lead}]');
    },
    // The unified gate (taxonomy v22 — was ContraDB `gate` + TCB
    // `rotation_gate`). Word order, preserved from both predecessors:
    //   * `mirror` reads as a modifier BEFORE the move name ("mirror gate");
    //     clockwise/counterclockwise read AFTER it ("gate counterclockwise").
    //   * the object dancers sit right after the move name, as ContraDB's
    //     `gateWords` does (`words(ssubject, smove, sobject, "to face", …)`).
    //   * the ending facing is the STORED `endFacing`, rendered in ContraDB's
    //     own "to face …" wording. It is no longer derived: the withdrawn
    //     `gateEndFacing` computed from a nominal `in` start orientation and so
    //     claimed "to face out of the set" for every 1/2 gate, including after
    //     a down-the-hall where the answer is "up" (see gate_facing.dart).
    // Every slot is `unspecified` unless its source stated it, and an
    // unspecified slot renders NOTHING — so a ContraDB gate reads "ones gate
    // neighbors to face up the hall" and a TCB gate reads "neighbor mirror gate
    // once", each byte-identical to what its own predecessor move produced.
    // Canonical render is unaffected (it keeps expanding the template).
    'gate': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      // Grammatical subject: ContraDB's `who` (the side that extends a hand and
      // backs up) when stated, else TCB's `pair` (the pairing you gate with).
      // They are different axes, so whichever the source filled leads the line
      // and the other — normally absent — falls through to the object slot.
      final whoRaw = params['who'];
      final pairRaw = params['pair'];
      final whoLeads = !_isUnspecified(whoRaw) && whoRaw != null;
      final swho = r._subjectToken(
        whoLeads ? whoRaw : pairRaw,
        dialect,
        omitUnspecified: true,
      );
      final whomRaw = params['whom'];
      final hasWhom = !_isUnspecified(whomRaw) && whomRaw != null;
      // ContraDB's grammar puts the object straight after the move — but that
      // only reads as "the side that walks forward" when a subject precedes it
      // ("ones gate neighbors"). A TCB gate names the pairing instead, so
      // "neighbor gate ones" would be ambiguous; there the forward-walking side
      // is stated explicitly as a trailing clause, mirroring the source's own
      // "(ones forward)" wording.
      final objects = [
        if (whoLeads && !_isUnspecified(pairRaw) && pairRaw != null)
          r._displaySubject(pairRaw, dialect),
        if (whoLeads && hasWhom) r._displaySubject(whomRaw, dialect),
      ].where((s) => s.isNotEmpty).join(' ');
      final forwardClause = (!whoLeads && hasWhom)
          ? ', ${r._displaySubject(whomRaw, dialect)} forward'
          : '';
      final directionRaw = params['direction'];
      // An unexpected direction value humanizes after the move (surfacing
      // malformed data) rather than silently vanishing.
      final direction = _displayChoice(directionRaw);
      final turnRaw = params['travel'];
      final turn = turnRaw is num
          ? (verbose
                ? _formatRotationVerbose(turnRaw)
                : _formatRotation(turnRaw, decimals: decimals))
          : _isUnspecified(turnRaw)
          ? ''
          : _displayScalar(turnRaw);
      final modifier = direction == 'mirror' ? 'mirror ' : '';
      final renderedDirection = direction == 'mirror' ? '' : direction;
      final faceRaw = params['endFacing'];
      // Allow-listed exactly like `swing.endFacing` (v16): an unknown or
      // tolerantly-decoded token renders NO clause rather than being injected
      // into the line as "to face <garbage>". A facing is a closed cardinal
      // vocabulary, so surfacing a bad value here would read as choreography.
      final facingClause = (faceRaw is String && gateFacings.contains(faceRaw))
          ? ' to face ${_gateFacingPhrase(faceRaw)}'
          : '';
      // The forward clause starts with a comma, so append it to the assembled
      // head rather than after a template separator. This keeps it adjacent to
      // whichever slot was rendered last.
      final head = [
        swho,
        '$modifier$move',
        objects,
        renderedDirection,
        turn,
      ].where((slot) => slot.isNotEmpty).join(' ');
      return _displayTemplate({
        'head': head,
        // Keep these slots for persisted dialect wording templates. The default
        // template uses `head` so a comma-prefixed forward clause is adjacent
        // to the final rendered slot, but user templates still expand legacy
        // placeholders independently.
        'subject': swho,
        'modifier': modifier,
        'move': move,
        'objects': objects,
        'direction': renderedDirection,
        'turn': turn,
        'forward': forwardClause,
        'facing': facingClause,
      }, '{head}{forward}{facing}');
    },
    // The Caller's Box's standalone courtesy turn (taxonomy v23). Maintainer's
    // stated wording, verbatim:
    //   {who} courtesy turn {whom, when present} {direction, when not
    //   clockwise} {"to face" + endFacing, when set}
    // That was v23's reading; since v37 the silenced direction is the new
    // default, `counterclockwise` (see below).
    // A `renderTemplate` cannot express those conditionals, so the canonical
    // (dedupe/FTS) render keeps expanding the flat template — byte-stability of
    // the canonical text is therefore untouched by anything here — and the
    // conditional wording lives on this DISPLAY-ONLY path, exactly as the
    // merged `gate`'s "to face …" clause does.
    //
    // `counterclockwise` is silenced because it is the ordinary courtesy turn
    // (the taxonomy default since v37), so printing it would add a word to
    // nearly every courtesy turn while distinguishing nothing. `clockwise` —
    // the mirrored turn, chiefly after a role1s' chain — is the unusual one
    // and always shown. An unexpected value is surfaced rather than silently
    // vanishing, mirroring `gate`.
    //
    // `endFacing` renders in ContraDB's "to face …" idiom, but the value it
    // names is a DANCER (`face N2` → "to face second neighbor"), not one of the
    // cardinals `swing.endFacing`/`gate.endFacing` use — see the taxonomy
    // param comment. It therefore goes through `_displaySubject`
    // (dialect-aware), never `_gateFacingPhrase`.
    'courtesy_turn': (r, def, params, dialect, verbose, decimals) {
      final swho = r._subjectWho(params, dialect);
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final whomRaw = params['whom'];
      final whom = (!_isUnspecified(whomRaw) && whomRaw != null)
          ? r._displaySubject(whomRaw, dialect)
          : '';
      final directionRaw = params['direction'];
      final direction = (directionRaw == 'counterclockwise')
          ? ''
          : _displayChoice(directionRaw);
      final facingRaw = params['endFacing'];
      final facing = (!_isUnspecified(facingRaw) && facingRaw != null)
          ? ' to face ${r._displaySubject(facingRaw, dialect)}'
          : '';
      // The assembler collapses the whitespace runs an empty slot leaves behind,
      // so the all-defaults line reads "partner courtesy turn".
      return _displayTemplate({
        'who': swho,
        'move': move,
        'whom': whom,
        'direction': direction,
        'facing': facing,
      }, '{who} {move} {whom} {direction}{facing}');
    },
    // Contra's cast (taxonomy v40, issue #770). The maintainer's wording, given
    // as a rough template rather than a rule:
    //   {who} cast {back | back {direction} | {direction}} {places} places
    //   [around {whom}] [to {destination}]
    // An unstated direction reads "cast back"; a shoulder (`left`/`right`)
    // reads "cast back left"/"cast back right", even when it is the dancers'
    // role's usual one (the maintainer's ruling: unlike a chain's hand, it is
    // never left unsaid); `up`/`down` read bare. A cast of 0 places, a loop
    // (v41), drops the "back": "larks cast left" (the maintainer, 2026-12-12).
    // The canonical render keeps expanding the flat template, so search and
    // dedupe see the stored token ("cast right") rather than this wording.
    'cast': (r, def, params, dialect, verbose, decimals) {
      final swho = r._subjectToken(
        params['who'],
        dialect,
        omitUnspecified: true,
      );
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final directionRaw = params['direction'];
      final placesRaw = params['places'];
      final whomRaw = params['whom'];
      final hasWhom = !_isUnspecified(whomRaw) && whomRaw != null;
      // The loop line is only the shape the parsers read back as one: a side,
      // and no one to go around or place to go to. Any other cast of 0 places
      // (only the editor makes one) shows its count, "cast up 0 places", so
      // its display still reads back as itself (the agent's call).
      final loop =
          placesRaw == 0 &&
          (directionRaw == 'left' || directionRaw == 'right') &&
          !hasWhom &&
          castDestinationPhrase(params['destination']).isEmpty;
      final direction = switch (directionRaw) {
        'up' || 'down' => directionRaw as String,
        'left' || 'right' when loop => directionRaw as String,
        'left' || 'right' => 'back $directionRaw',
        // An unexpected value is surfaced after "back" rather than dropped.
        _ when _isUnspecified(directionRaw) || directionRaw == null => 'back',
        _ => 'back ${_displayScalar(directionRaw)}',
      };
      final places = placesRaw is int && !loop ? _formatPlaces(placesRaw) : '';
      final around = hasWhom
          ? 'around ${r._displaySubject(whomRaw, dialect)}'
          : '';
      final destination = castDestinationPhrase(params['destination']);
      return _displayTemplate({
        'who': swho,
        'move': move,
        'direction': direction,
        'places': places,
        'around': around,
        'destination': destination,
      }, '{who} {move} {direction} {places} {around} {destination}');
    },
    // The side belongs to the verb: "slide left along set", not the canonical
    // "slide along set left". The taxonomy's name is spelled out around the
    // side, so `{move}` is not in this template; a dialect that renames the
    // move keeps its own name whole, with the side after it ("sashay left"),
    // as before. Custom wordings start from `{move} {slide}`
    // ([_moveWordingSeedTemplates]).
    'slide_along_set': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final slide = r._renderValue(
        'slide',
        params['slide'],
        def.params['slide'],
        dialect,
        verbose,
        decimals,
        false,
      );
      return _displayTemplate(
        {'move': move, 'slide': slide},
        dialect.moves.containsKey(def.id)
            ? '{move} {slide}'
            : 'slide {slide} along set',
      );
    },
    // ContraDB `zigZagWords`: words(twho, "zig", sspin, "zag", return_sspin, …).
    // The zag direction is the mirror of the zig (`slide`) direction. ContraDB
    // omits the partners subject; per the ratified decision we instead surface
    // it as a trailing "with <subject>" (singular, per PR1). The ender clause is
    // appended separately by [_summarySuffix], so it follows the destination.
    //
    // v41 (#2705): each place beyond the first adds one more alternating word
    // after the zag, in `{more}` ("zig left" for two places), and a stated
    // `destination` reads "to <dancers>" after the subject, in
    // `{destination}`: "zig left zag right zig left with partner to third
    // neighbors". One place with no destination, every figure stored before
    // v41, leaves both slots empty and reads as it always has.
    'zig_zag': (r, def, params, dialect, verbose, decimals) {
      final turnRaw = params['slide'];
      final turn = turnRaw is String
          ? turnRaw
          : turnRaw == null
          ? 'left'
          : _humanize(turnRaw.toString());
      final zag = turn == 'left'
          ? 'right'
          : turn == 'right'
          ? 'left'
          : turn;
      final swho = r._displaySubject(params['who'], dialect);
      // Omit the "with <subject>" suffix entirely when the subject renders
      // empty — never emit a dangling "with".
      final suffix = swho.isEmpty ? '' : ' with $swho';
      final placesRaw = params['places'];
      final destRaw = params['destination'];
      final destination = destRaw == null || _isUnspecified(destRaw)
          ? ''
          : 'to ${destRaw is String ? r._displayGroup(destRaw, dialect) : _displayScalar(destRaw)}';
      // Half a place (#2919) is a veer: one slide and no zag, "veer left
      // with partner", the way The Caller's Box and callers say it.
      if (placesRaw == halfPlaceValue) {
        return _displayTemplate({
          'turn': turn,
          'zag': zag,
          'more': '',
          'with': suffix,
          'destination': destination,
        }, 'veer {turn}{with} {destination}');
      }
      final places = placesRaw is int ? placesRaw : 1;
      final more = [
        // Word i (0 the zig, 1 the zag) slides `turn` when even, else `zag`.
        for (var i = 2; i <= places; i++) i.isEven ? 'zig $turn' : 'zag $zag',
      ].join(' ');
      return _displayTemplate({
        'turn': turn,
        'zag': zag,
        'more': more,
        'with': suffix,
        'destination': destination,
      }, 'zig {turn} zag {zag} {more}{with} {destination}');
    },
    // ContraDB `slice` has no `words` fn → `figureGenericWords` over its labels:
    // words(smove, sslide, sincrement, sreturn). `slice_increment` couple→"",
    // dancer→"one dancer" (`stringParamSliceIncrement`); `slice_return`
    // straight→"and straight back", diagonal→"and diagonal back", none→""
    // (`stringParamSliceReturn`). Unknown non-null by/return values humanize
    // (surfacing malformed data) rather than rendering as the empty default.
    'slice': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final slideRaw = params['slice'];
      final slide = slideRaw is String
          ? slideRaw
          : slideRaw == null
          ? 'left'
          : _humanize(slideRaw.toString());
      final by = params['by'];
      final byWord = by == null || by == 'couple'
          ? ''
          : by == 'dancer'
          ? 'one dancer'
          : _humanize(by.toString());
      final ret = params['return'];
      final retWord = ret == null || ret == 'none'
          ? ''
          : ret == 'straight'
          ? 'and straight back'
          : ret == 'diagonal'
          ? 'and diagonal back'
          : _humanize(ret.toString());
      return _displayTemplate({
        'move': move,
        'slide': slide,
        'by': byWord,
        'return': retWord,
      }, '{move} {slide} {by} {return}');
    },
    // ContraDB `madRobinWords`: words(smove, tangle, comma, srole, "in front"),
    // tangle = angle !== 360 && sangle + " around". Our `travel` is a rotation
    // (1.0 == 360° == once), so the "<turn> around" clause is shown only for a
    // non-default turn (formatted via our rotation vocabulary — an approximation
    // of ContraDB's degrees wording).
    //
    // v20 (#295) layers The Caller's Box's two extra facts on top, each shown
    // only when the source stated it (the `unspecified` sentinel renders
    // nothing, so a ContraDB import is unchanged): the rotation `direction`
    // right after the move name, and the "around <whom>" target folded INTO the
    // turn clause — so TCB's "Mad robin clockwise 1 & 1/2 around neighbor"
    // reads back as "mad robin clockwise 1½ around neighbor" when TCB leaves
    // the in-front role unspecified.
    // rather than doubling the word "around".
    'mad_robin': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      // A mirror reads before the name ([_renderMoveName]), not after it.
      final dir = params['direction'] == mirrorSide
          ? ''
          : _displayChoice(params['direction']);
      final dirWord = dir.isEmpty ? '' : ' $dir';
      final turn = params['travel'];
      final turnWord = (turn is num && turn != 1.0)
          ? (verbose
                ? _formatRotationVerbose(turn)
                : _formatRotation(turn, decimals: decimals))
          : '';
      final swhom = _isUnspecified(params['whom'])
          ? ''
          : r._displaySubject(params['whom'], dialect);
      // "<turn> around <whom>" — either side may be absent; when BOTH are the
      // clause is dropped entirely (never a bare dangling "around").
      final around = (turnWord.isEmpty && swhom.isEmpty)
          ? ''
          : ' ${[turnWord, 'around', swhom].where((p) => p.isNotEmpty).join(' ')}';
      // Render the in-front subject only when it is supplied; the explicit
      // unspecified sentinel is omitted so an import cannot invent a role.
      final swho = r._subjectToken(
        params['who'],
        dialect,
        omitUnspecified: true,
      );
      // Only emit the comma + "<subject> in front" when the subject renders
      // non-empty (never "mad robin, " with nothing after it).
      final subject = swho.isEmpty ? '' : ', $swho in front';
      return _displayTemplate({
        'move': move,
        'direction': dirWord,
        'around': around,
        'subject': subject,
      }, '{move}{direction}{around}{subject}');
    },
    // ContraDB `revolvingDoorWords`: words(smove, " - ", ssubject, "take",
    // shand, "hands and drop off", sobject, "on other side"). The subject
    // stays plural to agree with "take" (role2s, or `neighbors` rather than
    // `neighbor`); the object (partners) singularizes per PR1. Unknown non-null
    // who/whom/hand values humanize (surfacing malformed data) rather than
    // blanking out. This base line already carries the
    // drop-off outcome, so [_summarySuffix] no longer appends its own clarifier.
    'revolving_door': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final swho = r._displaySubject(params['who'], dialect, plural: true);
      final hand = _displayScalar(params['hand']);
      final swhom = r._displaySubject(params['whom'], dialect);
      return _displayTemplate({
        'move': move,
        'who': swho,
        'hand': hand,
        'whom': swhom,
      }, '{move} - {who} take {hand} hands and drop off {whom} on other side');
    },
    // ContraDB `boxCirculateWords`: words(sbal, smove, "-", words(ssubject,
    // "cross while", invertPair(subject), "loop", sspin)). The leading balance
    // is NOT baked in here — it is composed by `renderSummary` via
    // [_balancePlacement]`[box_circulate] = leading` (PR2's default-shown-balance
    // handling), so `render()` shows the bare "box circulate - … cross while …
    // loop right" and only the summary prepends "balance &". `who` defaults to
    // role2s, so the loop pair renders role1s. An explicitly authored partners
    // subject remains outside the invert domain and renders "others"
    // (ContraDB's own empty-subject fallback).
    'box_circulate': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final swho = r._subjectToken(params['who'], dialect, plural: true);
      final other = r._invertPair(params['who'], dialect);
      final hand = _displayScalar(params['hand']);
      return _displayTemplate({
        'move': move,
        'who': swho,
        'other': other,
        'hand': hand,
      }, '{move} - {who} cross while {other} loop {hand}');
    },
    // ContraDB `crossTrailsWords`: words(smove, "-", sfirst_who, sfirst_dir,
    // sfirst_shoulder + ",", ssecond_who, ssecond_dir, ssecond_shoulder). The
    // second dir/shoulder are the fixed structural inverse of the first
    // (across<->"along the set"; right<->left shoulders). Shoulders render in
    // full after "passing" ("passing right shoulders"), so a direction before
    // them never reads as their side ("on right diagonal passing right
    // shoulders").
    'cross_trails': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final swho = r._displaySubject(params['who'], dialect);
      final swho2 = r._displaySubject(params['who2'], dialect);
      final dir = params['where'];
      final firstDir = dir == null
          ? ''
          : dir == 'across' || dir == 'along' || dir == '*'
          ? '${_humanize(dir.toString())} the set'
          : _displayDirection(dir);
      final secondDir = dir == 'across'
          ? 'along the set'
          : dir == 'along'
          ? 'across the set'
          : dir == '*'
          ? '* the set'
          : '';
      final sh = params['shoulder'];
      final firstShoulder = sh == null
          ? ''
          : 'passing ${_humanize(sh.toString())} shoulders';
      final otherSh = sh == 'right'
          ? 'left'
          : sh == 'left'
          ? 'right'
          : null;
      final secondShoulder = otherSh == null
          ? ''
          : 'passing $otherSh shoulders';
      final firstPart = [
        swho,
        firstDir,
        firstShoulder,
      ].where((s) => s.isNotEmpty).join(' ');
      final secondPart = [
        swho2,
        secondDir,
        secondShoulder,
      ].where((s) => s.isNotEmpty).join(' ');
      final body = secondPart.isEmpty ? firstPart : '$firstPart, $secondPart';
      return _displayTemplate({
        'move': move,
        'body': body,
      }, '{move}[ - {body}]');
    },
    // ContraDB `poussetteWords`: words(shalf_or_full, smove, "-", swho, "pull",
    // swhom, tturn). tturn: turn truthy (clockwise) -> "back then left", falsy
    // (counterclockwise) -> "back then right", "*"" -> "back then *". The
    // half/full fraction word leads the clause.
    'poussette': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      // The same fraction words as figure 8, verbose included (#2120: this
      // line used to humanize the raw token, "three quarter poussette").
      final half = r._renderFraction(
        'fraction',
        params,
        def.params['fraction'],
        dialect,
        verbose,
        decimals,
      );
      final swho = r._displaySubject(params['who'], dialect, plural: true);
      final swhom = r._displaySubject(params['whom'], dialect);
      final turn = params['direction'];
      final turnWord = turn == 'clockwise'
          ? 'back then left'
          : turn == 'counterclockwise'
          ? 'back then right'
          : turn == '*'
          ? 'back then *'
          : '';
      final pullClause = swhom.isEmpty ? 'pull' : 'pull $swhom';
      return _displayTemplate({
        'half': half,
        'move': move,
        'who': swho,
        'pull': pullClause,
        'turn': turnWord,
      }, '{half} {move} - {who} {pull} {turn}');
    },
    // ContraDB `facingStarWords`: words(smove, sturn, splaces, "with", swho,
    // "putting their", shand, "hands in and backing up"). No leading subject.
    // The hand word is DERIVED from the turn (ContraDB: turn truthy/clockwise ->
    // "left", counterclockwise/false -> "right"). The turn word itself is our
    // own spinDirection vocabulary via [_displayScalar] ("clockwise" /
    // "counterclockwise") — matching the canonical text and every other spin
    // render — rather than ContraDB's hyphenated "counter-clockwise" spelling;
    // the default (clockwise) is identical either way.
    'facing_star': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final turn = params['direction'];
      final turnWord = _displayScalar(turn);
      final hand = turn == 'counterclockwise'
          ? 'right'
          : turn == '*'
          ? '*'
          : 'left';
      final placesRaw = params['places'];
      final places = placesRaw is int
          ? _formatPlaces(placesRaw)
          : _displayScalar(placesRaw);
      final swho = r._displaySubject(params['who'], dialect);
      final withClause = swho.isEmpty ? '' : 'with $swho';
      return _displayTemplate(
        {
          'move': move,
          'turn': turnWord,
          'places': places,
          'with': withClause,
          'hand': hand,
        },
        '{move} {turn} {places} {with} putting their {hand} hands in and '
        'backing up',
      );
    },
    // ContraDB `squareThroughWords`: words(smove, placewords, "-", ssubject1,
    // sbal, "pull by", shand, comma, "then", ssubject2, "pull by", shand2,
    // <tail>). The balance is embedded INSIDE the sequence (not via
    // [_balancePlacement], which has no square_through entry). The second hand
    // is the opposite of the first. The tail branches on places: 2 -> none,
    // 4 -> "then repeat", 3 -> repeat the first (balance &) pull. Places outside
    // {2,3,4} degrade to a humanized count with no tail (never throws, unlike
    // ContraDB's `throw_up`).
    'square_through': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final swho = r._displaySubject(params['who'], dialect);
      final swho2 = r._displaySubject(params['who2'], dialect);
      final placesRaw = params['places'];
      final placeWord = placesRaw == 2
          ? 'two'
          : placesRaw == 3
          ? 'three'
          : placesRaw == 4
          ? 'four'
          : placesRaw == '*'
          ? '*'
          : placesRaw is num
          ? _formatNumber(placesRaw)
          : _displayScalar(placesRaw);
      final bal = params['balance'] == true
          ? _renderPrefix('balance', verbose)
          : '';
      final hand = _displayScalar(params['hand']);
      final hand2 = params['hand'] == 'left'
          ? 'right'
          : params['hand'] == '*'
          ? '*'
          : 'left';
      String pull(String who, String balPrefix, String h) =>
          [who, balPrefix, 'pull by', h].where((s) => s.isNotEmpty).join(' ');
      final seq = <String>[
        pull(swho, bal, hand),
        'then ${pull(swho2, '', hand2)}',
      ];
      if (placesRaw == 3) {
        seq.add('then ${pull(swho, bal, hand)}');
      } else if (placesRaw == 4) {
        seq.add('then repeat');
      }
      return _displayTemplate({
        'move': move,
        'places': placeWord,
        'sequence': seq.join(', '),
      }, '{move} {places} - {sequence}');
    },
    // ContraDB `heyWords`: words(sfirst_pass, "start", indefiniteArticleFor(mp),
    // mp, "-", sshoulder, first_place, comma, other_sshoulder, second_place,
    // uses_until && "-", uses_until && shey_length, rico_string). mp (main move
    // phrase) = words(sdir2, [shey_length,] smove). Shoulders render TERSE
    // ("rights"/"lefts") with the second the inverse of the first; the pair pass
    // is "in center", the other "on ends". `full`/`half` name the length inline;
    // `lessThanHalf`/`betweenHalfAndFull` instead append "- until someone meets
    // [in the second half]", or "- until <meetTarget> meet[ in the second
    // half]" when a partial hey names its `meetTarget` pair (issue #576). A
    // `half` or `full` hey that names one is danced whole and appends "- end
    // facing <meetTarget>" (v42). A non-`across`
    // dir FOLLOWS the move, unlike ContraDB's prefix ("a half hey along", not
    // "an along half hey"), worded as [_displayDirection]. Ricochet flags
    // add " - <who> ricochet[ first time| second time], …". Because the base
    // line now carries the length, [_summarySuffix] no longer appends "(half)".
    'hey': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final pass1 = params['pass1'];
      final sfirst = r._subjectToken(pass1, dialect, plural: true);
      final length = params['length'];
      final dir = params['where'];
      final sdir2 = (dir == 'across' || dir == null)
          ? ''
          : _displayDirection(dir);
      final usesUntil =
          length == 'lessThanHalf' || length == 'betweenHalfAndFull';
      final lengthWord = length == 'half'
          ? 'half'
          : length == 'full'
          ? 'full'
          : length == '*'
          ? '*'
          : usesUntil
          ? ''
          : _displayScalar(length);
      final mainPhrase = [
        lengthWord,
        move,
      ].where((s) => s.isNotEmpty).join(' ');
      final article = _indefiniteArticle(mainPhrase);
      final sh = params['shoulder'];
      final terse = _terseShoulder(sh);
      final otherShoulder = sh == 'right'
          ? 'left'
          : sh == 'left'
          ? 'right'
          : sh;
      final otherTerse = _terseShoulder(otherShoulder);
      final firstIsPair = _isPairToken(pass1);
      final firstPlace = firstIsPair ? 'in center' : 'on ends';
      final secondPlace = firstIsPair ? 'on ends' : 'in center';
      final shoulderClause = [
        if (terse.isNotEmpty) '$terse $firstPlace',
        if (otherTerse.isNotEmpty) '$otherTerse $secondPlace',
      ].join(', ');
      // issue #576: name WHICH pair you run until you meet, when a partial
      // length has a set `meetTarget`. Allow-listed against the taxonomy spec's
      // choices so a tolerantly-decoded/unknown token falls back to the generic
      // "someone meets" wording rather than injecting arbitrary text. As in
      // ContraDB `stringParamHeyLength`, a named subject takes the bare "meet"
      // and the unspecified case "someone meets". ContraDB ends the longer one
      // "the second time", which is untrue of a pair the hey meets only once
      // (next neighbors), so it reads "in the second half" for everyone: each
      // pair of the hey meets once in each half.
      final meetTarget = params['meetTarget'];
      // Allow-list the target: prefer the taxonomy spec's explicit `choices`,
      // and — should a MoveDef ever omit them — fall back to the shared dancer
      // vocabulary rather than accepting arbitrary strings, so an unknown /
      // tolerantly-decoded token still degrades to the generic "someone"
      // wording instead of being injected verbatim.
      final meetChoices =
          def.params['meetTarget']?.choices ?? ParamVocab.dancerSets;
      final namedTarget =
          meetTarget is String &&
              meetTarget != ParamVocab.unspecified &&
              meetChoices.contains(meetTarget)
          ? r._displayGroup(meetTarget, dialect)
          : '';
      final untilSubject = namedTarget.isNotEmpty ? namedTarget : 'someone';
      final untilVerb = namedTarget.isNotEmpty ? 'meet' : 'meets';
      final untilClause = length == 'lessThanHalf'
          ? 'until $untilSubject $untilVerb'
          : length == 'betweenHalfAndFull'
          ? 'until $untilSubject $untilVerb in the second half'
          // A half or full hey dances every pass, and the target is whom the
          // dancers then face. It fills the same `until` slot, so a wording of
          // the user's own that has the slot shows it.
          : namedTarget.isNotEmpty && (length == 'half' || length == 'full')
          ? 'end facing $namedTarget'
          : '';
      // Ricochets: who each flag names is [_heyRicochetSubjects]'s to say, so
      // a flag's label ([heyRicochetDancers]) names the same dancers.
      final ricochetSubjects = r._heyRicochetSubjects(params, dialect);
      final ricoFlags = [
        params['rico1'],
        params['rico2'],
        params['rico3'],
        params['rico4'],
      ];
      final ricoStrings = <String>[];
      for (var i = 0; i < ricoFlags.length; i++) {
        final flag = ricoFlags[i];
        if (flag == true || flag == '*') {
          final who = i.isOdd
              ? ricochetSubjects.other
              : ricochetSubjects.starting;
          final time = length == 'half'
              ? ''
              : (i & 2) != 0
              ? ' second time'
              : ' first time';
          final verb = flag == '*' ? 'maybe ricochet' : 'ricochet';
          if (who.isNotEmpty) ricoStrings.add('$who $verb$time');
        }
      }
      return _displayTemplate(
        {
          'who': sfirst,
          'article': article,
          'where': sdir2,
          'length': lengthWord,
          'move': move,
          'shoulder': _displayScalar(sh),
          'other_shoulder': _displayScalar(otherShoulder),
          'first_place': firstPlace,
          'second_place': secondPlace,
          'shoulder_clause': shoulderClause,
          'meet_target': usesUntil ? untilSubject : '',
          'meet_verb': usesUntil ? untilVerb : '',
          'until': untilClause,
          'ricochets': ricoStrings.join(', '),
        },
        '{who} start {article} {length} {move} {where}'
        '[ - {shoulder_clause}]'
        '[ - {until}]'
        '[ - {ricochets}]',
      );
    },
    // `circular_hey` (v36): "3/4 circular hey, neighbors pass right across".
    // The fraction counts changes out of the four of a full circuit and is
    // dropped for the full four changes, the default. `who` is the group that passes first, so it reads
    // as the plural group noun the verb agrees with ("neighbors pass"). A
    // other count reads as its quarter-fraction ("1/4", "5/4").
    'circular_hey': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final who = params['who'];
      final changes = params['changes'];
      final swho = who is String
          ? r._displayGroup(who, dialect)
          : r._displaySubject(who, dialect);
      return _displayTemplate({
        'move': move,
        'fraction': changes is! int || changes == 4
            ? ''
            : verbose
            ? _spokenChanges(changes)
            : '$changes/4',
        'who': swho,
        'shoulder': _displayScalar(params['shoulder']),
        'where': _displayDirection(params['where']),
        'second': _circularHeySecondPass(r, params, dialect),
      }, '[{fraction} ]{move}, {who} pass {shoulder} {where}[, {second}]');
    },
    // ContraDB `dolphinHeyWords`: words(smove, "- start with", swho, "passing",
    // swhom, "by", sshoulder). `whom` is a single-dancer identity, rendered via
    // [_singleDancerLabel] ("first lark"); the shoulder renders in full
    // ("right shoulders").
    'dolphin_hey': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final swho = r._displaySubject(params['who'], dialect);
      final swhom = r._singleDancerLabel(params['whom'], dialect);
      final sh = params['shoulder'];
      final shoulder = sh == null
          ? ''
          : '${_humanize(sh.toString())} shoulders';
      return _displayTemplate({
        'move': move,
        'who': swho,
        'whom': swhom,
        'shoulder': shoulder,
      }, '{move} - start with {who} passing {whom} by {shoulder}');
    },
    // `dolphin_hey`'s wording (taxonomy v39), with `who` a single dancer too:
    // "hey for three - start with second robin passing first lark by right
    // shoulders". Both dancers render via [_singleDancerLabel].
    'hey_for_three': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final swho = r._singleDancerLabel(params['who'], dialect);
      final swhom = r._singleDancerLabel(params['whom'], dialect);
      final sh = params['shoulder'];
      final shoulder = sh == null
          ? ''
          : '${_humanize(sh.toString())} shoulders';
      // v41: a `where` other than `across` follows the name, as the hey's
      // does.
      final dir = params['where'];
      final sdir = (dir == 'across' || dir == null)
          ? ''
          : _displayDirection(dir);
      return _displayTemplate({
        'move': move,
        'where': sdir,
        'who': swho,
        'whom': swhom,
        'shoulder': shoulder,
      }, '{move}[ {where}] - start with {who} passing {whom} by {shoulder}');
    },
    // ContraDB `formLongWavesWords`: words(smove, "-", ssubject, "face in,",
    // invertPair(subject), "face out"). v21 (#295) extends it with the pair and
    // hand TCB states ("Balance long wave (NR, women face in)" = neighbors by
    // the right) and the trailing balance clause (#296). `who` keeps ContraDB's
    // meaning — the pair that faces IN — so no stored figure's meaning changes;
    // the hand clause is emitted ONLY when both `whom` and `whomHand` are stated
    // (they default to the `unspecified` sentinel, which renders as nothing),
    // so a ContraDB import renders as it did at v20. Consulted only when
    // `!forCanonical`, so `renderCanonical` stays byte-stable (dedupe/FTS).
    //
    // v40 (#2331): `whom2` is the pair held by the OTHER hand ("second neighbor
    // by the right, neighbors by the left"), shown only beside a stated
    // right/left `whomHand`. A `who` of `unspecified` (TCB's bare `form long
    // wave`) names no facing, so neither facing clause is shown — and with no
    // hold either, the line is the bare move name, never a dangling " - ".
    'form_long_waves': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final whoRaw = params['who'];
      final swhom = _isUnspecified(params['whom'])
          ? ''
          : r._displaySubject(params['whom'], dialect);
      final handRaw = params['whomHand'];
      final hand = _displayChoice(handRaw);
      final otherHand = handRaw == 'right'
          ? 'left'
          : handRaw == 'left'
          ? 'right'
          : '';
      final swhom2 = _isUnspecified(params['whom2']) || params['whom2'] == null
          ? ''
          : r._displaySubject(params['whom2'], dialect);
      final holdClause = (swhom.isEmpty || hand.isEmpty)
          ? ''
          : [
              '$swhom by the $hand',
              if (swhom2.isNotEmpty && otherHand.isNotEmpty)
                '$swhom2 by the $otherHand',
            ].join(', ');
      final body = [
        holdClause,
        if (!_isUnspecified(whoRaw)) ...[
          '${r._displaySubject(whoRaw, dialect)} facing in',
          '${r._invertPair(whoRaw, dialect)} facing out',
        ],
      ].where((s) => s.isNotEmpty).join(', ');
      final balance = _balanceSuffix(params['balance']);
      if (body.isEmpty) {
        return _displayTemplate({
          'move': move,
          'balance': balance,
        }, '{move}{balance}');
      }
      return _displayTemplate({
        'move': move,
        'body': body,
        'balance': balance,
      }, '{move} - {body}{balance}');
    },
    // ContraDB `formALongWaveWords`: branches on in/out/balance. in only ->
    // "<who> dance in to a long wave in the center"; out+in -> "<other> dance
    // out while <who> dance in…"; out only -> "<other> dance out[ & balance]";
    // neither -> "<who> form a long wave in the center". A truthy balance
    // appends " - balance the wave" (except the out-only branch, which uses
    // "& balance").
    'form_a_long_wave': (r, def, params, dialect, verbose, decimals) {
      final swho = r._displaySubject(params['who'], dialect, plural: true);
      final other = r._invertPair(params['who'], dialect);
      final inFlag = params['in'] == true;
      final outFlag = params['out'] == true;
      final bal = params['balance'];
      final maybeBalance = bal == true
          ? ' - balance the wave'
          : bal == '*'
          ? ' - *'
          : '';
      if (outFlag) {
        if (inFlag) {
          return _displayTemplate(
            {'other': other, 'subject': swho, 'balance': maybeBalance},
            '{other} dance out while {subject} '
            'dance in to a long wave in the center{balance}',
          );
        }
        return _displayTemplate({
          'other': other,
          'balance': bal == true
              ? ' & balance'
              : bal == '*'
              ? ' & *'
              : '',
        }, '{other} dance out{balance}');
      }
      if (inFlag) {
        return _displayTemplate({
          'subject': swho,
          'balance': maybeBalance,
        }, '{subject} dance in to a long wave in the center{balance}');
      }
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      return _displayTemplate({
        'subject': swho,
        'move': move,
        'balance': maybeBalance,
      }, '{subject} {move} in the center{balance}');
    },
    // #290 product splits of the retired `form_an_ocean_wave` — OUR extensions
    // with no ContraDB `words()` analog (see docs/research/parity-fix-decisions
    // "our extensions/splits — leave as-is"), so the leading phrase is fixed
    // PRODUCT wording that intentionally diverges from the byte-stable canonical
    // (`form short waves` / `pass the ocean`). Center hand = the `centerHand`
    // param (default 'left'); side hand = its OPPOSITE (right<->left), mirroring
    // ContraDB's `sside_hand = stringParamHand(!center_hand)` derivation — never
    // hardcoded, so display tracks the data. Unknown/`*` centerHand best-effort
    // humanizes (never blank-drops, no dangling connective). v21 (#296) appends
    // the same " - and balance" clause `form_long_waves` uses, so a balanced
    // short wave no longer silently drops its balance. Consulted only when
    // `!forCanonical`, so `renderCanonical` stays byte-stable (dedupe/FTS).
    'form_short_waves': (r, def, params, dialect, verbose, decimals) {
      final scenter = r._displaySubject(params['center'], dialect);
      final ssides = r._displaySubject(params['sides'], dialect);
      final centerHandRaw = params['centerHand'];
      final centerHand = _displayScalar(centerHandRaw);
      final sideHand = centerHandRaw == 'right'
          ? 'left'
          : centerHandRaw == 'left'
          ? 'right'
          : _displayScalar(centerHandRaw);
      final centerClause = [
        scenter,
        centerHand.isEmpty ? '' : 'by the $centerHand',
        'in the center',
      ].where((s) => s.isNotEmpty).join(' ');
      final sideClause = [
        ssides,
        sideHand.isEmpty ? '' : 'by the $sideHand',
        'on the sides',
      ].where((s) => s.isNotEmpty).join(' ');
      final body = [
        centerClause,
        sideClause,
      ].where((s) => s.isNotEmpty).join(', ');
      final balance = _balanceSuffix(params['balance']);
      return _displayTemplate({
        'body': body,
        'balance': balance,
      }, 'form short waves[ - {body}]{balance}');
    },
    // A non-default `where` follows the wave, worded as [_displayDirection]
    // ("an ocean wave on right diagonal", "an ocean wave facing in"), silent
    // for the `across` default (ContraDB
    // `stringParamSetDirectionSilencingDefault('across')`). A truthy `balance` appends a
    // trailing " and balance" clause (product wording; not ContraDB's pre-dash
    // "& balance").
    'pass_the_ocean': (r, def, params, dialect, verbose, decimals) {
      final dirRaw = params['where'];
      final dirWord = (dirRaw == null || dirRaw == 'across')
          ? ''
          : _displayDirection(dirRaw);
      final noun = dirWord.isEmpty ? 'ocean wave' : 'ocean wave $dirWord';
      final article = _indefiniteArticle(noun);
      final scenter = r._displaySubject(
        params['center'],
        dialect,
        plural: true,
      );
      final ssides = r._displaySubject(params['sides'], dialect, plural: true);
      final centerHandRaw = params['centerHand'];
      final centerHand = _displayScalar(centerHandRaw);
      final sideHand = centerHandRaw == 'right'
          ? 'left'
          : centerHandRaw == 'left'
          ? 'right'
          : _displayScalar(centerHandRaw);
      final centerClause = [
        scenter,
        centerHand.isEmpty ? 'catch hands' : 'catch $centerHand hands',
        'in the center',
      ].where((s) => s.isNotEmpty).join(' ');
      final sideClause = [
        ssides,
        sideHand.isEmpty ? 'take hands' : 'take $sideHand hands',
        'on the sides',
      ].where((s) => s.isNotEmpty).join(' ');
      final balance = params['balance'] == true
          ? ' and balance'
          : params['balance'] == '*'
          ? ' and *'
          : '';
      final body = [
        centerClause,
        sideClause,
      ].where((s) => s.isNotEmpty).join(', ');
      final head = 'pass through to $article $noun';
      return _displayTemplate({
        'head': head,
        'body': body,
        'balance': balance,
      }, '{head}[ - {body}]{balance}');
    },
    // `trade_the_wave` (v39), worded as the figure of the user's own it was
    // added from: "trade the wave - all step forward and face across,
    // partners pass right shoulder and reform new short waves facing the other
    // direction - role1s by the right in the center, neighbors by the left on
    // the sides - and balance". `center`, `centerHand` and `sides` name the
    // wave it ends in, as `form_short_waves`' do, and the side hand is the
    // other one. The dancers who trade are the pair facing the same way, which
    // is the opposite of the sides pair ([ParamOpposites]: partners <->
    // neighbors); a sides pair with no opposite says "others", as
    // [_invertPair] does. Subjects are plural, the verb agreeing with them.
    // The trade always passes right shoulders (the call has no left form).
    'trade_the_wave': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final sidesRaw = params['sides'];
      final traders = ParamOpposites.of(ParamKind.dancerSet, sidesRaw);
      final straders = traders is String
          ? r._displaySubject(traders, dialect, plural: true)
          : 'others';
      final scenter = r._displaySubject(
        params['center'],
        dialect,
        plural: true,
      );
      final ssides = r._displaySubject(sidesRaw, dialect, plural: true);
      final centerHandRaw = params['centerHand'];
      final centerHand = _displayScalar(centerHandRaw);
      final sideHand = centerHandRaw == 'right'
          ? 'left'
          : centerHandRaw == 'left'
          ? 'right'
          : _displayScalar(centerHandRaw);
      final centerClause = [
        scenter,
        centerHand.isEmpty ? '' : 'by the $centerHand',
        'in the center',
      ].where((s) => s.isNotEmpty).join(' ');
      final sideClause = [
        ssides,
        sideHand.isEmpty ? '' : 'by the $sideHand',
        'on the sides',
      ].where((s) => s.isNotEmpty).join(' ');
      return _displayTemplate(
        {
          'move': move,
          'axis': _displayScalar(params['axis']),
          'traders': straders,
          'body': '$centerClause, $sideClause',
          'balance': _balanceSuffix(params['balance']),
        },
        '{move} - all step forward[ and face {axis}], {traders} pass right '
        'shoulder and reform new short waves facing the other direction - '
        '{body}{balance}',
      );
    },
    // ContraDB `starWords`: `star <hand> [- <grip> -] <n> places`. The grip
    // clause appears between the hand and the count (or, with the count
    // unstated, v39, ends the line without its closing dash) for the two non-`none`
    // grips ("- wrist grip -" and "- hands across -"; real ContraDB renders:
    // Al's Safeway Produce, Strange New Worlds, Sweet Vicki, Fun Dance for
    // Marjorie). `none` (the default / unspecified value) emits no clause so
    // a plain star is unchanged. The grip labels are fixed calling vocabulary;
    // an unexpected non-null grip humanizes (surfacing malformed data) rather
    // than silently vanishing. Emitted in ALL render paths including
    // `renderCanonical` since taxonomy v27 (issue #749 Gap B).
    'star': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final hand = _displayScalar(params['hand']);
      final places = _ringPlaces(params['places']);
      final grip = params['grip'];
      final gripWords = grip == 'none' || grip == null
          ? ''
          : grip == 'wristGrip'
          ? 'wrist grip'
          : grip == 'handsAcross'
          ? 'hands across'
          : _humanize(grip.toString());
      // The closing dash separates the grip from the count, so an unstated
      // count (v39) drops it: "star left - wrist grip".
      final gripClause = gripWords.isEmpty
          ? ''
          : places.isEmpty
          ? ' - $gripWords'
          : ' - $gripWords -';
      return _displayTemplate({
        'who': r._circleStarWho(params['who'], dialect),
        'move': move,
        'hand': hand,
        'grip': gripClause,
        'places': places,
      }, '{who} {move} {hand}{grip} {places}');
    },
    // `promenade.singleFile` (taxonomy v18 #634, updated v27 #749, v29 #921
    // destination, v30 #989 rotation). Named here as since taxonomy v35:
    // `where` was `dir`, and `direction` was `turn`.
    //
    // DISPLAY (singleFile=true): "single file {move} {direction} {where} [to
    // {destination}]" with `who` DROPPED (importer artefact carrying no
    // choreographic information) and `where` ALWAYS included (even the `across`
    // default) — unchanged since v27. `direction` (v30) uses the same
    // stated-vs-silenced rule as the non-singleFile branch below, `along`
    // exception included (since the #2331 follow-up).
    //
    // DISPLAY (singleFile=false, v30 #989): the pure-default combination
    // (`where=='across' && direction=='counterclockwise'`) silences both
    // tokens. A non-default `direction` or a stated `destination` shows both
    // tokens. The `along` direction also shows the concrete default turn, while
    // other non-default directions show only the direction when the turn
    // remains at its default. These cases preserve the implemented v30
    // behavior:
    //   - where=across, direction=ccw (defaults): "partner promenade"
    //     (unchanged)
    //   - where=along, direction=ccw (only where stated): "partner promenade
    //     counterclockwise along" (the `along` exception shows the default)
    //   - where=rightDiagonal, direction=ccw (only where stated): "partner
    //     promenade on right diagonal" (other non-default directions leave the
    //     default turn silent)
    //   - where=across, direction=cw (only direction stated): "neighbor
    //     promenade clockwise across" — direction being non-default un-silences
    //     `across` too (a bare "clockwise" alone doesn't say what's being
    //     turned across)
    //   - where=rightDiagonal, direction=ccw, destination=prevNeighbors:
    //     "partner promenade counterclockwise on right diagonal to prev
    //     neighbors" — a stated destination un-silences turn even though it's
    //     the default, because "to prev neighbors" alone doesn't say which way
    //     they travel
    // The `along` exception is intentional: the taxonomy cannot distinguish
    // "turn not stated" from "turn stated as its own default" because v30's
    // default is concrete, not the sentinel (see `contra_taxonomy.dart`).
    // Other non-default directions therefore keep the default turn silent
    // unless a non-default turn or destination supplies the additional
    // statement.
    //
    // CANONICAL: handled by the `if (forCanonical)` block in `_render` (not by
    // this entry). Canonical never silences a concrete default (existing
    // invariant — `renderer_test.dart` "renderCanonical is unchanged"), so it
    // always includes `where` (unchanged since pre-v27) and now always includes
    // `direction` too UNLESS `direction` is the `unspecified` sentinel
    // (mirroring how `destination`'s sentinel already suppresses there) — never
    // silenced for merely equalling its own default, unlike display.
    'promenade': (r, def, params, dialect, verbose, decimals) {
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final dirRaw = params['where'];
      final turnRaw = params['direction'];
      final dirDefault = def.params['where']?.defaultValue;
      final turnDefault = def.params['direction']?.defaultValue;
      final destRaw = params['destination'];
      // v30 (#989): destination rendering re-gated from `singleFile==true` to
      // `where != 'across'` (see the taxonomy doc comment on
      // `promenade.destination`) — a stored `destination` on a
      // `where=='across'` figure keeps the param but no longer renders it.
      final destStated =
          dirRaw != 'across' && !(_isUnspecified(destRaw) || destRaw == null);
      if (params['singleFile'] == true) {
        // `who` is dropped (importer artefact; `everyone` has no
        // choreographic significance). `where` always included (even `across`
        // default) so display matches what source stated and aligns with
        // the canonical form. `direction` (v30): shown whenever non-default or
        // a destination is stated, and, like the non-singleFile branch, always
        // with `where=='along'`: a single-file promenade along the set travels
        // the whole set, and which way is the figure (maintainer ruling,
        // 2026-11-23, #2331 follow-up; before, `single file promenade along`
        // gave no direction).
        final dir = _displayDirection(dirRaw);
        final showTurn =
            !_isUnspecified(turnRaw) &&
            (turnRaw != turnDefault || destStated || dirRaw == 'along');
        final turn = showTurn ? _displayScalar(turnRaw) : '';
        final dest = destStated
            ? 'to ${destRaw is String ? r._displayGroup(destRaw, dialect) : _displayScalar(destRaw)}'
            : '';
        return _displayTemplate({
          'prefix': 'single file',
          'move': move,
          'direction': turn,
          'where': dir,
          'destination': dest,
        }, '{prefix} {move} {direction} {where} {destination}');
      }
      final swho = r._subjectWho(params, dialect);
      // v30 (#989): `direction` shown iff it is non-default, a destination is
      // stated, or the non-default `along` set direction is selected. `where`
      // is shown iff `direction` is being shown (joint silencing — see the
      // class comment above) OR `where` itself is non-default.
      final showTurn =
          !_isUnspecified(turnRaw) &&
          (turnRaw != turnDefault || destStated || dirRaw == 'along');
      final turn = showTurn ? _displayScalar(turnRaw) : '';
      final showDir = showTurn || dirRaw != dirDefault;
      final dir = showDir ? _displayDirection(dirRaw) : '';
      final dest = destStated
          ? 'to ${destRaw is String ? r._displayGroup(destRaw, dialect) : _displayScalar(destRaw)}'
          : '';
      return _displayTemplate({
        'who': swho,
        'move': move,
        'direction': turn,
        'where': dir,
        'destination': dest,
      }, '{who} {move} {direction} {where} {destination}');
    },
    // `circle.singleFile` (taxonomy v18 #634, reworded v27 #840): a single-
    // file circulation around the ring (ContraDB source: "promenade single file
    // around the circle N places"; TCB: "Single file promenade clockwise").
    //
    // DISPLAY (singleFile=true, since v27): prefix form "single file circle
    // {left|right} {places}" — `direction` renders raw since v30 (#989; v27 to
    // v29 spelled it clockwise/counterclockwise). The prefix reads naturally
    // as callers say it; the v26 suffix form ("circle … - single file") was a
    // deliberate minimal change in #805, superseded by this ruling.
    //
    // DISPLAY (singleFile=false): reproduces template
    // `{move} {direction} {places}`.
    //
    // CANONICAL: handled by the `if (forCanonical)` block in `_render` — not
    // by this entry. Canonical uses a distinct form to include "circle" as a
    // searchable token despite phrasing as "promenade".
    'circle': (r, def, params, dialect, verbose, decimals) {
      final places = _ringPlaces(params['places']);
      if (params['singleFile'] == true) {
        // v30 (#989): render `direction` raw (`left`/`right`) like every other
        // move's direction param, for consistency with the rest of the
        // app — the clockwise/counterclockwise substitution that used to live
        // here is REMOVED (see the taxonomy doc comment on `circle.singleFile`
        // for why, and where the spin word moved to instead: the canonical
        // parenthetical, not display).
        final turnRaw = params['direction'];
        final turn = _displayScalar(turnRaw);
        final move = r._renderMoveName(
          def.id,
          def.displayName,
          params,
          dialect,
        );
        return _displayTemplate({
          'who': r._circleStarWho(params['who'], dialect),
          'prefix': 'single file',
          'move': move,
          'turn': turn,
          'places': places,
        }, '{who} {prefix} {move} {turn} {places}');
      }
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final turnRaw = params['direction'];
      final turn = _displayScalar(turnRaw);
      return _displayTemplate({
        'who': r._circleStarWho(params['who'], dialect),
        'move': move,
        'turn': turn,
        'places': places,
      }, '{who} {move} {turn} {places}');
    },
    // petronella (contra v41): each of the params it took from the ECD
    // petronella shows only while it differs from its default, so a
    // petronella stored before v41 reads "petronella" as it always has:
    // "ones two-person petronella 2 places to the left". `everyone` is the
    // whole ring, which the bare move already says. The balance stays the
    // leading "balance &" ([_balancePlacement]).
    'petronella': (r, def, params, dialect, verbose, decimals) {
      final whoRaw = params['who'];
      final who = whoRaw == 'everyone'
          ? ''
          : r._subjectToken(whoRaw, dialect, omitUnspecified: true);
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final placesRaw = params['places'];
      final directionRaw = params['direction'];
      return _displayTemplate({
        'who': who,
        'twoPerson': params[petronellaTwoPersonParam] == true
            ? 'two-person'
            : '',
        'move': move,
        'places': placesRaw is int && placesRaw > 1
            ? _formatPlaces(placesRaw)
            : '',
        'direction':
            directionRaw is String &&
                directionRaw != 'right' &&
                !_isUnspecified(directionRaw)
            ? 'to the $directionRaw'
            : '',
      }, '{who} {twoPerson} {move} {places} {direction}');
    },
    // pass_through (ContraDB `passThroughWords`): renders the shoulder ONLY when
    // it is not the default 'right' (right shoulders are implicit), and silences
    // the default 'along' direction — exactly matching ContraDB's behaviour.
    // A stated `who` (v40) leads, as a pass by's does; an unstated one and an
    // unstated direction render nothing.
    // `renderCanonical` keeps expanding `renderTemplate` and is unaffected;
    // this entry handles the display path only.
    'pass_through': (r, def, params, dialect, verbose, decimals) {
      final who = r._subjectToken(
        params['who'],
        dialect,
        omitUnspecified: true,
      );
      final move = r._renderMoveName(def.id, def.displayName, params, dialect);
      final shoulder = params['shoulder'];
      // Suppress the default 'right' shoulder; render 'left shoulders' / '* shoulders'
      // for any other value, matching ContraDB `stringParamShoulders` word forms.
      // A mirror reads before the name ([_renderMoveName]).
      final shoulderClause =
          (shoulder is String && shoulder != 'right' && shoulder != mirrorSide)
          ? '$shoulder shoulders'
          : '';
      final dir = params['where'];
      // Silence the default 'along' direction (ContraDB set_direction_along).
      final dirClause =
          (dir is String && dir != 'along' && dir != ParamVocab.unspecified)
          ? _displayDirection(dir)
          : '';
      return _displayTemplate({
        'who': who,
        'move': move,
        'shoulder': shoulderClause,
        'direction': dirClause,
      }, '{who} {move} {shoulder} {direction}');
    },
    // roll_away (taxonomy v41, #2736): the half sashay is shown as ContraDB's
    // libfigure param.js shows it, "with a half sashay" after the line.
    // Without one, the guiding dancer stays put, and the line says so:
    // "larks roll away partner diagonally across, larks stay put" (the
    // maintainer's example). An unstated `where` reads nothing, and
    // `diagonally` reads "diagonally across". `renderCanonical` keeps
    // expanding `renderTemplate`, which has neither clause.
    'roll_away': (r, def, params, dialect, verbose, decimals) {
      final where = params['where'];
      final whereClause = where is! String || _isUnspecified(where)
          ? ''
          : where == 'diagonally'
          ? 'diagonally across'
          : _displayScalar(where);
      final stays = params['halfSashay'] == false;
      return _displayTemplate({
        'who': r._subjectWho(params, dialect),
        'move': r._renderMoveName(def.id, def.displayName, params, dialect),
        'whom': r._displaySubject(params['whom'], dialect),
        'where': whereClause,
        'sashay': stays ? '' : 'with a half sashay',
        'stayPut': stays
            ? '${r._displaySubject(params['who'], dialect)} stay put'
            : '',
      }, '{who} {move} {whom}[ {where}][ {sashay}][, {stayPut}]');
    },
  };

  /// DISPLAY-ONLY: the four-dancer pairing tokens ContraDB's `dancerIsPair`
  /// treats as a "pair" for hey center/ends placement, mirroring
  /// [_invertPair]'s invert domain. Used by the `hey` base line to decide which
  /// pass dances "in center" vs "on ends".
  ///
  /// Plus `threes` and `fours` (taxonomy v40) and `fives` (v41, #2907), which
  /// ContraDB does not have: like the ones, the two dancers of a couple pass
  /// each other in the center.
  static const Set<String> _pairTokens = {
    'role1s',
    'role2s',
    'ones',
    'twos',
    'threes',
    'fours',
    'fives',
    'firstCorners',
    'secondCorners',
  };

  static bool _isPairToken(Object? value) =>
      value is String && _pairTokens.contains(value);

  /// DISPLAY-ONLY: the terse shoulder word for the `hey` base line, mirroring
  /// ContraDB `stringParamShouldersTerse` (right -> "rights", left -> "lefts",
  /// "*" -> "* shoulders"). A null value yields "" (no dangling clause); any
  /// other value is surfaced humanized rather than dropped (OWASP robustness).
  static String _terseShoulder(Object? value) {
    if (value == null) return '';
    switch (value) {
      case 'right':
        return 'rights';
      case 'left':
        return 'lefts';
      case '*':
        return '* shoulders';
      default:
        return _humanize(value.toString());
    }
  }

  /// Render-internal placeholder for an `{article}` slot in a custom wording,
  /// resolved by [_resolveArticles] once the line is assembled. A Unicode
  /// noncharacter, like [_subjectMarkSentinel], so it cannot collide with
  /// real text.
  static const String _articleSentinel = '\uFDD1';

  /// Marks a mirror figure's split in a wording's `{center}` slot, so the
  /// rendered line shows whether the wording placed it (taxonomy v41).
  static const String _mirrorSplitSentinel = '\uFDD2';

  /// Replaces each [_articleSentinel] in [line] with the indefinite article
  /// for the text that follows it.
  static String _resolveArticles(String line) {
    var out = line;
    for (var i = out.indexOf(_articleSentinel); i >= 0;) {
      final article = _indefiniteArticle(
        out.substring(i + _articleSentinel.length),
      );
      out = out.replaceRange(i, i + _articleSentinel.length, article);
      i = out.indexOf(_articleSentinel, i + article.length);
    }
    return out;
  }

  /// DISPLAY-ONLY: the indefinite article ("a"/"an") for [phrase], mirroring
  /// ContraDB `indefiniteArticleFor` (vowel-initial -> "an", else "a").
  static String _indefiniteArticle(String phrase) {
    final trimmed = phrase.trimLeft();
    if (trimmed.isEmpty) return 'a';
    return 'aeiou'.contains(trimmed[0].toLowerCase()) ? 'an' : 'a';
  }

  /// Where the `balance` flag's "balance &" prefix sits relative to the base
  /// render, per each move's ContraDB `words` function word order (contradb
  /// `app/javascript/libfigure/figure.js` @13f38a5). Only source-verified
  /// ContraDB moves appear; moves whose ContraDB rendering embeds balance
  /// elsewhere (`square_through`, the wave moves) or that ContraDB does not
  /// model (`star_through`, a CallersBox extension) are intentionally absent so
  /// we never fabricate a prefix. The wave-formation moves in particular render
  /// their own balance inside their display base line (`form_long_waves` /
  /// `form_short_waves` append " - and balance"; `form_a_long_wave` and
  /// `pass_the_ocean` have always embedded it), so listing them here would
  /// double it — see [_balanceSuffix] and issue #296.
  static const Map<String, _BalancePlacement> _balancePlacement = {
    // `words(sbalance, smove)` / `words(sbal, smove, …)` — balance first.
    'petronella': _BalancePlacement.leading,
    'pull_by': _BalancePlacement.leading,
    // ContraDB `words(sbalance, swho2, smove, sdir)` puts balance before the
    // subject; a caller says the subject first ("larks balance & Rory O'More
    // right"), so the balance follows it here, as box the gnat's does.
    'rory_o_more': _BalancePlacement.afterWho,
    // `words(sbal, smove, "-", details)` — balance first.
    'box_circulate': _BalancePlacement.leading,
    // `words(swho, sbal, smove, sspin)` — subject, then balance before move.
    // `words(swho, thand, sbalance, smove)` — subject, (hand,) then balance
    // before the move. Our terse '{who} {move}' template omits the hand
    // regardless of balance, so the hand omission is pre-existing base behavior;
    // the balance prefix is a strict addition, not a new divergence. The alias
    // `swat_the_flea` (target box_the_gnat) needs its own key because
    // `figure.move` is 'swat_the_flea' and it renders under its own name.
    'box_the_gnat': _BalancePlacement.afterWho,
    'swat_the_flea': _BalancePlacement.afterWho,
  };

  /// The words of a balance's named shape (contra taxonomy v41, ECD v2;
  /// #2809) as a phrase ("in a diamond"), on the canonical and display lines
  /// alike, and an unstated one as nothing. A `custom` shape's words are
  /// [_balanceShapeWords]'s, since they need the dialect.
  static String balanceFormationWords(Map<String, Object?> params) {
    final formation = params[balanceFormationParam];
    if (formation is! String || formation == ParamVocab.unspecified) return '';
    return _balanceFormationPhrases[formation] ?? _humanize(formation);
  }

  static const Map<String, String> _balanceFormationPhrases = {
    'ring': 'in a ring',
    'star': 'in a star',
    'diamond': 'in a diamond',
    'facingStar': 'in a facing star',
    'cloverleaf': 'in a cloverleaf',
    'longLines': 'in long lines',
    'lineOfFour': 'in a line of four',
    'square': 'in a square',
    'becket': 'in Becket formation',
  };

  static String _humanize(String token) =>
      token.replaceAll(_camelBoundary, ' ').toLowerCase();

  /// DISPLAY-ONLY plural names that differ from the humanized token. The
  /// next neighbors are the ones after your neighbors, so they read as the
  /// `second neighbors` that the third and fourth neighbors follow, while
  /// `prev neighbors` keeps its word. The canonical render never reads this:
  /// it keeps `next neighbors`, which is persisted in `canonicalText` and the
  /// FTS index and is the dedupe key.
  static const Map<String, String> _displayDancerNames = {
    'nextNeighbors': 'second neighbors',
  };

  /// [token] as the display names a dancer set when no dialect substitution
  /// applies: [_displayDancerNames], else [_humanize].
  static String _humanizeDancer(String token) =>
      _displayDancerNames[token] ?? _humanize(token);
  static String _collapseSpaces(String s) =>
      s.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _formatNumber(num n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toString();

  /// Spoken form of a circular hey's extent ("three changes of a"), so the
  /// verbose line carries no ASCII fraction a screen reader would misread.
  static String _spokenChanges(int changes) {
    const words = [
      'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven',
      'eight', 'nine', 'ten', //
    ];
    final word = changes >= 0 && changes < words.length
        ? words[changes]
        : '$changes';
    return '$word ${changes == 1 ? 'change' : 'changes'} of a';
  }

  /// The second pass of a circular hey ("partners pass left"), or '' when
  /// `who2` is unstated (the `unspecified` default, or a v36 figure without
  /// it), so the display line ends after the first pass as it always has.
  /// The shoulder is the other one from the first pass: a circular hey
  /// alternates shoulders.
  static String _circularHeySecondPass(
    FigureRenderer r,
    Map<String, Object?> params,
    Dialect dialect,
  ) {
    final who2 = params['who2'];
    if (who2 == null || who2 == ParamVocab.unspecified) return '';
    final sh = params['shoulder'];
    final other = sh == 'right'
        ? 'left'
        : sh == 'left'
        ? 'right'
        : _displayScalar(sh);
    final swho2 = who2 is String
        ? r._displayGroup(who2, dialect)
        : r._displaySubject(who2, dialect);
    return '$swho2 pass $other';
  }

  /// Formats a places count using caller vocabulary ("1 place", "4 places").
  static String _formatPlaces(int places) =>
      places == 1 ? '1 place' : '$places places';

  /// Formats a rotation in full turns using caller vocabulary.
  ///
  /// DISPLAY-ONLY [decimals]: when true, renders the amount as a plain decimal
  /// number (`0.75`, `1.5`, `2`) instead of the fraction glyphs (`¾`, `1½`,
  /// `twice`) — the opt-in "Show turns as decimals" preference (#368). This is
  /// a display-time transform only; [renderCanonical] never sets it, so the
  /// canonical (search/FTS/dedupe) text keeps the glyph form and stays
  /// byte-stable. The spoken [_formatRotationVerbose] path is intentionally
  /// unaffected (word fractions read better aloud).
  static String _formatRotation(num turns, {bool decimals = false}) {
    if (decimals) return _formatNumber(turns);
    if (turns == 1) return 'once';
    if (turns == 2) return 'twice';
    final whole = turns ~/ 1;
    final frac = turns - whole;
    final fracStr = frac == 0.25
        ? '¼'
        : frac == 0.5
        ? '½'
        : frac == 0.75
        ? '¾'
        : null;
    if (whole == 0) return fracStr ?? _formatNumber(turns);
    if (fracStr == null) return '$whole';
    return '$whole$fracStr';
  }

  /// Spoken-friendly rotation, free of the notation glyphs [_formatRotation]
  /// uses. Whole turns keep the caller words `once`/`twice`; mixed turns spell
  /// the fraction out (`one and a half times`); fractions of a single turn read
  /// as travel around the ring (`three quarters of the way`).
  static String _formatRotationVerbose(num turns) {
    final whole = turns ~/ 1;
    final frac = turns - whole;
    final fracWord = frac == 0.25
        ? 'a quarter'
        : frac == 0.5
        ? 'a half'
        : frac == 0.75
        ? 'three quarters'
        : null;
    if (frac == 0) {
      if (whole == 1) return 'once';
      if (whole == 2) return 'twice';
      return '$whole times';
    }
    if (whole == 0) {
      // A partial single turn: describe travel around the ring.
      switch (fracWord) {
        case 'a quarter':
          return 'a quarter of the way';
        case 'a half':
          return 'halfway';
        case 'three quarters':
          return 'three quarters of the way';
      }
      return _formatNumber(turns);
    }
    final wholeWord = _numberWord(whole);
    if (fracWord == null) {
      // A fraction outside the quarter-turn vocabulary (only reachable via
      // out-of-domain data): keep the numeric value rather than dropping it.
      return '${_formatNumber(turns)} times';
    }
    return '$wholeWord and $fracWord times';
  }

  /// The words for the [ParamKind.fraction] param [name] of a figure with
  /// [params] (#2120). A named fraction renders as [_renderValue] renders it.
  /// `other` reads its sibling amount ([statedFractionAmount]): `1½` (`1.5`
  /// with decimals, `one and a half` verbose). An `other` that states none
  /// says so, `an unstated amount of` on display and `unstated amount` in
  /// canonical text, never the bare token "other", which read as nonsense
  /// ("ones other figure 8").
  String _renderFraction(
    String name,
    Map<String, Object?> params,
    ParamSpec? spec,
    Dialect dialect,
    bool verbose,
    bool decimals, {
    bool forCanonical = false,
  }) {
    final value = params[name];
    if (value != 'other') {
      return _renderValue(
        name,
        value,
        spec,
        dialect,
        verbose,
        decimals,
        forCanonical,
      );
    }
    final amount = statedFractionAmount(params, fractionParam: name);
    if (amount == null) {
      return forCanonical ? 'unstated amount' : 'an unstated amount of';
    }
    if (verbose) return _formatFractionAmountVerbose(amount);
    if (decimals && !forCanonical && amount % 1 != 0) {
      return _formatNumber(amount);
    }
    return _formatFractionAmount(amount);
  }

  /// A fraction amount in notation glyphs: `1¼`, `1½`, `2½`. A whole amount
  /// is spelled out (`two`): a line that opens with a bare number reads it
  /// as a beat count (`2 poussette` is a 2-beat poussette), and the poussette
  /// line opens with its fraction. Unlike [_formatRotation] it never says
  /// `once`/`twice`, which would misread as a count of figures.
  static String _formatFractionAmount(num amount) {
    final whole = amount ~/ 1;
    if (amount == whole) return _numberWord(whole);
    final glyph = switch (amount - whole) {
      0.25 => '¼',
      0.5 => '½',
      0.75 => '¾',
      _ => null,
    };
    if (glyph == null) return _formatNumber(amount);
    return whole == 0 ? glyph : '$whole$glyph';
  }

  /// A fraction amount spoken: `one and a half`, `two`, `two and a quarter`.
  static String _formatFractionAmountVerbose(num amount) {
    final whole = amount ~/ 1;
    final part = switch (amount - whole) {
      0 => '',
      0.25 => 'a quarter',
      0.5 => 'a half',
      0.75 => 'three quarters',
      _ => null,
    };
    if (part == null) return _formatNumber(amount);
    if (whole == 0) return part;
    final wholeWord = _numberWord(whole);
    return part.isEmpty ? wholeWord : '$wholeWord and $part';
  }

  /// Spelled-out fraction words for [ParamKind.fraction], avoiding the
  /// camelCase humanization ([_humanize] turns `threeQuarter` into
  /// `three quarter`) that reads awkwardly aloud.
  static String _formatFractionVerbose(String fraction) {
    switch (fraction) {
      case 'quarter':
        return 'a quarter';
      case 'half':
        return 'half';
      case 'threeQuarter':
        return 'three quarters';
      case 'full':
        return 'the whole way';
      default:
        return _humanize(fraction);
    }
  }

  /// Small whole-number words for spoken rotation counts (`one`, `two`, …),
  /// falling back to digits beyond the range figures ever use.
  static String _numberWord(int n) {
    const words = [
      'zero',
      'one',
      'two',
      'three',
      'four',
      'five',
      'six',
      'seven',
      'eight',
      'nine',
      'ten',
    ];
    return (n >= 0 && n < words.length) ? words[n] : n.toString();
  }
}

/// The three free-text substitutors for one [Dialect], each compiled on first
/// use. The rules are the same maps the renderer always built per call.
class _DisplaySubstitutors {
  _DisplaySubstitutors(this._dialect);

  final Dialect _dialect;

  late final Substitutor roles = _compile(
    FigureRenderer._roleDisplayTerms(_dialect),
  );

  late final Substitutor discouraged = _compile(
    FigureRenderer._discouragedDisplayTerms(_dialect),
  );

  late final Substitutor merged = _compile({
    ...FigureRenderer._roleDisplayTerms(_dialect),
    ...FigureRenderer._discouragedDisplayTerms(_dialect),
  });

  static Substitutor _compile(Map<String, String> terms) =>
      Substitutor(terms, caseInsensitive: true, preserveCase: true);
}

/// [dialect]'s name for the figure of your own [id] (#1023): its `moves`
/// entry under `userFigure:<id>` ([userFigureKeyFor]), or null when it has
/// none, or a blank one. A `%S` has no side to fill for such a figure, so a
/// name holding one is not used either.
String? dialectUserFigureName(Dialect dialect, String id) {
  final name = dialect.moves[userFigureKeyFor(id)];
  if (name == null || name.trim().isEmpty || name.contains('%S')) return null;
  return name;
}

/// [dialect]'s wording for the figure of your own [id] (#1023): its
/// `moveWordings` entry under `userFigure:<id>`, or null when it has none or
/// the entry can't stand in for [definition]'s own template: it is not a valid
/// wording ([FigureRenderer.isValidMoveWordingTemplate]), or it uses a slot the figure
/// doesn't have, as after a parameter was removed, or a condition tests one
/// or a value it doesn't have ([wordingConditionsFit]). The figure's own
/// wording is used then.
String? dialectUserFigureWording(
  Dialect dialect,
  String id,
  UserFigureDefinition definition,
) {
  final wording = dialect.moveWordings[userFigureKeyFor(id)];
  return _fitsUserFigure(wording, definition) ? wording : null;
}

/// How the figure of your own [id] reads as a modifier's child in [dialect]
/// (#2996): the dialect's gerundive wording for it, else the figure's own
/// ([UserFigureDefinition.gerundTemplate]), or null when neither is given or
/// can be used ([dialectUserFigureWording]'s rules).
///
/// The figure's own is passed over in a dialect that words the figure itself:
/// it was written to go with the wording that dialect replaced. A copy of the
/// figure's own wording, as the dialect editor starts one, replaces nothing.
String? userFigureGerund(
  Dialect dialect,
  String id,
  UserFigureDefinition definition,
) {
  final given = dialect.moveWordings[gerundWordingKey(userFigureKeyFor(id))];
  if (_fitsUserFigure(given, definition)) return given;
  final plain = dialectUserFigureWording(dialect, id, definition);
  if (plain != null && plain.trim() != definition.template.trim()) return null;
  final own = definition.gerundTemplate;
  return _fitsUserFigure(own, definition) ? own : null;
}

/// Whether [wording] can stand for [definition]'s template: well formed, and
/// using and testing only what the figure offers.
bool _fitsUserFigure(String? wording, UserFigureDefinition definition) {
  final nodes = wording == null ? null : parseStoredWording(wording);
  return wording != null &&
      nodes != null &&
      FigureRenderer.isValidMoveWordingTemplate(wording) &&
      wordingConditionsFit(nodes, definition.wordingSubjects) &&
      definition.slots.containsAll(userFigureTemplateSlots(wording));
}

/// [dialect] without its name and wordings for the figure of your own [id]
/// (#1023): what deleting the figure leaves of it (plan C9). The same
/// instance when it has neither.
Dialect dialectWithoutUserFigure(Dialect dialect, String id) {
  final key = userFigureKeyFor(id);
  final gerund = gerundWordingKey(key);
  if (!dialect.moves.containsKey(key) &&
      !dialect.moveWordings.containsKey(key) &&
      !dialect.moveWordings.containsKey(gerund)) {
    return dialect;
  }
  return dialect.copyWith(
    moves: {...dialect.moves}..remove(key),
    moveWordings: {...dialect.moveWordings}
      ..remove(key)
      ..remove(gerund),
  );
}

/// [figures] with each use of the figure of your own [id] (#1023), inside
/// containers too, made plain text with the line it renders to through
/// [renderer] now: what deleting the figure makes of its uses (maintainer
/// decision 2), in a dance or a list of default figures (plan C9). [renderer]
/// must still hold the figure; a use it can't render keeps its stored line.
/// The same list when nothing uses it.
List<Figure> freezeUserFigureUsesIn(
  List<Figure> figures,
  String id,
  FigureRenderer renderer,
) => mapFigureLeaves(
  figures,
  (figure) => userFigureUseOf(figure)?.id == id
      ? detachUserFigureUse(
          figure,
          text: renderer.renderUserFigureCanonical(figure),
        )
      : figure,
);
