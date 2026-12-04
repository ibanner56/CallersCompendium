import 'dart:io' show Platform;

import 'package:test/test.dart';

/// CI and preflight run this suite with `TZ=Pacific/Honolulu`
/// (`CORE_TEST_TZ` in `tools/ci/run_core_tests_with_coverage.py`), so a test
/// of a local-date default, such as the calendar feed's `toLocal`, can tell it
/// from the UTC date. An unknown zone, or a host with no time-zone database,
/// falls back to UTC without a word, and every such test would pass again
/// whatever the code does. This fails then.
///
/// Skipped when the suite runs without that `TZ` (by hand), and on Windows,
/// where Dart takes the zone from the system and ignores `TZ` even when
/// preflight sets it.
void main() {
  const zone = 'Pacific/Honolulu';
  final tz = Platform.environment['TZ'];

  test(
    'the suite runs ten hours behind UTC',
    () {
      final lateEvening = DateTime(2026, 7, 15, 23, 30);
      expect(lateEvening.timeZoneOffset, const Duration(hours: -10));
      expect(lateEvening.toUtc().day, 16);
    },
    skip: Platform.isWindows
        ? 'Dart ignores TZ on Windows'
        : tz == zone
        ? false
        : 'TZ is ${tz ?? 'unset'}, not $zone',
  );
}
