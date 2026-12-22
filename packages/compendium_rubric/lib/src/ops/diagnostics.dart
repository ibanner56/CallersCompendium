import 'package:meta/meta.dart';

/// The reasons an operation can refuse to run (`docs/taxonomy.md`, D12).
///
/// These are **dance-level** failures: the figure list asks for something the
/// current arrangement cannot support. They are not compiler defects.
///
/// > **Naming note.** The D12 table in `docs/taxonomy.md` mixes casing —
/// > `whoMismatch` / `notAdjacent` are camelCase while
/// > `UnresolvableDancerSet` / `UnsupportedParam` are PascalCase. Dart enum
/// > values are camelCase, so all are normalized here. [key] preserves the
/// > canonical wire spelling so serialization is not at the mercy of that
/// > choice.
///
/// > **Removed: `invalidFacing`.** Facing is never fatal — a figure danced
/// > from the wrong facing runs and reports
/// > [WarningKind.facingPrecondition] instead. The kind is gone rather than
/// > kept as an unreachable value, so that nothing here describes an outcome
/// > the compiler can no longer produce.
enum ErrorKind {
  /// A `who` relation is not standing where the figure needs it — e.g. a
  /// `sides` swing whose column-mate is not the stated relation.
  whoMismatch('whoMismatch', 'the stated `who` relation is not in position'),

  /// A trade figure needs its two dancers **adjacent** — sharing a row or a
  /// column — but they are diagonal, so neither can give the other a hand.
  /// E.g. `box_the_gnat`.
  ///
  /// This is a question of *where the dancers stand*, not of which way they
  /// face, which is why it survived the ruling that made facing non-fatal: no
  /// turn on the spot puts a hand within reach across a diagonal.
  ///
  /// > **Renamed from `notFacing`.** The old name described the symptom a
  /// > caller sees — two dancers who cannot take hands — but named the wrong
  /// > cause, and once facing stopped being fatal it read as the one surviving
  /// > exception to that ruling rather than as the unrelated check it is. The
  /// > wire spelling moved with it: this kind has never been serialized to
  /// > anything outside this repository.
  notAdjacent(
    'notAdjacent',
    'the interacting dancers are diagonal, not adjacent',
  ),

  /// A `who` or pair selection cannot be resolved in the current arrangement —
  /// e.g. `turn_as_couples` when the pair is not standing together, or
  /// `down_the_hall` when the column pairs are incomplete.
  unresolvableDancerSet(
    'UnresolvableDancerSet',
    'the dancer set for this figure cannot be resolved from the current state',
  ),

  /// A parameter value that is legal in the baseline taxonomy but
  /// **deliberately not implemented** — the Held-table cases (an
  /// across-the-set quarter `do_si_do`, a same-sense fractional `gate`,
  /// `down_the_hall` `moving: center`, the held hall `ender`s).
  ///
  /// Distinct from a malformed parameter: this says "valid, but out of scope",
  /// which is why it is worth reporting rather than silently ignoring.
  unsupportedParam(
    'UnsupportedParam',
    'this parameter value is recognized but deliberately not implemented',
  ),

  /// A dance declares a progression that none of its figures performs.
  ///
  /// The only **dance-level** error kind: it is a fact about the figure list as
  /// a whole rather than about any one transition, so it carries no `opIndex`.
  ///
  /// Progression is never inferred from matrix state (§10.1), so a dance with
  /// nothing flagged cannot advance. Reported up front rather than as the
  /// mismatch it would otherwise become, because a mismatch would point at the
  /// choreography when the fault is the missing flag.
  unperformedProgression(
    'UnperformedProgression',
    'the dance claims a progression that none of its figures performs',
  );

  const ErrorKind(this.key, this.description);

  /// The canonical spelling used in `docs/taxonomy.md` and on the wire.
  final String key;

  /// A human-readable gloss, used to build default error messages.
  final String description;
}

/// A single operation's refusal to run, with the context needed to explain it.
@immutable
class OpError {
  const OpError(this.kind, [this.detail]);

  final ErrorKind kind;

  /// A specific explanation, when the figure has one to add.
  final String? detail;

  /// The specific explanation, falling back to the kind's generic gloss.
  String get message => detail ?? kind.description;

  @override
  bool operator ==(Object other) =>
      other is OpError && other.kind == kind && other.message == message;

  @override
  int get hashCode => Object.hash(kind, message);

  @override
  String toString() => '${kind.key}: $message';
}

/// The non-fatal diagnostics a compile can emit (`docs/taxonomy.md`, D12
/// Warnings).
enum WarningKind {
  /// A dance contains a `down_the_hall` without a matching `up_the_hall`, or
  /// vice versa.
  ///
  /// Non-fatal because the two need not be adjacent, and not raised when
  /// `facing: forwardThenBackward` completes the round trip inside one figure.
  ///
  /// This is a **dance-level lint** evaluated over the whole figure list — the
  /// first diagnostic in the taxonomy that is not a single state transition —
  /// so it is raised by the engine's pre-scan, never by an operation's own
  /// precondition check.
  oneSidedHall(
    'oneSidedHall',
    'a hall figure has no matching return; the set may be left off-balance',
  ),

  /// A hall figure was danced from a line of four that was already facing the
  /// *other* way along the hall.
  ///
  /// The figure still runs, and facing wins mechanically: the line ends facing
  /// the direction the figure specifies, which means the dancers turn around
  /// on the spot before travelling. That turn is real movement nobody called,
  /// so it is worth reporting — it usually means the figure list is missing a
  /// turn, or names the wrong hall direction.
  ///
  /// **State-dependent**, so unlike [oneSidedHall] this is raised by the
  /// operation itself against the formation it is handed, and stamped with its
  /// index by the engine.
  hallFacingConflict(
    'hallFacingConflict',
    'the line was already facing the other way along the hall; it turns '
        'around before travelling',
  ),

  /// A figure was danced by dancers facing the wrong way for it.
  ///
  /// **Facing is never fatal.** It is the softest thing the matrix holds: the
  /// figures that resolve it are numerous, several of them leave it
  /// deliberately undetermined ([Facing.flexible]), and a record that does not
  /// spell out an intermediate turn is describing a dance that works perfectly
  /// well on a real floor. Refusing a dance over it would reject good
  /// choreography for a detail the notation was never careful about.
  ///
  /// So the figure runs, and it runs as though the dancers had turned to face
  /// the way it needs. The turn that implies is real movement nobody called,
  /// which is worth reporting for the same reason [hallFacingConflict] is.
  ///
  /// **State-dependent**, so it is raised by the operation against the
  /// formation it is handed, and stamped with its index by the engine.
  facingPrecondition(
    'facingPrecondition',
    'the dancers were not facing the way this figure needs; they turn to it '
        'before dancing',
  ),

  /// A figure whose pairing the source did not state formed with whoever was
  /// in position, and they are not the pairing the taxonomy defaults to.
  ///
  /// `form_short_waves` (and `pass_the_ocean`, which lands in it) only
  /// *verifies* its `sides` and `center`; they never move anyone. A stated one
  /// that disagrees with the set is still `whoMismatch`, but an unstated one is
  /// the taxonomy's default, not the source's word, so the wave forms and this
  /// says the default did not hold. *(User-ruled 2026-11-23, from the
  /// maintainer's own suggestion on Real to Unreal: warn rather than refuse
  /// when only a defaulted parameter fails.)*
  ///
  /// **State-dependent**, raised by the operation and stamped by the engine.
  unstatedPairing(
    'unstatedPairing',
    'the source named no pairing, and the dancers in position are not the '
        'default one',
  ),

  /// `arch_and_dive` was called on a **line of four** that cannot bend into a
  /// ring.
  ///
  /// The figure is the unconditional row swap of every hands four
  /// *(user-ruled)*, which trades two couples facing each other along the set.
  /// A line of four facing one way along the hall bends into a ring first
  /// *(user-ruled 2026-11-24)* and raises nothing. A line whose dancers do not
  /// all face one way cannot bend, so the same swap moves the whole line to
  /// the band's other row: usually back along the set, past where the dancers
  /// just travelled. The figure still runs as ruled; the warning says the
  /// order of figures probably needs a look. *(User-ruled, 2026-11-23: keep
  /// the plain swap and warn.)*
  ///
  /// **State-dependent**, raised by the operation and stamped by the engine.
  archFromLine(
    'archFromLine',
    'arch_and_dive was called on a line of four that cannot bend into a ring; '
        'its row swap moves the whole line along the set instead of trading two '
        'facing couples',
  ),

  /// A **descriptive anchor** contradicts the arrangement the figure produced.
  ///
  /// Some parameters state a fact the figure does not need in order to run.
  /// `form_long_waves` is the type case: `who` alone fixes every facing, and
  /// `whom` / `hand` merely record which dancer you hold and by which hand —
  /// something a reader of the source could already have worked out.
  ///
  /// Those parameters are still worth carrying, for two reasons. They
  /// **disambiguate**: a record that names the hold but not the facing pair
  /// has already said everything needed, and reading it is better than falling
  /// back on a default. And they **corroborate**: once the arrangement is
  /// fixed, the anchor is a claim about that arrangement, so it can be checked
  /// rather than trusted — the same reason `form_short_waves` verifies
  /// `center` and `sides` instead of believing them.
  ///
  /// A contradiction is a **warning**, not a refusal: the figure's outcome
  /// never depended on the anchor, so the dance still runs exactly as it would
  /// have. What is wrong is the description, and the dance is very often fine
  /// while its notation is careless. *(User-ruled.)*
  anchorMismatch(
    'anchorMismatch',
    'a descriptive parameter does not match the arrangement the figure '
        'produced; the figure ran regardless, but the record misdescribes it',
  ),

  /// A record declares a starting formation this compiler does not model.
  ///
  /// Raised at **parse** time rather than by a figure, and carried on the
  /// [Dance] so the compile it belongs to reports it. It is the first
  /// diagnostic that is not an observation about a formation at all.
  ///
  /// Not fatal, because the shape vocabulary is owned upstream and grows, and
  /// because the declared type does less work than its name suggests: it fixes
  /// the starting matrix and never tracks where the dancers stand
  /// (`docs/architecture.md` §3.2). A dance whose own opening figures establish
  /// the arrangement it dances in — long waves, say — is fully determined from
  /// the base formation regardless of what the record called it. *(User-ruled.)*
  unrecognizedFormation(
    'unrecognizedFormation',
    'the declared starting formation is not one this compiler models; the base '
        'formation is used instead',
  ),

  /// An importer had to assume which figure progresses, because its source
  /// never said.
  ///
  /// Raised by an **import bridge**, never by the compiler, and that separation
  /// is the point. The compiler's rule stands untouched: progression is a fact
  /// the record states, never one inferred from the matrix, and a record with
  /// no figure flagged is still refused outright
  /// ([ErrorKind.unperformedProgression]). This warning exists so that a source
  /// whose format simply has no place to *put* that fact can be read at all,
  /// while the assumption stays visible in the output.
  ///
  /// It is raised **whenever the assumption is made**, including when the dance
  /// then compiles. A compile that rests on a guess and one that rests on the
  /// record saying so are not the same result, and they must not read alike.
  /// *(User-ruled.)*
  assumedProgression(
    'assumedProgression',
    'the source did not say which figure progresses, so one was assumed; the '
        'result rests on that assumption',
  ),

  /// A progression was **held** (no couple stood whole at an end when its
  /// figure finished) and its change-over never ran: no later unflagged figure
  /// brought a couple to an end, or a later flagged figure ran its own first.
  ///
  /// The dance is still compared against the oracle, and may even match it:
  /// with no whole couple at an end the change-over would only have cleared
  /// waiting-out marks, and the comparison does not read those.
  /// But the round's waiting-out change never happened, and a result that
  /// rests on that must say so. Stamped with the flagged figure's index.
  heldProgressionUnfinished(
    'heldProgressionUnfinished',
    'a progression was held until a couple reached an end, and its '
        'change-over never ran (no couple reached an end, or a later '
        'progression overtook it)',
  ),

  /// Two dancers waiting at an end traded places so a figure that refused
  /// could be danced (`docs/fundamentals.md` §10.7).
  ///
  /// The engine retries a refusal that names a dancer standing still at an
  /// end with that end's pair traded in place, and, as its last resort, any
  /// refusal with a pair that stood out at an end traded before an earlier
  /// figure. It keeps a retry only if the whole dance then compiles. A dance compiled that way says so here, at
  /// the figure the trade was made before: the trade is the engine's reading
  /// of an end effect the source never wrote down.
  endEffectSwap(
    'endEffectSwap',
    'two dancers waiting at an end traded places so the dance could go on',
  ),

  /// The dance was danced on from the short waves an allemande, a shoulder
  /// round or a hey can leave, and then compiled: either the figure straight
  /// after it (or after a whole-turn allemande after it) refused, a figure
  /// further on refused, or the whole dance landed somewhere other than its
  /// expected end
  /// (`docs/fundamentals.md` §8.5.8, user-ruled 2026-11-24 for the
  /// allemande). Raised by the engine at the figure after the one read (two
  /// after it, past a whole-turn allemande), never by a figure. The name is kept from when only an allemande was read.
  allemandeWaveRetry(
    'allemandeWaveRetry',
    'the dance was danced on from the short waves an allemande, shoulder '
        'round or hey can leave, after the figure that followed it (or '
        'followed a whole-turn allemande after it) or one further on '
        'refused, or the dance landed elsewhere',
  ),

  /// A turn of a quarter past a whole or half (1¼, 1¾, ¾) that could not
  /// land in a wave was danced as the nearest whole turn, because the turn
  /// before it, of one role, was read as leaving its dancers a quarter in.
  /// Raised by the engine at the turn, only when the dance then compiles.
  /// *(Agent's call, 2026-12-08, from Hudson's notes on the Wave Turns sheet:
  /// Caller's Box counts that quarter in "if you assume figure 4 ends in a
  /// short wave with the role2s closer to the center".)*
  extraQuarterWholeTurn(
    'extraQuarterWholeTurn',
    'a turn a quarter past a whole or half was danced as the nearest whole '
        'turn, counting the quarter the turn before it left its dancers in',
  ),

  /// A pair on a diagonal of its hands four, turning a quarter or three
  /// quarters from the side lines, was danced into the centre column
  /// (`docs/fundamentals.md` §8.5.6), as every such turn of the dance was,
  /// after the dance would not compile with them turning to the corners.
  /// Raised by the engine at the first such allemande, as the very last
  /// resort, only when the dance then compiles. *(Agent's call, 2026-12-09:
  /// Snake in the Hey and Zoroastrian Contra state that theirs end in the
  /// centre.)*
  turnIntoCentre(
    'turnIntoCentre',
    'a diagonal pair\'s quarter or three-quarter allemande from the sides '
        'was danced into the centre column, not to the corners',
  ),

  /// A same-role swing danced in the centre was re-read with the two of each
  /// pair ending in each other's place (the Spin Orbit Decoupler, `docs/fundamentals.md`
  /// §8.5.9), after the figure that followed it or one further on refused, or
  /// the dance landed elsewhere. Raised by the engine at the figure after the
  /// swing.
  spinOrbitRetry(
    'spinOrbitRetry',
    'the dance was danced on with a centre same-role swing ended with the '
        'two of each pair in each other\'s place, after the figure that '
        'followed it or one further on refused, or the dance landed '
        'elsewhere',
  ),

  /// A `pass_through` along the set from short waves, which keeps the wave's
  /// columns, was re-read with the dancers settled on the side lines facing
  /// the next couple instead, after the figure that followed it or one
  /// further on refused, or the dance landed elsewhere. Raised by the engine at the figure after the
  /// pass through.
  passThroughSettledRetry(
    'passThroughSettledRetry',
    'the dance was danced on from a pass through out of short waves with the '
        'dancers settled on the side lines rather than in short waves with '
        'the next couple, after the figure that followed it or one further on '
        'refused, or the dance landed elsewhere',
  ),

  /// The dance was danced on from the shadows' grouping a figure naming
  /// shadows can leave (`docs/fundamentals.md` §10.15): the set kept one band
  /// phase over after it, or a pass through naming shadows danced there,
  /// after the figure that followed it or one further on refused, or the
  /// dance landed elsewhere. Raised by the engine at the figure after the
  /// figure naming shadows, only when the dance then compiles.
  shadowPhaseRetry(
    'shadowPhaseRetry',
    'the dance was danced on from the shadows\' grouping a figure naming '
        'shadows can leave, after the figure that followed it or one further '
        'on refused, or the dance landed elsewhere',
  ),

  /// The dance ended with every dancer in the row the oracle expects, with the
  /// expected number and in the row's expected order, but some up to one
  /// column to the side of it, so it compiled without matching
  /// cell for cell (user-ruled 2026-11-24: a dance that ends in a wave rather
  /// than on the side lines still passes). Raised by the engine on the
  /// comparison, never by a figure.
  endedColumnOffset(
    'endedColumnOffset',
    'the dance ended with every dancer in the expected row, but some up to '
        'one column off their expected place; accepted as a match',
  ),

  /// The dance ended as the oracle expects except that a couple waiting out
  /// alone at an end stands with the partners in each other's places, which
  /// that couple changes over while it waits, so it compiled (Hudson's
  /// failure-sheet note on Moments of Transition, 2026-12-08). Like
  /// [endedColumnOffset] it is a near miss: a later reading that matches
  /// exactly is preferred. Raised by the engine on the comparison.
  endCoupleChangedOver(
    'endCoupleChangedOver',
    'the dance ended as expected except that a couple waiting out at an end '
        'stands with the partners in each other\'s places; accepted as a match',
  ),

  /// The dance opens with its progression, did not compile as written, and
  /// was read with its numbered neighbours counted from there: N1 the
  /// neighbours the opening progression brings, each number one grouping
  /// further on than Rubric counts it from the dancers' starting places
  /// (`docs/fundamentals.md` §10.18; the reading is user-ruled 2026-12-22,
  /// the warning is the agent's call). Raised by the Caller's Box bridge on
  /// the first figure of a run made this way, which it keeps only when the
  /// dance then compiles (or crashes).
  neighboursCountedAfterOpening(
    'neighboursCountedAfterOpening',
    'the dance did not compile with its neighbour numbers counted from the '
        'starting places, so they were counted from its opening progression: '
        'each numbered neighbour is one grouping further on',
  );

  const WarningKind(this.key, this.description);

  final String key;
  final String description;
}

/// A non-fatal diagnostic attached to a completed compile.
///
/// Warnings never change the outcome: a dance that mismatches with warnings
/// mismatches for the reason the matrices differ, not because of the warning.
@immutable
class Warning {
  const Warning(this.kind, {this.opIndex, this.detail});

  final WarningKind kind;

  /// The operation this warning points at, when it points at one at all.
  ///
  /// `null` for whole-dance observations that no single figure owns.
  final int? opIndex;

  /// A specific explanation, when the lint has one to add.
  final String? detail;

  String get message => detail ?? kind.description;

  @override
  bool operator ==(Object other) =>
      other is Warning &&
      other.kind == kind &&
      other.opIndex == opIndex &&
      other.message == message;

  @override
  int get hashCode => Object.hash(kind, opIndex, message);

  @override
  String toString() => opIndex == null
      ? '${kind.key}: $message'
      : '${kind.key} @$opIndex: $message';
}
