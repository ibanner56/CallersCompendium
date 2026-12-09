/// The work reading a move wording takes, counted so that a test can bound it
/// without a clock.
///
/// A step is a character one of the wording reader's scanning helpers looks
/// at as it skips spaces, matches a word, reads a word or a run of them, or
/// searches for where something closes; a pass of the loop that measures how
/// deep a template nests; a character of the keys it builds to tell two
/// readings of a condition apart; or a cell of the table a "Did you mean …?"
/// works out. Nothing else is counted: not the reader's other loops, and not
/// the work inside a library call, such as a regular expression's own
/// matching or a string or list being copied. A test that bounds the count
/// therefore catches a slowdown only in work done through these helpers.
///
/// Nothing in production reads the count. `compendium_core.dart` does not
/// export this file; tests reach [countWordingSteps] through
/// `package:compendium_core/testing.dart`.
library;

int _steps = 0;

/// The tightest limit of the [countWordingSteps] calls running: the count at
/// which it is passed, and the limit as given.
({int at, int given})? _limit;

/// Counts [n] steps of reading a wording. Throws a [StateError] once the
/// limit of an enclosing [countWordingSteps] is passed, so the work stops
/// there instead of running on.
void addWordingSteps(int n) {
  _steps += n;
  final limit = _limit;
  if (limit != null && _steps > limit.at) {
    throw StateError(
      'Reading the wording took more than its limit of ${limit.given} steps',
    );
  }
}

/// The steps reading wordings takes while [body] runs. With [limit], more
/// steps than that throw a [StateError] out of [body] as soon as they are
/// counted (each helper counts its scan once it has finished it): a test
/// that a reading stays within a bound fails at once, rather than after work
/// that grows too fast for the test to finish.
///
/// [body] must not be asynchronous: only the steps before its first `await`
/// would be counted, so an [ArgumentError] is thrown if it returns a
/// [Future].
int countWordingSteps(void Function() body, {int? limit}) {
  final before = _steps;
  final outer = _limit;
  final mine = limit == null ? null : (at: before + limit, given: limit);
  _limit = mine == null || (outer != null && outer.at < mine.at) ? outer : mine;
  try {
    // An async closure is a `void Function()` too; its type hides the Future
    // it returns.
    if ((body as Object? Function())() is Future<Object?>) {
      throw ArgumentError.value(
        body,
        'body',
        'is asynchronous; only the steps before its first await would count',
      );
    }
  } finally {
    _limit = outer;
  }
  return _steps - before;
}
