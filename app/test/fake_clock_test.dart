import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/fake_clock.dart';

Matcher _failsWith(String text) => throwsA(
  isA<TestFailure>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  test('a wait ends after the timers due before it, and their work', () {
    final events = <String>[];
    runOnFakeClock(() async {
      Timer(const Duration(milliseconds: 20), () async {
        events.add('debounce fired');
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        events.add('pass finished');
      });
      Timer(const Duration(seconds: 1), () => events.add('too late'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      events.add('wait ended');
    });
    expect(events, ['debounce fired', 'pass finished', 'wait ended']);
  });

  test('a test waiting on something no timer finishes fails, not hangs', () {
    expect(
      () => runOnFakeClock(() => Completer<void>().future),
      _failsWith('no timer will finish'),
    );
  });

  test('a test waiting in a loop of zero-length waits fails, not hangs', () {
    expect(
      () => runOnFakeClock(() async {
        while (true) {
          await Future<void>.delayed(Duration.zero);
        }
      }),
      _failsWith('without the clock moving'),
    );
  });

  test('a loop of zero-length timers in the code under test fails the test '
      'promptly, not inside that code', () {
    void poll() => Timer(Duration.zero, poll);
    expect(
      () => runOnFakeClock(() async {
        poll();
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }),
      _failsWith('without the clock moving'),
    );
  });

  test('a loop of zero-length waits that catches everything fails, '
      'not hangs', () {
    expect(
      () => runOnFakeClock(() async {
        while (true) {
          try {
            await Future<void>.delayed(Duration.zero);
          } on Object catch (_) {
            // Swallows whatever the wait throws, as a careless retry would.
          }
        }
      }),
      _failsWith('without the clock moving'),
    );
  });

  test('a zero-period timer firing forever fails the test, not hangs', () {
    expect(
      () => runOnFakeClock(() async {
        Timer.periodic(Duration.zero, (_) {});
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }),
      _failsWith('without the clock moving'),
    );
  });

  test('a test still waiting at the limit fails', () {
    expect(
      () => runOnFakeClock(
        () => Future<void>.delayed(const Duration(seconds: 1)),
        limit: const Duration(milliseconds: 50),
      ),
      _failsWith('still waiting after'),
    );
  });

  test("the test's own failure is the one reported", () {
    expect(
      () => runOnFakeClock(() async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        throw StateError('from the test');
      }),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', 'from the test'),
      ),
    );
  });

  test(
    "core's copy of the helper matches the app's but for its test import",
    () {
      // Run from app/, as `flutter test` runs.
      final app = File('test/support/fake_clock.dart').readAsStringSync();
      final core = File(
        '../packages/compendium_core/test/support/fake_clock.dart',
      ).readAsStringSync();
      expect(app, contains(_appImport));
      expect(core, contains(_coreImport));
      expect(
        core.replaceFirst(_coreImport, _appImport),
        app,
        reason: 'change both copies together',
      );
    },
  );
}

const _appImport = "import 'package:flutter_test/flutter_test.dart';";
const _coreImport = "import 'package:test/test.dart';";
