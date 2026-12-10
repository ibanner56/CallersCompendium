import 'dart:isolate';

import 'package:compendium_core/compendium_core.dart';

/// Where a Dance Organiser file's events are built into programs, for the
/// review's events card ([summariseDanceOrganiserEvents]) and for the commit
/// (`DanceOrganiserImporter.runWork`): a worker isolate ([Isolate.run]),
/// since a file at [kDanceOrganiserMaxEvents] takes over a second to build
/// and would hold up the screen. The file itself is read on a worker too
/// (`readDanceOrganiserDatabaseInIsolate`).
///
/// A widget test runs under fake time, where a worker's reply never arrives,
/// so it sets this to [runDanceOrganiserWorkInline] and puts it back when
/// done; production never reassigns it.
DanceOrganiserWorkRunner danceOrganiserWorkRunner =
    runDanceOrganiserWorkOnWorker;

/// The production [danceOrganiserWorkRunner].
Future<T> runDanceOrganiserWorkOnWorker<T>(T Function() work) =>
    Isolate.run(work);

/// What a file's events become, as the review's events card counts them.
typedef DanceOrganiserEventsSummary = ({
  /// Programs the events become (at most [kDanceOrganiserMaxEvents]).
  int events,

  /// Of those, the ones dated before today: Performed.
  int performed,

  /// Venues the import would create; empty when [existingVenues] was null.
  List<Venue> newVenues,

  /// Ids of the existing venues the programs would link to.
  List<String> matchedVenueIds,
});

/// Builds [rows] into programs on [danceOrganiserWorkRunner] and counts them,
/// with no dance links, which do not change the counts. With
/// [existingVenues] (venue records on) it also plans the venues against
/// them ([planDanceOrganiserVenues]); null leaves venues as text.
///
/// Top-level, so the work it hands over holds only these arguments.
Future<DanceOrganiserEventsSummary> summariseDanceOrganiserEvents(
  List<Map<String, Object?>> rows, {
  required List<Venue>? existingVenues,
  required DateTime today,
  required String locale,
  required DateTime now,
}) => danceOrganiserWorkRunner(() {
  var n = 0;
  final built = buildDanceOrganiserPrograms(
    rows,
    danceIdByKey: const {},
    today: today,
    locale: locale,
    now: now,
    newId: () => 'preview-${n++}',
  );
  final performed = built.events
      .where((e) => e.program.status == ProgramStatus.performed)
      .length;
  if (existingVenues == null) {
    return (
      events: built.events.length,
      performed: performed,
      newVenues: const <Venue>[],
      matchedVenueIds: const <String>[],
    );
  }
  final plan = planDanceOrganiserVenues(built.events, existingVenues);
  return (
    events: built.events.length,
    performed: performed,
    newVenues: plan.toCreate,
    matchedVenueIds: plan.matchedIds.toList(),
  );
});
