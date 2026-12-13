import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart' show Dance, DanceForm;
import 'package:compendium_rubric/compendium_rubric.dart'
    show CannotCheckReason, CannotCheckYet, Verification, verifyDance;

import '../diagnostics/error_log.dart';

/// Runs the experimental choreography check (#1031, ADR-008 §3.1) on one
/// dance and returns Rubric's [Verification].
typedef ChoreographyCheckRunner = Future<Verification> Function(Dance dance);

/// Where the choreography check runs: a worker isolate ([Isolate.run]). A
/// check takes microseconds for most dances, but about 31 ms at the 99th
/// percentile (Rubric's README, "Checking a stored dance"), which would drop
/// frames on the screen that shows it.
///
/// A widget test runs under fake time, where a worker's reply never arrives,
/// so it sets this to [checkChoreographyInline] and puts it back when done;
/// production never reassigns it.
ChoreographyCheckRunner choreographyCheckRunner = checkChoreographyOnWorker;

/// The production [choreographyCheckRunner].
///
/// [verifyDance] never throws, but sending the dance to the worker or its
/// answer back can. That is the check's own failure, never the dance's, so
/// it reads as [CannotCheckReason.internalError] (ADR-008 §3.1: "Can't check
/// yet" is never a failure).
Future<Verification> checkChoreographyOnWorker(Dance dance) async {
  try {
    return await Isolate.run(() => verifyDance(dance));
  } catch (error, stack) {
    // Type only: the worker's error can quote the dance's own text.
    logCaughtErrorTypeOnly(
      error,
      stack,
      source: 'choreography_check.checkChoreographyOnWorker',
    );
    return const CannotCheckYet(CannotCheckReason.internalError);
  }
}

/// Runs the check on the calling isolate. For tests.
Future<Verification> checkChoreographyInline(Dance dance) async =>
    verifyDance(dance);

/// Whether the choreography check applies to [dance] at all: Rubric models
/// contra dances only (ADR-008 §3.5), so for any other form every dance would
/// read "Can't check yet", which says nothing about that dance.
bool choreographyCheckApplies(Dance dance) => dance.form == DanceForm.contra;

/// Whether [a] and [b] would get the same check, so a result for one stands
/// for the other: they agree on every field Rubric reads (form, formation,
/// progression, figures and provenance). The sheet's figure names need no
/// comparison: the chip reads them when the sheet opens.
///
/// Not [Dance.==]: the details screen hands over a new, equal dance whenever
/// anything it watches is written, and the editor builds a new draft, with a
/// new timestamp, every time any field changes, title and notes included.
/// Neither may start the check again.
bool sameChoreography(Dance a, Dance b) =>
    a.form == b.form &&
    a.formation == b.formation &&
    a.progression == b.progression &&
    a.figuresSource == b.figuresSource &&
    a.provenance == b.provenance;
