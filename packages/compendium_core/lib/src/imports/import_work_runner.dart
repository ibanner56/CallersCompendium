/// Where an import's heavy, pure work runs (#2807): building a large file's
/// programs takes seconds, so the app runs it on a short-lived worker isolate
/// while the core defaults to running it in place.
library;

/// Runs [work] and completes with its result, possibly on another isolate
/// (the app passes a short-lived worker, `Isolate.run`). Everything [work]
/// reaches must then be sendable to that isolate, and any id minter it calls
/// must not depend on state shared with this one.
typedef ImportWorkRunner = Future<T> Function<T>(T Function() work);

/// The default [ImportWorkRunner]: runs [work] here, at once.
Future<T> runImportWorkInline<T>(T Function() work) async => work();
