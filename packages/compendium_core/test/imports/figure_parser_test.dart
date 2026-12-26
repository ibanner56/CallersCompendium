import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/recognizer_guard.dart';
import 'package:test/test.dart';

/// This suite exercises the FULL CallersBox/TCB figure grammar — the canonical
/// single-line recognizer core in `figure_parser.dart` PLUS the relocated
/// CallersBox front-end (`tcbFigureFrontEnd`: the hey pass-list decoder and the
/// `()`/`[]` recognition-only annotation strip). Before that grammar was split
/// into a narrowed core + per-adapter front-ends these assertions ran against
/// the (TCB-flavored) core directly; binding them to `tcbFigureFrontEnd` keeps
/// every assertion byte-identical. The narrowed core's behavior WITHOUT a
/// front-end (and the canonical-vs-TCB contrast that pins the relocation) is
/// covered by `callersbox_figure_dialect_test.dart`.
/// The param slot a recognizer writes its SUBJECT into. Almost every move uses
/// `who`; the merged `gate` (taxonomy v22) puts TCB's subject in `pair`,
/// because `who` there means ContraDB's "the side that backs up".
String _subjectKey(String move) => move == 'gate' ? 'pair' : 'who';

Figure? _parseLine(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
}) => parseFigureLine(
  rawText,
  beats: beats,
  progression: progression,
  taxonomy: taxonomy,
  frontEnd: tcbFigureFrontEnd,
);

List<Figure> _parseLines(
  String rawText, {
  int beats = 0,
  bool progression = false,
  Taxonomy? taxonomy,
}) => parseFigureLines(
  rawText,
  beats: beats,
  progression: progression,
  taxonomy: taxonomy,
  frontEnd: tcbFigureFrontEnd,
);

/// The custom-figure text (`customFigure` stores it in `params['text']`).
String _text(Figure f) => f.params['text'] as String;

void main() {
  group('parseFigureLine — parse-never-fails', () {
    test('empty / whitespace-only input returns null (nothing to store)', () {
      expect(_parseLine(''), isNull);
      expect(_parseLine('   '), isNull);
      expect(_parseLine('\t\n '), isNull);
    });

    test('never throws on bizarre input — degrades to custom', () {
      for (final line in <String>[
        '!!!',
        '(((',
        '123 456',
        'a b c d e f g',
        'balance & swing & balance & swing forever',
      ]) {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isTrue, reason: line);
      }
    });

    test('a throwing scrub degrades to a custom of the raw text', () {
      // The scrub runs before recognition; parse-never-fails covers it too, so
      // a scrub that throws (e.g. a folding-sensitive glyph a substitution
      // table cannot look up) must yield an honest custom, not an exception.
      // A StateError is an Error, which a test run rethrows (#2998), so this
      // runs as a release build does; `recognizer_guard_test.dart` pins the
      // loud side.
      final f = runWithRecognizerErrorsRethrown(
        rethrowErrors: false,
        () => parseFigureLine(
          'Neighbor swing',
          beats: 8,
          scrub: (_) => throw StateError('scrub failed'),
        ),
      );
      expect(f, isNotNull);
      expect(f!.isCustom, isTrue);
      expect(_text(f), 'Neighbor swing');
      expect(f.params['beats'], 8);
      expect(f.customOrigin, CustomOrigin.importGap);
    });
  });

  group('parseFigureLine — structured recognition (real fixture lines)', () {
    // Anchored to real scrubbed figure lines drawn from the CallersBox id=1
    // record, the ContraDB "The Rendezvous" page, and the CC text fixtures.
    final cases = <String, ({String move, Map<String, Object?> params})>{
      // CallersBox id=1 "The Nice Combination".
      'Neighbor balance': (move: 'balance', params: {'who': 'neighbors'}),
      'Neighbor swing': (move: 'swing', params: {'who': 'neighbors'}),
      'Partner swing': (move: 'swing', params: {'who': 'partners'}),
      'Circle left 3/4': (
        move: 'circle',
        params: {'direction': 'left', 'places': 3},
      ),
      'Star left 1': (move: 'star', params: {'hand': 'left', 'places': 4}),
      // ContraDB "The Rendezvous".
      'neighbors balance & swing': (
        move: 'swing',
        params: {'who': 'neighbors', 'prefix': 'balance'},
      ),
      'long lines forward & back': (move: 'long_lines', params: {}),
      'circle left 4 places': (
        move: 'circle',
        params: {'direction': 'left', 'places': 4},
      ),
      // CC text "Simplicity Swing".
      'Partner balance and swing': (
        move: 'swing',
        params: {'who': 'partners', 'prefix': 'balance'},
      ),
      'Ladies chain': (move: 'chain', params: {'who': 'role2s'}),
      // Other covered moves.
      'Balance the ring': (move: 'balance_the_ring', params: {}),
      'Petronella': (move: 'petronella', params: {}),
      'Right left through': (move: 'right_left_through', params: {}),
      'Pass through': (move: 'pass_through', params: {}),
      'Promenade': (move: 'promenade', params: {}),
      'Neighbors seesaw': (move: 'see_saw', params: {'who': 'neighbors'}),
      'Box the gnat': (move: 'box_the_gnat', params: {'who': 'partners'}),
      'Swat the flea': (move: 'swat_the_flea', params: {'who': 'partners'}),
      // box_circulate (v11, ContraDB-sourced). A standalone line states no
      // balance, so `balance` is left absent (the CallersBox merge folds a
      // preceding balance line in as true); `hand`/`who` fall to MoveDef
      // defaults.
      'Box circulate': (move: 'box_circulate', params: {}),
      'Partners box circulate': (
        move: 'box_circulate',
        params: {'who': 'partners'},
      ),
      'Neighbors box circulate': (
        move: 'box_circulate',
        params: {'who': 'neighbors'},
      ),
      // star_through (v12): mirrors california_twirl — who + beats only, no
      // balance param.
      'Star through': (move: 'star_through', params: {'who': 'partners'}),
      'Neighbors star through': (
        move: 'star_through',
        params: {'who': 'neighbors'},
      ),
      // "star thru" folds to "star through" in _normalize.
      'Star thru': (move: 'star_through', params: {'who': 'partners'}),
      // "Weave the line" is a D4-ratified synonym for the existing zig_zag move.
      'Weave the line': (move: 'zig_zag', params: {}),
      'Partners weave the line': (move: 'zig_zag', params: {'who': 'partners'}),
      'Meltdown swing': (
        move: 'swing',
        params: {'who': 'partners', 'prefix': 'meltdown'},
      ),
      'See saw neighbor': (move: 'see_saw', params: {'who': 'neighbors'}),
      'Do si do neighbor once': (
        move: 'do_si_do',
        params: {'who': 'neighbors', 'travel': 1.0},
      ),
      'Gents allemande left': (
        move: 'allemande',
        params: {'who': 'role1s', 'hand': 'left'},
      ),
      // TCB "Rory O'More" (dance ids 6, 39). A standalone line is the unbalanced
      // 4-beat slide, so the recogniser emits `balance: false` EXPLICITLY (TCB
      // writes the balance as a separate preceding line; PR3b's merge flips it).
      "Rory O'More": (move: 'rory_o_more', params: {'balance': false}),
      "Rory O'More right": (
        move: 'rory_o_more',
        params: {'slide': 'right', 'balance': false},
      ),
      "Rory O'More left": (
        move: 'rory_o_more',
        params: {'slide': 'left', 'balance': false},
      ),
      "Ones Rory O'More": (
        move: 'rory_o_more',
        params: {'who': 'ones', 'balance': false},
      ),
      // A bare "Rory" is unambiguous shorthand for Rory O'More.
      'Rory': (move: 'rory_o_more', params: {'balance': false}),
      // TCB "Go down the hall" / "Down the hall" (dance ids 10945, 11239,
      // 12001). A bare hall line states no ender, so the recogniser emits
      // `ender: 'none'` EXPLICITLY; the bend-the-line merge upgrades it later.
      'Go down the hall': (move: 'down_the_hall', params: {'ender': 'none'}),
      'Down the hall': (move: 'down_the_hall', params: {'ender': 'none'}),
      // The "the" is optional, so the shorter alias parses the same.
      'Down hall': (move: 'down_the_hall', params: {'ender': 'none'}),
      'Everyone down the hall': (
        move: 'down_the_hall',
        params: {'who': 'everyone', 'ender': 'none'},
      ),
      'Go up the hall': (move: 'up_the_hall', params: {'ender': 'none'}),
      'Up the hall': (move: 'up_the_hall', params: {'ender': 'none'}),
      'Up hall': (move: 'up_the_hall', params: {'ender': 'none'}),
      // TCB frames a foursome as "In a line of four, go down/up the hall
      // (M1-W2-M2-W1)": the "(…)" dancer-order annotation is stripped by
      // normalization, and the leading "In a line of four" formation clause is
      // consumed (a line of four is the default hall formation, so dropping it
      // does not change the move). "cozy" is an accepted qualifier.
      'In a line of four, go down the hall (M1-W2-M2-W1)': (
        move: 'down_the_hall',
        params: {'ender': 'none'},
      ),
      'In a line of four, go up the hall (W2-W1-M1-M2)': (
        move: 'up_the_hall',
        params: {'ender': 'none'},
      ),
      'In a cozy line of four, go up the hall (M1-W2-M2-W1)': (
        move: 'up_the_hall',
        params: {'ender': 'none'},
      ),
      // TCB "Facing star clockwise 3/4 / 1" (e.g. "… free hand to partner").
      // A facing star is inherently a four-person figure, so TCB never names
      // the dancers — `who` is set EXPLICITLY to `everyone`. Both the rotation
      // direction (clockwise) and the turn-amount ("3/4" -> 3 places, "1"/full
      // -> 4 places) are stated in-line and structured; the ornamental
      // "(MR, WL, free hand to partner)" hand-hold and "[with N2]" bracket are
      // stripped by normalization.
      'Facing star clockwise 3/4 (MR, WL, free hand to partner)': (
        move: 'facing_star',
        params: {'who': 'everyone', 'direction': 'clockwise', 'places': 3},
      ),
      'Facing star clockwise 3/4 [with N2] (ML, WR, free hand to partner)': (
        move: 'facing_star',
        params: {'who': 'everyone', 'direction': 'clockwise', 'places': 3},
      ),
      'Facing star clockwise 1 [with N3] (ML, WR, free hand to partner)': (
        move: 'facing_star',
        params: {'who': 'everyone', 'direction': 'clockwise', 'places': 4},
      ),
      // Issue #290 — "pass the ocean" (pass-through-to-a-wave) is distinct from
      // the generic "pass through". A bare line states no balance/hands, so only
      // the move id is emitted.
      'Pass the ocean': (move: 'pass_the_ocean', params: {}),
      'Pass ocean': (move: 'pass_the_ocean', params: {}),
      'Pass the ocean across': (
        move: 'pass_the_ocean',
        params: {'where': 'across'},
      ),
      // Issue #290 — the default short-wave case renders "form a wave" and
      // accepts the common short-wave phrasings.
      'Form a wave': (move: 'form_short_waves', params: {}),
      'Form short waves': (move: 'form_short_waves', params: {}),
      'Form a short wave': (move: 'form_short_waves', params: {}),
      // TCB gate lines (verbatim from ibiblio thecallersbox JSON). Since the
      // v22 merge these structure onto the SINGLE `gate` move, and TCB's
      // subject lands on `pair` (the pairing you gate with) — never on `who`,
      // which is ContraDB's "the side that extends a hand and backs up"
      // (libfigure `figure.js:844`). Beats (8/6/4) are layered from the source,
      // not emitted here. The ending facing is neither parsed nor derived: TCB
      // never states one, so `face` stays unspecified.
      'Neighbor mirror gate 1 (ones forward)': (
        move: 'gate',
        params: {'pair': 'neighbors', 'direction': 'mirror', 'travel': 1.0},
      ),
      'Partner gate counterclockwise 3/4': (
        move: 'gate',
        params: {
          'pair': 'partners',
          'direction': 'counterclockwise',
          'travel': 0.75,
        },
      ),
      'N2 neighbor gate counterclockwise 1/2': (
        move: 'gate',
        params: {
          'pair': 'nextNeighbors',
          'direction': 'counterclockwise',
          'travel': 0.5,
        },
      ),
      'N3 neighbor gate counterclockwise 1/2': (
        move: 'gate',
        params: {
          'pair': 'thirdNeighbors',
          'direction': 'counterclockwise',
          'travel': 0.5,
        },
      ),
      // Clockwise gates are attested (rarer); the recognizer handles them too.
      'Partner gate clockwise 1/2': (
        move: 'gate',
        params: {'pair': 'partners', 'direction': 'clockwise', 'travel': 0.5},
      ),
    };

    cases.forEach((line, expected) {
      test('"$line" → ${expected.move}', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, expected.move, reason: line);
        expected.params.forEach((k, v) {
          expect(f.params[k], v, reason: '$line param $k');
        });
      });
    });

    test('the default scrub runs before recognition (gypsy → shoulder '
        'round)', () {
      final f = _parseLine('gypsy your partner');
      expect(f!.move, 'shoulder_round');
      expect(f.params['who'], 'partners');
    });

    test('the default scrub canonicalises gendered role terms', () {
      // "Ladies chain" scrubs to "role2s chain" before the chain recogniser.
      final f = _parseLine('Ladies chain');
      expect(f!.move, 'chain');
      expect(f.params['who'], 'role2s');
    });

    test('a bare "Rory O\'More" line validates and renders on defaults', () {
      // The recogniser emits `balance: false` explicitly — a standalone rory
      // line is the unbalanced slide; TCB writes the balance as a separate
      // preceding line (PR3b's merge flips it to true). `balance` is a
      // structured param, not a render token, so it never appears in the
      // canonical rendering; `slide`/`who` fall to their MoveDef defaults.
      final f = _parseLine("Rory O'More");
      expect(f!.isCustom, isFalse);
      expect(f.move, 'rory_o_more');
      expect(f.params['balance'], false);
      final rendered = FigureRenderer(contraTaxonomy).renderCanonical(f);
      expect(rendered, "everyone Rory O'More right");
    });

    test('down/up the hall emit ender: none (merge sets it later)', () {
      // The ender is a separate following line in TCB; a bare hall line states
      // no ender, so we emit the neutral `none` rather than inheriting the
      // MoveDef default (turnCouple/circle). PR3b upgrades none→bendTheLine.
      final down = _parseLine('Go down the hall');
      expect(down!.move, 'down_the_hall');
      expect(down.params['ender'], 'none');
      final up = _parseLine('Up the hall');
      expect(up!.move, 'up_the_hall');
      expect(up.params['ender'], 'none');
    });

    test('issue #290 — "pass the ocean" is not shadowed by "pass through"', () {
      // "pass the ocean" contains no "through", so _passThrough cannot claim it.
      final ocean = _parseLine('Pass the ocean');
      expect(ocean!.isCustom, isFalse);
      expect(ocean.move, 'pass_the_ocean');
      // The generic pass-through recognizer is unaffected.
      final through = _parseLine('Pass through');
      expect(through!.move, 'pass_through');
    });

    test('issue #290 — legacy "form an ocean wave" phrasing stays custom', () {
      // The parser deliberately does NOT recognise the shibboleth phrasing; the
      // ContraDB adapter now maps it to pass_the_ocean (the legacy move was
      // removed at v14). It also must not be mis-claimed by the new short-wave
      // recognizer.
      final f = _parseLine('Form an ocean wave');
      expect(f!.isCustom, isTrue);
    });

    test('issue #290 — long-wave lines are not claimed by the short wave', () {
      // "form a long wave" / "form long waves" must not resolve to
      // form_short_waves (tokens are never consecutive with its phrases).
      expect(_parseLine('Form a long wave')!.move, isNot('form_short_waves'));
      expect(_parseLine('Form long waves')!.move, isNot('form_short_waves'));
    });
  });

  // Issue #460 — the subject the recognizers DEFAULT (source omitted it) must be
  // flagged assumed, while a STATED subject must not be, at every one of the
  // nine `who2 ?? default` recognizer sites. `assumedSubject` is provenance, not
  // choreography: the defaulted move is still structured and still carries the
  // default `who`; it is merely marked non-authoritative so it never renders as
  // source-stated fact.
  group('parseFigureLine — assumed vs stated subject (#460)', () {
    // A STATED subject → assumedSubject is false (byte-stable, no marker).
    // One line per recognizer site; the site is named for traceability.
    final stated = <String, ({String site, String move, String who})>{
      'Partner swing': (site: 'swing', move: 'swing', who: 'partners'),
      'Neighbor balance': (site: 'balance', move: 'balance', who: 'neighbors'),
      'Neighbor gypsy': (
        site: 'shoulder_round',
        move: 'shoulder_round',
        who: 'neighbors',
      ),
      'Neighbor allemande left': (
        site: 'allemande',
        move: 'allemande',
        who: 'neighbors',
      ),
      'Do si do neighbor once': (
        site: 'do_si_do/see_saw',
        move: 'do_si_do',
        who: 'neighbors',
      ),
      'See saw neighbor': (
        site: 'do_si_do/see_saw',
        move: 'see_saw',
        who: 'neighbors',
      ),
      'Partner box the gnat': (
        site: 'box_the_gnat/swat_the_flea',
        move: 'box_the_gnat',
        who: 'partners',
      ),
      'Neighbor swat the flea': (
        site: 'box_the_gnat/swat_the_flea',
        move: 'swat_the_flea',
        who: 'neighbors',
      ),
      'Neighbors box circulate': (
        site: 'box_circulate',
        move: 'box_circulate',
        who: 'neighbors',
      ),
      'Partner gate counterclockwise 3/4': (
        site: 'gate',
        move: 'gate',
        who: 'partners',
      ),
      'Neighbors star through': (
        site: 'star_through',
        move: 'star_through',
        who: 'neighbors',
      ),
    };

    stated.forEach((line, e) {
      test('[${e.site}] "$line" states its subject → not assumed', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, e.move, reason: line);
        expect(f.params[_subjectKey(e.move)], e.who, reason: '$line who');
        expect(f.assumedSubject, isFalse, reason: '$line assumedSubject');
      });
    });

    // An OMITTED subject normally gets the recognizer's historical default and
    // is flagged assumed. Box circulate is the exception: it leaves `who`
    // absent so the taxonomy default remains authoritative across versioned
    // default changes.
    final defaulted = <String, ({String site, String move, String? who})>{
      // Issue examples first.
      'Balance and swing': (site: 'swing', move: 'swing', who: 'partners'),
      'Allemande left 1 1/2': (
        site: 'allemande',
        move: 'allemande',
        who: 'neighbors',
      ),
      'Swing': (site: 'swing', move: 'swing', who: 'partners'),
      'Balance': (site: 'balance', move: 'balance', who: 'neighbors'),
      'Gypsy': (
        site: 'shoulder_round',
        move: 'shoulder_round',
        who: 'neighbors',
      ),
      'Do si do': (
        site: 'do_si_do/see_saw',
        move: 'do_si_do',
        who: 'neighbors',
      ),
      'See saw': (site: 'do_si_do/see_saw', move: 'see_saw', who: 'neighbors'),
      'Box the gnat': (
        site: 'box_the_gnat/swat_the_flea',
        move: 'box_the_gnat',
        who: 'partners',
      ),
      'Swat the flea': (
        site: 'box_the_gnat/swat_the_flea',
        move: 'swat_the_flea',
        who: 'partners',
      ),
      'Box circulate': (
        site: 'box_circulate',
        move: 'box_circulate',
        who: null,
      ),
      'Gate counterclockwise 3/4': (
        site: 'gate',
        move: 'gate',
        who: 'neighbors',
      ),
      'Star through': (
        site: 'star_through',
        move: 'star_through',
        who: 'partners',
      ),
    };

    defaulted.forEach((line, e) {
      test('[${e.site}] "$line" omits its subject → assumed default', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, e.move, reason: line);
        // The structured move is still emitted with the default subject...
        expect(f.params[_subjectKey(e.move)], e.who, reason: '$line who');
        // ...but flagged assumed so it never renders as source-stated fact.
        expect(f.assumedSubject, isTrue, reason: '$line assumedSubject');
      });
    });

    test('a defaulted subject survives copyWith (reparse-note flow) (#460)', () {
      // reparse_custom_figures re-parses then copyWith(note:) — the provenance
      // flag must ride along, never silently laundered off.
      final f = _parseLine('Allemande left 1 1/2')!;
      expect(f.assumedSubject, isTrue);
      expect(f.copyWith(note: 'gently').assumedSubject, isTrue);
    });
  });

  group('parseFigureLine — conservative fallback (must stay custom)', () {
    // A wrong structured match misrepresents choreography, so anything the
    // parser cannot fully account for degrades to an honest custom figure.
    const mustStayCustom = <String>[
      // Multiple distinct moves on one line — not split this PR.
      'circle left 3/4, pass through',
      'balance and swing, then circle left',
      // "or" alternatives / conditional prose.
      'ladles do si do 1½ or swing to partner',
      // "chain" with an explicit dancer set outside its role1s/role2s domain
      // must not be silently coerced to the default — it stays custom.
      'partners chain',
      'neighbors chain across',
      // Trailing prose the recogniser cannot consume.
      'swing to partner',
      // Moves outside the first-cut coverage.
      'hey for four',
      // "contra corners" IS recognised now, but only with an explicit turning
      // couple ("Ones/Twos turn contra corners"). A bare "contra corners" names
      // no couple, and defaulting `who` would fabricate one, so it stays custom.
      'contra corners',
      // Dropped from PR5 (no ContraDB source) — must stay custom, never
      // fabricated into a structured move.
      'Grand right and left',
      'Grand right & left',
      'Flutterwheel',
      'Flutter wheel',
      // A bare "circulate" without the "box" anchor is not box_circulate.
      'circulate',
      // box_circulate with trailing prose it cannot consume stays custom.
      'box circulate and swing',
      // "star through" with trailing prose it cannot consume stays custom.
      'star through the door',
      // "weave the ring" is a DIFFERENT figure (backlog, out of scope) and must
      // NOT be swept into the weave-the-line → zig_zag alias.
      'weave the ring',
      // weave the line with trailing prose it cannot consume stays custom.
      'weave the line and swing',
      // "down/up the hall" IS recognised now, but a descriptor that changes the
      // move leaves leftover tokens, so these near-misses stay custom:
      //   "four in line" (a formation detail the taxonomy can't carry) and
      //   "and back" (forward-then-backward, a distinct `facing`).
      'down the hall four in line',
      'go down the hall and back',
      'up the hall and back',
      // The "In a line of four" hall prefix is only consumed when it LEADS the
      // line. A non-leading "line of four" (an unattested trailing form) is not
      // stripped, so leftover tokens keep the line custom.
      'go down the hall in a line of four',
      // The leading "In a line of four" hall prefix IS consumed now. A big
      // ring and lines of four are distinct formations from long lines, and
      // are never folded into `long_lines`: The Caller's Box front end reads
      // them as `forward_and_back` with that `formation` (taxonomy v39;
      // `callersbox_survey_wordings_test.dart`). Since taxonomy v41 a shape
      // no token holds is its `custom` formation, in the line's words
      // (`In lines of eight`); a phrase that front end does not list stays
      // custom.
      'In a ring of 6, go forward and back',
      'Partners go forward and back',
      // "Rory O'More" IS recognised now, but trailing structure (a second move)
      // or an out-of-domain dancer set forces custom:
      "Rory O'More and swing",
      'balance and Rory O\'More',
      // "neighbors" is not one of Rory O'More's dancer-set choices, so the
      // candidate fails validation and degrades to custom.
      "Neighbor Rory O'More",
      // "square through" spelled out (TCB uses a digit count) stays custom.
      'square through four',
      // gate: the shared recognizer only structures the TCB shape, and only
      // when a line fully resolves to (pair, direction, turn) — it never
      // defaults a missing direction or fraction. ContraDB's facing-gate
      // wording is handled by the ContraDB dialect's own recognizer, not here,
      // so it stays custom on this front-end.
      'gate', // bare anchor: no direction, no fraction.
      'Partner gate', // direction + fraction both missing.
      'Neighbor gate up', // ContraDB facing value, not a rotation qualifier.
      'Partner gate counterclockwise', // direction but no turn fraction.
      'Partner gate 3/4', // turn fraction but no direction.
      'Partner gate counterclockwise 3/4 and swing', // trailing second move.
      // circle: a side and a spin word that disagree are never guessed.
      'Circle left counterclockwise 3/4',
      'Circle right clockwise 3/4',
      // A poussette with an unmappable leftover ("draw") stays custom.
      'Neighbor draw poussette clockwise 1/2',
      // "facing star" IS recognised now, but ONLY when BOTH the rotation
      // direction (clockwise/counterclockwise) AND the turn-amount are stated
      // and the phrase LEADS the line. These near-misses stay custom:
      //   - direction stated but no amount → never default `places`.
      'Facing star clockwise',
      //   - amount stated but no direction → never default `turn`.
      'Facing star 3/4',
      //   - a "form facing star" formation line does not lead with "facing
      //     star" and carries no direction/amount, so it stays custom.
      'form facing star',
      'Women walk forward, form facing star',
      // A partial long-lines descriptor is not the canonical "forward and
      // back", so it degrades to custom rather than a half-described figure.
      // (`long lines forward` is not partial: it is the figure going forward
      // only, `goBack: false`, which the Caller's Box front end reads.)
      'long lines back',
      // --- hey (PR4): stays custom when the pass list can't be decoded ------
      // Bare "hey for four" carries no pass list (no pass1/shoulder source).
      'hey 1/2',
      'full hey',
      'hey',
      // dolphin hey is a different move — never matched by the hey recognizer.
      'dolphin hey (WR;PL)',
      // Trailing extra move after a decodable pass list.
      'Hey 1/2 (WR;PL) and swing',
      // An unmappable people code in the pass list.
      'Hey 1/2 (XR;PL)',
      // Non-alternating shoulders (both right) — malformed/ambiguous.
      'Hey 1/2 (WR;PR)',
      // Neighbor/partner ricochet is not representable.
      'Hey (ML;N ricochet;ML;PR)',
      // A ricochet at an even position (only odd positions are center passes).
      'Hey (ML;M ricochet;WL;PR)',
      // A ricochet whose slot the hey length can't reach: a half hey has at
      // most two same-role passes, so a ricochet at the 3rd (pos5) -> rico3 is
      // unreachable -> custom.
      'Hey 1/2 (ML;PR;WL;PR;M ricochet)',
      // Length bound (finer per-length cap): the effective length caps the
      // reachable rico slot (1/4->rico1, 1/2->rico2, 3/4->rico3, full->rico4).
      // A pos5 ricochet is rico3, above a half hey's max of rico2 -> custom.
      'Hey 1/2 (ML;NR;WL;PR;M ricochet;PR;WL)',
      // A half hey with all-four ricochet positions: rico3/rico4 exceed max2.
      'Hey 1/2 (M ricochet;NR;W ricochet;PR;M ricochet;NR;W ricochet;PR)',
      // 3/4 caps at rico3, so a pos7 ricochet (rico4) exceeds it -> custom.
      'Hey 3/4 (M ricochet;NR;W ricochet;PR;M ricochet;NR;W ricochet;PR)',
      // P-series boundary: P6+ and P-n have no taxonomy token. A line naming
      // either must not be silently mapped onto a nearer partner — it stays
      // custom.
      //
      // To falsify, add the code to BOTH dancerWords (taxonomy/
      // dance_vocabulary.dart) AND _pSeriesCodes. Adding it to dancerWords
      // alone leaves this test green: the pair
      // absorption in _takeDancer/_takeLeadingDancer is gated on
      // _pSeriesCodes, which excludes out-of-range codes, so the trailing
      // "partner" survives as a leftover token, _swing returns null, and the
      // line declines to custom without the boundary ever being exercised.
      // Measured both ways for p6 and p-1: one map green, both maps red.
      'P6 partner swing', // depth boundary: one beyond the modelled range
      'P-1 partner swing', // negative index: no taxonomy token
      // Regression: the P-prefix pair-absorption guard must test set membership
      // (in _pSeriesCodes), not raw.startsWith('p'). The key 'partner' also
      // starts with 'p', so the loose guard would absorb the second 'partner' in
      // 'partner partner swing' and produce swing(who: partners) — a fabricated
      // structured result from a non-existent TCB construction.
      'partner partner swing',
    ];

    for (final line in mustStayCustom) {
      test('"$line" stays custom', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isTrue, reason: line);
      });
    }
  });

  group('parseFigureLine — hey (TCB pass lists)', () {
    ({String move, Map<String, Object?> params})? parse(String line) {
      final f = _parseLine(line);
      if (f == null || f.isCustom) return null;
      return (move: f.move, params: f.params);
    }

    test('decodes the canonical fixture line (~ kept as a note)', () {
      final f = _parseLine('Hey 1/2 (WR;PL;MR;N2L~)');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'hey');
      expect(f.params['length'], 'half');
      expect(f.params['pass1'], 'role2s'); // code1 WR -> W = role2s
      expect(f.params['shoulder'], 'right'); // code1 R
      expect(f.params['pass2'], 'partners'); // code2 PL -> P
      expect(f.note, 'last pass partial'); // the trailing `~`
      // No ricochet flags are set on a plain hey.
      for (final r in ['rico1', 'rico2', 'rico3', 'rico4']) {
        expect(f.params[r], isNull, reason: r);
      }
    });

    test('decodes an N1 (current neighbor) pass code (#308)', () {
      // `N1L` names the current neighbor on the left shoulder. Before #308
      // `_heyPeople` was missing `n1`, so this line fell to a custom figure.
      final f = _parseLine('Hey 1/2 (WR;PL;MR;N1L~)');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'hey');
      expect(f.params['length'], 'half');
      expect(f.params['pass1'], 'role2s'); // code1 WR -> W = role2s
      expect(f.params['shoulder'], 'right'); // code1 R
      expect(f.params['pass2'], 'partners'); // code2 PL -> P
      // No ricochet flags are set on a plain hey.
      for (final r in ['rico1', 'rico2', 'rico3', 'rico4']) {
        expect(f.params[r], isNull, reason: r);
      }
    });

    test('length decodes from the fraction (all four + default)', () {
      expect(parse('Hey 1/4 (WR;PL)')!.params['length'], 'lessThanHalf');
      expect(parse('Hey 1/2 (WR;PL)')!.params['length'], 'half');
      expect(parse('Hey 3/4 (WR;PL)')!.params['length'], 'betweenHalfAndFull');
      expect(parse('Full hey (WR;PL)')!.params['length'], 'full');
      expect(parse('Whole hey (WR;PL)')!.params['length'], 'full');
      // TCB's unspecified full hey is 16 beats.
      expect(parse('Hey (WR;PL)')!.params['length'], 'full');
      final defaultFull = parse('Hey (ML;NR;WL;PR;M ricochet;PR;WL)')!;
      expect(defaultFull.params['length'], 'full');
      expect(defaultFull.params['rico3'], true);
      // Unicode ½ folds to 1/2.
      expect(parse('Hey ½ (WR;PL)')!.params['length'], 'half');
    });

    test('pass1/shoulder/pass2 come from the first two codes', () {
      final p = parse('Hey (ML;PR)')!;
      expect(p.params['pass1'], 'role1s'); // M
      expect(p.params['shoulder'], 'left'); // code1 L
      expect(p.params['pass2'], 'partners'); // P
    });

    test('shoulder alternates by position parity across four codes', () {
      // WR;PL;MR;N2L => R,L,R,L is consistent (base = right at odd positions).
      final p = parse('Hey 1/2 (WR;PL;MR;N2L)')!;
      expect(p.params['shoulder'], 'right');
    });

    test('a lone code leaves pass2 unspecified (MoveDef default applies)', () {
      final f = _parseLine('Hey (WR)');
      expect(f!.isCustom, isFalse);
      expect(f.params.containsKey('pass2'), isFalse);
      expect(contraTaxonomy.effectiveParams(f)['pass2'], 'unspecified');
    });

    test('ricochet maps by odd pass position (pos3 -> rico2)', () {
      final p = parse('Hey (ML;PR;W ricochet)')!;
      expect(p.params['rico2'], true);
      expect(p.params['pass1'], 'role1s');
      expect(p.params['pass2'], 'partners');
      expect(p.params['shoulder'], 'left');
      for (final r in ['rico1', 'rico3', 'rico4']) {
        expect(p.params[r], isNull, reason: r);
      }
    });

    test('ricochet at pos5 maps to rico3 (full hey reaches it)', () {
      final p = parse('Full hey (ML;NR;WL;PR;M ricochet;PR;WL)')!;
      expect(p.params['rico3'], true);
      expect(p.params['rico1'], isNull);
    });

    test('betweenHalfAndFull (3/4) reaches rico3 but not rico4', () {
      // 3/4 caps at rico3: a pos5 ricochet (rico3) is reachable...
      final p = parse('Hey 3/4 (ML;NR;WL;PR;M ricochet;PR;WL)')!;
      expect(p.params['rico3'], true);
      // ...but a pos7 ricochet (rico4) exceeds the cap -> custom (null here).
      expect(
        parse(
          'Hey 3/4 (M ricochet;NR;W ricochet;PR;M ricochet;NR;W ricochet;PR)',
        ),
        isNull,
      );
    });

    test('all four ricochets set rico1-4 (full hey)', () {
      final p = parse(
        'Full hey (M ricochet;NR;W ricochet;PR;M ricochet;NR;W ricochet;PR)',
      )!;
      expect(p.params['rico1'], true);
      expect(p.params['rico2'], true);
      expect(p.params['rico3'], true);
      expect(p.params['rico4'], true);
      expect(p.params['pass1'], 'role1s'); // pos1 M ricochet
      expect(p.params['pass2'], 'neighbors'); // pos2 NR
      expect(p.params['shoulder'], 'left'); // pos2 even, R => base left
    });

    // Real TCB fixtures (dances 16101 / 10394): "Ricochet hey" names the
    // variant, the ricochet lands at pass position 3 => rico2.
    test('real TCB fixture: Ricochet hey 1/2 (ML;PR;W ricochet)', () {
      final f = _parseLine('Ricochet hey 1/2 (ML;PR;W ricochet)');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'hey');
      expect(f.params['length'], 'half');
      expect(f.params['pass1'], 'role1s'); // ML
      expect(f.params['shoulder'], 'left'); // code1 L
      expect(f.params['pass2'], 'partners'); // PR
      expect(f.params['rico2'], true);
      for (final r in ['rico1', 'rico3', 'rico4']) {
        expect(f.params[r], isNull, reason: r);
      }
    });

    test(
      'real TCB fixture: Ricochet hey 1/2 (WR;PL;M ricochet;PL~) — ~ as a note',
      () {
        final f = _parseLine('Ricochet hey 1/2 (WR;PL;M ricochet;PL~)');
        expect(f!.isCustom, isFalse);
        expect(f.move, 'hey');
        expect(f.params['length'], 'half');
        expect(f.params['pass1'], 'role2s'); // WR
        expect(f.params['shoulder'], 'right'); // code1 R
        expect(f.params['pass2'], 'partners'); // PL
        expect(f.params['rico2'], true); // M ricochet at pos3
        expect(f.note, 'last pass partial'); // the trailing `~`
        for (final r in ['rico1', 'rico3', 'rico4']) {
          expect(f.params[r], isNull, reason: r);
        }
      },
    );
  });

  group('parseFigureLine — preservation', () {
    test('source beats are preserved on a structured figure', () {
      final f = _parseLine('Neighbor swing', beats: 12);
      expect(f!.move, 'swing');
      expect(f.params['beats'], 12);
    });

    test('non-positive beats are omitted (taxonomy defaults apply later)', () {
      expect(_parseLine('Neighbor swing', beats: 0)!.params['beats'], isNull);
      expect(_parseLine('Neighbor swing', beats: -4)!.params['beats'], isNull);
    });

    test(
      'negative beats never break the custom fallback (parse-never-fails)',
      () {
        // `customFigure` throws on a negative beat count, so a malformed source
        // beat must not propagate through the fallback path.
        final f = _parseLine('hey for four', beats: -8);
        expect(f, isNotNull);
        expect(f!.isCustom, isTrue);
        expect(_text(f), 'hey for four');
        expect(f.params['beats'], isNull);
      },
    );

    test('the progression flag is preserved on structured + custom', () {
      expect(
        _parseLine('Neighbor swing', progression: true)!.progression,
        isTrue,
      );
      expect(
        _parseLine('hey for four', progression: true)!.progression,
        isTrue,
      );
    });

    test('section labels are never embedded in the figure text', () {
      // Structured: no in-text label (section derives from beats downstream).
      final structured = _parseLine('Neighbor swing');
      expect(structured!.isCustom, isFalse);
      expect(structured.params.containsKey('text'), isFalse);
      // Custom: clean scrubbed text only — no `A1:`/`B2:` prefix. The section
      // label and beats are structured fields on the figure; embedding them in
      // the text would duplicate structured data that can drift out of sync.
      final custom = _parseLine('hey for four');
      expect(custom!.isCustom, isTrue);
      expect(_text(custom), 'hey for four');
    });
  });

  group('parseFigureLine — validation safety net', () {
    test(
      'a structured candidate the taxonomy rejects falls back to custom',
      () {
        // An empty taxonomy makes every recognised move an unknown-move error,
        // so the validated candidate is discarded in favour of custom.
        final empty = Taxonomy(
          version: 1,
          form: DanceForm.contra,
          moves: const [],
        );
        final f = _parseLine('Neighbor swing', beats: 8, taxonomy: empty);
        expect(f!.isCustom, isTrue);
        expect(_text(f), 'Neighbor swing');
        expect(f.params['beats'], 8);
      },
    );
  });

  group('parseFigureLine — TCB dialect/formatting normalization', () {
    // Each case cites The Caller's Box (TCB) formatting the existing
    // recognizers previously missed. Structured expectations only.
    final cases = <String, ({String move, Map<String, Object?> params})>{
      // 1. "1 & 1/2" rotation (TCB dance ids 952, 2370, 133 —
      //    "Men allemande left 1 & 1/2"). `&`→"and", bridged to 1.5.
      'Men allemande left 1 & 1/2': (
        move: 'allemande',
        params: {'who': 'role1s', 'hand': 'left', 'travel': 1.5},
      ),
      'Allemande right 1 and 1/4': (
        move: 'allemande',
        params: {'hand': 'right', 'travel': 1.25},
      ),
      // COL-02 free-text phrasings: bare `N`, British spelling, `with <dancer>`
      // and a hey with a starting pair + shoulder.
      'N swing': (move: 'swing', params: {'who': 'neighbors'}),
      'neighbours balance and swing': (
        move: 'swing',
        params: {'who': 'neighbors', 'prefix': 'balance'},
      ),
      'N2 neighbor swing': (move: 'swing', params: {'who': 'nextNeighbors'}),
      'allemande left 1 1/2 with neighbor': (
        move: 'allemande',
        params: {'who': 'neighbors', 'hand': 'left', 'travel': 1.5},
      ),
      'half hey, ladies start by the right': (
        move: 'hey',
        params: {'pass1': 'role2s', 'length': 'half', 'shoulder': 'right'},
      ),
      // 2. Parenthetical annotations stripped for recognition (TCB appends
      //    "(NR)"/"(PR)" to pass through exclusively).
      'Pass through (NR)': (move: 'pass_through', params: {}),
      // 3. N-prefix dancer mapping (Tier B): "N2 neighbor" → nextNeighbors.
      'N2 neighbor allemande right': (
        move: 'allemande',
        params: {'who': 'nextNeighbors', 'hand': 'right'},
      ),
      'N1 balance': (move: 'balance', params: {'who': 'neighbors'}),
      // 4. shadow → shadows (Tier B).
      'Shadow allemande left': (
        move: 'allemande',
        params: {'who': 'shadows', 'hand': 'left'},
      ),
      // 5. Leading "In" in long lines (TCB writes this exclusively).
      'In long lines, go forward and back': (move: 'long_lines', params: {}),
      // 6. "balance ring" without "the" (TCB).
      'Balance ring': (move: 'balance_the_ring', params: {}),
      // 7. Promenade direction (recognizer previously never consumed it).
      'Promenade across': (move: 'promenade', params: {'where': 'across'}),
      'Partners promenade clockwise': (
        move: 'promenade',
        params: {'who': 'partners', 'direction': 'clockwise'},
      ),
      'Partners promenade counter clockwise': (
        move: 'promenade',
        params: {'who': 'partners', 'direction': 'counterclockwise'},
      ),
      'Circle clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'left', 'places': 3},
      ),
      'Circle cw 3/4': (
        move: 'circle',
        params: {'direction': 'left', 'places': 3},
      ),
      'Circle counterclockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle counter clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle counter-clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle anticlockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle anti-clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle anti clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle ccw 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Circle left clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'left', 'places': 3},
      ),
      'Circle right counter-clockwise 3/4': (
        move: 'circle',
        params: {'direction': 'right', 'places': 3},
      ),
      'Ones gate counter clockwise 3/4': (
        move: 'gate',
        params: {
          'pair': 'ones',
          'direction': 'counterclockwise',
          'travel': 0.75,
        },
      ),
      'Facing star counter clockwise 3/4': (
        move: 'facing_star',
        params: {
          'who': 'everyone',
          'direction': 'counterclockwise',
          'places': 3,
        },
      ),
      'Poussette anti-clockwise 1/2': (
        move: 'poussette',
        params: {'direction': 'counterclockwise', 'fraction': 'half'},
      ),
      'Partners promenade across clockwise': (
        move: 'promenade',
        params: {
          'who': 'partners',
          'where': 'across',
          'direction': 'clockwise',
        },
      ),
      'Neighbor promenade counterclockwise around the major set': (
        move: 'promenade',
        params: {'who': 'neighbors', 'direction': 'counterclockwise'},
      ),
      // 8. right-left-through "with X" (TCB writes this exclusively).
      'Right and left through with partner': (
        move: 'right_left_through',
        params: {},
      ),
      // 10. hands-across star grip (TCB: "Hands-across star right").
      'Hands-across star right': (
        move: 'star',
        params: {'hand': 'right', 'grip': 'handsAcross'},
      ),
      // 11. shift → slide_along_set (Tier B).
      'Shift left': (move: 'slide_along_set', params: {'slide': 'left'}),
      'Shift right': (move: 'slide_along_set', params: {'slide': 'right'}),
      // --- Tier A: recognizers for existing moves TCB writes in missed forms.
      // 12. slice (TCB "Slice left" — dance id 1860 "Power Surge").
      'Slice left': (move: 'slice', params: {'slice': 'left'}),
      'Slice right': (move: 'slice', params: {'slice': 'right'}),
      // 13. turn_alone (TCB "Turn alone" id 25; "Ones turn alone" id 2).
      'Turn alone': (move: 'turn_alone', params: {}),
      'Ones turn alone': (move: 'turn_alone', params: {'who': 'ones'}),
      // 14. poussette (TCB "Partner poussette clockwise 1/2" — id 488
      //     "Rough Ride").
      'Partner poussette clockwise 1/2': (
        move: 'poussette',
        params: {
          'who': 'partners',
          'direction': 'clockwise',
          'fraction': 'half',
        },
      ),
      // 15. california_twirl (TCB "Partner California twirl" — id 11
      //     "Hocus Pocus").
      'Partner California twirl': (
        move: 'california_twirl',
        params: {'who': 'partners'},
      ),
      // 16. star_promenade (TCB "Partner star promenade 1/2" — id 30
      //     "Mad Gypsy"). Must beat the bare _star/_promenade recognizers.
      'Partner star promenade 1/2': (
        move: 'star_promenade',
        params: {'who': 'partners', 'travel': 0.5},
      ),
      // 17. square_through (TCB "Square through 3" — id 322 "Whim's Gym").
      'Square through 3': (move: 'square_through', params: {'places': 3}),
      'Square through 4': (move: 'square_through', params: {'places': 4}),
      // 18. pull_by dancer form → pull_by (TCB "Men pull by left"
      //     id 481 "Hard Cider Boys"; "Partner pull by left" id 467).
      'Men pull by left': (
        move: 'pull_by',
        params: {'who': 'role1s', 'hand': 'left'},
      ),
      'Partner pull by left': (
        move: 'pull_by',
        params: {'who': 'partners', 'hand': 'left'},
      ),
      'Neighbor pull by right': (
        move: 'pull_by',
        params: {'who': 'neighbors', 'hand': 'right'},
      ),
      // 19. slide → slide_along_set (TCB "Slide left/right (past N)" — the
      //     Becket slide; the "(past …)" annotation is stripped). Same move as
      //     "Shift left/right".
      'Slide right (past N)': (
        move: 'slide_along_set',
        params: {'slide': 'right'},
      ),
      'Slide left (past P)': (
        move: 'slide_along_set',
        params: {'slide': 'left'},
      ),
      // 20. contra_corners (TCB "Ones/Twos turn contra corners", 16 beats).
      'Ones turn contra corners': (
        move: 'contra_corners',
        params: {'who': 'ones'},
      ),
      'Twos turn contra corners': (
        move: 'contra_corners',
        params: {'who': 'twos'},
      ),
      // 21. give_and_take (TCB "Men give-and-take partner/neighbor",
      //     hyphenated). Leading role = giver (`who`), trailing relationship =
      //     target (`whom`); both stated in-text.
      'Men give-and-take partner': (
        move: 'give_and_take',
        params: {'who': 'role1s', 'whom': 'partners'},
      ),
      'Men give-and-take neighbor': (
        move: 'give_and_take',
        params: {'who': 'role1s', 'whom': 'neighbors'},
      ),
      // Space-separated spelling is accepted too, with the role2 giver.
      'Women give and take neighbor': (
        move: 'give_and_take',
        params: {'who': 'role2s', 'whom': 'neighbors'},
      ),
      // 22. P-prefix partner-series shorthand (taxonomy v24, issue #732).
      // TCB writes "Pn partner <verb>" — the Pn code identifies the dancer set
      // and the trailing "partner" qualifier is dropped (mirrors "N2 neighbor").
      // Falsify these tests by removing the corresponding p→token entry from
      // dancerWords (taxonomy/dance_vocabulary.dart).
      'P1 partner swing': (move: 'swing', params: {'who': 'partners'}),
      'P0 partner swing': (move: 'swing', params: {'who': 'prevPartners'}),
      'P2 partner swing': (move: 'swing', params: {'who': 'nextPartners'}),
      'P3 partner swing': (move: 'swing', params: {'who': 'thirdPartners'}),
      'P4 partner swing': (move: 'swing', params: {'who': 'fourthPartners'}),
      'P5 partner swing': (move: 'swing', params: {'who': 'fifthPartners'}),
    };

    cases.forEach((line, expected) {
      test('"$line" → ${expected.move}', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, expected.move, reason: line);
        expected.params.forEach((k, v) {
          expect(f.params[k], v, reason: '$line param $k');
        });
      });
    });

    // 9. chain "to neighbor/partner" → structured chain + Figure NOTE (TCB
    //    writes "Ladies chain to neighbor/partner" exclusively).
    test('"Ladies chain to neighbor" structures + preserves note', () {
      final f = _parseLine('Ladies chain to neighbor');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'chain');
      expect(f.params['who'], 'role2s');
      expect(f.note, 'to neighbor');
    });

    test('"Ladies chain to partner" preserves the partner note', () {
      final f = _parseLine('Ladies chain to partner');
      expect(f!.move, 'chain');
      expect(f.note, 'to partner');
    });

    group('chain hand — the "do a" construction (#976)', () {
      test('"Men do a right-hand ladies chain to partner" structures with '
          'who=role1s, hand=right, and the note', () {
        // Guards the "do a" branch: reverting it leaves "do", "a",
        // "right-hand", "role2s" (the idiom role word), "chain" as leftover
        // tokens after the plain-chain consumption fails, so the whole line
        // falls through to custom.
        final f = _parseLine('Men do a right-hand ladies chain to partner');
        expect(f!.isCustom, isFalse);
        expect(f.move, 'chain');
        expect(f.params['who'], 'role1s');
        expect(f.params['hand'], 'right');
        expect(f.note, 'to partner');
      });

      test('actor "Women" (role2s) with a non-contradicting stated hand: '
          '"Women do a left-hand gents chain"', () {
        // The actor is "Women" (role2s); the idiom role word here is
        // "gents" (role1s, implied side "left"), which happens to agree
        // with the stated hand. who=role2s comes from the ACTOR, not the
        // idiom word.
        final f = _parseLine('Women do a left-hand gents chain');
        expect(f!.isCustom, isFalse);
        expect(f.move, 'chain');
        expect(f.params['who'], 'role2s');
        expect(f.params['hand'], 'left');
      });

      test('a stated hand that CONTRADICTS the ACTOR\'s own implied side '
          'still wins: "Women do a left-hand ladies chain" (real corpus '
          'line, #976 §2.4)', () {
        // Guards against making the actor's role-implied side win over the
        // stated hand (the mutation the plan calls out): the actor "Women"
        // is role2s, whose implied side is "right" — but the stated
        // "left-hand" must survive unchanged, exactly as this real TCB
        // corpus line requires.
        final f = _parseLine('Women do a left-hand ladies chain');
        expect(f!.isCustom, isFalse);
        expect(f.move, 'chain');
        expect(f.params['who'], 'role2s');
        expect(f.params['hand'], 'left');
      });

      test('"ones do a right-hand ladies chain" stays custom (who domain '
          'guard)', () {
        // Guards the role1s/role2s domain check at the end of _chain:
        // "ones" is a valid actor elsewhere but outside chain's who domain,
        // so dropping this guard would let it structure with a coerced who.
        final f = _parseLine('ones do a right-hand ladies chain');
        expect(f!.isCustom, isTrue);
      });
    });

    test('a bare role-less "chain" line (default subject) gets no '
        'stored hand — the taxonomy default fills it at read time', () {
      // Guards #976 §6.1.3: populating `hand` from effectiveParams['who']
      // (the taxonomy default) instead of a role token actually read from
      // the source would be fabrication. The bare word "chain" names no
      // role at all, so this exercises a genuinely role-less line.
      final f = _parseLine('chain');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'chain');
      expect(f.params.containsKey('who'), isFalse);
      expect(f.params.containsKey('hand'), isFalse);
    });

    // 2. The custom fallback keeps the original parenthetical annotation
    //    (stripping is for RECOGNITION only, so nothing is lost).
    test('unrecognized line keeps its parenthetical annotation in custom '
        'text', () {
      final f = _parseLine('hey for four (from the top)');
      expect(f!.isCustom, isTrue);
      expect(_text(f), 'hey for four (from the top)');
    });

    // Tier A: a direction-only pull-by (no named dancer) → pull_by.
    // No such form was found in the scanned TCB sample — every attested TCB
    // pull-by names a dancer (→ pull_by) — so this synthetic line just
    // guards the defensive direction branch of the _pullBy recognizer.
    test('"Pull by across" (no dancer) → pull_by', () {
      final f = _parseLine('Pull by across');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'pull_by');
      expect(f.params['where'], 'across');
    });

    test('"Men pull by left across" → unified pull_by', () {
      final f = _parseLine('Men pull by left across');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'pull_by');
      expect(f.params, {'who': 'role1s', 'hand': 'left', 'where': 'across'});
    });

    // give_and_take's giver domain is role1s/role2s. A give-and-take with no
    // leading role would misread its target as the giver, so it falls back to
    // custom rather than fabricating a giver.
    test('"give-and-take partner" (no leading role) → custom', () {
      final f = _parseLine('give-and-take partner');
      expect(f!.isCustom, isTrue);
    });

    // A give-and-take whose leading dancer is outside role1s/role2s is rejected
    // rather than silently coerced to the default giver.
    test('"Neighbor give-and-take partner" (bad giver domain) → custom', () {
      final f = _parseLine('Neighbor give-and-take partner');
      expect(f!.isCustom, isTrue);
    });

    // The giver must LEAD: an unattested order where the role appears after the
    // move ("give-and-take men partner") is not structured.
    test('"give-and-take men partner" (giver not leading) → custom', () {
      final f = _parseLine('give-and-take men partner');
      expect(f!.isCustom, isTrue);
    });

    // give-and-take requires a stated target; a bare giver + move is rejected.
    test('"Men give-and-take" (no target) → custom', () {
      final f = _parseLine('Men give-and-take');
      expect(f!.isCustom, isTrue);
    });

    // contra_corners requires the turning couple to LEAD: a trailing dancer set
    // ("turn contra corners ones") is an unattested order → custom.
    test('"turn contra corners ones" (couple not leading) → custom', () {
      final f = _parseLine('turn contra corners ones');
      expect(f!.isCustom, isTrue);
    });

    // contra_corners requires the identifying "turn" keyword.
    test('"Ones contra corners" (no "turn") → custom', () {
      final f = _parseLine('Ones contra corners');
      expect(f!.isCustom, isTrue);
    });
  });

  group('parseFigureLines — compound `;` split', () {
    test('a line with no top-level `;` yields the single figure unchanged', () {
      final fs = _parseLines('Neighbor swing', beats: 16);
      expect(fs, hasLength(1));
      expect(fs.single.move, 'swing');
      expect(fs.single.params['beats'], 16);
    });

    test('an empty line yields an empty list (nothing to store)', () {
      expect(_parseLines('   '), isEmpty);
    });

    test('both clauses structure → one figure each, in order', () {
      final fs = _parseLines('Pass through across (PR); turn alone', beats: 4);
      expect(fs.map((f) => f.move), ['pass_through', 'turn_alone']);
      expect(fs.every((f) => !f.isCustom), isTrue);
    });

    test('the source total beats ride on the FIRST clause; the rest are '
        'beats-absent, so the cumulative total is preserved (no drift)', () {
      final fs = _parseLines('Circle left 3/4; turn alone', beats: 8);
      expect(fs, hasLength(2));
      expect(fs[0].beats, 8);
      expect(fs[1].beats, 0);
      final total = fs.fold<int>(0, (a, f) => a + f.beats);
      expect(total, 8, reason: 'cumulative beats must equal the source total');
    });

    test('all-or-nothing: a clause that cannot structure keeps the WHOLE line '
        'as a single custom figure with the full text + source beats', () {
      final fs = _parseLines('Star right 3/4; form new wave', beats: 8);
      expect(fs, hasLength(1));
      final only = fs.single;
      expect(only.isCustom, isTrue);
      expect(only.beats, 8);
      // Lossless: both clauses survive verbatim in the custom text.
      expect(only.params['text'], contains('Star right 3/4'));
      expect(only.params['text'], contains('form new wave'));
    });

    test(
      'a note-eligible facing second clause becomes a NOTE on the first '
      "figure — the line's move survives instead of collapsing to custom",
      () {
        final fs = _parseLines('Partner swing; face N3', beats: 8);
        expect(fs, hasLength(1));
        final only = fs.single;
        expect(only.isCustom, isFalse);
        expect(only.move, 'swing');
        // Lossless: the clause the recognizer could not structure survives
        // verbatim as prose, and the line's beats are unchanged.
        expect(only.note, 'face N3');
        expect(only.beats, 8);
      },
    );

    test('a second clause OUTSIDE the note allowlist still collapses the whole '
        'line to custom', () {
      for (final line in [
        'Partner swing; fall back',
        'Partner swing; bend the line',
        // `return to place` is allowlisted as an EXACT phrase, so its
        // neighbouring wordings are not swept in (dance 16834).
        'Partner swing (in center); finish indecent',
      ]) {
        final fs = _parseLines(line, beats: 8);
        expect(fs, hasLength(1), reason: line);
        expect(fs.single.isCustom, isTrue, reason: line);
        expect(fs.single.beats, 8, reason: line);
      }
    });

    test('a LEADING clause never note-ifies: there is no preceding figure to '
        'carry it, so the whole line stays custom', () {
      // #733 changed this test's EXAMPLE, not its rule: the former example
      // (`Walk forward; form long wave in center`) is now absorbed into
      // `form_a_long_wave`, so its leading clause no longer fails. This line
      // is the same shape and still fails at the leading clause — a qualified
      // walk forward is no clause #733 folds — while its trailing clause still
      // structures.
      final fs = _parseLines(
        'Walk forward one step; form wave of four with N2',
        beats: 4,
      );
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.beats, 4);
    });

    test('a top-level `||` (simultaneity) fans into a `meanwhile` container '
        '(#591/#572), never a whole-custom line', () {
      final fs = _parseLines('Balance the ring || California twirl', beats: 8);
      expect(fs, hasLength(1));
      final container = fs.single;
      expect(container.isCustom, isFalse);
      expect(container.isMeanwhile, isTrue);
      expect(container.subFigures.map((f) => f.move), [
        'balance_the_ring',
        'california_twirl',
      ]);
      expect(container.subFigures.every((f) => !f.isCustom), isTrue);
      // Shared beats ride on the container (byte-identical cumulative total
      // to the pre-#591 whole-custom line); sides are beats-absent.
      expect(container.params['beats'], 8);
      expect(
        container.subFigures.every((f) => !f.params.containsKey('beats')),
        isTrue,
      );
    });

    test('a `;` inside a parenthetical annotation does not split the line '
        '(hey pass lists are opaque)', () {
      final fs = _parseLines('Hey for four (PR;WL;NR;ML)', beats: 16);
      expect(fs, hasLength(1));
      // Whether it structures as a hey or stays custom, it is never split on
      // the annotation-internal `;`.
      expect(fs.single.params['beats'], 16);
    });

    test(
      'every clause is accounted for — a 3-clause line that fully structures '
      'emits exactly one figure per clause, in order (no clause dropped)',
      () {
        final fs = _parseLines(
          'Circle left 3/4; pass through across; turn alone',
          beats: 8,
        );
        expect(fs.map((f) => f.move), ['circle', 'pass_through', 'turn_alone']);
        expect(fs.every((f) => !f.isCustom), isTrue);
      },
    );

    test('a malformed empty clause (`A;;B`) is NOT silently dropped — the line '
        'declines to split and stays custom with full text preserved', () {
      final fs = _parseLines('Circle left 3/4;; turn alone', beats: 8);
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.beats, 8);
      // Both would-be clauses survive verbatim in the custom text (nothing lost
      // to the degenerate separator).
      expect(fs.single.params['text'], contains('Circle left 3/4'));
      expect(fs.single.params['text'], contains('turn alone'));
    });

    test('a whitespace-only middle clause (`A; ;B`) is likewise not dropped — '
        'the line stays custom with full text preserved', () {
      final fs = _parseLines('Circle left 3/4; ; turn alone', beats: 8);
      expect(fs, hasLength(1));
      expect(fs.single.isCustom, isTrue);
      expect(fs.single.beats, 8);
      expect(fs.single.params['text'], contains('Circle left 3/4'));
      expect(fs.single.params['text'], contains('turn alone'));
    });

    test('a lone trailing `;` is not a compound — the whole line structures as '
        'a single figure', () {
      final fs = _parseLines('Neighbor swing;', beats: 16);
      expect(fs, hasLength(1));
      expect(fs.single.move, 'swing');
      expect(fs.single.beats, 16);
    });

    test('Option A invariant: cumulative beats and deriveSections labels are '
        'IDENTICAL before vs after the split, and a beats=0 structured clause '
        'is accepted downstream', () {
      // A 64-beat dance whose second line is the compound. "before" carries the
      // compound as one custom figure (beats 8); "after" splits it.
      final head = _parseLine('Neighbor swing', beats: 16)!; // A1 @ 0
      final tailA = _parseLine('Partner swing', beats: 16)!; // @ 24
      final tailB = _parseLine('Neighbor allemande right 1', beats: 24)!;

      final before = <Figure>[
        head,
        customFigure('Circle left 3/4; turn alone', beats: 8),
        tailA,
        tailB,
      ];
      final after = <Figure>[
        head,
        ..._parseLines('Circle left 3/4; turn alone', beats: 8),
        tailA,
        tailB,
      ];

      // The split emits a structured clause with beats == 0 (Option A).
      expect(after.any((f) => !f.isCustom && f.beats == 0), isTrue);

      final beforeIssues = <ValidationIssue>[];
      final afterIssues = <ValidationIssue>[];
      final beforeSections = deriveSections(
        before,
        PhraseStructure.standard,
        issues: beforeIssues,
      );
      final afterSections = deriveSections(
        after,
        PhraseStructure.standard,
        issues: afterIssues,
      );

      int total(List<Figure> fs) => fs.fold(0, (a, f) => a + f.beats);
      // Cumulative total is byte-identical and still reconciles to 64.
      expect(total(after), total(before));
      expect(total(after), 64);
      // No underflow/overflow warning either way (a beats=0 clause is fine).
      expect(beforeIssues, isEmpty);
      expect(afterIssues, isEmpty);

      // The shared trailing figures land on the SAME startBeat + label; the
      // split neither shifts nor relabels anything downstream.
      SectionedFigure sfFor(List<SectionedFigure> s, String move) =>
          s.firstWhere((e) => e.figure.move == move);
      final beforeTail = beforeSections.last;
      final afterTail = afterSections.last;
      expect(afterTail.startBeat, beforeTail.startBeat);
      expect(afterTail.label, beforeTail.label);
      // The A2 clause figures sit inside the same section as the custom
      // compound did (startBeat 16 → A2).
      expect(sfFor(afterSections, 'circle').label, 'A2');
    });

    test('meanwhile invariant: a `||` container counts its shared beats ONCE '
        'through deriveSections, byte-identical to the pre-#591 whole-custom '
        'total (#591/#572)', () {
      // A 64-beat dance whose second line is a `||` simultaneity. "before"
      // carries it as one custom figure (beats 8, exactly like an old
      // import-gap custom); "after" fans it into a meanwhile container.
      final head = _parseLine('Neighbor swing', beats: 16)!; // A1 @ 0
      final tailA = _parseLine('Partner swing', beats: 16)!; // @ 24
      final tailB = _parseLine('Neighbor allemande right 1', beats: 24)!;

      final before = <Figure>[
        head,
        customFigure('Balance the ring || California twirl', beats: 8),
        tailA,
        tailB,
      ];
      final after = <Figure>[
        head,
        ..._parseLines('Balance the ring || California twirl', beats: 8),
        tailA,
        tailB,
      ];

      // The fan-out still emits exactly ONE figure for the whole `||`
      // line: the meanwhile container, carrying the full 8 beats — never
      // one figure per side.
      expect(after.length, before.length);
      final container = after[1];
      expect(container.isMeanwhile, isTrue);
      expect(container.beats, 8);

      final beforeIssues = <ValidationIssue>[];
      final afterIssues = <ValidationIssue>[];
      final beforeSections = deriveSections(
        before,
        PhraseStructure.standard,
        issues: beforeIssues,
      );
      final afterSections = deriveSections(
        after,
        PhraseStructure.standard,
        issues: afterIssues,
      );

      int total(List<Figure> fs) => fs.fold(0, (a, f) => a + f.beats);
      // Cumulative total is byte-identical and still reconciles to 64 —
      // the container is counted once, not per-side.
      expect(total(after), total(before));
      expect(total(after), 64);
      expect(beforeIssues, isEmpty);
      expect(afterIssues, isEmpty);

      // The shared trailing figures land on the SAME startBeat + label —
      // the fan-out neither shifts nor relabels anything downstream.
      final beforeTail = beforeSections.last;
      final afterTail = afterSections.last;
      expect(afterTail.startBeat, beforeTail.startBeat);
      expect(afterTail.label, beforeTail.label);
      // The container itself sits at the same section/startBeat the whole
      // custom line did.
      final beforeContainerSf = beforeSections[1];
      final afterContainerSf = afterSections[1];
      expect(afterContainerSf.startBeat, beforeContainerSf.startBeat);
      expect(afterContainerSf.label, beforeContainerSf.label);
    });
  });

  group('parseFigureLine — compound fraction places (integer-landing only)', () {
    // TCB writes circle/star turn amounts as "N & 1/4|1/2|3/4" (`&`→"and" in
    // `_normalize`). `places` is an integer quarter-count (a full turn is 4), so
    // the amount maps to N*4 + fractionPlaces — pure arithmetic on the existing
    // integer model. A line is structured ONLY when the amount lands on a whole
    // place in 1..10; eighth-turns and over-range amounts stay custom (the place
    // count is never rounded or clamped).
    final structured = <String, ({String move, Map<String, Object?> params})>{
      // 1 & 1/4 = 5 places (TCB "Star right 1 & 1/4 [with N2]"; bracket
      // stripped for recognition).
      'Star right 1 & 1/4 [with N2]': (
        move: 'star',
        params: {'hand': 'right', 'places': 5},
      ),
      'Star left 1 & 1/4': (
        move: 'star',
        params: {'hand': 'left', 'places': 5},
      ),
      // The un-abbreviated "and" spelling structures identically.
      'Circle left 1 and 1/4': (
        move: 'circle',
        params: {'direction': 'left', 'places': 5},
      ),
      // 1 & 1/2 = 6 places.
      'Circle left 1 & 1/2': (
        move: 'circle',
        params: {'direction': 'left', 'places': 6},
      ),
      // 1 & 3/4 = 7 places.
      'Star right 1 & 3/4': (
        move: 'star',
        params: {'hand': 'right', 'places': 7},
      ),
      // 2 & 1/2 = 10 places — the top of the representable range.
      'Circle left 2 & 1/2': (
        move: 'circle',
        params: {'direction': 'left', 'places': 10},
      ),
    };

    structured.forEach((line, expected) {
      test(
        '"$line" → ${expected.move} places=${expected.params['places']}',
        () {
          final f = _parseLine(line);
          expect(f, isNotNull, reason: line);
          expect(f!.isCustom, isFalse, reason: line);
          expect(f.move, expected.move, reason: line);
          expected.params.forEach((k, v) {
            expect(f.params[k], v, reason: '$line param $k');
          });
        },
      );
    });

    // An eighth-turn ("1 & 1/8") has no integer place of its own. Maintainer
    // ruling: round it to the nearest quarter place (ties half up: 1 & 1/8 →
    // 1 & 1/4 = 5 places), keeping the source amount as the note so the figure
    // never silently claims the rounded count.
    test('"Star left 1 & 1/8" (eighth-turn) rounds to 5 places', () {
      final f = _parseLine('Star left 1 & 1/8');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'star');
      expect(f.params['places'], 5);
      expect(f.note, '1 & 1/8');
    });

    // A bare eighth fraction likewise rounds (5/8 → 3/4 = 3 places).
    test('"Star right 5/8" (eighth-turn) rounds to 3 places', () {
      final f = _parseLine('Star right 5/8');
      expect(f!.isCustom, isFalse);
      expect(f.params['places'], 3);
      expect(f.note, '5/8');
    });

    // 3 & 1/2 = 14 places, past the 1..10 range: the amount is left unconsumed
    // (never clamped to 10) so the line stays custom.
    test('"Circle left 3 & 1/2" (over-range) → custom', () {
      final f = _parseLine('Circle left 3 & 1/2');
      expect(f!.isCustom, isTrue);
    });

    // Regression: a bare quarter fraction still maps to a single place.
    test('"Circle left 3/4" (single fraction) → 3 places', () {
      final f = _parseLine('Circle left 3/4');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'circle');
      expect(f.params['places'], 3);
    });

    // Regression: the allemande/do-si-do turn amount is a `turn` (double), not
    // a `places` — the compound-places path must not bleed into it.
    test('"Neighbor allemande left 1 & 1/2" stays a turn, no places', () {
      final f = _parseLine('Neighbor allemande left 1 & 1/2');
      expect(f!.isCustom, isFalse);
      expect(f.move, 'allemande');
      expect(f.params['travel'], 1.5);
      expect(f.params.containsKey('places'), isFalse);
    });
  });

  group('parseFigureLine — two-and-a-half turns', () {
    // 2.5 is the top of the rotation domain and the fractional spelling is the
    // natural one for it; the compound branch used to fire only for a leading
    // "1", so every "2 1/2" declined to custom while "2.5" structured.
    for (final line in [
      'Neighbor allemande left 2 1/2',
      'Neighbors allemande left 2 1/2',
      'Neighbor allemande left 2 & 1/2',
      'Neighbor allemande left 2½',
    ]) {
      test('"$line" structures as a 2.5 turn', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, 'allemande', reason: line);
        expect(f.params['travel'], 2.5, reason: line);
      });
    }

    // 2¼ is inside the rotation domain (quarter steps up to 2.5), and callers
    // do write it (10 full-permission Caller's Box lines). It used to be
    // declined as "not a rotation a caller writes"; once `2 & 1/8` rounds to
    // 2.25 (non-quarter rounding), declining the exact spelling of the same
    // amount would be incoherent, so it structures too.
    for (final line in [
      'Neighbor allemande left 2 1/4',
      'Neighbor allemande left 2 & 1/4',
    ]) {
      test('"$line" structures as a 2.25 turn', () {
        final f = _parseLine(line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.params['travel'], 2.25, reason: line);
        expect(f.note, isNull, reason: line); // exact: nothing was rounded
      });
    }

    // 2¾ is beyond the 2.5 rotation cap, and so is 2⅞ once rounded to 3:
    // honest custom, not a half-read "2".
    for (final line in [
      'Neighbor allemande left 2 3/4',
      'Neighbor allemande left 2 & 3/4',
      'Neighbor allemande left 2 & 7/8',
    ]) {
      test('"$line" stays custom (outside the rotation vocabulary)', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isTrue, reason: line);
      });
    }
  });

  // Every wording of a two-hand turn unifies onto `two_hand_turn`: hyphen or
  // space, subject before or after the move. TCB's usual spelling is the
  // hyphenated one, which used to fall to custom.
  group('parseFigureLine — two-hand turn wordings', () {
    for (final (line, who, travel, note) in <(String, String, double?, String?)>[
      ('Partner two hand turn', 'partners', null, null),
      ('Partner two-hand turn', 'partners', null, null),
      ('Two-hand turn partner', 'partners', null, null),
      ('Two hand turn partner', 'partners', null, null),
      ('Neighbor two-hand turn 1 & 1/2', 'neighbors', 1.5, null),
      ('N2 neighbor two-hand turn 1 & 1/2', 'nextNeighbors', 1.5, null),
      ('Ones two-hand turn 1/2', 'ones', 0.5, null),
      // No direction param: the spin words survive, verbatim, as the note.
      ('Neighbor two-hand turn cw', 'neighbors', null, 'cw'),
      ('Partner two-hand turn ccw', 'partners', null, 'ccw'),
      ('Neighbor two-hand turn clockwise 2', 'neighbors', 2.0, 'clockwise'),
      (
        'Partner two-hand turn counter clockwise 1',
        'partners',
        1.0,
        'counter clockwise',
      ),
      ('Partner two-hand turn reverse', 'partners', null, 'reverse'),
      // A trailing facing statement is kept as the note `; face …` gets.
      (
        'Two-hand turn partner and face across',
        'partners',
        null,
        'face across',
      ),
      // An annotation combines with the direction note rather than replacing it.
      (
        'Partner two-hand turn clockwise 1 (in center)',
        'partners',
        1.0,
        'clockwise; in center',
      ),
    ]) {
      test('"$line" → two_hand_turn', () {
        final f = _parseLine(line);
        expect(f, isNotNull, reason: line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, 'two_hand_turn', reason: line);
        expect(f.params['who'], who, reason: line);
        expect(f.params['travel'], travel, reason: line);
        expect(f.note, note, reason: line);
        expect(f.assumedSubject, isFalse, reason: line);
      });
    }

    test('a facing target never becomes the subject', () {
      final f = _parseLine('Two-hand turn and face partner')!;
      expect(f.move, 'two_hand_turn');
      expect(f.note, 'face partner');
      // `who` is the move's default, flagged as assumed — not read from the
      // facing target.
      expect(f.assumedSubject, isTrue);
    });

    // A subject outside the dancer vocabulary is not guessed, and a bare
    // `and face` names nothing to face: both stay custom with their text.
    for (final line in [
      'Two-hand turn next individual 1 & 1/2',
      'Partner two-hand turn and face',
      'Partner two-hand turn widdershins',
    ]) {
      test('"$line" stays custom', () {
        final f = _parseLine(line)!;
        expect(f.isCustom, isTrue, reason: line);
        expect(f.params['text'], line, reason: line);
      });
    }
  });

  // `<pair> arch, <other pair> dive` → `arch_and_dive`, whose `who` is the
  // ARCHING pair (the ContraDB reading the move was ported from).
  group('parseFigureLine — arch and dive', () {
    for (final (line, who, note) in <(String, String, String?)>[
      ('Twos arch, ones dive', 'twos', null),
      ('Ones arch, twos dive', 'ones', null),
      ('Ones arch, twos dive (all backwards)', 'ones', 'all backwards'),
      ('Twos arch, ones dive [with N1]', 'twos', 'with N1'),
    ]) {
      test('"$line" → arch_and_dive who=$who', () {
        final f = _parseLine(line, beats: 4)!;
        expect(f.isCustom, isFalse, reason: line);
        expect(f.move, 'arch_and_dive', reason: line);
        expect(f.params['who'], who, reason: line);
        expect(f.note, note, reason: line);
        expect(f.beats, 4, reason: line);
        expect(f.assumedSubject, isFalse, reason: line);
      });
    }

    test('a `;` compound of two arch-and-dives splits into both', () {
      final fs = _parseLines(
        'Twos arch, ones dive; ones arch, twos dive',
        beats: 8,
      );
      expect(fs.map((f) => f.move), ['arch_and_dive', 'arch_and_dive']);
      expect(fs.map((f) => f.params['who']), ['twos', 'ones']);
    });

    // The move has no slot for the divers, so any others are the note (the
    // maintainer, 25 December 2026). Dances 10804, 17495, 2096, 3550 and 11815.
    for (final (line, who, note) in <(String, String, String?)>[
      ('Ones arch, threes dive', 'ones', 'threes dive'),
      ('Threes arch, fours dive', 'threes', 'fours dive'),
      ('Centers arch, ends dive', 'centers', 'ends dive'),
      ('Men arch, women dive (across the set)', 'role1s', 'across the set'),
      ('Women arch, men dive (women backwards)', 'role2s', 'role2s backwards'),
    ]) {
      test('"$line" → arch_and_dive who=$who, note "$note"', () {
        final f = _parseLine(line, beats: 4)!;
        expect(f.move, 'arch_and_dive');
        expect(f.params, {'who': who, 'beats': 4});
        expect(f.note, note);
      });
    }

    // A dive by one dancer, or one that says more than the move does, stays
    // custom (dances 61, 4367, 3956 and 14466).
    for (final line in [
      'Ones arch, man two dive',
      'Twos arch, ones dive and cross over',
      'Ones arch, man two dive to progressed place',
      'Ones and centers arch, twos dive',
      'Ones arch, woman two dive',
      'Ones arch, ones dive',
      'Keeping hands joined, twos arch, ones dive',
      'Twos arch',
    ]) {
      test('"$line" stays custom', () {
        final f = _parseLine(line)!;
        expect(f.isCustom, isTrue, reason: line);
      });
    }
  });

  group('parseFigureLine — non-quarter amounts round to the nearest quarter', () {
    // Maintainer ruling: a non-quarter rotation (⅓ ⅔ ⅛ ⅜ ⅝ ⅞) rounds to the
    // nearest quarter instead of declining the line to custom. Ties (every
    // eighth) round half up. The source amount survives as the note, so a
    // figure never silently claims 1¾ where the source said 1⅔.
    final rotations = <String, ({double travel, String note})>{
      'Ones allemande right 1 & 2/3': (travel: 1.75, note: '1 & 2/3'),
      'N2 neighbor allemande right 1 & 2/3': (travel: 1.75, note: '1 & 2/3'),
      'role2s allemande left 2/3': (travel: 0.75, note: '2/3'),
      'role2s allemande left 1/3': (travel: 0.25, note: '1/3'),
      'Ones allemande right 1 & 5/8': (travel: 1.75, note: '1 & 5/8'),
      'Neighbor allemande left 1/8': (travel: 0.25, note: '1/8'),
      'Neighbor allemande left 3/8': (travel: 0.5, note: '3/8'),
      'Neighbor allemande left 7/8': (travel: 1.0, note: '7/8'),
      'Neighbor allemande left 2 & 1/8': (travel: 2.25, note: '2 & 1/8'),
      'Neighbor allemande left 2 3/8': (travel: 2.5, note: '2 3/8'),
      'Partner do si do 1 & 1/3': (travel: 1.25, note: '1 & 1/3'),
      'Neighbor allemande left 9/16': (travel: 0.5, note: '9/16'),
    };
    rotations.forEach((line, expected) {
      test('"$line" → travel ${expected.travel}, note "${expected.note}"', () {
        final f = _parseLine(line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.params['travel'], expected.travel, reason: line);
        expect(f.note, expected.note, reason: line);
      });
    });

    final places = <String, ({String move, int places, String note})>{
      'Star left 7/8': (move: 'star', places: 4, note: '7/8'),
      'Circle left 3/8': (move: 'circle', places: 2, note: '3/8'),
      'Circle left 2/3': (move: 'circle', places: 3, note: '2/3'),
      'Hands-across star right 1 & 1/3': (
        move: 'star',
        places: 5,
        note: '1 & 1/3',
      ),
      'Star right 1 & 7/8': (move: 'star', places: 8, note: '1 & 7/8'),
      // Below an eighth still rounds UP: a stated nonzero amount never becomes 0.
      'Circle left 1/16': (move: 'circle', places: 1, note: '1/16'),
    };
    places.forEach((line, expected) {
      test('"$line" → ${expected.places} places, note "${expected.note}"', () {
        final f = _parseLine(line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, expected.move, reason: line);
        expect(f.params['places'], expected.places, reason: line);
        expect(f.note, expected.note, reason: line);
      });
    });

    // The rounded amount and an annotation both survive, the amount first.
    test('a rounded amount joins a bracket annotation in the note', () {
      final f = _parseLine('Star left 1 & 1/8 [with N2]');
      expect(f!.isCustom, isFalse);
      expect(f.params['places'], 5);
      expect(f.note, '1 & 1/8; with N2');
    });

    // Rounding can push a compound past the 1..10 places range: still custom.
    test('"Circle left 2 & 7/8" (rounds past 10 places) → custom', () {
      expect(_parseLine('Circle left 2 & 7/8')!.isCustom, isTrue);
    });

    // An improper or unbounded fraction is not an amount to round.
    for (final line in ['Circle left 5/3', 'Neighbor allemande left 1/32']) {
      test('"$line" stays custom', () {
        expect(_parseLine(line)!.isCustom, isTrue, reason: line);
      });
    }

    // The canonical (ContraDB-aligned) front-end shares the decoder, so it
    // rounds the same way.
    test('the canonical front-end rounds through the same decoder', () {
      final f = parseFigureLine('allemande right 1 & 2/3');
      expect(f!.isCustom, isFalse);
      expect(f.params['travel'], 1.75);
      expect(f.note, '1 & 2/3');
    });
  });

  group('roundFractionToQuarters', () {
    test('rounds to the nearest quarter, ties half up, never to zero', () {
      final cases = <(int, int), int>{
        (1, 8): 1, // tie → up
        (3, 8): 2, // tie → up
        (5, 8): 3, // tie → up
        (7, 8): 4, // tie → up
        (1, 3): 1,
        (2, 3): 3,
        (1, 6): 1,
        (5, 6): 3,
        (9, 16): 2,
        (1, 16): 1, // would round to 0: floored at one quarter
      };
      cases.forEach((fraction, quarters) {
        expect(
          roundFractionToQuarters(fraction.$1, fraction.$2),
          quarters,
          reason: '${fraction.$1}/${fraction.$2}',
        );
      });
    });

    test(
      'declines exact quarters, improper fractions and large denominators',
      () {
        for (final (n, d) in [
          (1, 4),
          (2, 4),
          (3, 4),
          (2, 8),
          (5, 3),
          (3, 3),
          (1, 32),
          (0, 8),
        ]) {
          expect(roundFractionToQuarters(n, d), isNull, reason: '$n/$d');
        }
      },
    );
  });

  group('star — hand-prefixed spellings (#1908)', () {
    // "Left-hand star" is the glossary's own wording (contra_figure_
    // definitions.dart) and how Caller's Companion users write the move. The
    // hyphenated form is one token after `_normalize`, and the spaced form
    // leaves `hand` over, so both used to decline to custom.
    final cases = <String, Map<String, Object?>>{
      'Left-hand star': {'hand': 'left'},
      'Right-hand star': {'hand': 'right'},
      'Left hand star': {'hand': 'left'},
      'Right hand star': {'hand': 'right'},
      'Left-hand star 1': {'hand': 'left', 'places': 4},
      'Right-hand star once': {'hand': 'right', 'places': 4},
      'Left-hand star 3/4': {'hand': 'left', 'places': 3},
      'Left hand star 1': {'hand': 'left', 'places': 4},
      'Right hand star once': {'hand': 'right', 'places': 4},
      'Right hand star 3/4': {'hand': 'right', 'places': 3},
    };
    for (final MapEntry(key: line, value: params) in cases.entries) {
      test('"$line" → star $params (TCB and canonical front-ends)', () {
        for (final f in [_parseLine(line), parseFigureLine(line)]) {
          expect(f!.move, 'star', reason: line);
          expect(f.params, params, reason: line);
          expect(f.note, isNull, reason: line);
        }
      });
    }

    // Taxonomy v41 (#3022): a star has a `who`, so a stated dancer set is
    // kept instead of making the line custom.
    test('a stated dancer set is kept as who', () {
      for (final line in [
        'Neighbors left-hand star',
        'Neighbors left hand star',
      ]) {
        final f = parseFigureLine(line);
        expect(f!.isCustom, isFalse, reason: line);
        expect(f.move, 'star', reason: line);
        expect(f.params['who'], 'neighbors', reason: line);
        expect(f.params['hand'], 'left', reason: line);
      }
    });

    test('lines the hand does not account for stay custom', () {
      for (final line in [
        // Two sides contradict each other.
        'Right-hand star left',
        'Left hand star right',
        // star_promenade carries no hand (taxonomy v26).
        'Left-hand star promenade',
      ]) {
        final f = parseFigureLine(line);
        expect(f!.isCustom, isTrue, reason: line);
        expect(_text(f), line, reason: line);
      }
    });
  });
}
