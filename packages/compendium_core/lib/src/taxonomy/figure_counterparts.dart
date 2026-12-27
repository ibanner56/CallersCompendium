/// Figures of one dance form that stand for figures of another (ADR-010 §2,
/// §4.6): twins, which map one figure onto another with its values, and
/// listed pairs, related figures named apart with no mapping.
///
/// Both are tables in code, not fields on a figure definition (the
/// maintainer's decision, ADR-010 §7 question 7). A borrowed figure, one in a
/// dance whose form is not the figure's home form, is *shadowed* when the
/// dance's own form has a counterpart for it: a namesake, a twin or a listed
/// pair, or for an alias one of the figure it names
/// ([FigureCounterparts.isShadowed]).
library;

import 'package:meta/meta.dart';

import '../model/enums.dart';
import '../model/figure.dart';
import '../model/phrase_structure.dart';
import '../model/step_marks.dart';
import '../validation/validation.dart';
import 'form_figures.dart';
import 'glossary_names.dart';
import 'param_types.dart';
import 'taxonomy.dart';
import 'taxonomy_registry.dart';

/// One source figure's twin in another form: the twin's ID, the source's
/// params carried across unchanged, and the values the source's own name
/// states.
@immutable
final class FigureTwin {
  const FigureTwin(
    this.id,
    this.carried, {
    this.stated = const {},
    this.fill,
    this.declines = const {},
    this.keeps = const {},
    this.facesDancer = const {},
    this.seeded = const {},
  });

  /// The twin's move ID, in the table's target form.
  final String id;

  /// The source params carried across with the same meaning.
  final Set<String> carried;

  /// Values the source move's name states, stored on the twin whatever the
  /// source figure stores (`see saw` is a left-shoulder back to back).
  final Map<String, Object> stated;

  /// Values the source move means when the source figure leaves them
  /// unstated, stored then only (`forward and back` goes back; a roll away
  /// is a half sashay).
  final Map<String, Object>? fill;

  /// Stored values the twin cannot hold with the same meaning, though it
  /// carries the param: a source figure storing one has no twin (a contra
  /// roll away whose guiding dancer stays put, `halfSashay: false`).
  final Map<String, Object> declines;

  /// Params the twin carries even with a value its table counts as stating
  /// nothing ([FigureTwinTable.unstatedValues]): a contra balance in long
  /// lines, which ECD's balance cannot hold, so the figure keeps no twin.
  final Set<String> keeps;

  /// Source params, among [carried], that hold the dancer the figure ends
  /// facing, which the twin holds as an `endFacing` of [ecdEndFacingDancer]
  /// with that dancer in [ecdEndFacingWhomParam]: a contra courtesy turn's
  /// `endFacing` (`face N2`), which is a dancer where ECD's is a facing.
  /// ECD's params, so only a table into ECD may use it ([FigureCounterparts]
  /// checks).
  final Set<String> facesDancer;

  /// Values of carried params that the source form's figure editor stores
  /// whether or not the user chose them (its defaults, which a new figure
  /// is seeded with, and which its display leaves unsaid), so they state
  /// nothing the twin must hold: a contra courtesy turn's
  /// `counterclockwise`. The twin leaves them unstated (R2).
  final Map<String, Object> seeded;
}

/// The twins of one form's figures (the sources, by move ID) in another
/// form. A source has at most one twin in each other form: a table is keyed
/// by source, and a registry takes one table per pair of forms
/// ([FigureCounterparts]).
@immutable
final class FigureTwinTable {
  const FigureTwinTable({
    required this.from,
    required this.to,
    required this.twins,
    this.noOpValues = const {},
    this.unstatedValues = const {},
  });

  /// The sources' form.
  final DanceForm from;

  /// The twins' form.
  final DanceForm to;

  /// Each source move ID's twin.
  final Map<String, FigureTwin> twins;

  /// Values of a param a twin does not carry that state nothing in the source
  /// form, so the twin need not hold them (a contra star with no grip named).
  final Map<String, Object> noOpValues;

  /// Values that state nothing in the target form whether the twin carries
  /// the param or not: dropped from the twin, unless it [FigureTwin.keeps]
  /// the param (a contra figure's long lines, the movement's own shape in an
  /// ECD forward and back).
  final Map<String, Object> unstatedValues;
}

const _who = {'who'};

/// The contra moves with an ECD twin of the same meaning, and which of their
/// params carry across (ADR-006 §12.1 F5; ADR-010 §4.6). A move not listed
/// here has none: a contra hey, poussette, mad robin, circular hey or form
/// long waves, whose `who` names a different group in each form (the pair
/// that pushes, steps in front, passes first or faces in, against ECD's
/// subject), a petronella, which in contra includes a balance, and form short
/// waves, whose center and sides dancers the ECD short wave does not show.
const FigureTwinTable contraToEcdTwins = FigureTwinTable(
  from: DanceForm.contra,
  to: DanceForm.ecd,
  noOpValues: {
    'grip': 'none',
    'prefix': 'none',
    // A figure 8's `none` says no direction (contra_taxonomy.dart).
    'where': 'none',
  },
  // A forward and back in long lines: the formation is the movement's own.
  unstatedValues: {'formation': 'longLines'},
  twins: {
    'circle': FigureTwin('ecd_circle', {
      ..._who,
      'direction',
      'places',
      'singleFile',
      'beats',
    }),
    'star': FigureTwin('ecd_star', {..._who, 'hand', 'places', 'beats'}),
    'allemande': FigureTwin('ecd_hand_turn', {
      ..._who,
      'hand',
      'travel',
      'beats',
    }),
    'two_hand_turn': FigureTwin('ecd_two_hand_turn', {
      ..._who,
      'travel',
      'beats',
    }),
    'do_si_do': FigureTwin('ecd_back_to_back', {
      ..._who,
      'shoulder',
      'travel',
      'beats',
    }),
    'see_saw': FigureTwin(
      'ecd_back_to_back',
      {..._who, 'travel', 'beats'},
      stated: {'shoulder': 'left'},
    ),
    'shoulder_round': FigureTwin('ecd_shoulder_round', {
      ..._who,
      'shoulder',
      'travel',
      'beats',
    }),
    'swing': FigureTwin('ecd_swing', {..._who, 'endFacing', 'beats'}),
    'chain': FigureTwin('ecd_chain', {..._who, 'hand', 'where', 'beats'}),
    'dolphin_hey': FigureTwin('ecd_dolphin_hey', {
      ..._who,
      'whom',
      'shoulder',
      'beats',
    }),
    // `where` since contra v41 (survey batch F): along and across carry;
    // a diagonal, which ECD's hey path does not name, fails ECD's
    // validation, and the figure has no twin.
    'hey_for_three': FigureTwin('ecd_hey_for_three', {
      ..._who,
      'whom',
      'shoulder',
      'where',
      'beats',
    }),
    // A balance's shape (taxonomy v41, ECD v2, #2809) carries when ECD names
    // it too (a ring, a diamond, custom words); a star, facing star,
    // cloverleaf or long lines fails ECD's validation, and the figure has no
    // twin.
    'balance': FigureTwin(
      'ecd_balance',
      {..._who, 'hand', 'formation', 'formationText', 'beats'},
      keeps: {'formation'},
    ),
    'balance_the_ring': FigureTwin('ecd_balance_ring', {'beats'}),
    'box_the_gnat': FigureTwin('ecd_box_the_gnat', {
      ..._who,
      'hand',
      'balance',
      'beats',
    }),
    'swat_the_flea': FigureTwin('ecd_swat_the_flea', {
      ..._who,
      'hand',
      'balance',
      'beats',
    }),
    'forward_and_back': FigureTwin(
      'ecd_forward_and_back',
      {'formation', 'goBack', 'beats'},
      fill: {'goBack': true, 'distance': 'double'},
    ),
    'long_lines': FigureTwin(
      'ecd_forward_and_back',
      {'goBack', 'beats'},
      fill: {'goBack': true, 'distance': 'double'},
    ),
    'pass_through': FigureTwin('ecd_pass_through', {
      ..._who,
      'where',
      'shoulder',
      'beats',
    }),
    'right_left_through': FigureTwin('ecd_right_left_through', {
      'where',
      'beats',
    }),
    // Since taxonomy v41 (#2736) a contra roll away is a half sashay unless
    // it says otherwise, while ECD's flag defaults to no, so the twin is
    // told. A contra roll away without one (the guiding dancer stays put) is
    // a figure ECD's `halfSashay: false` does not describe, and a
    // `diagonally` is no ECD `where`: both have no twin.
    'roll_away': FigureTwin(
      'ecd_rollaway',
      {..._who, 'whom', 'where', 'halfSashay', 'beats'},
      fill: {'halfSashay': true},
      declines: {'halfSashay': false},
    ),
    'orbit': FigureTwin('ecd_orbit', {..._who, 'direction', 'travel', 'beats'}),
    'gate': FigureTwin('ecd_gate', {
      ..._who,
      'whom',
      'pair',
      'direction',
      'travel',
      'endFacing',
      'beats',
    }),
    'pull_by': FigureTwin('ecd_pull_by', {..._who, 'hand', 'where', 'beats'}),
    'contra_corners': FigureTwin('ecd_contra_corners', {..._who, 'beats'}),
    'turn_alone': FigureTwin('ecd_turn_alone', {..._who, 'custom', 'beats'}),
    // ECD taxonomy v2 (#2964, #2965, #2966).
    'turn_as_couples': FigureTwin('ecd_turn_as_couples', {..._who, 'beats'}),
    'california_twirl': FigureTwin('ecd_california_twirl', {..._who, 'beats'}),
    // Contra's rotation defaults to counterclockwise, which contra's editor
    // seeds a new figure with and its display leaves unsaid, so a stored
    // counterclockwise states nothing: the twin's stays unspecified, as an
    // English source that names none would (R2). So do the `unspecified`
    // sentinels the editor seeds. Its `endFacing` is a dancer
    // ([FigureTwin.facesDancer]).
    'courtesy_turn': FigureTwin(
      'ecd_courtesy_turn',
      {..._who, 'whom', 'direction', 'endFacing', 'beats'},
      facesDancer: {'endFacing'},
      seeded: {'direction': 'counterclockwise', 'whom': ParamVocab.unspecified},
    ),
  },
);

/// The ECD figures with a contra twin: a figure contra copies from ECD's
/// (ADR-010 §4.6, "Copying a figure into a taxonomy"). None yet; when contra
/// gains a set modelled on `ecd_set`, its entry goes here in the same
/// taxonomy version.
const FigureTwinTable ecdToContraTwins = FigureTwinTable(
  from: DanceForm.ecd,
  to: DanceForm.contra,
  twins: {},
);

/// Related figures of two forms, named apart, with no mapping of their values
/// (ADR-010 §4.6). Each shadows the other in a dance of its own form. A pair
/// may join any two forms: the square pairs stand for the square twin tables
/// that are not written yet (ADR-010 §9, "Squares joining borrowing").
const List<(String, String)> listedFigurePairs = [
  ('figure_8', 'ecd_figure_eight'),
  ('hey', 'ecd_hey_for_four'),
  ('allemande', 'sq_hand_turn'),
  ('balance_the_ring', 'sq_balance'),
  ('sq_do_si_do', 'ecd_back_to_back'),
  ('sq_hey', 'ecd_hey_for_four'),
  // Square's pass by and English's pass through: contra's pass by, an alias
  // of its pass through, stands for both square calls, so English's pass
  // through stands for square's pass by too (the maintainer, 14 December
  // 2026, #2903).
  ('sq_pass_by', 'ecd_pass_through'),
];

/// The forms whose dances borrow each other's figures in this build: every
/// form, contra, English and square. Contra and English came first (ADR-010
/// §4.8, the maintainer's decision); squares joined once the maintainer had
/// decided they would (14 December 2026, #2903 comment 7690750222) and a
/// square call's name could be read from text (ADR-010 §9, "Squares joining
/// borrowing: the flip"): a square dance borrows contra's and English
/// figures, and square calls are borrowed into contra and English dances,
/// each lender tried in [lendingOrder].
///
/// Read it through [FigureCounterparts.borrowingForms], which a test can
/// give another set, not directly.
const Set<DanceForm> shippedBorrowingForms = {
  DanceForm.contra,
  DanceForm.ecd,
  DanceForm.square,
};

/// For each form, every other form in the order its dances try them as
/// lenders (the maintainer's decision, 14 December 2026, #2903 "First reader
/// decides"): contra tries English, then square; English tries contra, then
/// square; square tries contra, then English.
/// [FigureCounterparts.lendingFormsOf] keeps those among its
/// [FigureCounterparts.borrowingForms].
const Map<DanceForm, List<DanceForm>> lendingOrder = {
  DanceForm.contra: [DanceForm.ecd, DanceForm.square],
  DanceForm.ecd: [DanceForm.contra, DanceForm.square],
  DanceForm.square: [DanceForm.contra, DanceForm.ecd],
};

/// Every form's counterparts for another form's figures (ADR-010 §2).
///
/// A **counterpart** of a figure X, in a dance of form F, is a shipped figure
/// of F's own figures ([ownFigureForm]) that stands for X: a **namesake**,
/// whose display name ([normalizeGlossaryName]) or ID stem (the ID after its
/// form's prefix) equals X's; X's **twin** in F; or X's **listed pair** in F.
/// A twin counts only in dances of its target's form, so ECD's hand turn
/// stands for contra's allemande in English dances, never the reverse. An
/// alias's counterparts include its target move's, so an alias is shadowed
/// whenever the figure it names is (the maintainer's decision, #2903 comment
/// 7691973473, decision 3, "Follow the target"): contra's pass by, an alias of
/// its pass through, is shadowed in English dances by ECD's pass through. The
/// user's own figures are never counterparts (ADR-010 §7, question 5).
@immutable
final class FigureCounterparts {
  /// Throws [ArgumentError] when a table maps a form to itself, two tables
  /// map the same pair of forms, or an ID in a table or pair does not resolve
  /// in its form's own taxonomy, or a pair holds two figures of one form.
  FigureCounterparts({
    TaxonomyRegistry? registry,
    List<FigureTwinTable> twinTables = const [
      contraToEcdTwins,
      ecdToContraTwins,
    ],
    List<(String, String)> listedPairs = listedFigurePairs,
    this.borrowingForms = shippedBorrowingForms,
  }) : registry = registry ?? shippedTaxonomies,
       _tables = _validatedTables(registry ?? shippedTaxonomies, twinTables),
       _pairs = _validatedPairs(registry ?? shippedTaxonomies, listedPairs);

  final TaxonomyRegistry registry;

  /// The forms whose dances borrow each other's figures
  /// ([shippedBorrowingForms] unless a test gives others): a dance of one of
  /// them is offered, shown and reads text with the figures of the others
  /// ([lendingFormsOf]); a dance of any other form borrows nothing, and its
  /// form lends nothing.
  final Set<DanceForm> borrowingForms;

  /// The forms that lend figures to a dance of [danceForm], in the order its
  /// lines are read with them and its picker offers them ([lendingOrder]):
  /// the [borrowingForms] other than the dance's own figures' form
  /// ([ownFigureForm]) that the registry ships a taxonomy of their own for.
  /// Empty for a form not in [borrowingForms].
  List<DanceForm> lendingFormsOf(DanceForm danceForm) =>
      _lendingForms[danceForm]!;

  late final Map<DanceForm, List<DanceForm>> _lendingForms = {
    for (final form in DanceForm.values) form: _lendingFormsOf(form),
  };

  List<DanceForm> _lendingFormsOf(DanceForm danceForm) {
    if (!borrowingForms.contains(danceForm)) return const [];
    final own = ownFigureForm(danceForm, registry: registry);
    return List.unmodifiable([
      for (final form in lendingOrder[danceForm]!)
        if (form != own &&
            borrowingForms.contains(form) &&
            registry.ownTaxonomy(form) != null)
          form,
    ]);
  }

  /// `(source form, target form)` → table.
  final Map<(DanceForm, DanceForm), FigureTwinTable> _tables;

  /// Move ID → its listed partners.
  final Map<String, Set<String>> _pairs;

  late final Map<DanceForm, Taxonomy> _figureTaxonomies = {
    for (final form in DanceForm.values) form: _figureTaxonomyOf(form),
  };

  /// The taxonomy a figure in a dance of [form] is shown, edited and checked
  /// with (ADR-010 §4.2): [TaxonomyRegistry.forForm] with, for a form in
  /// [borrowingForms], its lending forms' own taxonomies laid under it in
  /// [lendingFormsOf]'s order, so a borrowed figure resolves through its
  /// home form's definition.
  /// Its own figures come first, so a lookup by name that keeps the first
  /// match finds the dance's own; it is not a vocabulary to read text with
  /// (use [TaxonomyRegistry.forForm]). Identical to `forForm(form)` only
  /// when that already resolves every lending form's IDs, which, with squares
  /// borrowing, no shipped form's does: an English dance's lays ECD's over
  /// contra's but holds no square call.
  Taxonomy figureTaxonomy(DanceForm form) => _figureTaxonomies[form]!;

  Taxonomy _figureTaxonomyOf(DanceForm form) {
    final own = registry.forForm(form);
    final extra = [
      for (final other in lendingFormsOf(form))
        if (registry.ownTaxonomy(other) case final taxonomy?)
          if (!taxonomy.moves.keys.every(own.moves.containsKey)) taxonomy,
    ];
    if (extra.isEmpty) return own;
    return Taxonomy(
      version: own.version,
      form: own.form,
      label: own.label,
      moves: [own, ...extra].expand((t) => t.moves.values).toList(),
      aliases: [own, ...extra].expand((t) => t.aliases.values).toList(),
    );
  }

  /// Whether [moveId], in a dance of [danceForm], is a borrowed figure the
  /// dance's own form has no counterpart for, between [borrowingForms]: the
  /// figure whose row carries its form's label (ADR-010 §4.5, case 4). A
  /// shadowed figure is not (the maintainer's decision, 12 December 2026: a
  /// figure the dance's own form defines stands on its own), nor one whose
  /// form, or whose dance's form, does not borrow. With the shipped
  /// [borrowingForms] every form borrows, so a square call in a contra or
  /// English dance, and a contra or English figure in a square dance, is
  /// labelled like any other borrowed figure.
  bool isLabelledBorrowing(String moveId, DanceForm danceForm) =>
      borrowingForms.contains(danceForm) &&
      borrowingForms.contains(registry.formOfMoveId(moveId)) &&
      isBorrowed(moveId, danceForm) &&
      !isShadowed(moveId, danceForm);

  /// Every twin table, in registration order.
  Iterable<FigureTwinTable> get twinTables => _tables.values;

  /// Whether [moveId], a shipped figure, is borrowed in a dance of
  /// [danceForm]: it resolves, and does not fit the dance's own figures
  /// ([moveFitsForm]). A custom line, a user's own figure or an ID no
  /// taxonomy knows is never borrowed, nor contra's stand still, the
  /// placeholder a new dance's rows start as in every form ([standStillMove]).
  bool isBorrowed(String moveId, DanceForm danceForm) =>
      moveId != customMove &&
      moveId != standStillMove &&
      !isContainerMove(moveId) &&
      registry.anyForm.resolve(moveId) != null &&
      !moveFitsForm(moveId, danceForm, registry: registry);

  /// [moveId]'s twin in [danceForm]'s own figures, or null when it has none.
  /// [moveId] need not be borrowed; a figure of the dance's own form has no
  /// twin in it.
  FigureTwin? twinIn(String moveId, DanceForm danceForm) {
    final from = registry.formOfMoveId(moveId);
    final to = ownFigureForm(danceForm, registry: registry);
    if (from == to) return null;
    return _tables[(from, to)]?.twins[moveId];
  }

  /// The IDs of [moveId]'s counterparts among [danceForm]'s own figures:
  /// namesakes, its twin and its listed pairs, and for an alias its target
  /// move's counterparts too. Empty for a figure of the dance's own form, and
  /// for one no taxonomy knows.
  Set<String> counterpartsOf(String moveId, DanceForm danceForm) {
    final own = ownFigureForm(danceForm, registry: registry);
    final home = registry.formOfMoveId(moveId);
    if (home == own) return const {};
    final homeTaxonomy = registry.ownTaxonomy(home);
    final ownTaxonomy = registry.ownTaxonomy(own);
    if (homeTaxonomy == null || ownTaxonomy == null) return const {};
    final name = _displayName(homeTaxonomy, moveId);
    if (name == null) return const {};
    final found = <String>{};
    final wanted = normalizeGlossaryName(name);
    final stem = _stem(moveId);
    for (final (id, display) in _figures(ownTaxonomy)) {
      if (normalizeGlossaryName(display) == wanted || _stem(id) == stem) {
        found.add(id);
      }
    }
    final twin = twinIn(moveId, danceForm);
    if (twin != null) found.add(twin.id);
    for (final partner in _pairs[moveId] ?? const <String>{}) {
      if (registry.formOfMoveId(partner) == own) found.add(partner);
    }
    // An alias follows its target: whatever stands for the figure it names
    // stands for it too. A target is a move, never an alias, so this goes
    // one step.
    if (homeTaxonomy.aliases[moveId] case final alias?) {
      found.addAll(counterpartsOf(alias.targetMove, danceForm));
    }
    return found;
  }

  /// Whether [moveId] is shadowed in a dance of [danceForm]: the dance's own
  /// form has a counterpart for it ([counterpartsOf]).
  bool isShadowed(String moveId, DanceForm danceForm) =>
      counterpartsOf(moveId, danceForm).isNotEmpty;

  /// [figure], a borrowed figure ([isBorrowed]) in a dance of [danceForm], as
  /// its twin in the dance's own figures, when the twin *maps it fully*: every
  /// value it stores has a value in the twin's mapping (ADR-010 §2). Null
  /// when it is not borrowed, is a container or custom line, has no twin, or
  /// stores a value the twin cannot hold with the same meaning.
  ///
  /// Only a value the source figure *stores* is carried, never one of its
  /// defaults, so the twin states nothing the figure did not; the exceptions
  /// are values the source move's own name states ([FigureTwin.stated],
  /// [FigureTwin.fill]) and its count: a figure with no stored beats keeps
  /// the length it danced in its home form when the twin's usual count would
  /// differ, so the dance keeps its length. Into an English dance that length
  /// is the home move's usual count in bars, counted in [beatsPerBar], the
  /// beats in one bar of the dance ([twinOf]); with none given, the count
  /// is kept as it is. With
  /// [keepUnstatedCount] (a step of a sequence that states one span for its
  /// steps, `formHasSequenceSpan`) a figure with no stored beats stays with
  /// none, as its time is the span's share. A value the source's figure
  /// editor seeds ([FigureTwin.seeded]) is dropped even when the source
  /// stated it, since a stored one cannot tell the two apart. A `who` the
  /// importer assumed rather than read ([Figure.assumedSubject]) is not
  /// carried. Its note, progression mark, walkthrough and wording overrides,
  /// and a step's marks ([StepMarks]), are kept.
  Figure? fullTwin(
    Figure figure,
    DanceForm danceForm, {
    int? beatsPerBar,
    bool keepUnstatedCount = false,
  }) {
    if (figure.isContainer || figure.isCustom) return null;
    if (!isBorrowed(figure.move, danceForm)) return null;
    final from = registry.formOfMoveId(figure.move);
    final to = ownFigureForm(danceForm, registry: registry);
    final table = _tables[(from, to)];
    if (table == null) return null;
    return twinOf(
      figure,
      table,
      registry: registry,
      beatsPerBar: beatsPerBar,
      keepUnstatedCount: keepUnstatedCount,
    );
  }

  static Iterable<(String, String)> _figures(Taxonomy taxonomy) sync* {
    for (final move in taxonomy.moves.values) {
      yield (move.id, move.displayName);
    }
    for (final alias in taxonomy.aliases.values) {
      yield (alias.id, alias.displayName);
    }
  }

  static String? _displayName(Taxonomy taxonomy, String moveId) =>
      taxonomy.moves[moveId]?.displayName ??
      taxonomy.aliases[moveId]?.displayName;

  static String _stem(String moveId) {
    for (final prefix in danceFormMovePrefixes.values) {
      if (moveId.startsWith(prefix)) return moveId.substring(prefix.length);
    }
    return moveId;
  }

  static bool _defines(TaxonomyRegistry registry, DanceForm form, String id) {
    final own = registry.ownTaxonomy(form);
    return own != null &&
        registry.formOfMoveId(id) == form &&
        _displayName(own, id) != null;
  }

  static Map<(DanceForm, DanceForm), FigureTwinTable> _validatedTables(
    TaxonomyRegistry registry,
    List<FigureTwinTable> tables,
  ) {
    final out = <(DanceForm, DanceForm), FigureTwinTable>{};
    for (final table in tables) {
      if (table.from == table.to) {
        throw ArgumentError('a twin table maps ${table.from.name} to itself');
      }
      if (out.containsKey((table.from, table.to))) {
        throw ArgumentError(
          'more than one twin table maps ${table.from.name} to '
          '${table.to.name}',
        );
      }
      for (final MapEntry(key: source, value: twin) in table.twins.entries) {
        if (twin.facesDancer.isNotEmpty && table.to != DanceForm.ecd) {
          throw ArgumentError(
            'twin "${twin.id}" of "$source" maps a faced dancer outside ECD',
          );
        }
        if (!_defines(registry, table.from, source)) {
          throw ArgumentError(
            'twin source "$source" is no ${table.from.name} figure',
          );
        }
        if (!_defines(registry, table.to, twin.id)) {
          throw ArgumentError(
            'twin "${twin.id}" of "$source" is no ${table.to.name} figure',
          );
        }
      }
      out[(table.from, table.to)] = table;
    }
    return Map.unmodifiable(out);
  }

  static Map<String, Set<String>> _validatedPairs(
    TaxonomyRegistry registry,
    List<(String, String)> pairs,
  ) {
    final out = <String, Set<String>>{};
    for (final (a, b) in pairs) {
      final formA = registry.formOfMoveId(a);
      final formB = registry.formOfMoveId(b);
      if (formA == formB) {
        throw ArgumentError('listed pair "$a", "$b" is of one form');
      }
      if (!_defines(registry, formA, a) || !_defines(registry, formB, b)) {
        throw ArgumentError('listed pair "$a", "$b" names an unknown figure');
      }
      (out[a] ??= {}).add(b);
      (out[b] ??= {}).add(a);
    }
    return Map.unmodifiable(out);
  }
}

/// [figure], a figure of [table]'s source form, as its twin in [table], or
/// null when it has none there or stores a value the twin cannot hold with
/// the same meaning ([FigureCounterparts.fullTwin] says what carries).
///
/// [beatsPerBar] is the beats in one bar of the English dance the twin is
/// for (`danceBeatsPerBar`), or null where it has no one bar length (its
/// phrases differ in beats per bar) or none is given. A figure with no
/// stored count that goes into an English dance with one keeps its length
/// in bars: its home move's usual count, in contra's bars
/// ([contraBeatsPerBar] beats each), counted in [beatsPerBar] (a contra pass
/// through's 2 beats, one bar, is 3 beats in 3/4). The maintainer's decision,
/// 13 December 2026: "Counterparts traveling into ECD should respect the
/// meter of the dance in which they're used." A length that is no whole
/// number of the dance's beats (an odd contra count in 3/4) cannot be
/// stored, so the figure has no twin there and stays borrowed. A stated
/// count is carried as it is: one typed in an English dance's editor is in
/// its bars already, and a stored count cannot say whether it was typed or
/// seeded. One stored while the dance was contra (the contra editor seeds
/// every picked figure's usual count) is converted into the English dance's
/// bars by the editor when the dance's Type changes from contra to English,
/// by the same rule ([contraCountInBars]; ADR-010 §9 step 5), not here.
/// Where [beatsPerBar] is null the count is kept as it danced, as before.
///
/// [keepUnstatedCount] is for a step of a sequence that states one span for
/// its steps (an English sequence, `formHasSequenceSpan`): such a step with
/// no stored count takes a share of the span (`sequenceSpanIssue`), not its
/// home move's usual count, so the twin states no count either, whatever
/// the meter.
Figure? twinOf(
  Figure figure,
  FigureTwinTable table, {
  TaxonomyRegistry? registry,
  int? beatsPerBar,
  bool keepUnstatedCount = false,
}) {
  if (figure.isContainer || figure.isCustom) return null;
  final twin = table.twins[figure.move];
  if (twin == null) return null;
  final r = registry ?? shippedTaxonomies;
  final source = r.forForm(table.from);
  final target = r.forForm(table.to);
  final targetDef = target.resolve(twin.id);
  if (targetDef == null) return null;
  for (final MapEntry(:key, :value) in twin.declines.entries) {
    if (figure.params[key] == value) return null;
  }
  bool unstated(String key, Object? value) =>
      !twin.keeps.contains(key) && table.unstatedValues[key] == value;
  final params = <String, Object?>{};
  for (final MapEntry(:key, :value) in figure.params.entries) {
    // Where the step stands in its dance, which any figure can say.
    if (value == null || stepMarkParams.contains(key)) continue;
    if (key == 'who' && figure.assumedSubject) continue;
    if (!twin.carried.contains(key)) {
      // A value that changes nothing in the source form (a `false` flag, the
      // `unspecified` sentinel, a no-op value) is not a statement the twin
      // must hold.
      if (value == false || value == 'unspecified' || value == '') continue;
      if (table.noOpValues[key] == value) continue;
      // A value the move's own name states (a see saw's left shoulder) is
      // the twin's to state too.
      if (twin.stated[key] == value) continue;
      if (unstated(key, value)) continue;
      return null;
    }
    if (unstated(key, value)) continue;
    if (twin.seeded[key] == value) continue;
    if (twin.facesDancer.contains(key)) {
      if (value == ParamVocab.unspecified) continue;
      params['endFacing'] = ecdEndFacingDancer;
      params[ecdEndFacingWhomParam] = value;
      continue;
    }
    params[key] = key == 'who'
        ? _carriedWho(targetDef.params[key], value)
        : value;
  }
  for (final entry in (twin.fill ?? const <String, Object>{}).entries) {
    params.putIfAbsent(entry.key, () => entry.value);
  }
  params.addAll(twin.stated);
  var candidate = Figure(
    move: twin.id,
    params: params,
    note: figure.note,
    progression: figure.progression,
    walkthroughOverride: figure.walkthroughOverride,
    wordingOverride: figure.wordingOverride,
  ).withMarksOf(figure);
  // A figure with no stored count danced its home move's usual count for
  // what it states (a forward and back that does not go back is 4 beats);
  // keep that length where the twin's usual count differs. Into an English
  // dance with one bar length, the length is kept in bars ([beatsPerBar]).
  if (!keepUnstatedCount && !params.containsKey('beats')) {
    var danced = source.effectiveParams(figure)['beats'];
    if (danced is int &&
        beatsPerBar != null &&
        table.from == DanceForm.contra &&
        table.to == DanceForm.ecd) {
      danced = contraCountInBars(danced, beatsPerBar);
      if (danced == null) return null;
    }
    final usual = target.effectiveParams(candidate)['beats'];
    if (danced != null && danced != usual) {
      candidate = candidate.copyWith(
        params: {...candidate.params, 'beats': danced},
      );
    }
  }
  final invalid = target
      .validateFigure(candidate)
      .any((issue) => issue.severity == ValidationSeverity.error);
  return invalid ? null : candidate;
}

/// [figure], a contra move, as its ECD twin ([contraToEcdTwins]), or null
/// when it has none or stores a value the twin cannot hold with the same
/// meaning: [twinOf] with no bar length, so a figure with no stored count
/// keeps the count it danced in contra. Its note, progression mark,
/// walkthrough and wording overrides are kept.
///
/// A `who` the importer assumed rather than read ([Figure.assumedSubject]) is
/// not carried: the twin leaves it unspecified (R2).
Figure? ecdTwinOfContraMove(Figure figure) => twinOf(figure, contraToEcdTwins);

/// The contra move ids [ecdTwinOfContraMove] converts: the sources of
/// [contraToEcdTwins].
Set<String> get ecdMigratableContraMoves => contraToEcdTwins.twins.keys.toSet();

/// The beats in one bar of contra's usual count: contra figures are counted
/// in beats of a tune in two (the standard `4*8*2`,
/// [PhraseStructure.standard]), so a usual 2-beat pass through is one bar
/// and an 8-beat circle four. [twinOf] reads a contra figure's usual count in
/// these bars when it goes into an English dance.
final int contraBeatsPerBar =
    PhraseStructure.standard.components.single.beatsPerBar;

/// [contraBeats], a count of contra's beats ([contraBeatsPerBar] to a bar),
/// as the same number of bars of [beatsPerBar] beats each: a contra pass
/// through's 2 beats, one bar, are 3 beats in 3/4 and 2 in 2/2. Null when
/// that is no whole number of beats (an odd contra count in a bar of three),
/// which cannot be stored.
///
/// The one rule for a contra figure's count going into an English dance:
/// [twinOf] reads an unstated count's usual length by it, and the dance
/// editor converts each stated count by it when a dance's Type changes from
/// contra to English (ADR-010 §9 step 5). Neither checks the result against
/// a figure's largest count; the twin's validation does.
int? contraCountInBars(int contraBeats, int beatsPerBar) {
  final scaled = contraBeats * beatsPerBar;
  if (scaled % contraBeatsPerBar != 0) return null;
  return scaled ~/ contraBeatsPerBar;
}

/// A `who` [value] as the twin's [spec] holds it: a one-dancer set as a
/// one-dancer list (contra's `who` in ECD's dancer list), and a one-dancer
/// list as that dancer where the twin holds one. Anything else is carried as
/// it is, and the twin's validation judges it.
Object? _carriedWho(ParamSpec? spec, Object? value) {
  final kind = spec?.kind;
  if (kind == ParamKind.dancerList && value is String) return [value];
  if (kind == ParamKind.dancerSet && value is List && value.length == 1) {
    return value.single;
  }
  return value;
}

/// The counterparts of the taxonomies this build ships ([shippedTaxonomies]).
final FigureCounterparts shippedCounterparts = FigureCounterparts();
