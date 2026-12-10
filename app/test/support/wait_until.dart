import 'package:flutter_test/flutter_test.dart';

/// Waits in real time until [condition] holds, failing after [timeout].
///
/// For plain `test`s whose code under test does real asynchronous work (file
/// I/O, sockets, isolates) that the test cannot step through. Wait for the
/// condition the assertion needs, not for a fixed time: a fixed time is too
/// short on a loaded machine, and a check that something did *not* happen
/// passes after any wait that ended too early.
///
/// The timeout is not a measurement. It is far above what any machine needs,
/// only decides how long a failing test takes to say so, and is below the
/// test runner's own 30 s limit so this message is the one reported. Widget
/// tests use `pumpUntil` (`pump_until.dart`) instead, and a test whose code
/// waits only on timers should run on a fake clock (`fake_clock.dart`), where
/// a check that something did not happen can be made.
Future<void> waitUntil(
  bool Function() condition, {
  required String description,
  Duration timeout = const Duration(seconds: 20),
}) async {
  final waited = Stopwatch()..start();
  while (!condition()) {
    if (waited.elapsed >= timeout) {
      fail('Timed out after ${timeout.inSeconds}s waiting for $description.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
