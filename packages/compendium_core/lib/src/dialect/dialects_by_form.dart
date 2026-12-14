import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../model/dance.dart';
import '../model/enums.dart';
import '../taxonomy/figure_counterparts.dart';
import '../taxonomy/form_figures.dart';
import '../taxonomy/user_figure_use.dart';
import 'dialect.dart';

/// The dialect each dance form is shown in.
///
/// Each dance form has its own dialect, with everything a contra dialect has
/// (ADR-006 §9.1, point 1): a dance is shown in its own form's dialect, so a
/// program that mixes forms shows each dance in its form's words (ADR-006
/// §12.2, S3). A form with no dialect of its own given reads in
/// [Dialect.larksRobins], the app default.
///
/// A figure a contra or English dance borrows from the other form is the
/// exception (ADR-010 §4.7): its name and wording come from its home form's
/// dialect, its role terms from the dance's. [forForm] and [forDance] are the
/// dialect chosen for a form, which settings, the quick switch and a
/// program's pick compare; [wordingFor] and [wordingForDance] are what a
/// dance's figures are shown in, with borrowed figures named by the
/// [wordingSource]'s dialects.
@immutable
final class DialectsByForm {
  /// Each form in its dialect in [byForm]. Borrowed figures are named by
  /// [wordingSource]'s dialects when given, else by [byForm]'s own: a set
  /// built from a program's pick by name passes the app's active dialects,
  /// since the home form's active dialect names a borrowed figure even there
  /// (the maintainer's decision of 13 December 2026, ADR-010 §9 step 2).
  DialectsByForm([
    Map<DanceForm, Dialect> byForm = const {},
    DialectsByForm? wordingSource,
  ]) : _byForm = Map.unmodifiable(byForm),
       _wordingSource = wordingSource;

  /// The same [dialect] for every form.
  DialectsByForm.all(Dialect dialect)
    : _byForm = Map.unmodifiable({
        for (final form in DanceForm.values) form: dialect,
      }),
      _wordingSource = null;

  /// Every form in the app default, [Dialect.larksRobins].
  static final DialectsByForm defaults = DialectsByForm();

  final Map<DanceForm, Dialect> _byForm;

  final DialectsByForm? _wordingSource;

  /// [wordingFor]'s results, each form's computed once.
  final Map<DanceForm, Dialect> _wording = {};

  /// The dialects whose names and wordings a borrowed figure takes: the
  /// source given at construction, else these.
  DialectsByForm get wordingSource => _wordingSource ?? this;

  /// The dialect chosen for dances of [form]. A dance's figures are shown in
  /// [wordingFor], which differs only for the figures it borrows.
  Dialect forForm(DanceForm form) => _byForm[form] ?? Dialect.larksRobins;

  /// The dialect chosen for [dance]'s form ([forForm]).
  Dialect forDance(Dance dance) => forForm(dance.form);

  /// The dialect a dance of [form]'s figures are shown in: [forForm], with
  /// each figure the dance borrows from another form named and worded by
  /// that form's dialect in [wordingSource] ([withBorrowedWording]).
  /// Identical to [forForm] when that changes nothing.
  Dialect wordingFor(DanceForm form) =>
      _wording[form] ??= wordingWith(forForm(form), form);

  /// [wordingFor] for [dance]'s form.
  Dialect wordingForDance(Dance dance) => wordingFor(dance.form);

  /// [own], a dialect a dance of [form] is shown in, with each figure the
  /// dance borrows named and worded by its home form's dialect in
  /// [wordingSource]: for a surface that resolves the dance's dialect itself,
  /// such as a program's pick by name.
  Dialect wordingWith(Dialect own, DanceForm form) =>
      withBorrowedWording(own, form, wordingSource.forForm);

  /// A copy with [form] shown in [dialect]. A wording source given at
  /// construction is kept; without one the copy names borrowed figures by
  /// its own dialects, [dialect] included, as these name them by these.
  DialectsByForm withForm(DanceForm form, Dialect dialect) =>
      DialectsByForm({..._byForm, form: dialect}, _wordingSource);

  @override
  bool operator ==(Object other) =>
      other is DialectsByForm &&
      DanceForm.values.every(
        (f) =>
            other.forForm(f) == forForm(f) &&
            other.wordingSource.forForm(f) == wordingSource.forForm(f),
      );

  @override
  int get hashCode => const ListEquality<Dialect>().hash([
    for (final form in DanceForm.values) forForm(form),
    for (final form in DanceForm.values) wordingSource.forForm(form),
  ]);
}

/// [own], the dialect a dance of [form] is shown in, with every figure the
/// dance borrows from another form named and worded by that form's dialect,
/// [home] (ADR-010 §4.7, the maintainer's decision).
///
/// For each other form H of [borrowingForms], [own]'s [Dialect.moves],
/// [Dialect.moveWordings] and [Dialect.moveWordingBranches] entries for H's
/// figures that are borrowed in a dance of [form]
/// ([FigureCounterparts.isBorrowed]) are dropped, and `home(H)`'s entries for
/// those figures taken instead. The role terms, dancers, discouraged terms
/// and name stay [own]'s, so a borrowed figure reads in the dance's role
/// terms. Entries for the user's own figures ([isUserFigureKey]) are never
/// touched (borrowing them across forms is deferred, ADR-010 §7 question 5),
/// nor those for a custom line or a figure every form shares (a container,
/// contra's stand still).
///
/// Returns [own] itself for a form that does not borrow (a square) and
/// whenever nothing changes, so the common case keeps its identity.
Dialect withBorrowedWording(
  Dialect own,
  DanceForm form,
  Dialect Function(DanceForm home) home, {
  FigureCounterparts? counterparts,
}) {
  if (!borrowingForms.contains(form)) return own;
  final c = counterparts ?? shippedCounterparts;
  final ownForm = ownFigureForm(form, registry: c.registry);
  final lenders = [
    for (final h in borrowingForms)
      if (h != ownForm) h,
  ];
  if (lenders.isEmpty) return own;
  final lenderOfKey = <String, DanceForm?>{};
  // The form that lends the figure [key] names to a dance of [form], or null
  // when [key] is not such a figure.
  DanceForm? lenderOf(String key) => lenderOfKey.putIfAbsent(key, () {
    if (isUserFigureKey(key)) return null;
    final h = c.registry.formOfMoveId(key);
    if (!lenders.contains(h)) return null;
    return c.isBorrowed(key, form) ? h : null;
  });

  final moves = {
    for (final e in own.moves.entries)
      if (lenderOf(e.key) == null) e.key: e.value,
  };
  final wordings = {
    for (final e in own.moveWordings.entries)
      if (lenderOf(e.key) == null) e.key: e.value,
  };
  final branches = {
    for (final e in own.moveWordingBranches.entries)
      if (lenderOf(e.key) == null) e.key: e.value,
  };
  for (final h in lenders) {
    final lender = home(h);
    for (final e in lender.moves.entries) {
      if (lenderOf(e.key) == h) moves[e.key] = e.value;
    }
    for (final e in lender.moveWordings.entries) {
      if (lenderOf(e.key) == h) wordings[e.key] = e.value;
    }
    for (final e in lender.moveWordingBranches.entries) {
      if (lenderOf(e.key) == h) branches[e.key] = e.value;
    }
  }
  const eq = MapEquality<String, String>();
  const deepEq = MapEquality<String, Map<String, String>>(
    values: MapEquality<String, String>(),
  );
  if (eq.equals(moves, own.moves) &&
      eq.equals(wordings, own.moveWordings) &&
      deepEq.equals(branches, own.moveWordingBranches)) {
    return own;
  }
  return own.copyWith(
    moves: moves,
    moveWordings: wordings,
    moveWordingBranches: branches,
  );
}
