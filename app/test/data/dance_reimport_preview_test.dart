import 'package:compendium_app/src/data/dance_reimport.dart';
import 'package:compendium_app/src/search/dance_detail_data.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the re-import preview shows the target\'s composed and interpreted '
      'years, never the incoming record\'s', () {
    final now = DateTime.utc(2026, 1, 1);
    final incoming = Dance(
      id: 'd1',
      title: 'Incoming',
      form: DanceForm.ecd,
      authorIds: const ['incoming-author'],
      interpreterIds: const ['incoming-interpreter'],
      composedOn: PartialDate(1651),
      interpretedOn: PartialDate(1916),
      createdAt: now,
      updatedAt: now,
    );

    final target = DanceDetailData(
      dance: incoming.copyWith(
        authorIds: const ['own'],
        interpreterIds: const ['own'],
        composedOn: PartialDate(1951, 3, 4),
        interpretedOn: PartialDate(1987),
      ),
      authorNames: const ['Own Author'],
      interpreterNames: const ['Own Interpreter'],
      tagNames: const [],
      customFields: const [],
      relatedDanceTitles: const {},
      sourcesById: const {},
      crossRefLinker: DanceTitleLinker.build(const [], excludeId: 'd1'),
    );
    final data = reimportPreviewData(incoming, target: target);
    final preview = data.dance;

    expect(preview.composedOn, PartialDate(1951, 3, 4));
    expect(preview.interpretedOn, PartialDate(1987));
    // Fields a re-import may take are still previewed.
    expect(preview.title, 'Incoming');
    expect(preview.form, DanceForm.ecd);
    // The credit names are the target's: a re-import keeps them.
    expect(data.authorNames, ['Own Author']);
    expect(data.interpreterNames, ['Own Interpreter']);
  });

  test('a target with no dates shows none, though the incoming record has '
      'them', () {
    final now = DateTime.utc(2026, 1, 1);
    final incoming = Dance(
      id: 'd1',
      title: 'Incoming',
      form: DanceForm.ecd,
      composedOn: PartialDate(1651),
      interpretedOn: PartialDate(1916),
      createdAt: now,
      updatedAt: now,
    );
    final target = DanceDetailData(
      dance: incoming.copyWith(clearComposedOn: true, clearInterpretedOn: true),
      authorNames: const [],
      interpreterNames: const [],
      tagNames: const [],
      customFields: const [],
      relatedDanceTitles: const {},
      sourcesById: const {},
      crossRefLinker: DanceTitleLinker.build(const [], excludeId: 'd1'),
    );
    final preview = reimportPreviewData(incoming, target: target).dance;
    expect(preview.composedOn, isNull);
    expect(preview.interpretedOn, isNull);
  });

  test('each date follows its own: a target with only one date shows only '
      'that one', () {
    final now = DateTime.utc(2026, 1, 1);
    final incoming = Dance(
      id: 'd1',
      title: 'Incoming',
      form: DanceForm.ecd,
      composedOn: PartialDate(1651),
      interpretedOn: PartialDate(1916),
      createdAt: now,
      updatedAt: now,
    );
    DanceDetailData targetWith({PartialDate? composed, PartialDate? interp}) =>
        DanceDetailData(
          dance: incoming.copyWith(
            composedOn: composed,
            clearComposedOn: composed == null,
            interpretedOn: interp,
            clearInterpretedOn: interp == null,
          ),
          authorNames: const [],
          interpreterNames: const [],
          tagNames: const [],
          customFields: const [],
          relatedDanceTitles: const {},
          sourcesById: const {},
          crossRefLinker: DanceTitleLinker.build(const [], excludeId: 'd1'),
        );

    final onlyComposed = reimportPreviewData(
      incoming,
      target: targetWith(composed: PartialDate(1951)),
    ).dance;
    expect(onlyComposed.composedOn, PartialDate(1951));
    expect(onlyComposed.interpretedOn, isNull);

    final onlyInterpreted = reimportPreviewData(
      incoming,
      target: targetWith(interp: PartialDate(1987)),
    ).dance;
    expect(onlyInterpreted.composedOn, isNull);
    expect(onlyInterpreted.interpretedOn, PartialDate(1987));
  });
}
