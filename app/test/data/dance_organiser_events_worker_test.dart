import 'dart:isolate';

import 'package:compendium_app/src/data/dance_organiser_events_worker.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// The review's events card is counted on a worker isolate (#2807); what
/// crosses to it must be sendable. Every value is synthetic, as every Dance
/// Organiser fixture must be.
/// Set by work run on [runDanceOrganiserWorkOnWorker]: a worker isolate has
/// its own copy, so this one stays false.
bool _touched = false;

void main() {
  test('the production runner runs the work on another isolate', () async {
    final name = await runDanceOrganiserWorkOnWorker(() {
      _touched = true;
      return Isolate.current.debugName;
    });
    expect(_touched, isFalse);
    expect(name, isNot(Isolate.current.debugName));
  });

  Map<String, Object?> event(int year, String venue) => {
    'EDate': DateTime.utc(year, 5, 1),
    'Event': 'Club Night',
    'Org': 'Example Club',
    'Venue': venue,
    'Town': 'Exampleton',
    'Programme': '·D|Alpha Reel|Longways duple|American',
  };

  final rows = [event(2001, 'Example Hall'), event(2099, 'Other Hall')];

  test('the summary is built on a worker isolate, venues included', () async {
    expect(danceOrganiserWorkRunner, same(runDanceOrganiserWorkOnWorker));
    final summary = await summariseDanceOrganiserEvents(
      rows,
      existingVenues: [
        Venue(id: 'mine', name: 'Example Hall', city: 'Exampleton'),
      ],
      today: DateTime.utc(2050),
      locale: 'en_GB',
      now: DateTime.utc(2050),
    );
    expect(summary.events, 2);
    expect(summary.performed, 1);
    expect(summary.matchedVenueIds, ['mine']);
    expect(summary.newVenues.map((v) => v.name), ['Other Hall']);
  });

  test('with venue records off, no venues are planned', () async {
    final summary = await summariseDanceOrganiserEvents(
      rows,
      existingVenues: null,
      today: DateTime.utc(2050),
      locale: 'en_GB',
      now: DateTime.utc(2050),
    );
    expect(summary.events, 2);
    expect(summary.newVenues, isEmpty);
    expect(summary.matchedVenueIds, isEmpty);
  });
}
