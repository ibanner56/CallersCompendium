/// The named starting formations a dance can declare.
///
/// See `docs/fundamentals.md` §9. Becket CW and Becket CCW share a starting
/// matrix and differ only in progression sense (§10.6), but are modelled as
/// two formations because the direction is carried by the formation rather
/// than by the success criterion (`docs/architecture.md` §3.4). So are the two
/// Indecent Beckets, which share theirs.
library;

import 'couple_number.dart';

enum FormationType {
  dupleImproper(key: 'duple_improper', label: 'Duple Improper'),
  progressedImproper(key: 'progressed_improper', label: 'Progressed Improper'),
  reverseProgressionImproper(
    key: 'reverse_progression_improper',
    label: 'Reverse Progression Improper',
  ),
  dupleProper(key: 'duple_proper', label: 'Duple Proper'),
  dupleIndecent(key: 'duple_indecent', label: 'Indecent'),
  becketCw(key: 'becket_cw', label: 'Becket CW'),
  becketCcw(key: 'becket_ccw', label: 'Becket CCW'),

  /// Becket CW with each couple's lark and robin in each other's places
  /// ([startsCrossed]).
  indecentBecketCw(key: 'indecent_becket_cw', label: 'Indecent Becket CW'),

  /// Becket CCW with each couple's lark and robin in each other's places
  /// ([startsCrossed]).
  indecentBecketCcw(key: 'indecent_becket_ccw', label: 'Indecent Becket CCW');

  const FormationType({required this.key, required this.label});

  /// The snake_case key used in dance JSON.
  final String key;

  /// Human-readable name.
  final String label;

  /// Whether couples in this formation share a **column** within their hands
  /// four (Becket) rather than a **row** (Duple Improper).
  ///
  /// This no longer selects the hands-four grouping rule — that is derived from
  /// waiting-out state and is formation-independent (`docs/fundamentals.md`
  /// §10.3). What still differs by formation is how a couple is oriented
  /// *within* a band (§10.3.1) and which axis a progression travels along
  /// (§10.6), and this is the discriminator for both.
  bool get couplesShareColumn =>
      this == becketCw ||
      this == becketCcw ||
      this == indecentBecketCw ||
      this == indecentBecketCcw;

  /// Whether this is a Becket formation that progresses **clockwise**: the
  /// east line, c4, travels down the set and the west line, c0, up it
  /// (`docs/fundamentals.md` §10.6). False for the counterclockwise Beckets,
  /// which mirror it, and for every formation whose couples share a row.
  bool get progressesClockwise => this == becketCw || this == indecentBecketCw;

  /// Whether every couple of this Becket formation starts **crossed**, the
  /// robin on the lark's left, each couple in the line and facing the way its
  /// plain Becket has it: an **Indecent Becket** *(Hudson, 2026-12-22, on
  /// Caller's Box records whose formation detail reads "Indecent becket": read
  /// it strictly, each couple's lark and robin in each other's places)*.
  ///
  /// A swing leaves its couple normalized whatever the formation, so the
  /// dance's own figures are what bring each couple back to this start. (The
  /// one swing that does not is a waiting couple's on a distance swing, which
  /// stands the couple as end normalization does: [topEndCrossed].)
  bool get startsCrossed =>
      this == indecentBecketCw || this == indecentBecketCcw;

  /// The number a couple takes when it normalizes at the **top** row of the
  /// set; the bottom row takes the complement.
  ///
  /// **Why this is assigned rather than flipped.** A number identifies which
  /// side of the progression a couple is on — in Duple Improper, which row of
  /// its hands four; in Becket, which **line** (`docs/fundamentals.md` §10.6:
  /// *"c4 = the 1s line, c0 = the 2s line"*). A couple sitting in an end row is
  /// **in transit between lines**, and its number must match the line it is
  /// about to re-enter. Deriving that number from the end it reached — rather
  /// than inverting whatever the dancers happened to arrive holding — makes the
  /// step a true normalization: idempotent, and self-repairing if the incoming
  /// numbers were inconsistent.
  ///
  /// The sense is formation-dispatched because **CCW is the mirror**:
  ///
  /// | Formation | Runs off the top | Re-enters | Top-end number |
  /// |---|---|---|---|
  /// | Duple Improper, Progressed Improper, Duple Proper, Indecent | the 2s (they travel up) | as 1s | **#1** |
  /// | Becket CW, Indecent Becket CW | c0, the 2s line | c4, the 1s line | **#1** |
  /// | Becket CCW, Indecent Becket CCW | c4, the 1s line | c0, the 2s line | **#2** |
  /// | Reverse Progression Improper | the 1s (they travel up) | as 2s | **#2** |
  ///
  /// Verified against §10.5 and all four of §10.6's CW/CCW × single/double
  /// reference states.
  ///
  /// Reverse Progression Improper is the other mirror: its 1s travel **up**
  /// ([reversesProgression]), so the couple that runs off the top is a 1,
  /// and it re-enters travelling down, as a 2 (agent's call, following from
  /// Hudson's Galena note on [reversesProgression]).
  CoupleNumber get topEndNumber =>
      this == becketCcw || this == indecentBecketCcw || reversesProgression
      ? CoupleNumber.two
      : CoupleNumber.one;

  /// Whether the couples travel against their Duple Improper direction: true
  /// for Reverse Progression Improper, whose 1s travel **up** and 2s **down**
  /// from the Duple Improper start, so that couple B (a 2) and couple C (the
  /// next hands four's 1) are next neighbours *(Hudson's note on Galena,
  /// Caller's Box #6982, 2026-12-05: "This is marked as reverse progression
  /// improper - that means B and C are next neighbors")*.
  bool get reversesProgression => this == reverseProgressionImproper;

  /// Whether a couple facing down at the **top** stands crossed, lark in c0,
  /// rather than normalized: true for Duple Proper, whose 1s start that way
  /// *(user-ruled 2026-11-24: "the dance is proper. The ones do end improper
  /// after they swing")*. A couple changing over to #1 at the top of a proper
  /// set stays on its side, so the end step places it as the 1s start.
  ///
  /// Also true for Indecent, whose 1s start proper the same way.
  ///
  /// Also true for Reverse Progression Improper, whose couples wait out at
  /// either end as Indecent's do *(Hudson's note on Galena, 2026-12-05:
  /// "Couples wait out on the ends Indecent, with the lark on the right and
  /// the robin on the left")*.
  ///
  /// Also true for an Indecent Becket ([startsCrossed]): a couple that walks
  /// round the end of its line into the end row keeps the robin on the lark's
  /// left, as it stood in the line (agent's call).
  bool get topEndCrossed =>
      this == dupleProper ||
      this == dupleIndecent ||
      this == reverseProgressionImproper ||
      startsCrossed;

  /// Whether a couple facing up at the **bottom** stands crossed, lark in c4,
  /// rather than normalized: true for Indecent, whose 2s start improper that
  /// way *(Hudson's note on Circular Logic, 2026-11-25: couple 2 improper,
  /// `[[L1-A,0,0,0,R1-A],[R2-B,0,0,0,L2-B]]`)*. A couple changing over to #2
  /// at the bottom of an Indecent set crosses into the 2s' start.
  ///
  /// Also true for Reverse Progression Improper and for an Indecent Becket
  /// (see [topEndCrossed]).
  bool get bottomEndCrossed =>
      this == dupleIndecent ||
      this == reverseProgressionImproper ||
      startsCrossed;

  /// The number a couple takes when it normalizes at the **bottom** row.
  CoupleNumber get bottomEndNumber => topEndNumber.flipped;

  /// Resolves a JSON formation key, accepting the label spellings that appear
  /// in real dance records ("Becket CW", "dupleImproper", ...).
  static FormationType? fromKey(String raw) {
    final normalized = raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s\-]+'), '_')
        .replaceAll(RegExp('_+'), '_');
    for (final value in FormationType.values) {
      if (normalized == value.key) return value;
    }
    return switch (normalized) {
      'dupleimproper' || 'duple_minor_improper' => FormationType.dupleImproper,
      'dupleproper' || 'duple_minor_proper' => FormationType.dupleProper,
      'dupleindecent' ||
      'indecent' ||
      'duple_minor_indecent' => FormationType.dupleIndecent,
      'progressedimproper' ||
      'duple_minor_progressed_improper' => FormationType.progressedImproper,
      'reverseprogressionimproper' ||
      'duple_minor_reverse_progression_improper' =>
        FormationType.reverseProgressionImproper,
      'becket' || 'becketcw' || 'becket_clockwise' => FormationType.becketCw,
      'becketccw' ||
      'becket_counterclockwise' ||
      'becket_ccw' => FormationType.becketCcw,
      'indecentbecketcw' ||
      'indecent_becket' ||
      'indecent_becket_clockwise' => FormationType.indecentBecketCw,
      'indecentbecketccw' ||
      'indecent_becket_counterclockwise' => FormationType.indecentBecketCcw,
      _ => null,
    };
  }
}
