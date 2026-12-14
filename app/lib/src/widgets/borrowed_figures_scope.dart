import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';

/// Tells a figure list below it which dance form its figures are in, for
/// figures borrowed from another form (ADR-010).
///
/// The list's rows are built with a taxonomy that resolves a borrowed
/// figure through its home form ([FigureCounterparts.figureTaxonomy]). What
/// enters figures by name works with the dance's own figures
/// ([entryTaxonomy]): the figure picker's own options, a typed or pasted
/// line, and the figure words a note or custom text marks. The picker also
/// offers its lending forms' figures after the dance's own, given
/// [danceForm] (`MoveAutocomplete.borrowingFor`, ADR-010 §4.3). A typed or
/// pasted line the dance's own figures leave unrecognized is read with its
/// lending forms' grammars in turn ([danceForm], ADR-010 §4.4), and becomes
/// the figures of the first that reads the whole line when none has a
/// counterpart in the dance, or else, side by side, for each side of a
/// meanwhile line that reads so (`parseFreeTextFigureEntry`'s `danceForm`).
/// The words a note or custom text marks are not: they stay with
/// [entryTaxonomy]. A borrowed figure the dance's own form has no
/// counterpart for carries its form's label on its row
/// ([FigureCounterparts.isLabelledBorrowing]), and a row's summary line is
/// shown in [wordingDialect], which names a borrowed figure in its home
/// form's dialect (ADR-010 §4.7).
///
/// With no scope above it, a figure list behaves as it always has: it enters
/// and reads figures with its own taxonomy, offers no other form's figures,
/// reads no other form's figures from text, and labels no row.
class BorrowedFiguresScope extends InheritedWidget {
  const BorrowedFiguresScope({
    super.key,
    required this.danceForm,
    required this.entryTaxonomy,
    this.wordingDialect,
    required super.child,
  });

  /// The form of the dance the figures are in: the rows' labels, and the
  /// form a typed line is read for, another form's figures included.
  final DanceForm danceForm;

  /// The taxonomy figures are entered and read by name with: the dance's
  /// form's own ([TaxonomyRegistry.forForm]).
  final Taxonomy entryTaxonomy;

  /// The dialect a row's summary line is shown in: the list's dialect with a
  /// borrowed figure named and worded by its home form's
  /// (`DialectsByForm.wordingFor`). Null shows rows in the list's dialect.
  /// Display only: the move box a row is edited in, and what is typed, are
  /// named and read with the list's dialect.
  final Dialect? wordingDialect;

  /// The [wordingDialect] under [context], or [fallback] with none.
  static Dialect wordingDialectOf(BuildContext context, Dialect fallback) =>
      maybeOf(context)?.wordingDialect ?? fallback;

  static BorrowedFiguresScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BorrowedFiguresScope>();

  /// The entry taxonomy under [context], or [fallback] with no scope.
  static Taxonomy entryTaxonomyOf(BuildContext context, Taxonomy fallback) =>
      maybeOf(context)?.entryTaxonomy ?? fallback;

  /// [entryTaxonomyOf] without registering a dependency, for a value read
  /// once (a text controller built in `initState`).
  static Taxonomy entryTaxonomyReadOf(
    BuildContext context,
    Taxonomy fallback,
  ) =>
      context
          .getInheritedWidgetOfExactType<BorrowedFiguresScope>()
          ?.entryTaxonomy ??
      fallback;

  /// The [danceForm] under [context] without registering a dependency, for
  /// a line read once when it is entered; null with no scope, where a line
  /// is read with no other form's figures.
  static DanceForm? danceFormReadOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BorrowedFiguresScope>()?.danceForm;

  @override
  bool updateShouldNotify(BorrowedFiguresScope oldWidget) =>
      danceForm != oldWidget.danceForm ||
      !identical(entryTaxonomy, oldWidget.entryTaxonomy) ||
      wordingDialect != oldWidget.wordingDialect;
}
