# ContraCompiler

A stateless, functional "compiler" for contra-dance choreography. It applies an
ordered sequence of parameterized **operations** (figures) to a **formation**
matrix and verifies the resulting state against a named **success criterion**
(e.g. a single progression of a Duple Improper dance).

- **Domain model:** [`docs/fundamentals.md`](docs/fundamentals.md)
- **Execution model / architecture:** [`docs/architecture.md`](docs/architecture.md)
- **Current implementation status:** [`docs/status.md`](docs/status.md)
- **Version history:** [`CHANGELOG.md`](CHANGELOG.md), compiled at release time
  from the `rubric` entries of [`changelog.d`](../../changelog.d/README.md)
  fragments

## Status

Early development. Scope is currently **duple** formations only; other formations
are stubbed for the future.

## Toolchain

Pure Dart (Flutter-free), matching the
[CallersCompendium](https://github.com/ibanner56/CallersCompendium) toolchain:

- Flutter and Dart pinned via [FVM](https://fvm.app) from the repository's `.fvmrc`
  (Flutter 3.50.2 / Dart 3.14.2 when last checked, 2026-12-22).
- Strict analyzer settings; `dart format` clean; `dart test` with coverage.

### Common commands

```sh
fvm dart pub get         # resolve dependencies
fvm dart analyze         # static analysis
fvm dart test            # run tests
fvm dart format .        # format
```

This package is a pure-Dart member of the CallersCompendium pub workspace,
alongside `compendium_core`.

## Checking a stored dance

`verifyDance(dance)` (in `lib/src/io/verification.dart`) takes a
`compendium_core` `Dance` and returns one of ADR-008 §3.1's five states:
`Works`, `WorksIfProgressionAssumed`, `DoesNotProgress`, `FigureDidNotFit` or
`CannotCheckYet`. Their figure indexes count the dance's top-level figures.
It never reports a result that rests on a guessed progression *(user-ruled
2026-12-13)*: a dance whose record marks none is run once with its last
figure marked, and reads `WorksIfProgressionAssumed` if that compiles, or
`CannotCheckYet` with `CannotCheckReason.progressionNotMarked` if that run
mismatches or a figure refuses. Only a deferred, unsupported, free-text or
similar reason still names itself.
It runs the same readings as the Caller's Box harness, except the two only an
import gets (the alternating reading, and the neighbours counted after the
opening progression of `docs/fundamentals.md` §10.18), carries no text (the
app words each state itself), and never throws. Rubric has its own `Dance`
type, so import one of the two packages with a prefix.

One call is pure and synchronous. Timed once over the Caller's Box mirror on
2026-12-09 (20,516 dances that import, one JIT run, not a benchmark): the
median call took microseconds, because most of those dances stop before
compiling (a free-text figure), and the 99th percentile took about 31 ms. A
screen should run it off the UI thread. The app's dance details and dance
editor do, on a worker isolate (`app/lib/src/data/choreography_check.dart`),
behind the experimental Check choreography switch (#1031).
