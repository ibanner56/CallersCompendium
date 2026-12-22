/// Shared parameter value types for the figure taxonomy.
///
/// These are the small closed enums that several figures share
/// (`docs/taxonomy.md`, "Shared parameter vocabulary"). Figure-specific value
/// sets stay with their figure.
library;

import 'dart:async';

final Object _countedAfterOpeningKey = Object();

/// Runs [body] with the numbered neighbours **counted after the opening
/// progression** (`docs/fundamentals.md` §10.18): every neighbour set that
/// names a distance along the set ([WhoSet.distance]), and every allemande of
/// one role with the next or previous neighbours' (`Allemande.amongNeighbours`),
/// is read one grouping further on than its name counts from the dancers'
/// starting places.
///
/// It is the reading of a record that opens with its progression and numbers
/// its neighbours from there: N1 the neighbours that progression brings, N0
/// the ones the dancers started beside, N2 the ones after N1. *(User-ruled
/// 2026-12-22, Hudson: add the reading "only for dances that open with their
/// progression".)* How the Caller's Box bridge uses it is the agent's call:
/// it runs a record's readings this way as its last resort, only when the
/// record did not compile as written and only where the reading's first
/// figure is its progression, keeps the result only if the dance then
/// compiles (or crashes), marks the run with a warning, and never reads a
/// stored dance so.
T withNeighboursCountedAfterOpening<T>(T Function() body) =>
    runZoned(body, zoneValues: {_countedAfterOpeningKey: true});

/// What [withNeighboursCountedAfterOpening] adds to a numbered neighbour
/// set's distance: one grouping under it, nothing otherwise.
int get neighbourCountShift =>
    Zone.current[_countedAfterOpeningKey] == true ? 1 : 0;

/// Which hand a figure is danced with.
///
/// For `star` this also selects the rotation direction (left hand in the centre
/// turns the ring counter-clockwise); for `chain` and `allemande` it is the
/// hand used and has no positional effect.
enum Hand {
  left('left'),
  right('right');

  const Hand(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  static Hand? fromKey(String key) {
    for (final value in Hand.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// The direction a ring figure turns.
///
/// **`left` is clockwise and `right` is counter-clockwise** — the reverse of
/// the naive reading, and one of the three unrelated meanings the `turn`
/// parameter carries across the taxonomy. Always resolve `turn` per move.
enum CircleDirection {
  left('left'),
  right('right');

  const CircleDirection(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  /// The sign applied to `places` to get a corner-ring offset: counter-
  /// clockwise is positive, matching `rotateHandsFourRings`.
  int get ringSign => this == CircleDirection.right ? 1 : -1;

  static CircleDirection? fromKey(String key) {
    for (final value in CircleDirection.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// The dancer sets a figure's `who` parameter can name.
///
/// Canonical spelling is **plural with numbered roles**, matching the form real
/// dance records arrive in (`docs/taxonomy.md`, "The `who` vocabulary"). The
/// older singular and role-name spellings are accepted as aliases at the JSON
/// parse boundary only, so the pure core sees exactly one vocabulary.
///
/// Note that `ones`/`twos` are **couple numbers** while `role1s`/`role2s` are
/// **roles** — two different concepts with confusable names.
enum WhoSet {
  role1s('role1s', aliases: {'larks', 'lark'}),
  role2s('role2s', aliases: {'robins', 'robin'}),
  ones('ones', aliases: {'1s', 'one'}),
  twos('twos', aliases: {'2s', 'two'}),
  partners('partners', aliases: {'partner'}),
  neighbors('neighbors', aliases: {'neighbor'}),

  /// Your partner's counterpart one hands four up or down the set: the dancer
  /// of the opposite role and the same couple number in a neighbouring hands
  /// four. *(User-ruled 2026-11-22.)* Not a distance set: a figure naming
  /// shadows pairs whoever stands together, in whichever band phase they
  /// stand together in, unless it also names a distance set, which then picks
  /// the phase ([Operation.apply]).
  shadows('shadows', aliases: {'shadow'}),
  prevNeighbors('prevNeighbors', aliases: {'prevNeighbor'}, distance: -1),
  nextNeighbors('nextNeighbors', aliases: {'nextNeighbor'}, distance: 1),
  thirdNeighbors('thirdNeighbors', aliases: {'thirdNeighbor'}, distance: 2),
  fourthNeighbors('fourthNeighbors', aliases: {'fourthNeighbor'}, distance: 3),
  everyone('everyone', aliases: {'all'});

  const WhoSet(this.key, {this.aliases = const {}, int? distance})
    : _fromTheStart = distance;

  /// The canonical value as it appears in the external JSON.
  final String key;

  /// Legacy spellings accepted on input and normalized to [key].
  final Set<String> aliases;

  /// How many **groupings** away this set reaches, signed by the direction the
  /// naming dancer travels, or `null` for a set inside the current hands four.
  ///
  /// The dance counts your current neighbours as the first, so the *next*
  /// neighbours are one grouping on (`+1`) and the *third* are two (`+2`).
  /// `prevNeighbors` reaches one grouping back against the direction of travel
  /// (`-1`).
  ///
  /// Read under [withNeighboursCountedAfterOpening] every one is a grouping
  /// further on ([neighbourCountShift]): the first neighbours are then the
  /// ones the opening progression brings, so the *next* are two groupings
  /// from where the dancers started and the *previous* are the ones they
  /// started beside (`0`).
  int? get distance =>
      _fromTheStart == null ? null : _fromTheStart + neighbourCountShift;

  /// [distance] as the set's name counts it from the dancers' starting
  /// places, before [neighbourCountShift].
  final int? _fromTheStart;

  /// Whether this set names dancers a **fixed distance** along the set,
  /// outside the current hands four.
  ///
  /// `shadows` also names dancers in another hands four, but has no distance:
  /// it is re-banded by whichever phase its pairs stand together in, not by
  /// parity, so it is not one of these.
  ///
  /// A distance reference cannot be resolved from a single band, so
  /// [Operation.apply] re-bands the set before the figure runs rather than
  /// letting the band-scoped resolvers return the empty set — which would turn
  /// the figure into a silent no-op and then compare the result against the
  /// oracle anyway.
  bool get isCrossHandsFour => distance != null;

  /// Whether the resolution rule has been verified against a worked example at
  /// this distance.
  ///
  /// Every distance now has one. `nextNeighbors`, `thirdNeighbors` and
  /// `fourthNeighbors` appear in *Sleepless at Pinewoods*, whose grand right
  /// and left goes out to the fourth neighbours and retraces past the third
  /// and the second. `prevNeighbors` — the one set reached *against* the
  /// direction of travel — appears in *Becky's Brouhaha* and *Jet Lag*, which
  /// both reach it the same way: box the gnat with the neighbours and pull by,
  /// which returns everyone to their own row facing the way they came, so the
  /// couple behind is standing in front of them.
  ///
  /// Kept as a named concept rather than inlined because the next distance to
  /// arrive should have to earn the same way.
  bool get isVerifiedDistance => distance != null;

  static WhoSet? fromKey(String key) {
    for (final value in WhoSet.values) {
      if (value.key == key || value.aliases.contains(key)) return value;
    }
    return null;
  }

  /// [fromKey] for a figure's own `who` slot, which also reads taxonomy v40's
  /// role among the previous or next neighbours (`nextRole1s`, ...) as the
  /// plain role. Any other slot (`whom`, `pass2`, `destination`, ...) leaves
  /// these tokens unknown, so they are deferred there: the import writes them
  /// only in `who`, and elsewhere reading them as a plain role would drop the
  /// neighbour they name.
  ///
  /// The Caller's Box import writes `N2 Men allemande left` as `nextRole1s`
  /// where it used to write `role1s` with the note "with N2". Reading the
  /// token as its role keeps the pairing those dances compiled with before
  /// the sync: a role figure pairs whoever of that role stands together. The
  /// N2 itself still marks the progression, through
  /// the next-neighbours placement in `callersbox_source.dart`, as the note did.
  /// An `allemande` alone also reads the neighbours the token names
  /// (`Allemande.amongNeighbours`, `docs/fundamentals.md` §10.14): it is
  /// danced within the hands four or one grouping over, wherever the dancers
  /// it names (told from their original places) stand, and refused where
  /// neither grouping holds them; for every
  /// other figure, checking that the pair really are each other's next
  /// neighbours' larks or robins is not built. *(Agent's call, 2026-12-01,
  /// kept to what the dances did before the sync; the alternative, deferring
  /// every such figure, lost 69 compiling dances.)*
  static WhoSet? fromWhoKey(String key) =>
      fromKey(key) ?? _roleAmongNeighbours[key];

  static const Map<String, WhoSet> _roleAmongNeighbours = {
    'prevRole1s': WhoSet.role1s,
    'nextRole1s': WhoSet.role1s,
    'prevRole2s': WhoSet.role2s,
    'nextRole2s': WhoSet.role2s,
  };
}

/// The rotational sense a figure turns in.
///
/// The second of the three unrelated meanings the `turn` parameter carries
/// (`docs/taxonomy.md`, "`turn` is polymorphic"): `facing_star`, `orbit`,
/// `poussette` and `promenade` spend the `turn` slot on direction rather than
/// on an amount. `courtesy_turn` and `mad_robin` carry it under the name
/// `direction`.
enum SpinDirection {
  clockwise('clockwise'),
  counterclockwise('counterclockwise');

  const SpinDirection(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  /// The sign applied to `places` to get a corner-ring offset.
  ///
  /// [rotateHandsFourRings] takes a positive offset as counter-clockwise, so
  /// clockwise is negative. This is the same convention [CircleDirection]
  /// uses, stated once per vocabulary rather than re-derived per figure.
  int get ringSign => this == SpinDirection.counterclockwise ? 1 : -1;

  static SpinDirection? fromKey(String key) {
    for (final value in SpinDirection.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// A spatial direction, spanning the whole upstream `direction` vocabulary.
///
/// Deliberately wider than any single figure implements. A value that is legal
/// here but not implemented by the figure receiving it is refused with
/// [ErrorKind.unsupportedParam] — which is only expressible if the parser can
/// *represent* it, so narrowing this enum to the implemented subset would
/// collapse "valid but out of scope" into "malformed input".
enum Direction {
  along('along'),
  across('across'),
  rightDiagonal('rightDiagonal', aliases: {'right_diagonal'}),
  leftDiagonal('leftDiagonal', aliases: {'left_diagonal'}),
  towardSet('in'),
  awayFromSet('out'),
  up('up'),
  down('down');

  const Direction(this.key, {this.aliases = const {}});

  /// The canonical value as it appears in the external JSON.
  final String key;

  /// Legacy snake_case spellings accepted on input.
  final Set<String> aliases;

  static Direction? fromKey(String key) {
    for (final value in Direction.values) {
      if (value.key == key || value.aliases.contains(key)) return value;
    }
    return null;
  }
}

/// A fraction of a figure, as the upstream `fraction` parameter kind spells it.
///
/// Used where a figure is measured in halves rather than in turns (`figure_8`,
/// `poussette`). Distinct from the numeric `turn` rotation amount.
enum TurnFraction {
  quarter('quarter'),
  half('half'),
  threeQuarter('threeQuarter'),
  full('full'),
  other('other');

  const TurnFraction(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  static TurnFraction? fromKey(String key) {
    for (final value in TurnFraction.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// Where a `swing` resolves.
enum SwingWhere {
  center('center'),
  sides('sides');

  const SwingWhere(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  static SwingWhere? fromKey(String key) {
    for (final value in SwingWhere.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// A figure's finishing facing.
///
/// `in`/`out` are relative to the set — a dancer on the west side facing `in`
/// faces east — while `up`/`down` run along the hall and are absolute. The
/// taxonomy accepts `endFacing` as an input synonym for this parameter.
enum FaceDirection {
  up('up'),
  down('down'),
  towardSet('in'),
  awayFromSet('out');

  const FaceDirection(this.key);

  /// The value as it appears in the external JSON.
  final String key;

  /// Whether this direction runs along the hall rather than across the set.
  bool get isAlongHall =>
      this == FaceDirection.up || this == FaceDirection.down;

  static FaceDirection? fromKey(String key) {
    for (final value in FaceDirection.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

/// The way a `cast` goes (`compendium_core` `castDirections`).
///
/// Only [up] and [down] are built (user-ruled 2026-11-23); [left] and [right],
/// the shoulder a dancer turns over when casting back, are parsed so a record
/// naming them refuses with a reason rather than failing to read.
enum CastDirection {
  up('up'),
  down('down'),
  left('left'),
  right('right');

  const CastDirection(this.key);

  final String key;

  static CastDirection? fromKey(String key) {
    for (final value in CastDirection.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}
