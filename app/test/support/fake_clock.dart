// A copy of this file lives in each of `app/test/support/` and
// `packages/compendium_core/test/support/`, identical but for the `test`
// import (core has no Flutter). `app/test/fake_clock_test.dart` fails when
// they differ.

import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// A [test] whose [body] runs on a fake clock, as [runOnFakeClock] runs it.
void testOnFakeClock(String description, Future<void> Function() body) =>
    test(description, () => runOnFakeClock(body));

/// How many timers [runOnFakeClock] lets its body make, or fire, at one
/// instant of fake time before it fails the test.
const fakeClockTimersPerInstant = 100000;

/// Longer than any test waits.
const _never = Duration(days: 36500);

/// Runs [body] on a fake clock and returns once [body]'s future completes.
///
/// Inside [body], timers fire in order of their due time on a fake clock
/// (`package:fake_async`) that moves only while [body] is waiting, a
/// millisecond at a time. So a test that waits out a debounce or a back-off
/// with `Future.delayed` sees the timer's effect whether the machine is fast
/// or loaded: when the wait ends, every timer due before its end has fired,
/// and the work each one started has run as far as it can without a timer
/// due at or after that end.
///
/// Only code that [body] runs is on the fake clock. A callback registered
/// outside it, such as a stream subscription made in a test's set-up, runs
/// on real timers: a check that something did not happen then passes before
/// the timer it means has fired. Make such subscriptions inside [body].
///
/// Fails rather than hangs when [body] waits on something no timer will
/// finish (real I/O, say, or a future nothing completes), when [body] is
/// still waiting after [limit] of fake time, and when it waits while more
/// than [fakeClockTimersPerInstant] timers are made or fire at one instant of
/// fake time, as a loop of zero-length waits for a condition that never holds
/// does. Code that makes timers without ever waiting still hangs, as it would
/// on real timers.
///
/// Whatever [body] starts must finish inside it: a test tear-down runs
/// outside the fake clock, where a timer [body] left behind never fires.
/// Cancelling such a timer from a tear-down is fine.
void runOnFakeClock(
  Future<void> Function() body, {
  Duration limit = const Duration(minutes: 5),
}) {
  fakeAsync((time) {
    var done = false;
    Object? error;
    StackTrace? trace;
    // Timers due at the instant they are made fire inside the same step of
    // the clock, so an endless run of them would keep that step from ever
    // returning, and the checks below from ever running. Past the count, a
    // new timer never fires: what waits on it stops, the step returns, and
    // the test fails below. Throwing instead would land in the code that made
    // the timer, which can catch it and go round again, or report it slowly.
    String? spinning;
    var instant = time.elapsed;
    var atInstant = 0;
    bool spin() {
      if (time.elapsed != instant) {
        instant = time.elapsed;
        atInstant = 0;
      }
      if (++atInstant <= fakeClockTimersPerInstant) return false;
      spinning ??=
          'the test made or fired more than $fakeClockTimersPerInstant '
          'timers at ${time.elapsed} of fake time without the clock moving: '
          'a loop of zero-length waits for something that never happens?';
      return true;
    }

    runZoned(
      () => body().then<void>(
        (_) => done = true,
        onError: (Object e, StackTrace s) {
          error = e;
          trace = s;
          done = true;
        },
      ),
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, callback) {
          if (spin()) return parent.createTimer(zone, _never, () {});
          return parent.createTimer(zone, duration, callback);
        },
        createPeriodicTimer: (self, parent, zone, period, callback) =>
            parent.createPeriodicTimer(zone, period, (timer) {
              if (spin()) {
                timer.cancel();
                return;
              }
              callback(timer);
            }),
      ),
    );
    time.flushMicrotasks();
    while (!done && spinning == null) {
      if (time.pendingTimers.isEmpty) {
        fail(
          'the test is waiting on something no timer will finish, so the '
          'fake clock cannot move it on (${time.elapsed} of fake time passed)',
        );
      }
      if (time.elapsed >= limit) {
        fail('the test was still waiting after $limit of fake time');
      }
      time.elapse(const Duration(milliseconds: 1));
    }
    if (spinning case final message?) fail(message);
    if (error case final e?) Error.throwWithStackTrace(e, trace!);
  });
}
