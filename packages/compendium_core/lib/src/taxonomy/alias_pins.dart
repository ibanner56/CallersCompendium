import 'move_def.dart';
import 'taxonomy.dart';

/// The aliases of [move] in [taxonomy] that a search for [move] with
/// [params] also means (#2809's follow-ups): each alias whose pinned params
/// [params] names, every one it names with the pinned value. The leaf
/// `balance` with `formation: ring` means `balance_the_ring` too, and
/// `do_si_do` by the left shoulder means `see_saw`. A [params] naming none of
/// an alias's pins does not reach it, and nor does a single-pin alias listed
/// as a move (`long_lines`, `pass_by`): its value is searched by picking the
/// alias, and the saved-search resolver reports a leaf holding it.
List<MoveAlias> aliasesNamedByParams(
  Taxonomy taxonomy,
  String move,
  Map<String, Object?> params,
) {
  if (params.isEmpty) return const [];
  return [
    for (final a in taxonomy.aliases.values)
      if (a.targetMove == move &&
          !(a.listedAsMove && a.pinnedParams.length == 1) &&
          a.pinnedParams.keys.any(params.containsKey) &&
          a.pinnedParams.entries.every(
            (pin) =>
                !params.containsKey(pin.key) ||
                _samePin(params[pin.key], pin.value),
          ))
        a,
  ];
}

bool _samePin(Object? value, Object? pin) {
  if (value is! List) return value == pin;
  if (pin is! List || value.length != pin.length) return false;
  for (var i = 0; i < value.length; i++) {
    if (value[i] != pin[i]) return false;
  }
  return true;
}
