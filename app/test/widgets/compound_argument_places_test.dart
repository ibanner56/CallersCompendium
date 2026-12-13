import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/widgets/compound_argument_editor.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_core/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/l10n_harness.dart';

/// A compound's places argument bound to a circle's places (taxonomy v39)
/// may be "not stated", as the circle's own field may.
void main() {
  // The template's own places: unstated where the move admits it, else a
  // count (a facing star's template cannot hold the sentinel).
  CompoundDefinition definition(String move, {Object places = 3}) =>
      CompoundDefinition(
        params: const [CompoundParam(key: 'n', kind: ParamKind.places)],
        figures: [
          testFigure(move: move, params: {'places': places}),
        ],
        bindings: const [
          CompoundSlotBinding(figureIndex: 0, slotKey: 'places', paramKey: 'n'),
        ],
      );

  Future<Object? Function()> pump(
    WidgetTester tester,
    CompoundDefinition def,
    Object? value,
  ) async {
    Object? reported;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: Center(
            child: CompoundArgumentEditor(
              keyPrefix: 'arg',
              definition: def,
              param: def.params.single,
              value: value,
              onChanged: (v) => reported = v,
              dialect: Dialect.canonical,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return () => reported;
  }

  String fieldText(WidgetTester tester) => tester
      .widget<TextField>(find.byKey(const ValueKey('arg-n')))
      .controller!
      .text;

  testWidgets('bound to a circle: an unstated argument shows empty, and can '
      'be emptied again', (tester) async {
    final def = definition('circle', places: ParamVocab.unspecified);
    expect(
      allowedValues(def, 'n', contraTaxonomy),
      contains(ParamVocab.unspecified),
    );
    var read = await pump(tester, def, ParamVocab.unspecified);
    expect(fieldText(tester), isEmpty, reason: 'not a made-up count');
    expect(find.byKey(const ValueKey('arg-n-choose')), findsNothing);

    read = await pump(tester, def, 3);
    await tester.enterText(find.byKey(const ValueKey('arg-n')), '');
    await tester.pump();
    expect(read(), ParamVocab.unspecified);
    expect(find.text('Enter a whole number from 1 to 10'), findsNothing);
  });

  testWidgets('bound to a facing star: emptying the field is still an error', (
    tester,
  ) async {
    final def = definition('facing_star');
    expect(
      allowedValues(def, 'n', contraTaxonomy),
      isNot(contains(ParamVocab.unspecified)),
    );
    final read = await pump(tester, def, 3);
    await tester.enterText(find.byKey(const ValueKey('arg-n')), '');
    await tester.pump();
    expect(read(), isNull);
    expect(find.text('Enter a whole number from 1 to 10'), findsOneWidget);
  });

  testWidgets('bound to a zig zag: the field stops at its 5 places', (
    tester,
  ) async {
    // Taxonomy v41 (#2705): `zig_zag.places` holds 1 to 5, and half a place
    // (#2919), so the field is the dropdown of ½ and 1 to 5.
    final def = definition('zig_zag', places: 2);
    await pump(tester, def, 2);
    await tester.tap(find.byKey(const ValueKey('arg-n')));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsWidgets);
    expect(find.text('6'), findsNothing);
    expect(find.text('7'), findsNothing);
  });

  testWidgets('bound to a veer: a half shows as ½ and can be picked (#2919)', (
    tester,
  ) async {
    final def = definition('zig_zag', places: halfPlaceValue);
    expect(allowedValues(def, 'n', contraTaxonomy), contains(halfPlaceValue));
    final read = await pump(tester, def, halfPlaceValue);
    final field = find.byKey(const ValueKey('arg-n'));
    expect(
      tester.widget<AppDropdownField<num?>>(field).initialValue,
      halfPlaceValue,
      reason: 'not a whole-number field showing 1',
    );
    expect(read(), isNull, reason: 'nothing written back on open');
    await tester.tap(field);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2').last);
    await tester.pumpAndSettle();
    expect(read(), 2);
  });

  testWidgets('bound to a cast: 0, a loop, can be entered (v41)', (
    tester,
  ) async {
    final def = definition('cast', places: 0);
    expect(allowedValues(def, 'n', contraTaxonomy), contains(0));
    final read = await pump(tester, def, 2);
    await tester.enterText(find.byKey(const ValueKey('arg-n')), '0');
    await tester.pumpAndSettle();
    expect(read(), 0);
  });

  testWidgets('bound to a circle too: the field stays whole counts', (
    tester,
  ) async {
    final def = CompoundDefinition(
      params: const [CompoundParam(key: 'n', kind: ParamKind.places)],
      figures: [
        testFigure(move: 'zig_zag', params: {'places': 2}),
        testFigure(move: 'circle', params: {'places': 2}),
      ],
      bindings: const [
        CompoundSlotBinding(figureIndex: 0, slotKey: 'places', paramKey: 'n'),
        CompoundSlotBinding(figureIndex: 1, slotKey: 'places', paramKey: 'n'),
      ],
    );
    expect(
      allowedValues(def, 'n', contraTaxonomy),
      isNot(contains(halfPlaceValue)),
    );
    await pump(tester, def, 2);
    expect(find.byType(AppDropdownField<num?>), findsNothing);
    expect(fieldText(tester), '2');
  });

  test('the summary reads "not stated", not the sentinel token', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(
      compoundArgumentsText(
        l10n,
        definition('circle', places: ParamVocab.unspecified),
        const {'n': ParamVocab.unspecified},
        Dialect.canonical,
      ),
      'not stated',
    );
  });
}
