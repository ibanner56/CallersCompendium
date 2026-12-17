// The row of active criteria's chips, read from the search state (#3087):
// one per selection the Filters count counts, each removing only itself.
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ValueKey;

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/search/active_criteria.dart';
import 'package:compendium_app/src/search/collection_data.dart';
import 'package:compendium_app/src/widgets/active_criteria_row.dart';

import '../support/test_repositories.dart';

final _l10n = AppLocalizationsEn();
const _panel = ValueKey('filters');

/// Every kind of selection the Filters panel makes, each once or twice.
FacetSelections _everything() {
  final f = FacetSelections()
    ..forms.add(DanceForm.contra)
    ..formations.addAll([FormationShape.becketCw, FormationShape.dupleImproper])
    ..progressions.add(Progression.single)
    ..statuses.add(DanceStatus.active)
    ..levels.addAll([DifficultyLevel.beginnerId, 'gone-level'])
    ..mixedLevel = false
    ..mixer = true
    ..minRating = 3
    ..callStatuses.add(true)
    ..authorIds.add('c1')
    ..untagged = true
    ..sourceIds.add('nowhere')
    ..meters.add('6/8')
    ..musicalKeys.add('G')
    ..setTempo(min: 100)
    ..choiceValues['diff'] = {'easy', 'hard'}
    ..booleanValues['flag'] = false
    ..textValues['notes'] = const TextFacetState(
      op: CustomFieldOp.contains,
      value: 'hall',
    )
    ..numberValues['len'] = const NumberFacetState(
      op: CustomFieldOp.between,
      lo: 32,
      hi: 64,
    )
    ..numberValues['bars'] = const NumberFacetState(
      op: CustomFieldOp.lt,
      lo: 5,
    );
  f
    ..setHistoryVenue(const VenueKey.record('v1'), label: 'Grange Hall')
    ..setHistoryMonths(3)
    ..setTag('t1', selected: true)
    ..setTag('t2', selected: true)
    ..addTune('Petronella');
  return f;
}

Future<CollectionData> _data() async {
  final repos = openTestRepositories();
  // ignore: unused_result
  await repos.tags.upsert(Tag(id: 't1', name: 'Workshop'));
  // ignore: unused_result
  await repos.tags.upsert(Tag(id: 't2', name: 'Easy'));
  for (final def in [
    CustomFieldDef(
      id: 'diff',
      key: 'difficulty',
      label: 'Difficulty',
      type: CustomFieldType.choice,
      choices: const ['easy', 'hard'],
    ),
    CustomFieldDef(
      id: 'flag',
      key: 'flag',
      label: 'Flagged',
      type: CustomFieldType.boolean,
    ),
    CustomFieldDef(
      id: 'notes',
      key: 'notes',
      label: 'Notes',
      type: CustomFieldType.text,
    ),
    CustomFieldDef(
      id: 'len',
      key: 'length',
      label: 'Length',
      type: CustomFieldType.number,
    ),
  ]) {
    await repos.customFieldDefs.upsert(def);
  }
  return CollectionData.load(repos);
}

List<SearchCriterion> _criteria(
  FacetSelections facets,
  CollectionData data, {
  void Function()? onChanged,
}) => activeFacetCriteria(
  l10n: _l10n,
  facets: facets,
  data: data,
  panel: _panel,
  formatDate: (d) => '${d.year}-${d.month}-${d.day}',
  deletedCustomFieldNames: const {'bars': 'Bars'},
  onChanged: onChanged ?? () {},
);

void main() {
  testWidgets('one chip for each selection the Filters button counts, named '
      'from the same labels', (tester) async {
    final data = await tester.runAsync(_data);
    final facets = _everything();
    final criteria = _criteria(facets, data!);
    expect(criteria, hasLength(facets.activeCount));
    expect({for (final c in criteria) c.id}, hasLength(criteria.length));
    final labels = [for (final c in criteria) c.label];
    expect(
      labels,
      containsAll([
        'Type: Contra',
        'Level: Not in your library',
        'Mixed level: No',
        'Mixer',
        'Minimum rating: ≥3★',
        'Calling history: Called',
        'At venue: Grange Hall',
        'Within: 3 months',
        'Untagged',
        'Tag: Workshop',
        'Tag: Easy',
        'Tune: Petronella',
        'Meter: 6/8',
        'Key: G',
        'Tempo: 100 BPM or faster',
        'Source: Not in your library',
        'Difficulty: easy',
        'Difficulty: hard',
        'Flagged: No',
        'Notes: contains hall',
        'Length: 32–64',
        'Bars: < 5',
      ]),
    );
    final spoken = {for (final c in criteria) c.label: c.spoken};
    expect(spoken['Minimum rating: ≥3★'], 'Minimum rating: at least 3 stars');
    expect(spoken['Length: 32–64'], 'Length: 32 to 64');
    expect(spoken['Bars: < 5'], 'Bars: less than 5');
    expect(spoken['Tag: Workshop'], 'Tag: Workshop');
  });

  testWidgets('each chip removes exactly its own selection', (tester) async {
    final data = await tester.runAsync(_data);
    final all = _criteria(_everything(), data!);
    for (final target in all) {
      final facets = _everything();
      var changed = 0;
      final criteria = _criteria(facets, data, onChanged: () => changed++);
      final before = facets.activeCount;
      criteria.firstWhere((c) => c.id == target.id).onRemove();
      expect(changed, 1, reason: target.id);
      // Removing the only Called / Not called leaves the venue and window
      // set but not applying, as the panel shows them, so their chips go
      // too; they come back with Called.
      final gone = target.id == 'call-status-called'
          ? {target.id, 'history-venue', 'history-within'}
          : {target.id};
      expect(facets.activeCount, before - gone.length, reason: target.id);
      expect(
        [for (final c in _criteria(facets, data)) c.id],
        [
          for (final c in all)
            if (!gone.contains(c.id)) c.id,
        ],
        reason: target.id,
      );
      if (gone.length > 1) {
        expect(facets.historyVenue, isNotNull);
        expect(facets.historyMonths, 3);
      }
    }
  });

  testWidgets('a history scope that does not apply is not a chip', (
    tester,
  ) async {
    final data = await tester.runAsync(_data);
    final facets = FacetSelections()
      ..setHistoryVenue(const VenueKey.record('v1'), label: 'Grange Hall')
      ..setHistoryMonths(3);
    expect(_criteria(facets, data!), isEmpty);
    facets.callStatuses.addAll([true, false]);
    expect(
      [for (final c in _criteria(facets, data)) c.id],
      ['call-status-called', 'call-status-not-called'],
    );
  });

  test('By phrase: one chip per move, match before exclude, each removing '
      'only its own move', () {
    final selections = ByPhraseSelections();
    selections.match['A1'] = ['balance', 'swing'];
    selections.exclude['B2'] = ['swing'];
    selections.match['C1'] = ['hey'];
    var changed = 0;
    List<SearchCriterion> read() => activeByPhraseCriteria(
      l10n: _l10n,
      selections: selections,
      sectionLabels: const ['A1', 'A2', 'B1', 'B2'],
      panel: _panel,
      moveName: (m) => m,
      onChanged: () => changed++,
    );
    expect(
      [for (final c in read()) c.label],
      [
        'Phrase 1: balance',
        'Phrase 1: swing',
        'Not in phrase 4: swing',
        'C1: hey',
      ],
    );
    read()[1].onRemove();
    expect(changed, 1);
    expect(selections.match['A1'], ['balance']);
    expect(selections.exclude['B2'], ['swing']);
    expect(
      [for (final c in read()) c.label],
      ['Phrase 1: balance', 'Not in phrase 4: swing', 'C1: hey'],
    );
  });
}
