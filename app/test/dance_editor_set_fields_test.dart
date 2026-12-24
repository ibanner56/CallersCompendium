// The dance editor's More about the set panel (ADR-009): what an English
// dance's formation states beyond the Formation field.
import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/active_dialect_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/dance_editor_screen.dart';
import 'package:compendium_app/src/search/facet_labels.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/dance_editor_setup.dart';
import 'support/dropdown.dart';
import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);
final _tile = find.byKey(const ValueKey('set-fields-tile'));
final _summary = find.byKey(const ValueKey('set-fields-summary'));
final _order = find.byKey(const ValueKey('finishing-order-field'));

Finder _field(String key) => find.byKey(ValueKey(key));

Future<CompendiumRepositories> _pump(
  WidgetTester tester, {
  DanceForm form = DanceForm.ecd,
  Formation formation = const Formation(FormationShape.fourCoupleLongways),
  Size size = const Size(1200, 2600),
  double textScale = 1,
  Locale? locale,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final repos = openTestRepositories();
  await repos.dances.create(
    Dance(
      id: 'd1',
      title: 'A Test Dance',
      form: form,
      formation: formation,
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  final dialect = ValueNotifier<Dialect>(Dialect.larksRobins);
  addTearDown(dialect.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepositoriesScope(
          repositories: repos,
          child: ActiveDialectScope(notifier: dialect, child: child!),
        ),
      ),
      home: const DanceEditorScreen(danceId: 'd1'),
    ),
  );
  await tester.pumpAndSettle();
  return repos;
}

Future<void> _openPanel(WidgetTester tester) async {
  await openDanceEditorSetup(tester, phraseStructure: false);
  await tester.ensureVisible(_summary);
  await tester.pumpAndSettle();
  await tester.tap(_summary);
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(_field('save-dance'));
  await tester.pumpAndSettle();
}

T _valueOf<T>(WidgetTester tester, String key) =>
    tester.state<FormFieldState<T>>(_field(key)).value as T;

void main() {
  testWidgets('only an English dance shows it, folded to the formation in '
      'words', (tester) async {
    await _pump(tester);
    await openDanceEditorSetup(tester, phraseStructure: false);
    expect(tester.widget<Text>(_summary).data, 'Four-couple longways');
    expect(_field('set-size-field'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await _pump(
      tester,
      form: DanceForm.contra,
      formation: const Formation(FormationShape.longways),
    );
    await openDanceEditorSetup(tester, phraseStructure: false);
    expect(_field('formation-field'), findsOneWidget);
    expect(_tile, findsNothing);
  });

  testWidgets('each field is saved, and the summary and the Formation field '
      'follow', (tester) async {
    final repos = await _pump(tester);
    await _openPanel(tester);
    await pickDropdownEntry(tester, _field('set-size-field'), '8');
    expect(
      _valueOf<FormationShape>(tester, 'formation-field'),
      FormationShape.longways,
    );
    await pickDropdownEntry(tester, _field('minor-set-field'), '2');
    await pickDropdownEntry(tester, _field('becket-field'), 'Counterclockwise');
    for (final couple in [1, 3]) {
      await tester.tap(_field('improper-couple-$couple'));
      await tester.pumpAndSettle();
    }
    expect(
      tester.widget<FilterChip>(_field('improper-field')).selected,
      isTrue,
    );
    await tester.enterText(_order, '3142');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(_summary).data,
      'Longways, 8 couples, minor sets of 2, 1s and 3s improper, '
      'finishing 3142',
    );
    await _save(tester);

    final saved = (await repos.dances.getById('d1'))!.formation;
    expect(saved.detail, 'Becket CCW');
    expect(
      saved.ecdFields,
      EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.two,
        improperCouples: const [1, 3],
        becket: EcdBecket.counterclockwise,
        permutation: '3142',
      ),
    );
  });

  testWidgets('Becket typed in the detail shows in the panel', (tester) async {
    await _pump(tester, formation: const Formation(FormationShape.longways));
    await _openPanel(tester);
    await tester.enterText(_field('formation-detail-field'), 'Becket CCW');
    await tester.pumpAndSettle();
    expect(
      _valueOf<EcdBecket?>(tester, 'becket-field'),
      EcdBecket.counterclockwise,
    );
  });

  testWidgets('a set for as many as will does not offer "no minor sets", '
      'which would read as a duple minor (ADR-009 D8)', (tester) async {
    List<EcdMinorSet> offered() => [
      for (final entry
          in tester
              .widget<AppDropdownField<EcdMinorSet>>(_field('minor-set-field'))
              .entries)
        entry.value,
    ];
    await _pump(tester);
    await _openPanel(tester);
    expect(offered(), contains(EcdMinorSet.none));
    await pickDropdownEntry(
      tester,
      _field('set-size-field'),
      'As many as will',
    );
    expect(offered(), isNot(contains(EcdMinorSet.none)));
    expect(offered(), contains(EcdMinorSet.two));
  });

  testWidgets('says when no couple is named, and Save shows a bad finishing '
      'order in the folded panel', (tester) async {
    final repos = await _pump(
      tester,
      formation: const Formation(
        FormationShape.fourCoupleLongways,
        improper: true,
      ),
      size: const Size(390, 700),
    );
    await _openPanel(tester);
    expect(_field('improper-couples-not-stated'), findsOneWidget);
    await tester.ensureVisible(_order);
    await tester.enterText(_order, '3144');
    await tester.pumpAndSettle();
    await tester.ensureVisible(_summary);
    await tester.pumpAndSettle();
    await tester.tap(_summary);
    await tester.pumpAndSettle();
    expect(_order, findsNothing);

    await _save(tester);
    expect(_order.hitTestable(), findsOneWidget);
    expect(tester.state<FormFieldState<String>>(_order).hasError, isTrue);
    expect((await repos.dances.getById('d1'))!.formation.ecdFields, isNull);
  });

  testWidgets('says which couples a smaller set does not have, and still '
      'saves', (tester) async {
    final repos = await _pump(
      tester,
      formation: EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(6),
        unit: EcdSetUnit.couple,
        minorSet: EcdMinorSet.none,
        improperCouples: const [1, 5, 6],
        permutation: '21435',
      ).toFormation(),
    );
    await _openPanel(tester);
    expect(_field('improper-couples-beyond-set'), findsNothing);
    expect(_field('finishing-couples-beyond-set'), findsNothing);

    await tester.tap(_field('set-size-field'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4').last);
    await tester.pumpAndSettle();
    String noteAt(String key) => tester.widget<Text>(_field(key)).data!;
    expect(
      noteAt('improper-couples-beyond-set'),
      'Not in a set of 4: 5s and 6s.',
    );
    expect(noteAt('finishing-couples-beyond-set'), 'Not in a set of 4: 5s.');

    await _save(tester);
    final saved = (await repos.dances.getById('d1'))!.formation.ecdFields!;
    expect(saved.setSize, EcdSetSize.of(4));
    expect(saved.improperCouples, [1, 5, 6]);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('fits a 320 dp phone with 2x text in $locale', (tester) async {
      // Not the app bar, whose Save button overflows at this size in German
      // and Dutch whatever the page holds.
      final overflows = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('overflowed')) {
          if (!'$details'.contains('app_bar.dart')) overflows.add('$details');
        } else {
          previous?.call(details);
        }
      };
      try {
        await _pump(
          tester,
          size: const Size(320, 6000),
          textScale: 2,
          locale: locale,
          formation: EcdFormationFields(
            shape: EcdSetShape.longways,
            setSize: EcdSetSize.of(2),
            unit: EcdSetUnit.trio,
            minorSet: EcdMinorSet.three,
            improperCouples: const [1, 2, 3, 4, 10, 11, 12],
            permutation: '3142',
          ).toFormation(),
        );
        await _openPanel(tester);
      } finally {
        FlutterError.onError = previous;
      }
      expect(_field('set-size-field'), findsOneWidget);
      expect(overflows, isEmpty, reason: overflows.join('\n'));
    });
  }

  group('a formation in words', () {
    final en = lookupAppLocalizations(const Locale('en'));
    String label(EcdFormationFields fields, {String? detail}) =>
        formationLabel(en, fields.toFormation(detail: detail));

    test('one the shape says is worded as before', () {
      for (final shape in ecdFormationShapes) {
        for (final improper in [false, true]) {
          final formation = Formation(shape, improper: improper);
          final name = formationShapeLabel(en, shape);
          expect(
            formationLabel(en, formation),
            improper ? '$name, improper' : name,
          );
        }
      }
    });

    test('says what the shape leaves out', () {
      expect(
        label(
          EcdFormationFields(
            shape: EcdSetShape.circle,
            setSize: EcdSetSize.many,
            unit: EcdSetUnit.trio,
            minorSet: EcdMinorSet.two,
            sicilian: true,
          ),
        ),
        'Sicilian circle, trios',
      );
      expect(
        label(
          EcdFormationFields(
            shape: EcdSetShape.circle,
            setSize: EcdSetSize.of(6),
            unit: EcdSetUnit.person,
          ),
          detail: 'hands joined',
        ),
        'Circle, 6 dancers — hands joined',
      );
      expect(
        label(
          EcdFormationFields(
            shape: EcdSetShape.longways,
            setSize: EcdSetSize.of(4),
            unit: EcdSetUnit.couple,
            minorSet: EcdMinorSet.none,
            improperCouples: const [1, 2, 4],
          ),
        ),
        'Four-couple longways, 1s, 2s and 4s improper',
      );
      // Unstated couples read as the plain flag.
      expect(
        label(
          EcdFormationFields(
            shape: EcdSetShape.longways,
            setSize: EcdSetSize.of(8),
            unit: EcdSetUnit.couple,
            improperUnstated: true,
          ),
        ),
        'Longways, improper, 8 couples',
      );
    });

    test('only an English dance is worded by its fields', () {
      final formation = EcdFormationFields(
        shape: EcdSetShape.longways,
        setSize: EcdSetSize.of(8),
      ).toFormation();
      Dance dance(DanceForm form) => Dance(
        id: 'd1',
        title: 'A Test Dance',
        form: form,
        formation: formation,
        createdAt: _now,
        updatedAt: _now,
      );
      // An older build can change the type and leave the fields.
      final contra = dance(DanceForm.contra);
      expect(contra.formation.fieldsJson, isNotNull);
      expect(formationLabel(en, contra.shownFormation), 'Longways');
      expect(
        formationLabel(en, dance(DanceForm.ecd).shownFormation),
        'Longways, 8 couples',
      );
      final matrix = buildProgramMatrix([contra], taxonomy: contraTaxonomy);
      expect(matrix.rows.single.formation.fieldsJson, isNull);
    });

    test('fields that no longer agree with the shape are not worded', () {
      expect(
        formationLabel(
          en,
          Formation(
            FormationShape.square,
            fieldsJson: EcdFormationFields(
              shape: EcdSetShape.longways,
              setSize: EcdSetSize.of(8),
            ).encode(),
          ),
        ),
        'Square',
      );
    });
  });
}
