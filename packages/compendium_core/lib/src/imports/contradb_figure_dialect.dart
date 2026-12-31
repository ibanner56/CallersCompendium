import '../model/figure.dart';
import '../taxonomy/contra_taxonomy.dart';
import '../taxonomy/mirror_figures.dart';
import '../taxonomy/dance_formation_context.dart';
import '../taxonomy/dance_vocabulary.dart'
    show displayDirectionPhrases, displayFacingPhrases, seriesDancerPhrases;
import '../taxonomy/param_opposites.dart';
import '../taxonomy/param_types.dart';
import '../taxonomy/taxonomy.dart';
import 'callersbox_figure_dialect.dart' show hasTopLevelSeparator;
import 'contradb_dancer_vocab.dart';
import 'figure_parser.dart';
import 'figure_text_scrub.dart';
import '../taxonomy/roll_away_relationships.dart';
import 'while_container.dart';

/// The ContraDB-HTML figure front-end: a set of reverse-parsers that mirror
/// ContraDB's `libfigure` `<move>Words` renderers (as observed in the
/// server-rendered `contradb.com/dances/N` HTML) and map a rendered figure
/// string back to our taxonomy [FigureMatch].
///
/// ## Why a ContraDB-specific front-end
/// ContraDB renders each figure by a deterministic per-move function over its
/// structured parameters, in a FIXED default dialect (an empty substitution map
/// upstream, so roles render as `gentlespoons`/`ladles` — already canonicalised
/// to `role1s`/`role2s` by [scrubFigureText] before we see them). Because the
/// forward render is deterministic, the inverse is too: each recognizer matches
/// its move's exact rendered template as an ANCHORED PREFIX and reads the params
/// straight back out.
///
/// ## Notes render as a verbatim tail (the reason for the prefix match)
/// ContraDB appends a figure's free-text note to the computed render with NO
/// separator — the note carries its own punctuation (`- don't let go`,
/// `to long wavy lines`, `, hi`). There is therefore no delimiter to split on;
/// the ONLY reliable boundary is the end of the recognised template. Each
/// recognizer consumes its complete template and returns whatever verbatim text
/// trails as [FigureMatch.note], which [parseFigureLine] stores on
/// [Figure.note]. A recognizer that cannot account for its whole template
/// returns `null` and the line falls through to the shared canonical recognizer
/// and, failing that, the custom fallback — so a partial match never yields a
/// structured figure with a bogus note.
///
/// ## Security
/// The text reaching these recognizers has already passed through
/// [scrubFigureText] → [sanitizeImportedText] (control/bidi/zero-width stripping,
/// OWASP display-spoofing hygiene), so an extracted note is sanitised plain
/// data. Notes are stored as data on [Figure.note] and never interpreted or
/// rendered as HTML.
///
/// This is the front-end for text that is NOT known to come from ContraDB: it
/// is first in the free-text fan-out (`figureFanOutFrontEnds`), which reads
/// typed lines, the app's own display and saved import-gap customs. A real
/// ContraDB import reads with [contraDbImportFigureFrontEnd] instead, which
/// differs only in how it reads a star promenade.
const FigureFrontEnd contraDbHtmlFigureFrontEnd = FigureFrontEnd(
  preRecognizers: _recognizers,
  declineToCustom: _declineStarPromenade,
);

/// The front-end for a line ContraDB rendered: [contraDbHtmlFigureFrontEnd],
/// plus ContraDB's star promenade (taxonomy v41, #2789).
///
/// ContraDB's subject on a star promenade names the dancers in the CENTER,
/// while the app's own wording, and The Caller's Box's, names whom they pick
/// up (`who`, #843). The two read the same words differently (`role2s star
/// promenade ½` is a center of role2s here and a `who` of role2s anywhere
/// else), so only a line known to be ContraDB's is read the ContraDB way:
/// `contradb_html_adapter.dart` passes `fromContraDb` to
/// [parseContraDbFigureLine]; so does the re-check of import-gap customs for a
/// dance whose provenance is ContraDB (#2891). Every other caller keeps the
/// veto, so text typed into the app, its own display read back, and any other
/// dance's saved custom reparsed all read the subject as `who`, as before.
///
/// No veto here: [_contraDbStarPromenade] runs first and either structures the
/// line or sends it to custom itself, so the shared recognizer, which reads
/// the subject as `who`, never sees it.
const FigureFrontEnd contraDbImportFigureFrontEnd = FigureFrontEnd(
  preRecognizers: [_contraDbStarPromenade, ..._recognizers],
);

/// Vetoes `star promenade` lines in text not known to be ContraDB's, so they
/// reach the custom fallback rather than being structured by this front-end
/// (taxonomy v26, #843). The fan-out then lets The Caller's Box front-end
/// read them, with the subject as `who`.
///
/// **Deleting the recognizer is not enough, and that is the whole reason this
/// hook exists.** The shared recognizers in `figure_parser.dart` are
/// source-neutral, and one of them recognises `star promenade` for every
/// front-end. So removing ContraDB's own recognizer merely handed the line to
/// the shared one, which reads the prose subject as `who` — and ContraDB's
/// subject is the role with a hand in the CENTER, while our `who` now names the
/// dancer you PICK UP on the side (owner ruling, 2026-08-06). The line would
/// have kept structuring, with the wrong dancers, and no test that only checked
/// the dialect file would have noticed.
///
/// Anchored on the two-word phrase so a plain `promenade` — a different move,
/// with an unaffected reading — is untouched.
///
/// A real ContraDB import no longer comes through here: since taxonomy v41
/// (#2789) [contraDbImportFigureFrontEnd] structures it, with ContraDB's
/// subject as the `center`.
///
/// **Case-insensitivity comes from the regex flag, NOT from the input.**
/// Matching runs on the SCRUBBED text, which is role-canonicalized but is
/// **not** lowercased — `scrubFigureText` never lowercases, and `_normalize`
/// (which does) runs AFTER this veto. So `Gentlespoons Star Promenade Right 1`
/// scrubs to `role1s Star Promenade Right 1`, with the casing intact, and is
/// caught only because [_starPromenadeVeto] is declared `caseSensitive: false`.
/// Verified: the same pattern without that flag does not match that string.
///
/// This is spelled out because the earlier wording credited the input, which
/// was wrong in a way that would not surface here — the veto works either way —
/// but would bite the next person to add one: drop the flag, trust the comment,
/// and you ship a matcher that silently misses every capitalised line.
bool _declineStarPromenade(String scrubbed) =>
    _starPromenadeVeto.hasMatch(scrubbed);

/// Whether [text] names a star promenade, by the words [_declineStarPromenade]
/// vetoes. The re-check of import-gap customs (`reparse_custom_figures.dart`)
/// reads such a line by its dance's provenance (#2891): the text cannot tell
/// whose wording it is, and a ContraDB line read as The Caller's Box's puts
/// ContraDB's center in `who`.
bool mentionsStarPromenade(String text) => _starPromenadeVeto.hasMatch(text);

/// `caseSensitive: false` is LOAD-BEARING — see [_declineStarPromenade]. The
/// scrubbed text this runs against retains its source casing.
final RegExp _starPromenadeVeto = RegExp(
  r'\bstar\s+promenades?\b',
  caseSensitive: false,
);

/// A "while"/"whiles" simultaneity connective, matched as a whole word
/// (case-insensitive) rather than a literal substring — `while` is itself a
/// substring of `whiles` (see ContraDB dance #1603, "Eye Of The Tiger": "…
/// whiles ladles slide left …"), so a literal match would cut `whiles`
/// mid-word. Shared with the Caller's Box front-end via [whileConnective].
final RegExp _whileConnective = whileConnective;

/// Parses one ContraDB free-text figure line, fanning a general `A while B` /
/// `A whiles B` connective out into a container when — and only when —
/// ordinary recognition does not already resolve the WHOLE line to a
/// structured (non-custom) figure. The container is a [Figure.modifier] when
/// [whileModifierContainer] accepts the two sides (a whole-set core such as
/// `long lines forward` and a `roll away`/`give & take` that changes how it is
/// danced), and otherwise a [Figure.meanwhile] (#591, part of the #572
/// "meanwhile" epic: two groups acting at once).
///
/// ## Precedence (locked #591 requirement)
/// The named combined moves `boxCirculateWords` ([_boxCirculate], "box
/// circulate - WHO cross while OTHER loop …") and the bare ContraDB form
/// ([_boxCirculateBare], "WHO cross while OTHER loop …") — and every OTHER
/// recognizer in the front end this call reads with (plus the canonical shared
/// recognizers) get
/// their full, unmodified first attempt at the WHOLE line via the ordinary
/// [parseFigureLine] call below. Only when that degrades to custom does this
/// function look for a general top-level `while`/`whiles` connective, so a
/// dedicated combined move ALWAYS wins and is never rerouted into a generic
/// `meanwhile` fan-out.
///
/// The `allemandeOrbitWords` combined line (e.g. ContraDB #1717 "…ladles
/// allemande left 1½ around while the gentlespoons orbit clockwise ½ around")
/// is the ONE exception: the fused `allemande_orbit` move was retired (issue
/// #295), so it is now resolved by [_allemandeOrbitMeanwhile] into a
/// `meanwhile[allemande, orbit]` container. That check runs right after the
/// generic parse (and is preferred over it) so the combined template keeps the
/// same first-crack precedence it always had, while emitting a container
/// instead of a fused figure.
///
/// ## Why the container can't be a [FigureMatch] pre-recognizer
/// `meanwhileMove` is a *structural* id (like `customMove`) and is
/// deliberately NOT registered in the ContraDB [Taxonomy], so
/// [Taxonomy.validateFigure] would reject it as an `unknown_move` if it ever
/// reached that check. [Figure.meanwhile] is therefore built DIRECTLY here
/// (both for the general `while` fan-out and for [_allemandeOrbitMeanwhile]),
/// bypassing [parseFigureLine]'s validate step entirely — exactly how
/// `customFigure` already bypasses it.
///
/// ## Fidelity rules (mirrors the CallersBox `||` fan-out in
/// `callersbox_figure_dialect.dart`)
/// - **Prefer-custom.** Each side is parsed via the SAME [parseFigureLine] and
///   front end used for the whole line ([contraDbImportFigureFrontEnd] when
///   `fromContraDb`, else [contraDbHtmlFigureFrontEnd]), then, if that leaves
///   it custom, as a forward and back ([parseMeanwhileSide], #2808), so a side
///   that fails to structure becomes its own custom sub-figure (already
///   scrubbed/sanitised — #444/#611 parity is automatic, since
///   [parseFigureLine] always scrubs first) rather than collapsing the whole
///   line back to one whole-line custom figure.
/// - **Shared container beats.** The source states ONE combined total for
///   the whole line, so it rides on the container's `beats`
///   ([Figure.meanwhile]'s `beats` parameter); both sides are beats-absent —
///   this keeps [deriveSections]' cumulative beat total byte-identical to the
///   pre-#591 whole-custom line.
/// - **Security bound.** [splitTopLevelOnWord] only ever splits on the FIRST
///   top-level connective, so this always yields exactly 2 sides — always
///   within [kMaxMeanwhileSides]. Sides are ordinary (non-container) figures
///   from [parseFigureLine], so this importer path cannot create a nested
///   container and the direct factory call is safe. The persisted model still
///   permits one bounded other-kind nesting level.
///
/// [fromContraDb] says the line is ContraDB's own rendering (a ContraDB
/// import), which reads a star promenade's subject as its center
/// ([contraDbImportFigureFrontEnd]); without it the line is read as text of
/// unknown origin ([contraDbHtmlFigureFrontEnd]).
Figure? parseContraDbFigureLine(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
  String Function(String)? scrub,
  bool fromContraDb = false,
}) {
  final frontEnd = fromContraDb
      ? contraDbImportFigureFrontEnd
      : contraDbHtmlFigureFrontEnd;
  final whole = parseFigureLine(
    rawText,
    beats: beats,
    progression: progression,
    taxonomy: taxonomy,
    scrub: scrub,
    frontEnd: frontEnd,
  );
  if (whole == null) return null;
  // Issue #295: the combined `allemandeOrbitWords` line becomes
  // `meanwhile[allemande, orbit]` (the fused `allemande_orbit` move was
  // retired at taxonomy v19). Handled here — after the generic parse, but
  // preferred over it when it resolves — so the named combined template keeps
  // the SAME "first crack at the whole line" precedence the fused
  // `_allemandeOrbit` recognizer previously held, while now emitting a
  // container instead of one fused figure. It reads the scrubbed text (the
  // same normalization the recognizers see) and builds the container directly,
  // bypassing validate exactly like the `while` fan-out below.
  final combinedOrbit = _allemandeOrbitMeanwhile(
    (scrub ?? scrubFigureText)(rawText),
    beats: beats,
    progression: progression,
  );
  if (combinedOrbit != null) return combinedOrbit;
  // A structured prefix-match recognizer (e.g. `_balance`) can capture
  // everything after its own template as a verbatim NOTE — including a
  // `while`/`whiles` connective it has no business absorbing. Trust a
  // non-custom whole-line parse UNLESS its note swallowed that connective;
  // this mirrors `_noteSwallowedCompound` in `figure_front_end_fan_out.dart`
  // (the same guard for `||`/`;`) — a dedicated recognizer like
  // `_allemandeOrbit`/`_boxCirculate` fully consumes its template (empty
  // note), so this never rejects a genuine named-combined-move precedence
  // win; it only rejects an unrelated recognizer greedily swallowing the
  // rest of the line.
  final noteSwallowedConnective =
      whole.note != null &&
      splitTopLevelOnWord(whole.note!, _whileConnective) != null;
  // Nothing to fan out — return unchanged. This is the precedence guarantee
  // above: every named recognizer keeps first crack at the whole line,
  // completely unmodified.
  if (!whole.isCustom && !noteSwallowedConnective) return whole;

  // A `||` line's sides meet at the `||`, which ContraDB never writes: a `while`
  // in one of them (`Men petronella turn || Women trade by left while spinning
  // right`, the Caller's Box 10171) is that side's own, and the Caller's Box
  // reader splits the line.
  if (hasTopLevelSeparator(rawText, '||')) return whole;
  final sides = splitTopLevelOnWord(rawText, _whileConnective);
  // No top-level connective, or a degenerate split (`while B` / `A while`,
  // i.e. one side empty) → decline the fan-out and keep the original
  // whole-line result (today's unchanged behaviour).
  if (sides == null || sides.any((s) => s.isEmpty)) return whole;
  if (everySideFaces(sides, scrub: scrub)) return whole;

  final safeBeats = beats < 0 ? 0 : beats;
  final figures = <Figure>[];
  for (final side in sides) {
    final f = parseMeanwhileSide(
      side,
      taxonomy: taxonomy,
      scrub: scrub,
      frontEnd: frontEnd,
    );
    // `f` is only `null` when `side` is empty after scrubbing (defensive —
    // decline the fan-out rather than drop a side; `whole` still preserves
    // the full source text).
    if (f == null) return whole;
    figures.add(f);
  }
  return whileModifierContainer(
        figures,
        beats: safeBeats,
        progression: progression,
      ) ??
      Figure.meanwhile(
        figures: figures,
        beats: safeBeats,
        progression: progression,
      );
}

/// Order matters: the first non-null result wins. More specific templates that
/// share a prefix with a broader one are listed first (e.g. a subject `balance
/// & swing` before a plain subject `balance`, `balance the ring` before
/// `balance`).
const List<FigureMatch? Function(String)> _recognizers =
    <FigureMatch? Function(String)>[
      _swingEndFacingDisplay,
      _swing,
      _passTheOcean,
      _passTheOceanDisplay,
      _formAShortWave,
      _formShortWavesDisplay,
      // Ahead of [_formLongWaves], which takes any tail as its note and so
      // would read the display's clause as a note.
      _formLongWavesDisplay,
      _formLongWaves,
      _hey,
      _longLines,
      _balanceTheRing,
      _petronella,
      _roryOMore,
      _pullByDirection,
      _balance,
      _doSiDo,
      _allemande,
      _circle,
      _slideAlongSet,
      _chain,
      _rightLeftThrough,
      _star,
      _promenade,
      _boxTheGnat,
      _californiaTwirl,
      _butterflyWhirl,
      _standStill,
      _gyre,
      _archAndDive,
      _giveAndTake,
      _rollAway,
      _turnAlone,
      _madRobinDisplay,
      _madRobin,
      _passBy,
      _tradeBy,
      _passThrough,
      _pullByDancers,
      // Ahead of [_gate]: ContraDB's own wording (`to face up the set`) is not
      // the display's, so it falls through to [_gate] whole.
      // Taxonomy v40 (#770): the display of a hand cast, read as a gate's.
      _handCastDisplay,
      _gateDisplay,
      _courtesyTurnFacingDisplay,
      _gate,
      _contraCorners,
      _zigZagDisplay,
      _zigZag,
      _boxCirculateBare,
      _boxCirculate,
      _slice,
      _revolvingDoor,
      _facingStar,
      _poussetteDisplay,
      _poussette,
      _crossTrails,
      _downTheHall,
      _upTheHall,
      _figure8Display,
      _figure8,
      _squareThroughDisplay,
      _squareThrough,
      _formALongWave,
      _formALongWaveInPlace,
      _dolphinHey,
    ];

// --- Recognizers ------------------------------------------------------------

/// A leading dancer set that is not `everyone`, or null with [s] left where it
/// was. For a figure whose display names who does it only while it is not the
/// whole set (a circle, a star).
String? _optionalSubject(_Scan s) {
  final save = s.pos;
  final who = _subject(s);
  if (who == null || who == 'everyone') {
    s.reset(save);
    return null;
  }
  return who;
}

/// swingWords: `<who> [balance &] [long] swing`.
FigureMatch? _swing(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  final params = <String, Object?>{'who': who};
  if (s.eat('balance')) {
    // A bare "balance" without the "&" belongs to the `balance` move, not the
    // swing prefix — bail so the correct recognizer handles it.
    if (!s.eat('&')) return null;
    params['prefix'] = 'balance';
  } else if (s.eat('meltdown')) {
    params['prefix'] = 'meltdown';
  }
  if (s.peek() == 'long') {
    s.take();
    params['beats'] = 16;
  }
  if (!s.eat('swing')) return null;
  return FigureMatch('swing', params: params, note: s.note());
}

/// longLinesWords: `long lines forward` (goBack=false) or
/// `long lines forward & back` (goBack=true).
FigureMatch? _longLines(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('long lines')) return null;
  if (!s.eat('forward')) return null;
  var goBack = false;
  final save = s.pos;
  if (s.eat('&') && s.eat('back')) {
    goBack = true;
  } else {
    s.reset(save);
  }
  return FigureMatch('long_lines', params: {'goBack': goBack}, note: s.note());
}

/// `balance the ring`, stored under its own id: `balance_the_ring`, an alias
/// of `balance` pinned to everyone in a ring since taxonomy v41 (#2809).
FigureMatch? _balanceTheRing(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('balance the ring')) return null;
  return FigureMatch('balance_the_ring', note: s.note());
}

/// balanceWords: `<who> balance`, or bare `balance` when who == everyone.
FigureMatch? _balance(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (!s.eat('balance')) return null;
  // A trailing "&" always marks a `balance & <move>` compound (swing, rory,
  // petronella, pull by, box circulate, …) emitted by the `bal` param's
  // "balance & " render — never a plain balance — so decline regardless of
  // subject and let the specific recognizer claim it (#578). "balance the ..."
  // likewise belongs to another move; guard it only in the subject-less case
  // (a stated subject already disambiguates a plain balance).
  if (s.peek() == '&') return null;
  if (who == null && s.peek() == 'the') return null;
  return FigureMatch(
    'balance',
    params: {'who': who ?? 'everyone'},
    note: s.note(),
  );
}

/// doSiDoWords: `<who> do si do [<rotation>]` (the shoulder is never rendered).
FigureMatch? _doSiDo(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eatPhrase('do si do')) return null;
  final params = <String, Object?>{'who': who};
  final rot = _rotation(s.peek());
  if (rot != null) {
    s.take();
    params['travel'] = rot;
  }
  return FigureMatch('do_si_do', params: params, note: s.note());
}

/// Issue #295: the ContraDB `allemandeOrbitWords` combined line — e.g. #1717
/// "…ladles allemande left 1½ around while the gentlespoons orbit clockwise ½
/// around" — is modeled as `meanwhile[allemande, orbit]` (the fused
/// `allemande_orbit` move was RETIRED at taxonomy v19). The source states BOTH
/// the orbit direction AND the orbiting pair, so the container is built with
/// full fidelity (no derivation): `allemande{who, hand, travel: inner}` +
/// `orbit{who: who2, direction: direction, travel: outer}`, both sides
/// beats-absent
/// so the shared line total rides on the container's `beats` (keeping
/// [deriveSections]' cumulative total byte-identical to the pre-split fused
/// line). Returns null — declining to a plain allemande / custom — unless the
/// whole "WHO allemande HAND INNER around while the WHO2 orbit DIR [OUTER]
/// [around]" template resolves. Any trailing prose that still carries a
/// top-level `while`/`whiles` is left for the general fan-out rather than
/// swallowed into the container note.
///
/// `meanwhileMove` is a structural id (like `customMove`) that the ContraDB
/// [Taxonomy] deliberately does not register, so the container is built
/// DIRECTLY here — exactly like [parseContraDbFigureLine]'s `while` fan-out —
/// bypassing [parseFigureLine]'s validate step. Sides are ordinary
/// (non-container) figures, so this importer-specific path cannot create a
/// nested container; the persisted model still permits bounded other-kind
/// nesting elsewhere.
Figure? _allemandeOrbitMeanwhile(
  String text, {
  required int beats,
  required bool progression,
}) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eat('allemande')) return null;
  final hand = _leftRight(s.peek());
  if (hand == null) return null;
  s.take();
  final inner = _rotation(s.peek());
  if (inner == null) return null;
  s.take();
  if (!s.eat('around')) return null;
  if (!s.eatPhrase('while the')) return null;
  final who2 = _subject(s); // the orbiting pair
  if (who2 == null) return null;
  if (!s.eat('orbit')) return null;
  final String direction;
  if (s.eatPhrase('counter clockwise')) {
    direction = 'counterclockwise';
  } else if (s.eat('clockwise')) {
    direction = 'clockwise';
  } else {
    // The direction word is always rendered; if absent this isn't an orbit.
    return null;
  }
  final orbitParams = <String, Object?>{'who': who2, 'direction': direction};
  final outer = _rotation(s.peek());
  if (outer != null) {
    s.take();
    orbitParams['travel'] = outer;
  }
  s.eat('around');
  // Leftover after the template is trailing prose. If it still carries a
  // top-level while/whiles connective, decline so the general fan-out can
  // represent that further simultaneity rather than dropping it into a note.
  final note = s.note();
  if (note != null && splitTopLevelOnWord(note, _whileConnective) != null) {
    return null;
  }
  return Figure.meanwhile(
    figures: [
      Figure(
        move: 'allemande',
        params: {'who': who, 'hand': hand, 'travel': inner},
      ),
      Figure(move: 'orbit', params: orbitParams),
    ],
    beats: beats < 0 ? 0 : beats,
    progression: progression,
    note: note,
  );
}

/// allemande (generic renderer): `<who> allemande <hand> <rotation>`.
FigureMatch? _allemande(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eat('allemande')) return null;
  final hand = _leftRight(s.peek());
  if (hand == null) return null; // allemande always renders a hand
  s.take();
  final params = <String, Object?>{'who': who, 'hand': hand};
  final rot = _rotation(s.peek());
  if (rot != null) {
    s.take();
    params['travel'] = rot;
  }
  return FigureMatch('allemande', params: params, note: s.note());
}

/// circle (generic renderer): `circle {left|right} {n} places`, and the app's
/// display of a single-file circle, `single file circle {left|right} …`
/// (#2121).
///
/// Issue #634: ContraDB free text occasionally phrases a single-file
/// circulation around the ring as `promenade single file around the
/// circle|ring {n} places` (real render: Travels with Rick and Kim #455) —
/// a single-file CIRCLE, not the `promenade` move (this taxonomy has no
/// separate `circle_left` id; `direction` already spans left/right). The owner
/// flagged this as the more fragile of the two #634 mappings, so it is
/// recognized ONLY as this exact, fully-anchored phrase — no partial match,
/// no fallback — and always defaults `direction` to `left` (the phrasing never
/// states a direction).
FigureMatch? _circle(String text) {
  final s = _Scan(text);
  final singleFileSave = s.pos;
  if (s.eatPhrase('promenade single file around the')) {
    final ringNoun = s.peek();
    if (ringNoun == 'circle' || ringNoun == 'ring') {
      s.take();
      final params = <String, Object?>{'direction': 'left', 'singleFile': true};
      _eatPlaces(s, params);
      return FigureMatch('circle', params: params, note: s.note());
    }
  }
  s.reset(singleFileSave);

  // The app's own display leads with who circles while it is not everyone
  // (taxonomy v41, #3022), so that line reads back.
  final who = _optionalSubject(s);
  final singleFile = s.eatPhrase('single file');
  if (!s.eat('circle')) return null;
  final turn = _leftRight(s.peek());
  if (turn == null) return null;
  s.take();
  final params = <String, Object?>{
    'who': ?who,
    'direction': turn,
    if (singleFile) 'singleFile': true,
  };
  _eatPlaces(s, params);
  return FigureMatch('circle', params: params, note: s.note());
}

/// Consumes an optional trailing `<n> places`/`<n> place` into `places` on
/// [params], leaving the cursor put when the count/unit isn't a complete
/// pair. Shared by both `_circle` branches above.
void _eatPlaces(_Scan s, Map<String, Object?> params) {
  final n = int.tryParse(s.peek() ?? '');
  if (n == null) return;
  final save = s.pos;
  s.take();
  if (s.eat('places') || s.eat('place')) {
    params['places'] = n;
  } else {
    s.reset(save);
  }
}

/// slideAlongSetWords: `slide <left|right> along set`.
FigureMatch? _slideAlongSet(String text) {
  final s = _Scan(text);
  if (!s.eat('slide')) return null;
  final dir = _leftRight(s.peek());
  if (dir == null) return null;
  s.take();
  if (!s.eatPhrase('along set')) return null;
  return FigureMatch('slide_along_set', params: {'slide': dir}, note: s.note());
}

/// chainWords: `[<left|right> diagonal]`, `<role1s|role2s>` (or, v40, a
/// numbered role such as `next role2s`),
/// `[<left|right>-hand]`, `chain`. The leading diagonal qualifier renders only
/// for non-default values (real render: The Judge — `left diagonal ladles
/// chain to shadow`) and maps to the `where` param; the ubiquitous form is a
/// bare `ladles chain`. The hand slot (v28, #976) sits between the subject
/// and `chain`, matching ContraDB's `chainWords` order (`words(sdiag, swho,
/// thand, smove)`, `figure.js:266-278`) — hyphenated (`left-hand`) because
/// that is [_leftRight]'s inverse: ContraDB's renderer emits
/// `shand + "-hand"` (`figure.js:275`), never a bare side, for this move. A
/// bare `<role> chain` (no hand token) sets the role-implied side via
/// [chainHandForWho] — the role word IS the source stating the hand (#976
/// §6.1.2) — which [_subject]'s role1s/role2s requirement above guarantees
/// is always present here, so the role-word-scoping rule (#976 §6.1.3) is
/// satisfied by construction and needs no extra guard in THIS parser.
/// ContraDB's wildcard hand (`*-hand`, `figure.js:271-272`) declines the
/// whole line to `custom` — consistent with `_leftRight` already declining
/// bare `*` for every other move here. A trailing positional qualifier
/// (e.g. `to shadow`) survives verbatim as the note (Q2: shadow kept as a
/// note, never fabricated into a dancer target).
FigureMatch? _chain(String text) {
  final s = _Scan(text);
  String? dir;
  final diagSave = s.pos;
  final diagSide = _leftRight(s.peek());
  if (diagSide != null) {
    s.take();
    if (s.eat('diagonal')) {
      dir = diagSide == 'left' ? 'leftDiagonal' : 'rightDiagonal';
    } else {
      s.reset(diagSave);
    }
  }
  final who = _subject(s);
  // A role, or (v40) a role among the previous or next neighbours: exactly
  // the subjects [chainHandForWho] gives a hand.
  if (who == null || chainHandForWho(who) == null) return null;
  final handToken = s.peek();
  if (handToken == '*-hand') return null;
  String? statedHand;
  if (handToken == 'left-hand') {
    statedHand = 'left';
    s.take();
  } else if (handToken == 'right-hand') {
    statedHand = 'right';
    s.take();
  }
  if (!s.eat('chain')) return null;
  final params = <String, Object?>{
    'who': who,
    'hand': statedHand ?? chainHandForWho(who),
  };
  if (dir != null) params['where'] = dir;
  _readTrailingDisplayDirection(s, params);
  return FigureMatch('chain', params: params, note: s.note());
}

/// pass_the_ocean (ContraDB `form an ocean wave` with pass_through=true).
/// Renders as: "pass through to an ocean wave [& balance] - CENTER by HAND in
/// the center, SIDES by HAND on the sides". The balance is kept INLINE here
/// (pass_the_ocean carries a balance param). Diagonal waves are deferred.
FigureMatch? _passTheOcean(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('pass through to')) return null;
  if (!(s.eat('a') || s.eat('an'))) return null;
  if (s.peek() == 'diagonal') return null;
  if (!s.eatPhrase('ocean wave')) return null;
  final balance = _eatAmpBalance(s);
  if (!s.eat('-')) return null;
  final center = _subject(s);
  if (center == null) return null;
  if (!s.eat('by')) return null;
  final centerHand = _leftRight(s.peek());
  if (centerHand == null) return null;
  s.take();
  if (!s.eatPhrase('in the center')) return null;
  final sides = _subject(s);
  if (sides == null) return null;
  if (!s.eat('by')) return null;
  final sideHand = _leftRight(s.peek());
  if (sideHand == null) return null;
  s.take();
  if (!s.eatPhrase('on the sides')) return null;
  return FigureMatch(
    'pass_the_ocean',
    params: {
      'where': 'across',
      if (balance) 'balance': true,
      'center': center,
      'centerHand': centerHand,
      'sides': sides,
    },
    note: s.note(),
  );
}

/// form_short_waves (ContraDB `form an ocean wave` with pass_through=false).
/// Renders as: "form an ocean wave [& balance] - CENTER by HAND hands and SIDES
/// by HAND hands". The balance is NOT stored here — when present it is emitted
/// as a SEPARATE balance figure by the adapter (the form_long_waves precedent);
/// the adapter re-detects it from the row text, so this recognizer just consumes
/// the "& balance" token. Diagonal waves are deferred.
FigureMatch? _formAShortWave(String text) {
  final s = _Scan(text);
  if (!s.eat('form')) return null;
  if (!(s.eat('a') || s.eat('an'))) return null;
  if (s.peek() == 'diagonal') return null;
  if (!s.eatPhrase('ocean wave')) return null;
  _eatAmpBalance(s); // consumed; the adapter emits the separate balance figure
  if (!s.eat('-')) return null;
  final center = _subject(s);
  if (center == null) return null;
  if (!s.eat('by')) return null;
  final centerHand = _leftRight(s.peek());
  if (centerHand == null) return null;
  s.take();
  if (!s.eat('hands')) return null;
  if (!s.eat('and')) return null;
  final sides = _subject(s);
  if (sides == null) return null;
  if (!s.eat('by')) return null;
  final sideHand = _leftRight(s.peek());
  if (sideHand == null) return null;
  s.take();
  if (!s.eat('hands')) return null;
  return FigureMatch(
    'form_short_waves',
    params: {
      'axis': 'across',
      'center': center,
      'centerHand': centerHand,
      'sides': sides,
    },
    note: s.note(),
  );
}

/// pass_the_ocean in the app's own display wording (#2121), which differs
/// from ContraDB's: "pass through to an ocean wave [a direction] - CENTER catch
/// HAND hands in the center, SIDES take HAND hands on the sides [and
/// balance]". The display derives the side hand from the center hand, so a
/// line whose two hands are not opposite is not this wording and is not read.
FigureMatch? _passTheOceanDisplay(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('pass through to')) return null;
  if (!(s.eat('a') || s.eat('an'))) return null;
  if (!s.eatPhrase('ocean wave')) return null;
  final where = _displayDirectionPhrase(s);
  if (!s.eat('-')) return null;
  final center = _displaySubject(s);
  if (center == null || !s.eat('catch')) return null;
  final centerHand = _leftRight(s.peek());
  if (centerHand == null) return null;
  s.take();
  if (!s.eatPhrase('hands in the center')) return null;
  final sides = _displaySubject(s);
  if (sides == null || !s.eat('take')) return null;
  if (s.peek() != _otherSide(centerHand)) return null;
  s.take();
  if (!s.eatPhrase('hands on the sides')) return null;
  final balance = s.eatPhrase('and balance');
  // Only the display's whole line: a tail would ride as a note the params
  // may contradict (`…, balance` with no balance read).
  if (s.peek() != null) return null;
  return FigureMatch(
    'pass_the_ocean',
    params: {
      'where': ?where,
      if (balance) 'balance': true,
      'center': center,
      'centerHand': centerHand,
      'sides': sides,
    },
  );
}

/// form_short_waves in the app's own display wording (#2121): "form short
/// waves - CENTER by the HAND in the center, SIDES by the HAND on the sides [-
/// and balance]". The wave's axis is not displayed, so it is not read. As for
/// [_passTheOceanDisplay], the two hands must be opposite.
FigureMatch? _formShortWavesDisplay(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('form short waves -')) return null;
  final center = _displaySubject(s);
  if (center == null || !s.eatPhrase('by the')) return null;
  final centerHand = _leftRight(s.peek());
  if (centerHand == null) return null;
  s.take();
  if (!s.eatPhrase('in the center')) return null;
  final sides = _displaySubject(s);
  if (sides == null || !s.eatPhrase('by the')) return null;
  if (s.peek() != _otherSide(centerHand)) return null;
  s.take();
  if (!s.eatPhrase('on the sides')) return null;
  final balance = s.eatPhrase('- and balance');
  // Only the display's whole line: a tail would ride as a note the params
  // may contradict (`…, balance` with no balance read).
  if (s.peek() != null) return null;
  return FigureMatch(
    'form_short_waves',
    params: {
      if (balance) 'balance': true,
      'center': center,
      'centerHand': centerHand,
      'sides': sides,
    },
  );
}

/// trade_the_wave (taxonomy v39) in the app's own display wording: "trade the
/// wave - all step forward and face AXIS, TRADERS pass right shoulder and
/// reform new short waves facing the other direction - CENTER by the HAND in
/// the center, SIDES by the HAND on the sides [- and balance]". ContraDB has no
/// such figure, so only the display's line is read, whole. The display derives
/// TRADERS from SIDES (`others` when they have no opposite) and the side hand
/// from the center hand, so a line where either disagrees is not this wording
/// and is not read.
///
/// Only free-text entry calls it (`parseFreeTextFigureEntry`), so a figure the
/// app displays reads back; it is not one of this reader's recognizers, so no
/// import reads it, as for [readDisplayedCourtesyTurnWithWhom]. The Caller's
/// Box writes trade the wave in its own gloss, which its own front end reads
/// (`tcbGlossedHeading`), not in this display wording.
FigureMatch? readDisplayedTradeTheWave(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('trade the wave - all step forward and face')) return null;
  final axis = _tradeTheWaveAxis(s);
  if (axis == null || !s.previousTokenEndsWith(',')) return null;
  final String? traders;
  if (s.eat('others')) {
    traders = null;
  } else {
    traders = _displaySubject(s);
    if (traders == null) return null;
  }
  if (!s.eatPhrase(
    'pass right shoulder and reform new short waves facing the other '
    'direction -',
  )) {
    return null;
  }
  final center = _displaySubject(s);
  if (center == null || !s.eatPhrase('by the')) return null;
  final centerHand = _leftRight(s.peek());
  if (centerHand == null) return null;
  s.take();
  if (!s.eatPhrase('in the center') || !s.previousTokenEndsWith(',')) {
    return null;
  }
  final sides = _displaySubject(s);
  if (sides == null || !s.eatPhrase('by the')) return null;
  if (s.peek() != _otherSide(centerHand)) return null;
  s.take();
  if (!s.eatPhrase('on the sides')) return null;
  if (ParamOpposites.of(ParamKind.dancerSet, sides) != traders) return null;
  final balance = s.eatPhrase('- and balance');
  if (s.peek() != null) return null;
  return FigureMatch(
    'trade_the_wave',
    params: {
      'axis': axis,
      if (balance) 'balance': true,
      'center': center,
      'centerHand': centerHand,
      'sides': sides,
    },
  );
}

/// The axis trade the wave's display names after "face": a direction token
/// as the renderer humanizes it ("across", "right diagonal", "up").
String? _tradeTheWaveAxis(_Scan s) {
  for (final MapEntry(key: words, value: token) in _tradeTheWaveAxes.entries) {
    if (s.eatPhrase(words)) return token;
  }
  return null;
}

/// [ParamVocab.directions] by their displayed words, for [_tradeTheWaveAxis].
final Map<String, String> _tradeTheWaveAxes = {
  for (final token in ParamVocab.directions)
    token.replaceAllMapped(_capital, (m) => ' ${m[0]!.toLowerCase()}'): token,
};

final RegExp _capital = RegExp('[A-Z]');

/// form_long_waves in the app's own display wording (#2121), which says
/// "facing" where ContraDB says "face" and adds the pair held and a balance:
/// "form long waves - [WHOM by the HAND,] WHO facing in, OTHER facing out [-
/// and balance]". The display derives OTHER from WHO, so a line naming any
/// other pair there is not this wording and is not read.
///
/// v40 (#2331): a second hold, `WHOM2 by the OTHER-HAND`, follows the first
/// when the display states both hands; a second hold by the SAME hand is not
/// this wording. A `who` of `unspecified` displays no facing, so a line with a
/// hold and no facing clause reads back with that sentinel — only in this
/// dashed form: the bare `form long waves` keeps its ContraDB meaning. With no
/// hold either, the dashed form is `form long waves - and balance`.
FigureMatch? _formLongWavesDisplay(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('form long waves -')) return null;
  final params = <String, Object?>{};
  final hold = s.pos;
  final whom = _displaySubject(s);
  final whomHand = whom == null || !s.eatPhrase('by the')
      ? null
      : _leftRight(s.peek());
  if (whomHand != null) {
    s.take();
    params['whom'] = whom;
    params['whomHand'] = whomHand;
    final second = s.pos;
    final whom2 = _displaySubject(s);
    final hand2 = whom2 == null || !s.eatPhrase('by the')
        ? null
        : _leftRight(s.peek());
    if (hand2 != null) {
      if (hand2 == whomHand) return null;
      s.take();
      params['whom2'] = whom2;
    } else {
      s.reset(second);
    }
    final rest = s.peek();
    if (rest == null || rest == '-') {
      params['who'] = ParamVocab.unspecified;
      if (s.eatPhrase('- and balance')) params['balance'] = true;
      if (s.peek() != null) return null;
      return FigureMatch('form_long_waves', params: params);
    }
  } else {
    s.reset(hold);
    // A bare long wave whose generic balance folded in states neither a hold
    // nor a facing: its display is `form long waves - and balance` (#2331).
    if (s.eatPhrase('and balance') && s.peek() == null) {
      return const FigureMatch(
        'form_long_waves',
        params: {'who': ParamVocab.unspecified, 'balance': true},
      );
    }
    s.reset(hold);
  }
  final who = _displaySubject(s);
  if (who == null || !s.eatPhrase('facing in')) return null;
  final other = _displaySubject(s);
  if (other == null || _invertPairHash[who] != other) return null;
  if (!s.eatPhrase('facing out')) return null;
  params['who'] = who;
  if (s.eatPhrase('- and balance')) params['balance'] = true;
  // Only the display's whole line: a tail would ride as a note the params
  // may contradict (`…, balance` with no balance read).
  if (s.peek() != null) return null;
  return FigureMatch('form_long_waves', params: params);
}

/// form_a_long_wave that dances neither in nor out (#2121): "WHO form a long
/// wave in the center [- balance the wave]", as the app's display and
/// ContraDB both write it. [_formALongWave] reads the three forms that dance
/// in or out.
FigureMatch? _formALongWaveInPlace(String text) {
  final s = _Scan(text);
  final who = _displaySubject(s);
  if (who == null) return null;
  if (!s.eatPhrase('form a long wave in the center')) return null;
  final balance = s.eat('-') && s.eatPhrase('balance the wave');
  // Only the display's whole line: a tail would ride as a note the params
  // may contradict (`…, balance` with no balance read).
  if (s.peek() != null) return null;
  return FigureMatch(
    'form_a_long_wave',
    params: {'who': who, 'in': false, 'out': false, 'balance': balance},
  );
}

/// The app's display of a `hand_cast` (taxonomy v40, #770), an alias of
/// `gate` shown through the gate's wording under its own name ("neighbor hand
/// cast ½ to face up the hall"): read as the same line with `gate` in its
/// place would be by [_gateDisplay], and tagged `hand_cast`. Only the display's
/// grammar, not ContraDB's general [_gate]: that would read "ones hand cast" as
/// the ones backing up, a slot The Caller's Box's "Ones hand cast" does not
/// state, so a hand cast naming only its dancers stays custom.
FigureMatch? _handCastDisplay(String text) {
  final at = _handCastPhrase.firstMatch(text);
  if (at == null) return null;
  final gate = _gateDisplay(text.replaceRange(at.start, at.end, 'gate'));
  if (gate == null || gate.forceCustom || gate.moveId != 'gate') return null;
  return FigureMatch(
    'hand_cast',
    params: gate.params,
    note: gate.note,
    assumedSubject: gate.assumedSubject,
  );
}

final RegExp _handCastPhrase = RegExp(r'\bhand\s+cast\b', caseSensitive: false);

/// The gate in the app's display wording (#2121), in the order the renderer
/// writes its slots: a subject, `mirror`, `gate`, up to two objects,
/// `clockwise` or `counterclockwise`, a turn, ", WHOM forward", and "to face
/// FACING". Every slot but `gate` is optional, as the display leaves an
/// unstated one out, and only the whole line is read. The display spells `counterclockwise` as one word, which
/// ContraDB's `_spinDir` does not read, so it is read here.
///
/// The subject is `who` or `pair`, which the display words alike. A line that
/// states a rotation (mirror, a spin or a turn) is The Caller's Box shape, whose
/// subject is the pair you gate with, as the shared grammar reads it; any
/// other is ContraDB's shape, whose subject is `who`. A "WHOM forward" clause
/// is written only when the subject is the pair. Of the objects, the display
/// writes the pair before `whom`; a lone object is read as `whom`, as
/// ContraDB's `<who> gate <whom>` is.
///
/// A line with nothing beyond a subject, and a Caller's Box shape that leaves
/// out the direction or the turn, are left to the readers that already decide
/// them.
FigureMatch? _gateDisplay(String text) {
  final s = _Scan(text);
  final subject = _displaySubject(s);
  final mirror = s.eat('mirror');
  if (!s.eat('gate')) return null;
  final objects = <String>[
    if (subject != null)
      for (var i = 0; i < 2; i++) ?_displaySubject(s),
  ];
  // `neighbor gate, larks forward`: with nothing between, the dancers after
  // the move are the forward clause, not an object.
  String? forward;
  if (objects.length == 1 && s.eat('forward')) forward = objects.removeLast();
  final spin = mirror ? null : _displaySpin(s);
  final turn = _rotation(s.peek());
  if (turn != null) s.take();
  if (objects.isEmpty && forward == null) {
    final save = s.pos;
    forward = _displaySubject(s);
    if (forward != null && !s.eat('forward')) {
      forward = null;
      s.reset(save);
    }
  }
  String? facing;
  if (s.eatPhrase('to face')) {
    facing = _displayFacing(s);
    if (facing == null) return null;
  }
  if (s.peek() != null) return null;
  final rotated = mirror || spin != null || turn != null;
  // A bare `gate`, or one with only a subject, states nothing this wording
  // adds: it is left to the readers that already decide it (an import keeps
  // `Partner gate` as text; free text reads it by name).
  if (objects.isEmpty && !rotated && facing == null && forward == null) {
    return null;
  }
  // A subject with a rotation is The Caller's Box shape, which the shared
  // grammar reads only when it states the direction AND the turn, never
  // filling in either (`Partner gate counterclockwise` stays text). The same
  // rule holds here, so an import reads that line as it did before.
  final rotationStated = (mirror || spin != null) && turn != null;
  if (subject != null && objects.isEmpty && rotated && !rotationStated) {
    return null;
  }
  final subjectIsPair = forward != null || (objects.isEmpty && rotated);
  return FigureMatch(
    'gate',
    params: {
      subjectIsPair ? 'pair' : 'who': ?subject,
      if (objects.length == 2) ...{'pair': objects[0], 'whom': objects[1]},
      if (objects.length == 1) 'whom': objects[0],
      'whom': ?forward,
      if (mirror) 'direction': 'mirror' else 'direction': ?spin,
      'travel': ?turn,
      'endFacing': ?facing,
    },
  );
}

/// A courtesy turn with its ending facing, in the app's display wording
/// (#2121): "SUBJECT courtesy turn [clockwise|counterclockwise] to face
/// DANCER". The shared grammar reads The Caller's Box's `face N2`; the display
/// writes `to face` and any dancer, singular for a pair. Only a whole line
/// with the facing is read, so every other courtesy turn line is left to the
/// shared grammar. The two-dancer form (`partner courtesy turn larks`) names
/// `whom`, which the shared grammar deliberately does not read; nor does this.
FigureMatch? _courtesyTurnFacingDisplay(String text) {
  final s = _Scan(text);
  final who = _displaySubject(s);
  if (who == null || !s.eatPhrase('courtesy turn')) return null;
  final direction = _spinDir(s);
  if (!s.eatPhrase('to face')) return null;
  final endFacing = _displaySubject(s);
  if (endFacing == null || s.peek() != null) return null;
  return FigureMatch(
    'courtesy_turn',
    params: {'who': who, 'direction': ?direction, 'endFacing': endFacing},
  );
}

/// A courtesy turn that names `whom`, in the app's display wording: "SUBJECT
/// courtesy turn WHOM [spin] [to face DANCER]". Only free-text entry calls it
/// (`parseFreeTextFigureEntry`), so a figure the app displays reads back; it
/// is not one of this reader's recognizers, so no import reads a second dancer
/// from a source line. That split is the maintainer's decision of 2026-11-06,
/// recorded in #2121's Status section; it keeps the shared grammar's earlier
/// ruling that an import leaves `whom` out unless a source states it. Only the
/// whole line is read.
FigureMatch? readDisplayedCourtesyTurnWithWhom(String text) {
  final s = _Scan(text);
  final who = _displaySubject(s);
  if (who == null || !s.eatPhrase('courtesy turn')) return null;
  final whom = _displaySubject(s);
  if (whom == null) return null;
  final direction = _displaySpin(s);
  String? endFacing;
  if (s.eatPhrase('to face')) {
    endFacing = _displaySubject(s);
    if (endFacing == null) return null;
  }
  if (s.peek() != null) return null;
  return FigureMatch(
    'courtesy_turn',
    params: {
      'who': who,
      'whom': whom,
      'direction': ?direction,
      'endFacing': ?endFacing,
    },
  );
}

/// A starburst in the app's display wording (taxonomy v39): "starburst SPIN
/// around N, WHO lead WHOM out of the set". No source writes this wording
/// (the Caller's Box writes its own, `Starburst clockwise 2 (arc past …)`,
/// which its front end reads). Only free-text entry calls it
/// (`parseFreeTextFigureEntry`), so a figure the app displays reads back,
/// and no import's grammar changes. Every slot is
/// required and only the whole line is read: a line that leaves one out is
/// not this display, and stays as typed.
///
/// [name] is the move's name as the line writes it: `starburst`, or a
/// dialect's name for it, lowercase and single-spaced.
FigureMatch? readDisplayedStarburst(String text, {String name = 'starburst'}) {
  final s = _Scan(text);
  if (name.isEmpty || !s.eatPhrase(name)) return null;
  final direction = _displaySpin(s);
  if (direction == null || !s.eat('around')) return null;
  final travel = int.tryParse(s.peek() ?? '');
  if (travel == null) return null;
  s.take();
  final who = _displaySubject(s);
  if (who == null || !s.eat('lead')) return null;
  final whom = _displaySubject(s);
  if (whom == null || !s.eatPhrase('out of the set')) return null;
  if (s.peek() != null) return null;
  return FigureMatch(
    'starburst',
    params: {
      'direction': direction,
      'travel': travel,
      'who': who,
      'whom': whom,
    },
  );
}

/// A hey for three in the app's display wording (taxonomy v39), the dolphin
/// hey's with a single dancer starting: "hey for three[ WHERE] - start with
/// WHO passing WHOM by SIDE shoulders", where WHO and WHOM are single dancers
/// ("second role2", as [_singleDancer] reads one) and WHERE is a direction
/// other than `across` (v41, [_displayDirectionPhrase]). No source writes this
/// display wording, so only free-text entry calls it
/// (`parseFreeTextFigureEntry`), so a figure the app displays reads back, and
/// no import's grammar changes. (The Caller's Box's own hey for three
/// wording is `tcbTwoHeysForThree`'s.)
/// Every slot is required and only the whole line is read: a line that leaves
/// one out is not this display, and stays as typed.
///
/// [name] is the move's name as the line writes it: `hey for three`, or a
/// dialect's name for it, lowercase and single-spaced.
FigureMatch? readDisplayedHeyForThree(
  String text, {
  String name = 'hey for three',
}) {
  final s = _Scan(text);
  if (name.isEmpty || !s.eatPhrase(name)) return null;
  final where = _displayDirectionPhrase(s);
  if (!s.eat('-') || !s.eatPhrase('start with')) return null;
  final who = _singleDancer(s);
  if (who == null || !s.eat('passing')) return null;
  final whom = _singleDancer(s);
  if (whom == null || !s.eat('by')) return null;
  final shoulder = _shoulderPhrase(s);
  if (shoulder == null || s.peek() != null) return null;
  return FigureMatch(
    'hey_for_three',
    params: {'who': who, 'whom': whom, 'shoulder': shoulder, 'where': ?where},
  );
}

/// A set-relative facing as the app's display words it, one of
/// [displayFacingPhrases] (#2121).
String? _displayFacing(_Scan s) {
  for (final MapEntry(key: token, value: phrase)
      in displayFacingPhrases.entries) {
    if (s.eatPhrase(phrase)) return token;
  }
  return null;
}

/// The mad robin in the app's display wording (#2121), in the renderer's
/// order: `mad robin`, a spin, "TURN around WHOM" (either side may be absent),
/// and ", WHO in front". The display leaves the in-front clause out when `who`
/// is unspecified, so a line without it states `who: unspecified`. A bare
/// `mad robin` states nothing this wording adds and is left to the existing
/// readers; only the whole line is read.
///
/// A mirror mad robin (taxonomy v41, #2829) reads `mirror` before the name,
/// in place of a spin, and may end with the pair that splits the other
/// (`, twos split ones`), whose second pair must be the first's inverse.
FigureMatch? _madRobinDisplay(String text) {
  final s = _Scan(text);
  final mirror = s.eat(mirrorSide);
  if (!s.eatPhrase('mad robin')) return null;
  final spin = _displaySpin(s);
  if (mirror && spin != null) return null;
  final direction = mirror ? mirrorSide : spin;
  final save = s.pos;
  final turn = _rotation(s.peek());
  if (turn != null) s.take();
  String? whom;
  if (s.eat('around')) {
    // `around,` ends a turn with no whom: what follows the comma is the
    // in-front clause, not whom it turns around.
    if (!s.previousTokenEndsWith(',')) whom = _displaySubject(s);
    // The display never writes a bare `around`: it names a turn or a whom.
    if (turn == null && whom == null) return null;
  } else if (turn != null) {
    return null;
  }
  final around = s.pos != save;
  String? center;
  // ", ones split twos": only on a mirror, and only with the inverse pair.
  bool takeSplit() {
    if (!mirror || center != null) return false;
    final at = s.pos;
    final first = _displaySubject(s);
    if (first != null &&
        s.eat('split') &&
        _displaySubject(s) == invertPairDancerSet(first)) {
      center = first;
      return true;
    }
    s.reset(at);
    return false;
  }

  String? who;
  if (s.peek() != null && !takeSplit()) {
    who = _displaySubject(s);
    if (who == null || !s.eatPhrase('in front')) return null;
    if (s.peek() != null) takeSplit();
  }
  if (s.peek() != null) return null;
  if (direction == null && !around && who == null) return null;
  return FigureMatch(
    'mad_robin',
    params: {
      'direction': ?direction,
      'travel': ?turn,
      'whom': ?whom,
      'who': who ?? ParamVocab.unspecified,
      mirrorCenterParam: ?center,
    },
  );
}

/// The square through in the app's display wording (#2121): "square through
/// PLACES - WHO [balance &] pull by HAND, then WHO2 pull by HAND2", then for
/// three places ", then WHO [balance &] pull by HAND" again and for four ",
/// then repeat". The display derives HAND2 from HAND and repeats the first
/// pull, so a line where those disagree is not this wording. A line without
/// `balance &` states `balance: false` (the move's default is true). Only the
/// whole line is read.
FigureMatch? _squareThroughDisplay(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('square through')) return null;
  const placeWords = {'two': 2, 'three': 3, 'four': 4};
  final places = placeWords[s.peek()];
  if (places == null) return null;
  s.take();
  if (!s.eat('-')) return null;
  final who = _displaySubject(s);
  if (who == null) return null;
  final balance = _eatBalanceAmp(s);
  if (!s.eatPhrase('pull by')) return null;
  final hand = _leftRight(s.peek());
  if (hand == null) return null;
  s.take();
  if (!s.eat('then')) return null;
  final who2 = _displaySubject(s);
  if (who2 == null || !s.eatPhrase('pull by')) return null;
  if (s.peek() != _otherSide(hand)) return null;
  s.take();
  if (places == 3) {
    if (!s.eat('then') || _displaySubject(s) != who) return null;
    if (_eatBalanceAmp(s) != balance || !s.eatPhrase('pull by')) return null;
    if (!s.eat(hand)) return null;
  } else if (places == 4) {
    if (!s.eatPhrase('then repeat')) return null;
  }
  if (s.peek() != null) return null;
  return FigureMatch(
    'square_through',
    params: {
      'places': places,
      'who': who,
      'balance': balance,
      'hand': hand,
      'who2': who2,
    },
  );
}

/// A spin direction as the app's display writes it, `clockwise` or the
/// one-word `counterclockwise`, besides ContraDB's own spellings ([_spinDir]).
String? _displaySpin(_Scan s) =>
    _spinDir(s) ?? (s.eat('counterclockwise') ? 'counterclockwise' : null);

/// The display's fraction words for a poussette or a figure 8 (#2121).
const List<MapEntry<String, String>> _displayFractions = [
  MapEntry('three quarter', 'threeQuarter'),
  MapEntry('quarter', 'quarter'),
  MapEntry('half', 'half'),
  MapEntry('full', 'full'),
  MapEntry('other', 'other'),
];

/// The fraction params a poussette or figure 8 display line states, or null
/// when the next words are no fraction. Besides the named words, the display
/// writes an `other` fraction as its amount (`1½`, `two`) or, when it states
/// none, as `an unstated amount of` (#2120); the legacy word `other` still
/// reads as an `other` with no amount.
Map<String, Object?>? _displayFraction(_Scan s) {
  if (s.eatPhrase('an unstated amount of')) return {'fraction': 'other'};
  for (final MapEntry(key: phrase, value: token) in _displayFractions) {
    if (s.eatPhrase(phrase)) return {'fraction': token};
  }
  final token = s.peek();
  // The glyph form (`1½`), the spelled whole amount (`two`), and the decimal
  // form the "show turns as decimals" setting writes (`1.5`).
  final amount = token == 'two'
      ? 2.0
      : _rotation(token) ??
            (token != null && token.contains('.')
                ? double.tryParse(token)
                : null);
  final params = amount == null ? null : fractionParamsForAmount(amount);
  // Only an amount the named words do not cover: `½` is not the display's
  // wording for a half, so it is left to the other readers.
  if (params == null || params['fraction'] != 'other') return null;
  s.take();
  return params;
}

/// The zig-zag in the app's display wording (#2121): "zig SIDE zag OTHER
/// [zig SIDE …] [with WHO] [to DESTINATION]" and an ender, " into a ring" or
/// ", trailing two catching hands". The zag is the zig's mirror, so a line
/// where it is not is not this wording. Each word after the zag is one more
/// place (v41, #2705), up to `zig_zag.places`'s 5. Only the whole line is
/// read.
FigureMatch? _zigZagDisplay(String text) {
  final s = _Scan(text);
  if (!s.eat('zig')) return null;
  final slide = _leftRight(s.peek());
  if (slide == null) return null;
  s.take();
  if (!s.eat('zag') || !s.eat(_otherSide(slide))) return null;
  final places = _zigZagMorePlaces(s, slide, _leftRight);
  if (places == null) return null;
  String? who;
  if (s.eat('with')) {
    who = _displaySubject(s);
    if (who == null) return null;
  }
  String? destination;
  if (s.eat('to')) {
    destination = _displaySubject(s);
    if (destination == null) return null;
  }
  String? ender;
  if (s.eatPhrase('into a ring')) {
    ender = 'ring';
  } else if (s.eatPhrase('trailing two catching hands')) {
    ender = 'allemande';
  }
  if (s.peek() != null) return null;
  return FigureMatch(
    'zig_zag',
    params: {
      'slide': slide,
      'who': ?who,
      if (places > 1) 'places': places,
      'destination': ?destination,
      'ender': ?ender,
    },
  );
}

/// Reads the zig-zag's words after its first zig and zag (v41, #2705): each
/// further `zig <slide>` or `zag <other side>`, alternating, is one more
/// place. Returns the places travelled, 1 when no word follows, leaving [s]
/// after the last word read. A word whose side breaks the alternation, or a
/// zig or zag with no side, ends the run unread, so it stays in the note.
/// Null when the line travels more places than `zig_zag.places` holds (5),
/// which this reader leaves to its caller to decline: a weave it cannot hold
/// whole is not read as a shorter one. [side] reads one side word.
int? _zigZagMorePlaces(
  _Scan s,
  String slide,
  String? Function(String? token) side,
) {
  var places = 1;
  while (true) {
    final save = s.pos;
    final zig = places.isOdd; // the word after an odd count is a zig
    if (!s.eat(zig ? 'zig' : 'zag') ||
        side(s.peek()) != (zig ? slide : _otherSide(slide))) {
      s.reset(save);
      break;
    }
    s.take();
    places++;
  }
  return places <= _zigZagMaxPlaces ? places : null;
}

/// `zig_zag.places`'s largest value, read from the taxonomy so the readers
/// cannot drift from it.
final int _zigZagMaxPlaces =
    contraTaxonomy.moves['zig_zag']!.params['places']!.placesMax;

/// The poussette in the app's display wording (#2121): "FRACTION poussette -
/// WHO pull [whom] back then left|right", where left is clockwise. Only the
/// whole line is read.
FigureMatch? _poussetteDisplay(String text) {
  final s = _Scan(text);
  final fraction = _displayFraction(s);
  if (fraction == null || !s.eat('poussette') || !s.eat('-')) return null;
  final who = _displaySubject(s);
  if (who == null || !s.eat('pull')) return null;
  final whom = _displaySubject(s);
  String? direction;
  if (s.eatPhrase('back then')) {
    final side = _leftRight(s.peek());
    if (side == null) return null;
    s.take();
    direction = side == 'left' ? 'clockwise' : 'counterclockwise';
  }
  if (s.peek() != null) return null;
  return FigureMatch(
    'poussette',
    params: {...fraction, 'who': who, 'whom': ?whom, 'direction': ?direction},
  );
}

/// The dancers a figure 8's `lead` names: every single dancer (v39 adds the
/// third and fourth couples').
const Set<String> _figure8Leads = {...ParamVocab.singleDancers};

/// The figure 8 in the app's display wording (#2121): "WHO [lead a double]
/// FRACTION figure 8 up|down between OTHER | across [, OTHER cast down|up the
/// outside | to follow] [, LEAD leading]". The cast belongs to the double: it
/// must be the first pass mirrored, and is read only after "lead a double". A
/// line with no direction is left to the existing readers: the display writes
/// it for `where: none` (a double with no direction states no cast either),
/// and whether ContraDB means `none` by it is not established. Only the whole
/// line is read.
FigureMatch? _figure8Display(String text) {
  final s = _Scan(text);
  final who = _displaySubject(s);
  if (who == null) return null;
  final isDouble = s.eatPhrase('lead a double');
  final fraction = _displayFraction(s);
  if (fraction == null || !s.eatPhrase('figure 8')) return null;
  final String where;
  if (s.eat('across')) {
    where = 'across';
  } else {
    final up = s.eatPhrase('up between');
    if (!up && !s.eatPhrase('down between')) return null;
    // The display names the pair WHO dances between: WHO's inverse, or
    // `others` when it has none.
    final between = s.eat('others') ? 'others' : _displaySubject(s);
    if (between != (invertPairDancerSet(who) ?? 'others')) return null;
    where = up ? 'above' : 'below';
  }
  if (isDouble) {
    final cast = s.eat('others') ? 'others' : _displaySubject(s);
    if (cast != (invertPairDancerSet(who) ?? 'others') || !s.eat('cast')) {
      return null;
    }
    final bool ok = switch (where) {
      'above' => s.eatPhrase('down the outside'),
      'below' => s.eatPhrase('up the outside'),
      _ => s.eatPhrase('to follow'),
    };
    if (!ok) return null;
  }
  String? lead;
  if (s.peek() != null) {
    lead = _displaySubject(s);
    // Only a single dancer leads; any other line is left to [_figure8].
    if (!_figure8Leads.contains(lead) || !s.eat('leading')) return null;
  }
  if (s.peek() != null) return null;
  return FigureMatch(
    'figure_8',
    params: {
      'who': who,
      ...fraction,
      'where': where,
      if (isDouble) 'double': true,
      'lead': ?lead,
    },
  );
}

/// A swing with its ending facing, in the app's display wording (#2121):
/// "WHO [balance & | meltdown] swing, end facing FACING". Only a whole line
/// with the facing is read, so every other swing line is left to [_swing] and
/// the shared grammar.
FigureMatch? _swingEndFacingDisplay(String text) {
  final s = _Scan(text);
  final who = _displaySubject(s);
  if (who == null) return null;
  String? prefix;
  if (s.eat('meltdown')) {
    prefix = 'meltdown';
  } else if (s.eat('balance')) {
    if (!s.eat('&')) return null;
    prefix = 'balance';
  }
  if (!s.eat('swing') || !s.eatPhrase('end facing')) return null;
  final endFacing = _displayFacing(s);
  if (endFacing == null || s.peek() != null) return null;
  return FigureMatch(
    'swing',
    params: {'who': who, 'prefix': ?prefix, 'endFacing': endFacing},
  );
}

/// A subject as the app's display writes it (#2121): any [_subject], the
/// singular the display uses for a pair (`neighbor`, `partner`, `shadow`), a
/// corner pairing ContraDB does not name (`third corners`, `opposites`), or a
/// third or fourth couple's dancer (`third role1`, v39).
String? _displaySubject(_Scan s) {
  if (_subject(s) case final who?) return who;
  for (final MapEntry(key: phrase, value: token) in _displayOnlySubjects) {
    if (s.eatPhrase(phrase)) return token;
  }
  return null;
}

/// The subjects [_displaySubject] reads beyond [_subject]. The third and
/// fourth couples' dancers (v39) are the display's `third role1` … `fourth
/// role2` once a role word is canonical; ContraDB has no such dancer, so
/// [_subject] does not read them.
const List<MapEntry<String, String>> _displayOnlySubjects = [
  MapEntry('third corners', 'thirdCorners'),
  MapEntry('third role1', 'threesRole1'),
  MapEntry('third role2', 'threesRole2'),
  MapEntry('fourth role1', 'foursRole1'),
  MapEntry('fourth role2', 'foursRole2'),
  MapEntry('opposites', 'opposites'),
  MapEntry('neighbor', 'neighbors'),
  MapEntry('partner', 'partners'),
  MapEntry('shadow', 'shadows'),
];

/// A set direction as the app's display words it after a move (#2121):
/// `along`, or one of [displayDirectionPhrases]. `across`, the usual default,
/// is not displayed, so it is never read here.
String? _displayDirectionPhrase(_Scan s) {
  if (s.eat('along')) return 'along';
  for (final MapEntry(key: token, value: phrase)
      in displayDirectionPhrases.entries) {
    if (s.eatPhrase(phrase)) return token;
  }
  return null;
}

/// Reads a set direction the app's display writes after a move (`along`, `on
/// right diagonal`, `facing in`; #2121) into [params]' `where`, unless one was
/// already read. The display ends a clause with it, so it is read only before
/// the end of the line, a comma, or one of [then]: `facing up the hall` is not
/// split into `where: up` and a note.
void _readTrailingDisplayDirection(
  _Scan s,
  Map<String, Object?> params, {
  Set<String> then = const {},
}) {
  if (params.containsKey('where')) return;
  final save = s.pos;
  final where = _displayDirectionPhrase(s);
  if (where == null) return;
  final next = s.peek();
  if (next == null || then.contains(next) || s.previousTokenEndsWith(',')) {
    params['where'] = where;
  } else {
    s.reset(save);
  }
}

/// The other hand or side.
String _otherSide(String side) => side == 'left' ? 'right' : 'left';

/// Consumes an optional `& balance` token, returning whether it was present.
bool _eatAmpBalance(_Scan s) {
  final save = s.pos;
  if (s.eat('&') && s.eat('balance')) return true;
  s.reset(save);
  return false;
}

/// Consumes a leading `balance` prefix plus the `&` ContraDB renders after it,
/// returning whether a balance was present. The `bal` param's forward renderer
/// (`libfigure` `stringParamBalance`) always emits `balance & ` before the move
/// (e.g. `balance & Rory O'More`, `balance & petronella`), so the `&` is a
/// template token, not a leftover note — leaving it unconsumed made the
/// recognizer decline and demote an otherwise-matchable figure to custom (#578).
/// `balance` itself is always consumed (that is the prefix); the `&` is optional
/// so lenient input rendered without it (e.g. hand-authored `balance petronella`)
/// still recognises. A trailing `&` is only eaten when it immediately follows
/// `balance`, never mid-figure.
bool _eatBalanceAmp(_Scan s) {
  if (!s.eat('balance')) return false;
  s.eat('&');
  return true;
}

/// heyWords (common full/half form). Renders as: "PASS1 start a FULL|HALF hey -
/// SH1 PLACE, SH2 PLACE". Extracts pass1, length, and the first shoulder; the
/// shoulder/place clause is part of the render (consumed, not a note).
/// A partial length reads from its `until` clause ([_eatHeyUntil]). Canonical
/// ricochet clauses are consumed
/// only when the complete comma-separated suffix is recognized.
FigureMatch? _hey(String text) {
  final s = _Scan(text);
  // The display's subjects too (`third corners`), and below its direction and
  // `until` clause (#2121).
  final pass1 = _displaySubject(s);
  if (pass1 == null) return null;
  if (!s.eat('start')) return null;
  if (!(s.eat('a') || s.eat('an'))) return null;
  String? length;
  if (s.eat('full')) {
    length = 'full';
  } else if (s.eat('half')) {
    length = 'half';
  }
  if (!s.eat('hey')) return null;
  final params = <String, Object?>{'pass1': pass1};
  if (length != null) params['length'] = length;
  if (_displayDirectionPhrase(s) case final where?) params['where'] = where;
  final clauseSave = s.pos;
  if (s.eat('-')) {
    final sh1 = _shoulderTerse(s.peek());
    if (sh1 != null) {
      s.take();
      params['shoulder'] = sh1;
      _eatHeyPlace(s);
      final sh2 = _shoulderTerse(s.peek());
      if (sh2 != null) {
        s.take();
        _eatHeyPlace(s);
      }
    } else {
      s.reset(clauseSave); // not a shoulder clause — leave it as the note
    }
  }
  // A partial length names no length word; the `until` clause says which.
  if (length == null) {
    length = _eatHeyUntil(s, params);
    if (length != null) params['length'] = length;
  } else if (_eatHeyEndFacing(s) case final target?) {
    params['meetTarget'] = target;
  }
  final ricoSave = s.pos;
  final ricoParams = <String, Object?>{};
  if (length != null && _eatHeyRicochets(s, pass1, length, ricoParams)) {
    params.addAll(ricoParams);
  } else {
    s.reset(ricoSave);
  }
  return FigureMatch('hey', params: params, note: s.note());
}

/// Consumes a hey's partial-length clause, "- until someone meets" or "- until
/// GROUP meet", ending "the second time" (ContraDB's hey-length wording, and
/// the app's before taxonomy v42) or "in the second half" (the app's) on the
/// longer length (#2121), and
/// returns the length it states, setting the named `meetTarget` in [params].
/// Returns null, consuming nothing, when there is no such clause.
String? _eatHeyUntil(_Scan s, Map<String, Object?> params) {
  final save = s.pos;
  if (!s.eat('-') || !s.eat('until')) {
    s.reset(save);
    return null;
  }
  String? target;
  if (!s.eatPhrase('someone meets')) {
    target = _displaySubject(s);
    // A target the hey does not take would fail validation and lose the whole
    // line, so the clause is left to the note instead, as before #2121.
    if (target == null ||
        !(_heyMeetTargets?.contains(target) ?? false) ||
        !s.eat('meet')) {
      s.reset(save);
      return null;
    }
  }
  final second =
      s.eatPhrase('the second time') || s.eatPhrase('in the second half');
  if (target != null) params['meetTarget'] = target;
  return second ? 'betweenHalfAndFull' : 'lessThanHalf';
}

/// Consumes a half or full hey's "- end facing GROUP" (taxonomy v42), returning
/// the `meetTarget` it names. Returns null, consuming nothing, when there is no
/// such clause or the hey cannot meet that group.
String? _eatHeyEndFacing(_Scan s) {
  final save = s.pos;
  if (s.eat('-') && s.eatPhrase('end facing')) {
    final target = _displaySubject(s);
    if (target != null && (_heyMeetTargets?.contains(target) ?? false)) {
      return target;
    }
  }
  s.reset(save);
  return null;
}

/// The pairs a hey's `meetTarget` takes.
final List<String>? _heyMeetTargets =
    contraTaxonomy.moves['hey']?.params['meetTarget']?.choices;

/// Consumes the complete canonical ricochet suffix emitted by the renderer.
/// If any comma-separated clause is malformed, the whole suffix is left for
/// [FigureMatch.note] so the original tail remains intact.
bool _eatHeyRicochets(
  _Scan s,
  String pass1,
  String? length,
  Map<String, Object?> params,
) {
  final save = s.pos;
  if (!s.eat('-')) return false;
  final slots = <int>[];
  if (!_eatHeyRicochetClause(s, pass1, length, slots)) {
    s.reset(save);
    return false;
  }
  while (s.previousTokenEndsWith(',')) {
    final clauseSave = s.pos;
    if (!_looksLikeHeyRicochetClause(s)) {
      s.reset(clauseSave);
      s.includePreviousCommaInNote();
      break;
    }
    if (!_eatHeyRicochetClause(s, pass1, length, slots)) {
      s.reset(save);
      return false;
    }
  }
  for (final slot in slots) {
    params['rico$slot'] = true;
  }
  return true;
}

bool _eatHeyRicochetClause(
  _Scan s,
  String pass1,
  String? length,
  List<int> slots,
) {
  // `others`: the display's name for the other pair when no pair inverts the
  // dancers that start the hey (see [heyRicochetSlot]).
  final who = s.eat('others') ? 'others' : _displaySubject(s);
  if (who == null || !s.eat('ricochet')) return false;

  var meetingOffset = 0;
  if (length == 'half') {
    // A half hey's ricochet names no time. After a comma, though, `first` or
    // `second` starts the next clause's subject ("first corners ricochet,
    // second corners ricochet").
    if (!s.previousTokenEndsWith(',') &&
        (s.peek() == 'first' || s.peek() == 'second')) {
      return false;
    }
  } else {
    if (s.eat('first')) {
      if (!s.eat('time')) return false;
    } else if (s.eat('second')) {
      if (!s.eat('time')) return false;
      meetingOffset = 2;
    } else {
      return false;
    }
  }

  final slot = heyRicochetSlot(who, pass1, length, meetingOffset);
  if (slot == null ||
      slots.contains(slot) ||
      (slots.isNotEmpty && slot <= slots.last)) {
    return false;
  }
  slots.add(slot);
  return true;
}

bool _looksLikeHeyRicochetClause(_Scan s) {
  final save = s.pos;
  if (!s.eat('others') && _displaySubject(s) == null) {
    s.reset(save);
    return false;
  }
  final result = s.peek() == 'ricochet' || s.peek() == 'maybe';
  s.reset(save);
  return result;
}

/// Which of the ricochet flags `rico1` to `rico4` says that [who] ricochet in a
/// hey of [length] that [pass1] start: at their first time in the middle, or with
/// a [meetingOffset] of 2 at their second. Null where none does.
int? heyRicochetSlot(
  String who,
  String pass1,
  String? length,
  int meetingOffset,
) {
  final center = pass1;
  // The renderer's other pair: the pair [invertPairDancerSet] names, else
  // `others`, for a dancer no pair inverts (`threes`, `partners`, a single
  // dancer …): "partners start a full hey … others ricochet first time".
  final inverted = invertPairDancerSet(pass1) ?? 'others';
  final subjectOffset = who == center
      ? 0
      : who == inverted
      ? 1
      : null;
  if (subjectOffset == null) return null;
  final slot = subjectOffset + meetingOffset + 1;
  final maxSlot = switch (length) {
    'lessThanHalf' => 1,
    'half' => 2,
    'betweenHalfAndFull' => 3,
    'full' => 4,
    _ => 4,
  };
  return slot <= maxSlot ? slot : null;
}

/// Terse hey shoulder word (`rights`/`lefts`) → `right`/`left`.
String? _shoulderTerse(String? token) => switch (token) {
  'rights' => 'right',
  'lefts' => 'left',
  _ => null,
};

/// Consumes a hey place phrase (`in center` / `on ends`) if present.
void _eatHeyPlace(_Scan s) {
  final save = s.pos;
  if (s.eat('in') && s.eat('center')) return;
  s.reset(save);
  if (s.eat('on') && s.eat('ends')) return;
  s.reset(save);
}

/// formLongWavesWords: `form long waves - <who> face in, <other> face out`.
/// The mirror clause is part of the render; `who` is the "face in" subject.
FigureMatch? _formLongWaves(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('form long waves')) return null;
  final params = <String, Object?>{};
  final save = s.pos;
  if (s.eat('-')) {
    final who = _subject(s);
    if (who != null && s.eat('face') && s.eat('in')) {
      params['who'] = who;
      final mirror = s.pos;
      final other = _subject(s);
      if (!(other != null && s.eat('face') && s.eat('out'))) {
        s.reset(mirror);
      }
    } else {
      s.reset(save);
    }
  }
  return FigureMatch('form_long_waves', params: params, note: s.note());
}

/// petronellaWords: `[balance] petronella` (balance renders as a leading word).
/// Ordered before [_balance] so `balance petronella` is not read as a balance.
/// A travel the app's own line states after it (contra v41), `N places`
/// (optionally `around the ring`) and then `to the left`, is read too, so
/// Caller's Companion's `Balance, petronella to the left` is one petronella
/// rather than one with "to the left" as its note. A contra.db figure whose
/// note opens with such a travel (the HTML adapter appends the note straight
/// after the figure) reads the same way.
FigureMatch? _petronella(String text) {
  final s = _Scan(text);
  final balance = _eatBalanceAmp(s);
  if (!s.eat('petronella')) return null;
  final places = _petronellaPlaces(s);
  final direction = _petronellaDirection(s);
  return FigureMatch(
    'petronella',
    params: {
      'balance': balance,
      'places': ?places,
      if (direction != null && direction != 'right') 'direction': direction,
    },
    note: s.note(),
  );
}

/// `N places`, N from 2 to 10, and an optional `around (the) ring` after a
/// petronella; [s] is left where it was when none follows.
int? _petronellaPlaces(_Scan s) {
  final save = s.pos;
  final n = int.tryParse(s.peek() ?? '');
  if (n != null && n >= 2 && n <= 10) {
    s.take();
    if (s.eat('places')) {
      // `around the ring`, as The Caller's Box glosses it, says nothing more.
      final around = s.pos;
      var read = s.eat('around');
      if (read) {
        s.eat('the');
        read = s.eat('ring');
      }
      if (!read) s.reset(around);
      return n;
    }
  }
  s.reset(save);
  return null;
}

/// `to the left` / `to the right` (or without `the`) after a petronella; [s]
/// is left where it was when none follows.
String? _petronellaDirection(_Scan s) {
  final save = s.pos;
  if (s.eat('to')) {
    s.eat('the');
    final side = _leftRight(s.peek());
    if (side != null) {
      s.take();
      return side;
    }
  }
  s.reset(save);
  return null;
}

/// rightLeftThroughWords: `[<dir>] right left through` (across renders empty).
FigureMatch? _rightLeftThrough(String text) {
  final s = _Scan(text);
  final params = <String, Object?>{};
  final dir = _direction(s.peek());
  if (dir != null) {
    s.take();
    params['where'] = dir;
  }
  if (!s.eatPhrase('right left through')) return null;
  _readTrailingDisplayDirection(s, params);
  return FigureMatch('right_left_through', params: params, note: s.note());
}

/// starWords: `star <hand> [- <grip> -] <n> places`. ContraDB renders the grip
/// clause between the hand and the count for the modeled non-`none` grips
/// (`- wrist grip -`, `- hands across -`; real renders: Al's Safeway Produce,
/// Strange New Worlds, Sweet Vicki, Fun Dance for Marjorie). The grip is
/// consumed into the `grip` param (the taxonomy models `{none, wristGrip,
/// handsAcross}`); any text trailing the count survives verbatim as the note.
FigureMatch? _star(String text) {
  final s = _Scan(text);
  // Who stars leads the app's own display while it is not everyone (taxonomy
  // v41, #3022), so that line reads back.
  final who = _optionalSubject(s);
  if (!s.eat('star')) return null;
  final hand = _leftRight(s.peek());
  if (hand == null) return null;
  s.take();
  final params = <String, Object?>{'who': ?who, 'hand': hand};
  // Optional grip clause "- <grip> -"; only consumed as a complete unit so a
  // stray leading dash never derails the count read.
  final gripSave = s.pos;
  if (s.eat('-')) {
    final grip = _starGrip(s);
    if (grip != null && s.eat('-')) {
      params['grip'] = grip;
    } else {
      s.reset(gripSave);
    }
  }
  final n = int.tryParse(s.peek() ?? '');
  if (n == null) return null; // no places → defer to shared _star
  final placesSave = s.pos;
  s.take();
  if (!(s.eat('places') || s.eat('place'))) {
    s.reset(placesSave);
    return null;
  }
  params['places'] = n;
  return FigureMatch('star', params: params, note: s.note());
}

/// Consumes a ContraDB star grip phrase (`wrist grip` / `hands across`) →
/// `wristGrip`/`handsAcross`, leaving the cursor put when neither matches.
String? _starGrip(_Scan s) {
  final save = s.pos;
  if (s.eatPhrase('wrist grip')) return 'wristGrip';
  s.reset(save);
  if (s.eatPhrase('hands across')) return 'handsAcross';
  s.reset(save);
  return null;
}

/// promenadeWords: `<who> promenade [<dir>] [<spin>]`.
///
/// Issue #634: a leading `single file` (no dancer subject follows — a true
/// single-file promenade travels the WHOLE major set, not a per-couple
/// relationship) sets `singleFile` and defaults `who` to `everyone`; real
/// render: Strange New Worlds #3107 — `single file promenade along major set
/// to new neightbors`.
///
/// Issue #749: a bare `along`/`across` direction token immediately after
/// `promenade` IS consumed in the single-file branch, so `where` is captured
/// from the source text; the rest of the tail was left as the note.
///
/// Issue #921 (taxonomy v29): the destination tail is now structured. After
/// consuming `[dir]`, the recognizer consumes an optional "major set"
/// descriptor and then a "to [new|the same] {subject}" clause, storing the
/// result as `destination`. "new neighbors" (ContraDB source phrasing for the
/// next couple) maps to `nextNeighbors`. An unrecognised tail is still stored
/// verbatim as the note. The ordinary (non-single-file) form is unchanged.
FigureMatch? _promenade(String text) {
  final s = _Scan(text);
  var singleFile = false;
  final sfSave = s.pos;
  if (s.eatPhrase('single file')) {
    singleFile = true;
  } else {
    s.reset(sfSave);
  }
  final who = _subject(s);
  if (who == null && !singleFile) return null;
  if (!s.eat('promenade')) return null;
  final params = <String, Object?>{'who': who ?? 'everyone'};
  if (singleFile) {
    params['singleFile'] = true;
    // The app's own display states the rotation before the direction,
    // `single file promenade counterclockwise along` (#2121 read-back, #2331
    // follow-up). Read it only when a direction follows: a bare `single file
    // promenade clockwise` is TCB's single-file circle, and stays that.
    final spinSave = s.pos;
    final spin = switch (s.peek()) {
      final w? when w == 'clockwise' || w == 'counterclockwise' => w,
      _ => null,
    };
    if (spin != null) s.take();
    if (spin != null && _direction(s.peek()) != null) {
      params['direction'] = spin;
    } else {
      s.reset(spinSave);
    }
    // Consume a bare direction token (`along` or `across`) immediately after
    // `promenade` so `where` is captured from the source text.
    final dir = _direction(s.peek());
    if (dir != null) {
      s.take();
      params['where'] = dir;
    }
    // Consume the destination tail (issue #921):
    //   optional "major set" descriptor (e.g. "along major set to …")
    //   then "to [new|the same] {subject}"
    final preDest = s.pos;
    s.eatPhrase('major set');
    final dest = _promenadeDestination(s);
    if (dest != null) {
      params['destination'] = dest;
    } else {
      s.reset(preDest); // restore if we couldn't parse a destination
    }
  } else {
    final dir = _direction(s.peek());
    if (dir != null) {
      s.take();
      params['where'] = dir;
    }
    _readTrailingDisplayDirection(s, params, then: const {'on', 'to'});
    final turn = _promenadeTurn(s);
    if (turn != null) params['direction'] = turn;
  }
  return FigureMatch('promenade', params: params, note: s.note());
}

/// ContraDB renders promenade's optional rotation qualifier after its optional
/// set direction as `on the left` / `on the right`. The canonical taxonomy
/// mapping is a maintainer decision: left means clockwise, right means
/// counterclockwise.
String? _promenadeTurn(_Scan s) {
  if (s.eatPhrase('on the left')) return 'clockwise';
  if (s.eatPhrase('on the right')) return 'counterclockwise';
  return null;
}

/// Consumes a "to [new|the same] {subject}" destination clause for the
/// single-file promenade tail (issue #921, taxonomy v29) and returns the
/// corresponding dancer-set token, or null if no clause is present.
///
/// ContraDB source-text conventions handled:
/// - `to new neighbors` / `to new neightbors` → `nextNeighbors`
/// - `to new neighbors at home` → `nextNeighbors` (consumes "at home" too)
/// - `to the same {subject}` → the matched subject token
/// - `to {subject}` → the matched subject token
///
/// On null: the scanner position is unchanged so the caller's save/reset can
/// leave the tail in the note without double-advancing.
String? _promenadeDestination(_Scan s) {
  final save = s.pos;
  if (!s.eat('to')) return null;

  // "to new …" — ContraDB says "new neighbors" for the next couple.
  // "new" always means `nextNeighbors` regardless of the exact noun form
  // (including typo "neightbors"). Consume the noun if it parses; if not,
  // consume one raw token so it does not land in the note.
  if (s.eat('new')) {
    if (_subject(s) == null) s.take(); // discard noun (even typos)
    s.eatPhrase('at home'); // consume optional "at home" suffix
    return 'nextNeighbors';
  }

  // "to the same {subject}" — maps to the subject directly.
  final theSave = s.pos;
  if (s.eat('the')) {
    if (s.eat('same')) {
      final who = _subject(s);
      if (who != null) return who;
    }
    // "the" consumed but "same" or subject didn't follow — restore.
    s.reset(theSave);
  }

  // "to {subject}" — general case.
  final who = _subject(s);
  if (who != null) return who;

  s.reset(save);
  return null;
}

/// boxTheGnatWords: `<who> [<hand> hand balance &] box the gnat`. ContraDB
/// renders a leading balance as `<hand> hand balance & ` before the move (real
/// renders: 50/50, The Hobbit — `neighbors right hand balance & box the gnat`);
/// the prefix sets `hand` + `balance` and is consumed as a unit so a plain
/// `<who> box the gnat` still matches.
FigureMatch? _boxTheGnat(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  final params = <String, Object?>{'who': who};
  final save = s.pos;
  final hand = _leftRight(s.peek());
  if (hand != null) {
    s.take();
    if (s.eat('hand') && _eatBalanceAmp(s)) {
      params['hand'] = hand;
      params['balance'] = true;
    } else {
      s.reset(save);
    }
  }
  if (!s.eatPhrase('box the gnat')) return null;
  return FigureMatch('box_the_gnat', params: params, note: s.note());
}

/// California twirl (generic renderer): `<who> California twirl`.
FigureMatch? _californiaTwirl(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eatPhrase('california twirl')) return null;
  return FigureMatch('california_twirl', params: {'who': who}, note: s.note());
}

/// butterfly whirl (generic renderer, no subject): `butterfly whirl`.
FigureMatch? _butterflyWhirl(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('butterfly whirl')) return null;
  // The app's display writes the spin after the move (`butterfly whirl
  // clockwise`, one word; #2121).
  final direction = _displaySpin(s);
  return FigureMatch(
    'butterfly_whirl',
    params: {'direction': ?direction},
    note: s.note(),
  );
}

/// stand still (generic renderer): `stand still`.
FigureMatch? _standStill(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('stand still')) return null;
  return FigureMatch('stand_still', note: s.note());
}

/// gyreWords → our `shoulder_round`: `<who> gyre [<side> shoulders] [<rotation>]`.
/// ContraDB renders the move name `gyre` (only `gypsy` is rewritten to
/// `shoulder round` by the scrub), and shows the shoulder word only for the
/// non-default (left) side.
FigureMatch? _gyre(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eat('gyre')) return null;
  final params = <String, Object?>{'who': who};
  final save = s.pos;
  final side = _leftRight(s.peek());
  if (side != null) {
    s.take();
    if (s.eat('shoulders') || s.eat('shoulder')) {
      params['shoulder'] = side;
    } else {
      s.reset(save);
    }
  }
  final rot = _rotation(s.peek());
  if (rot != null) {
    s.take();
    params['travel'] = rot;
  }
  return FigureMatch('shoulder_round', params: params, note: s.note());
}

/// archAndDiveWords: `<who> arch <other> dive`.
FigureMatch? _archAndDive(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eat('arch')) return null;
  if (_subject(s) == null) return null; // the mirrored diving pair
  if (!s.eat('dive')) return null;
  return FigureMatch('arch_and_dive', params: {'who': who}, note: s.note());
}

/// giveAndTakeWords: `<who> give & take <whom>` (give=true), or the take-only
/// form `<who> take <whom>` (give=false; issue #634 — real renders: The Erik
/// Effect #570 `ladles take neighbors`, Green Lake Twirl #548 `gentlespoons
/// take neighbors`). The take-only branch requires `whom` to resolve to a
/// known dancer-set subject — unlike the looser give=true branch — so a
/// bare `<who> take <anything-else>` line is never force-matched; it falls
/// through to the shared recognizer / custom fallback instead.
///
/// The display's own subjects (`larks take partner`, #2121) are read only on a
/// whole line, so a custom `role1s take partner by the right hand` is not
/// force-matched either. A `give & take` line whose subjects ContraDB names
/// keeps the looser reading above, as before.
FigureMatch? _giveAndTake(String text) =>
    _giveAndTakeWith(text, _subject) ??
    _giveAndTakeWith(text, _displaySubject, wholeLine: true);

FigureMatch? _giveAndTakeWith(
  String text,
  String? Function(_Scan) subject, {
  bool wholeLine = false,
}) {
  final s = _Scan(text);
  final who = subject(s);
  if (who == null) return null;
  FigureMatch? finish(Map<String, Object?> params) {
    if (wholeLine && s.peek() != null) return null;
    return FigureMatch('give_and_take', params: params, note: s.note());
  }

  final giveSave = s.pos;
  if (s.eat('give') && s.eat('&') && s.eat('take')) {
    final params = <String, Object?>{'who': who, 'give': true};
    final whom = subject(s);
    if (whom != null) params['whom'] = whom;
    return finish(params);
  }
  s.reset(giveSave);
  if (s.eat('take')) {
    final whom = subject(s);
    if (whom != null) return finish({'who': who, 'give': false, 'whom': whom});
  }
  return null;
}

/// roll away (generic renderer): `<who> roll away <whom>`, then "with a half
/// sashay" as ContraDB's libfigure (param.js) writes the flag. The phrase
/// sets `halfSashay`; its absence sets nothing, so the roll away keeps the
/// taxonomy's default, a half sashay. ContraDB's flag defaults to false and is
/// almost never set, so a ContraDB roll away never reads as one where the
/// guiding dancer stays put (maintainer decision 2 on #2736). Any other
/// trailing detail is kept verbatim as the note rather than guessed.
FigureMatch? _rollAway(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eatPhrase('roll away')) return null;
  final whom = _subject(s);
  final half = s.eatPhrase('with a half sashay');
  if (whom == null && rollAwayRelationships.contains(who)) {
    // ContraDB always renders both; a lone relationship ("Neighbors roll
    // away") is whom the roll away is with, as the shared reader has it
    // (#1975), and the roller keeps its default.
    return FigureMatch(
      'roll_away',
      params: {'whom': who, if (half) 'halfSashay': true},
      note: s.note(),
      assumedSubject: true,
    );
  }
  return FigureMatch(
    'roll_away',
    params: {'who': who, 'whom': ?whom, if (half) 'halfSashay': true},
    note: s.note(),
  );
}

/// turnAloneWords: `[<who>] turn alone` (who omitted when everyone).
FigureMatch? _turnAlone(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (!s.eatPhrase('turn alone')) return null;
  return FigureMatch(
    'turn_alone',
    params: {'who': who ?? 'everyone'},
    note: s.note(),
  );
}

/// madRobinWords: `mad robin[ <rotation> around], <who> in front`.
FigureMatch? _madRobin(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('mad robin')) return null;
  final params = <String, Object?>{};
  final save = s.pos;
  final rot = _rotation(s.peek());
  if (rot != null) {
    s.take();
    if (s.eat('around')) {
      params['travel'] = rot;
    } else {
      s.reset(save);
    }
  }
  final who = _subject(s);
  if (who == null) return null;
  params['who'] = who;
  if (!s.eatPhrase('in front')) return null;
  return FigureMatch('mad_robin', params: params, note: s.note());
}

/// dolphinHeyWords. Renders as: "dolphin hey - start with WHO passing WHOM by
/// SHOULDER", where WHOM is a single dancer ("[the] first|second
/// gentlespoon|ladle", scrubbed to "first|second role1|role2"; the app's
/// display also writes the third and fourth couples', v39).
FigureMatch? _dolphinHey(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('dolphin hey')) return null;
  if (!s.eat('-')) return null;
  if (!s.eatPhrase('start with')) return null;
  // The display writes a pair in the singular (`neighbor`, #2121).
  final who = _displaySubject(s);
  if (who == null) return null;
  if (!s.eat('passing')) return null;
  final whom = _singleDancer(s);
  if (whom == null) return null;
  if (!s.eat('by')) return null;
  final params = <String, Object?>{'who': who, 'whom': whom};
  final side = _shoulderPhrase(s);
  if (side != null) params['shoulder'] = side;
  return FigureMatch('dolphin_hey', params: params, note: s.note());
}

/// Consumes a single-dancer identity `[the] first|second|third|fourth
/// role1|role2` → `onesRole1` … `foursRole2`. ContraDB names only the first
/// and second; the third and fourth are the app's display (v39).
String? _singleDancer(_Scan s) {
  s.eat('the');
  final couple = _singleDancerCouples[s.peek()];
  if (couple == null) return null;
  s.take();
  final role = s.peek();
  if (role == 'role1' || role == 'role1s') {
    s.take();
    return '${couple}Role1';
  }
  if (role == 'role2' || role == 'role2s') {
    s.take();
    return '${couple}Role2';
  }
  return null;
}

/// The couple each [_singleDancer] ordinal names.
const Map<String, String> _singleDancerCouples = {
  'first': 'ones',
  'second': 'twos',
  'third': 'threes',
  'fourth': 'fours',
};

/// pass by (generic renderer): `<who> pass by [<side> shoulders] [<dir>]`; the
/// direction is the app's display of a stated `where` (taxonomy v40). A bare
/// side (`pass by [the] left`, `pass by L`) is the shoulder too (#2591), as the
/// shared `trade by [the] left` reads it, rather than a note beside a
/// defaulted right shoulder.
FigureMatch? _passBy(String text) {
  final s = _Scan(text);
  // The display's subjects too (`neighbor`, #2121), but only with the shoulder
  // phrase the display always writes. Any other line with one (`neighbor pass
  // by`, `neighbor pass by left`) is left to the shared grammar, which reads a
  // stated "pass by" in order and with nothing else on the line (#2591),
  // rather than kept here with its leftover words as a note.
  final contraDbWho = _subject(s);
  final who = contraDbWho ?? _displaySubject(s);
  if (who == null) return null;
  if (!s.eatPhrase('pass by')) return null;
  final params = <String, Object?>{'who': who};
  var side = _shoulderPhrase(s);
  if (side == null && contraDbWho != null) {
    final bare = _bareSide(s);
    if (bare.declines) return null;
    side = bare.side;
  }
  if (side == null && contraDbWho == null) return null;
  if (side != null) params['shoulder'] = side;
  // A stated direction, as the display writes it after the shoulder (taxonomy
  // v40, when pass by gained `where`).
  final dir = _direction(s.peek());
  if (dir != null) {
    s.take();
    params['where'] = dir;
  }
  _readTrailingDisplayDirection(s, params);
  if (side == null && _restNamesSide(s)) return null;
  return FigureMatch('pass_by', params: params, note: s.note());
}

/// trade by (issue #945, defect C): `[who] trade by [the] [side
/// shoulder(s)]`, preserving any trailing text as a verbatim note, except
/// that with no shoulder read a side straight after the move keeps the line
/// as text ([_restNamesSide], #2591), so `ladles trade by L` stays text. This
/// mirrors [_passBy] rather than the shared `_tradePassBy` in
/// figure_parser.dart (which also structures `trade by` as of this issue)
/// because a ContraDB dance can carry a trailing tail after the shoulder
/// phrase — Kettle Drum's real line is `ladles trade by the left shoulder,
/// catch left hands` — and the shared parser declines whole-line unless it
/// fully consumes. Scoping the note-preserving leniency to the ContraDB
/// dialect keeps the shared parser's strict full-consumption behaviour
/// unchanged for every other TCB line. ContraDB defines no `trade` move at
/// all (verified against the deployed bundle); this is deliberate leniency
/// on human-typed custom prose, not a template-mirroring recognizer like the
/// other entries in this file.
FigureMatch? _tradeBy(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (!s.eatPhrase('trade by')) return null;
  s.eat('the');
  final params = <String, Object?>{'who': ?who};
  final side = _leftRight(s.peek());
  if (side != null) {
    s.take();
    if (!s.eat('shoulder')) s.eat('shoulders');
    params['shoulder'] = side;
  } else if (_restNamesSide(s)) {
    return null;
  }
  return FigureMatch('pass_by', params: params, note: s.note());
}

/// Whether the words straight after the move name a side, consuming nothing:
/// the first word left, after any of [_sideLeadIns] (`the l`, `on the left`,
/// `along left`), is `left`, `right`, a lone `L`/`R`, or a word such as
/// `left-hand`. A pass by or trade by that read no shoulder declines such a
/// line, so it stays text rather than keeping the default right shoulder
/// beside a note that names one (`neighbors pass by along left`; the
/// maintainer's rule on #2591: the shoulder, or the line stays text). A side
/// further into the note (`then right hand balance`, `across the set to the
/// left`) is not the pass's shoulder and is kept as before.
bool _restNamesSide(_Scan s) {
  final save = s.pos;
  while (_sideLeadIns.contains(s.peek())) {
    s.take();
  }
  final t = s.peek();
  s.reset(save);
  if (t == null) return false;
  return t == 'left' ||
      t == 'right' ||
      t == 'l' ||
      t == 'r' ||
      t.startsWith('left-') ||
      t.startsWith('right-');
}

/// Words [_restNamesSide] skips before the side they lead into.
const Set<String> _sideLeadIns = {'on', 'the', 'to', 'your', 'along', 'across'};

/// passThroughWords: `pass through [<side> shoulders] [<dir>]`. ContraDB usually
/// renders a set direction (`across`/`along`), but real programs also render a
/// bare `pass through` (Sweet Vicki, The Hobbit) and forms whose qualifier is
/// positional rather than a direction (`by the left`, `past partners`,
/// `to next neighbors`, `to form an ocean wave with shadows`; real renders:
/// Barack Me Obamadeus, In Cahoots, Ad Vielle, The Young Adult Rose). The
/// recognised template is just `pass through` plus an optional shoulder/where,
/// after an optional subject (the app's display of a stated `who`, taxonomy
/// v40; ContraDB writes none); any
/// remaining qualifier survives verbatim as the note (`where` then defaults to the
/// taxonomy `along`).
FigureMatch? _passThrough(String text) {
  final s = _Scan(text);
  // A subject, as the display writes a stated `who` (taxonomy v40); ContraDB
  // writes none, so its own lines are unaffected.
  final who = _subject(s) ?? _displaySubject(s);
  if (!s.eatPhrase('pass through')) return null;
  final params = <String, Object?>{'who': ?who};
  final side = _shoulderPhrase(s);
  if (side != null) params['shoulder'] = side;
  final dir = _direction(s.peek());
  if (dir != null) {
    s.take();
    params['where'] = dir;
  }
  _readTrailingDisplayDirection(s, params);
  return FigureMatch('pass_through', params: params, note: s.note());
}

/// pullByDancersWords: `<who> [balance] pull by <hand>`.
FigureMatch? _pullByDancers(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  final balance = _eatBalanceAmp(s);
  if (!s.eatPhrase('pull by')) return null;
  final hand = _leftRight(s.peek());
  if (hand == null) return null;
  s.take();
  return FigureMatch(
    'pull_by',
    params: {'who': who, if (balance) 'balance': true, 'hand': hand},
    note: s.note(),
  );
}

/// pullByDirectionWords (non-diagonal): `[balance] pull by <hand> <dir>`.
FigureMatch? _pullByDirection(String text) {
  final s = _Scan(text);
  final balance = _eatBalanceAmp(s);
  if (!s.eatPhrase('pull by')) return null;
  final hand = _leftRight(s.peek());
  if (hand == null) return null;
  s.take();
  final params = <String, Object?>{if (balance) 'balance': true, 'hand': hand};
  final dir = _direction(s.peek());
  if (dir != null) {
    s.take();
    params['where'] = dir;
  }
  _readTrailingDisplayDirection(s, params);
  return FigureMatch('pull_by', params: params, note: s.note());
}

/// gateWords: `<who> gate <whom> to face <direction>`.
///
/// `who` is the side that extends a hand and BACKS UP; `whom` walks forward
/// (libfigure `figure.js:844`). The trailing direction is the gate's ENDING
/// FACING (`figure.js:841` emits the literal words "to face"), stored on the
/// merged move's `endFacing` param as of taxonomy v35 — the rotation sense and
/// turn amount ContraDB does not model stay `unspecified`.
FigureMatch? _gate(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eat('gate')) return null;
  final whom = _subject(s);
  if (whom == null) return null;
  if (!s.eatPhrase('to face')) return null;
  final face = _gateFace(s);
  final params = <String, Object?>{'who': who, 'whom': whom};
  if (face != null) params['endFacing'] = face;
  return FigureMatch('gate', params: params, note: s.note());
}

/// contra corners (generic renderer): `<who> contra corners`. Any authored
/// detail (the custom_figure param) survives verbatim as the note.
FigureMatch? _contraCorners(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  if (!s.eatPhrase('contra corners')) return null;
  return FigureMatch('contra_corners', params: {'who': who}, note: s.note());
}

/// roryOMoreWords: `[balance] [<who>] Rory O'More <slide>`, and the app's own
/// display wording `<who> balance & Rory O'More <slide>` (#2121), which puts
/// the subject before the balance as it does for a swing. The display's
/// trailing `, <dancers> 2 places` (taxonomy v40) reads as `twoPlaces`; ContraDB
/// never writes it.
FigureMatch? _roryOMore(String text) {
  final s = _Scan(text);
  final leadingBalance = _eatBalanceAmp(s);
  final who = _subject(s);
  final balance = leadingBalance || (who != null && _eatBalanceAmp(s));
  if (!s.eatPhrase("rory o'more")) return null;
  final params = <String, Object?>{'balance': balance};
  if (who != null) params['who'] = who;
  final slide = _leftRight(s.peek());
  if (slide != null) {
    s.take();
    params['slide'] = slide;
    final twoPlaces = _roryTwoPlaces(s);
    if (twoPlaces != null) params[roryTwoPlacesParam] = twoPlaces;
  }
  return FigureMatch('rory_o_more', params: params, note: s.note());
}

/// A Rory O'More's `, <dancers> 2 places` (taxonomy v40), consumed only when
/// the dancers are one of `twoPlaces`' choices and the whole clause is there;
/// otherwise nothing is consumed and the text stays in the note.
String? _roryTwoPlaces(_Scan s) {
  if (!s.previousTokenEndsWith(',')) return null;
  final start = s.pos;
  final who = s.peek();
  if (who == 'role1s' || who == 'role2s' || who == 'ends') {
    s.take();
    if ((s.eat('2') || s.eat('two')) && s.eat('places')) return who;
  }
  s.reset(start);
  return null;
}

/// ContraDB's `starPromenadeWords`:
/// `[<center>] star promenade <hand> <rotation>`, read only for a real ContraDB import
/// ([contraDbImportFigureFrontEnd]; taxonomy v41, #2789).
///
/// ContraDB's `who` + `hand` name the dancers in the CENTER and the hand they
/// hold, so they fill `center` and `centerHand`. ContraDB never says whom the
/// dancers pick up, which is our `who` (#843), so `who` is written as
/// `unspecified` (the maintainer's decision 2 on #2789) and never from the
/// line. libfigure leaves the subject out when it is `gentlespoons`
/// (`words(who != "gentlespoons" && swho, …)`), so a line with none is a
/// center of `role1s`. Its `xhand_spin` renders `right`, `left`, `* hand` (any
/// hand) or `____` (none chosen); the last two state no hand.
///
/// Every `star promenade` line ends here: one this grammar cannot read (a
/// subject ContraDB's `chooser_pair` does not offer, a word before the
/// subject) goes to custom text rather than to the shared recognizer, which
/// would read its subject as `who`.
FigureMatch? _contraDbStarPromenade(String text) {
  if (!_starPromenadeVeto.hasMatch(text)) return null;
  final s = _Scan(text);
  final subject = _subject(s);
  final center = subject ?? 'role1s';
  if (!_contraDbStarPromenadeCenters.contains(center) ||
      !s.eatPhrase('star promenade')) {
    return const FigureMatch.customFallback();
  }
  final params = <String, Object?>{
    'who': ParamVocab.unspecified,
    'center': center,
  };
  final hand = _leftRight(s.peek());
  if (hand != null) {
    s.take();
    params['centerHand'] = hand;
  } else {
    // Any hand, or none chosen: nothing stated, so nothing stored
    // (`starPromenadeCenterParams`).
    s.eatPhrase('* hand') || s.eat('____');
  }
  final rot = _rotation(s.peek());
  if (rot != null) {
    s.take();
    params['travel'] = rot;
  }
  // An amount this cannot read (`1 1/4` read as `1` then `1/4`, or none read
  // at all) declines rather than leaving the ½ default standing in for it, as
  // the JSON adapter's `strict` table does.
  final next = s.peek();
  if (next != null && _amountToken.hasMatch(next)) {
    return const FigureMatch.customFallback();
  }
  return FigureMatch('star_promenade', params: params, note: s.note());
}

/// A token that states an amount: a digit or a vulgar fraction.
final RegExp _amountToken = RegExp('[0-9\u00BC-\u00BE\u2150-\u215E]');

/// ContraDB's `chooser_pair` (libfigure `param.js`), the only dancers its star
/// promenade offers for the center, as our tokens.
const Set<String> _contraDbStarPromenadeCenters = {
  'role1s',
  'role2s',
  'ones',
  'twos',
  'firstCorners',
  'secondCorners',
};

/// zigZagWords: `[<who>] zig <dir> zag <dir> [, <ender>]`. Captures the zig
/// (turn) direction; the ender, if any, survives verbatim as the note.
///
/// v41 (#2705): further alternating words are more places (Caller's
/// Companion's `Zig L, Zag R, Zig L` is two), and a `to <dancers>` straight
/// after them is the destination (`Zag R to new Neighbors`). A run longer than
/// `zig_zag.places` holds is read as one place with the rest as the note, as
/// before v41, rather than as a shorter weave.
FigureMatch? _zigZag(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (!s.eat('zig')) return null;
  final turn = _zigZagSide(s.peek());
  if (turn == null) return null;
  s.take();
  if (!s.eat('zag')) return null;
  final zagSide = _zigZagSide(s.peek());
  if (zagSide != null) s.take(); // the (derived) return direction
  final params = <String, Object?>{'slide': turn};
  if (who != null) params['who'] = who;
  // Only a mirrored zag continues the run: with `zig left zag left` the
  // alternation the words after it would be read against is already broken.
  if (zagSide == null || zagSide == _otherSide(turn)) {
    final afterZag = s.pos;
    final places = _zigZagMorePlaces(s, turn, _zigZagSide);
    if (places == null) {
      s.reset(afterZag);
    } else if (places > 1) {
      params['places'] = places;
    }
    if (_promenadeDestination(s) case final destination?) {
      params['destination'] = destination;
    }
  }
  return FigureMatch('zig_zag', params: params, note: s.note());
}

/// Parses `<subject> cross while <subject> loop [left|right]` at the current
/// [_Scan] position: consumes the matched tokens and returns
/// `{'who': …, 'hand'?: …}`, or returns `null` leaving [s] **unchanged** on
/// any mismatch.
///
/// Both dancer-set subjects must resolve via [_displaySubject], and the looping
/// one may be the display's `others` (unknown role → decline). [who] is the
/// crossing subject; [hand] from a trailing `left`/`right` when present.
///
/// **Why a shared helper.** [_boxCirculateBare] and [_boxCirculate] both parse
/// this clause. Extracting it into one site prevents silent grammar drift: two
/// parsers for one grammar will diverge — a change to one path, a doc comment
/// asserting both mirror each other, and a silent mismatch that no test catches
/// until behaviour differs. Keep the clause in one place.
///
/// **Security.** The params map is allocated only after a full match. Input is
/// already sanitised upstream; [_Scan] tokenizes on `\S+` (bounded by input
/// length) and this function reads at most ~5 tokens, returning early on the
/// first mismatch. `_displaySubject` and `eatPhrase` do allocate internally
/// (string comparisons, `split`), but those are O(1) per token against a fixed
/// vocabulary and bounded by the input length already enforced upstream.
///
/// **Measured consequence of the guards:**
/// - Dropping the [_displaySubject] null-check on the looping dancer would admit
///   lines whose second role is unrecognized — e.g.
///   `role1s cross while unknown loop` — turning an unknown into a structured
///   `box_circulate` with the wrong `who`.
/// - Dropping `s.eat('loop')` would match any `<subject> cross while <subject>`
///   prefix, absorbing unrelated content into the note — e.g.
///   `role1s cross while role2s - all balance` would silently become
///   `box_circulate` with note `"- all balance"`.
Map<String, Object?>? _crossWhileLoopParams(_Scan s) {
  final save = s.pos;
  // The display's subjects too, and its `others` for a pair it cannot invert
  // (#2121).
  final who = _displaySubject(s);
  if (who == null) {
    s.reset(save);
    return null;
  }
  if (!s.eatPhrase('cross while')) {
    s.reset(save);
    return null;
  }
  if (_displaySubject(s) == null && !s.eat('others')) {
    s.reset(save);
    return null;
  }
  if (!s.eat('loop')) {
    s.reset(save);
    return null;
  }
  final params = <String, Object?>{'who': who};
  final hand = _leftRight(s.peek());
  if (hand != null) {
    s.take();
    params['hand'] = hand;
  }
  return params;
}

/// Bare ContraDB box-circulate form:
/// `[balance &] <subject> cross while <subject> loop [left|right]`.
///
/// ContraDB renders the component cross/loop path directly, without the
/// `box circulate` head phrase. Calls [_crossWhileLoopParams] (the shared
/// clause parser) for the cross/loop clause; mirrors [_boxCirculate]'s
/// optional `balance &` prefix so the two forms handle balance identically.
FigureMatch? _boxCirculateBare(String text) {
  final s = _Scan(text);
  final balance = _eatBalanceAmp(s);
  final clause = _crossWhileLoopParams(s);
  if (clause == null) return null;
  final params = <String, Object?>{...clause, if (balance) 'balance': true};
  return FigureMatch('box_circulate', params: params, note: s.note());
}

/// boxCirculateWords. Renders as: "[balance] box circulate - WHO cross while
/// OTHER loop HAND". Calls [_crossWhileLoopParams] (the shared clause parser)
/// for the optional `- …` clause.
FigureMatch? _boxCirculate(String text) {
  final s = _Scan(text);
  final balance = _eatBalanceAmp(s);
  if (!s.eatPhrase('box circulate')) return null;
  final params = <String, Object?>{if (balance) 'balance': true};
  final save = s.pos;
  if (s.eat('-')) {
    final clause = _crossWhileLoopParams(s);
    if (clause != null) {
      params.addAll(clause);
    } else {
      s.reset(save);
    }
  }
  return FigureMatch('box_circulate', params: params, note: s.note());
}

/// slice (generic renderer): `slice <left|right> …`. The increment/return detail
/// (by/return params) is left verbatim in the note.
FigureMatch? _slice(String text) {
  final s = _Scan(text);
  if (!s.eat('slice')) return null;
  final slide = _leftRight(s.peek());
  if (slide == null) return null;
  s.take();
  // The display's increment and return clauses (#2121). A line without a
  // return clause is left at the default: whether ContraDB means `none` by
  // that, as the app's display does, is not established, so a bare `slice
  // left` is not read as `none`.
  final by = s.eatPhrase('one dancer') ? 'dancer' : null;
  final ret = s.eatPhrase('and straight back')
      ? 'straight'
      : s.eatPhrase('and diagonal back')
      ? 'diagonal'
      : null;
  return FigureMatch(
    'slice',
    params: {'slice': slide, 'by': ?by, 'return': ?ret},
    note: s.note(),
  );
}

/// revolvingDoorWords. Renders as: "revolving door - WHO take HAND hands and
/// drop off WHOM on other side".
FigureMatch? _revolvingDoor(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('revolving door')) return null;
  final params = <String, Object?>{};
  final save = s.pos;
  if (s.eat('-')) {
    // The display's subjects too (#2121).
    final who = _displaySubject(s);
    if (who != null && s.eat('take')) {
      params['who'] = who;
      final hand = _leftRight(s.peek());
      if (hand != null) {
        s.take();
        params['hand'] = hand;
      }
      if (s.eatPhrase('hands and drop off')) {
        final whom = _displaySubject(s);
        if (whom != null) {
          params['whom'] = whom;
          s.eatPhrase('on other side');
        }
      }
    } else {
      s.reset(save);
    }
  }
  return FigureMatch('revolving_door', params: params, note: s.note());
}

/// facingStarWords. Renders as: "facing star SPIN N places with WHO putting
/// their HAND hands in and backing up".
FigureMatch? _facingStar(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('facing star')) return null;
  final params = <String, Object?>{};
  final turn = _displaySpin(s);
  if (turn != null) params['direction'] = turn;
  final n = int.tryParse(s.peek() ?? '');
  if (n != null) {
    final save = s.pos;
    s.take();
    if (s.eat('places') || s.eat('place')) {
      params['places'] = n;
    } else {
      s.reset(save);
    }
  }
  if (s.eat('with')) {
    // The display's subjects too (#2121).
    final who = _displaySubject(s);
    if (who != null) params['who'] = who;
    if (s.eatPhrase('putting their')) {
      if (_leftRight(s.peek()) != null) s.take();
      s.eatPhrase('hands in and backing up');
    }
  }
  return FigureMatch('facing_star', params: params, note: s.note());
}

/// poussetteWords. Renders as: "[half|full] poussette - WHO pull WHOM back then
/// left|right", where left is clockwise: the turn is libfigure's spin
/// parameter, whose clock wording writes a truthy value as "clockwise"
/// (`param.js`), and ContraDB writes a truthy turn as "back then left"
/// (`figure.js`, its poussette words), as the app's renderer does. This read
/// the sides the other way round before #2121, so every imported ContraDB
/// poussette turned the wrong way.
FigureMatch? _poussette(String text) {
  final s = _Scan(text);
  String? half;
  if (s.eat('half')) {
    half = 'half';
  } else if (s.eat('full')) {
    half = 'full';
  }
  if (!s.eat('poussette')) return null;
  final params = <String, Object?>{'fraction': ?half};
  if (s.eat('-')) {
    final who = _subject(s);
    if (who != null && s.eat('pull')) {
      params['who'] = who;
      final whom = _subject(s);
      if (whom != null) params['whom'] = whom;
      if (s.eatPhrase('back then')) {
        final d = _leftRight(s.peek());
        if (d != null) {
          s.take();
          params['direction'] = d == 'left' ? 'clockwise' : 'counterclockwise';
        }
      }
    }
  }
  return FigureMatch('poussette', params: params, note: s.note());
}

/// crossTrailsWords. Renders as: "cross trails - WHO DIR the set SHOULDER
/// shoulders, WHO2 DIR2 the set SHOULDER2 shoulders".
FigureMatch? _crossTrails(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('cross trails')) return null;
  final params = <String, Object?>{};
  if (s.eat('-')) {
    // The display's subjects and directions too (#2121): a pair in the
    // singular, and `on right diagonal`/`facing in` for the first pair, after
    // which the second pair states no direction.
    final who = _displaySubject(s);
    if (who != null) {
      params['who'] = who;
      final dir = _direction(s.peek());
      if (dir != null) {
        s.take();
        s.eatPhrase('the set');
        params['where'] = dir;
      } else {
        _readTrailingDisplayDirection(s, params, then: const {'passing'});
      }
      // The display writes `passing right shoulders`.
      final shSave = s.pos;
      s.eat('passing');
      final sh = _shoulderPhrase(s);
      if (sh != null) {
        params['shoulder'] = sh;
      } else {
        s.reset(shSave);
      }
      final who2 = _displaySubject(s);
      if (who2 != null) {
        params['who2'] = who2;
        if (_direction(s.peek()) != null) {
          s.take();
          s.eatPhrase('the set');
        }
        final sh2Save = s.pos;
        s.eat('passing');
        final sh2 = _shoulderPhrase(s);
        if (sh2 == null) {
          s.reset(sh2Save);
        } else if (sh == null) {
          // Only the first shoulder is stored and the second is its opposite,
          // so a line stating only the second states the first too.
          params['shoulder'] = _otherSide(sh2);
        } else if (sh2 == sh) {
          // Trails cross by opposite shoulders, and only the first is stored:
          // a second pass by the same shoulder would be silently changed.
          return null;
        }
      }
    }
  }
  return FigureMatch('cross_trails', params: params, note: s.note());
}

FigureMatch? _downTheHall(String text) => _hall(text, 'down', 'down_the_hall');
FigureMatch? _upTheHall(String text) => _hall(text, 'up', 'up_the_hall');

/// upOrDownTheHallWords. Renders as: "[WHO] down|up the hall|center|outsides
/// FACING [and ENDER]".
FigureMatch? _hall(String text, String dir, String moveId) {
  final s = _Scan(text);
  // The display's subjects too (#2121).
  final who = _displaySubject(s);
  if (!s.eat(dir)) return null;
  if (!s.eat('the')) return null;
  final String moving;
  if (s.eat('hall')) {
    moving = 'all';
  } else if (s.eat('center')) {
    moving = 'center';
  } else if (s.eat('outsides')) {
    moving = 'outsides';
  } else {
    return null;
  }
  final params = <String, Object?>{'moving': moving};
  if (who != null) params['who'] = who;
  final facing = _hallFacing(s);
  if (facing != null) params['facing'] = facing;
  if (_hallEnder(s) case final ender?) {
    params['ender'] = ender;
  } else if (_hallFaceEnder(s) case (whom: final whom)?) {
    // The app's own display of the `face` ender (contra v41, #2911), which
    // ContraDB does not have: "and turn to face [<dancer>]".
    params['ender'] = hallEnderFace;
    if (whom != null) params[hallFaceWhomParam] = whom;
  } else {
    params['ender'] = 'none';
  }
  return FigureMatch(moveId, params: params, note: s.note());
}

/// The app's display of a hall walk's `face` ender (contra v41, #2911),
/// "and turn to face", with whom when a dancer follows as the display writes
/// one ([_displaySubject]), or null with nothing consumed. A word after
/// "face" that is not a dancer stays for the note.
({String? whom})? _hallFaceEnder(_Scan s) {
  final save = s.pos;
  if (!s.eat('and') ||
      !s.eatPhrase('turn to face') ||
      isAlongHallFacing(s.rest)) {
    s.reset(save);
    return null;
  }
  return (whom: _displaySubject(s));
}

/// figure8Words. Renders as: "WHO [half|full] figure 8 [DIR] [, LEAD leading]".
FigureMatch? _figure8(String text) {
  final s = _Scan(text);
  final who = _subject(s);
  if (who == null) return null;
  String? half;
  if (s.eat('half')) {
    half = 'half';
  } else if (s.eat('full')) {
    half = 'full';
  }
  if (!s.eatPhrase('figure 8')) return null;
  final params = <String, Object?>{'who': who, 'fraction': ?half};
  final d = s.peek();
  if (d == 'above' || d == 'below' || d == 'across') {
    s.take();
    params['where'] = d;
  }
  return FigureMatch('figure_8', params: params, note: s.note());
}

/// squareThroughWords. Renders as: "square through TWO|THREE|FOUR - WHO [balance]
/// pull by HAND, then WHO2 pull by HAND, …".
FigureMatch? _squareThrough(String text) {
  final s = _Scan(text);
  if (!s.eatPhrase('square through')) return null;
  const placeWords = {'two': 2, 'three': 3, 'four': 4};
  final params = <String, Object?>{};
  final pw = s.peek();
  if (placeWords.containsKey(pw)) {
    s.take();
    params['places'] = placeWords[pw];
  }
  if (s.eat('-')) {
    final who = _subject(s);
    if (who != null) {
      params['who'] = who;
      params['balance'] = _eatBalanceAmp(s);
      if (s.eatPhrase('pull by')) {
        final hand = _leftRight(s.peek());
        if (hand != null) {
          s.take();
          params['hand'] = hand;
        }
      }
      if (s.eat('then')) {
        final who2 = _subject(s);
        if (who2 != null) params['who2'] = who2;
      }
    }
  }
  return FigureMatch('square_through', params: params, note: s.note());
}

/// ContraDB's deployed `invertPairHash`, used only to guard the two `out`
/// branches of [_formALongWave] below (issue #945, defect B). Declining any
/// dancer set not in this table is the safe default — it is not a general
/// dancer-set inverter.
const Map<String, String> _invertPairHash = <String, String>{
  'role1s': 'role2s',
  'role2s': 'role1s',
  'ones': 'twos',
  'twos': 'ones',
  'firstCorners': 'secondCorners',
  'secondCorners': 'firstCorners',
  '*': '*',
};

/// formALongWaveWords. libfigure's deployed `figure.js` renders one of four
/// templates depending on the `in`/`out` flags:
///
///   out && in:  "`invertPair(who)` dance out while `who` dance in to a long
///                wave in the center [- balance the wave]"
///   out && !in: "`invertPair(who)` dance out [& balance]"
///   !out && in: "`who` dance in to a long wave in the center
///                [- balance the wave]" (the only branch previously
///                implemented here)
///   !out && !in: a different figure entirely ("`who` `smove` in the
///                center"), out of scope for this recognizer.
///
/// In both `out` branches, `who` (the `who` param) is the role dancing IN
/// (or, for `out && !in`, the role that *would* be "in"); the named subject
/// in the rendered text is its `invertPair` partner. Getting this backwards
/// silently swaps the roles and produces a wrong dance that still looks
/// structured, so both branches verify the named subject against
/// [_invertPairHash] and decline — falling through to the `meanwhile`
/// fan-out — rather than over-claiming arbitrary "X dance out ..." prose.
FigureMatch? _formALongWave(String text) {
  final s = _Scan(text);

  // out && in: "<named> dance out while <who> dance in to a long wave in
  // the center [- balance the wave]".
  {
    final start = s.pos;
    final named = _subject(s);
    if (named != null && s.eatPhrase('dance out while')) {
      final who = _subject(s);
      if (who != null &&
          _invertPairHash[who] == named &&
          s.eatPhrase('dance in to a long wave in the center')) {
        final params = <String, Object?>{'who': who, 'in': true, 'out': true};
        params['balance'] = s.eat('-') && s.eatPhrase('balance the wave');
        return FigureMatch('form_a_long_wave', params: params, note: s.note());
      }
    }
    s.reset(start);
  }

  // out && !in: "<named> dance out [& balance]", where <named> is the OUT
  // role and `who` is its invertPair partner (the role dancing IN).
  {
    final start = s.pos;
    final named = _subject(s);
    if (named != null && s.eatPhrase('dance out')) {
      final who = _invertPairHash[named];
      if (who != null) {
        final balance = s.eat('&') && s.eat('balance');
        if (s.peek() == null) {
          final params = <String, Object?>{
            'who': who,
            'in': false,
            'out': true,
            'balance': balance,
          };
          return FigureMatch(
            'form_a_long_wave',
            params: params,
            note: s.note(),
          );
        }
      }
    }
    s.reset(start);
  }

  // !out && in: "WHO dance in to a long wave in the center
  // [- balance the wave]" (the pre-existing, most common form). The subject is
  // read as the app's display writes it too (`third corners`, #2121).
  final who = _displaySubject(s);
  if (who == null) return null;
  if (!s.eatPhrase('dance in to a long wave in the center')) return null;
  final params = <String, Object?>{'who': who, 'in': true, 'out': false};
  params['balance'] = s.eat('-') && s.eatPhrase('balance the wave');
  return FigureMatch('form_a_long_wave', params: params, note: s.note());
}

/// Consumes a spin-direction word, returning `clockwise`/`counterclockwise`.
String? _spinDir(_Scan s) {
  if (s.eat('clockwise')) return 'clockwise';
  if (s.eat('counter-clockwise')) return 'counterclockwise';
  final save = s.pos;
  if (s.eat('counter') && s.eat('clockwise')) return 'counterclockwise';
  s.reset(save);
  return null;
}

/// Consumes a down/up-the-hall facing phrase.
String? _hallFacing(_Scan s) {
  if (s.eat('forward')) {
    final save = s.pos;
    if (s.eat('and') && s.eat('back')) return 'forwardThenBackward';
    s.reset(save);
    // The display's wording of it (#2121).
    if (s.eatPhrase('then backward')) return 'forwardThenBackward';
    return 'forward';
  }
  if (s.eat('backward') || s.eat('backing')) return 'backward';
  return null;
}

/// Consumes ContraDB's inline hall ender suffix, including its required
/// connective. Unknown suffixes remain in the note rather than being
/// interpreted as a structured ender.
String? _hallEnder(_Scan s) {
  final save = s.pos;
  if (!s.eat('and')) return null;
  // ContraDB's own wording names no one; the app's display names who raises
  // the hand (contra v42, #3191). A role term the same in singular and plural
  // ("sheep") is canonicalized to the plural.
  final start = s.pos;
  for (final (raiser, ender) in const [
    ('', hallEnderRightHandHigh),
    ('role1 ', hallEnderRightHandHigh),
    ('role1s ', hallEnderRightHandHigh),
    ('role2 ', hallEnderRightHandHighRole2),
    ('role2s ', hallEnderRightHandHighRole2),
  ]) {
    if (s.eatPhrase('${raiser}right hand high') &&
        s.eatPhrase('left hand low')) {
      return ender;
    }
    // Half the wording is not the ender, and its words stay in the note.
    s.reset(start);
  }
  const enders = <String, String>{
    'turn as a couple': 'turnCouple',
    'turn alone': 'turnAlone',
    'bend into a ring': 'circle',
    'form a cozy line': 'cozy',
    'bend into a cloverleaf': 'cloverleaf',
    'thread the needle': 'threadNeedle',
    'slide doors': 'slidingDoors',
  };
  for (final entry in enders.entries) {
    if (s.eatPhrase(entry.key)) return entry.value;
  }
  s.reset(save);
  return null;
}

// --- Scanning + token helpers -----------------------------------------------

/// A whitespace tokenization of the (already-scrubbed) figure text: each token,
/// its start offset (so [_Scan.note] can return the VERBATIM remaining
/// substring — original punctuation/casing intact — once a template is
/// consumed) and, filled in lazily, its normalized form.
///
/// Every one of the ~55 recognizers builds its own [_Scan] over the SAME line,
/// and both the tokens and their normalization are a pure function of the text,
/// so [of] hands back the last line's tokenization instead of redoing it per
/// recognizer (it was ~55% of parse time). The one-entry cache is static, so it
/// is per isolate, and nothing mutates a [_Tokens] once built except filling in
/// [normalized].
class _Tokens {
  _Tokens(this.text) {
    for (final m in _nonSpaceRun.allMatches(text)) {
      tokens.add(m.group(0)!);
      starts.add(m.start);
    }
    normalized = List<String?>.filled(tokens.length, null);
  }

  final String text;
  final List<String> tokens = <String>[];
  final List<int> starts = <int>[];
  late final List<String?> normalized;

  static final RegExp _nonSpaceRun = RegExp(r'\S+');
  static final RegExp _leadPunct = RegExp(r'^[.,;:!]+');
  static final RegExp _trailPunct = RegExp(r'[.,;:!]+$');

  static _Tokens? _last;
  static _Tokens of(String text) {
    final last = _last;
    if (last != null && (identical(last.text, text) || last.text == text)) {
      return last;
    }
    return _last = _Tokens(text);
  }

  /// Token [i] lowercased and stripped of surrounding `.,;:!` for matching
  /// (ContraDB renders clause commas like `face in,` / `center,`); the fraction
  /// glyphs and `&` are preserved. The verbatim originals stay in [tokens].
  String norm(int i) => normalized[i] ??= tokens[i]
      .toLowerCase()
      .replaceAll(_leadPunct, '')
      .replaceAll(_trailPunct, '');
}

/// A cursor over a line's [_Tokens], with the matching primitives the
/// recognizers are written in.
class _Scan {
  /// `phrase.split(' ')` for each phrase ever matched: the phrases are a small
  /// fixed vocabulary, matched against every line.
  static final Map<String, List<String>> _phraseParts =
      <String, List<String>>{};

  _Scan(String text) : _t = _Tokens.of(text), text = text;

  final String text;
  final _Tokens _t;
  List<String> get _tokens => _t.tokens;
  List<int> get _starts => _t.starts;
  int _i = 0;
  int? _noteStartOverride;

  int get pos => _i;

  /// The source text from the current token on, or empty at the end.
  String get rest => _i < _starts.length ? text.substring(_starts[_i]) : '';
  void reset(int p) => _i = p;

  /// The next token, normalized for matching, or null at end.
  String? peek() => _i < _tokens.length ? _t.norm(_i) : null;

  /// Consumes the next token if it equals [word] (normalized).
  bool eat(String word) {
    if (_i < _tokens.length && _t.norm(_i) == word) {
      _i++;
      return true;
    }
    return false;
  }

  /// Consumes a run of space-separated [phrase] words if they all match next.
  bool eatPhrase(String phrase) {
    final parts = _phraseParts[phrase] ??= phrase.split(' ');
    if (_i + parts.length > _tokens.length) return false;
    for (var k = 0; k < parts.length; k++) {
      if (_t.norm(_i + k) != parts[k]) return false;
    }
    _i += parts.length;
    return true;
  }

  /// Advances one token and returns it (original casing), or null at end.
  String? take() => _i < _tokens.length ? _tokens[_i++] : null;

  /// Whether the token immediately before the cursor ended with [suffix].
  bool previousTokenEndsWith(String suffix) =>
      _i > 0 && _tokens[_i - 1].endsWith(suffix);

  /// Includes the comma ending the previous token in the remaining note.
  void includePreviousCommaInNote() {
    if (_i == 0) return;
    final comma = _tokens[_i - 1].lastIndexOf(',');
    if (comma >= 0) _noteStartOverride = _starts[_i - 1] + comma;
  }

  /// The verbatim remaining text from the current token to the end, trimmed;
  /// null when the template consumed the whole line.
  String? note() {
    final start =
        _noteStartOverride ?? (_i < _tokens.length ? _starts[_i] : null);
    if (start == null) return null;
    final tail = text.substring(start).trim();
    return tail.isEmpty ? null : tail;
  }
}

/// Dancer-set subjects, longest phrase first so `next neighbors` wins over
/// `neighbors`. Post-scrub, gendered roles are already `role1s`/`role2s`.
///
/// ContraDB's deployed `dialectForFigures` performs a content-conditional,
/// whole-dance remap: if any figure in the dance uses the `3rd neighbors`
/// parameter, `neighbors` renders as `1st neighbors` and `next neighbors`
/// renders as `2nd neighbors` for every figure in that dance — not just the
/// one using the ordinal. Independently, if any figure uses `2nd shadows`,
/// `shadows` renders as `1st shadows` for the whole dance. The ordinal
/// entries below map those rendered forms back to their base taxonomy
/// tokens (`1st neighbors` → `neighbors`, `1st shadows` → `shadows`) so the
/// remap is transparent to every recognizer that calls `_subject`. The
/// higher ordinals (`3rd`/`4th neighbors`, `2nd shadows`) are rendered
/// unconditionally and map to their own distinct tokens, which already
/// exist in `ParamVocab.pairDancerSets` (`param_types.dart`) — no taxonomy
/// change needed. The new entries begin with distinct numeral prefixes, so
/// ordering relative to each other is not load-bearing, but they are kept
/// above the bare entries to preserve the "longest phrase first" invariant.
final List<MapEntry<String, String>> _subjectPhrases =
    <MapEntry<String, String>>[
      // Corners, same roles, centres and single-dancer subjects, derived from
      // the table the JSON adapter reads (post-scrub spellings: `first
      // gentlespoon` arrives as `first role1`). Multi-word, so ahead of the
      // bare entries.
      ...contradbRenderedSubjectEntries(scrubFigureText),
      ..._seriesSubjectEntries(),
      MapEntry('next neighbors', 'nextNeighbors'),
      MapEntry('previous neighbors', 'prevNeighbors'),
      // ContraDB renders the previous-neighbors set as `prev neighbors`
      // (libfigure abbreviation; real render: The Hobbit — `prev neighbors
      // allemande left once`). Kept ahead of the bare `neighbors` entry.
      MapEntry('prev neighbors', 'prevNeighbors'),
      MapEntry('1st neighbors', 'neighbors'),
      MapEntry('2nd neighbors', 'nextNeighbors'),
      MapEntry('3rd neighbors', 'thirdNeighbors'),
      MapEntry('4th neighbors', 'fourthNeighbors'),
      MapEntry('neighbors', 'neighbors'),
      MapEntry('partners', 'partners'),
      MapEntry('role1s', 'role1s'),
      MapEntry('role2s', 'role2s'),
      MapEntry('ones', 'ones'),
      MapEntry('twos', 'twos'),
      // v40: the third and fourth couples. ContraDB renders neither; this is
      // the app's own display, which free-text entry reads back here.
      MapEntry('threes', 'threes'),
      MapEntry('fours', 'fours'),
      // v41 (#2907): the fifth couple.
      MapEntry('fives', 'fives'),
      MapEntry('everyone', 'everyone'),
      MapEntry('1st shadows', 'shadows'),
      MapEntry('2nd shadows', 'secondShadows'),
      MapEntry('shadows', 'shadows'),
    ];

/// The figure display's names for the neighbour, partner and shadow series,
/// singular and plural (`prev neighbor`, `third partners`, `second shadow`;
/// #2121) and the neighbors' roles, plural only (`next role1s`), as
/// [seriesDancerPhrases] lists them, so free-text entry reads back a figure
/// only this reader knows.
/// Two words each, so they sit ahead of the bare entries.
Iterable<MapEntry<String, String>> _seriesSubjectEntries() =>
    seriesDancerPhrases();

/// Consumes a leading dancer-set subject, or returns null if none is present.
String? _subject(_Scan s) {
  for (final entry in _subjectPhrases) {
    if (s.eatPhrase(entry.key)) return entry.value;
  }
  // A trail buddy (v41, #2907) names a set only where the line's formation,
  // or the app's own wording, says which ([trailBuddyDancerSet]).
  if (trailBuddyDancerSet() case final set?) {
    for (final phrase in trailBuddyPhrases) {
      if (s.eatPhrase(phrase)) return set;
    }
  }
  return null;
}

/// ContraDB `degrees2rotations` strings → our rotation param (turns).
const Map<String, double> _rotationStrings = <String, double>{
  '¼': 0.25,
  '½': 0.5,
  '¾': 0.75,
  'once': 1.0,
  '1¼': 1.25,
  '1½': 1.5,
  '1¾': 1.75,
  'twice': 2.0,
  '2¼': 2.25,
  '2½': 2.5,
};

double? _rotation(String? token) =>
    token == null ? null : _rotationStrings[token];

/// Hand/spin direction token → `left`/`right`, else null.
String? _leftRight(String? token) =>
    (token == 'left' || token == 'right') ? token : null;

/// [_leftRight], plus Caller's Companion's bare `L`/`R` straight after `zig`
/// and `zag` (`Zig L, Zag R`, maintainer decision on #1975). Only the zig-zag
/// reads them through this; [_bareSide] reads a pass by's own `L`/`R`
/// (#2591). Elsewhere a lone letter may be a position note.
String? _zigZagSide(String? token) =>
    _leftRight(token) ??
    switch (token) {
      'l' => 'left',
      'r' => 'right',
      _ => null,
    };

/// Consumes a `<side> shoulder[s]` phrase, returning `left`/`right`, or null
/// (leaving the cursor put) when the next tokens are not a shoulder phrase.
String? _shoulderPhrase(_Scan s) {
  final side = _leftRight(s.peek());
  if (side == null) return null;
  final save = s.pos;
  s.take();
  if (s.eat('shoulders') || s.eat('shoulder')) return side;
  s.reset(save);
  return null;
}

/// Reads a side after `pass by` that [_shoulderPhrase] did not (#2591):
/// `[the] left|right [shoulder|shoulders]`, or a lone `L`/`R` straight after
/// it as the shared reader spells one after a move (maintainer decision on
/// #1975), with an optional `shoulder(s)` after the letter too.
///
/// With a `shoulder(s)` word the side is stated as a shoulder, so, as with
/// [_shoulderPhrase], anything after it is [_passBy]'s to read or keep as a
/// note: `the left shoulder in front` reads as `left shoulder in front` does.
/// A bare side (no `shoulder` word) counts only when the line ends after it,
/// or after an `across`/`along` that [_passBy] reads next; the scan is left
/// before that direction.
///
/// `side` is null when no side follows (nothing is consumed). `declines` is
/// true when a bare side is followed by more of the line (`left hand`, `L in
/// front`, `left of center`, `R L`): the side cannot be told from the rest,
/// so [_passBy] keeps the line as text rather than a shoulder beside a note.
({String? side, bool declines}) _bareSide(_Scan s) {
  const none = (side: null, declines: false);
  final save = s.pos;
  final letter = switch (s.peek()) {
    'l' => 'left',
    'r' => 'right',
    _ => null,
  };
  final String? side;
  if (letter != null) {
    side = letter;
  } else {
    s.eat('the');
    side = _leftRight(s.peek());
  }
  if (side == null) {
    s.reset(save);
    return none;
  }
  s.take();
  if (s.eat('shoulders') || s.eat('shoulder')) {
    return (side: side, declines: false);
  }
  final afterSide = s.pos;
  if (_direction(s.peek()) != null) s.take();
  final ends = s.peek() == null;
  s.reset(afterSide);
  if (!ends) {
    s.reset(save);
    return (side: null, declines: true);
  }
  return (side: side, declines: false);
}

/// ContraDB rendered set-direction words → our direction vocabulary. Only the
/// common `across`/`along` are mapped; `across` is usually the (empty) default.
const Map<String, String> _directionWords = <String, String>{
  'across': 'across',
  'along': 'along',
};

String? _direction(String? token) =>
    token == null ? null : _directionWords[token];

/// Consumes a gate-face phrase, returning our `up`/`down`/`in`/`out`.
String? _gateFace(_Scan s) {
  if (s.eatPhrase('up the set')) return 'up';
  if (s.eatPhrase('down the set')) return 'down';
  if (s.eatPhrase('into the set')) return 'in';
  if (s.eatPhrase('out of the set')) return 'out';
  return null;
}
