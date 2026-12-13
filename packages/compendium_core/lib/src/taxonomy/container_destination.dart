import '../model/figure.dart';
import 'ecd_taxonomy.dart';
import 'param_types.dart';
import 'taxonomy.dart';

/// Where a whole English Country Dance group ends: a `destination` on a
/// structural container (`sequence`, `meanwhile`, `modifier`), ECD taxonomy
/// v2 (#2875).
///
/// The maintainer ruled on 13 December 2026 that only an ECD dance offers it
/// (option A on #2875; contra and squares are unchanged), that it takes the
/// three params an ECD movement's destination does, that it reads ", " and
/// the destination's words after the group's whole line, in canonical text
/// too, and that a child keeps its own destination: the container's is where
/// the group ends, a child's is where that child ends inside it.
///
/// Containers are structural IDs, not taxonomy moves, so these params have no
/// `MoveDef` to live on. They live in the container's `params`, as its title
/// does ([containerTitleKey]): additive for every build that predates them,
/// whose codec and Device Sync carry a container's params through untouched.
///
/// Only the editor and the ECD line reader write one, and only for an ECD
/// dance (the editor shows a stored one in any dance, so it can be cleared). Every renderer reads a stored one, whatever taxonomy it was built
/// with, because the repository, sync and export render with
/// `shippedTaxonomies.anyForm`, whose form is contra's; gating the renderer
/// on its taxonomy's form would leave the destination out of the search
/// index. A stored one therefore keeps reading the same after its dance
/// changes form, as a borrowed ECD figure does (ADR-010).
const String containerDestinationParam = 'destination';

/// The specs of a container's destination params, for the editor: the
/// values of [ecdDestinations] (which leaves out cast's `top` and `bottom`),
/// with [ecdDestinationOfParam] and [ecdDestinationTextParam] beside
/// `placeOf` and `custom`.
const Map<String, ParamSpec> containerDestinationSpecs =
    ecdContainerDestinationParams;

/// Every key a container's destination may store.
const Set<String> containerDestinationKeys = {
  containerDestinationParam,
  ecdDestinationOfParam,
  ecdDestinationTextParam,
};

/// The destinations that describe the whole group rather than one dancer's
/// path: everyone ending improper or proper, or the group ending in a set
/// shape (ADR-006 §6.4). The ECD line reader moves one of these from the
/// last step of a `meanwhile` or `sequence` onto the container (the
/// maintainer, 13 December 2026, #2875).
const Set<String> groupWideDestinations = {
  'allImproper',
  'allProper',
  'lineOfFour',
  'square',
  'diamond',
  'becket',
};

/// The stated destination of [figure], a container, or null when it is not a
/// container or states none. A value that is not one of [ecdDestinations]
/// (from a newer build or a hand-edited file) reads as none: every renderer
/// leaves it out and comparison ignores it, and it is kept: a build that
/// does not edit the group carries it through, and the editor shows it as
/// nothing chosen until it is changed.
String? containerDestinationOf(Figure figure) {
  if (!figure.isContainer) return null;
  final value = figure.params[containerDestinationParam];
  if (value is! String ||
      value == ParamVocab.unspecified ||
      !ecdDestinations.contains(value)) {
    return null;
  }
  return value;
}

/// Sets a container destination param [key] to [value] in [params], a
/// container's, as the editor changes it, and returns whether [key] is one of
/// [containerDestinationKeys] (so the caller sets nothing more).
///
/// It follows an ECD movement's rule (`applyEcdDestinationChange`):
/// `placeOf` naming partners, neighbors or a diagonal is stored as the older
/// value for it ([ecdPlaceOfShorthand]); `destinationOf` and
/// `destinationText` are kept only beside the value that reads them; and an
/// unstated destination is not stored at all, so a container that never had
/// one keeps exactly the params it had.
bool applyContainerDestinationChange(
  Map<String, Object?> params, {
  required String key,
  required Object? value,
}) {
  if (!containerDestinationKeys.contains(key)) return false;
  params[key] = value;
  final shorthand = ecdPlaceOfShorthand[params[ecdDestinationOfParam]];
  if (params[containerDestinationParam] == 'placeOf' && shorthand != null) {
    params[containerDestinationParam] = shorthand;
  }
  final destination = params[containerDestinationParam];
  if (destination == null || destination == ParamVocab.unspecified) {
    params.remove(containerDestinationParam);
  }
  if (!keepsEcdDestinationOf(params)) params.remove(ecdDestinationOfParam);
  if (!keepsEcdDestinationText(params)) {
    params.remove(ecdDestinationTextParam);
  }
  return true;
}

/// The destination params of [figure], a container, as figures are compared
/// (`figureCanonicalKey`), or null when its destination reads as no words.
///
/// It follows an ECD movement's key: `destinationOf` counts only beside
/// `placeOf`, and `destinationText` only beside `custom`, with its spacing
/// collapsed, as words that differ only in spacing name one place. A
/// `placeOf` with no dancers or a `custom` with no words reads as nothing,
/// so it compares as no destination, which is how it displays.
Map<String, Object?>? statedContainerDestination(Figure figure) {
  final destination = containerDestinationOf(figure);
  if (destination == null) return null;
  final params = figure.params;
  if (destination == 'placeOf') {
    if (!keepsEcdDestinationOf(params)) return null;
    return {
      containerDestinationParam: destination,
      ecdDestinationOfParam: params[ecdDestinationOfParam],
    };
  }
  if (destination == 'custom') {
    if (!keepsEcdDestinationText(params)) return null;
    final text = (params[ecdDestinationTextParam]! as String).trim();
    return {
      containerDestinationParam: destination,
      ecdDestinationTextParam: text.replaceAll(_spacing, ' '),
    };
  }
  return {containerDestinationParam: destination};
}

/// Moves the destination of a group being taken apart ([group], its params)
/// onto the figure that takes its place ([target], its params), so ungrouping
/// does not lose where the group ended (#2875 follow-up). The maintainer
/// agreed to the move on 13 December 2026, in answer to the pull request
/// that added container destinations (#2933); the rule for which child takes
/// it and when nothing moves is the implementer's call, rejected: dropping
/// it with the group, as before, and moving it whatever the child states.
/// Returns whether it moved; [group] is left as it is either way.
///
/// The caller picks [target]: the last step of a `meanwhile` or `sequence`,
/// the core (first child) of a `modifier`, as the ECD line reader puts it
/// (`recognizeEcdLine`), or the one side left when a group collapses.
///
/// It moves only when it reads the same there: [target] states no
/// destination of its own, and is a group ([targetIsContainer]) or a move of
/// [taxonomy] whose `destination` offers the value (and, for `placeOf` and
/// `custom`, the param that holds its dancers or words). Otherwise nothing
/// moves and the destination goes with the group, as before.
bool moveContainerDestinationOnto({
  required Map<String, Object?> group,
  required Map<String, Object?> target,
  required String? targetMove,
  required bool targetIsContainer,
  required Taxonomy taxonomy,
}) {
  final value = group[containerDestinationParam];
  if (value is! String ||
      value == ParamVocab.unspecified ||
      !ecdDestinations.contains(value)) {
    return false;
  }
  // A `placeOf` with no dancers or a `custom` with no words reads as no
  // destination ([statedContainerDestination]), so there is nothing to move.
  if ((value == 'placeOf' && !keepsEcdDestinationOf(group)) ||
      (value == 'custom' && !keepsEcdDestinationText(group))) {
    return false;
  }
  final stated = target[containerDestinationParam];
  if (stated is String && stated != ParamVocab.unspecified) return false;
  final keys = [
    containerDestinationParam,
    if (keepsEcdDestinationOf(group)) ecdDestinationOfParam,
    if (keepsEcdDestinationText(group)) ecdDestinationTextParam,
  ];
  if (!targetIsContainer) {
    final params = targetMove == null
        ? null
        : taxonomy.resolve(targetMove)?.params;
    final choices = params?[containerDestinationParam]?.choices;
    if (params == null ||
        choices == null ||
        !choices.contains(value) ||
        !keys.every(params.containsKey)) {
      return false;
    }
  }
  for (final key in containerDestinationKeys) {
    target.remove(key);
  }
  for (final key in keys) {
    target[key] = group[key];
  }
  return true;
}

final RegExp _spacing = RegExp(r'\s+');
