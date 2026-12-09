/// The work reading a move wording takes, counted so that a test can bound it
/// without a clock.
///
/// A step is a character the wording reader looks at, a character of the key
/// it builds to tell two readings of a condition apart, or a cell of the table
/// a "Did you mean …?" works out. Work done inside a library call the reader
/// does not count through [addWordingSteps], such as a regular expression's
/// own matching or a string being copied, is not counted.
///
/// Nothing in production reads the count. `compendium_core.dart` does not
/// export this file; tests reach [countWordingSteps] through
/// `package:compendium_core/testing.dart`.
library;

int _steps = 0;
int? _limit;

/// Counts [n] steps of reading a wording. Throws a [StateError] once the
/// limit of an enclosing [countWordingSteps] is passed, so the work stops
/// there instead of running on.
void addWordingSteps(int n) {
  _steps += n;
  final limit = _limit;
  if (limit != null && _steps > limit) {
    throw StateError('Reading the wording took more than its step limit');
  }
}

/// The steps reading wordings takes while [body] runs. With [limit], more
/// steps than that throw a [StateError] out of [body] as soon as they are
/// taken: a test that a reading stays within a bound fails at once, rather
/// than after work that grows too fast for the test to finish.
int countWordingSteps(void Function() body, {int? limit}) {
  final before = _steps;
  final outer = _limit;
  final mine = limit == null ? null : before + limit;
  _limit = mine == null || (outer != null && outer < mine) ? outer : mine;
  try {
    body();
  } finally {
    _limit = outer;
  }
  return _steps - before;
}
