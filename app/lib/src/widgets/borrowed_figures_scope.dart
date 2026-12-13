import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';

/// Tells a figure list below it which dance form its figures are in, for
/// figures borrowed from another form (ADR-010).
///
/// The list's rows are built with a taxonomy that resolves a borrowed
/// figure through its home form ([FigureCounterparts.figureTaxonomy]). What
/// enters figures by name still works with the dance's own figures
/// ([entryTaxonomy]): the figure picker's own options, a typed or pasted
/// line, and the figure words a note or custom text marks. The picker also
/// offers the other borrowing form's figures after the dance's own, given
/// [danceForm] (`MoveAutocomplete.borrowingFor`, ADR-010 §4.3). A borrowed
/// figure the dance's own form has no counterpart for carries its form's
/// label on its row ([FigureCounterparts.isLabelledBorrowing]).
///
/// With no scope above it, a figure list behaves as it always has: it enters
/// and reads figures with its own taxonomy, offers no other form's figures
/// and labels no row.
class BorrowedFiguresScope extends InheritedWidget {
  const BorrowedFiguresScope({
    super.key,
    required this.danceForm,
    required this.entryTaxonomy,
    required super.child,
  });

  /// The form of the dance the figures are in.
  final DanceForm danceForm;

  /// The taxonomy figures are entered and read by name with: the dance's
  /// form's own ([TaxonomyRegistry.forForm]).
  final Taxonomy entryTaxonomy;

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

  @override
  bool updateShouldNotify(BorrowedFiguresScope oldWidget) =>
      danceForm != oldWidget.danceForm ||
      !identical(entryTaxonomy, oldWidget.entryTaxonomy);
}
