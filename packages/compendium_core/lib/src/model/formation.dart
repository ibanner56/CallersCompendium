import 'package:meta/meta.dart';

import 'ecd_formation_fields.dart';
import 'enums.dart';

/// Canonical formation shapes, seeded from The Caller's Box vocabulary.
///
/// One enum serves every dance form; [offeredFormationShapes] says which
/// values each form offers. The values from [dupleMinor] on were added for
/// English country dance (ADR-006 §12, F2): ECD records proper or improper in
/// [Formation.improper] rather than in the shape, so its shapes name only the
/// set. [tripleMinor], [sicilianCircle] and [other] are shared with contra.
///
/// Values are stored by name (`dances.formation_shape`, the archive and Device
/// Sync), so a value is never renamed or removed. A build that predates a value
/// skips a dance that carries it, with a warning.
enum FormationShape {
  dupleImproper,
  progressedImproper,
  reverseProgressionImproper,
  becketCw,
  becketCcw,
  dupleProper,
  dupleIndecent,
  tripleMinor,
  threeFaceThree,
  fourFaceFour,
  circleMixer,
  sicilianCircle,
  scatterMixer,
  longways,
  triplet,
  grid,
  quadruplet,
  other,

  /// ECD: a longways set danced in minor sets of two couples.
  dupleMinor,

  /// ECD: a longways set of exactly three couples.
  threeCoupleLongways,

  /// ECD: a longways set of exactly four couples.
  fourCoupleLongways,

  /// ECD: a longways set of exactly five couples.
  fiveCoupleLongways,

  /// ECD: a longways set of exactly six couples.
  sixCoupleLongways,

  /// ECD: a circle. Squares use it too, for a Southern big circle or big set
  /// (ADR-007 §8.1).
  circle,

  /// ECD: a square set, and a traditional square's own (ADR-007 §8.1).
  square,

  /// ECD: a set of two couples, such as "2 couple set - on the side with
  /// partner" (ADR-006 §9.2, point 6).
  twoCoupleSet,
}

/// The shapes ECD offers: those the maintainer listed (ADR-006 §12, F2), with
/// the two-couple set and the Sicilian circle added later (§9.2, points 5 and
/// 6), then [FormationShape.other] for a source whose formation none of them
/// names. No Becket circle (§9.1, point 2). A "three-couple set" or
/// "four-couple set" is the matching longways shape (§9.2, point 6). A
/// longways set of no stated number of couples, contra's [FormationShape.longways],
/// was added later (the maintainer, 27 November 2026): an English Becket is a
/// longways set with "Becket" as its detail ([ecdFormationFromContra]).
const List<FormationShape> ecdFormationShapes = [
  FormationShape.dupleMinor,
  FormationShape.tripleMinor,
  FormationShape.twoCoupleSet,
  FormationShape.threeCoupleLongways,
  FormationShape.fourCoupleLongways,
  FormationShape.fiveCoupleLongways,
  FormationShape.sixCoupleLongways,
  FormationShape.longways,
  FormationShape.circle,
  FormationShape.sicilianCircle,
  FormationShape.square,
  FormationShape.other,
];

/// The shapes contra offers: every shape that existed before ECD's were added,
/// unchanged (ADR-006 §12, F2: contra's shapes don't change).
const List<FormationShape> contraFormationShapes = [
  FormationShape.dupleImproper,
  FormationShape.progressedImproper,
  FormationShape.reverseProgressionImproper,
  FormationShape.becketCw,
  FormationShape.becketCcw,
  FormationShape.dupleProper,
  FormationShape.dupleIndecent,
  FormationShape.tripleMinor,
  FormationShape.threeFaceThree,
  FormationShape.fourFaceFour,
  FormationShape.circleMixer,
  FormationShape.sicilianCircle,
  FormationShape.scatterMixer,
  FormationShape.longways,
  FormationShape.triplet,
  FormationShape.grid,
  FormationShape.quadruplet,
  FormationShape.other,
];

/// The shapes a traditional square offers (ADR-007 §8.1): the square set
/// first, which a new square dance starts on; a circle, for a Southern big
/// circle or big set such as the Kentucky running set; and
/// [FormationShape.other] for anything else, such as a hexagon square.
///
/// The maintainer agreed that squares use [FormationShape.square] and left the
/// rest to research (ADR-007 Q13, 20 November 2026). Contra's longways,
/// becket and mixer shapes are left out because no held square or source
/// dances a square in them. `grid` waits for the Caller's Box search to show
/// whether its "Grid Contra/Square" marks squares.
const List<FormationShape> squareFormationShapes = [
  FormationShape.square,
  FormationShape.circle,
  FormationShape.other,
];

/// The shapes a dance of [form] offers when its formation is chosen.
///
/// A stored shape outside this list is still read and shown: an ECD dance
/// imported before the ECD shapes existed keeps its contra shape until it is
/// migrated (ADR-006 §12, F5), and a square imported before the square shapes
/// existed keeps `other` with detail "Square" until it is converted (ADR-007
/// §8.4).
List<FormationShape> offeredFormationShapes(DanceForm form) => switch (form) {
  DanceForm.ecd => ecdFormationShapes,
  DanceForm.square => squareFormationShapes,
  DanceForm.contra => contraFormationShapes,
};

/// Whether a dance of [form] records proper or improper apart from its shape,
/// in [Formation.improper]. Only ECD does: contra's shapes already say it
/// (ADR-006 §12, F2).
bool formHasImproperFlag(DanceForm form) => form == DanceForm.ecd;

/// A dance formation: canonical [shape] plus optional free-text [detail].
///
/// Enum-with-detail avoids ContraDB's regex-over-free-text weakness while
/// never losing information from unusual source formations.
@immutable
class Formation {
  const Formation(
    this.shape, {
    this.detail,
    this.improper = false,
    this.fieldsJson,
  });

  final FormationShape shape;

  /// Free-text qualifier (e.g. "double progression variant"). Canonicalized
  /// on input like all free text. Not normalized by this constructor (kept
  /// `const`-constructible for the common canonical-shape case) — callers
  /// building a [Formation] from user-entered or imported text should treat
  /// an empty/whitespace-only string as equivalent to `null` themselves.
  final String? detail;

  /// Whether the dance starts improper: ECD's proper/improper checkbox
  /// (ADR-006 §12, F2). `false` is proper, the usual case in ECD.
  ///
  /// Meaningful only where [formHasImproperFlag] holds for the dance's form.
  /// Contra's shapes already say proper or improper, so `Dance` clears the
  /// flag for any other form: a contra dance never holds it.
  final bool improper;

  /// What an English formation was recorded with beyond [shape], [improper]
  /// and [detail] (ADR-009): [EcdFormationFields] as canonical JSON, or null
  /// when they say it all. **Read [fields] instead.**
  ///
  /// This is the JSON object as received ([storedEcdFields]). A build that does
  /// not know the fields can change the shape, or the dance's form, and send them
  /// back as they were; a newer build can send a value this one cannot read.
  /// Dropping either on arrival would leave this device holding another body
  /// than the sender's under one `updatedAt`, which Device Sync can only put
  /// to the user as a conflict (sync-spec §6.7). Saving the dance in the
  /// editor drops what no longer applies ([keepingFieldsOf]).
  final String? fieldsJson;

  /// [fieldsJson], or null when there is none or this build cannot read it.
  /// They may not agree with the shape: see [fields].
  EcdFormationFields? get ecdFields => EcdFormationFields.tryDecode(fieldsJson);

  /// What this formation states, field by field: [ecdFields] while they agree
  /// with the shape, else what the shape says. Meaningful only for an English
  /// dance.
  EcdFormationFields get fields {
    final own = ecdFields;
    return own != null && own.agreesWith(this)
        ? own
        : EcdFormationFields.ofFormation(this);
  }

  /// This formation without fields that add nothing to its shape or no longer
  /// agree with it. Fields this build cannot read stay: it cannot judge them.
  Formation normalizedEcd() {
    final own = ecdFields;
    if (own == null) return this;
    final keep =
        own.agreesWith(this) && own != EcdFormationFields.ofFormation(this);
    return keep ? this : withoutEcdFields();
  }

  /// This formation, from an edit or a source that may not know the fields,
  /// over [existing], the one the dance has. Where the fields of [existing]
  /// described it and still describe this one, they are kept except for what
  /// this one states beyond its shape: saying less does not take away what the
  /// dance states (ADR-009 D9). Where the two together describe another shape,
  /// this one is taken whole. Fields of [existing] this build cannot read are
  /// kept while the shape, the improper flag and the Becket words are
  /// unchanged.
  Formation keepingFieldsOf(Formation existing) {
    // Nor does a Becket of no stated direction, whose words read as clockwise,
    // turn round one that has a direction.
    if (ecdFields case final source?
        when existing.shape == shape &&
            source.becket == EcdBecket.unspecified &&
            source.agreesWith(this)) {
      final way = existing.fields.becket;
      if (way != null && way != EcdBecket.unspecified) {
        return source
            .copyWith(becket: () => way)
            .toFormation(detail: detail)
            .keepingFieldsOf(existing);
      }
    }
    if (existing.fieldsJson == null) return this;
    Formation holding(String fieldsJson) => Formation(
      shape,
      detail: detail,
      improper: improper,
      fieldsJson: fieldsJson,
    );
    final was = existing.ecdFields;
    if (was == null) {
      return EcdFormationFields.sameBasis(this, existing)
          ? holding(existing.fieldsJson!)
          : this;
    }
    if (!was.agreesWith(existing) || !was.agreesWith(this)) return this;
    final own = ecdFields;
    // Fields that no longer describe this formation are ignored on read, so it
    // states no more than its shape.
    if (fieldsJson == null || (own != null && !own.agreesWith(this))) {
      return holding(existing.fieldsJson!);
    }
    if (own == null) return this;
    // A set of trios or single dancers is named by its set, not its shape.
    final both = own.over(
      was,
      reading: EcdFormationFields.ofFormation(copyWith(shape: own.namedShape)),
    );
    return both.agreesWith(this) ? holding(both.encode()) : this;
  }

  /// This formation with [detail] left out, for a reader that shows it apart.
  Formation withoutDetail() =>
      Formation(shape, improper: improper, fieldsJson: fieldsJson);

  Formation withoutEcdFields() =>
      Formation(shape, detail: detail, improper: improper);

  Formation copyWith({FormationShape? shape, String? detail, bool? improper}) =>
      Formation(
        shape ?? this.shape,
        detail: detail ?? this.detail,
        improper: improper ?? this.improper,
        fieldsJson: fieldsJson,
      );

  @override
  bool operator ==(Object other) =>
      other is Formation &&
      other.shape == shape &&
      other.detail == detail &&
      other.improper == improper &&
      other.fieldsJson == fieldsJson;

  @override
  int get hashCode => Object.hash(shape, detail, improper, fieldsJson);

  @override
  String toString() =>
      'Formation(${shape.name}${detail == null ? '' : ', $detail'}'
      '${improper ? ', improper' : ''}'
      '${fieldsJson == null ? '' : ', $fieldsJson'})';
}
