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
/// One line that is more than a name is read: the Caller's Box's sweep a
/// quarter, a heading and a gloss (`Sweep a quarter: With partner, shift
/// clockwise 1/4 around group of four`), is `sq_sweep_a_quarter` with the
/// gloss kept as its note, and so is the name with that gloss in brackets
/// after it, which is how the text export writes the note of one side of a
/// line (ADR-010 §9, "The Caller's Box's glossed sweep a quarter").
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
  final glossed = _sweepAQuarterGlossRe.firstMatch(text.trim());
  if (glossed != null) {
    final call = figureFromWholeTypedName(
      glossed[1]!,
      beats: beats,
      taxonomy: squares,
      dialect: dialect,
    );
    if (call != null && call.move == _sweepAQuarter) {
      final gloss = (glossed[2] ?? glossed[3])!;
      return call.copyWith(note: gloss.replaceAll(_spacesRe, ' '));
    }
  }
  return figureFromWholeTypedName(
    text,
    beats: beats,
    taxonomy: squares,
    dialect: dialect,
  );
}

const String _sweepAQuarter = 'sq_sweep_a_quarter';

/// A name (group 1) and then the gloss The Caller's Box writes after its
/// sweep a quarter, which says who shifts and which way: one of its four
/// glosses, word for word, after a colon (group 2) or in brackets (group 3,
/// as the text export writes a side's note), and nothing after it, not a
/// full stop. Runs of spaces match as one, as an import stores an unread
/// line single-spaced. The name ends in a letter or a digit, so no
/// punctuation or space stands between it and the colon and no punctuation
/// before the bracket, and only a name that reads as [_sweepAQuarter]
/// takes the gloss ([readSquareCallName]).
final RegExp _sweepAQuarterGlossRe = RegExp(
  '^(.*?[\\p{L}\\p{N}])(?::\\s*($_sweepGloss)|\\s*\\(($_sweepGloss)\\))\$',
  caseSensitive: false,
  unicode: true,
);

const String _sweepGloss =
    r'with\s+(?:partner|neighbor),\s+'
    r'shift\s+(?:counter)?clockwise\s+1/4\s+around\s+group\s+of\s+four';

final RegExp _spacesRe = RegExp(r'\s+');
