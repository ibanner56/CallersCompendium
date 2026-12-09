import 'package:compendium_core/src/dialect/wording_steps.dart';
import 'package:test/test.dart';

void main() {
  test('counts the steps taken while its body runs', () {
    addWordingSteps(7);
    expect(countWordingSteps(() => addWordingSteps(3)), 3);
    expect(
      countWordingSteps(() {
        addWordingSteps(2);
        countWordingSteps(() => addWordingSteps(5));
      }),
      7,
    );
  });

  test('throws once the tightest enclosing limit is passed, naming it', () {
    var reached = 0;
    expect(
      () => countWordingSteps(() {
        addWordingSteps(6);
        // The outer limit has 4 steps left, fewer than this one's 100.
        countWordingSteps(() {
          for (var i = 0; i < 10; i++) {
            addWordingSteps(1);
            reached++;
          }
        }, limit: 100);
      }, limit: 10),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('limit of 10 steps'),
        ),
      ),
    );
    expect(reached, 4);
    // Outside any limit, nothing throws.
    addWordingSteps(1000);
  });

  test('refuses an asynchronous body, whose later steps it would miss', () {
    expect(
      () => countWordingSteps(() async {
        await Future<void>.delayed(Duration.zero);
        addWordingSteps(1);
      }),
      throwsArgumentError,
    );
  });
}
