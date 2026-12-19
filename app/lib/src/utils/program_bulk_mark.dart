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
/// stepping [controller] through the list from the top.
Future<bool> revealKeyed(
  BuildContext root,
  Key key, {
  ScrollController? controller,
}) async {
  Element? find() {
    Element? found;
    void visit(Element e) {
      if (found != null) return;
      if (e.widget.key == key) {
        found = e;
        return;
      }
      e.visitChildElements(visit);
    }

    root.visitChildElements(visit);
    return found;
  }

  final duration = MediaQuery.disableAnimationsOf(root)
      ? Duration.zero
      : const Duration(milliseconds: 300);
  var element = find();
  if (element == null && controller != null && controller.hasClients) {
    controller.jumpTo(0);
    await WidgetsBinding.instance.endOfFrame;
    element = find();
    while (element == null && root.mounted && controller.hasClients) {
      final position = controller.position;
      if (position.pixels >= position.maxScrollExtent) break;
      controller.jumpTo(
        math.min(
          position.pixels + position.viewportDimension * 0.8,
          position.maxScrollExtent,
        ),
      );
      await WidgetsBinding.instance.endOfFrame;
      element = find();
    }
  }
  if (element == null || !element.mounted) return false;
  await Scrollable.ensureVisible(element, duration: duration, alignment: 0.3);
  return true;
}
