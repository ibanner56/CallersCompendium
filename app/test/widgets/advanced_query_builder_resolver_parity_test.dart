import 'package:compendium_app/src/widgets/advanced_query_builder.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Advanced panel and the saved-search resolver judge a stored figure
/// param by one rule (pre-release audit finding D3-09): a value the panel's
/// dropdown does not offer is one the resolver reports as needing attention,
/// and every value it offers resolves. Otherwise a saved search holding such a
/// value would give everything that uses it a filter that never matches.
void main() {
  final taxonomy = shippedTaxonomies.anyForm;
  final today = DateTime(2026, 11, 23);
  final context = SavedSearchContext(today: today, taxonomy: taxonomy);

  bool resolves(String moveId, String param, String value) {
    final state = CollectionPanelState();
    state.advanced.children.add(
      BuilderFigure(move: moveId, params: {param: value}),
    );
    final built = SavedSearchSpec.fromPanelState(state, today: today);
    expect(built.problem, isNull, reason: '$moveId.$param=$value');
    return resolveSavedSearch(built.value!, context) is ResolvedFilter;
  }

  test('over every move, alias and param of the shipped taxonomy', () {
    final ids = [...taxonomy.moves.keys, ...taxonomy.aliases.keys]..sort();
    final disagreements = <String>[];
    var offeredCount = 0;
    var withheldCount = 0;
    for (final moveId in ids) {
      final move = taxonomy.resolve(moveId);
      if (move == null) continue;
      for (final MapEntry(key: param, value: spec) in move.params.entries) {
        final listed = advancedFigureParamChoices(taxonomy, moveId, param);
        final offered = listed == null
            ? const <String>{}
            : figureParamSelectableChoices(listed).toSet();
        final candidates = {
          ...?figureParamChoices(spec),
          ParamVocab.unspecified,
        };
        for (final value in candidates) {
          final panel = offered.contains(value);
          panel ? offeredCount++ : withheldCount++;
          if (panel != resolves(moveId, param, value)) {
            disagreements.add(
              '$moveId.$param=$value: panel ${panel ? 'offers' : 'withholds'}'
              ' it, the resolver does not agree',
            );
          }
        }
      }
    }
    expect(disagreements, isEmpty);
    // Positive controls: the sweep saw both kinds, including the two the
    // audit found.
    expect(offeredCount, greaterThan(100));
    expect(withheldCount, greaterThan(10));
    expect(resolves('pass_through', 'passType', 'by'), isFalse);
    expect(resolves('forward_and_back', 'formation', 'longLines'), isFalse);
    expect(
      advancedFigureParamChoices(taxonomy, 'forward_and_back', 'formation'),
      isNot(contains('longLines')),
    );
    // A full contra corners stores no fraction (v41, #2847): neither side
    // offers a value no stored figure holds.
    expect(resolves('contra_corners', 'fraction', 'full'), isFalse);
    expect(advancedFigureParamChoices(taxonomy, 'contra_corners', 'fraction'), [
      'half',
    ]);
    // A param kept only beside a sibling is still searchable: a stored
    // `placeOf` destination holds `destinationOf`, and a double ECD figure
    // eight holds `crosses` and `casts`. Judging the value with no sibling
    // stated would withhold every one of them.
    expect(
      advancedFigureParamChoices(
        taxonomy,
        'ecd_turn_single',
        ecdDestinationOfParam,
      ),
      contains('ones'),
    );
    expect(
      resolves('ecd_turn_single', ecdDestinationOfParam, 'ones'),
      isTrue,
    );
    expect(
      advancedFigureParamChoices(
        taxonomy,
        ecdFigureEightMoveId,
        ecdFigureEightCrossesParam,
      ),
      contains('ones'),
    );
    expect(
      resolves(ecdFigureEightMoveId, ecdFigureEightCrossesParam, 'ones'),
      isTrue,
    );
    expect(
      resolves(ecdFigureEightMoveId, ecdFigureEightCastsParam, 'twos'),
      isTrue,
    );
  });
}
