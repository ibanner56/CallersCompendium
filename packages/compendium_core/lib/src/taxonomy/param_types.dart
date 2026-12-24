import 'package:meta/meta.dart';

/// Kinds of figure parameters (design/figure-taxonomy.md §Parameter types).
///
/// Each kind implies a value domain checked by [ParamSpec.validate].
enum ParamKind {
  /// A set of dancers (`everyone`, `role1s`, `partners`, `shadows`, …).
  dancerSet,

  /// A pairing of dancers valid for a paired move (subset of dancerSet).
  dancerPair,

  /// An ordered list of dancer tokens, such as `["twos", "threes"]` for "2s
  /// and 3s circle left": ECD's `who` (ADR-006 §5.2). The list holds at
  /// least one token, each from [ParamSpec.choices] (default
  /// [ParamVocab.dancerSets]), none twice, and a token in
  /// [ParamVocab.soloDancerTokens] only on its own.
  dancerList,

  /// `right` / `left` hand.
  handedness,

  /// `right` / `left` shoulder.
  shoulder,

  /// `clockwise` / `counterclockwise`.
  spinDirection,

  /// Amount of turn in full turns, quarter-turn steps: 0.25 … 2.5.
  rotation,

  /// Distance travelled around a ring/star, 1–10 "places" (circle, star,
  /// facing star, square through), or fewer where a spec sets
  /// [ParamSpec.maxPlaces] (`zig_zag.places`, 1–5). Stored as places directly (not ContraDB's
  /// degrees), analogous to [rotation] being stored in turns. A spec that sets
  /// [ParamSpec.halfPlace] (`zig_zag.places`, #2919) also takes
  /// [halfPlaceValue], half a place, the only value of the kind that is not a
  /// whole number. A spec that sets [ParamSpec.zeroPlace] (`cast.places`, a
  /// loop, v41) also takes 0.
  ///
  /// A spec may opt into [ParamVocab.unspecified] by listing it in
  /// [ParamSpec.choices], as `circle.places` and `star.places` do (v39).
  ///
  /// Also the 1–10 whole-number kind for `circular_hey.changes`, a count of
  /// changes rather than a distance; the renderer words that param "N changes"
  /// by name.
  places,

  /// A plain whole number, 0–99, worded as the digits alone: no "place(s)",
  /// "change(s)" or other unit. For a count that is not a distance around a
  /// ring, where [places] would add its own word: a figure of your own's, or
  /// `starburst.travel`, the couples passed (taxonomy v39).
  number,

  /// `quarter` / `half` / `threeQuarter` / `full` / `other` (figure 8,
  /// poussette). `other` means "an amount none of the named values states":
  /// the amount itself lives in the move's sibling `amount` param
  /// ([fractionAmountParam]), read only while the fraction is `other`
  /// (taxonomy v39, #2120).
  fraction,

  /// Duration 0–64 beats (0 allowed: formation labels).
  beats,

  /// Spatial direction (`along`, `across`, diagonals, in/out, up/down).
  direction,

  /// Move-specific enum (grips, enders, prefixes, …) — domain in [ParamSpec.choices].
  choice,

  /// Free text; dialect-aware.
  text,

  /// Boolean flag (e.g. `balance`).
  flag,
}

/// Canonical value vocabularies for the closed parameter kinds.
abstract final class ParamVocab {
  /// Pair/group-level dancer sets — everything except the single-dancer
  /// identities. These are the values valid wherever a param names a *pair* or
  /// group (e.g. hey's `pass2`, most `who`/`whom` params).
  static const List<String> pairDancerSets = [
    'everyone',
    'role1s',
    'role2s',
    'ones',
    'twos',
    // v40 (#770 follow-up, the maintainer's ruling): the third and fourth
    // couples as groups, for triplets, triple minors and four-couple sets.
    // The same tokens ECD's selectors use. Offered in every dance, as their
    // single dancers (`threesRole1` …) already are.
    'threes',
    'fours',
    // v41 (#2907, the maintainer's ruling): the fifth couple as a group, the
    // token ECD's selectors already use, as `threes` and `fours` were at v40.
    'fives',
    'partners',
    'neighbors',
    'sameRoles',
    'shadows',
    'secondShadows',
    // v40: the role1s and role2s among the previous and next neighbors, each
    // straight after its neighbors entry. Stored role-neutral, like `role1s`;
    // a dialect's role words show in them ([squareRoleSelectorWords]). The
    // third and fourth neighbors have none yet: nobody has asked.
    'prevNeighbors',
    'prevRole1s',
    'prevRole2s',
    'nextNeighbors',
    'nextRole1s',
    'nextRole2s',
    'thirdNeighbors',
    'fourthNeighbors',
    // v41 (#2907, the maintainer's rulings): the fifth neighbors (The Caller's
    // Box's `N5`), and two four-face-four relationships from The Caller's
    // Box's glossary. The opposite neighbors are "the neighbor you begin
    // facing" in a four-face-four or three-face-three, not the [opposites]
    // below (a square's `C2`, which in a four-face-four is the diagonal). The
    // trail buddies are "the opposite gender role person in the couple
    // traveling with you" in a four-face-four, The Caller's Box's own sense:
    // elsewhere the word means a shadow. Both are offered only in those
    // formations ([fourFaceFourRelationships]).
    'fifthNeighbors',
    'oppositeNeighbors',
    'trailBuddies',
    // v38 (#1975, maintainer decisions): the corners and opposites sit below
    // the neighbour series in the picker. A square's corner is a contra first
    // corner, and The Caller's Box's square corners C1, C2 and C3 are the
    // first corners, the opposites and the third corners.
    'firstCorners',
    'secondCorners',
    'thirdCorners',
    'opposites',
    // Mixer partner series (issue #732, v24): a mixer's previous / successive
    // partners beyond the current one (P1 = `partners`). Named to parallel the
    // neighbour series above; `prevPartners` covers P0 (the partner before your
    // current one). P6+ and every negative P-n have no token, mirroring the
    // existing refusal of `N-1`/`N-2`.
    'prevPartners',
    'nextPartners',
    'thirdPartners',
    'fourthPartners',
    'fifthPartners',
    // Roadmap 2.4a (PR3): the center dancers as a group (Rory O'More's
    // chooser_pairc_or_everyone).
    'centers',
  ];

  /// Single-dancer identities — one couple × one role — for moves that name
  /// an individual (figure_8's `lead`, dolphin_hey's `whom`) and wherever a
  /// param takes any dancer. The first four are ContraDB's chooser_dancer
  /// "first/second gentlespoon/ladle" (2.4a PR3).
  ///
  /// The third and fourth couples' dancers (taxonomy v39) sit at the end of
  /// the list, so the picker reads ... `twosRole2`, `threesRole1`, ...,
  /// `foursRole2`: a three- or four-couple set, or a square, can name one
  /// dancer of couple 3 or 4. ContraDB has no such dancer.
  static const List<String> singleDancers = [
    'onesRole1',
    'onesRole2',
    'twosRole1',
    'twosRole2',
    'threesRole1',
    'threesRole2',
    'foursRole1',
    'foursRole2',
  ];

  /// The five mixer partner-series tokens (taxonomy v24, issue #732): the
  /// previous and successive partners in a mixer beyond P1 (`partners`).
  ///
  /// Named as an explicit set rather than derived from a suffix/prefix
  /// pattern for three reasons:
  ///
  /// 1. Membership is a **taxonomy fact**, not a spelling coincidence. A future
  ///    token that happens to end in `Partners` would silently join the gated
  ///    group without anyone deciding it should; an explicit list forces that
  ///    decision.
  /// 2. An explicit list is auditable against the version history; a pattern
  ///    is not.
  /// 3. A naive case-insensitive match would catch `partners` (P1, which must
  ///    always be offered); the explicit constant removes that failure mode
  ///    rather than depending on every future maintainer preserving case
  ///    sensitivity. (`'partners'.endsWith('Partners')` is false in Dart —
  ///    case-sensitive — so a case-sensitive suffix would not catch it, but
  ///    reasons (1) and (2) stand independently.)
  static const List<String> mixerPartnerSeries = [
    'prevPartners',
    'nextPartners',
    'thirdPartners',
    'fourthPartners',
    'fifthPartners',
  ];

  /// The relationships that exist only in a four-face-four or a
  /// three-face-three (taxonomy v41, #2907): the opposite neighbors and the
  /// trail buddies. The figure editor offers them only in a dance of one of
  /// `fourFaceFourShapes` (`offerableDancerSets`), as it offers
  /// [mixerPartnerSeries] only in a mixer. An explicit list for the reasons
  /// that one gives.
  static const List<String> fourFaceFourRelationships = [
    'oppositeNeighbors',
    'trailBuddies',
  ];

  /// The tokens a [ParamKind.dancerList] holds only on its own: `everyone`
  /// and the [unspecified] sentinel can't be combined with another selector
  /// (ADR-006 §5.2, Q1b).
  static const Set<String> soloDancerTokens = {'everyone', unspecified};

  /// All dancer tokens (pair/group + single-dancer identities). The default
  /// domain for [ParamKind.dancerSet] / [ParamKind.dancerPair].
  static const List<String> dancerSets = [...pairDancerSets, ...singleDancers];
  static const List<String> sides = ['right', 'left'];
  static const List<String> spins = ['clockwise', 'counterclockwise'];

  /// Sentinel value meaning "the source states nothing here".
  ///
  /// The rule, deliberately stated instead of enumerated: a param admits the
  /// sentinel **iff** it names it explicitly in [ParamSpec.choices] and its
  /// [ParamKind]'s validator consults `choices` — every kind with a closed
  /// vocabulary does, plus [ParamKind.rotation] and [ParamKind.places] by an
  /// explicit opt-in. Nothing
  /// admits it implicitly. That includes the semantically typed kinds, which is
  /// why `form_long_waves.whomHand` can be a [ParamKind.handedness] and still
  /// mean "not stated" (issue #739); a param does NOT have to be laundered
  /// through [ParamKind.choice] to carry it. A list of the params that opt in
  /// would only drift out of date — `sentinel_choices_test.dart` sweeps the
  /// live taxonomy and is the mechanically-enforced source of truth for which
  /// params opt in and which kinds may.
  ///
  /// It is NOT a dancer or a direction, so the renderer emits it as the empty
  /// string — which is what lets such a param sit in a `renderTemplate` without
  /// changing the canonical text of any figure that leaves it unset.
  static const String unspecified = 'unspecified';
  static const List<String> fractions = [
    'quarter',
    'half',
    'threeQuarter',
    'full',
    'other',
  ];
  static const List<String> directions = [
    'along',
    'across',
    'rightDiagonal',
    'leftDiagonal',
    'in',
    'out',
    'up',
    'down',
  ];

  /// The "other pair" for each nameable two-couple pairing, mirroring ContraDB
  /// `dance.js` `invertPair` (`app/javascript/libfigure/dance.js` @13f38a5).
  /// ContraDB inverts only the four-dancer pairings it can name; every other
  /// dancer token (`partners`, `neighbors`, the single-dancer identities, …)
  /// has no inverse. See [invertPairDancerSet].
  static const Map<String, String> pairInverse = <String, String>{
    'role1s': 'role2s',
    'role2s': 'role1s',
    'ones': 'twos',
    'twos': 'ones',
    'firstCorners': 'secondCorners',
    'secondCorners': 'firstCorners',
  };
}

/// The "other pair" for a dancer-set token [who], or `null` when [who] has no
/// nameable inverse (ContraDB inverts only role1s↔role2s, ones↔twos,
/// firstCorners↔secondCorners; anything else — `partners`, `neighbors`, a
/// single-dancer identity, an out-of-domain value — returns `null`).
///
/// The single source of truth for pair inversion, shared by the display
/// renderer (`invertPair`), the `allemande_orbit` → `meanwhile[allemande,
/// orbit]` schema migration, and the ContraDB structured-import decomposition
/// (issue #295) so the three paths can never drift. Pure and Flutter-free.
/// Callers decide their own out-of-domain fallback (the renderer renders
/// "others"; the orbit decomposition declines to a byte-identical/custom
/// figure) — this never fabricates a pair.
String? invertPairDancerSet(String who) => ParamVocab.pairInverse[who];

/// The hand a `chain.who` value implies, mirroring ContraDB's `chainChange`
/// (`app/javascript/libfigure/figure.js` @master, `:256-263`): `role2s`
/// (ladles) take right hands, `role1s` (gentlespoons) take left hands. `null`
/// for any other `who` (`ones`/`twos`/a single-dancer identity/unset) — those
/// have no implied hand, so a caller must not populate one for them (issue
/// #976 §6.1.3: populating a hand with no role word actually read would
/// derive it from our default rather than from the source).
///
/// The single source of truth for this mapping, shared by every write/read
/// site that must agree on it: core's `seedChainHand` (`param_change_rules.dart`,
/// called by `applyParamChange` and by both `_selectMove` implementations and
/// the meanwhile side editor in `figure_list_editor.dart`), the ContraDB and
/// shared-recognizer `_chain` parsers, the one-time backfill sweep, and the
/// canonical/display silencing rule in `renderer.dart`. Kept here (not in
/// `contra_taxonomy.dart`) because the app-layer editor needs it too.
///
/// Since taxonomy v40 a role among the previous or next neighbours takes its
/// role's hand: `nextRole2s` (the next ladles) right, `prevRole1s` left.
String? chainHandForWho(String who) {
  switch (who) {
    case 'role2s' || 'prevRole2s' || 'nextRole2s':
      return 'right';
    case 'role1s' || 'prevRole1s' || 'nextRole1s':
      return 'left';
    default:
      return null;
  }
}

/// The sibling param of a [ParamKind.fraction] param that states the amount
/// when the fraction is `other` (taxonomy v39, #2120).
///
/// It is a [ParamKind.rotation] (quarter steps, 0.25–2.5) that opts into the
/// [ParamVocab.unspecified] sentinel, and it is read **only** while the
/// fraction is `other`: an amount left behind by a change to a named fraction
/// means nothing. The fraction keeps its string tokens, and the amount is a
/// separate param, because a peer on an older build has no way to refuse a new
/// value type: its editor rewrites any fraction it does not recognise to
/// `half` and syncs that back, whereas it stores and saves an extra param
/// untouched. An older build's `validateFigure` does reject the extra param
/// (`unknown_param`), so where it validates (import, and a figure of the
/// user's own whose template holds such a figure) that figure is refused
/// there; which is why the key is written only on a figure that states an
/// amount ([Taxonomy.entryParams] does not seed it).
///
/// An amount equal to a named value (0.25, 0.5, 0.75, 1) is stored as that
/// named value instead ([fractionParamsForAmount]), so in practice `other`
/// carries 1¼–2½. `other` with no amount is a legacy row from before v39 (or
/// a source that said "other" and nothing more): it reads as an unstated
/// amount, never as a guessed one.
const String fractionAmountParam = 'amount';

/// Half a place, the one value of a [ParamKind.places] param that is not a
/// whole number, taken only where [ParamSpec.halfPlace] is set
/// (`zig_zag.places`, taxonomy v41, #2919).
const double halfPlaceValue = 0.5;

/// Every count of places [spec] takes, in order: none where it takes that
/// ([ParamSpec.zeroPlace]), half a place where it takes one
/// ([ParamSpec.halfPlace]), then 1 to [ParamSpec.placesMax]. Not the
/// [ParamVocab.unspecified] sentinel, which a caller adds where it wants it.
List<num> placesValues(ParamSpec spec) => [
  if (spec.zeroPlace) 0,
  if (spec.halfPlace) halfPlaceValue,
  for (var i = 1; i <= spec.placesMax; i++) i,
];

/// The figure 8 param that makes it a double figure 8 (lead it, the other pair
/// cast the mirror way). A flag stored only while true: [Taxonomy.entryParams]
/// seeds none and `applyParamChange` removes it when turned off, so a figure 8
/// that is not double carries no key a peer on taxonomy v38 (whose
/// `validateFigure` rejects a param it does not know) would refuse.
const String figure8DoubleParam = 'double';

/// The ECD Mad Robin param that makes it a double Mad Robin, both couples
/// moving (ECD taxonomy v2, ADR-006 §7.2, #2862). Unset, `who` moves round
/// `whom`, who stand: the ECD standard. Stored only while true, as
/// [figure8DoubleParam] is: [Taxonomy.entryParams] seeds none and
/// `applyParamChange` removes it when turned off, so a Mad Robin that is not
/// double carries no key a peer on ECD taxonomy v1 (whose `validateFigure`
/// rejects a param it does not know) would refuse, and keeps the walkthrough
/// snippet key it had before the flag existed (`figureSnippetSignature`).
/// A figure of your own that offers the flag as an argument binds a slot v1
/// does not know, so it needs repair there whatever the uses state.
const String ecdMadRobinDoubleParam = 'double';

/// The Rory O'More param naming who slides two places, across the set, while
/// the others slide one (taxonomy v40). Stored only while it names dancers:
/// [Taxonomy.entryParams] seeds none and `applyParamChange` removes it when
/// cleared, so a Rory O'More with the ordinary slide carries no key a peer on
/// taxonomy v39 (whose `validateFigure` rejects a param it does not know)
/// would refuse.
const String roryTwoPlacesParam = 'twoPlaces';

/// The down/up the hall `ender` in which the **role1** in the middle of the
/// line raises the right hand and lowers the left: the dancers either side of
/// them trade places, and the line ends facing the other way.
///
/// It named no dancer before taxonomy v42 (#3191), which reads every stored
/// one as the role1's, the maintainer's default. [hallEnderRightHandHighRole2]
/// is the role2's.
const String hallEnderRightHandHigh = 'rightHandHigh';

/// [hallEnderRightHandHigh] with the **role2** in the middle of the line
/// raising the hand (taxonomy v42, #3191). A peer on v41 does not know the
/// value: its `validateFigure` reports `invalid_param_value`.
const String hallEnderRightHandHighRole2 = 'rightHandHighRole2';

/// The down/up the hall `ender` (taxonomy v41, #2911) for a line that turns
/// at the end of its walk to face someone: The Caller's Box's counted
/// `(2) Face neighbor` after `(6) In a line of four, go up the hall`. Whom it
/// faces is [hallFaceWhomParam].
const String hallEnderFace = 'face';

/// Whom a hall walk's [hallEnderFace] ender turns to face (taxonomy v41,
/// #2911): a dancer, like a courtesy turn's `endFacing`, and never a
/// direction. Stored only while it names dancers and the ender is
/// [hallEnderFace]: [Taxonomy.entryParams] seeds none, and
/// [Taxonomy.dropUnstatedParams] and `applyParamChange` remove it otherwise,
/// so a hall walk that does not end facing someone carries no key a peer on
/// taxonomy v40 (whose `validateFigure` rejects a param it does not know)
/// would refuse.
const String hallFaceWhomParam = 'faceWhom';

/// Whether a facing's [words] (what follows `face`) point along the hall's
/// own axis: `up`, `down the hall (in a line of four)`, `back up`,
/// `upward`, `the music`, `toward the top`, `the other way`. Such a facing
/// can mean the line turns around, which the `turnAlone` or `turnCouple`
/// ender says, not that it turns to face someone, so no reader files it
/// under [hallEnderFace] (agent's call on #2911; no ruling covers it). A
/// prefix match: what follows the direction does not make it a dancer.
bool isAlongHallFacing(String words) =>
    _alongHallFacingRe.hasMatch(words.trim());

final RegExp _alongHallFacingRe = RegExp(
  r'^(?:back\s+)?(?:up|down|upward|downward|away|'
  r'(?:toward|towards|away\s+from)?\s*the\s+(?:music|top|bottom|other\s+way)'
  r')\b',
  caseSensitive: false,
);

/// The two hall walks, whose `ender` can be [hallEnderFace].
const Set<String> hallMoveIds = {'down_the_hall', 'up_the_hall'};

/// Whether an editor leaves [key] out of a hall walk with [params]: its
/// [hallFaceWhomParam] unless the ender is [hallEnderFace] (#2911). Neither
/// hall's default ender is `face`, so an absent `ender` hides it too. Part of
/// [hidesDependentParam]; public for an editor that lists its slots itself.
bool hidesHallFaceWhom(String key, Map<String, Object?> params) =>
    key == hallFaceWhomParam && params['ender'] != hallEnderFace;

/// The star promenade params naming the dancers in the center and the hand
/// they hold (taxonomy v41, #2789). Stored only while stated, like
/// [roryTwoPlacesParam]: [Taxonomy.entryParams] seeds neither,
/// `applyParamChange` removes one when it is cleared, and the importers write
/// one only when their source states it. So a star promenade that states no
/// center carries no key a peer on taxonomy v40 (whose `validateFigure`
/// rejects a param it does not know) would refuse.
const List<String> starPromenadeCenterParams = ['center', 'centerHand'];

/// The contra corners param saying how much of it is danced (taxonomy v41,
/// #2847): `half` or `full`, the default. Stored only while half:
/// [Taxonomy.entryParams] seeds none and `applyParamChange` removes it when set
/// back to full, so a full contra corners carries no key a peer on taxonomy
/// v40 (whose `validateFigure` rejects a param it does not know) would refuse,
/// and its canonical text is the one it always had.
const String contraCornersFractionParam = 'fraction';

/// A contra `petronella`'s flag for a pair turning about each other rather
/// than a ring (taxonomy v41): The Caller's Box's `Partner two-person
/// petronella turn`. Stored only while true ([Taxonomy.neverStoresParamValue]),
/// as are the petronella's `who`, `places` and `direction` while they say
/// what a plain petronella does (everyone, 1, right), so a plain petronella
/// carries no key a peer on taxonomy v40 would refuse.
const String petronellaTwoPersonParam = 'twoPerson';

/// The `forward_and_back` formation that names its dancers in words (taxonomy
/// v41, #2808), held in [forwardAndBackFormationTextParam]. One choice stands
/// for every shape the formation list does not name, rather than a token for
/// each (the maintainer's ruling, 2026-12-12, recorded in the description of
/// the PR that adds it).
const String forwardAndBackCustomFormation = 'custom';

/// The sibling param of `forward_and_back.formation` that holds a `custom`
/// formation's words (taxonomy v41, #2808): `lines of eight`, `two rings`,
/// `role2s`. A [ParamKind.text] read **only** while the formation is
/// [forwardAndBackCustomFormation], and stored only while it holds words, as
/// [fractionAmountParam] is stored only beside an `other` fraction: changing
/// the formation to a named one removes it ([applyParamChange]), and
/// [Taxonomy.entryParams] does not seed it. So a figure that names a listed
/// formation carries no key a peer on taxonomy v40 (whose `validateFigure`
/// rejects a param it does not know) would refuse. A balance's custom shape
/// (contra v41, ECD v2; #2809) holds its words under the same key
/// ([balanceFormationTextParam]), so every rule keyed on it holds there too.
const String forwardAndBackFormationTextParam = 'formationText';

/// The words a `custom` formation states (a forward and back's, #2808, or a
/// balance's, #2809), trimmed: its
/// [forwardAndBackFormationTextParam] while the formation is
/// [forwardAndBackCustomFormation] and the words are not blank, else null.
String? statedFormationText(Map<String, Object?> params) {
  if (params['formation'] != forwardAndBackCustomFormation) return null;
  final text = params[forwardAndBackFormationTextParam];
  if (text is! String) return null;
  final trimmed = text.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Whether a choice field of the param [key] with no text field beside it
/// offers [choice] when its value is [current]: every choice but a
/// `custom` formation (a forward and back's, #2808, or a balance's, #2809),
/// which would be stored with no words. The field is a per-move default in Settings, which seeds no
/// words. A figure of the user's own still offers `custom`, since its
/// template or another argument can supply the words. One already chosen is
/// still offered, so it is shown rather than hidden.
bool offersFormationChoice(String key, String choice, Object? current) =>
    key != 'formation' ||
    choice != forwardAndBackCustomFormation ||
    current == forwardAndBackCustomFormation;

/// The selector whose place a `placeOf` destination names ("to first
/// corners' place"), ADR-006 §6.4, v2. Stored only while the destination is
/// `placeOf` and it names someone ([Taxonomy.dropUnstatedParams]), so a figure
/// with any other destination carries no key an ECD v1 build would refuse.
const String ecdDestinationOfParam = 'destinationOf';

/// The words of a `custom` destination ("to the middle of the set"), ADR-006
/// §6.4, v2: a fallback for a place no value names. Stored only while the
/// destination is `custom` and it holds words, as [ecdDestinationOfParam] is.
const String ecdDestinationTextParam = 'destinationText';

/// The `endFacing` value for a dancer faced at the end ("end facing first
/// corner"), ADR-006 §6.1, v2 (#2861): who is faced is
/// [ecdEndFacingWhomParam]. Built from a selector, as a `placeOf` destination
/// is, rather than a value per relationship (the maintainer, 10 December
/// 2026; the name, 13 December 2026).
const String ecdEndFacingDancer = 'facingDancer';

/// The `endFacing` value for a facing no other value names, with its own
/// words in [ecdEndFacingTextParam] (ECD v2, #2861).
const String ecdEndFacingCustom = 'custom';

/// The selector a [ecdEndFacingDancer] facing faces. Stored only while
/// `endFacing` is [ecdEndFacingDancer] and it names someone
/// ([Taxonomy.dropUnstatedParams]), so a figure with any other facing carries
/// no key an ECD v1 build would refuse.
const String ecdEndFacingWhomParam = 'endFacingWhom';

/// The words of a `custom` end facing ("face the music"), ECD v2 (#2861).
/// Stored only while `endFacing` is `custom` and it holds words, as
/// [ecdEndFacingWhomParam] is.
const String ecdEndFacingTextParam = 'endFacingText';

/// The ECD movements that held `endFacing` in ECD taxonomy v1 (ADR-006 §7).
/// Every other movement that takes a destination gained it in v2 (#2861),
/// and the snippet signature leaves an unstated one out of their key, so no
/// stored key changes.
const Set<String> ecdEndFacingV1Moves = {
  'ecd_hand_turn',
  'ecd_two_hand_turn',
  'ecd_arm_turn',
  'ecd_swing',
  'ecd_gate',
  'ecd_dolphin_hey',
  'ecd_cross',
};

/// Whether [params], an ECD figure's, keep [ecdEndFacingWhomParam]: only
/// while `endFacing` is [ecdEndFacingDancer] and it names someone.
bool keepsEcdEndFacingWhom(Map<String, Object?> params) =>
    params['endFacing'] == ecdEndFacingDancer &&
    params[ecdEndFacingWhomParam] is String &&
    params[ecdEndFacingWhomParam] != ParamVocab.unspecified;

/// Whether [params], an ECD figure's, keep [ecdEndFacingTextParam]: only
/// while `endFacing` is `custom` and the text holds words.
bool keepsEcdEndFacingText(Map<String, Object?> params) {
  final text = params[ecdEndFacingTextParam];
  return params['endFacing'] == ecdEndFacingCustom &&
      text is String &&
      text.trim().isNotEmpty;
}

/// The selectors whose `placeOf` destination is stored as an older value
/// instead, so each place has one encoding: `placeOf` with `partners` is
/// `partnersPlace` (the maintainer, 2026-12-12).
const Map<String, String> ecdPlaceOfShorthand = {
  'partners': 'partnersPlace',
  'neighbors': 'neighborsPlace',
  'diagonal': 'diagonalsPlace',
};

/// Whether [params], an ECD figure's, keep [ecdDestinationOfParam]: only
/// while the destination is `placeOf` and it names someone.
bool keepsEcdDestinationOf(Map<String, Object?> params) =>
    params['destination'] == 'placeOf' &&
    params[ecdDestinationOfParam] is String &&
    params[ecdDestinationOfParam] != ParamVocab.unspecified;

/// Whether [params], an ECD figure's, keep [ecdDestinationTextParam]: only
/// while the destination is `custom` and the text holds words.
bool keepsEcdDestinationText(Map<String, Object?> params) {
  final text = params[ecdDestinationTextParam];
  return params['destination'] == 'custom' &&
      text is String &&
      text.trim().isNotEmpty;
}

/// The ECD figure eight param naming the couple that starts a double figure
/// eight by crossing (`ecdTaxonomyVersion` 2, #2863). See
/// [ecdFigureEightStartParams].
const String ecdFigureEightCrossesParam = 'crosses';

/// The ECD figure eight param naming the couple that starts a double figure
/// eight by casting (`ecdTaxonomyVersion` 2, #2863). See
/// [ecdFigureEightStartParams].
const String ecdFigureEightCastsParam = 'casts';

/// The ECD figure eight's [ecdFigureEightCrossesParam] and
/// [ecdFigureEightCastsParam]. Each is stored only while it names dancers,
/// as [roryTwoPlacesParam] is: [Taxonomy.entryParams] seeds neither,
/// `applyParamChange` removes one cleared to [ParamVocab.unspecified] and
/// sets both back to it (so removes them) when `double` is turned off, and
/// [Taxonomy.dropUnstatedParams] drops an unstated one, and both on a
/// figure eight that is not double. So an ECD figure
/// eight that states neither carries no key a peer on ECD taxonomy v1 (whose
/// `validateFigure` rejects a param it does not know) would refuse, and the
/// snippet signature of every figure eight stored before v2 is unchanged
/// (it keys on them only when stated on a double figure eight).
/// The editor offers them only while `double` is set.
const Set<String> ecdFigureEightStartParams = {
  ecdFigureEightCrossesParam,
  ecdFigureEightCastsParam,
};

/// The ECD figure eight's move ID.
const String ecdFigureEightMoveId = 'ecd_figure_eight';

/// The group of the ECD figure eight's template that names who crosses and
/// who casts to start (ADR-006 §6.3 notation): shown only for a double
/// figure eight, and only with both named. `ecdTemplateFor` words a figure
/// eight that names only one of them.
const String ecdFigureEightStartGroup =
    '[{?double}, {crosses} cross and {casts} cast to start]';

/// Whether a fraction field with no amount beside it offers [choice] when its
/// value is [current] (#2120): every fraction but `other`, which would be
/// stored with no amount. Such fields are a figure of the user's own, whose
/// argument cannot carry an amount through to the move it fills, and a
/// per-move default in Settings, which seeds no amount. One already chosen is
/// still offered, so it is shown rather than hidden, and it still validates:
/// only the offer stops.
bool offersFractionChoice(String choice, Object? current) =>
    choice != 'other' || current == 'other';

/// Whether a plain line of [moveId] states its [key] by carrying no key, so
/// the param takes no per-move default: Settings ▸ Defaults offers none, and
/// one already saved is not applied ([skipsMoveDefault]). A plain figure 8 is
/// a single one ([figure8DoubleParam]), a plain Rory O'More slides one place
/// ([roryTwoPlacesParam]), a plain contra corners is a full one
/// ([contraCornersFractionParam], #2847), and a plain petronella is the whole
/// ring's, one place to the right, not two-person (its `who`, `places`,
/// `direction` and [petronellaTwoPersonParam], v41), and a plain circle or
/// star is the whole set's (`who`, v41, #3022). Each is stored only while it says
/// something else, so a default would be laid over every plain line typed,
/// as if the line had not stated it (#2894, the maintainer's ruling: hide
/// these defaults, and ignore saved ones when read rather than migrate them).
bool statedByOmission(String moveId, String key) => switch ((moveId, key)) {
  ('figure_8', figure8DoubleParam) ||
  ('rory_o_more', roryTwoPlacesParam) ||
  ('contra_corners', contraCornersFractionParam) ||
  ('petronella', petronellaTwoPersonParam) ||
  ('petronella', 'who') ||
  ('circle', 'who') ||
  ('star', 'who') ||
  ('petronella', 'places') ||
  ('petronella', 'direction') => true,
  _ => false,
};

/// Whether a saved per-move default (Settings ▸ Defaults) of [value] for
/// [key] is left unapplied (#2120): a fraction of `other`, which would seed a
/// figure with no amount (one saved before taxonomy v39 is still stored and
/// shown, see [offersFractionChoice]), and an amount, which Settings no
/// longer offers. Likewise a `custom` formation and its words (a forward and
/// back's, #2808, or a balance's, #2809), which Settings does not offer: a default `custom` would
/// seed a formation with no words. And any param a plain line of [moveId]
/// states by leaving it out ([statedByOmission], #2894).
bool skipsMoveDefault(String moveId, String key, Object? value) =>
    statedByOmission(moveId, key) ||
    key == fractionAmountParam ||
    (key == 'fraction' && value == 'other') ||
    key == forwardAndBackFormationTextParam ||
    (key == 'formation' && value == forwardAndBackCustomFormation);

/// The `formation` of a balance (contra v41, ECD v2; #2809): the shape the
/// dancers balance in.
const String balanceFormationParam = 'formation';

/// A balance's own words for its shape, read only while its
/// [balanceFormationParam] is [balanceFormationCustom].
const String balanceFormationTextParam = 'formationText';

/// The [balanceFormationParam] value for a shape no token names; its words
/// are in [balanceFormationTextParam].
const String balanceFormationCustom = 'custom';

/// Whether an editor leaves the param [key] out for a figure with [params]:
/// [fractionAmountParam] while the fraction is not `other`, the only value
/// that reads it (#2120). An absent fraction is the spec default, `half`.
bool hidesFractionAmount(String key, Map<String, Object?> params) =>
    key == fractionAmountParam && params['fraction'] != 'other';

/// Whether an editor leaves the param [key] out for a figure with [params]
/// because the value that reads it is not chosen: a fraction's amount
/// ([hidesFractionAmount]), an ECD destination's [ecdDestinationOfParam]
/// unless it is `placeOf` and [ecdDestinationTextParam] unless it is
/// `custom` (ECD v2, #2860), an ECD end facing's [ecdEndFacingWhomParam]
/// unless it is [ecdEndFacingDancer] and [ecdEndFacingTextParam] unless it is
/// `custom` (ECD v2, #2861), and [forwardAndBackFormationTextParam] while
/// the formation is not `custom` (a forward and back's, #2808, or a
/// balance's, #2809), and a hall walk's [hallFaceWhomParam] unless its ender
/// is [hallEnderFace] (#2911; neither hall's default ender is, so an absent
/// `ender` hides it too).
bool hidesDependentParam(String key, Map<String, Object?> params) =>
    hidesFractionAmount(key, params) ||
    hidesHallFaceWhom(key, params) ||
    (key == ecdDestinationOfParam && params['destination'] != 'placeOf') ||
    (key == ecdDestinationTextParam && params['destination'] != 'custom') ||
    (key == ecdEndFacingWhomParam &&
        params['endFacing'] != ecdEndFacingDancer) ||
    (key == ecdEndFacingTextParam &&
        params['endFacing'] != ecdEndFacingCustom) ||
    (key == forwardAndBackFormationTextParam &&
        params['formation'] != forwardAndBackCustomFormation);

/// Whether an editor leaves the param [key] of a figure of [moveId] with
/// [params] out: an ECD figure eight's [ecdFigureEightStartParams] while it
/// is not double, since only a double figure eight has a couple that starts
/// by crossing and one that starts by casting (#2863). Turning `double` off
/// clears them (`applyParamChange`), so a hidden one never holds a value.
bool hidesFigureEightStart(
  String moveId,
  String key,
  Map<String, Object?> params,
) =>
    moveId == ecdFigureEightMoveId &&
    ecdFigureEightStartParams.contains(key) &&
    params['double'] != true;

/// The amount the editor seeds when a caller picks `other` (#2120): one and a
/// half, the commonest amount no named fraction states.
const num kFractionOtherSeedAmount = 1.5;

/// The fraction params for a numeric [amount] in full turns of the figure:
/// the named token when it is one (`{fraction: half}`), else `other` with the
/// amount (`{fraction: other, amount: 1.5}`). Null when [amount] is outside
/// the amount domain (a quarter step from 0.25 to 2.5), so a caller can leave
/// the line unread rather than store a value that cannot be shown.
Map<String, Object?>? fractionParamsForAmount(num amount) {
  final named = fractionTokenForAmount(amount);
  if (named != null) return {'fraction': named};
  if (!isFractionAmount(amount)) return null;
  return {'fraction': 'other', fractionAmountParam: amount};
}

/// The named [ParamKind.fraction] token for [amount] in full turns of the
/// figure (0.5 -> `half`), or null when no named value states it.
String? fractionTokenForAmount(num amount) => switch (amount) {
  0.25 => 'quarter',
  0.5 => 'half',
  0.75 => 'threeQuarter',
  1 => 'full',
  _ => null,
};

/// Whether [value] is a storable fraction amount: a quarter step from 0.25 to
/// 2.5, the same domain as [ParamKind.rotation].
bool isFractionAmount(Object? value) =>
    value is num && value >= 0.25 && value <= 2.5 && (value * 4) % 1 == 0;

/// The amount a figure's fraction states: [fractionAmountParam] while the
/// fraction is `other` and the amount is in domain, else null (a named
/// fraction, or an `other` that states none).
num? statedFractionAmount(
  Map<String, Object?> params, {
  String fractionParam = 'fraction',
}) {
  if (params[fractionParam] != 'other') return null;
  final amount = params[fractionAmountParam];
  return isFractionAmount(amount) ? amount! as num : null;
}

/// Specification of one named move parameter: kind, default, and (for
/// [ParamKind.choice], or to narrow dancer kinds) an explicit value domain.
@immutable
class ParamSpec {
  const ParamSpec(
    this.kind, {
    required this.defaultValue,
    this.entryDefault,
    this.choices,
    this.allowManualClear = true,
    this.requiredOnEntry = false,
    this.maxPlaces,
    this.halfPlace = false,
    this.zeroPlace = false,
  });

  final ParamKind kind;

  /// Value assumed when the figure omits this parameter.
  final Object? defaultValue;

  /// Value the figure editor seeds when a figure of this move is first entered,
  /// when that differs from [defaultValue]; null means "seed [defaultValue]".
  ///
  /// This is an editor convenience only. It is never consulted when a figure
  /// omits the parameter, so it changes neither how an omitted value renders
  /// nor what an importer means by leaving one out (`balance` is the case it
  /// exists for: authors usually balance, but a source that does not state a
  /// balance is unbalanced). Read it through [Taxonomy.entryParams].
  final Object? entryDefault;

  /// Explicit allowed values. Required for [ParamKind.choice]; optional for
  /// dancer kinds (narrows the shared vocabulary to what the move accepts).
  final List<String>? choices;

  /// Whether the editor may offer a manual Clear affordance that resets this
  /// param to [ParamVocab.unspecified] (`figure_param_editors.dart`'s
  /// dropdown Clear button). Only meaningful when [choices] admits the
  /// sentinel; ignored otherwise.
  ///
  /// Defaults to `true` — every sentinel-admitting spec before taxonomy v30
  /// also DEFAULTS to the sentinel (see the enumeration in
  /// `figure_param_editors.dart`), so a manual Clear is simply "return to the
  /// baseline" for all of them and this flag is a no-op.
  ///
  /// `promenade.direction` (v30, #989; `turn` until v35) is the first spec to
  /// admit the sentinel while defaulting to a CONCRETE value
  /// (`'counterclockwise'`) — for it, clicking Clear would not be "returning to
  /// baseline", it would be an active choice to erase a stated rotation down to
  /// "not stated", which the taxonomy owner explicitly does not want reachable
  /// as a manual action (owner ruling, 2026-08-18): the sentinel is reachable
  /// ONLY via the automatic reset when promenade's `where` is set to
  /// `in`/`out`/`up`/`down` (`applyParamChange`, `param_change_rules.dart`),
  /// never via a button. Set `false` there for that reason.
  /// `form_long_waves.who` (v40, #2331) is set `false` for the same one: it
  /// admits the sentinel only for an importer's unstated facing and defaults to
  /// the concrete `role1s`.
  final bool allowManualClear;

  /// Whether a figure entered new must state this param (taxonomy v40, the
  /// merged pass by / pass through). The figure editor seeds it
  /// [ParamVocab.unspecified] ([Taxonomy.entryParams]) and will not save a
  /// figure added in that edit while it is still unstated
  /// ([Taxonomy.unstatedRequiredParams]). It says nothing about a figure that
  /// leaves the param out, which still means [defaultValue], and a figure
  /// already stored unstated (an import, or one converted from before v40)
  /// opens and saves as it is. Requires [choices] to admit the sentinel.
  final bool requiredOnEntry;

  /// A [ParamKind.places] spec's own upper bound, below the kind's 10
  /// ([placesMax]). Null keeps the kind's. `zig_zag.places` (taxonomy v41,
  /// #2705) is the first to set it, to 5. [validate], the figure editor's
  /// field, the wording-condition range and the param opposites all read the
  /// bound through [placesMax], so they agree on what the param can hold.
  final int? maxPlaces;

  /// The largest value this [ParamKind.places] spec accepts: [maxPlaces], else
  /// the kind's 10.
  int get placesMax => maxPlaces ?? 10;

  /// Whether this [ParamKind.places] spec also takes half a place,
  /// [halfPlaceValue], below its whole places. `zig_zag.places` (taxonomy v41,
  /// #2919) is the only one: a Caller's Box "veer", one slide of a zig zag and
  /// no zag. The half is the number `0.5`, as a rotation stores its quarter
  /// steps (maintainer, 2026-12-12; rejected: the string `"1/2"`, a second
  /// string in a kind whose only string is the sentinel, and a param kind of
  /// its own). [validate], [placesValues], the figure editor, the param
  /// opposites and the snippet signature read it. A wording condition does
  /// not: a dialect's zig zag wording never applies to a veer (the
  /// renderer's `_resolvedMoveWording`), so its places stay whole.
  final bool halfPlace;

  /// Whether this [ParamKind.places] spec also takes 0, no places at all.
  /// `cast.places` (taxonomy v41, survey batch F) is the only one: a loop,
  /// which turns out as a cast does and comes back to the same place (the
  /// maintainer, 2026-12-12: "`cast`, but updated to accept 0 places").
  /// [validate], [placesValues], the figure editor and the param opposites
  /// read it. A wording condition's range stays 1 and up.
  final bool zeroPlace;

  /// Whether [value] belongs to this parameter's domain.
  bool validate(Object? value) {
    switch (kind) {
      case ParamKind.dancerSet:
      case ParamKind.dancerPair:
        return value is String &&
            (choices ?? ParamVocab.dancerSets).contains(value);
      case ParamKind.dancerList:
        return isValidDancerList(value, choices ?? ParamVocab.dancerSets);
      case ParamKind.handedness:
      case ParamKind.shoulder:
        // `choices` is optional here too (issue #726): when a spec narrows
        // the domain — or opts into the `unspecified` sentinel — `choices` is
        // the single shared domain between this validator and the editor
        // (`FigureParamEditor`'s dropdown), so both MUST consult it rather
        // than the fixed vocabulary. A spec that omits `choices` keeps
        // exactly today's strict domain.
        return value is String && (choices ?? ParamVocab.sides).contains(value);
      case ParamKind.spinDirection:
        return value is String && (choices ?? ParamVocab.spins).contains(value);
      case ParamKind.rotation:
        // A rotation is numeric, but a spec MAY opt into the "source stated
        // nothing" sentinel by listing it in [choices] (taxonomy v22: the
        // merged gate's `travel` — ContraDB's gate states an ending facing and
        // no turn amount at all, so a numeric default there would fabricate
        // one). The opt-in is deliberate: rotation params that omit `choices`
        // keep the strict numeric domain.
        if (value is String) {
          return choices != null &&
              value == ParamVocab.unspecified &&
              choices!.contains(value);
        }
        return value is num &&
            value >= 0.25 &&
            value <= 2.5 &&
            (value * 4) % 1 == 0;
      case ParamKind.places:
        // Like a rotation, a count of places MAY opt into the "source stated
        // nothing" sentinel by listing it in [choices] (taxonomy v39:
        // `circle.places` and `star.places`, which a dance may leave unstated).
        if (value is String) {
          return choices != null &&
              value == ParamVocab.unspecified &&
              choices!.contains(value);
        }
        if (halfPlace && value == halfPlaceValue) return true;
        if (zeroPlace && value == 0) return true;
        return value is int && value >= 1 && value <= placesMax;
      case ParamKind.number:
        return value is int && value >= 0 && value <= 99;
      case ParamKind.fraction:
        return value is String &&
            (choices ?? ParamVocab.fractions).contains(value);
      case ParamKind.beats:
        return value is int && value >= 0 && value <= 64;
      case ParamKind.direction:
        return value is String &&
            (choices ?? ParamVocab.directions).contains(value);
      case ParamKind.choice:
        return value is String && (choices?.contains(value) ?? false);
      case ParamKind.text:
        return value is String;
      case ParamKind.flag:
        return value is bool;
    }
  }
}

/// Whether [value] is a valid [ParamKind.dancerList] over [domain]: a
/// non-empty list of tokens from [domain], none repeated, with a token of
/// [ParamVocab.soloDancerTokens] only as the list's one entry (ADR-006 §5.2).
bool isValidDancerList(Object? value, List<String> domain) {
  if (value is! List || value.isEmpty) return false;
  final seen = <String>{};
  for (final token in value) {
    if (token is! String || !domain.contains(token) || !seen.add(token)) {
      return false;
    }
  }
  return value.length == 1 || !value.any(ParamVocab.soloDancerTokens.contains);
}
