import 'param_types.dart';
import 'taxonomy.dart';

/// What a figure of [move] means by leaving the flag [key] out: the value the
/// figure line shows for it, which search matches a row without the key
/// against. Null when [key] is not a [ParamKind.flag] of [move].
///
/// That is the flag's default, except for a box circulate's `balance`, whose
/// line shows "balance &" while the flag is unset (a ratified decision: the
/// taxonomy default stays false, so canonical text is byte-stable, while the
/// figure reads as ContraDB's default-true balance). The renderer and
/// `FilterCompiler` both read it here, so the line and a search agree.
bool? unsetFlagReading(Taxonomy taxonomy, String move, String key) {
  if (taxonomy.resolve(move)?.params[key]?.kind != ParamKind.flag) {
    return null;
  }
  if (move == 'box_circulate' && key == 'balance') return true;
  final value = taxonomy.defaultParamValue(move, key);
  return value is bool ? value : null;
}
