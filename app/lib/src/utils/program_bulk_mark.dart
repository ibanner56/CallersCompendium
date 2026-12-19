import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// The primaries, in program order, that **Mark all performed** just marked
/// ([markedSlotIds]) in a stack whose alternate was already marked by hand:
/// positions that now have both the planned dance and an alternate marked
/// (#3121 P2). Both marks stay, as the documented rule says; this only lets
/// the app say so.
List<ProgramSlot> positionsWithBothMarked(
  List<ProgramSlot> slots,
  Set<String> markedSlotIds,
) => [
  for (final range in Program.alternateGroupRanges(slots))
    if (markedSlotIds.contains(slots[range.start].id) &&
        slots
            .sublist(range.start + 1, range.end)
            .any((s) => s.performedAt != null))
      slots[range.start],
];

/// [message] (what Mark all performed reports), followed by the cue naming
/// how many [positions] now have both marks, when there are any.
String withBothMarkedCue(
  AppLocalizations l10n,
  String message,
  List<ProgramSlot> positions,
) => positions.isEmpty
    ? message
    : [message, l10n.programsMarkAllBothMarkedCue(positions.length)].join('\n');

/// Scrolls the widget keyed [key] below [root] into view, and returns whether
/// it was found. A row a lazy list has not built yet is looked for by
/// stepping the list keyed [scrollView] through from the top; when it is not
/// there either, the list goes back to where it was.
///
/// The list is found by its key rather than given a controller of its own, so
/// it still inherits the primary scroll controller (on iOS, a tap on the
/// status bar scrolls it to the top).
Future<bool> revealKeyed(
  BuildContext root,
  Key key, {
  GlobalKey? scrollView,
}) async {
  Element? findBelow(Element from, bool Function(Element) test) {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      if (test(e)) {
        found = e;
        return;
      }
      e.visitChildElements(visit);
    }

    from.visitChildElements(visit);
    return found;
  }

  Element? find() => root.mounted
      ? findBelow(root as Element, (e) => e.widget.key == key)
      : null;

  ScrollPosition? listPosition() {
    final list = scrollView?.currentContext;
    if (list == null || !list.mounted) return null;
    final scrollable = findBelow(
      list as Element,
      (e) => e is StatefulElement && e.state is ScrollableState,
    );
    if (scrollable is! StatefulElement) return null;
    final position = (scrollable.state as ScrollableState).position;
    return position.hasPixels && position.hasContentDimensions
        ? position
        : null;
  }

  final duration = MediaQuery.disableAnimationsOf(root)
      ? Duration.zero
      : const Duration(milliseconds: 300);
  var element = find();
  final start = listPosition();
  if (element == null && start != null) {
    final from = start.pixels;
    start.jumpTo(0);
    await WidgetsBinding.instance.endOfFrame;
    element = find();
    while (element == null) {
      final position = listPosition();
      if (position == null || position.pixels >= position.maxScrollExtent) {
        break;
      }
      position.jumpTo(
        math.min(
          position.pixels + position.viewportDimension * 0.8,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
      element = find();
    }
    if (element == null) {
      final position = listPosition();
      if (position != null) {
        position.jumpTo(math.min(from, position.maxScrollExtent));
      }
    }
  }
  if (element == null || !element.mounted) return false;
  await Scrollable.ensureVisible(element, duration: duration, alignment: 0.3);
  return true;
}
