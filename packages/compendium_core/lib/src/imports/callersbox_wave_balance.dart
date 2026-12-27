import 'dart:async' show Zone, runZoned;

import '../model/figure.dart';
import '../taxonomy/param_types.dart' show ParamVocab;
import 'callersbox_figure_dialect.dart';
import 'figure_parser.dart';
import 'structured_draft.dart' show customFigure;

// The Caller's Box's balance-wave lines read where they stand: the decoder of
// a custom `Balance wave of four (…)`, `Balance long wave (…)` or `Balance
// wave of two (…)` line into the figure the taxonomy holds (#295, #2331,
// #3023). It reads one line and knows no neighbour, so the import adapter
// (`CallersBoxAdapter`, which also folds a balance into the wave beside it)
// and the typed-entry and Re-check readers ([tcbWaveBalanceFrontEnd]) share
// it, and the three cannot disagree about a line read alone.

/// Reads a balance-wave line as typed or re-checked as an import reads it
/// alone (#3023): the same decoders, over the same scrubbed text, so the three
/// surfaces give one reading. Only a line with a `(…)` annotation, the part
/// the shared grammar would otherwise keep as a note beside a balance of
/// everyone (`Balance wave of four (NR,WL)`), and only the shapes the
/// import reads without the figure before it: a wave of four, a long wave,
/// and a wave of two. The import also declines such a line straight after a
/// wave-forming figure or as a side of a meanwhile, which a line read alone
/// cannot see, so Re-check applies those two rules before it offers this
/// front end ([tcbFormsWave]). A line with no annotation (`Balance wave of four`),
/// whose reading the shared grammar leaves to custom text, is not read here
/// *(agent's call: not in the survey's T2 lines)*.
///
/// It is passed as a front end to the two typed-entry and Re-check readers,
/// not added to `tcbFigureFrontEnd` or the shared fan-out list: the import
/// adapter's folds need these lines as custom text (`_isBalanceWaveLine`), and
/// the fan-out's other consumers (CSV, Caller's Companion, export) did not ask
/// for it. The fan-out takes its reading over the shared grammar's balance of
/// everyone, whose note is the whole shape and its codes: this one has no note,
/// or a shorter one (`1CCR` for `Balance long wave (1CCR, twos face in)`).
final FigureFrontEnd tcbWaveBalanceFrontEnd = FigureFrontEnd(
  preRecognizers: [_waveBalanceLine],
  // A front end with no hooks is the whole shared grammar, which would read
  // every other line too and win ahead of the sources'; this one reads its
  // balance-wave lines and declines the rest to custom, which the fan-out
  // ignores.
  declineToCustom: _isNotWaveBalanceLine,
);

const Symbol _readsWaveBalanceKey = #tcbReadsWaveBalance;

/// Whether typed entry reads a balance-wave line through
/// [tcbWaveBalanceFrontEnd]: yes, unless the call is inside
/// [withoutWaveBalanceReading].
bool get readsWaveBalance => Zone.current[_readsWaveBalanceKey] != false;

/// Runs [body] with typed entry not reading a balance-wave line, so a caller
/// that is an import (Dance Organiser's prose, which no ruling on #3023
/// covers) keeps the reading it had.
R withoutWaveBalanceReading<R>(R Function() body) =>
    runZoned(body, zoneValues: {_readsWaveBalanceKey: false});

bool _isNotWaveBalanceLine(String scrubbed) =>
    _waveBalanceLine(scrubbed) == null;

/// The reading of [scrubbed] as a standalone balance-wave line, or `null`.
///
/// The import reads a line only when `balance` is its first word, after an
/// optional dancer prefix, and `wave` or `waves` is a word of its own
/// ([_namesBalanceWave]); the decoders alone also take `Balance-wave of four`
/// and `Balance long-wave`, which the import keeps as text, so the same gate
/// is applied here.
FigureMatch? _waveBalanceLine(String scrubbed) {
  if (!scrubbed.contains('(')) return null;
  if (!_namesBalanceWave(scrubbed)) return null;
  final line = customFigure(scrubbed.trim());
  final part = tcbBalanceWaveInPart(line);
  final read =
      tcbBalanceWaveAsFormMove(line) ??
      (part != null && part.standsAlone ? part.wave : null) ??
      tcbRoleBalanceInWaveOfTwo(line) ??
      tcbPairBalanceInWaveOfTwo(line);
  if (read == null || read.isCustom) return null;
  return FigureMatch(
    read.move,
    params: {
      for (final e in read.params.entries)
        if (e.key != 'beats') e.key: e.value,
    },
    note: read.note,
  );
}

/// Whether [text] leads with `balance` (after at most one dancer-prefix word)
/// and has `wave` or `waves` as a word, split on whitespace as the adapter's
/// own gate splits it.
bool _namesBalanceWave(String text) {
  final words = [
    for (final w
        in text.toLowerCase().replaceAll(_bracketChars, ' ').split(_blanks))
      if (w.isNotEmpty) w.replaceAll(_edgePunctuation, ''),
  ];
  final balanceAt = words.isNotEmpty && words.first == 'balance' ? 0 : 1;
  return words.length > balanceAt &&
      words[balanceAt] == 'balance' &&
      words.any((w) => w == 'wave' || w == 'waves');
}

final RegExp _bracketChars = RegExp(r'[(){}\[\]]');
final RegExp _blanks = RegExp(r'\s+');
final RegExp _edgePunctuation = RegExp(r'^[^a-z0-9]+|[^a-z0-9]+$');

/// Whether [f] is a figure that forms a wave: a structured wave move, or a
/// custom line that leads with `form` and names a wave. A balance-wave line
/// straight after one is a line the import kept as text because the forming
/// before it already states the formation, and promoting it would double it.
bool tcbFormsWave(Figure f) {
  if (!f.isCustom) return _waveFormingMoves.contains(f.move);
  final words = _customText(f).toLowerCase().split(_blanks);
  return words.isNotEmpty &&
      words.first == 'form' &&
      words.any((w) {
        final bare = w.replaceAll(_edgePunctuation, '');
        return bare == 'wave' || bare == 'waves';
      });
}

const Set<String> _waveFormingMoves = {
  'pass_the_ocean',
  'form_short_waves',
  'form_a_long_wave',
  'form_long_waves',
};

/// The text of a custom figure, trimmed, or `''`.
String _customText(Figure f) {
  final text = f.params['text'];
  return text is String ? text.trim() : '';
}

/// TCB people codes that name a ROLE/COUPLE pair — the dancers in the CENTRE
/// of a short wave (`M`/`W` roles, `1`/`2` the ones/twos). Everything ELSE in
/// [tcbPassPeople] names a pair RELATIONSHIP (the wave's sides): `N`,
/// `N0`–`N5`, `P`/`P1`, `P0`/`P2`–`P5`, `S`/`S1`/`S2`, since taxonomy v38
/// the square corners `C1`–`C3` (#1975), and since v41 `O`/`ON` and `TB`
/// (#2907), the last by the dance's formation. TCB uses one people-code
/// notation across heys, grand-right-and-lefts and wave annotations, so this
/// reuses that single lookup ([tcbPassPerson]) rather than duplicating it —
/// and a code it names no set for (`C4`+, out-of-range partner/neighbor/
/// shadow codes, phantoms, `TB` with no formation stated, …) keeps the line
/// from reading as a wave, as it does everywhere else.
const Map<String, String> tcbWaveRoleCodes = {
  'm': 'role1s',
  'w': 'role2s',
  '1': 'ones',
  '2': 'twos',
};

/// The corner pairs a wave's CENTRE can be (`1C`, `2C`): the first and the
/// second corners (maintainer, 2026-12-14, #3023). The contra corners `1CC`
/// and `2CC` are not defined, so no wave figure's field holds them. A centre only:
/// on the sides `C1`–`C3` are the square corners ([tcbPassPeople]).
const Map<String, String> _waveCornerCodes = {
  '1c': 'firstCorners',
  '2c': 'secondCorners',
};

/// The pair RELATIONSHIP a TCB people code names, or `null` when the code is
/// a role/couple pair ([tcbWaveRoleCodes]) or is not modeled at all. `SRN`
/// (the dancer of the same role as you, across the set) is read here, on a
/// wave's sides, as `sameRoles` (#3023) *(agent's call: not in
/// [tcbPassPeople], where a figure with no wave to anchor it stays custom,
/// see `_heyOnlyPassPeople`)*.
String? _wavePairFor(String code) {
  if (tcbWaveRoleCodes.containsKey(code)) return null;
  return code == 'srn' ? 'sameRoles' : tcbPassPerson(code);
}

/// The ROLE/COUPLE or CORNER pair a TCB people code names as a wave's centre,
/// or `null`.
String? _waveRoleFor(String code) =>
    tcbWaveRoleCodes[code] ?? _waveCornerCodes[code];

/// A TCB people code plus a trailing `R`/`L` hand, e.g. `NR`, `N2L`, `WL`.
/// Anchored and bounded (no unbounded repetition), per OWASP — imported text
/// is untrusted.
final RegExp _waveCode = RegExp(r'^([a-z0-9]{1,3})([rl])$');

/// A role's or couple's balance where it stands, from a match of
/// [_roleBalanceInCentreWaveRe] or [_roleBalanceInWaveOfTwoRe]: group 1 the
/// subject, group 2 the dancer of a one-hand code, group 3 its hand, group
/// 4 a two-hand code (`L;R`), which no `hand` holds and is kept, in its
/// brackets, as the note after [waveNote] (`wave of two; (L;R)`: bare, its
/// `;` would read as a note separator). The line's other fields
/// (progression, overrides) carry over. A code's dancer must be the subject's own (`1` the
/// ones, `2` the twos, `M` the role1s, `W` the role2s) or absent, or the
/// line stays custom (`null`): a hand held by other dancers is not the
/// subject's.
Figure? tcbRoleWaveBalance(Figure f, RegExpMatch m, String waveNote) {
  final who = m[1]!.toLowerCase();
  final codeDancer = m[2]?.toLowerCase();
  if (codeDancer != null &&
      codeDancer.isNotEmpty &&
      tcbWaveRoleCodes[codeDancer] != who) {
    return null;
  }
  final hand = switch (m[3]?.toLowerCase()) {
    'r' => 'right',
    'l' => 'left',
    _ => null,
  };
  final twoHands = m[4]?.replaceAll(RegExp(r'\s+'), '');
  return f.copyWith(
    move: 'balance',
    params: {
      'who': who,
      'hand': ?hand,
      'beats': ?(f.beats > 0 ? f.beats : null),
    },
    note: combineFigureNotes(
      combineFigureNotes(
        waveNote,
        twoHands == null || twoHands.isEmpty ? null : '($twoHands)',
      ),
      f.note,
    ),
  );
}

/// `Women balance wave of two`, `Ones balance wave of two (1R)`, `Men
/// balance wave of two (L;R)` on its own line: the maintainer's reading
/// (2026-12-10), "the specified dancers balance, with hand set if
/// specified". It is `balance` with the subject as `who` and the note
/// `wave of two`; a one-hand code sets `hand` ([tcbRoleWaveBalance]), and a
/// two-hand one is kept after the note. No param holds a wave of two, so
/// no fold or wave-formation promotion claims this line before here.
Figure? tcbRoleBalanceInWaveOfTwo(Figure f) {
  if (!f.isCustom) return null;
  final m = _roleBalanceInWaveOfTwoRe.firstMatch(_customText(f));
  if (m == null) return null;
  return tcbRoleWaveBalance(f, m, 'wave of two');
}

final RegExp _roleBalanceInWaveOfTwoRe = RegExp(
  r'^(role1s|role2s|ones|twos)\s+balance\s+wave\s+of\s+two'
  r'(?:\s*\(\s*(?:([12mw]?)([rl])|([rl]\s*;\s*[rl]))\s*\))?$',
  caseSensitive: false,
);

/// `Balance wave of two (PR)`, `(P2L, women face cw)`, `(OL)` with no
/// subject: the pair the code names balances, by the code's hand
/// (maintainer, 2026-12-13, #3023), as [tcbRoleBalanceInWaveOfTwo] reads a
/// subject's. It is `balance` with that pair as `who`, the note `wave of two`
/// and then the facing words, the wave's shape no param holds. A code is
/// `P`/`P1` (partners), `P2` (next partners), `P3` (third partners), `O`
/// (opposite neighbors) or `TB` (by the dance's formation, text when it
/// states none); every other (a phantom, `N`, a mixer `P4`+) stays
/// custom *(agent's call: only the pairs the survey quotes)*.
/// Over the whole dance and after the folds, like the subject's, so a wave
/// of two before a swing is not folded into it.
Figure? tcbPairBalanceInWaveOfTwo(Figure f) {
  if (!f.isCustom) return null;
  final m = _pairBalanceInWaveOfTwoRe.firstMatch(_customText(f));
  if (m == null) return null;
  final code = m[1]!.toLowerCase();
  // `TB` names a different dancer set by the dance's formation, read through
  // the one lookup every decoder shares ([tcbPassPerson]); with no
  // formation stated it declines, and the line stays text.
  final who =
      _waveOfTwoPairs[code] ?? (code == 'tb' ? tcbPassPerson(code) : null);
  if (who == null) return null;
  final facing = m[3];
  return f.copyWith(
    move: 'balance',
    params: {
      'who': who,
      'hand': m[2]!.toLowerCase() == 'r' ? 'right' : 'left',
      'beats': ?(f.beats > 0 ? f.beats : null),
    },
    note: combineFigureNotes(
      combineFigureNotes('wave of two', facing?.toLowerCase()),
      f.note,
    ),
  );
}

const Map<String, String> _waveOfTwoPairs = {
  'p': 'partners',
  'p1': 'partners',
  'p2': 'nextPartners',
  'p3': 'thirdPartners',
  'o': 'oppositeNeighbors',
};

final RegExp _pairBalanceInWaveOfTwoRe = RegExp(
  r'^balance\s+wave\s+of\s+two\s*\(\s*([a-z][0-9]?|tb)([rl])'
  r'(?:\s*,\s*((?:role1s|role2s|ones|twos) face (?:in|out|cw|ccw)))?\s*\)$',
  caseSensitive: false,
);

/// The structured wave-formation figure for a balance-a-wave line, or `null`
/// when a wave figure's fields do not hold every word of it (then
/// [tcbBalanceWaveInPart] reads what they do hold).
///
/// Recognised shapes, all carrying the line's OWN beats unchanged:
///  * `Balance wave of four[ (<pair><H>, <role><H'>)]` →
///    `form_short_waves{balance, sides, center, centerHand}`. The role pair is
///    the wave's centre and the relationship pair its sides (verified on the
///    corpus: 2,560 / 2,764 lines match `(<pair><H>, <role><H'>)` with the two
///    hands OPPOSITE, mirroring ContraDB's own centre/sides model).
///  * `Balance right|left diagonal wave of four[ (…)]` → the same, plus
///    `axis: rightDiagonal|leftDiagonal`. A diagonal with no side stays
///    custom: `axis` has no value for an unstated diagonal.
///  * `Balance long wave (<pair><H>, <role> face in)` →
///    `form_long_waves{balance, whom, hand, who}`. `who` is the facing-IN
///    role, matching ContraDB's `form_long_waves` subject exactly.
///  * `Balance long wave (<pair><H>, <pair'><H'>, <role> face in)` (#2331) →
///    the same plus `whom2`, the pair held by the other hand: the two hands
///    must be opposite and the two pairs different.
///
/// NOT mapped here: `form_a_long_wave`'s single-wave-in-the-centre
/// sense — a line meaning that reaches it through Fold 4 from the preceding
/// `form long wave in center` line, or from a bare `form long wave` whose
/// balance says `in center` ([_inCenterFollower]), so it never needs
/// guessing here. A role's `balance long wave in center` that nothing
/// claimed becomes a plain `balance` later ([_promoteRoleCentreWaveBalances]).
Figure? tcbBalanceWaveAsFormMove(Figure f) {
  if (!f.isCustom &&
      f.move == 'form_short_waves' &&
      f.params['balance'] == true) {
    return f;
  }
  final text = f.params['text'];
  if (text is! String) return null;
  final lower = text.toLowerCase();
  final hasSquareBrackets = text.contains('[') || text.contains(']');
  final squareNote = tcbBalanceWaveBracketNote(text);
  if (hasSquareBrackets && squareNote == null) {
    return null;
  }

  final annotations = RegExp(
    r'\(([^)]*)\)',
  ).allMatches(lower).map((m) => m.group(1)!.trim()).toList();
  if (annotations.length > 1) return null;
  final head = lower
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\[\]]{0,120}\]'), ' ')
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final annotation = annotations.isEmpty ? null : annotations.first;

  // `Balance right diagonal wave of four (…)` is the same wave on a
  // diagonal (maintainer ruling, 2026-12-09): `axis` holds the side. A
  // diagonal that does not say which (`Balance diagonal wave of four`)
  // has no value `axis` can hold, so it stays custom.
  final diagonal =
      head.length == 6 &&
          (head[1] == 'right' || head[1] == 'left') &&
          _sameWords(
            [head[0], ...head.sublist(2)],
            const ['balance', 'diagonal', 'wave', 'of', 'four'],
          )
      ? '${head[1]}Diagonal'
      : null;
  if (diagonal != null ||
      _sameWords(head, const ['balance', 'wave', 'of', 'four'])) {
    final axis = {'axis': ?diagonal};
    if (annotation == null || annotation.isEmpty) {
      // No stated hands: the MoveDef defaults describe the wave, exactly as a
      // bare "Form a wave" line already does.
      return _asFormFigure(f, 'form_short_waves', axis, note: squareNote);
    }
    final parts = _splitAnnotation(annotation);
    if (parts.length != 2) return null;
    final sides = _decodeCode(parts[0], _wavePairFor);
    final center = _decodeCode(parts[1], _waveRoleFor);
    // Both codes must decode AND state opposite hands (the physical shape of
    // a wave of four); anything else is not confidently mappable.
    if (sides == null || center == null || sides.hand == center.hand) {
      return null;
    }

    return _asFormFigure(f, 'form_short_waves', {
      ...axis,
      'sides': sides.who,
      'center': center.who,
      'centerHand': center.hand,
    }, note: squareNote);
  }

  if (_sameWords(head, const ['balance', 'long', 'wave'])) {
    if (annotation == null) return null;
    // #2331: `(N2R,N1L, women face in)` states both hands — next neighbors
    // by the right, neighbors by the left; the second pair is `whom2`. The
    // dialect reads the same holds on a `form long wave` line, so both use
    // the one decoder. A balance line must state who faces in.
    final holds = tcbLongWaveHolds(annotation, balanceReading: true);
    if (holds == null) return null;
    return _asFormFigure(f, 'form_long_waves', holds, note: squareNote);
  }
  return null;
}

/// A balance in a long wave or a wave of four that [tcbBalanceWaveAsFormMove]
/// declines, as that wave's figure: every part of its brackets the figure has a
/// field for in that field, and the rest as the note. `Balance long wave (1CCR,
/// twos face in)` (dance 3691) is `form_long_waves{balance, who: twos}` with the
/// note `1CCR`, a contra corner's hand, which no field holds. The maintainer, 26
/// December 2026: the annotation "has details that form long waves can already
/// carry". Null for any other line, and for one with nothing in brackets.
///
/// [standsAlone] is whether the figure can stand on a line of its own. A long
/// wave's can, since each of its fields may be unstated. A wave of four's can only
/// where both its codes read: the app shows a `form_short_waves` that does not
/// state its centre or its sides with the usual ones, dancers `Balance wave of four
/// (PL,?R)` (dance 352) does not name. Such a line only adds what it does say to a
/// wave the dance has just formed.
({Figure wave, bool standsAlone})? tcbBalanceWaveInPart(Figure f) {
  final text = f.params['text'];
  if (!f.isCustom || text is! String) return null;
  final m = _waveInPartRe.firstMatch(text.trim());
  if (m == null) return null;
  final brackets = [
    for (final b in _bracketRe.allMatches(m[3]!)) (b[1] ?? b[2]!).trim(),
  ];
  final codes = m[3]!.trimLeft().startsWith('(') ? brackets.removeAt(0) : null;
  final long = m[1]!.toLowerCase().startsWith('long');
  final read = codes == null
      ? (params: const <String, Object?>{}, rest: '', whole: false)
      : long
      ? _longWaveInPart(codes)
      : _waveOfFourInPart(codes);
  final notes = [
    if (read.rest.isNotEmpty) read.rest,
    // A `;` of its own would read as the next note.
    for (final words in brackets) words.contains(';') ? '($words)' : words,
  ];
  final wave = _asFormFigure(f, long ? 'form_long_waves' : 'form_short_waves', {
    if (long) 'who': ParamVocab.unspecified,
    if (m[2] case final side?) 'axis': '${side.toLowerCase()}Diagonal',
    ...read.params,
  }, note: notes.isEmpty ? null : notes.join('; '));
  return (wave: wave, standsAlone: long || read.whole);
}

/// What a balance in a wave says that the box circulate it folds into has no field
/// for, as that figure's note: `neighbors by the right` for `Balance long wave (NR,
/// women face in)` (dance 10630). A wave of two or of four is named first. Who
/// faces in is left out where they are [crossing], the circulate's own `who`; the
/// hand is on each hold, since a line may state both. A code that names no dancers
/// stays as it is written. Null for a line of any other shape: no brackets, a second
/// one, a diagonal or words after them.
String? tcbCirculateBalanceNote(Figure balance, Object? crossing) {
  final m = _circulateBalanceRe.firstMatch(_customText(balance).trim());
  if (m == null) return null;
  final holds = <String>[];
  for (final field in m[2]!.split(',').map((c) => c.trim())) {
    final lower = field.toLowerCase();
    final facesIn = _facingInRe.firstMatch(lower)?[1];
    if (field.isEmpty || (facesIn != null && facesIn == crossing)) continue;
    final hold = _decodeCode(
      lower,
      (code) => tcbWaveRoleCodes[code] ?? _wavePairFor(code),
    );
    holds.add(hold == null ? field : tcbHoldNote(hold.who, hold.hand));
  }
  return combineFigureNotes(
    m[1]?.toLowerCase(),
    holds.isEmpty ? null : holds.join(', '),
  );
}

/// A balance in a long wave, or in the wave group 1 names, with one bracket, group 2.
final RegExp _circulateBalanceRe = RegExp(
  r'^balance\s+(?:long\s+wave|(wave\s+of\s+(?:two|four)))\s*\(([^()]{1,120})\)$',
  caseSensitive: false,
);

/// Group 1 the shape, group 2 its diagonal, group 3 its brackets, of which it has
/// at least one. Bounded, no nesting.
final RegExp _waveInPartRe = RegExp(
  r'^balance\s+(long\s+wave|(?:(right|left)\s+diagonal\s+)?wave\s+of\s+four)'
  r'((?:\s*(?:\([^()]{1,120}\)|\[[^\[\]]{1,120}\])){1,3})$',
  caseSensitive: false,
);

/// One bracket: group 1 in `(…)`, group 2 in `[…]`.
final RegExp _bracketRe = RegExp(r'\(([^()]+)\)|\[([^\[\]]+)\]');

typedef _WaveCodes = ({Map<String, Object?> params, String rest, bool whole});

/// What the codes of a long wave's balance, `P0L,P-1R, women face in`, put in
/// `form_long_waves`: up to two holds by opposite hands, and who faces in. A role's
/// or couple's code is that group's hold (`ML`, the men by the left), as the
/// maintainer ruled a couple's alone, `(1R)` (2026-12-14) *(agent's call for `M`,
/// `W` and `SRN`)*. The rest is every field that is neither.
_WaveCodes _longWaveInPart(String codes) {
  final params = <String, Object?>{};
  final rest = <String>[];
  for (final field in codes.split(',').map((c) => c.trim())) {
    if (field.isEmpty) continue;
    final facing = _facingInRe.firstMatch(field.toLowerCase())?[1];
    if (facing != null && !params.containsKey('who')) {
      params['who'] = _cornersFacingIn[facing] ?? facing;
      continue;
    }
    final hold = _decodeCode(
      field.toLowerCase(),
      (code) => tcbWaveRoleCodes[code] ?? _wavePairFor(code),
    );
    if (hold != null && !params.containsKey('whom')) {
      params['whom'] = hold.who;
      params['whomHand'] = hold.hand;
    } else if (hold != null &&
        !params.containsKey('whom2') &&
        hold.who != params['whom'] &&
        hold.hand != params['whomHand']) {
      params['whom2'] = hold.who;
    } else {
      rest.add(field);
    }
  }
  return (params: params, rest: rest.join(', '), whole: rest.isEmpty);
}

/// `<dancers> face in`, roles already scrubbed. Anchored.
final RegExp _facingInRe = RegExp(
  r'^(role1s|role2s|ones|twos|m1\+w2|w1\+m2'
  r'|role1 one and role2 two|role2 one and role1 two) face in$',
);

/// The first and second corners as the Caller's Box writes who faces in. Its
/// glossary: "First corners are man one and woman two. Second corners are woman
/// one and man two."
const Map<String, String> _cornersFacingIn = {
  'm1+w2': 'firstCorners',
  'role1 one and role2 two': 'firstCorners',
  'w1+m2': 'secondCorners',
  'role2 one and role1 two': 'secondCorners',
};

/// What the codes of a wave of four's balance, `<sides><H>,<centre><H'>`, put in
/// `form_short_waves`; whole where both read, by opposite hands. One that reads
/// gives its own field and the centre's hand, and the other is the rest.
_WaveCodes _waveOfFourInPart(String codes) {
  final fields = codes.split(',').map((c) => c.trim()).toList();
  final sides = _decodeCode(fields.first.toLowerCase(), _wavePairFor);
  final center = _decodeCode(fields.last.toLowerCase(), _waveRoleFor);
  if (fields.length != 2 ||
      (sides == null && center == null) ||
      sides?.hand == center?.hand) {
    return (params: const {}, rest: codes.trim(), whole: false);
  }
  return (
    params: {
      'sides': ?sides?.who,
      'center': ?center?.who,
      'centerHand': center?.hand ?? (sides!.hand == 'right' ? 'left' : 'right'),
    },
    rest: [
      if (sides == null) fields.first,
      if (center == null) fields.last,
    ].join(', '),
    whole: sides != null && center != null,
  );
}

/// Returns the note, in the source's words (`with N2`), for exactly one
/// supported, clause-final square annotation, or `null` for no annotation
/// and every unsupported shape.
String? tcbBalanceWaveBracketNote(String text) {
  // Stop after the second match: one is supported, while more than one
  // remains custom without allocating for every untrusted annotation.
  final squareAnnotations = _balanceWaveSquareAnnotation
      .allMatches(text)
      .take(2)
      .toList();
  if (squareAnnotations.length != 1) return null;
  final annotation = squareAnnotations.single;
  final prefix = text.substring(0, annotation.start);
  final suffix = text.substring(annotation.end);
  if (prefix.contains('[') ||
      prefix.contains(']') ||
      suffix.contains('[') ||
      suffix.contains(']') ||
      suffix.trim().isNotEmpty) {
    return null;
  }
  final body = annotation.group(1)!.trim();
  final relation = _balanceWaveBracketRelation.firstMatch(body);
  if (relation == null) return null;
  final who = resolveDancerSetPhrase(relation.group(2)!);
  if (who == null) return null;
  // The source's words, not the dancer-set token (`nextNeighbors`), which
  // the note would show raw; written as the dialect's bracket notes are.
  final words = relation.group(2)!.trim().split(_bracketPhraseSpace).join(' ');
  return '${relation.group(1)!.toLowerCase()} '
      '${_bracketDancerCode.hasMatch(words) ? words.toUpperCase() : words}';
}

final RegExp _bracketPhraseSpace = RegExp(r'\s+');

/// A dancer code alone: a letter and a digit (`N2`, `m1`).
final RegExp _bracketDancerCode = RegExp(r'^[a-z][0-9]$', caseSensitive: false);

/// The comma-separated fields of a TCB annotation, lowercased and trimmed.
List<String> _splitAnnotation(String annotation) => annotation
    .split(',')
    .map((p) => p.trim())
    .where((p) => p.isNotEmpty)
    .toList();

/// Decodes a `<people code><hand>` token (`NR`, `N2L`, `WL`) through
/// [lookUp], or `null` when either half is unknown.
({String who, String hand})? _decodeCode(
  String token,
  String? Function(String) lookUp,
) {
  final match = _waveCode.firstMatch(token);
  if (match == null) return null;
  final who = lookUp(match.group(1)!);
  if (who == null) return null;
  return (who: who, hand: match.group(2) == 'r' ? 'right' : 'left');
}

/// Replaces the custom balance line [f] with the structured formation figure,
/// keeping the line's OWN beats (no drift — `deriveSections` sums them) and
/// its `progression` / `note`, and always setting `balance: true`.
Figure _asFormFigure(
  Figure f,
  String move,
  Map<String, Object?> params, {
  String? note,
}) => Figure(
  move: move,
  params: {...params, 'balance': true, 'beats': f.beats},
  note: combineFigureNotes(f.note, note),
  progression: f.progression,
  walkthroughOverride: f.walkthroughOverride,
  wordingOverride: f.wordingOverride,
);

final RegExp _balanceWaveSquareAnnotation = RegExp(r'\[([^\[\]]{0,120})\]');
final RegExp _balanceWaveBracketRelation = RegExp(
  r'^(with|around)\s+(.+)$',
  caseSensitive: false,
);

bool _sameWords(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
