import '../model/enums.dart';
import '../model/figure.dart' show customMoveId;
import 'cast_vocabulary.dart';
import 'gate_facing.dart';
import 'mirror_figures.dart';
import 'move_def.dart';
import 'param_types.dart';
import 'taxonomy.dart';

/// Version of the seeded contra taxonomy. Bumped when moves/params change.
///
/// A documentary marker: nothing reads this at runtime. It records that the
/// seeded move/param vocabulary changed, which users notice because dances are
/// categorised, rendered or matched differently. Distinct from
/// `CompendiumDatabase.schemaVersion` — a bump here implies no DB migration
/// unless the entry for that version says so.
///
/// **The per-version log lives in `docs/design/figure-taxonomy.md` under
/// "Taxonomy version history", and every bump appends an entry there in the
/// same PR** — `tools/ci/check_version_history.py` fails the build otherwise.
/// It is kept there because it is a ledger of decisions already shipped: it
/// constrains nothing on this line, and it grows on every bump, so readers of
/// this file were paying for the whole history to reach one constant.
///
/// Bump only when the current value has shipped in a release. While it has
/// not, a taxonomy change joins that version and amends its entry instead
/// (CONTRIBUTING.md, "Versioned formats").
const int contraTaxonomyVersion = 42;

/// `pass_through.passType` (taxonomy v40): which of the two merged figures a
/// pass is. `by` is the `pass_by` alias's pin.
const List<String> passTypes = ['by', 'through'];

/// `pass_through.who`: any dancer set, or unstated (v40).
const List<String> _passWhoChoices = [
  ...ParamVocab.dancerSets,
  ParamVocab.unspecified,
];

/// `roll_away.where` (taxonomy v41, #2736): where the rolled dancer goes, or
/// unstated. `diagonally` displays as "diagonally across".
const List<String> rollAwayWheres = [
  'across',
  'along',
  'diagonally',
  ParamVocab.unspecified,
];

/// `pass_through.where`: any direction, or unstated (v40).
const List<String> _passWhereChoices = [
  ...ParamVocab.directions,
  ParamVocab.unspecified,
];

// Shared parameter specs.
const _beats4 = ParamSpec(ParamKind.beats, defaultValue: 4);

// `shift.direction` (v40): sideways to the dancer's left or right, or up or
// down the set (The Caller's Box's "Twos shift up").
const _shiftDirections = ['left', 'right', 'up', 'down'];

// `shift.who` (v40): any group but `everyone`. Everyone sliding along the set
// is `slide_along_set`, so a shift by everyone would be that move under a
// second name. Every other dancer set is offered, as on most moves.
final List<String> _shiftWhoChoices = [
  for (final dancers in ParamVocab.dancerSets)
    if (dancers != 'everyone') dancers,
];

// ContraDB chooser_down_the_hall_ender values (shared by down/up the hall).
const _downTheHallEnders = [
  'none',
  'turnCouple',
  'turnAlone',
  'circle',
  'cozy',
  'cloverleaf',
  'threadNeedle',
  // One dancer in the middle of the line raises the right hand and lowers the
  // left, the dancers either side of them trade places, and the line ends
  // facing the other way. Plain `rightHandHigh` is the middle role1's; the
  // middle role2's is a value of its own (v42, #3191). ContraDB's
  // `right-high` names no dancer and is read as the plain one.
  hallEnderRightHandHigh,
  hallEnderRightHandHighRole2,
  'slidingDoors',
  // v10: TCB usually writes the bend-the-line as a separate following line; the
  // CallersBox cross-line merge folds it into a preceding hall as this ender.
  'bendTheLine',
  // v41 (#2911): the line turns to face someone (`hallFaceWhomParam` says
  // whom). TCB writes it as a counted line of its own, `(2) Face neighbor`,
  // which the CallersBox cross-line merge folds in as this ender. Like
  // `bendTheLine`, ContraDB has no such ender.
  hallEnderFace,
];

// v41 (#2911): whom a hall walk's `face` ender turns to face. A dancer, as in
// `courtesy_turn.endFacing`, so the full dancer domain plus the sentinel; the
// importer only ever fills what a line states. Named `faceWhom` rather than
// `endFacing` because `swing.endFacing` holds a cardinal, and the hall already
// has a `facing` (the way the line faces while it walks).
const _hallFaceWhom = ParamSpec(
  ParamKind.dancerSet,
  defaultValue: ParamVocab.unspecified,
  choices: _dancerOrUnspecified,
);

// hey's second pass may be any pair OR left unspecified (ContraDB
// chooser_pairz_or_unspecified). Built from the pair-level dancer sets so a
// single-dancer identity can't be selected as a "pair".
const _heyPass2Choices = [...ParamVocab.pairDancerSets, ParamVocab.unspecified];

// circular_hey's `who2` (v37): the group passed second, from the same pair
// vocabulary as hey's `pass2`, plus the `unspecified` default.
const _circularHeyWho2Choices = [
  ...ParamVocab.pairDancerSets,
  ParamVocab.unspecified,
];

// hey's `meetTarget` (issue #576): which pair you run a hey until you meet.
// ContraDB's `dancer%%N` meeting target is drawn from `chooser_pairz` (pairs
// only — never single dancers, and NOT `everyone`/`centers`, which are
// nonsensical as a hey meeting target), plus an `unspecified` sentinel default.
// chooser_pairz = pairDancerSets minus {everyone, centers}, so we spell it out
// rather than derive it, keeping the domain explicit and stable.
//
// Extended again at v38 (#1975) with `thirdCorners` and `opposites`, which
// ContraDB does not have either, so a square's hey can run until you meet
// them. The tokens are the maintainer's; offering them here is the author's
// call, as v24's was for the partner series.
//
// EXTENDED beyond ContraDB at v24 (issue #732, orchestrating-session decision):
// the five mixer partner-series tokens (`prevPartners`/`nextPartners`/
// `thirdPartners`/`fourthPartners`/`fifthPartners`) are included even though
// they do not exist in ContraDB. Without them a mixer's partial hey cannot name
// the partner it runs until you meet (e.g. a hey that runs until P2). The param
// defaults to `unspecified`, so existing data is unaffected.
//
// Extended at v40 with `threes` and `fours`, which ContraDB does not have
// either: a hey in a three- or four-couple set can run until the threes meet,
// as it can until the ones meet. The tokens are the maintainer's; offering
// them here is the author's call, as v24's and v38's were.
//
// Extended at v41 (#2907) with `fives`, `fifthNeighbors`, `oppositeNeighbors`
// and `trailBuddies`, which ContraDB does not have either. The tokens are the
// maintainer's; offering them here is the author's call, as before.
const _heyMeetTargetChoices = [
  'role1s',
  'role2s',
  'ones',
  'twos',
  'threes',
  'fours',
  'fives',
  'partners',
  'neighbors',
  'sameRoles',
  'shadows',
  'secondShadows',
  'prevNeighbors',
  'nextNeighbors',
  'thirdNeighbors',
  'fourthNeighbors',
  'fifthNeighbors',
  'oppositeNeighbors',
  'trailBuddies',
  'firstCorners',
  'secondCorners',
  'thirdCorners',
  'opposites',
  'prevPartners',
  'nextPartners',
  'thirdPartners',
  'fourthPartners',
  'fifthPartners',
  ParamVocab.unspecified,
];

/// `forward_and_back.formation` (v39): the formation dancers go forward and
/// back in. Each token humanizes to its label ("lines of three", "in a
/// ring"); `longLines` is the default and the value the `long_lines` alias
/// pins.
///
/// `custom` (v41, #2808) is any other formation, or any other dancers, named
/// in words: the words are its sibling [forwardAndBackFormationTextParam],
/// shown in the formation's place. It stands for every shape the list does
/// not name (lines of eight, two rings, "Ones go forward and back"), so
/// none of them needs a token of its own.
const List<String> forwardAndBackFormations = [
  'longLines',
  'inSquares',
  'linesOfThree',
  'linesOfFour',
  'linesOfFive',
  'linesOfSix',
  'asCouples',
  'headCouples',
  'sideCouples',
  'inARing',
  'inLinesAtHeads',
  'inLinesAtSides',
  forwardAndBackCustomFormation,
];

/// `balance.formation` (v41, #2809): the shape the whole set balances in.
/// Cut from the Caller's Box corpus (cb-dances): ring, star, diamond, facing
/// star, cloverleaf and long lines, the shapes the maintainer chose
/// (2026-12-12). Every other shape, waves of two, three, six or eight among
/// them, is [balanceFormationCustom] with its own words in
/// [balanceFormationTextParam]. Waves of four, long waves, diagonal and
/// interlocking waves are not here: the wave figures hold them. `ring` is the
/// value the `balance_the_ring` alias pins. [ParamVocab.unspecified], the
/// default, states no shape.
const List<String> balanceFormations = [
  'ring',
  'star',
  'diamond',
  'facingStar',
  'cloverleaf',
  'longLines',
  balanceFormationCustom,
  ParamVocab.unspecified,
];

// The single-dancer identities (ContraDB chooser_dancer: 1st/2nd couple x
// role, which v39 extends with the 3rd and 4th couples'), for moves that name
// an individual dancer.
const _singleDancers = ParamVocab.singleDancers;

// v20 (issue #295): the pair relationship named by a TCB line, or the
// `unspecified` sentinel when the source states none. Exactly the
// `_heyMeetTargetChoices` domain (ContraDB `chooser_pairz` + the sentinel) —
// pairs only, never a single dancer, and never `everyone`/`centers`, neither of
// which can be a mad-robin target or a butterfly-whirling pair.
const _pairOrUnspecified = _heyMeetTargetChoices;

// v20 (issue #295): the rotation direction TCB states for `mad_robin` and
// `butterfly_whirl` — exactly [ParamVocab.spins] plus the `unspecified`
// sentinel, so this introduces no new vocabulary. (`mad_robin` has used
// `_spinMirrorOrUnspecified`, this plus `mirror`, since v41.) The sentinel is the default
// because ContraDB models no direction for either move and a ContraDB import
// must keep asserting none.
//
// Both params carry the honest [ParamKind.spinDirection]. From v20 until issue
// #739 they were declared [ParamKind.choice] ONLY so they could admit the
// sentinel: the five typed dropdown kinds then rendered and validated from a
// HARDCODED vocabulary that ignored `spec.choices`, so a sentinel declared on
// one was offered nowhere and rejected by the validator. That gap is closed —
// all three consumers of the kind + `choices` contract now read
// `spec.choices ?? <fixed vocabulary>`: the figure param editor
// (`figure_param_editors.dart`) and [ParamSpec.validate] (issue #726), and the
// Advanced-search facet (`figure_param_domain.dart`'s `figureParamChoices`, PR #746).
// A sentinel on a typed kind is offered, stored and validated correctly, so do
// NOT reintroduce the `choice` workaround for new params.
const _spinOrUnspecified = [...ParamVocab.spins, ParamVocab.unspecified];

// v21 (issue #295): the hand a wave is held by, or the `unspecified` sentinel
// when the source states none — exactly [ParamVocab.sides] plus the sentinel,
// so this introduces no new vocabulary. Carries the honest
// [ParamKind.handedness]; see `_spinOrUnspecified` above for why it spent v21
// through #739 declared as a `choice`, and why that workaround is obsolete.
const _handOrUnspecified = [...ParamVocab.sides, ParamVocab.unspecified];

// v21 (issue #295): the pair tokens that have a nameable INVERSE — exactly
// `ParamVocab.pairInverse`'s keys, which is ContraDB's `chooser_pair` domain.
// Used by params whose rendering names the OTHER pair (`form_long_waves.who` →
// "{who} facing in, {other} facing out"), so the "other" can never resolve to
// an empty set. Spelled out because `ParamSpec.choices` must be `const`;
// `wave_balance_test.dart` asserts it stays in lockstep with `pairInverse`.
const _invertiblePairs = [
  'role1s',
  'role2s',
  'ones',
  'twos',
  'firstCorners',
  'secondCorners',
];
// v22 (gate merge): the full dancer domain plus the `unspecified` sentinel.
// The pre-merge `gate.who`/`gate.whom` carried NO `choices`, i.e. the whole
// [ParamVocab.dancerSets] domain; listing the sentinel is the only way a spec
// may admit it, so the domain is spelled as "everything it already accepted,
// plus the sentinel" rather than narrowed here. (ContraDB's own choosers are
// narrower — `chooser_pair` for the subject, `chooser_pairs_or_ones_or_twos`
// for the object — but enforcing a source's UI restrictions on stored data is
// not something this taxonomy does elsewhere, and TCB names dancers ContraDB's
// subject chooser would reject.)
const _dancerOrUnspecified = [...ParamVocab.dancerSets, ParamVocab.unspecified];

// v41 (#2829, mirror figures): a hand, shoulder or rotation, or [mirrorSide]
// when two pairs do the move by opposite ones. The maintainer ruled
// (2026-12-12) that the mirror is a value of the side param, as
// `gate.direction` has one. The kinds stay [ParamKind.handedness],
// [ParamKind.shoulder] and [ParamKind.spinDirection]: their validators and
// the editor read `choices` (#726), so the token needs no `choice` laundering.
const _sideOrMirror = [...ParamVocab.sides, mirrorSide];
const _spinMirrorOrUnspecified = [
  ...ParamVocab.spins,
  mirrorSide,
  ParamVocab.unspecified,
];

// v41 (#2829): who splits whom in a mirror figure — the pair that goes
// through the middle ([mirrorCenterParam]). Only pairs with an inverse, as
// the split pair is derived ([mirrorSplit]), not stored.
const _mirrorCenter = ParamSpec(
  ParamKind.dancerSet,
  defaultValue: ParamVocab.unspecified,
  choices: [..._invertiblePairs, ParamVocab.unspecified],
);

// v22 (gate merge): the TCB rotation qualifier plus the sentinel.
//
// ⚠️ This IS a `choice` — for a reason that has nothing to do with the
// sentinel. Its domain is `gateDirections`, which includes `mirror`: the
// two-couple gate, which has no ContraDB equivalent and which
// [ParamKind.spinDirection]'s fixed vocabulary (`clockwise`/
// `counterclockwise`) does not hold. A typed kind holds `mirror` only by
// listing it in `choices`, as the v41 mirror figures' `hand`, `shoulder` and
// `mad_robin.direction` do (#2829); this param predates that, and converting
// it would change how its readers treat it (its opposite, its search facet),
// which nobody has asked for. So it is NOT an instance of the obsolete
// sentinel workaround issue #739 unwound from `_spinOrUnspecified` /
// `_handOrUnspecified`, and "finishing the job" by dropping its `choices`
// would silently drop `mirror` from the domain of every gate.
const _gateDirectionOrUnspecified = [...gateDirections, ParamVocab.unspecified];

// v22 (gate merge): ContraDB `gate_face` (the ENDING facing) plus the sentinel.
// Same set-relative tokens `swing.endFacing` uses.
const _gateFacingOrUnspecified = [...gateFacings, ParamVocab.unspecified];

/// The seed contra move taxonomy.
///
/// It began as a deliberately conservative slice of the ContraDB move set and
/// has grown since: the moves that slice deferred (circle and star `places`,
/// the hey, the ocean and long-wave family) are in it now, with moves from The
/// Caller's Box. docs/design/figure-taxonomy.md records each version.
///
/// Divergences from ContraDB, per our design decisions:
/// - canonical roles are `role1`/`role2` (ContraDB gentlespoons/ladles);
/// - `shoulder_round` replaces gyre/gypsy (legacy names kept as keywords);
/// - rotation is expressed in full turns (0.25–2.5), not degrees (90–900).
final Taxonomy contraTaxonomy = Taxonomy(
  version: contraTaxonomyVersion,
  form: DanceForm.contra,
  moves: [
    const MoveDef(
      id: 'swing',
      displayName: 'swing',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'prefix': ParamSpec(
          ParamKind.choice,
          defaultValue: 'none',
          choices: ['none', 'balance', 'meltdown'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        // issue #543: the body facing a swing ends in. First-class promotion of
        // what previously went in a figure note. Reuses the set-relative
        // facing tokens (`gateFacings`: the ContraDB `gate` `face` domain plus
        // `along`); defaults to `in` (across), where most swings end. The
        // gate's `endFacing` (`face` until v35) is the same kind of value (an
        // ending facing); it just defaults to `unspecified` there.
        // Carries NO beat cost (absent from `paramBeats`) and is silenced in the
        // display renderer when `in` (see renderer.dart `_displayBaseRenderers`),
        // so the canonical `renderTemplate` below stays byte-stable.
        'endFacing': ParamSpec(
          ParamKind.choice,
          defaultValue: 'in',
          choices: ['in', 'out', 'up', 'down', 'along'],
        ),
      },
      renderTemplate: '{who} {prefix} {move}',
      goodBeats: [8, 16],
      // ContraDB swingChange: a prefixed swing (balance OR meltdown) with
      // beats <= 8 snaps to 16; swingGoodBeats narrows a prefixed swing to
      // 14..16. A plain (none) swing stays 8. Collapsed to the discrete
      // per-value defaults; beats stays user-overridable and warning-only.
      paramBeats: ParamBeats(
        param: 'prefix',
        byValue: {'none': 8, 'balance': 16, 'meltdown': 16},
      ),
    ),
    const MoveDef(
      id: 'balance',
      displayName: 'balance',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        // v25 (#870): TCB writes `(RH)` / `(LH)` on ~1,066 balance lines; the
        // hand was silently dropped because balance had no slot. Defaults to
        // `unspecified` — not `right` — because most balances state no hand, and
        // defaulting to a side would assert something the source never said.
        // Precedent: `form_long_waves.whomHand` (v21).
        'hand': ParamSpec(
          ParamKind.handedness,
          defaultValue: ParamVocab.unspecified,
          choices: _handOrUnspecified,
        ),
        // v41 (#2809): the shape the whole set balances in. Unstated by
        // default, as `hand` is: a source that names no shape states none.
        // The editor offers it only while `who` is `everyone`, and `hand`
        // only otherwise or in a star, unless it already holds a value
        // ([hidesBalanceField]); a field that is hidden is cleared
        // ([applyParamChange]). Stored only while stated
        // ([Taxonomy.dropUnstatedParams]), so a balance that names no shape
        // carries no key a build before v41 would reject.
        balanceFormationParam: ParamSpec(
          ParamKind.choice,
          defaultValue: ParamVocab.unspecified,
          choices: balanceFormations,
        ),
        // The dancer's own words for a `custom` formation, read only then.
        balanceFormationTextParam: ParamSpec(ParamKind.text, defaultValue: ''),
        'beats': _beats4,
      },
      // Canonical: the formation after the name. Unstated renders nothing, so
      // a balance that names no shape keeps its canonical text, and the
      // `balance_the_ring` alias blanks its pins and reads "balance the ring".
      renderTemplate: '{who} {move} {formation}',
      goodBeats: [4],
    ),
    const MoveDef(
      id: 'allemande',
      displayName: 'allemande',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'hand': ParamSpec(
          ParamKind.handedness,
          defaultValue: 'right',
          choices: _sideOrMirror,
        ),
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 1.5),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        mirrorCenterParam: _mirrorCenter,
      },
      renderTemplate: '{who} {move} {hand} {travel}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'two_hand_turn',
      displayName: 'two hand turn',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 1.0),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {travel}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'do_si_do',
      displayName: 'dosido',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'shoulder': ParamSpec(
          ParamKind.shoulder,
          defaultValue: 'right',
          choices: _sideOrMirror,
        ),
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 1.0),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        mirrorCenterParam: _mirrorCenter,
      },
      renderTemplate: '{who} {move} {travel}',
      searchKeywords: ['do si do', 'do-si-do'],
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'box_the_gnat',
      displayName: 'box the gnat',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'hand': ParamSpec(ParamKind.handedness, defaultValue: 'right'),
        // v10: a preceding balance line folds in here via the CallersBox
        // cross-line merge (swat_the_flea inherits this through its target).
        // A single `<who> balance & box the gnat` line, the display's own
        // wording, also reads as balanced; typed with no count, free-text
        // entry gives it 8 beats (`withBalancedBoxBeats`, #2121).
        // No paramBeats: box_the_gnat's beats stay on the deferral list.
        // Entry seeds a balanced, 8-beat box (v38): authors usually balance. A
        // figure that omits `balance` is still unbalanced.
        'balance': ParamSpec(
          ParamKind.flag,
          defaultValue: false,
          entryDefault: true,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4, entryDefault: 8),
      },
      renderTemplate: '{who} {move}',
      goodBeats: [4, 8],
    ),
    // ContraDB `box circulate` (figure.js): params who / balance / hand (right
    // hand spin) / beats, boxCirculateGoodBeats `beats === (bal ? 8 : 4)`.
    // Modeled 1:1 on box_the_gnat: the `balance` flag defaults FALSE (neutral —
    // a standalone line states no balance; a preceding CallersBox "balance" line
    // folds in as true, and the balanced 8-beat count comes only from that merge
    // sum, so — like box_the_gnat — no `paramBeats`). ContraDB lists box
    // circulate under moveCaresAboutPlaces for angle DISPLAY only; it carries no
    // places param here.
    const MoveDef(
      id: 'box_circulate',
      displayName: 'box circulate',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
        'hand': ParamSpec(ParamKind.handedness, defaultValue: 'right'),
        // Entry seeds a balanced, 8-beat box circulate (v38); see box_the_gnat.
        'balance': ParamSpec(
          ParamKind.flag,
          defaultValue: false,
          entryDefault: true,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4, entryDefault: 8),
      },
      renderTemplate: '{who} {move}',
      goodBeats: [4, 8],
    ),
    const MoveDef(
      id: 'shoulder_round',
      displayName: 'shoulder round',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'shoulder': ParamSpec(
          ParamKind.shoulder,
          defaultValue: 'right',
          choices: _sideOrMirror,
        ),
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 1.0),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        mirrorCenterParam: _mirrorCenter,
      },
      // %S lets a dialect inject the shoulder side ("right shoulder round").
      renderTemplate: '{who} {move} {travel}',
      searchKeywords: ['gypsy', 'gyre'],
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'petronella',
      displayName: 'petronella',
      params: {
        'balance': ParamSpec(ParamKind.flag, defaultValue: true),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        // v41: the shape of the ECD petronella (`ecd_petronella`), in contra
        // terms. `twoPerson` is a pair turning about each other rather than
        // a ring ("partner two-person petronella"); `who` is a contra dancer
        // set, not ECD's dancer list; `places` is how far it travels and
        // `direction` which way, a "reverse" petronella being `left`. Every
        // default is concrete and is what a petronella stored before v41
        // meant, so none of them changes. The editor shows a petronella's
        // first two params inline (`figure_list_editor.dart`), so `beats`
        // comes before these and all four sit behind "More options". None
        // reaches canonical
        // text: `renderTemplate` below is unchanged; the display line shows
        // each only while it differs from its default.
        petronellaTwoPersonParam: ParamSpec(
          ParamKind.flag,
          defaultValue: false,
        ),
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'everyone'),
        'places': ParamSpec(ParamKind.places, defaultValue: 1),
        'direction': ParamSpec(
          ParamKind.choice,
          defaultValue: 'right',
          choices: ['right', 'left'],
        ),
      },
      renderTemplate: '{move}',
      goodBeats: [4, 8],
      // ContraDB petronellaGoodBeats: `beats === (balance ? 8 : 4)`.
      paramBeats: ParamBeats(param: 'balance', byValue: {true: 8, false: 4}),
    ),
    // v39: forward and back in any formation. `long_lines` (a move until v38)
    // is now its alias, pinning `formation: longLines`, so it carries exactly
    // the params `long_lines` had plus `formation`. The default is
    // `longLines`, so a forward and back that states no formation is long
    // lines, and the alias routes both ways on that value
    // ([MoveAlias.inversePairId]): a long lines whose formation is changed
    // becomes a forward and back, and a forward and back left in long lines
    // is stored as long lines, keeping long lines' canonical text.
    const MoveDef(
      id: 'forward_and_back',
      displayName: 'forward and back',
      params: {
        'formation': ParamSpec(
          ParamKind.choice,
          defaultValue: 'longLines',
          choices: forwardAndBackFormations,
        ),
        // v41 (#2808): the words of a `custom` formation, read only while the
        // formation is `custom`. Stored only while it holds words
        // ([forwardAndBackFormationTextParam]).
        forwardAndBackFormationTextParam: ParamSpec(
          ParamKind.text,
          defaultValue: '',
        ),
        'goBack': ParamSpec(ParamKind.flag, defaultValue: true),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      // Canonical: the formation, then the name. The `long_lines` alias blanks
      // its pinned formation and reads "long lines", as that move always did.
      // `goBack` is in neither, as it never was for long lines.
      renderTemplate: '{formation} {move}',
      goodBeats: [4, 8],
      // ContraDB longLinesChange/GoodBeats: `beats = goBack ? 8 : 4`.
      paramBeats: ParamBeats(param: 'goBack', byValue: {true: 8, false: 4}),
    ),
    // v40: pass through and pass by are one figure, told apart by `passType`
    // (the maintainer's design, 2026-11-24). `pass_by` is the alias pinning
    // `passType: by` (below), so each keeps its id, its picker entry and its
    // stored figures. Each param means what that move's figures already meant
    // by leaving it out: a pass through `who: unspecified` and `where: along`
    // (the defaults here), a pass by `who: neighbors` and `where: unspecified`
    // (its [MoveAlias.defaultParams]), so no stored figure changes meaning and
    // an import that does not state the param its move lacked before v40
    // leaves it unstated. A figure entered new in the editor must state both
    // ([ParamSpec.requiredOnEntry]).
    const MoveDef(
      id: 'pass_through',
      displayName: 'pass through',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _passWhoChoices,
          allowManualClear: false,
          requiredOnEntry: true,
        ),
        'where': ParamSpec(
          ParamKind.direction,
          defaultValue: 'along',
          choices: _passWhereChoices,
          allowManualClear: false,
          requiredOnEntry: true,
        ),
        'shoulder': ParamSpec(
          ParamKind.shoulder,
          defaultValue: 'right',
          choices: _sideOrMirror,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 2),
        mirrorCenterParam: _mirrorCenter,
        // Last, so the editor shows it under "More options". Never stored:
        // the figure's id says it (`withoutListedAliasPins` drops it), so a
        // build before v40 meets no such key.
        'passType': ParamSpec(
          ParamKind.choice,
          defaultValue: 'through',
          choices: passTypes,
        ),
      },
      // `where` is last so an unstated pass by's canonical text is the
      // `{who} {move}` it had as a move, and a pass through's `{move} {where}`
      // gains only a stated `who`.
      renderTemplate: '{who} {move} {where}',
      goodBeats: [2],
    ),
    const MoveDef(
      id: 'right_left_through',
      displayName: 'right left through',
      params: {
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{move} {where}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'chain',
      displayName: 'chain',
      params: {
        // v40: the previous and next neighbours' role1s and role2s too, so
        // the Caller's Box's `N2 Women chain` is the next ladles chaining.
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role2s',
          choices: [
            'role1s',
            'role2s',
            'prevRole1s',
            'prevRole2s',
            'nextRole1s',
            'nextRole2s',
          ],
        ),
        // v28 (#976): ContraDB's `by_right_hand` (`figure.js:281-291`) is a
        // fourth param we never modelled, so a stated hand — including one
        // that CONTRADICTS the implicit role reading (`women do a left-hand
        // ladies chain`) — fell all the way to `custom`. Defaults to
        // `unspecified`, not the role-implied side: a role-conditional
        // taxonomy default would be a stored value that goes stale the moment
        // `who` is edited afterward (no equivalent of ContraDB's
        // `chainChange`, `figure.js:256-263`, exists at the taxonomy layer).
        // The role-implied side is instead written explicitly, by
        // [chainHandForWho], at every write site that actually reads a role
        // word: both parsers, core's `seedChainHand` (`param_change_rules.dart`,
        // behind the editor's `_selectMove` ×2, the meanwhile side editor's
        // `who` edit, and every `who` edit through `applyParamChange`), and
        // the one-time backfill
        // sweep — never here. `unspecified` remains the taxonomy default only
        // so pre-release figures (and any bare, role-less chain — #976
        // §6.1.3) keep a defined effective value.
        'hand': ParamSpec(
          ParamKind.handedness,
          defaultValue: ParamVocab.unspecified,
          choices: _handOrUnspecified,
        ),
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      // Hand precedes move, matching ContraDB's `chainWords`
      // (`words(sdiag, swho, thand, smove)`, `figure.js:266-278`) and the live
      // render ("ladles left-hand chain") — NOT `{who} {move} {hand} {where}`,
      // which would read "ladies chain left across". `where`'s position is
      // unchanged; ContraDB puts the diagonal first, but matching that would
      // reword all displayed diagonal chains for an unrelated reason.
      renderTemplate: '{who} {hand} {move} {where}',
      goodBeats: [8],
    ),
    // v41 (#2950): The Caller's Box's grand chain ("Grand [role2s] chain" in
    // its glossary), CALLERLAB Mainstream 21.b. More than two couples face
    // into a ring; one role stars in the middle (the role2s by the right
    // hand, the role1s by the left) and each is courtesy turned by a dancer
    // other than the one they left. A move of its own, not a flag on `chain`: its
    // amount is places round the ring, where `chain` has a direction across
    // or along the set (the maintainer's choice). It shares its name with
    // ECD's `ecd_grand_chain`, a different movement counted in changes, so
    // each shadows the other as a borrowed figure (ADR-010 §2).
    const MoveDef(
      id: 'grand_chain',
      displayName: 'grand chain',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role2s',
          choices: ['role1s', 'role2s'],
        ),
        // The Caller's Box's default is two places, to the diagonal opposite
        // in a square of four couples. A ring of four couples has three
        // places to go.
        'places': ParamSpec(ParamKind.places, defaultValue: 2, maxPlaces: 3),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {places}',
      // CALLERLAB: 8, or 10 for three quarters (three places).
      goodBeats: [8, 10],
    ),
    // v23: The Caller's Box's standalone courtesy turn. ContraDB models this
    // figure NOWHERE (0 hits repo-wide for "courtesy" at contradb/contra @
    // master) — it treats the courtesy turn as an unparameterized sub-component
    // of `chain` and `right left through`, neither of which carries a slot for
    // it. TCB instead writes it as its own figure line 115 times across the
    // 24,107-dance corpus, which is what this move exists to hold.
    //
    // NOT a chain, and never emitted by one. 30 corpus lines write both
    // together (`[W1+W2] Ladies chain, with half courtesy turn in center`,
    // `Ladies chain to partner with double courtesy turn`, `Right and left
    // through with partner with double courtesy turn`, `Neighbor promenade
    // across with double courtesy turn`). Those stay whole-`custom`: a chain
    // line that also emitted a standalone `courtesy_turn` would double-count
    // both the figure and its beats, and — since neither our `chain` nor
    // ContraDB's has a courtesy-turn parameter — there is no slot in either
    // model for the qualifier to ride in. The recognizer's whole-line contract
    // enforces this by construction (the leftover `chain`/`with`/`double`
    // tokens decline the line); no exclusion logic is needed and none is
    // written.
    const MoveDef(
      id: 'courtesy_turn',
      displayName: 'courtesy turn',
      params: {
        // The pairing the turn is danced with — TCB states it on every line
        // (partner x53, neighbor x39, N2 neighbor x13, shadow/N3 neighbor/twos
        // x1 each). `partners` is the mode, used as the authoring default; a
        // recognizer that falls back to it marks the figure `assumedSubject`.
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        // The dancer being turned, when a source names a turner AND a turnee.
        // NO SOURCE DOES: searching the corpus for `<X> courtesy turn <Y>`
        // finds nothing, so `who` always names the pairing and this slot is
        // never filled on import. It exists for manual authoring, per the
        // maintainer's ruling that `whom` be "left out by default unless it
        // actually shows up in parsing data". Full dancer domain plus the
        // sentinel, exactly like `gate.who`/`gate.whom` (v22).
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        // The rotation sense. v37: the default is `counterclockwise` (it was
        // `clockwise` through v36). The ordinary courtesy turn — after a
        // role2s' chain, a right and left through or a promenade across —
        // wheels counterclockwise, the left-hand dancer backing up (TCB
        // glossary, "Courtesy turn"). Clockwise is the mirrored turn, chiefly
        // after a role1s' chain (maintainer, on the PR that made this change).
        // The 10 corpus lines that state a direction all say `clockwise`
        // because a source only names the rotation when it is the unusual one;
        // they are the mirrored case, not evidence for the default. The
        // display renderer says nothing when the default holds.
        //
        // ⚠️ DELIBERATELY NO `unspecified` SENTINEL — but only because this
        // move has no semantic need for one, NOT because a sentinel would be
        // unsafe on a typed kind. It once was: `ParamKind.spinDirection` used
        // to render from a hardcoded `ParamVocab.spins` that ignored
        // `spec.choices`, and `_dropdown`'s reconciliation pushes a substitute
        // value back into the draft via `addPostFrameCallback`, so merely
        // OPENING the editor on a sentinel-bearing spinDirection would have
        // silently rewritten "the source stated nothing" into "clockwise" —
        // the exact class of bug #724 fixed at the UI layer. That gap is
        // CLOSED. All three consumers of the kind + `choices` contract now read
        // `spec.choices ?? <fixed vocabulary>`: the figure param editor
        // (`figure_param_editors.dart`) and [ParamSpec.validate] (issue #726),
        // and the Advanced-search facet (`figure_param_domain.dart`'s
        // `figureParamChoices`, PR #746). A sentinel on a typed kind is
        // therefore offered, stored and validated correctly.
        //
        // ⚠️ The corollary: declaring a param `ParamKind.choice` PURELY so it
        // can admit the sentinel is an OBSOLETE workaround — do not copy it
        // into new params. Issue #739 unwound the three declarations that used
        // it: `form_long_waves.whomHand` (via `_handOrUnspecified`) now carries
        // `ParamKind.handedness`, and `mad_robin.direction` /
        // `butterfly_whirl.direction` (via `_spinOrUnspecified`; the mad
        // robin's via `_spinMirrorOrUnspecified` since v41) now carry
        // `ParamKind.spinDirection` — each still listing the sentinel in
        // `choices`. The one sentinel-bearing `choice` that REMAINS,
        // `gate.direction`, is not an instance of the workaround: its domain
        // includes `mirror`, which a typed kind holds only through `choices`
        // (see `_gateDirectionOrUnspecified`). THIS param keeps the honest
        // `ParamKind.spinDirection` and no sentinel because a courtesy turn
        // has a real default rotation (counterclockwise, since v37) rather
        // than a fabricated one.
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: 'counterclockwise',
        ),
        // ⚠️ THIS IS A DANCER, NOT A FACING — do not read it as `swing.endFacing`.
        // The names match; the domains do not. `swing.endFacing` (issue #543)
        // and `gate.endFacing` (v22; `face` until v35) hold the set-relative
        // facings (`up`, `down` and so on, i.e. `gateFacings`). THIS param
        // holds a dancer relationship, because that is what the source states:
        // all 13 corpus lines with an in-line ending facing write `, face N2`
        // (x8), `, face N3` (x4) or `, face N0` (x1), which `tcbPassPeople`
        // maps to `nextNeighbors` / `thirdNeighbors` / `prevNeighbors`.
        //
        // The corpus DOES also contain cardinal facings — `Ones courtesy turn;
        // face down`, `Partner courtesy turn (power turn); face out`, `Partner
        // courtesy turn 2; face clockwise around the major set` — every one of
        // them after a SEMICOLON. The Caller's Box reads such a clause as the
        // figure's note, and reads a `; face <dancer>` clause (`; face N3`)
        // into this slot (`tcbWithEndFacing`, 2026-12-12), which takes only a
        // dancer, so a cardinal never reaches it. Stated explicitly because it
        // is a live hazard: a reader that put `down`/`out` here would feed a
        // direction into a dancer domain. If a cardinal ending facing is ever
        // genuinely needed here it needs its OWN param, not this one.
        //
        // Full dancer domain plus the sentinel (cf. `gate.who`/`gate.whom`):
        // the recognizer only ever fills what a line states, so widening the
        // domain beyond the three attested tokens fabricates nothing.
        'endFacing': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        'beats': _beats4,
      },
      // Canonical (dedupe/FTS) line, deliberately FLAT — a `renderTemplate`
      // cannot express a conditional. The maintainer's stated wording
      // (`{who} courtesy turn {whom, when present} {direction, when not
      // the default} {"to face" + endFacing, when set}`) is the DISPLAY render
      // and lives in `renderer.dart`'s `_displayBaseRenderers`, exactly as the
      // merged `gate`'s "to face …" clause does. `whom`/`endFacing` are the
      // `unspecified` sentinel unless stated and render as the empty string, so
      // an imported line reads "partners courtesy turn counterclockwise" —
      // carrying the default direction the same way `right_left_through`
      // carries its default `across`. `direction` stays IN the canonical text (rather than
      // being display-only like `swing.endFacing`) because that omission was a
      // byte-stability concession a brand-new move does not need, and without
      // it a counterclockwise courtesy turn would dedupe as identical to a
      // clockwise one.
      renderTemplate: '{who} {move} {whom} {direction} {endFacing}',
      // DEFINE THE POPULATION BEFORE ARGUING ABOUT THE TAIL. This list is drawn
      // from the 115 lines this move's GRAMMAR CLAIMS, not from the 228 lines a
      // grep for "courtesy turn" returns — and the two disagree at exactly the
      // margins where a `goodBeats` judgement call feels hardest. Over the
      // claimable population: 4 x97, 2 x8, 3 x6, 6 x4. Over the grep
      // population, a `5` and five `8`s also appear, and both are artifacts:
      // the `5` is `(5) Neighbor promenade across; courtesy turn 3/4` (a `;`
      // compound, kept whole-custom) and the `8`s are
      // `right and left through …("courtesy fling")` lines, which are not
      // courtesy turns at all. Including either would have weakened the
      // atypical-beat warning for every author, to fit data this move never
      // sees. The lesson generalizes past this param: when a corpus statistic
      // decides a taxonomy value, measure the set the code will actually act
      // on.
      //
      // The genuinely marginal values (2, 3, 6) were then checked in context
      // rather than assumed, per the v22 precedent, and are all real timing —
      // see the version-history entry above for the three dances.
      goodBeats: [2, 3, 4, 6],
    ),
    const MoveDef(
      id: 'promenade',
      displayName: 'promenade',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        // Issue #634: a true "single file promenade" travels the whole major
        // set (no per-couple dancer relationship), vs. the ordinary partnered
        // promenade. A canonical render token since taxonomy v27 (issue #749):
        // the display renders show "single file promenade [dir]" when true;
        // canonical emits "single file promenade [dir]" with `who` dropped
        // (an importer artefact carrying no choreographic information).
        'singleFile': ParamSpec(ParamKind.flag, defaultValue: false),
        // Issue #921 (taxonomy v29): destination of the single-file promenade —
        // "to new neighbors" / "to the same neighbors" / etc. Reuses the
        // dancerSet domain + unspecified sentinel.
        //
        // v30 (#989) re-gated this clause from `singleFile==true` to
        // `where != 'across'` — a promenade with an explicit rotation
        // (`direction`, below) or a stated non-default direction can equally
        // have a stated destination; `singleFile` is no longer the deciding
        // factor. Owner ruling (2026-08-18): existing `singleFile==true,
        // where=='across'` figures that already carry a `destination` keep the
        // stored param but lose the rendered clause — accepted knowingly, not a
        // migration.
        'destination': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        // v30 (#989): the rotation sense of the promenade. TCB and the
        // maintainer's own worked examples state a `clockwise`/`counterclockwise`
        // qualifier directly on ordinary (non-single-file) promenades — the
        // corpus measurement is issue #771's (1,222/1,306 such lines decline to
        // `custom` today for lack of this slot; #771 owns extending the parser
        // to fill it, once this param exists for it to populate).
        //
        // ⚠️ Owner-decided default is the CONCRETE `'counterclockwise'`, not the
        // `unspecified` sentinel `mad_robin.direction` / `butterfly_whirl.direction`
        // use for the same [ParamKind.spinDirection] (`contra_taxonomy.dart`
        // `_spinOrUnspecified`, v20 #295; the mad robin's has also admitted
        // `mirror` since v41). #771's own "Decision requested"
        // section asked for the sentinel default ("so existing figures render
        // exactly as they do today … no migration"); **that ruling is
        // SUPERSEDED by this owner decision (2026-08-18)**, made with the
        // rebuild cost known and accepted ("this is beta, our users will
        // survive"). Do not read #771's sentinel language as still binding.
        //
        // `choices` STILL lists the sentinel (`_spinOrUnspecified`) so a
        // promenade whose `where` is reset to `in`/`out`/`up`/`down` (where a
        // rotation sense is meaningless — mirroring how `destination` is
        // cleared alongside `singleFile`) can be driven back to "not stated"
        // rather than stuck holding a default it never earned. This makes
        // `mad_robin.who` and `promenade.direction` combine a concrete default
        // with a sentinel-admitting `choices` list. `mad_robin.who`
        // intentionally retains the manual Clear affordance because the
        // in-front pair is not always stated by an import;
        // `promenade.direction` reaches the sentinel only through the automatic
        // `where`-driven reset. See the Clear-button gating in
        // `figure_param_editors.dart`.
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: 'counterclockwise',
          choices: _spinOrUnspecified,
          allowManualClear: false,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      // `destination` and `direction` are NOT in this template — like
      // `destination` since v29, `direction`'s rendering needs conditional
      // silencing (silenced when `where=='across' &&
      // direction=='counterclockwise'`, matching the "partner promenade"
      // phrasing the maintainer's own examples use) that a flat
      // `renderTemplate` cannot express. Both display and canonical render
      // paths therefore build the full line in
      // `_displayBaseRenderers['promenade']` / the `forCanonical` block in
      // `renderer.dart`, not via this template's placeholder expansion.
      renderTemplate: '{who} {move} {where}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'roll_away',
      displayName: 'roll away',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s'),
        // ContraDB roll_away's `whom` (chooser_pairs_or_ones_or_twos): the
        // relationship being rolled away.
        'whom': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        // v41 (#2736): where the rolled dancer goes. A `choice`, not a
        // `direction`: `diagonally` is not in the shared direction vocabulary
        // (the display writes it "diagonally across"). Unstated by default,
        // so a figure stored before v41 states no direction.
        'where': ParamSpec(
          ParamKind.choice,
          defaultValue: ParamVocab.unspecified,
          choices: rollAwayWheres,
        ),
        // v41 (#2736): whether `who`, the dancer guiding the roll, sidesteps
        // across as the other rolls (on: the usual roll away) or stays put
        // (off: only the rolled dancer moves, "(W roll R, M stay put)" in the
        // Caller's Box). Defaults on, because that is what a roll away is
        // broadly taken to mean, so a figure stored before v41 without the
        // flag now reads as a half sashay (maintainer decision 1 on #2736).
        'halfSashay': ParamSpec(ParamKind.flag, defaultValue: true),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4),
      },
      // `{where}` renders nothing while `where` is unspecified, so every figure
      // stored before v41 keeps its canonical text. The display line (with
      // its half-sashay or stay-put clause) is `_displayBaseRenderers`'.
      renderTemplate: '{who} {move} {whom} {where}',
      goodBeats: [4],
    ),
    // --- Roadmap 2.4a: simple moves (PR1) ---
    // Additive ContraDB moves that fit the existing ParamKind set (no new
    // vocabulary). ContraDB params with "no default" (which force a chooser
    // selection in that editor) get sensible community defaults here, since
    // our ParamSpec requires one.
    const MoveDef(
      id: 'butterfly_whirl',
      displayName: 'butterfly whirl',
      params: {
        // v20 (#295): the whirling pair. TCB names it on 18/18 sampled lines
        // ("Partner butterfly whirl counterclockwise"; glossary: "TWO PEOPLE
        // face the same direction…"), while ContraDB models `beats` alone — so
        // the `unspecified` sentinel default keeps a ContraDB import, and every
        // figure stored before v20, asserting nothing.
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _pairOrUnspecified,
        ),
        // v20 (#295): TCB glossary — "…and ROTATE CLOCKWISE OR
        // COUNTERCLOCKWISE about a common center"; stated on 18/18 sampled
        // lines. No rotation AMOUNT param: TCB states one on only 4/18 lines
        // and neither ContraDB nor the glossary models it, so those lines stay
        // `custom` (prefer-custom) and `goodBeats` stays `[4]`.
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: ParamVocab.unspecified,
          choices: _spinOrUnspecified,
        ),
        'beats': _beats4,
      },
      renderTemplate: '{who} {move} {direction}',
      goodBeats: [4],
    ),
    const MoveDef(
      id: 'arch_and_dive',
      displayName: 'arch and dive',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'twos'),
        'beats': _beats4,
      },
      renderTemplate: '{who} {move}',
      searchKeywords: ['arch & dive'],
      goodBeats: [4],
    ),
    const MoveDef(
      id: 'california_twirl',
      displayName: 'California twirl',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'beats': _beats4,
      },
      renderTemplate: '{who} {move}',
      goodBeats: [4],
    ),
    // `star_through`: modeled on `california_twirl` — who + beats only, no
    // `balance` and no `hand` param. Per product decision star through now
    // mirrors california twirl exactly (aside from the name): its handedness is
    // role-fixed like california twirl, and it carries no balance (ContraDB does
    // not model star through, and CallersBox aligns it with california twirl).
    const MoveDef(
      id: 'star_through',
      displayName: 'star through',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'beats': _beats4,
      },
      renderTemplate: '{who} {move}',
      goodBeats: [4],
    ),
    const MoveDef(
      id: 'turn_as_couples',
      displayName: 'turn as couples',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'beats': _beats4,
      },
      renderTemplate: '{who} {move}',
      goodBeats: [4],
    ),
    // v40 (issue #770): a dancer turns out of the set and travels on the
    // outside. Every param admits the `unspecified` sentinel and defaults to
    // it, because The Caller's Box writes casts with every part optional
    // ("Cast back", "Ones cast down", "Men cast clockwise behind partner"),
    // and a default would claim a direction, distance or endpoint the source
    // did not state. The maintainer decided (2026-11-19) that this shape and
    // ECD's `ecd_cast` be one; `ecd_cast` takes this shape (ADR-006 §9.4),
    // and `cast_test.dart` pins that the two agree.
    //
    // "Cast off" is `down` with `places` 1 unless the line states a number:
    // the maintainer could see no difference between The Caller's Box's
    // "Cast off" ("ones peel down the outside into second place") and "cast
    // down one place". Whether the cast is assisted is deliberately NOT a
    // param: the glossary says it "depends on your community".
    const MoveDef(
      id: 'cast',
      displayName: 'cast',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        'direction': ParamSpec(
          ParamKind.choice,
          defaultValue: ParamVocab.unspecified,
          choices: [...castDirections, ParamVocab.unspecified],
        ),
        // v41 (survey batch F): 0 is a loop, a cast that comes back to its
        // own place ("role1s loop right"), shown as "cast right" with no
        // "back" (the maintainer, 2026-12-12).
        'places': ParamSpec(
          ParamKind.places,
          defaultValue: ParamVocab.unspecified,
          choices: [ParamVocab.unspecified],
          zeroPlace: true,
        ),
        // Who the cast goes around ("cast around neighbor").
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        'destination': ParamSpec(
          ParamKind.choice,
          defaultValue: ParamVocab.unspecified,
          choices: [...castDestinations, ParamVocab.unspecified],
        ),
        'beats': _beats4,
      },
      // Canonical (search and dedupe) line. Every unstated slot renders empty.
      // The display wording ("cast back", "cast back right", "around …",
      // "to …") is the renderer's.
      renderTemplate: '{who} {move} {direction} {places} {whom} {destination}',
      // Not `loop` (a cast of 0 places, v41): a search keyword is rewritten
      // to the move's name, so "loop" would find every cast, and a loop's
      // canonical text has no word that sets it apart (the agent's call, as
      // for give & take's `take`).
      searchKeywords: ['cast off', 'cast down', 'cast up', 'cast back'],
      // The beats of the 1,481 casts read from the 1,563 public Caller's Box
      // dances that mention one (2026-11-19): 4 on 1,018, 8 on 191, 2 on 128,
      // 3 on 75, 6 on 46, and no other count above 3.
      goodBeats: [2, 3, 4, 6, 8],
    ),
    const MoveDef(
      id: 'stand_still',
      displayName: 'stand still',
      params: {'beats': ParamSpec(ParamKind.beats, defaultValue: 8)},
      renderTemplate: '{move}',
      // No goodBeats: any in-domain beat count (0..64) is accepted without a
      // warning. ContraDB's "beats >= 1" min-rule isn't expressible in the
      // list-based goodBeats model and is not enforced here.
    ),
    const MoveDef(
      id: 'slide_along_set',
      displayName: 'slide along set',
      params: {
        'slide': ParamSpec(
          ParamKind.choice,
          defaultValue: 'left',
          choices: ['left', 'right'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 2),
      },
      renderTemplate: '{move} {slide}',
      goodBeats: [2],
    ),
    // v40: one group sidesteps while the others stay or dance something else
    // ("Men shift left", "Twos shift up"). `slide_along_set` is everyone
    // sliding as couples, so The Caller's Box's bare "Shift left" stays that
    // move; a shift reads only when the line names who.
    MoveDef(
      id: 'shift',
      displayName: 'shift',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role1s',
          choices: _shiftWhoChoices,
        ),
        'direction': const ParamSpec(
          ParamKind.choice,
          defaultValue: 'left',
          choices: _shiftDirections,
        ),
        'beats': _beats4,
      },
      renderTemplate: '{who} {move} {direction}',
      // The beats of the 117 shifts read from the 1,427 public Caller's Box
      // dances that mention a shift (fetched 2026-11-24): 4 on 59, 8 on 27, 6
      // on 21, 2 on 7, 3 on 2, and 1 on a line that gives none.
      goodBeats: [2, 4, 6, 8],
    ),
    const MoveDef(
      id: 'mad_robin',
      displayName: 'mad robin',
      params: {
        // ContraDB `subject_pair`: which pair steps IN FRONT first
        // (`madRobinWords` renders "<who> in front"). A DIFFERENT concept from
        // `whom` below — do not conflate them.
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role2s',
          choices: _dancerOrUnspecified,
          // TCB does not always state the in-front pair, so users may clear
          // the concrete default back to the explicit unspecified sentinel.
        ),
        // ContraDB `once_around`/`circling`: how far you travel around
        // (1.0 == 360°, ContraDB's default). TCB writes "1 & 1/2" / "1/2".
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 1.0),
        // v20 (#295): TCB glossary — "a CLOCKWISE mad robin begins with the
        // left-hand person going in front"; stated on 24/24 sampled lines.
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: ParamVocab.unspecified,
          choices: _spinMirrorOrUnspecified,
        ),
        // v20 (#295): TCB's "around <whom>" — the pair you travel around. TCB
        // glossary: "you travel in an oval AROUND THE PERSON AT YOUR SIDE…
        // **Who you go around is listed**"; stated on 24/24 sampled lines.
        // ContraDB has no slot for it, hence the `unspecified` sentinel.
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _pairOrUnspecified,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 6),
        mirrorCenterParam: _mirrorCenter,
      },
      renderTemplate: '{who} {move} {travel} {direction} {whom}',
      goodBeats: [6, 8],
    ),
    const MoveDef(
      id: 'revolving_door',
      displayName: 'revolving door',
      params: {
        // The dancers who take hands and lead the figure. Canonically the
        // ladles (role2s) — they take right hands and drop off partners on the
        // far side (verified: ContraDB #2443 + libfigure `revolving door`; and
        // the TCB decomposition's "Women allemande right", women → role2s).
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
        // Canonical revolving door takes RIGHT hands (partner star promenade →
        // women allemande right). ContraDB models this move's hand as a param;
        // the community-canonical value is right.
        'hand': ParamSpec(ParamKind.handedness, defaultValue: 'right'),
        // Whom the leaders drop off on the other side — their partners.
        'whom': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {hand} {whom}',
      goodBeats: [8],
    ),
    // v26 (#843): `who` names the dancer you PICK UP on the side (TCB's
    // reading, per the owner's 2026-08-06 ruling) — NOT the pair with a hand in
    // the center. The `hand` param was removed with this ruling: it described
    // the center pair while rendering as though it qualified `who`.
    //
    // v41 (#2789): the center pair and its hand have their own params, so the
    // hand is attached to the dancers who hold it. The Caller's Box `(WR)`
    // cell and ContraDB's `who` + `hand` fill them; a ContraDB figure states no
    // pick-up relationship, so it stores `who: unspecified` (which the
    // display leaves out) while `role1s` stays the default. Neither param is
    // in `renderTemplate`: they show in the display's trailing clause but not
    // in canonical (search and dedupe) text — the maintainer's decision 5 on
    // #2789. See the v41 entry in `docs/design/figure-taxonomy.md`.
    const MoveDef(
      id: 'star_promenade',
      displayName: 'star promenade',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role1s',
          choices: _dancerOrUnspecified,
        ),
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 0.5),
        'center': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        'centerHand': ParamSpec(
          ParamKind.handedness,
          defaultValue: ParamVocab.unspecified,
          choices: _handOrUnspecified,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4),
      },
      renderTemplate: '{who} {move} {travel}',
      goodBeats: [4],
    ),
    // Issue #295: `orbit` is a first-class move. The fused `allemande_orbit`
    // (X allemande while Y orbits) was RETIRED at taxonomy v19 and its stored
    // figures migrated to `meanwhile[allemande, orbit]` (CompendiumDatabase
    // schema v18). TCB writes the orbit side standalone, e.g. "Men orbit
    // clockwise 1/2" / "Women orbit counterclockwise 1/2" (ContraDB has no
    // standalone orbit — only the combined allemande orbit — so TCB is the
    // source). `direction` reuses the EXISTING `ParamKind.spinDirection`
    // (clockwise/counterclockwise); `travel` is the orbiter's turn fraction,
    // defaulting to 0.5 to match the old fused `outer`.
    const MoveDef(
      id: 'orbit',
      displayName: 'orbit',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s'),
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: 'clockwise',
        ),
        'travel': ParamSpec(ParamKind.rotation, defaultValue: 0.5),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {direction} {travel}',
      goodBeats: [8],
    ),
    // --- Roadmap 2.4a: dancer-interaction moves (PR2) ---
    // Additive ContraDB moves that fit the existing ParamKind set (no new
    // vocabulary). ContraDB "no default" choosers get sensible community
    // defaults, since ParamSpec.defaultValue is required.
    // --- v22: the UNIFIED gate (was ContraDB `gate` + TCB `rotation_gate`) ---
    //
    // ONE move carrying a direction, a duration and an ENDING FACING, per the
    // maintainer ruling. The v15 premise that "the two gate vocabularies are
    // disjoint" rested on a misreading of libfigure that is corrected here:
    // ContraDB's `face` is not a travel direction, it is the ending facing, so
    // the two sources were never in conflict — they state COMPLEMENTARY halves
    // of the same figure. ContraDB says how the gate ENDS and never states an
    // amount; TCB says which way and HOW FAR it turns and never states a
    // facing. Every slot therefore defaults to the `unspecified` sentinel: each
    // source fills only what it actually states, and the user corrects the
    // rest.
    //
    // libfigure (github.com/contradb/contra @ master):
    //   figure.js:844  // 'ones gate twos' means: ones, extend a hand to twos -
    //                  // twos walk forward, ones back up, orbiting around the
    //                  // joined hands
    //   figure.js:841  words(ssubject, smove, sobject, "to face", sgate_face)
    //   param.js:711   {up:"up the set", down:"down the set",
    //                   in:"into the set", out:"out of the set"}
    //   chooser.js:114 chooser_pair = [gentlespoons, ladles, ones, twos,
    //                   first corners, second corners]   <- never neighbors/partners
    //
    // ⚠️ THE TRAP THAT CAUSED THE ORIGINAL MISREADING — do not fall into it
    // again. `param.js:714` declares the param as:
    //     defineParam("gate_face", { name: "face", ui: "chooser_gate_direction", … })
    // The `ui:` value is a UI-WIDGET HINT, not the param's meaning. Reading
    // "chooser_gate_direction" as "this is a direction of travel" is exactly how
    // "which way `who` orbits `whom`" got written into this file and then copied
    // into the v15 and v16 version-history entries. The param's `name` is
    // "face", it renders after the literal words "to face", and its value
    // strings are facings. Trust `name` + `words()` + the value strings; treat
    // `ui:` as presentation only.
    const MoveDef(
      id: 'gate',
      displayName: 'gate',
      params: {
        // ContraDB `subject_pair`: the side that EXTENDS THE HAND AND BACKS UP
        // (figure.js:844). NOT the orbiting side — the mover is `whom`.
        // ContraDB's own `chooser_pair` domain is role-sides only
        // (gentlespoons/ladles/ones/twos/corners — never `partners`/
        // `neighbors`), which is precisely why TCB's relationship subject
        // cannot live here; see `pair` below.
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        // ContraDB `object_pairs_or_ones_or_twos`: the side that WALKS FORWARD.
        // TCB states the same thing in its "(ones forward)" parenthetical.
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        // v22: the PAIRING the gate is danced with — TCB's subject ("Neighbor
        // gate…", "Partner gate…", "N2 neighbor gate…", "Shadow gate…"). A
        // THIRD axis: it names who you gate WITH, not which of you moves, so
        // folding it into `who` would silently reinterpret every TCB-imported
        // gate as a claim about which side backs up. ContraDB has no slot for
        // it. Directly precedented by `mad_robin.whom` (v20), which exists for
        // the same reason.
        'pair': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _pairOrUnspecified,
        ),
        // TCB rotation qualifier, including the two-couple `mirror` gate. A
        // dedicated choice; see `_gateDirectionOrUnspecified` for why it is
        // not a ParamKind.spinDirection. ContraDB models no rotation sense.
        'direction': ParamSpec(
          ParamKind.choice,
          defaultValue: ParamVocab.unspecified,
          choices: _gateDirectionOrUnspecified,
        ),
        // Turn fraction in full turns (1/2 -> 0.5, 3/4 -> 0.75, 1 -> 1.0,
        // "1 & 1/4" -> 1.25). A ParamKind.rotation that opts into the
        // `unspecified` sentinel (see ParamSpec.validate; so, since v39, do
        // the fraction `amount` params): ContraDB's gate has
        // no amount param at all, so any numeric default would fabricate one
        // for every ContraDB import.
        'travel': ParamSpec(
          ParamKind.rotation,
          defaultValue: ParamVocab.unspecified,
          choices: [ParamVocab.unspecified],
        ),
        // The facing the gate ENDS in — ContraDB `gate_face`, authored and
        // STORED (v22). Previously derived at render time from a nominal `in`
        // start orientation, which is wrong after any orientation-changing
        // figure: a 1/2 gate following a down-the-hall ends facing UP, but the
        // derivation always claimed `out`. A start-relative rule cannot yield
        // an absolute cardinal without simulating the preceding choreography,
        // so the derivation is withdrawn and the value is stored instead.
        'endFacing': ParamSpec(
          ParamKind.choice,
          defaultValue: ParamVocab.unspecified,
          choices: _gateFacingOrUnspecified,
        ),
        // ContraDB pins 8 (`beats_8`); TCB is variable and layers the source
        // line's own count on top. The default applies only to a beats-absent
        // line.
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      // Canonical (byte-stable) line. Every `unspecified` slot renders empty
      // and the runs collapse, so a ContraDB gate reads "ones gate neighbors
      // up" and a TCB gate reads "neighbors gate mirror once" — each
      // byte-identical to what its own predecessor move produced, which keeps
      // dedupe/FTS text stable across the merge. `who` and `pair` both precede
      // the move name because they are alternative grammatical subjects (a
      // source fills one or the other, never both). The display renderer
      // rewords `mirror` ahead of the move name and expands `endFacing` into
      // ContraDB's "to face …" clause (see renderer.dart
      // `_displayBaseRenderers`); canonical stays template-driven.
      renderTemplate:
          '{who} {pair} {move} {whom} {direction} {travel} {endFacing}',
      searchKeywords: ['rotation gate', 'mirror gate'],
      // ContraDB pins 8. TCB's 24,107-dance corpus attests 8x122, 4x33, 6x15,
      // 2x13 and 3x3 across its 186 gate lines.
      //
      // `3` was checked before being included, since a spurious `goodBeats`
      // entry quietly weakens the atypical-beat warning for everyone. All three
      // lines (TCB #6819, #20257, #19476) are the SAME real pattern — a 6-beat
      // compound split evenly into 3 + 3:
      //     (6) Modified right and left through with partner:
      //          (3) Pass through across (NR)
      //          (3) Partner gate counterclockwise 1/2
      // Not truncation or a typo, and our own importer emits those children
      // with those beats (the compound-children rule, #295/PR #712) — so
      // excluding `3` would fire a warning on real imported data.
      goodBeats: [2, 3, 4, 6, 8],
    ),
    const MoveDef(
      id: 'give_and_take',
      displayName: 'give & take',
      params: {
        // chooser_role: the giving role.
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role1s',
          choices: ['role1s', 'role2s'],
        ),
        'whom': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        // `give` == false is ContraDB's "take only". Like other beat-shaping
        // flags (roll_away.halfSashay, forward_and_back.goBack) it is not a render
        // token; the give/take wording is a display nuance, not canonical text.
        'give': ParamSpec(ParamKind.flag, defaultValue: true),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {whom}',
      // No bare `take` keyword: `canonicalizeMoveSearchText` would rewrite
      // every query containing the word (e.g. "take hands four") to
      // "give & take …", so it would find every give & take too. The search
      // still matches the words as typed, so the prose is found either way,
      // and any row whose canonical text holds "give & take" already holds
      // the token `take`, so a bare query needs no rewrite to find it.
      searchKeywords: ['give and take'],
      // ContraDB range is give -> 4-8, take-only -> 2-4. Issue #634's
      // real-render fixtures confirm take-only at BOTH ends of that range (2
      // beats: The Erik Effect #570; 4 beats: Green Lake Twirl #548), so `2`
      // joins the prior two canonical counts (4 = take only, 8 = give & take).
      goodBeats: [2, 4, 8],
    ),
    const MoveDef(
      id: 'pull_by',
      displayName: 'pull by',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        'balance': ParamSpec(ParamKind.flag, defaultValue: false),
        'where': ParamSpec(
          ParamKind.direction,
          defaultValue: ParamVocab.unspecified,
          choices: [...ParamVocab.directions, ParamVocab.unspecified],
        ),
        'hand': ParamSpec(
          ParamKind.handedness,
          defaultValue: 'right',
          choices: _sideOrMirror,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 2),
        mirrorCenterParam: _mirrorCenter,
      },
      renderTemplate: '{who} {move} {where} {hand}',
      searchKeywords: ['pull by dancers', 'pull by direction'],
      goodBeats: [2, 4],
    ),
    const MoveDef(
      id: 'cross_trails',
      displayName: 'cross trails',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        // Available for %S dialect injection (cf. pass_through/shoulder_round);
        // intentionally not a render token.
        'shoulder': ParamSpec(ParamKind.shoulder, defaultValue: 'right'),
        'who2': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4),
      },
      renderTemplate: '{who} {move} {where} {who2}',
      searchKeywords: ['cross trail'],
      goodBeats: [4],
    ),
    // --- Roadmap 2.4a: choice-enum moves (PR3) ---
    // Additive ContraDB moves whose variants are move-specific enums
    // (ParamKind.choice). Secondary modifiers — enders, figure-8 `where`,
    // embedded custom text (contra_corners/turn_alone), the who-coupled
    // `moving`, and the single-dancer `lead` — are structured params but NOT
    // render-template tokens: the terse canonical line carries the identifying
    // phrase, while these are surfaced by the verbose/dialect renderer
    // (design-doc TODO) and structural search. Swing's `prefix` follows the
    // same "no literal sentinel words" rule (its `none` renders to nothing)
    // even though it is now a render-template token (see the swing MoveDef);
    // several of the choices below likewise include a "none"/unspecified value.
    const MoveDef(
      id: 'down_the_hall',
      displayName: 'down the hall',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'everyone'),
        'ender': ParamSpec(
          ParamKind.choice,
          defaultValue: 'turnCouple',
          choices: _downTheHallEnders,
        ),
        hallFaceWhomParam: _hallFaceWhom,
        'facing': ParamSpec(
          ParamKind.choice,
          defaultValue: 'forward',
          choices: ['forward', 'forwardThenBackward', 'backward'],
        ),
        // Who moves; ContraDB couples this to `who` (everyone <-> all).
        'moving': ParamSpec(
          ParamKind.choice,
          defaultValue: 'all',
          choices: ['all', 'center', 'outsides'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {facing}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'up_the_hall',
      displayName: 'up the hall',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'everyone'),
        'ender': ParamSpec(
          ParamKind.choice,
          defaultValue: 'circle',
          choices: _downTheHallEnders,
        ),
        hallFaceWhomParam: _hallFaceWhom,
        'facing': ParamSpec(
          ParamKind.choice,
          defaultValue: 'forward',
          choices: ['forward', 'forwardThenBackward', 'backward'],
        ),
        'moving': ParamSpec(
          ParamKind.choice,
          defaultValue: 'all',
          choices: ['all', 'center', 'outsides'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {facing}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'zig_zag',
      displayName: 'zig zag',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'slide': ParamSpec(
          ParamKind.choice,
          defaultValue: 'left',
          choices: ['left', 'right'],
        ),
        // Default "none": structured, not a render token.
        'ender': ParamSpec(
          ParamKind.choice,
          defaultValue: 'none',
          choices: ['none', 'ring', 'allemande'],
        ),
        // v41 (#2705): how many places the weave travels. Each place beyond
        // the first adds one more alternating zig or zag to the display line
        // ("zig left zag right zig left"). A concrete `1`, not the sentinel,
        // so every figure stored before v41 reads as it did (maintainer
        // decision 1 on the issue); at most 5 (decision 5, tentative).
        // Also half a place (#2919, the same v41): a Caller's Box "veer", one
        // slide and no zag, stored as the number 0.5 ([halfPlaceValue]) and
        // shown "veer left with partner". Canonical text is unchanged.
        'places': ParamSpec(
          ParamKind.places,
          defaultValue: 1,
          maxPlaces: 5,
          halfPlace: true,
        ),
        // v41 (#2705): who the dancers end up facing, "to third neighbors".
        // The full dancer-set domain with the sentinel default, as
        // `promenade.destination` (decision 2); dropped from the line while
        // unstated. Neither new param reaches canonical text (decision 4):
        // `renderTemplate` below is unchanged.
        'destination': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _dancerOrUnspecified,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 6),
      },
      renderTemplate: '{who} {move} {slide}',
      // A veer (half a place, #2919) is 2 beats: 33 of the Caller's Box's 36
      // are (maintainer, 2026-12-12; rejected: keeping 6, and 4). Every whole
      // count of places keeps the flat 6. `goodBeats` stays [6]: a count the
      // rule below derives is never atypical (`Taxonomy.validateFigure`), so
      // a 2-beat veer does not warn, and a 2-beat whole zig zag still does.
      goodBeats: [6],
      // A rule, not `byValue`: a const map cannot key on a double.
      paramBeats: ParamBeats(
        param: 'places',
        byValue: {},
        rules: [
          ParamBeatsRule({'places': halfPlaceValue}, 2),
        ],
      ),
    ),
    // v39: a zig zag's path without hands, the dancers arcing out of the set
    // past `travel` couples and back in on the side they started. Not in
    // ContraDB or The Caller's Box: its params, defaults and wording are those
    // of the maintainer's figure of their own of that name, added at their
    // request, with `travel` a plain number rather than places. `goodBeats` is
    // the author's, from that figure's 8 default beats. `travel`
    // counts couples passed, not places around a ring, so it renders as the
    // digits alone ("around 2").
    const MoveDef(
      id: 'starburst',
      displayName: 'starburst',
      params: {
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: 'counterclockwise',
        ),
        'travel': ParamSpec(ParamKind.number, defaultValue: 1),
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s'),
        'whom': ParamSpec(ParamKind.dancerPair, defaultValue: 'partners'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate:
          '{move} {direction} around {travel}, {who} lead {whom} out of the set',
      searchKeywords: ['dolphin loop'],
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'slice',
      displayName: 'slice',
      params: {
        'slice': ParamSpec(
          ParamKind.choice,
          defaultValue: 'left',
          choices: ['left', 'right'],
        ),
        'by': ParamSpec(
          ParamKind.choice,
          defaultValue: 'couple',
          choices: ['couple', 'dancer'],
        ),
        'return': ParamSpec(
          ParamKind.choice,
          defaultValue: 'straight',
          choices: ['straight', 'diagonal', 'none'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{move} {slice} {by} {return}',
      // ContraDB sliceGoodBeats/sliceChange: `beats === (return === 'none' ? 4
      // : 8)` — a returning slice (straight/diagonal) is 8 beats, no return 4.
      goodBeats: [4, 8],
      paramBeats: ParamBeats(
        param: 'return',
        byValue: {'straight': 8, 'diagonal': 8, 'none': 4},
      ),
    ),
    const MoveDef(
      id: 'contra_corners',
      displayName: 'contra corners',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'ones'),
        // Half a contra corners (v41, #2847): `Ones turn contra corners 1/2`
        // in The Caller's Box. Only half and full: the corpus writes no other
        // fraction, and without `other` there is no amount param to state.
        // Declared after `who` so the editor shows it inline (its first
        // three params); `beats`, last as on every move, goes behind "More
        // options", as a figure 8's does.
        // Stored only while half (see [contraCornersFractionParam]), so a
        // full contra corners carries no key an older build would reject.
        contraCornersFractionParam: ParamSpec(
          ParamKind.fraction,
          defaultValue: 'full',
          choices: ['half', 'full'],
        ),
        // Embedded turning-figure text; structured (the value humanizer would
        // mangle free-text case), surfaced by the verbose renderer.
        'custom': ParamSpec(ParamKind.text, defaultValue: ''),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 16),
      },
      // `{fraction}` renders `halfway` for half and nothing for full, on the
      // canonical path too (see the renderer's `contra_corners` slot), so a
      // full contra corners keeps its canonical text: `ones contra corners`.
      renderTemplate: '{who} {move} {fraction}',
      // Half the figure, half the beats: a full contra corners is 16 (the
      // ContraDB default) and half of one 8, as figure 8's fraction does.
      goodBeats: [8, 16],
      paramBeats: ParamBeats(
        param: contraCornersFractionParam,
        byValue: {'half': 8, 'full': 16},
      ),
    ),
    const MoveDef(
      id: 'turn_alone',
      displayName: 'turn alone',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'everyone'),
        'custom': ParamSpec(ParamKind.text, defaultValue: ''),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4),
      },
      renderTemplate: '{who} {move}',
      // ContraDB turnAlone uses goodBeatsMinMaxFn(0, 4) — a pure 0..4 range
      // with no driver param and no `change` function, so beats are NOT
      // param-value-dependent. Left unset (any in-domain count accepted); no
      // paramBeats (nothing discrete to derive).
    ),
    const MoveDef(
      id: 'figure_8',
      displayName: 'figure 8',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'ones'),
        // Default "above" (v38): the mode in both ContraDB and The Caller's Box.
        // "none" stays a valid stored value ("no direction stated").
        'where': ParamSpec(
          ParamKind.choice,
          defaultValue: 'above',
          choices: ['none', 'above', 'below', 'across'],
        ),
        // Single-dancer lead (ContraDB "first ladle" = ones' role2).
        'lead': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'onesRole2',
          choices: _singleDancers,
        ),
        'fraction': ParamSpec(ParamKind.fraction, defaultValue: 'half'),
        // The amount an `other` fraction states (v39, #2120): read only while
        // the fraction is `other`. See [fractionAmountParam] for why it is a
        // sibling param and not a numeric fraction.
        fractionAmountParam: ParamSpec(
          ParamKind.rotation,
          defaultValue: ParamVocab.unspecified,
          choices: [ParamVocab.unspecified],
        ),
        // A double figure 8: `who` lead it between the other pair and that
        // pair casts the mirror way round the outside. Wording only (display
        // line); canonical text and beats are untouched. Stored only while
        // true (see [figure8DoubleParam]), so a figure 8 that is not double
        // carries no key an older build would reject.
        figure8DoubleParam: ParamSpec(ParamKind.flag, defaultValue: false),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {fraction} {move}',
      // ContraDB figure8GoodBeats: `beats === half_or_full * 16` (an exact
      // equality, and figure8Change auto-sets it on a fraction flip): half
      // (0.5) -> 8, full (1.0) -> 16. The same 16 a full amount carries past
      // `full` for an `other` fraction's stated amount (v39): 1½ -> 24.
      // ContraDB itself has no amount beyond full, so that rule is ours.
      goodBeats: [8, 16],
      paramBeats: ParamBeats(
        param: 'fraction',
        byValue: {'half': 8, 'full': 16},
        beatsPerAmount: 16,
      ),
    ),
    const MoveDef(
      id: 'poussette',
      displayName: 'poussette',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s'),
        'whom': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'fraction': ParamSpec(ParamKind.fraction, defaultValue: 'half'),
        // The amount an `other` fraction states (v39, #2120): read only while
        // the fraction is `other`. See [fractionAmountParam] for why it is a
        // sibling param and not a numeric fraction.
        fractionAmountParam: ParamSpec(
          ParamKind.rotation,
          defaultValue: ParamVocab.unspecified,
          choices: [ParamVocab.unspecified],
        ),
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: 'clockwise',
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 6),
      },
      renderTemplate: '{who} {move} {whom} {fraction} {direction}',
      // ContraDB poussetteGoodBeats is a RANGE, `6 <= beats/(2*half_or_full) <=
      // 8` (half -> 6-8, full -> 12-16), and — unlike figure_8/hey — poussette
      // has NO `change` function, so ContraDB never auto-recomputes its beats
      // on a fraction flip. There is no single canonical per-value count, so no
      // paramBeats: beats stay on the flat default (6) unless set manually. The
      // two disjoint ranges also can't be expressed by the list-based goodBeats.
    ),
    const MoveDef(
      id: 'rory_o_more',
      displayName: "Rory O'More",
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'everyone',
          choices: ['everyone', 'role1s', 'role2s', 'centers', 'ones', 'twos'],
        ),
        'balance': ParamSpec(ParamKind.flag, defaultValue: true),
        'slide': ParamSpec(
          ParamKind.choice,
          defaultValue: 'right',
          choices: ['left', 'right'],
        ),
        // v40: who slides two places, across the set, while the others slide
        // one (The Caller's Box #1797, "Leap of Faith": "Slide left, women
        // slide two places"). `unspecified`, the default, is the ordinary
        // slide. The maintainer chose the param and its choices (2026-11-24):
        // the two roles and the `ends` of the wave, not `centers` and not
        // `everyone`. Display-only, like a hall's ender: the canonical
        // template leaves it out, so stored canonical text is unchanged.
        // Stored only while it names dancers ([roryTwoPlacesParam]).
        roryTwoPlacesParam: ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: [ParamVocab.unspecified, 'role1s', 'role2s', 'ends'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {slide}',
      searchKeywords: ['rory o more', 'rory'],
      // ContraDB roryOMoreGoodBeats/roryOMoreChange: `beats === (balance ? 8 :
      // 4)` — a balanced Rory O'More is 8 beats, without the balance 4.
      goodBeats: [4, 8],
      paramBeats: ParamBeats(param: 'balance', byValue: {true: 8, false: 4}),
    ),
    // --- Roadmap 2.4a: places family (PR4) ---
    // Moves whose travel is measured in "places" around a ring/star
    // (ParamKind.places, int 1..10; circle and star may also leave it
    // unstated, v39). Each move keeps a simple typical-beats
    // list in goodBeats, but ContraDB's *conditional* rules — square through's
    // 2-4 place restriction and the moves' param-dependent places/beats ratios
    // — are intentionally not encoded/enforced (they can't be captured by the
    // list model without false warnings; cf. poussette). box_circulate is
    // intentionally NOT here: it carries no places param (ContraDB lists it
    // under moveCaresAboutPlaces only for angle display).
    //
    // No paramBeats for the places family: ContraDB derives beats from a
    // continuous RATIO on the places-as-angle encoding (circleGoodBeats /
    // starGoodBeats / facingStarGoodBeats: `angle/beats === 45`, i.e. one place
    // per two beats) plus a special RANGE case (270deg / 3 places accepted at
    // 6-8 beats), and square_through has its own multi-param expected-beats
    // formula. That is a ratio/range over an int 1..10 domain, not a discrete
    // per-value count, so it can't populate a clean paramBeats map — deferred.
    const MoveDef(
      id: 'circle',
      displayName: 'circle',
      params: {
        'direction': ParamSpec(
          ParamKind.choice,
          defaultValue: 'left',
          choices: ['left', 'right'],
        ),
        // v39: a dance may leave the distance unstated (the sentinel renders
        // as nothing: "circle left"). The default stays 3, so a figure that
        // omits the param, and a new one in the editor, still read 3 places.
        'places': ParamSpec(
          ParamKind.places,
          defaultValue: 3,
          choices: [ParamVocab.unspecified],
        ),
        // Issue #634: ContraDB free text occasionally renders a single-file
        // circulation around the ring as "promenade single file around the
        // circle N places" (real render: Travels with Rick and Kim #455) — a
        // single-file circle, not the `promenade` move (no separate
        // `circle_left` id exists in this taxonomy; `direction` already covers
        // left/right). A canonical render token since taxonomy v27 (issue
        // #749 / #840): display renders prefix "single file circle {left|right}
        // N places"; canonical emits "single file promenade {left|right} N
        // places (circle, {clockwise|counterclockwise})".
        //
        // v30 (#989): both paths used to substitute `left`→"clockwise" /
        // `right`→"counterclockwise" so the rendered word matched contra
        // convention (circling left travels clockwise) instead of the stored
        // token. That substitution is REMOVED — `direction` now renders its
        // raw `left`/`right` value like every other move's `direction` param,
        // for display consistency with the rest of the app. The spin word is
        // NOT dropped: it moves into the canonical parenthetical (`(circle,
        // clockwise)`), mirroring how "(circle)" alone already exists solely to
        // keep "circle" a matchable FTS token — this widens that same device to
        // also keep the TCB source's own wording ("single file promenade
        // clockwise …") searchable, since the recognizer that stores
        // `direction:'left'` for it is `_singleFileCircleRecognizer` in
        // `callersbox_figure_dialect.dart`.
        'singleFile': ParamSpec(ParamKind.flag, defaultValue: false),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        // v41 (#3022): who circles, when it is not the whole set. Last, so the
        // editor shows it under "More options". Stored and displayed only
        // while it is not `everyone`, and not in `renderTemplate`, so
        // canonical text is unchanged (a petronella's `who` works the same).
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'everyone'),
      },
      renderTemplate: '{move} {direction} {places}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'star',
      displayName: 'star',
      params: {
        // ContraDB forces a hand selection (no default); the
        // editor offers 'left'.
        'hand': ParamSpec(ParamKind.handedness, defaultValue: 'left'),
        // v39: may be left unstated, as `circle.places` may.
        'places': ParamSpec(
          ParamKind.places,
          defaultValue: 4,
          choices: [ParamVocab.unspecified],
        ),
        // grip is a canonical render token since taxonomy v27 (issue #749):
        // emitted in ALL render paths (render / renderVerbose / renderSummary /
        // renderCanonical) as a " - wrist grip - " / " - hands across - " clause
        // (ContraDB `starWords` parity); with no count to lead into (places
        // unstated, v39) the closing dash is dropped. 'none' is the unspecified
        // value — no
        // clause in any render path. The FTS inclusion makes stars searchable
        // by "wrist grip" or "hands across".
        'grip': ParamSpec(
          ParamKind.choice,
          defaultValue: 'none',
          choices: ['none', 'wristGrip', 'handsAcross'],
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
        // v41 (#3022): who stars, as `circle.who`.
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'everyone'),
      },
      renderTemplate: '{move} {hand} {places}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'facing_star',
      displayName: 'facing star',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'ones'),
        'direction': ParamSpec(
          ParamKind.spinDirection,
          defaultValue: 'clockwise',
        ),
        'places': ParamSpec(ParamKind.places, defaultValue: 3),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {direction} {places}',
      goodBeats: [8],
    ),
    const MoveDef(
      id: 'square_through',
      displayName: 'square through',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'partners'),
        'who2': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'balance': ParamSpec(ParamKind.flag, defaultValue: true),
        'hand': ParamSpec(ParamKind.handedness, defaultValue: 'right'),
        // ContraDB restricts to 2-4 places; that restriction is typical-only
        // (the domain stays the full 1..10), not enforced.
        'places': ParamSpec(ParamKind.places, defaultValue: 2),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move} {places}',
      goodBeats: [8, 16],
    ),
    // --- Roadmap 2.4a: hey / wave family (PR5) — completes the 2.4a set ---
    // The heys and wave-formations. All fit the existing ParamKind set (no new
    // vocabulary). ContraDB attaches rich "words" functions and editor-only
    // auto-beat recomputation to these; we keep the identifying phrase in the
    // canonical template and hold the descriptive modifiers (ricochet flags,
    // hey length, direction, wave in/out/balance flags, ocean-wave hands) as
    // structured params for the verbose renderer + structural search. ContraDB
    // conditional beat rules aren't encoded (goodBeats carries a simple typical
    // list or is omitted, cf. poussette).
    const MoveDef(
      id: 'hey',
      displayName: 'hey',
      params: {
        // Who passes first (ContraDB ladles -> role2s). A pair (one role, one
        // couple, or first or second corners: the renderer's `_pairTokens`)
        // passes in the center; anyone else (`partners`, `neighbors` …) on the
        // ends.
        'pass1': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
        // Full set of ContraDB named hey-length durations. The dynamic
        // dancer%%N meeting *target* is now captured by `meetTarget` (issue
        // #576); `length` retains only the meeting *count* (partial → 1st/2nd
        // meeting). Ordered ahead of `pass2` because callers almost always set
        // the hey length, whereas `pass2` usually stays 'unspecified' —
        // surfacing length in the inline (first-3) fields saves a trip into
        // "More options".
        'length': ParamSpec(
          ParamKind.choice,
          defaultValue: 'half',
          choices: ['lessThanHalf', 'half', 'betweenHalfAndFull', 'full'],
        ),
        // issue #576: which pair you run the hey until you meet. On the two
        // partial lengths (`lessThanHalf`/`betweenHalfAndFull`) the hey stops
        // short, at that meeting. On `half` and `full` (v42, the maintainer,
        // 2026-12-29) every pass is danced and the dancers end facing them.
        // ContraDB's `dancer%%N` meeting target (chooser_pairz); default
        // `unspecified` keeps existing data + beat math byte-stable (the
        // renderer only names the target when set; beats stay driven by
        // `length`). Ordered right after `length` so the editor can surface it
        // inline the moment a partial length is chosen.
        'meetTarget': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _heyMeetTargetChoices,
        ),
        'shoulder': ParamSpec(ParamKind.shoulder, defaultValue: 'right'),
        // Who passes second, in the other place, or 'unspecified' (ContraDB
        // chooser_pairz_or_unspecified).
        'pass2': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _heyPass2Choices,
        ),
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        // Four ricochet flags: (1st/2nd time) x (a pair / the pair opposite
        // it). `rico1` and `rico3` are the pair in `pass1`, else the one in
        // `pass2`, else whoever passes first; `rico2` and `rico4` are the
        // others (`FigureRenderer.heyRicochetDancers`).
        // Structured; kept for fidelity per the approved reduced model.
        'rico1': ParamSpec(ParamKind.flag, defaultValue: false),
        'rico2': ParamSpec(ParamKind.flag, defaultValue: false),
        'rico3': ParamSpec(ParamKind.flag, defaultValue: false),
        'rico4': ParamSpec(ParamKind.flag, defaultValue: false),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{pass1} {move} {shoulder}',
      // ContraDB heyChange/heyGoodBeats: beats = heyLengthMeetTimes(length)*8,
      // where parseHeyLength maps half/lessThanHalf -> 1 meeting and
      // full/betweenHalfAndFull -> 2. So the four named lengths collapse into
      // two beat groups: {lessThanHalf, half} -> 8, {betweenHalfAndFull,
      // full} -> 16.
      goodBeats: [8, 16],
      paramBeats: ParamBeats(
        param: 'length',
        byValue: {
          'lessThanHalf': 8,
          'half': 8,
          'betweenHalfAndFull': 16,
          'full': 16,
        },
      ),
    ),
    // v36: the four-dancer circular hey. ADR-006 §7.4 is the starting point,
    // but this is defined for contra on its own terms (ADR-006 §2: ECD owns
    // its definitions), so ECD's `whom` and `slow` are not carried over. `who`
    // is the group that passes first, mirroring `square_through.who`.
    // `changes` counts the passes and, like `circle.places`, is any whole
    // number 1..10 ([ParamKind.places]). Beats are the counts specified in the request that added this move:
    // 1 -> 2, 2 -> 4, 3 -> 8, 4 -> 12 (the full circuit, the default) and 5
    // or more -> 16. Above six changes 16 is only a placeholder: the caller is
    // expected to set their own `beats`.
    const MoveDef(
      id: 'circular_hey',
      displayName: 'circular hey',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'changes': ParamSpec(ParamKind.places, defaultValue: 4),
        'shoulder': ParamSpec(ParamKind.shoulder, defaultValue: 'right'),
        // v37: the group passed second (by the other shoulder), like `hey`'s
        // `pass2`. The Caller's Box states it in its pass lists
        // (`(NR;SL)` = neighbors by the right, then shadows by the left).
        // Defaults to the `unspecified` sentinel, which renders as nothing, so
        // a v36 figure displays exactly as before; like `pass2`, it stays out
        // of the canonical template, so no stored canonical text changes.
        'who2': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _circularHeyWho2Choices,
        ),
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 12),
      },
      renderTemplate: '{who} {move} {changes} {shoulder} {where}',
      searchKeywords: ['square hey'],
      goodBeats: [2, 4, 8, 12, 16],
      paramBeats: ParamBeats(
        param: 'changes',
        byValue: {
          1: 2,
          2: 4,
          3: 8,
          4: 12,
          5: 16,
          6: 16,
          7: 16,
          8: 16,
          9: 16,
          10: 16,
        },
      ),
    ),
    const MoveDef(
      id: 'dolphin_hey',
      displayName: 'dolphin hey',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'ones'),
        // The lead (dolphin) dancer — a single-dancer identity.
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'onesRole1',
          choices: _singleDancers,
        ),
        'shoulder': ParamSpec(ParamKind.shoulder, defaultValue: 'right'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 16),
      },
      renderTemplate: '{who} {move} {shoulder}',
      goodBeats: [16],
    ),
    // v39: a hey for three, added at the maintainer's request with
    // `dolphin_hey`'s params, beats and wording, except that `who` (the dancer
    // who starts) is one dancer, offering the single-dancer list `whom` offers,
    // where `dolphin_hey.who` takes any dancers. Its default is the author's:
    // `dolphin_hey`'s `ones` is not one dancer, so `who` takes `twosRole2`,
    // keeping `whom`'s default and so not starting the hey by passing
    // themselves. Not in ContraDB's grammar.
    //
    // v41 (survey batch F): `where`, the standard `hey`'s spec (the
    // maintainer, 2026-12-12: "match the `where` used on the standard hey"),
    // so The Caller's Box's `Hey for three along (…)` keeps its direction. Its
    // default, `across`, is not displayed, as the hey's is not, so a figure
    // stored before it displays as it did.
    const MoveDef(
      id: 'hey_for_three',
      displayName: 'hey for three',
      params: {
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'twosRole2',
          choices: _singleDancers,
        ),
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'onesRole1',
          choices: _singleDancers,
        ),
        'shoulder': ParamSpec(ParamKind.shoulder, defaultValue: 'right'),
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 16),
      },
      renderTemplate: '{who} {move} {shoulder}',
      goodBeats: [16],
    ),
    const MoveDef(
      id: 'form_long_waves',
      displayName: 'form long waves',
      params: {
        // ContraDB `formLongWavesWords` subject: the pair that faces IN (the
        // other pair faces out). TCB states the same fact ("…, women face in"),
        // so v21's decoding writes the facing-IN role here — the meaning is
        // unchanged from v20.
        //
        // The domain is narrowed to ContraDB's `chooser_pair` — exactly the six
        // tokens `ParamVocab.pairInverse` can invert. The display line names the
        // OTHER pair ("{who} facing in, {other} facing out"), so an
        // un-narrowed `who` could hold e.g. `neighbors` (all four dancers) and
        // the clause would then assert a facing for an empty set. The
        // renderer's `others` fallback stays as defence in depth (it is still
        // right for a wildcard `*` or out-of-domain imported data); this makes
        // the empty-set case unreachable from the model itself.
        //
        // v40 (#2331): the domain also admits the `unspecified` sentinel, for
        // The Caller's Box's bare `form long wave`, which states long waves
        // but not who faces in. The sentinel names no pair, so the display
        // states no facing at all rather than an empty "other" pair; the
        // default stays `role1s`, so a figure that omits `who` (every ContraDB
        // import, every new figure in the editor) reads exactly as before.
        // No manual Clear: like `promenade.direction`, returning a stated
        // facing to "not stated" is not an editing action.
        'who': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: 'role1s',
          choices: [..._invertiblePairs, ParamVocab.unspecified],
          allowManualClear: false,
        ),
        // v21 (#295): TCB states which pair you hold and by which hand —
        // `Balance long wave (NR, women face in)` = neighbors by the right.
        // ContraDB models neither, so both take the `unspecified` sentinel
        // (cf. `mad_robin.whom`, v20) and a figure that omits them renders
        // exactly as it did at v20.
        'whom': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _pairOrUnspecified,
        ),
        'whomHand': ParamSpec(
          ParamKind.handedness,
          defaultValue: ParamVocab.unspecified,
          choices: _handOrUnspecified,
        ),
        // v40 (#2331): the pair held by the OTHER hand. TCB writes both hands
        // of a long wave — `Balance long wave (N2R,N1L, women face in)` = next
        // neighbors by the right and neighbors by the left — so `whom2` takes
        // the second pair; its hand is the opposite of `whomHand`, which is why
        // it carries no hand of its own. `unspecified` (the default) renders
        // nothing, so a figure without it reads as before.
        'whom2': ParamSpec(
          ParamKind.dancerSet,
          defaultValue: ParamVocab.unspecified,
          choices: _pairOrUnspecified,
        ),
        // v21 (#295): TCB writes "balance an existing long wave" as its own
        // line; the CallersBox importer maps such a line onto THIS move with
        // the flag set (either by folding a trailing balance into a preceding
        // form line, or by promoting the standalone balance line). Default
        // false, so no existing figure's output changes.
        // Entry seeds a balanced long wave, 4 beats (v38): the 0-beat formation
        // label plus the balance's own 4. A figure that omits `balance` is still
        // the bare, unbalanced formation.
        'balance': ParamSpec(
          ParamKind.flag,
          defaultValue: false,
          entryDefault: true,
        ),
        // A formation label: 0 beats is valid and typical.
        'beats': ParamSpec(ParamKind.beats, defaultValue: 0, entryDefault: 4),
      },
      renderTemplate: '{who} {move}',
      searchKeywords: ['long waves'],
      // 0 for the bare formation label; 4 for a TCB balance-a-long-wave line,
      // which carries the balance's own beats (the balanced beat count comes
      // from the source line / the merge sum, never a fabricated rule — cf.
      // box_the_gnat, which likewise carries no `paramBeats`).
      goodBeats: [0, 4],
    ),
    const MoveDef(
      id: 'form_a_long_wave',
      displayName: 'form a long wave',
      params: {
        'who': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
        'in': ParamSpec(ParamKind.flag, defaultValue: true),
        'out': ParamSpec(ParamKind.flag, defaultValue: false),
        'balance': ParamSpec(ParamKind.flag, defaultValue: true),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{who} {move}',
      searchKeywords: ['long wave'],
      // ContraDB recomputes beats from in/out/balance (editor UX, out of
      // scope); the typical full case is 8. Not encoding the conditional rule.
      goodBeats: [8],
    ),
    // v13 split of the overloaded `form_an_ocean_wave` (issue #290). That move
    // conflated "form a short wave [and balance]" (the default short-wave case)
    // with "pass the ocean" (the pass-through-to-a-wave figure). Both new moves
    // inherit `form_an_ocean_wave`'s sourced param set MINUS `passThru`: the
    // pass-through is intrinsic to `pass_the_ocean` and intrinsically absent
    // from the short wave. `pass_the_ocean` invents no beat count, mirroring
    // the legacy move's flat, param-dependent (unencoded) beats; since v38
    // `form_short_waves` encodes its own (4 with a balance, 0 without, #1975).
    // `form_an_ocean_wave` itself was REMOVED at taxonomy v14 (CompendiumDatabase
    // schema v12 migrates stored figures onto these two moves by `passThru`).
    // v21 RENAMED this move from `form_a_short_wave` to `form_short_waves`
    // (issue #295): the figure is the whole set's short waves, and TCB always
    // writes "wave of four" / "short waves". Stored figures under the old id are
    // rewritten by CompendiumDatabase schema v19.
    const MoveDef(
      id: 'form_short_waves',
      displayName: 'form short waves',
      params: {
        // ContraDB set_direction_acrossish (across/rightDiagonal/leftDiagonal);
        // all in our direction vocabulary.
        'axis': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        'balance': ParamSpec(ParamKind.flag, defaultValue: false),
        'center': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
        'centerHand': ParamSpec(ParamKind.handedness, defaultValue: 'left'),
        'sides': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        // Without a balance it is a formation, 0 beats; with one, the
        // balance's 4 (maintainer decision on #1975, v38). The default stays
        // no balance, so a figure that states neither is 0 beats.
        'beats': ParamSpec(ParamKind.beats, defaultValue: 0),
      },
      renderTemplate: '{move}',
      searchKeywords: [
        'short wave',
        'wavy line',
        'wave of four',
        'short waves',
        // The pre-v21 display label, kept searchable so the picker still finds
        // this move under the name it used to render with.
        'form a wave',
      ],
      // Beats follow the balance (v38, #1975): 4 with it, 0 without. 8 stays
      // typical for The Caller's Box's folded `(4) Form a wave` + `(4) Balance
      // the wave`.
      goodBeats: [0, 4, 8],
      paramBeats: ParamBeats(param: 'balance', byValue: {true: 4, false: 0}),
    ),
    const MoveDef(
      id: 'pass_the_ocean',
      displayName: 'pass the ocean',
      params: {
        // Same sourced param set as form_an_ocean_wave minus `passThru`, which
        // is intrinsic to this figure (dancers pass through to the wave).
        'where': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        // Entry seeds a balanced, 8-beat pass the ocean (v38).
        'balance': ParamSpec(
          ParamKind.flag,
          defaultValue: false,
          entryDefault: true,
        ),
        'center': ParamSpec(ParamKind.dancerSet, defaultValue: 'role2s'),
        'centerHand': ParamSpec(ParamKind.handedness, defaultValue: 'left'),
        'sides': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4, entryDefault: 8),
      },
      renderTemplate: '{move}',
      searchKeywords: [
        'ocean wave',
        'pass to an ocean wave',
        'pass through to an ocean wave',
      ],
      // Beats mirror form_an_ocean_wave: param-dependent (balance), not encoded.
    ),
    // v39: the Modern Western Square Dance call, from short waves: everyone
    // steps forward, turns to face the other way, and trades places with the
    // dancer facing the same way, passing right shoulders, to reform short
    // waves facing the other direction with centers and ends swapped. Its
    // params are those of the figure of the user's own it was added from
    // (trade_the_wave_test.dart reproduces it), key for key, so a switch from
    // a figure of your own with the same keys maps one to one; like
    // `form_short_waves`, `center`, `centerHand` and `sides` name the wave
    // the figure ENDS in, and the side hand is the other one. Its defaults are
    // that figure's, which are also what trading `form_short_waves`' default
    // wave gives (role2s by the left and neighbors become role1s by the right
    // and neighbors), and match The Caller's Box glossary's sample notation
    // (partners trade; neighbors by the left, role1s by the right in the
    // center). The balance is stored off and seeded on, as `pass_the_ocean`'s
    // is, so a figure that states none (a typed bare name) never asserts one.
    const MoveDef(
      id: 'trade_the_wave',
      displayName: 'trade the wave',
      params: {
        'sides': ParamSpec(ParamKind.dancerSet, defaultValue: 'neighbors'),
        'center': ParamSpec(ParamKind.dancerSet, defaultValue: 'role1s'),
        'centerHand': ParamSpec(ParamKind.handedness, defaultValue: 'right'),
        'axis': ParamSpec(ParamKind.direction, defaultValue: 'across'),
        'balance': ParamSpec(
          ParamKind.flag,
          defaultValue: false,
          entryDefault: true,
        ),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 4, entryDefault: 8),
      },
      renderTemplate: '{move}',
      searchKeywords: ['trade wave'],
      // 4 for the trade, 4 more for the balance.
      goodBeats: [4, 8],
      paramBeats: ParamBeats(param: 'balance', byValue: {true: 8, false: 4}),
    ),
    const MoveDef(
      id: customMoveId,
      displayName: 'custom',
      params: {
        'text': ParamSpec(ParamKind.text, defaultValue: ''),
        'beats': ParamSpec(ParamKind.beats, defaultValue: 8),
      },
      renderTemplate: '{text}',
    ),
  ],
  aliases: [
    const MoveAlias(
      id: 'pull_by_dancers',
      displayName: 'pull by',
      targetMove: 'pull_by',
      pinnedParams: {'who': 'neighbors'},
    ),
    const MoveAlias(
      id: 'pull_by_direction',
      displayName: 'pull by',
      targetMove: 'pull_by',
      pinnedParams: {'where': 'along'},
    ),
    const MoveAlias(
      id: 'see_saw',
      displayName: 'seesaw',
      targetMove: 'do_si_do',
      pinnedParams: {'shoulder': 'left'},
      inversePairId: 'do_si_do',
      searchKeywords: ['see saw', 'see-saw'],
    ),
    const MoveAlias(
      id: 'swat_the_flea',
      displayName: 'swat the flea',
      targetMove: 'box_the_gnat',
      pinnedParams: {'hand': 'left'},
      inversePairId: 'box_the_gnat',
    ),
    // v39: a move until v38, kept as an alias so stored `long_lines` figures,
    // the importers that produce it and the dialects keyed on it are
    // unchanged. Routes to `forward_and_back` when the formation leaves long
    // lines, and back again when it returns.
    const MoveAlias(
      id: 'long_lines',
      displayName: 'long lines',
      targetMove: 'forward_and_back',
      pinnedParams: {'formation': 'longLines'},
      inversePairId: 'forward_and_back',
      // Dialects hold names and wordings keyed on it from when it was a move,
      // and its name is the formation where its target's is the direction.
      listedAsMove: true,
    ),
    // v40: a move until then, now `pass_through` with `passType: by` (see
    // there). Listed as a move for the reasons `long_lines` is: its figures
    // are stored under its own id, and dialects hold names and wordings keyed
    // on it. Its defaults keep what a stored pass by that leaves `who` or
    // `where` out has always meant.
    const MoveAlias(
      id: 'pass_by',
      displayName: 'pass by',
      targetMove: 'pass_through',
      pinnedParams: {'passType': 'by'},
      inversePairId: 'pass_through',
      listedAsMove: true,
      defaultParams: {'who': 'neighbors', 'where': ParamVocab.unspecified},
    ),
    // v40 (issue #770): The Caller's Box's "Hand cast" is a gate. Its glossary
    // calls it "a cast off figure done with hands… very similar to a gate",
    // and its Gate entry says the reverse; the maintainer ruled (2026-11-19)
    // that it is an alias of `gate`, with `gate` the primary figure. Nothing is
    // pinned: a hand cast states none of a gate's params, so it is stored under
    // its own id (and shown under its own name) with every gate param at the
    // gate's own `unspecified` default.
    //
    // Listed as a move for the reasons `long_lines` is: its figures are stored
    // under its own id, so a search must be able to name it, and a dialect's
    // name or wording for `gate` must not turn a hand cast into a gate.
    const MoveAlias(
      id: 'hand_cast',
      displayName: 'hand cast',
      targetMove: 'gate',
      listedAsMove: true,
    ),
    // v41 (#2809): a move until v40, now `balance` pinned to the whole set
    // in a ring. Listed as a move for the reasons `long_lines` is: its
    // figures are stored under its own id, and dialects hold names and
    // wordings keyed on it. It pins what a v40 balance the ring left unsaid
    // too, an unstated hand, so only a figure a v40 build could store routes
    // to it: one stating a hand stays a `balance` in a ring, which shows the
    // hand ("balance the ring" would hide it, and a v40 build would reject
    // it as an unknown param). Routes to `balance` when any pin changes, and
    // a balance by everyone in a ring with no hand is stored as
    // `balance_the_ring`, keeping its canonical text.
    const MoveAlias(
      id: 'balance_the_ring',
      displayName: 'balance the ring',
      targetMove: 'balance',
      pinnedParams: {
        'who': 'everyone',
        balanceFormationParam: 'ring',
        'hand': ParamVocab.unspecified,
      },
      inversePairId: 'balance',
      listedAsMove: true,
    ),
    const MoveAlias(
      id: 'meltdown_swing',
      displayName: 'meltdown swing',
      targetMove: 'swing',
      pinnedParams: {'prefix': 'meltdown'},
    ),
  ],
);
