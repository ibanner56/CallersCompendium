import '../model/formation.dart';
import 'dance_formation_context.dart';
import 'param_types.dart';

/// The dancer-set tokens offerable for a figure param, given whether the
/// enclosing dance is a mixer and what the param currently holds.
///
/// When [mixer] is `true`, every token in [domain] is offered: a mixer dance
/// can meaningfully use any partner-series token.
///
/// When [mixer] is `false`, the five mixer partner-series tokens
/// ([ParamVocab.mixerPartnerSeries]) are suppressed — **unless** [currentValue]
/// is one of them, in which case that token is retained at its original
/// position.
///
/// ## Why retention matters
///
/// `FigureParamEditor._dropdown` reconciles the displayed selection with the
/// model: if `value` is absent from `selectable`, it falls back to the spec
/// default and then **writes that fallback into the draft** via
/// `addPostFrameCallback`. Without retention, merely opening the editor on a
/// non-mixer dance whose figure stores `nextPartners` would silently rewrite
/// the value to (e.g.) `role1s` — destroying transcribed choreography with no
/// undo and no indication (issue #732, also the class of defects #724/#726
/// exist to prevent). Retaining `currentValue` keeps `selectable.contains(value)`
/// true, so `current == value`, the write-back condition `current != value`
/// never holds, and the stored value is preserved.
///
/// The token is still shown and selectable on the figure that already holds it;
/// it simply is not offered on other figures in the same non-mixer dance.
///
/// The four-face-four relationships ([ParamVocab.fourFaceFourRelationships],
/// taxonomy v41, #2907) are gated the same way by [formation]: offered only
/// when it is one of [fourFaceFourShapes], and otherwise kept only where
/// [currentValue] already holds one. A dance that states no formation is not
/// one of them.
///
/// A list param (`ParamKind.dancerList`) passes its list as [currentValue]:
/// every token it holds is retained.
List<String> offerableDancerSets(
  List<String> domain, {
  required bool mixer,
  FormationShape? formation,
  Object? currentValue,
}) {
  final fourFaceFour = fourFaceFourShapes.contains(formation);
  return [
    for (final token in domain)
      if (token == currentValue ||
          (currentValue is List && currentValue.contains(token)) ||
          ((mixer || !ParamVocab.mixerPartnerSeries.contains(token)) &&
              (fourFaceFour ||
                  !ParamVocab.fourFaceFourRelationships.contains(token))))
        token,
  ];
}
