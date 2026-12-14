/// The name-only square reader (ADR-010 §9): until ADR-007 phase 3 gives
/// squares a grammar of their own (ADR-007 §9), a line that is just a square
/// call's name reads as that call.
library;

import '../dialect/dialect.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../taxonomy/taxonomy_registry.dart';
import 'typed_figure_names.dart';

/// The square call [text] names, when the whole of [text] is the name of a
/// move or alias of the squares' own taxonomy, or [dialect]'s name for one,
/// else `null` (ADR-010 §9; the maintainer, 14 December 2026, #2903 comment
/// 7691973473, decision 1). [beats] is a count already peeled off the line;
/// 0 states none, so the call takes its default.
///
/// The names are matched as a contra dance's typed names are
/// ([figureFromWholeTypedName]): whole-line, case-insensitive, `&` for
/// `and`, a hyphen for a space, punctuation at the end of the line ignored.
/// An alias reads as the alias, as contra's do: `allemande left` is
/// `sq_allemande_left`, which resolves to the hand turn with its hand
/// pinned. Nothing else on the line is read: `ones swing` (a dancer before
/// the name), `swing your partner` or `allemande left; swing` is a miss.
/// A search keyword is not a name here, as it is not for contra's reader
/// *(agent's call: keywords hold legacy and loose words, which contra's
/// typed-name reader does not read either)*.
///
/// The squares' own taxonomy comes from [registry] (the shipped one unless a
/// test gives another); a registry with none for squares reads nothing.
Figure? readSquareCallName(
  String text, {
  int beats = 0,
  Dialect? dialect,
  TaxonomyRegistry? registry,
}) {
  final squares = (registry ?? shippedTaxonomies).ownTaxonomy(DanceForm.square);
  if (squares == null) return null;
  return figureFromWholeTypedName(
    text,
    beats: beats,
    taxonomy: squares,
    dialect: dialect,
  );
}
