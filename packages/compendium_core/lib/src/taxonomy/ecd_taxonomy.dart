import '../model/enums.dart';
import 'mirror_figures.dart';
import 'move_def.dart';
import 'param_types.dart';
import 'taxonomy.dart';

/// Version of the English Country Dance taxonomy (ADR-006). Like
/// [contraTaxonomyVersion], a documentary marker that nothing reads at
/// runtime, logged under "ECD taxonomy versions" (inside "Taxonomy version
/// history") in `docs/design/figure-taxonomy.md`. Version 1 is the registry ADR-006 §7
/// accepted; version 2 adds `spiral` (#2874), a double figure eight's
/// `crosses` and `casts` (#2863), the destinations of #2860 (§6.4), a
/// balance's formation (#2809), a Mad Robin's `double` (#2862), a container's
/// destination (#2875), a hey for five (#2873), the head couples and the
/// head and side dancers by role as selectors (#2864), a set's [ecdSetBothSidesParam] (#2850),
/// end facing built from selectors, with a `custom` fallback and a `face`
/// step of its own (#2861), mirror figures (#2829): a `mirror` shoulder on
/// shoulder round, siding and back to back, a `mirror` hand on hand and arm
/// turns, and a turn single toward or away from the partner, three
/// movements contra already had, each twinned with contra's: turn as a
/// couple (#2964), California twirl (#2965) and courtesy turn (#2966), a
/// shoulder round that names its shoulder once (#2945), a forward and back
/// on the right or left diagonal (#2968), and a slow circular hey with no
/// count that reads "a slow circular hey". Version 3 adds the end and middle
/// dancers by role as selectors.
const int ecdTaxonomyVersion = 3;

/// `ecd_set.bothSides` (ECD taxonomy v2, #2850): whether a set goes to its
/// `direction` and back to the other side (true, the default) or to that one
/// side only (false). Canonical text holds the flag by this name; the display
/// and the figure editor word it from the direction ("and right" after a set
/// to the left, "and left" after one to the right).
const String ecdSetBothSidesParam = 'bothSides';

/// The prefix of every ECD move ID (ADR-006 §5.1). The IDs in ADR-006's
/// tables are written without it.
const String _p = 'ecd_';

/// The selectors an ECD `who` or `whom` may name (ADR-006 §6.2), in that
/// list's order, then the single-dancer tokens, the fifth couple's
/// ([ecdFifthCoupleDancers]) last among them, then [ParamVocab.unspecified].
///
/// Gendered role terms are never a selector: storage is role-neutral
/// (`role1s`/`role2s`), and the dialect names the roles (§4, §9.1 point 7).
const List<String> ecdSelectors = [
  'everyone',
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
  'prevPartners',
  'nextPartners',
  'thirdPartners',
  'fourthPartners',
  'fifthPartners',
  'firstCorners',
  'secondCorners',
  'corners',
  'longCorners',
  'firstDiagonals',
  'secondDiagonals',
  'diagonal',
  'actives',
  'couples',
  // ECD taxonomy v2 (#2864): the head couples beside the side couples, and
  // the head and side dancers by role, which are the square's tokens
  // (`squareSelectors`). Their words follow the dialect, as the square's do
  // (`squareRoleSelectorWords`: "head larks").
  'headCouples',
  'sideCouples',
  'headRole1s',
  'headRole2s',
  'sideRole1s',
  'sideRole2s',
  'centers',
  'top',
  'bottom',
  'ends',
  'middles',
  // ECD taxonomy v3: the end and middle dancers by role ("the end men", "the
  // middle ladies"), beside the groups they are part of. Worded by the
  // dialect, as the head and side dancers are.
  'endRole1s',
  'endRole2s',
  'middleRole1s',
  'middleRole2s',
  'leftFile',
  'rightFile',
  ...ParamVocab.singleDancers,
  ...ecdFifthCoupleDancers,
  ParamVocab.unspecified,
];

/// The fifth couple's two dancers (ECD taxonomy v2, at the maintainer's
/// request): an English set can run to five couples (`fives`), and a figure
/// can name any one of its dancers (ADR-006 §6.2). Keeping them ECD's alone is
/// the author's call: contra's [ParamVocab.singleDancers] still stop at the
/// fourth couple, since nobody has asked for a fifth there, and adding them
/// would change contra's taxonomy too.
const List<String> ecdFifthCoupleDancers = ['fivesRole1', 'fivesRole2'];

/// `ecd_balance.formation` (ECD taxonomy v2, #2809): the shape the dancers
/// balance in. The set shapes the maintainer ruled on for ECD destinations
/// (#2860: line of four, square, diamond, Becket) and a ring, chosen by the
/// maintainer on 2026-12-12. Any other shape is [balanceFormationCustom],
/// with its own words; waves stay with the wave movements. `ring` is the
/// value the `ecd_balance_ring` alias pins.
const List<String> ecdBalanceFormations = [
  'ring',
  'lineOfFour',
  'square',
  'diamond',
  'becket',
  balanceFormationCustom,
  ParamVocab.unspecified,
];

/// The stated endpoints an ECD movement can carry in `destination` (ADR-006
/// §6.4), in camelCase (§6.1), then [ParamVocab.unspecified]. A figure that
/// states none stores none, which reads the same as the sentinel. A cast
/// can also end at the `top` or `bottom` of the set (§9.4).
const List<String> ecdDestinations = [
  ..._statedDestinations,
  ParamVocab.unspecified,
];

const List<String> _statedDestinations = [
  'place',
  'firstPlace',
  'secondPlace',
  'thirdPlace',
  'fourthPlace',
  'fifthPlace',
  'sixthPlace',
  'originalPlaces',
  'progressedPlace',
  'partnersPlace',
  'neighborsPlace',
  'diagonalsPlace',
  'allImproper',
  'allProper',
  // v2 (#2860, ADR-006 §6.4). `placeOf` names whose place in
  // `destinationOf`; `custom` holds its words in `destinationText`
  // (`param_types.dart`). A line of four takes its facing from the
  // movement's `endFacing`, and a square or Becket here is only where the
  // figure ends, never the dance's formation (the maintainer, 2026-12-12).
  'placeOf',
  'lineOfFour',
  'square',
  'diamond',
  'becket',
  'custom',
];

const _u = ParamVocab.unspecified;

// `who` is a list (§5.2). An unstated one is `["unspecified"]`; the editor
// suggests `["everyone"]` (§9.1 point 5).
const _who = ParamSpec(
  ParamKind.dancerList,
  defaultValue: [_u],
  entryDefault: ['everyone'],
  choices: ecdSelectors,
);
const _whom = ParamSpec(
  ParamKind.dancerSet,
  defaultValue: _u,
  choices: ecdSelectors,
);
const _hand = ParamSpec(
  ParamKind.handedness,
  defaultValue: _u,
  choices: ['right', 'left', _u],
);
const _shoulder = ParamSpec(
  ParamKind.shoulder,
  defaultValue: _u,
  choices: ['right', 'left', _u],
);

/// The shoulder of ECD `shoulder_round`, `siding` and `back_to_back` (ECD
/// taxonomy v2): a side, or [mirrorSide], the same token contra's shoulder
/// round takes. The maintainer ruled the shoulder round's shape on 12
/// December 2026 (#2829), and on 13 December that siding and back to back
/// carry a mirror too. ECD's mirror has no `center`: English mirror figures
/// rarely have one pair splitting the other.
const _shoulderOrMirror = ParamSpec(
  ParamKind.shoulder,
  defaultValue: _u,
  choices: ['right', 'left', mirrorSide, _u],
);

/// The hand of ECD `hand_turn` and `arm_turn` (ECD taxonomy v2, after
/// #2829): a side, or [mirrorSide], as contra's allemande takes it. The
/// maintainer ruled on 13 December 2026 that hand and arm turns carry a
/// mirror. No `center`, as for [_shoulderOrMirror].
const _handOrMirror = ParamSpec(
  ParamKind.handedness,
  defaultValue: _u,
  choices: ['right', 'left', mirrorSide, _u],
);
const _spin = ParamSpec(
  ParamKind.spinDirection,
  defaultValue: _u,
  choices: ['clockwise', 'counterclockwise', _u],
);
const _side = ParamSpec(
  ParamKind.choice,
  defaultValue: _u,
  choices: ['left', 'right', _u],
);
const _travel = ParamSpec(ParamKind.rotation, defaultValue: _u, choices: [_u]);
const _places = ParamSpec(ParamKind.places, defaultValue: _u, choices: [_u]);
const _changes = ParamSpec(ParamKind.places, defaultValue: _u, choices: [_u]);
const _fraction = ParamSpec(
  ParamKind.fraction,
  defaultValue: _u,
  choices: ['quarter', 'half', 'threeQuarter', 'full', _u],
);

/// The values an ECD `endFacing` can hold (ADR-006 §6.1), then
/// [ParamVocab.unspecified]: the four directions, a dancer faced
/// ([ecdEndFacingDancer], who in [ecdEndFacingWhomParam]), and `custom`
/// with its own words in [ecdEndFacingTextParam] (v2, #2861; the
/// maintainer, 10 and 13 December 2026).
const List<String> ecdEndFacings = [
  'up',
  'down',
  'in',
  'out',
  ecdEndFacingDancer,
  ecdEndFacingCustom,
  ParamVocab.unspecified,
];

// Every movement that takes a `destination` takes `endFacing` too (v2,
// #2861; the maintainer, 13 December 2026), so a line of four's facing and
// "end facing first corner" can be stated wherever the dancers travel.
const _endFacing = ParamSpec(
  ParamKind.choice,
  defaultValue: _u,
  choices: ecdEndFacings,
);
const _endFacingWhom = ParamSpec(
  ParamKind.dancerSet,
  defaultValue: _u,
  choices: ecdSelectors,
);
const _endFacingText = ParamSpec(ParamKind.text, defaultValue: '');
const _destination = ParamSpec(
  ParamKind.choice,
  defaultValue: _u,
  choices: ecdDestinations,
);
// A cast also ends at the top or the bottom of the set, as contra's `cast`
// does ("cast down to bottom"): the maintainer's decision of 2026-11-19.
// `cast_test.dart` pins that the two lists agree.
const _castDestination = ParamSpec(
  ParamKind.choice,
  defaultValue: _u,
  choices: [..._statedDestinations, 'top', 'bottom', _u],
);
const _destinationOf = ParamSpec(
  ParamKind.dancerSet,
  defaultValue: _u,
  choices: ecdSelectors,
);
const _destinationText = ParamSpec(ParamKind.text, defaultValue: '');

/// The params of a structural container's destination in an ECD dance: where
/// the whole group ends (ECD taxonomy v2, #2875). The values are an ECD
/// movement's, without cast's `top` and `bottom`. Read through
/// `container_destination.dart`.
const Map<String, ParamSpec> ecdContainerDestinationParams = {
  'destination': _destination,
  ecdDestinationOfParam: _destinationOf,
  ecdDestinationTextParam: _destinationText,
};
const _no = ParamSpec(ParamKind.flag, defaultValue: false);

ParamSpec _where(List<String> values) =>
    ParamSpec(ParamKind.choice, defaultValue: _u, choices: [...values, _u]);

ParamSpec _beats(int beats) => ParamSpec(ParamKind.beats, defaultValue: beats);

const _heyPaths = ['along', 'across', 'diagonally'];

/// The English Country Dance taxonomy: ADR-006 §7's movements, each stored
/// under an `ecd_` ID (§5.1), with its parameters and draft display.
///
/// Every parameter a source can leave out defaults to
/// [ParamVocab.unspecified] (R2, §5.3), so an imported figure never appears
/// to state a value its source did not. The exceptions are the maintainer's:
/// `forward_and_back.distance` stores a double when none is stated (§7.5,
/// §9.1 point 3), and the flags, which state "no" when absent. The editor's
/// suggestions (`everyone`, a set to the right, a right-shoulder turn
/// single, forward for a forward and back) are [ParamSpec.entryDefault]s,
/// which nothing that reads a stored figure consults.
///
/// Templates use the ECD display notation (§6.3), which the renderer expands
/// (`ecd_display.dart`): `{param}` is a value, `[...]` is dropped when a value
/// inside it is empty, and `{?flag}` keeps its group only while the flag is
/// set. A stated `destination` renders as its own phrase ("back to place",
/// "to second place"). Dialects can reword every movement (R4).
///
/// Beat counts are a starting point: ECD timing is entered in bars and
/// stored in beats through the dance's phrase structure (§5.5), so no
/// movement lists typical counts.
///
/// Containers (`sequence`, `meanwhile`, `modifier`) and the free-text
/// `custom` figure are shared by every form and stay unprefixed (§5.1). An
/// ECD dance reaches `custom` through contra's taxonomy underneath
/// (`shippedTaxonomies.forForm`). The containers are in no taxonomy: they are
/// structural IDs (`model/figure.dart`). An ECD container's own params, such
/// as its destination ([ecdContainerDestinationParams], v2), live in its
/// `params`, as its title does.
final Taxonomy ecdTaxonomy = Taxonomy(
  version: ecdTaxonomyVersion,
  form: DanceForm.ecd,
  moves: [
    // §7.1 Setting, honouring and small gestures.
    MoveDef(
      id: '${_p}set',
      displayName: 'set',
      params: {
        'who': _who,
        'whom': _whom,
        'where': _where(['forward', 'along', 'across']),
        'direction': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          entryDefault: 'right',
          choices: ['right', 'left', _u],
        ),
        // Whether the set goes to both sides (ECD v2, #2850): true is the
        // usual set, to `direction` and then back to the other side ("set
        // left and right"); false is a set to `direction` only ("set left").
        // A set stored before v2 has no value and means both sides, which
        // the one-time `ecdSetBothSidesBackfillDoneKey` sweep writes out.
        ecdSetBothSidesParam: const ParamSpec(
          ParamKind.flag,
          defaultValue: true,
        ),
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{direction}] [{$ecdSetBothSidesParam}] [{where}] '
          '[to {whom}]',
      searchKeywords: const ['set forward', 'setting'],
    ),
    MoveDef(
      id: '${_p}honor',
      displayName: 'honor',
      params: {'who': _who, 'whom': _whom, 'beats': _beats(4)},
      renderTemplate: '{who} step and {move} [{whom}]',
      searchKeywords: const ['honour', 'bow', 'step and honor'],
    ),
    MoveDef(
      id: '${_p}clap',
      displayName: 'clap',
      params: {'beats': _beats(2)},
      renderTemplate: '{move}',
    ),
    MoveDef(
      id: '${_p}set_and_link',
      displayName: 'set and link',
      params: {'beats': _beats(4)},
      renderTemplate: '{move}',
      searchKeywords: const ['link'],
    ),
    // §7.2 Turns.
    MoveDef(
      id: '${_p}turn_single',
      displayName: 'turn single',
      params: {
        'who': _who,
        // The side turned to, or `cloverleaf`: each couple turns away
        // from the other, as the four leaves of a cloverleaf (the
        // maintainer's answer, ADR-006 §9.3). Or, since v2, toward or away
        // from the partner ([ecdTowardPartner], #2829).
        'shoulder': const ParamSpec(
          ParamKind.shoulder,
          defaultValue: _u,
          entryDefault: 'right',
          choices: [
            'right',
            'left',
            'cloverleaf',
            ecdTowardPartner,
            ecdAwayFromPartner,
            _u,
          ],
        ),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{shoulder}] [{destination}] [and face {endFacing}]',
      searchKeywords: const ['cloverleaf turn single'],
    ),
    MoveDef(
      id: '${_p}turn_alone',
      displayName: 'turn alone',
      params: {
        'who': _who,
        'custom': const ParamSpec(ParamKind.text, defaultValue: ''),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{custom}] [and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}hand_turn',
      displayName: 'hand turn',
      params: {
        'who': _who,
        'hand': _handOrMirror,
        'travel': _travel,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{hand}-]{move} [{travel}] [and face {endFacing}] '
          '[, {destination}]',
      searchKeywords: const [
        'right-hand turn',
        'left-hand turn',
        'turn by the right',
        'turn by the left',
        'RH turn',
        'LH turn',
      ],
    ),
    MoveDef(
      id: '${_p}two_hand_turn',
      displayName: 'two-hand turn',
      params: {
        'who': _who,
        'travel': _travel,
        'direction': _spin,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} {move} [{direction}] [{travel}] [and face {endFacing}] '
          '[, {destination}]',
      searchKeywords: const ['two hand turn', 'turn two hands'],
    ),
    MoveDef(
      id: '${_p}arm_turn',
      displayName: 'arm turn',
      params: {
        'who': _who,
        'hand': _handOrMirror,
        'travel': _travel,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} arm [{hand}] [{travel}] [and face {endFacing}] '
          '[, {destination}]',
      searchKeywords: const ['arm right', 'arm left'],
    ),
    MoveDef(
      id: '${_p}shoulder_round',
      displayName: 'shoulder round',
      params: {
        'who': _who,
        'shoulder': _shoulderOrMirror,
        'travel': _travel,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{shoulder}] {move} [{travel}] '
          '[and face {endFacing}] [, {destination}]',
      // "gypsy" is a discouraged term (§7.2): recognised in typed and
      // imported text, flagged by the dialect's discouraged terms
      // (`defaultDiscouragedTerms`), and never offered as a name.
      searchKeywords: const ['gyre', 'gypsy'],
    ),
    MoveDef(
      id: '${_p}swing',
      displayName: 'swing',
      params: {
        'who': _who,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate: '{who} {move} [and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}box_the_gnat',
      displayName: 'box the gnat',
      params: {
        'who': _who,
        // The hand that names the figure: box the gnat is by the right, swat
        // the flea by the left, so this is not a value a source leaves out.
        'hand': const ParamSpec(
          ParamKind.handedness,
          defaultValue: 'right',
          choices: ['right', 'left'],
        ),
        'balance': _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} [{?balance}balance and] {move} '
          '[and face {endFacing}] [, {destination}]',
    ),
    // A couple side by side turning together to face the other way, one
    // walking forward round the other, who backs up (ECD v2, #2964). Contra's
    // `turn_as_couples` is its twin. "Wheel around" names it too (the
    // maintainer, 13 December 2026, recorded in #2964).
    MoveDef(
      id: '${_p}turn_as_couples',
      displayName: 'turn as a couple',
      params: {
        'who': _who,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate: '{who} {move} [and face {endFacing}] [, {destination}]',
      searchKeywords: const [
        'turn as couples',
        'wheel as a couple',
        'wheel as couples',
        'couples wheel',
      ],
    ),
    // Two side by side change places under their raised near hands (ECD v2,
    // #2965). As in contra's `california_twirl`, its twin, the dancers' roles
    // say who goes under, so it has no hand.
    MoveDef(
      id: '${_p}california_twirl',
      displayName: 'California twirl',
      params: {
        'who': _who,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate: '{who} {move} [and face {endFacing}] [, {destination}]',
      searchKeywords: const ['California turn', 'Cal twirl'],
    ),
    // A couple turning together to face back the way they came, one arm
    // round the other's waist (ECD v2, #2966). Contra's `courtesy_turn` is
    // its twin, with the same `whom` (the dancer turned, which no source has
    // named) and `direction`. Unlike contra's, whose rotation defaults to
    // counterclockwise, an ECD courtesy turn's is unspecified until a source
    // states it (R2, §5.3): a default is the maintainer's exception to make.
    // A right and left through's own courtesy turn is that movement's
    // `whom`, never a step of this movement.
    MoveDef(
      id: '${_p}courtesy_turn',
      displayName: 'courtesy turn',
      params: {
        'who': _who,
        'whom': _whom,
        'direction': _spin,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{whom}] [{direction}] [and face {endFacing}] '
          '[, {destination}]',
    ),
    MoveDef(
      id: '${_p}gate',
      displayName: 'gate',
      params: {
        'who': _who,
        'whom': _whom,
        'pair': _whom,
        'direction': _spin,
        'travel': _travel,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} {move} [{whom}] [with {pair}] [{direction}] [{travel}] '
          '[to face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}orbit',
      displayName: 'orbit',
      params: {
        'who': _who,
        'whom': _whom,
        'direction': _spin,
        'travel': _travel,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} {move} [{direction}] [{travel}] [around {whom}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}mad_robin',
      displayName: 'mad robin',
      params: {
        'who': _who,
        'whom': _whom,
        'travel': _travel,
        'direction': _spin,
        // Both couples move (§7.2, #2862); unset, `who` moves round `whom`,
        // who stand, the ECD standard. Stored only while true
        // ([ecdMadRobinDoubleParam]).
        ecdMadRobinDoubleParam: _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{?double}double] {move} [around {whom}] [{direction}] '
          '[{travel}] [and face {endFacing}] [, {destination}]',
    ),
    // §7.3 Rings, stars and balances.
    MoveDef(
      id: '${_p}balance',
      displayName: 'balance',
      params: {
        'who': _who,
        'where': _where(['forward', 'back', 'along', 'across', 'diagonally']),
        'hand': _hand,
        // v2 (#2809): the shape the dancers balance in, with the dancer's own
        // words for a `custom` one. Both unstated by default and stored only
        // while stated, as contra's are.
        balanceFormationParam: const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ecdBalanceFormations,
        ),
        balanceFormationTextParam: const ParamSpec(
          ParamKind.text,
          defaultValue: '',
        ),
        'beats': _beats(4),
      },
      // The `ecd_balance_ring` alias blanks its pinned formation, so a
      // stored balance the ring keeps reading "balance the ring".
      renderTemplate: '{who} [{hand} hand] {move} [{where}] [{formation}]',
    ),
    MoveDef(
      id: '${_p}petronella',
      displayName: 'petronella',
      params: {
        'who': _who,
        'places': _places,
        'direction': _side,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{places}] [to the {direction}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['petronella turn'],
    ),
    MoveDef(
      id: '${_p}circle',
      displayName: 'circle',
      params: {
        'who': _who,
        // Left/right for a ring, clockwise/counter-clockwise single file
        // (§7.3).
        'direction': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['left', 'right', 'clockwise', 'counterclockwise', _u],
        ),
        'places': _places,
        'singleFile': _no,
        'step': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['slipping', 'skipping', _u],
        ),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[{who},] [{?singleFile}single file] {move} [{direction}] '
          '[{places}] [and face {endFacing}] [, {destination}]',
      // "Chase" is a single-file circle (ADR-006 §9.3).
      searchKeywords: const ['ring', 'slip', 'circle half', 'chase'],
    ),
    MoveDef(
      id: '${_p}star',
      displayName: 'star',
      params: {
        'who': _who,
        'hand': _hand,
        'places': _places,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[{who},] [{hand}] hands across [{places}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['hands across', 'right hands across'],
    ),
    MoveDef(
      id: '${_p}form_short_wave',
      displayName: 'form short waves',
      params: {
        'axis': _where(['along', 'across']),
        'balance': _no,
        'center': _whom,
        'centerHand': _hand,
        'sides': _whom,
        'beats': _beats(0),
      },
      renderTemplate: '{move} [{axis}] [{?balance}and balance]',
      searchKeywords: const ['short wave', 'wave of four'],
    ),
    MoveDef(
      id: '${_p}form_long_wave',
      displayName: 'form long waves',
      params: {
        'who': _who,
        'whom': _whom,
        'whomHand': _hand,
        'balance': _no,
        'beats': _beats(0),
      },
      renderTemplate:
          '{who} {move} [with {whom}] [by the {whomHand}] '
          '[{?balance}and balance]',
      searchKeywords: const ['long wave', 'long waves'],
    ),
    // §7.4 Heys, chains and rights-and-lefts.
    MoveDef(
      id: '${_p}circular_hey',
      displayName: 'circular hey',
      params: {
        'who': _who,
        'whom': _whom,
        'slow': _no,
        'changes': _changes,
        'where': _where(['along', 'across', 'diagonally']),
        'shoulder': _shoulder,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[{who} dance] [{changes}] [{?slow}slow] changes of a {move} '
          '[, {whom} pass] [{shoulder} shoulder] [{where}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['square hey'],
    ),
    MoveDef(
      id: '${_p}rights_and_lefts',
      displayName: 'rights and lefts',
      params: {
        'who': _who,
        'whom': _whom,
        'slow': _no,
        'changes': _changes,
        'where': _where(['along', 'across', 'diagonally']),
        'hand': _hand,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[{who} dance] [{changes}] [{?slow}slow] changes of {move} '
          '[, starting with {whom}] [by the {hand}] [{where}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}chain',
      displayName: 'chain',
      params: {
        'who': _who,
        'hand': _hand,
        'where': _where(['along', 'across', 'diagonally']),
        'open': _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{hand}-hand] [{?open}open] {move} [{where}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}figure_eight',
      displayName: 'figure eight',
      params: {
        'who': _who,
        'whom': _whom,
        'where': _where(['up', 'down', 'across']),
        'fraction': _fraction,
        'lead': _whom,
        'double': _no,
        // v2 (#2863): in a double figure eight, the couple that starts by
        // crossing and the couple that starts by casting. Stored only while
        // they name dancers ([ecdFigureEightStartParams]).
        ecdFigureEightCrossesParam: _whom,
        ecdFigureEightCastsParam: _whom,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{fraction}] [{?double}double] {move} [{where}] '
          '[through {whom}] [{lead} leading] '
          '$ecdFigureEightStartGroup [and face {endFacing}] [, {destination}]',
      searchKeywords: const ['figure 8', 'half figure 8', 'double figure 8'],
    ),
    MoveDef(
      id: '${_p}dolphin_hey',
      displayName: 'dolphin hey',
      params: {
        'who': _who,
        'whom': _whom,
        'shoulder': _shoulder,
        'where': _where(_heyPaths),
        'fraction': _fraction,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '[{fraction}] {move} [{where}] [: {who}] [pass {whom}] '
          '[{shoulder} shoulder to start] [, end facing {endFacing}] '
          '[, {destination}]',
    ),
    MoveDef(
      id: '${_p}hey_for_three',
      displayName: 'hey for three',
      params: {
        'who': _who,
        'whom': _whom,
        'shoulder': _shoulder,
        'where': _where(_heyPaths),
        'fraction': _fraction,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '[{fraction}] {move} [{where}] [, {who}] [pass {whom}] '
          '[{shoulder} shoulder to start] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['reel of three'],
    ),
    MoveDef(
      id: '${_p}hey_for_four',
      displayName: 'hey for four',
      params: {
        'who': _who,
        'whom': _whom,
        'shoulder': _shoulder,
        'where': _where(_heyPaths),
        'fraction': _fraction,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '[{fraction}] {move} [{where}] [, {who}] [pass {whom}] '
          '[{shoulder} shoulder to start] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['reel of four', 'straight hey'],
    ),
    // v2 (#2873): a hey for five, five dancers weaving along a line. A
    // movement of its own, shaped as `hey_for_six` is, by the maintainer's
    // choice of 13 December 2026 (ADR-006 §7.4, Q4).
    MoveDef(
      id: '${_p}hey_for_five',
      displayName: 'hey for five',
      params: {
        'who': _who,
        'whom': _whom,
        'shoulder': _shoulder,
        'where': _where(_heyPaths),
        'fraction': _fraction,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '[{fraction}] {move} [{where}] [, {who}] [pass {whom}] '
          '[{shoulder} shoulder to start] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['hey for 5', 'reel of five'],
    ),
    MoveDef(
      id: '${_p}hey_for_six',
      displayName: 'hey for six',
      params: {
        'who': _who,
        'whom': _whom,
        'shoulder': _shoulder,
        'where': _where(_heyPaths),
        'fraction': _fraction,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '[{fraction}] {move} [{where}] [, {who}] [pass {whom}] '
          '[{shoulder} shoulder to start] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['hey for 6', 'reel of six'],
    ),
    MoveDef(
      id: '${_p}tandem_reel',
      displayName: 'tandem reel',
      params: {
        'who': _who,
        'whom': _whom,
        'shoulder': _shoulder,
        'where': _where(_heyPaths),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '{who} [{where}] {move} [with {whom}] [{shoulder} shoulder to start] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['Shetland reel'],
    ),
    MoveDef(
      id: '${_p}mirror_hey',
      displayName: 'mirror hey',
      params: {
        'who': _who,
        'whom': _whom,
        'fraction': _fraction,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate:
          '[{fraction}] {move} [, {who} splitting] [{whom} to start] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['Grimstock hey', 'mirror heys'],
    ),
    MoveDef(
      id: '${_p}grand_chain',
      displayName: 'grand chain',
      params: {
        'who': _who,
        'whom': _whom,
        'changes': _changes,
        'hand': _hand,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[{who} dance] [{changes}] changes of a {move} '
          '[, starting with {whom}] [by the {hand}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    // §7.5 Crossing, passing and travelling.
    MoveDef(
      id: '${_p}cross',
      displayName: 'cross',
      params: {
        'who': _who,
        'shoulder': _shoulder,
        'where': _where(['diagonally', 'along', 'across', 'up', 'down']),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [passing {shoulder} shoulder] [{where}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['cross over', 'cross the set'],
    ),
    MoveDef(
      id: '${_p}right_left_through',
      displayName: 'right and left through',
      params: {
        // The four dancers who take part, usually two couples (§9.1).
        'who': _who,
        'whom': _whom,
        'where': _where(['along', 'across', 'diagonally']),
        'withHands': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['yes', 'no', _u],
        ),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[{who} dance a] {move} [{where}] [, {withHands}] '
          '[, courtesy turning {whom}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}fall_back',
      displayName: 'fall back',
      params: {
        'who': _who,
        'whom': _whom,
        // An unstated `where` is read as across, which is not shown (§7.5).
        'where': _where(['across', 'along', 'diagonally', 'up', 'down']),
        'distance': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['double', 'single', _u],
        ),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [with {whom}] [{where}] [a {distance}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}forward_and_back',
      displayName: 'forward and back',
      params: {
        'who': _who,
        // Forward is the editor's suggestion, as a double is. A right or
        // left diagonal (ECD taxonomy v2, #2968) is the shared direction
        // vocabulary's `rightDiagonal`/`leftDiagonal`, added to this
        // `choice` (not a `direction` kind, which would word `up` as
        // "facing up"); the display words them ([ecdTemplateFor]).
        'where': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          entryDefault: 'forward',
          choices: [
            'up',
            'down',
            'forward',
            'rightDiagonal',
            'leftDiagonal',
            _u,
          ],
        ),
        'formation': _where([
          'linesOfThree',
          'linesOfFour',
          'linesOfFive',
          'linesOfSix',
          'inARing',
        ]),
        // A double when the source gives no distance (the one exception to
        // R2, §7.5, §9.1 point 3), so `distance` never stores the sentinel.
        'distance': const ParamSpec(
          ParamKind.choice,
          defaultValue: 'double',
          choices: ['double', 'single'],
        ),
        'goBack': _no,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{formation}] {where} a {distance} [{?goBack}and back]',
      searchKeywords: const [
        'up a double',
        'down a double',
        'lines forward and back',
        'forward a double',
      ],
    ),
    MoveDef(
      id: '${_p}back_to_back',
      displayName: 'back-to-back',
      params: {
        'who': _who,
        'shoulder': _shoulderOrMirror,
        'travel': _travel,
        'where': _where(['across', 'along']),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{shoulder}-shoulder] {move} [{where}] [{travel}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['back to back'],
    ),
    MoveDef(
      id: '${_p}siding',
      displayName: 'siding',
      params: {
        'who': _who,
        'shoulder': _shoulderOrMirror,
        'where': _where(['across', 'along']),
        'style': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['straight', 'swirly', _u],
        ),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{shoulder}-shoulder] [{style}] {move} [{where}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['side', 'sharp siding', 'Playford siding'],
    ),
    MoveDef(
      id: '${_p}pass_through',
      displayName: 'pass through',
      params: {
        'who': _who,
        'where': _where(['along', 'across', 'diagonally', 'up', 'down']),
        'shoulder': _shoulder,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{shoulder} shoulders] [{where}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}promenade',
      displayName: 'promenade',
      params: {
        'who': _who,
        'where': _where(['along', 'across', 'up', 'down']),
        'direction': _spin,
        'fraction': _fraction,
        'places': _places,
        'singleFile': _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} [{?singleFile}single file] {move} [{fraction}] [{places}] '
          '[{direction}] [{where}] [and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}poussette',
      displayName: 'poussette',
      params: {
        // The dancers who push, or push first (§7.5, Q8).
        'who': _who,
        'whom': _whom,
        'fraction': _fraction,
        'direction': _spin,
        // Whether `who` pushes or draws (ADR-006 §9.3). Unstated reads as
        // push, which is what `who` names (Q8).
        'style': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['push', 'draw', _u],
        ),
        'switchPush': _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '[with {whom},] [{fraction}] {move} [{direction}] [, {who}] '
          '[{style}] [{?switchPush}first] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['draw poussette'],
    ),
    MoveDef(
      id: '${_p}arch',
      displayName: 'arch',
      params: {'who': _who, 'beats': _beats(4)},
      renderTemplate: '{who} {move}',
    ),
    MoveDef(
      id: '${_p}rollaway',
      displayName: 'roll away',
      params: {
        'who': _who,
        'whom': _whom,
        'where': _where(['along', 'across', 'up', 'down']),
        'halfSashay': _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{whom}] [{where}] [{?halfSashay}with a half sashay] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['rollaway'],
    ),
    MoveDef(
      id: '${_p}change_places',
      displayName: 'change places',
      params: {
        'who': _who,
        'whom': _whom,
        // `none` is "without hands" (§7.5).
        'hand': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          choices: ['right', 'left', 'none', _u],
        ),
        'where': _where(['along', 'across', 'diagonally', 'up', 'down']),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [with {whom}] [{hand}] [{where}] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['change', 'trade places'],
    ),
    MoveDef(
      id: '${_p}pull_by',
      displayName: 'pull by',
      params: {
        'who': _who,
        'whom': _whom,
        'hand': _hand,
        'where': _where(['along', 'across', 'diagonally']),
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(2),
      },
      renderTemplate:
          '{who} [{hand} hand] {move} [{whom}] [{where}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}contra_corners',
      displayName: 'contra corners',
      params: {
        // The dancers who turn their corners, usually the 1s.
        'who': _who,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(16),
      },
      renderTemplate: '{who} {move} [and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}lead',
      displayName: 'lead',
      params: {
        'who': _who,
        'where': _where(['up', 'down', 'out', 'toTheMiddle', 'back']),
        'whom': _whom,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      renderTemplate:
          '{who} {move} [{where}] [through {whom}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}cast',
      displayName: 'cast',
      // One parameter shape with contra's `cast` (v40, #770), so a
      // contra-imported English dance re-read one to one (F5, since
      // retired, ADR-010 §9): the
      // maintainer's decision of 2026-11-19 (§7.5, §9.4).
      params: {
        'who': _who,
        // `left`/`right` is the shoulder turned over, not a side of the set:
        // clockwise is over the right shoulder, counterclockwise the left.
        'direction': _where(['left', 'right', 'up', 'down']),
        // "Cast off" is `down`, one place, unless a number is stated.
        'places': _places,
        'whom': _whom,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _castDestination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(4),
      },
      // `{direction}` is always worded: "back" when unstated, "back left",
      // "back right", "up" or "down" (`ecdSlotWords`).
      renderTemplate:
          '{who} {move} {direction} [{places}] [around {whom}] '
          '[{destination}] [and face {endFacing}]',
      searchKeywords: const ['cast off', 'cast up', 'cast down'],
    ),
    MoveDef(
      id: '${_p}galop',
      displayName: 'galop',
      params: {
        'who': _who,
        'where': _where(['up', 'down', 'along', 'across']),
        'goBack': _no,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} {move} [{where}] [{?goBack}and back] '
          '[and face {endFacing}] [, {destination}]',
      searchKeywords: const ['gallop'],
    ),
    // The set travelling single file round a ring while winding in towards
    // the centre or out of it (#2874; ADR-006 §7.5, §9.7). A fall back after
    // it is its own figure.
    MoveDef(
      id: '${_p}spiral',
      displayName: 'spiral',
      params: {
        'who': _who,
        'inOut': _where(['in', 'out']),
        'direction': _spin,
        'travel': _travel,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{who} {move} [{inOut}] [{direction}] [{travel}] '
          '[and face {endFacing}] [, {destination}]',
    ),
    MoveDef(
      id: '${_p}chevron',
      displayName: 'chevron',
      params: {
        // The crossing pair; `whom` is the casting pair (§7.5, Q10d).
        'who': _who,
        'shoulder': _shoulder,
        'whom': _whom,
        'castShoulder': _shoulder,
        'endFacing': _endFacing,
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'destination': _destination,
        ecdDestinationOfParam: _destinationOf,
        ecdDestinationTextParam: _destinationText,
        'beats': _beats(8),
      },
      renderTemplate:
          '{move}: {who} cross [passing {shoulder} shoulder] and back into '
          'the other pair\'s places [, as {whom} cast] '
          '[over the {castShoulder} shoulder] '
          '[and face {endFacing}] [, {destination}]',
      // "Pothooks" is read as chevron for now (§9.1 point 8); whether it is
      // a separate figure is open (ADR-006 §9.8).
      searchKeywords: const ['pothooks'],
    ),
    // A facing with no movement before it: "all face up", "turn to face
    // partner" (v2, #2861; ADR-006 §7.5, §9.7). Two beats by default and
    // none in a sequence when the user says so: the maintainer, 13 December
    // 2026, who may make the default none after user feedback. The editor
    // seeds `up`, the commonest facing, so a step entered new says one.
    MoveDef(
      id: '${_p}face',
      displayName: 'face',
      params: {
        'who': _who,
        'endFacing': const ParamSpec(
          ParamKind.choice,
          defaultValue: _u,
          entryDefault: 'up',
          choices: ecdEndFacings,
        ),
        ecdEndFacingWhomParam: _endFacingWhom,
        ecdEndFacingTextParam: _endFacingText,
        'beats': _beats(2),
      },
      renderTemplate: '{who} {move} [{endFacing}]',
      searchKeywords: const ['turn to face', 'all face up', 'face partner'],
    ),
    MoveDef(
      id: '${_p}bend_line',
      displayName: 'bending the line',
      params: {'who': _who, 'beats': _beats(0)},
      renderTemplate: '{move}',
      searchKeywords: const ['bend the line'],
    ),
  ],
  aliases: const [
    // Stored under its own ID so the two names never merge (§7.2), as in
    // contra.
    MoveAlias(
      id: '${_p}swat_the_flea',
      displayName: 'swat the flea',
      targetMove: '${_p}box_the_gnat',
      pinnedParams: {'hand': 'left'},
      inversePairId: '${_p}box_the_gnat',
    ),
    // v2 (#2809): a movement until v1, now a balance in a ring, as contra's
    // `balance_the_ring` is. Stored under its own id and listed as a move,
    // so its figures and any dialect name for it are unchanged. It pins the
    // whole set, as the editor seeds `who`, and what a v1 balance the ring
    // left unsaid, an unstated hand and direction: only a figure a v1 build
    // could store routes to it, and one naming a subset, a hand or a
    // direction stays an `ecd_balance` in a ring, which shows them. Routes to
    // `ecd_balance` when any pin changes, and back again.
    MoveAlias(
      id: '${_p}balance_ring',
      displayName: 'balance the ring',
      targetMove: '${_p}balance',
      pinnedParams: {
        'who': ['everyone'],
        balanceFormationParam: 'ring',
        'hand': _u,
        'where': _u,
      },
      inversePairId: '${_p}balance',
      listedAsMove: true,
    ),
    // A hand cast is a gate, pinning nothing (the maintainer's decision of
    // 2026-11-19, §9.4), as contra's `hand_cast` is. Listed as a move of
    // its own, so search can name it and a dialect's name for gate never
    // renames it.
    MoveAlias(
      id: '${_p}hand_cast',
      displayName: 'hand cast',
      targetMove: '${_p}gate',
      listedAsMove: true,
    ),
  ],
);
