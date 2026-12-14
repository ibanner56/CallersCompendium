import 'dart:async';

import 'package:meta/meta.dart';

/// What a figure-reading guard does with an `Error` it has caught (#2998).
///
/// The figure readers (`parseFigureLine`, `parseEcdFigureLine`, the Caller's
/// Box dialect, typed figure names) are parse-never-fails: any unexpected
/// throw while recognising a line degrades to an honest custom figure, so a bad
/// line never breaks an import (`docs/design/imports.md`). That guard cannot
/// tell a line it does not understand from a bug in a recognizer, and a bug
/// that throws an `Error` (`StateError`, `RangeError`, a failed cast, a stack
/// overflow) used to be swallowed the same way: every line it touched went
/// custom and no test failed unless it happened to assert that one line
/// structures.
///
/// So the guards call [rethrowRecognizerError] first. With assertions on
/// (`dart test`, `flutter test`, debug builds) an `Error` is rethrown and the
/// test fails. With them off (release builds) nothing changes: it falls back
/// to custom. An `Exception` is never rethrown in either mode, because a
/// recognizer may legitimately throw one for input it cannot read.
///
/// Call it as the first statement of a figure-reading `catch (e, st)` block.
void rethrowRecognizerError(Object error, StackTrace stackTrace) {
  if (error is! Error) return;
  final override = Zone.current[_rethrowKey];
  if (override is bool ? override : _assertionsEnabled) {
    Error.throwWithStackTrace(error, stackTrace);
  }
}

/// Whether this isolate runs with assertions on: true under `dart test` and in
/// debug builds, false in a release build, where asserts compile away.
final bool _assertionsEnabled = () {
  var on = false;
  assert(() {
    on = true;
    return true;
  }());
  return on;
}();

final Object _rethrowKey = Object();

/// Whether [error] is a container refusing a shape it does not hold:
/// [Figure.sequence], [Figure.meanwhile] and the rest throw an
/// [ArgumentError] named `figures` for too few or too many children, a
/// container nested in itself, or nesting too deep. A reader that builds a
/// container from a reading it has not yet checked treats that as a missed
/// reading and tries another, so it is not a recognizer bug and is not
/// rethrown (#2998).
///
/// Only that refusal: a [RangeError] (and so an out-of-range index error) is
/// an [ArgumentError] too, and is exactly the bug a reader must not hide, as
/// is any other [ArgumentError] a recognizer raises. The name is the model's own
/// (`Figure._validateContainer`); the test pins it to a real refusal, so a
/// rename fails it.
bool isContainerRefusal(Object error) =>
    error is ArgumentError && error is! RangeError && error.name == 'figures';

/// Runs [body] with the figure readers' `Error` handling set to [rethrowErrors]
/// instead of the build's default. A test cannot turn assertions off, so this
/// is how a test shows that a throwing recognizer still degrades to a custom
/// figure the way a release build does (`rethrowErrors: false`), or that it
/// fails loudly the way a test run does (`rethrowErrors: true`).
///
/// Zone-scoped, so it neither leaks into other tests nor needs restoring.
@visibleForTesting
R runWithRecognizerErrorsRethrown<R>(
  R Function() body, {
  required bool rethrowErrors,
}) => runZoned(body, zoneValues: {_rethrowKey: rethrowErrors});
