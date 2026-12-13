import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/src/imports/recognizer_guard.dart';
import 'package:compendium_core/src/imports/typed_figure_names.dart';
import 'package:test/test.dart';

/// #2998: the figure readers are parse-never-fails, and that guard used to
/// swallow an `Error` (a recognizer bug) as well as an `Exception` (a line it
/// cannot read), so a crash only made lines go custom. With assertions on an
/// `Error` now escapes every guard in the figure-reading path; with them off,
/// as in a release build, every guard still degrades.
///
/// A test cannot turn assertions off, so each site is run both ways with
/// [runWithRecognizerErrorsRethrown]. Each site's `Error` is raised through a
/// seam only that site's guard sits behind, so deleting one site's
/// `rethrowRecognizerError` call fails exactly its own test: the nested
/// guards (the dialect's `_walkForwardIntoFormation`, `forwardAndBackSide`)
/// are reached by a scrub that throws only on a later call, past the guard
/// inside `parseFigureLine`.

/// A scrub that reads like the real one until its [failAt]th call, then throws
/// [error] once. A reader's first guard is the one around its own scrub, so a
/// nested guard is only reached by a scrub that fails later.
String Function(String) _scrubFailingOn(int failAt, Object error) {
  var calls = 0;
  return (text) {
    calls++;
    if (calls == failAt) throw error;
    return scrubFigureText(text);
  };
}

/// A scrub that throws [error] once, the first time it is given exactly
/// [text] from inside [caller] (a function name found in the call stack), and
/// reads like the real one otherwise. [fired] says whether it did, so a test
/// cannot pass vacuously when a rename moves the call out of [caller].
class _ScrubFailingInside {
  _ScrubFailingInside(this.text, this.caller, this.error);
  final String text;
  final String caller;
  final Object error;
  bool fired = false;

  String call(String input) {
    if (!fired &&
        input.trim() == text &&
        StackTrace.current.toString().contains(caller)) {
      fired = true;
      throw error;
    }
    return scrubFigureText(input);
  }
}

/// A dialect that throws when anything reads from it.
class _ThrowingDialect implements Dialect {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('dialect broke');
}

void main() {
  group('rethrowRecognizerError', () {
    test('rethrows an Error by default under `dart test` (assertions on)', () {
      expect(
        () => rethrowRecognizerError(StateError('x'), StackTrace.current),
        throwsStateError,
      );
    });

    test('never rethrows an Exception, in either mode', () {
      for (final mode in [true, false]) {
        runWithRecognizerErrorsRethrown(
          rethrowErrors: mode,
          () => rethrowRecognizerError(
            const FormatException('x'),
            StackTrace.current,
          ),
        );
      }
    });

    test('rethrows nothing in release mode', () {
      runWithRecognizerErrorsRethrown(
        rethrowErrors: false,
        () => rethrowRecognizerError(RangeError('x'), StackTrace.current),
      );
    });

    test('the override is scoped to its body', () {
      runWithRecognizerErrorsRethrown(rethrowErrors: false, () {});
      expect(
        () => rethrowRecognizerError(StateError('x'), StackTrace.current),
        throwsStateError,
      );
    });
  });

  group('parseFigureLine', () {
    // Each case: how to make the reader throw an Error, and what a
    // release build makes of it.
    final cases = <String, Figure? Function()>{
      'a throwing scrub': () => parseFigureLine(
        'Neighbor swing',
        beats: 8,
        scrub: (_) => throw StateError('scrub failed'),
      ),
      'a throwing declineToCustom': () => parseFigureLine(
        'Neighbor swing',
        beats: 8,
        frontEnd: FigureFrontEnd(
          declineToCustom: (_) => throw StateError('decline failed'),
        ),
      ),
      'a throwing pre-recognizer': () => parseFigureLine(
        'Neighbor swing',
        beats: 8,
        frontEnd: FigureFrontEnd(
          preRecognizers: [(_) => throw RangeError('pre failed')],
        ),
      ),
    };

    cases.forEach((name, read) {
      test('$name fails loudly while assertions are on', () {
        expect(
          () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
          throwsA(
            isA<Error>().having((e) => '$e', 'message', contains('failed')),
          ),
        );
      });

      test('$name still imports as custom in a release build', () {
        final f = runWithRecognizerErrorsRethrown(read, rethrowErrors: false);
        expect(f, isNotNull);
        expect(f!.isCustom, isTrue);
        expect(f.customOrigin, CustomOrigin.importGap);
        expect(f.params['text'], 'Neighbor swing');
        expect(f.params['beats'], 8);
      });
    });

    test('an Exception from a recognizer degrades even with assertions on', () {
      final f = runWithRecognizerErrorsRethrown(
        rethrowErrors: true,
        () => parseFigureLine(
          'Neighbor swing',
          beats: 8,
          frontEnd: FigureFrontEnd(
            declineToCustom: (_) => throw const FormatException('cannot read'),
          ),
        ),
      );
      expect(f!.isCustom, isTrue);
      expect(f.params['beats'], 8);
    });

    test('a line that reads is unaffected', () {
      final f = runWithRecognizerErrorsRethrown(
        rethrowErrors: true,
        () => parseFigureLine('Neighbor swing', beats: 8),
      );
      expect(f!.move, 'swing');
    });
  });

  group('isContainerRefusal', () {
    test('is true for a real container refusal, and only that', () {
      Object? refusal;
      try {
        Figure.sequence(
          figures: [customFigure('only one', beats: 4)],
          beats: 4,
        );
      } catch (e) {
        refusal = e;
      }
      expect(refusal, isA<ArgumentError>());
      expect(isContainerRefusal(refusal!), isTrue);

      // A RangeError and an IndexError are ArgumentErrors, and are the bugs a
      // reader must not hide; neither is any other ArgumentError, or an Error.
      expect(isContainerRefusal(RangeError('x')), isFalse);
      expect(isContainerRefusal(IndexError.withLength(3, 2)), isFalse);
      expect(isContainerRefusal(ArgumentError('x')), isFalse);
      expect(isContainerRefusal(ArgumentError.value(1, 'beats', 'x')), isFalse);
      expect(isContainerRefusal(StateError('x')), isFalse);
      expect(isContainerRefusal(const FormatException('x')), isFalse);
    });
  });

  group('parseEcdFigureLine', () {
    test('a throwing scrub fails loudly, and degrades in release', () {
      Figure? read() => parseEcdFigureLine(
        'partners set',
        beats: 4,
        scrub: (_) => throw StateError('scrub failed'),
      );
      expect(
        () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
        throwsStateError,
      );
      final f = runWithRecognizerErrorsRethrown(read, rethrowErrors: false);
      expect(f!.isCustom, isTrue);
      expect(f.params['text'], 'partners set');
    });

    test('a scrub that fails on the bar-ranged rest hits the recognition '
        'guard, loudly and then quietly', () {
      // `1-4 partners set`: the first scrub call is on the whole line, the
      // second on the rest after the bar range, inside the recognition guard.
      Figure? read() => parseEcdFigureLine(
        '1-4 partners set',
        scrub: _scrubFailingOn(2, StateError('rest failed')),
      );
      expect(
        () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
        throwsStateError,
      );
      final f = runWithRecognizerErrorsRethrown(read, rethrowErrors: false);
      expect(f!.isCustom, isTrue);
    });

    test(
      'the containers\' own ArgumentError is a missed reading, not a bug',
      () {
        // `2s cast. As 1s lead up and set, 3s cast.` reads as a `meanwhile`, but
        // its first reading nests a container too deep: the container refuses
        // with an ArgumentError and the other reading is used. That refusal is
        // expected, so it stays quiet while assertions are on.
        final f = runWithRecognizerErrorsRethrown(
          rethrowErrors: true,
          () => parseEcdFigureLine('2s cast. As 1s lead up and set, 3s cast.'),
        );
        expect(f, isNotNull);
        expect(f!.move, meanwhileMove);
      },
    );
  });

  group('the Caller\'s Box dialect', () {
    // A bare walk forward then a wave clause: `_walkForwardIntoFormation`
    // parses the wave clause through `parseFigureLine`. The scrub fails the
    // first time it is handed that clause from inside the fold, so the guard
    // inside `parseFigureLine` and the dialect's own guard around the call both
    // see the Error; were the dialect's to swallow it, the ordinary per-clause
    // reading would read the clause with the scrub spent and the Error would be
    // lost.
    (_ScrubFailingInside, List<Figure> Function()) fold() {
      final scrub = _ScrubFailingInside(
        'form long wave in center',
        '_walkForwardIntoFormation',
        StateError('clause failed'),
      );
      return (
        scrub,
        () => parseFigureLines(
          'Women walk forward; form long wave in center',
          beats: 2,
          frontEnd: tcbFigureFrontEnd,
          scrub: scrub.call,
        ),
      );
    }

    test('an Error in the walk-forward fold fails loudly', () {
      final (scrub, read) = fold();
      expect(
        () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
        throwsStateError,
      );
      expect(scrub.fired, isTrue);
    });

    test('and in a release build the line still imports, as custom text', () {
      final (scrub, read) = fold();
      final figures = runWithRecognizerErrorsRethrown(
        read,
        rethrowErrors: false,
      );
      expect(scrub.fired, isTrue);
      // The fold's wave clause fell to custom, so the fold declined and the
      // line degrades as a release build always has: kept whole, as custom
      // text with its beats, nothing dropped.
      expect(figures, hasLength(1));
      expect(figures.single.isCustom, isTrue);
      expect(
        figures.single.params['text'],
        'role2s walk forward; form long wave in center',
      );
      expect(figures.single.params['beats'], 2);
    });

    for (final (name, call) in <(String, Object? Function())>[
      (
        'grandRightAndLeftFromPassList',
        () => grandRightAndLeftFromPassList(
          'Grand right and left (N1R;N2L)',
          beats: 16,
          progression: false,
          taxonomy: null,
          scrub: (_) => throw StateError('scrub failed'),
        ),
      ),
      (
        'weaveTheRingFromPassList',
        () => weaveTheRingFromPassList(
          'Weave the ring (N1R;N2L)',
          beats: 16,
          progression: false,
          taxonomy: null,
          scrub: (_) => throw StateError('scrub failed'),
        ),
      ),
    ]) {
      test('$name: a throwing scrub fails loudly, and declines in release', () {
        expect(
          () => runWithRecognizerErrorsRethrown(call, rethrowErrors: true),
          throwsStateError,
        );
        expect(
          runWithRecognizerErrorsRethrown(call, rethrowErrors: false),
          isNull,
        );
      });
    }
  });

  group('typed figure names', () {
    // A name the table does not hold falls to the dialect, which throws.
    test('figureFromTypedName', () {
      Figure? read() => figureFromTypedName(
        'zzz qqq',
        taxonomy: contraTaxonomy,
        dialect: _ThrowingDialect(),
      );
      expect(
        () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
        throwsStateError,
      );
      expect(
        runWithRecognizerErrorsRethrown(read, rethrowErrors: false),
        isNull,
      );
    });

    test('figureFromTypedDancerName', () {
      Figure? read() => figureFromTypedDancerName(
        'ones zzz qqq',
        taxonomy: contraTaxonomy,
        dialect: _ThrowingDialect(),
      );
      expect(
        () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
        throwsStateError,
      );
      expect(
        runWithRecognizerErrorsRethrown(read, rethrowErrors: false),
        isNull,
      );
    });
  });

  group('forwardAndBackSide', () {
    // `parseFigureLine` scrubs the side once; the side's own second scrub
    // (after the front-end misses) is the guard under test.
    test(
      'a scrub that fails on its second call fails loudly, then quietly',
      () {
        Figure? read() => forwardAndBackSide(
          'zzz qqq',
          taxonomy: null,
          scrub: _scrubFailingOn(2, StateError('second scrub failed')),
        );
        expect(
          () => runWithRecognizerErrorsRethrown(read, rethrowErrors: true),
          throwsStateError,
        );
        expect(
          runWithRecognizerErrorsRethrown(read, rethrowErrors: false),
          isNull,
        );
      },
    );
  });
}
