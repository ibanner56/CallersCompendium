import 'package:compendium_core/compendium_core.dart';

import '../../l10n/app_localizations.dart';

/// How many of [slots]' numbered rows ([ProgramSlot.isPlannedDance], the
/// set-list numbering of GIG-10) are linked dances and how many are notes:
/// a numbered slot with no dance (a waltz or announcement, an unfilled
/// placeholder, a deleted dance's caption). The two always add up to
/// [Program.plannedDanceCountOf], so the highest number still matches.
({int dances, int notes}) programPlannedCounts(Iterable<ProgramSlot> slots) {
  var dances = 0;
  var notes = 0;
  for (final slot in slots) {
    if (!slot.isPlannedDance) continue;
    if (slot.danceId != null) {
      dances++;
    } else {
      notes++;
    }
  }
  return (dances: dances, notes: notes);
}

/// The program's count as the Programs list, the builder's Slots heading and
/// the Add to program sheet show it: "6 dances", or "6 dances · 1 note" when
/// a numbered slot is a note, naming what is counted rather than giving a
/// total and a subtotal (#3121 P4, maintainer).
String programCountLabel(AppLocalizations l10n, Iterable<ProgramSlot> slots) {
  final (:dances, :notes) = programPlannedCounts(slots);
  return notes == 0
      ? l10n.programsDanceCount(dances)
      : l10n.programsDanceAndNoteCount(dances, notes);
}

/// The summary's set-list heading, counted as [programCountLabel] counts.
String programSetListHeader(
  AppLocalizations l10n,
  Iterable<ProgramSlot> slots,
) {
  final (:dances, :notes) = programPlannedCounts(slots);
  return notes == 0
      ? l10n.programsSetListHeader(dances)
      : l10n.programsSetListHeaderWithNotes(dances, notes);
}
