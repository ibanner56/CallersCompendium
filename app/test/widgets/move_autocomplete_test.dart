import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/editor/pending_move_text_controller.dart';
import 'package:compendium_app/src/widgets/move_autocomplete.dart';
import 'package:compendium_app/src/widgets/responsive_autocomplete.dart';
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/screen_size.dart';

/// A dialect that renames the canonical `swing` move to "buzz", exercising the
/// editor's requirement that the move picker both displays and matches dialect
/// vocabulary (not just canonical taxonomy names).
final _buzzDialect = Dialect(name: 'Custom', moves: const {'swing': 'buzz'});

Future<void> _pump(
  WidgetTester tester, {
  Dialect? dialect,
  ValueChanged<MoveOption>? onSelected,
  ValueChanged<String>? onCustomSubmitted,
  bool Function(String text)? submitsAsText,
  bool Function(String text)? readsAsLine,
  List<MoveOption> compoundOptions = const [],
  bool includeModifier = false,
  bool includeAliases = true,
  bool commitOnBlur = false,
  String initialText = '',
  Taxonomy? taxonomy,
  DanceForm? borrowingFor,
  FigureCounterparts? counterparts,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: MoveAutocomplete(
          taxonomy: taxonomy ?? contraTaxonomy,
          dialect: dialect,
          initialText: initialText,
          fieldKey: 'move',
          onSelected: onSelected ?? (_) {},
          onCustomSubmitted: onCustomSubmitted,
          commitOnBlur: commitOnBlur,
          submitsAsText: submitsAsText,
          readsAsLine: readsAsLine,
          compoundOptions: compoundOptions,
          includeModifier: includeModifier,
          includeAliases: includeAliases,
          borrowingFor: borrowingFor,
          counterparts: counterparts,
        ),
      ),
    ),
  );
}

void main() {
  group('moves of several dance forms (ADR-006)', () {
    testWidgets('an ECD dance offers its own circle, not contra\'s', (
      tester,
    ) async {
      await _pump(tester, taxonomy: shippedTaxonomies.forForm(DanceForm.ecd));
      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'circle',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-option-ecd_circle')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('move-option-circle')), findsNothing);
    });

    testWidgets('an ECD dance offers only its own form\'s figures', (
      tester,
    ) async {
      // ADR-006 §12.2, S1: contra's swing has no ECD counterpart, so an ECD
      // dance is not offered it at all, alone or among others.
      await _pump(
        tester,
        taxonomy: shippedTaxonomies.forForm(DanceForm.ecd),
        includeAliases: true,
      );
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'swing');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-option-swing')), findsNothing);
      for (final id in contraTaxonomy.moves.keys) {
        expect(
          find.byKey(ValueKey('move-option-$id')),
          findsNothing,
          reason: 'contra\'s $id offered in an ECD dance',
        );
      }
      // Positive control: the same field does offer ECD's own turn.
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'turn');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-option-ecd_hand_turn')),
        findsOneWidget,
      );
    });

    testWidgets('a contra dance offers only contra\'s figures', (tester) async {
      await _pump(
        tester,
        taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
      );
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'turn');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-option-ecd_hand_turn')),
        findsNothing,
      );
    });

    testWidgets('a search over every dance offers both, the other form named', (
      tester,
    ) async {
      await _pump(tester, taxonomy: shippedTaxonomies.anyForm);
      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'circle',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-option-circle')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('move-option-ecd_circle')),
        findsOneWidget,
      );
      expect(find.text('circle · English (ECD)'), findsOneWidget);
    });

    testWidgets(
      'a listed alias of each form is offered, the other form named',
      (tester) async {
        // Contra's and ECD's "hand cast" (ADR-006 §9.4) are both listed as
        // moves; a search over every dance tells them apart as it does moves.
        for (final includeAliases in [true, false]) {
          await _pump(
            tester,
            taxonomy: shippedTaxonomies.anyForm,
            includeAliases: includeAliases,
          );
          await tester.enterText(
            find.byKey(const ValueKey('move-input')),
            'hand cast',
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('move-option-hand_cast')),
            findsOneWidget,
            reason: 'includeAliases: $includeAliases',
          );
          expect(
            find.byKey(const ValueKey('move-option-ecd_hand_cast')),
            findsOneWidget,
            reason: 'includeAliases: $includeAliases',
          );
          expect(find.text('hand cast · English (ECD)'), findsOneWidget);
        }
      },
    );
  });

  group('figures borrowed from another form (ADR-010 §4.3)', () {
    Finder box() => find.byKey(const ValueKey('move-input'));
    Finder option(String id) => find.byKey(ValueKey('move-option-$id'));

    /// The ids offered, in order.
    List<String> offered(WidgetTester tester) => [
      for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
        if (tile.key case ValueKey<String>(
          :final value,
        ) when value.startsWith('move-option-'))
          value.substring('move-option-'.length),
    ];

    Future<void> pumpDance(
      WidgetTester tester,
      DanceForm form, {
      ValueChanged<MoveOption>? onSelected,
      List<MoveOption> compoundOptions = const [],
      bool borrowing = true,
      FigureCounterparts? counterparts,
    }) => _pump(
      tester,
      taxonomy: shippedTaxonomies.forForm(form),
      borrowingFor: borrowing ? form : null,
      onSelected: onSelected,
      compoundOptions: compoundOptions,
      counterparts: counterparts,
    );

    testWidgets('"turn" in a contra dance lists contra\'s figures and no '
        'English ones', (tester) async {
      // Positive control: English turns that are borrowable in a contra
      // dance, which only the rule keeps out.
      expect(
        shippedCounterparts.isLabelledBorrowing(
          'ecd_turn_single',
          DanceForm.contra,
        ),
        isTrue,
      );
      await pumpDance(tester, DanceForm.contra);
      await tester.enterText(box(), 'turn');
      await tester.pumpAndSettle();
      final ids = offered(tester);
      expect(ids, contains('two_hand_turn'));
      expect(ids.where((id) => id.startsWith('ecd_')), isEmpty);
    });

    testWidgets('"siding" and "turn single" in a contra dance list '
        'English\'s, labelled with the form', (tester) async {
      await pumpDance(tester, DanceForm.contra);
      await tester.enterText(box(), 'siding');
      await tester.pumpAndSettle();
      expect(offered(tester), ['ecd_siding']);
      expect(find.text('siding · English (ECD)'), findsOneWidget);

      await tester.enterText(box(), 'turn single');
      await tester.pumpAndSettle();
      expect(offered(tester).first, 'ecd_turn_single');
      expect(find.text('turn single · English (ECD)'), findsOneWidget);
    });

    testWidgets('without borrowing, a contra dance offers no English '
        'figure', (tester) async {
      await pumpDance(tester, DanceForm.contra, borrowing: false);
      await tester.enterText(box(), 'siding');
      await tester.pumpAndSettle();
      expect(offered(tester), isEmpty);
    });

    testWidgets('a shadowed figure is never offered', (tester) async {
      // Named exactly, each would be offered were it not shadowed: contra's
      // circle and mad robin stand for ECD's in a contra dance.
      for (final (id, name) in [
        ('ecd_circle', 'circle'),
        ('ecd_mad_robin', 'mad robin'),
      ]) {
        expect(
          shippedCounterparts.isShadowed(id, DanceForm.contra),
          isTrue,
          reason: id,
        );
        await pumpDance(tester, DanceForm.contra);
        await tester.enterText(box(), name);
        await tester.pumpAndSettle();
        expect(offered(tester), isNotEmpty, reason: name);
        expect(option(id), findsNothing, reason: name);
      }
    });

    testWidgets("contra's pass by, an alias, is not offered in an English "
        "dance, as ECD's pass through stands for its figure", (tester) async {
      expect(shippedCounterparts.isShadowed('pass_by', DanceForm.ecd), isTrue);
      // Control: a contra dance offers it.
      await pumpDance(tester, DanceForm.contra);
      await tester.enterText(box(), 'pass by');
      await tester.pumpAndSettle();
      expect(offered(tester), contains('pass_by'));
      // Cleared, so the same text typed again reads afresh.
      await tester.enterText(box(), '');
      await tester.pumpAndSettle();

      await pumpDance(tester, DanceForm.ecd);
      await tester.enterText(box(), 'pass by');
      await tester.pumpAndSettle();
      expect(offered(tester), isNot(contains('pass_by')));
    });

    testWidgets("square's pass by is not offered in an English dance, as "
        "ECD's pass through stands for it (the maintainer, 14 December 2026)", (
      tester,
    ) async {
      expect(
        shippedCounterparts.isShadowed('sq_pass_by', DanceForm.ecd),
        isTrue,
      );
      // Control: a square dance offers it, as its own.
      await pumpDance(tester, DanceForm.square);
      await tester.enterText(box(), 'pass by');
      await tester.pumpAndSettle();
      expect(offered(tester), contains('sq_pass_by'));
      await tester.enterText(box(), '');
      await tester.pumpAndSettle();

      await pumpDance(tester, DanceForm.ecd);
      await tester.enterText(box(), 'pass by');
      await tester.pumpAndSettle();
      expect(offered(tester), isNot(contains('sq_pass_by')));
    });

    testWidgets('an English dance offers a contra figure when nothing '
        'English matches', (tester) async {
      await pumpDance(tester, DanceForm.ecd);
      await tester.enterText(box(), 'give and take');
      await tester.pumpAndSettle();
      expect(offered(tester), ['give_and_take']);
      expect(find.text('give & take · Contra'), findsOneWidget);
    });

    testWidgets('one named exactly follows every figure of the dance\'s '
        'own, and Enter takes the dance\'s own', (tester) async {
      final picked = <MoveOption>[];
      await pumpDance(tester, DanceForm.contra, onSelected: picked.add);
      await tester.enterText(box(), 'cross');
      await tester.pumpAndSettle();
      final ids = offered(tester);
      expect(ids.last, 'ecd_cross');
      expect(ids.first, 'cross_trails');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(picked.last.id, 'cross_trails');
    });

    testWidgets('Enter takes the borrowed figure when it is all there is', (
      tester,
    ) async {
      final picked = <MoveOption>[];
      await pumpDance(tester, DanceForm.contra, onSelected: picked.add);
      await tester.enterText(box(), 'siding');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(picked.last.id, 'ecd_siding');
    });

    testWidgets('a user\'s own figure that matches keeps other forms\' out, '
        'unless one is named exactly', (tester) async {
      const mine = MoveOption(
        id: 'u1',
        displayName: 'siding swirl',
        kind: MoveOptionKind.userFigure,
      );
      await pumpDance(tester, DanceForm.contra, compoundOptions: [mine]);
      await tester.enterText(box(), 'sidin');
      await tester.pumpAndSettle();
      expect(offered(tester), ['userFigure:u1']);

      await tester.enterText(box(), 'siding');
      await tester.pumpAndSettle();
      expect(offered(tester), ['userFigure:u1', 'ecd_siding']);
    });

    testWidgets('as shipped, a contra or English dance is offered the square '
        'calls it has no counterpart for, and a square dance contra\'s and '
        'English figures (ADR-010 §9, the flip)', (tester) async {
      List<String> all(String text) => [
        for (final o
            in tester
                .widget<ResponsiveAutocomplete<MoveOption>>(
                  find.byType(ResponsiveAutocomplete<MoveOption>),
                )
                .optionsBuilder(TextEditingValue(text: text)))
          o.id,
      ];
      // Control: every form borrows; the grand square has no counterpart in
      // contra or English dances, the square promenade has one in each.
      expect(shippedCounterparts.borrowingForms, DanceForm.values.toSet());
      for (final form in [DanceForm.contra, DanceForm.ecd]) {
        expect(
          shippedCounterparts.isShadowed('sq_grand_square', form),
          isFalse,
          reason: '$form',
        );
        expect(
          shippedCounterparts.isShadowed('sq_promenade', form),
          isTrue,
          reason: '$form',
        );
        await pumpDance(tester, form);
        await tester.enterText(box(), 'grand square');
        await tester.pumpAndSettle();
        expect(offered(tester), contains('sq_grand_square'), reason: '$form');
        expect(find.text('grand square · Square'), findsOneWidget);
        // "sq_" is in no contra or English figure's name, ID or keywords, so
        // every borrowable square call is found by its ID, and a shadowed
        // one is not among them.
        final squareCalls = all('sq_');
        expect(squareCalls, contains('sq_grand_square'), reason: '$form');
        expect(squareCalls, isNot(contains('sq_promenade')), reason: '$form');
        // Without borrowing, none is offered.
        await pumpDance(tester, form, borrowing: false);
        expect(
          all('sq_').where((id) => id.startsWith('sq_')),
          isEmpty,
          reason: '$form',
        );
      }
      // A square dance: contra's figures, then English ones, that squares
      // have nothing like.
      expect(
        shippedCounterparts.isShadowed('california_twirl', DanceForm.square),
        isFalse,
      );
      expect(
        shippedCounterparts.isShadowed('ecd_siding', DanceForm.square),
        isFalse,
      );
      expect(shippedCounterparts.isShadowed('swing', DanceForm.square), isTrue);
      await pumpDance(tester, DanceForm.square);
      await tester.enterText(box(), 'California twirl');
      await tester.pumpAndSettle();
      expect(offered(tester), contains('california_twirl'));
      expect(find.text('California twirl · Contra'), findsOneWidget);
      await tester.enterText(box(), 'siding');
      await tester.pumpAndSettle();
      expect(offered(tester), contains('ecd_siding'));
      expect(all('swing'), isNot(contains('swing')));
    });

    testWidgets('a shorthand of the user\'s own beats another form\'s '
        'figure of that name, on Enter and on leaving the box', (tester) async {
      for (final word in ['cross', 'siding']) {
        final picked = <MoveOption>[];
        final sent = <String>[];
        await _pump(
          tester,
          taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
          borrowingFor: DanceForm.contra,
          onSelected: picked.add,
          onCustomSubmitted: sent.add,
          submitsAsText: (text) => text == word,
        );
        await tester.enterText(box(), word);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(picked, isEmpty, reason: word);
        expect(sent, [word], reason: word);

        // Leaving the box instead.
        picked.clear();
        sent.clear();
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  MoveAutocomplete(
                    key: ValueKey('blur-$word'),
                    taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
                    borrowingFor: DanceForm.contra,
                    initialText: '',
                    fieldKey: 'move',
                    commitOnBlur: true,
                    onSelected: picked.add,
                    onCustomSubmitted: sent.add,
                    submitsAsText: (text) => text == word,
                  ),
                  const TextField(key: ValueKey('elsewhere')),
                ],
              ),
            ),
          ),
        );
        await tester.enterText(box(), word);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('elsewhere')));
        await tester.pumpAndSettle();
        expect(picked, isEmpty, reason: 'leaving $word');
        expect(sent, [word], reason: 'leaving $word');
      }
      // Positive control: without the shorthand, each is offered.
      await pumpDance(tester, DanceForm.contra);
      await tester.enterText(box(), 'cross');
      await tester.pumpAndSettle();
      expect(offered(tester), contains('ecd_cross'));
    });

    testWidgets('one named exactly keeps the last of the eight places', (
      tester,
    ) async {
      final mine = [
        for (var i = 1; i <= 9; i++)
          MoveOption(
            id: 'u$i',
            displayName: 'siding swirl $i',
            kind: MoveOptionKind.userFigure,
          ),
      ];
      await pumpDance(tester, DanceForm.contra, compoundOptions: mine);
      // Every option offered, not only those the list has room to build.
      final autocomplete = tester.widget<ResponsiveAutocomplete<MoveOption>>(
        find.byType(ResponsiveAutocomplete<MoveOption>),
      );
      final ids = [
        for (final o in autocomplete.optionsBuilder(
          const TextEditingValue(text: 'siding'),
        ))
          o.isUsers ? 'userFigure:${o.id}' : o.id,
      ];
      expect(ids, hasLength(8));
      expect(ids.take(7), everyElement(startsWith('userFigure:')));
      expect(ids.last, 'ecd_siding');
    });

    group('with squares borrowing (#2903)', () {
      // Every form borrows as shipped since the flip (ADR-010 §9); these
      // counterparts name all three forms outright, so these tests hold
      // whatever the shipped set.
      final withSquares = FigureCounterparts(
        borrowingForms: DanceForm.values.toSet(),
      );

      List<String> all(WidgetTester tester, String text) => [
        for (final o
            in tester
                .widget<ResponsiveAutocomplete<MoveOption>>(
                  find.byType(ResponsiveAutocomplete<MoveOption>),
                )
                .optionsBuilder(TextEditingValue(text: text)))
          o.isUsers ? 'userFigure:${o.id}' : o.id,
      ];

      testWidgets('borrowed figures are grouped by lender, in the lending '
          'order', (tester) async {
        // Contra's long lines, an alias listed as a move, follows its
        // target, the forward and back, which square's forward and back
        // shadows (#2903, decision 3). The one contra alias listed as a move
        // that a square dance is still offered, hand cast, came beside no
        // English move for any text tried (`cast`, `ca`, `hand cast`). So the
        // square calls here leave out their forward and back, and the
        // alias is offered, as is English's forward and back.
        final square = Taxonomy(
          version: squareTaxonomy.version,
          form: DanceForm.square,
          moves: [
            for (final m in squareTaxonomy.moves.values)
              if (m.id != 'sq_forward_and_back') m,
          ],
          aliases: squareTaxonomy.aliases.values.toList(),
        );
        final registry = TaxonomyRegistry(
          base: contraTaxonomy,
          forms: [ecdTaxonomy, square],
        );
        final noSquareForwardAndBack = FigureCounterparts(
          registry: registry,
          borrowingForms: DanceForm.values.toSet(),
        );
        expect(withSquares.isShadowed('long_lines', DanceForm.square), isTrue);
        // Control: a square dance's lenders are contra, then English. `line`
        // names none of them exactly and finds none of the square's own,
        // and it finds a contra move, a contra alias listed as a move, and
        // an English move, so grouping by lender (contra's moves and
        // aliases, then English's) differs from the taxonomy's own order
        // (every move, then every alias).
        expect(noSquareForwardAndBack.lendingFormsOf(DanceForm.square), [
          DanceForm.contra,
          DanceForm.ecd,
        ]);
        final taxonomy = noSquareForwardAndBack.figureTaxonomy(
          DanceForm.square,
        );
        expect(taxonomy.moves, contains('form_short_waves'));
        expect(taxonomy.aliases['long_lines']?.listedAsMove, isTrue);
        expect(taxonomy.moves, contains('ecd_bend_line'));
        await _pump(
          tester,
          taxonomy: registry.forForm(DanceForm.square),
          borrowingFor: DanceForm.square,
          counterparts: noSquareForwardAndBack,
        );
        expect(all(tester, 'line'), [
          'form_short_waves',
          'long_lines',
          'ecd_forward_and_back',
          'ecd_bend_line',
        ]);
      });

      testWidgets("a later lender's figure is left out when an earlier "
          "lender's figure found is its counterpart", (tester) async {
        // Control: in a contra dance English lends before squares, and
        // ECD's lead, not shadowed in a contra dance, is the namesake of
        // the square's lead, which is not shadowed either.
        expect(withSquares.lendingFormsOf(DanceForm.contra), [
          DanceForm.ecd,
          DanceForm.square,
        ]);
        expect(withSquares.isShadowed('ecd_lead', DanceForm.contra), isFalse);
        expect(withSquares.isShadowed('sq_lead', DanceForm.contra), isFalse);
        expect(withSquares.counterpartsOf('sq_lead', DanceForm.ecd), {
          'ecd_lead',
        });
        await pumpDance(tester, DanceForm.contra, counterparts: withSquares);
        expect(all(tester, 'lead'), ['ecd_lead']);
        // Judged against what the text finds: with ECD's lead not found,
        // the square's is offered.
        expect(all(tester, 'sq_'), contains('sq_lead'));
      });

      testWidgets("a later lender's figure named exactly keeps the last of "
          "the eight places, ahead of an earlier lender's", (tester) async {
        // A dialect that names contra's give and take `siding`, which finds
        // it, though only its own name names it exactly (the borrowed
        // label is its form's); ECD's siding, of the later lender, is named
        // exactly. Control: neither is shadowed in a square dance, and they
        // are not each other's counterparts, so both are offered, contra's
        // first by lender.
        final dialect = Dialect(
          name: 'Custom',
          moves: const {'give_and_take': 'siding'},
        );
        expect(
          withSquares.isShadowed('give_and_take', DanceForm.square),
          isFalse,
        );
        expect(withSquares.isShadowed('ecd_siding', DanceForm.square), isFalse);
        expect(
          withSquares.counterpartsOf('ecd_siding', DanceForm.contra),
          isNot(contains('give_and_take')),
        );
        Future<void> pump(List<MoveOption> mine) => _pump(
          tester,
          taxonomy: shippedTaxonomies.forForm(DanceForm.square),
          borrowingFor: DanceForm.square,
          dialect: dialect,
          compoundOptions: mine,
          counterparts: withSquares,
        );
        await pump(const []);
        expect(all(tester, 'siding'), ['ecd_siding', 'give_and_take']);

        await pump([
          for (var i = 1; i <= 9; i++)
            MoveOption(
              id: 'u$i',
              displayName: 'siding swirl $i',
              kind: MoveOptionKind.userFigure,
            ),
        ]);
        final ids = all(tester, 'siding');
        expect(ids, hasLength(8));
        expect(ids.take(7), everyElement(startsWith('userFigure:')));
        expect(ids.last, 'ecd_siding');
      });
    });

    testWidgets('leaving the box on a borrowed figure\'s exact name '
        'chooses it', (tester) async {
      final picked = <MoveOption>[];
      var current = '';
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  MoveAutocomplete(
                    taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
                    borrowingFor: DanceForm.contra,
                    initialText: current,
                    fieldKey: 'move',
                    commitOnBlur: true,
                    onSelected: (o) {
                      picked.add(o);
                      // As a row shows its move: by name, without the label.
                      setState(() => current = 'siding');
                    },
                  ),
                  const TextField(key: ValueKey('elsewhere')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.enterText(box(), 'Siding ');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elsewhere')));
      await tester.pumpAndSettle();
      expect([for (final o in picked) o.id], ['ecd_siding']);
      expect(tester.widget<TextField>(box()).controller!.text, 'siding');
    });
  });

  testWidgets(
    'leaving the box on a borrowed figure\'s exact name, '
    'when the dance\'s own figures are offered too, borrows nothing; Enter does',
    (tester) async {
      final picked = <MoveOption>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                MoveAutocomplete(
                  taxonomy: shippedTaxonomies.forForm(DanceForm.contra),
                  borrowingFor: DanceForm.contra,
                  initialText: '',
                  fieldKey: 'move',
                  commitOnBlur: true,
                  onSelected: picked.add,
                ),
                const TextField(key: ValueKey('elsewhere')),
              ],
            ),
          ),
        ),
      );
      final box = find.byKey(const ValueKey('move-input'));
      await tester.enterText(box, 'cross');
      await tester.pumpAndSettle();
      // Positive control: English's cross is offered, after contra's own.
      expect(
        find.byKey(const ValueKey('move-option-ecd_cross')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('move-option-cross_trails')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('elsewhere')));
      await tester.pumpAndSettle();
      expect(picked, isEmpty);

      // Enter is less careful (ADR-010 §4.3): it takes what was typed.
      await tester.enterText(box, 'cross');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect([for (final o in picked) o.id], ['ecd_cross']);
    },
  );

  testWidgets('matches and displays a dialect move substitution', (
    tester,
  ) async {
    await _pump(tester, dialect: _buzzDialect);
    // Typing the dialect term surfaces the underlying move as "buzz".
    await tester.enterText(find.byKey(const ValueKey('move-input')), 'buzz');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-option-swing')), findsOneWidget);
    expect(find.text('buzz'), findsWidgets);
    expect(find.text('swing'), findsNothing);
  });

  testWidgets('shows canonical names under the canonical dialect', (
    tester,
  ) async {
    await _pump(tester, dialect: Dialect.canonical);
    await tester.enterText(find.byKey(const ValueKey('move-input')), 'swing');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('move-option-swing')), findsOneWidget);
    expect(find.text('swing'), findsWidgets);
    // The dialect term isn't shown when the active dialect is canonical.
    expect(find.text('buzz'), findsNothing);
  });

  group('indistinguishable aliases', () {
    testWidgets('offers a single "pull by" for the move and its v34 aliases', (
      tester,
    ) async {
      await _pump(tester);
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'pull');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('move-option-pull_by')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('move-option-pull_by_dancers')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('move-option-pull_by_direction')),
        findsNothing,
      );
      expect(find.text('pull by'), findsOneWidget);
    });

    testWidgets('submitting "pull by" still selects the canonical move', (
      tester,
    ) async {
      MoveOption? picked;
      await _pump(tester, onSelected: (o) => picked = o);
      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'pull by',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(picked?.id, 'pull_by');
    });

    testWidgets('still offers an alias whose label differs from its move', (
      tester,
    ) async {
      await _pump(tester);
      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'seesaw',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('move-option-see_saw')), findsOneWidget);
    });

    testWidgets('without aliases still offers long lines, listed as a move', (
      tester,
    ) async {
      await _pump(tester, includeAliases: false);
      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'long lines',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-option-long_lines')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'seesaw',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('move-option-see_saw')), findsNothing);
    });

    testWidgets('with aliases offers long lines once', (tester) async {
      await _pump(tester);
      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'long lines',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('move-option-long_lines')),
        findsOneWidget,
      );
    });

    testWidgets('never hides a move that shares a dialect term with another', (
      tester,
    ) async {
      final dialect = Dialect(
        name: 'Custom',
        moves: const {'swing': 'buzz', 'balance': 'buzz'},
      );
      await _pump(tester, dialect: dialect);
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'buzz');
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('move-option-swing')), findsOneWidget);
      expect(find.byKey(const ValueKey('move-option-balance')), findsOneWidget);
    });
  });

  testWidgets('offers a structural modifier option when enabled', (
    tester,
  ) async {
    MoveOption? picked;
    await _pump(
      tester,
      includeModifier: true,
      onSelected: (option) => picked = option,
    );

    await tester.enterText(
      find.byKey(const ValueKey('move-input')),
      'modifier',
    );
    await tester.pumpAndSettle();

    final option = find.byKey(const ValueKey('move-option-modifier'));
    expect(option, findsOneWidget);
    await tester.tap(option);
    await tester.pumpAndSettle();

    expect(picked?.id, modifierMove);
    expect(picked?.kind, MoveOptionKind.modifier);
  });

  group('narrow layout (issue #716)', () {
    testWidgets('tapping the field opens a sheet and picking an option above a '
        'simulated keyboard still selects the move', (tester) async {
      MoveOption? picked;
      await setScreenSize(tester, const Size(360, 720));
      await _pump(tester, onSelected: (o) => picked = o);

      await tester.tap(
        find.byKey(const ValueKey('move-input')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);

      // Simulate a software keyboard inset, as issue #716 describes.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('move-input')), 'swing');
      await tester.pumpAndSettle();

      final optionFinder = find.byKey(const ValueKey('move-option-swing'));
      expect(optionFinder, findsOneWidget);
      // The option sits above the simulated keyboard inset, not hidden
      // underneath it.
      final optionRect = tester.getRect(optionFinder);
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(optionRect.bottom, lessThanOrEqualTo(screenHeight - 300));

      await tester.tap(optionFinder);
      await tester.pumpAndSettle();

      expect(picked?.id, 'swing');
      // The sheet closes after the pick.
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('free-text submission of an unmatched move still fires '
        'onCustomSubmitted from inside the sheet', (tester) async {
      String? custom;
      await setScreenSize(tester, const Size(360, 720));
      await _pump(tester, onCustomSubmitted: (v) => custom = v);

      await tester.tap(
        find.byKey(const ValueKey('move-input')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('move-input')),
        'a brand new move',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(custom, 'a brand new move');
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  // October behaviour audit, AUTH-8, and ADR-015: Enter used to take the first
  // option whose name merely contained the text.
  group('Enter chooses', () {
    Future<(MoveOption?, String?)> submit(
      WidgetTester tester,
      String text, {
      bool Function(String text)? submitsAsText,
      bool Function(String text)? readsAsLine,
      List<MoveOption> compoundOptions = const [],
    }) async {
      MoveOption? picked;
      String? custom;
      await _pump(
        tester,
        onSelected: (o) => picked = o,
        onCustomSubmitted: (v) => custom = v,
        submitsAsText: submitsAsText,
        readsAsLine: readsAsLine,
        compoundOptions: compoundOptions,
      );
      await tester.enterText(find.byKey(const ValueKey('move-input')), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      return (picked, custom);
    }

    testWidgets('the move named exactly, not the first containing it', (
      tester,
    ) async {
      final (picked, custom) = await submit(tester, 'star');
      expect(picked?.id, 'star');
      expect(custom, isNull);
    });

    testWidgets('the app\'s move over your figure that contains its name', (
      tester,
    ) async {
      final (picked, _) = await submit(
        tester,
        'Hey',
        compoundOptions: const [
          MoveOption(
            id: 'twist',
            displayName: 'Hey with a twist',
            kind: MoveOptionKind.compound,
          ),
        ],
      );
      expect(picked?.id, 'hey');
    });

    testWidgets('your figure when you name it exactly', (tester) async {
      final (picked, _) = await submit(
        tester,
        'hey with a twist',
        compoundOptions: const [
          MoveOption(
            id: 'twist',
            displayName: 'Hey with a twist',
            kind: MoveOptionKind.compound,
          ),
        ],
      );
      expect(picked?.id, 'twist');
    });

    testWidgets('your figure by its other name, though the text reads as a '
        'line', (tester) async {
      final (picked, custom) = await submit(
        tester,
        'Gypsy',
        readsAsLine: (_) => true,
        compoundOptions: const [
          MoveOption(
            id: 'mine',
            displayName: 'Trade & partner swing',
            kind: MoveOptionKind.compound,
            searchTerms: ['gypsy'],
          ),
        ],
      );
      expect(picked?.id, 'mine');
      expect(custom, isNull);
    });

    testWidgets('a move by its other name, unless the text reads as a line', (
      tester,
    ) async {
      final (move, noLine) = await submit(tester, 'Ocean wave');
      expect(move?.id, 'pass_the_ocean');
      expect(noLine, isNull);

      final (noMove, line) = await submit(
        tester,
        'cast off',
        readsAsLine: (_) => true,
      );
      expect(noMove, isNull);
      expect(line, 'cast off');
    });

    testWidgets('a shorthand as typed, not the move containing it', (
      tester,
    ) async {
      final (picked, custom) = await submit(
        tester,
        'rl',
        submitsAsText: (text) => text == 'rl',
      );
      expect(picked, isNull);
      expect(custom, 'rl');
    });

    // Its editor warns that typing the token will insert the shorthand's figures
    // instead of the move (#1827).
    testWidgets('a shorthand over the move with the same name, which is still '
        'offered', (tester) async {
      final (picked, custom) = await submit(
        tester,
        'swing',
        submitsAsText: (text) => text == 'swing',
      );
      expect(picked, isNull);
      expect(custom, 'swing');

      MoveOption? tapped;
      await _pump(
        tester,
        onSelected: (o) => tapped = o,
        onCustomSubmitted: (_) {},
        submitsAsText: (text) => text == 'swing',
      );
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'swing');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-option-swing')));
      expect(tapped?.id, 'swing');
    });

    // ADR-015: text the app does not recognize is not made the nearest figure.
    testWidgets('no option for part of a name, its start included', (
      tester,
    ) async {
      const compoundOptions = [
        MoveOption(
          id: 'mine',
          displayName: 'Partner swing & circle',
          kind: MoveOptionKind.compound,
        ),
      ];
      for (final text in [
        'sw',
        'petro',
        'gnat',
        'left',
        'men',
        'N swing',
        'partner swing',
      ]) {
        final (picked, custom) = await submit(
          tester,
          text,
          compoundOptions: compoundOptions,
        );
        expect(picked, isNull, reason: text);
        expect(custom, text);
      }
    });

    testWidgets('nothing for it in a figure\'s box that keeps no text either', (
      tester,
    ) async {
      final picked = <String>[];
      await _pump(
        tester,
        onSelected: (o) => picked.add(o.id),
        commitOnBlur: true,
      );
      for (final text in ['N swing', 'swing']) {
        await tester.enterText(find.byKey(const ValueKey('move-input')), text);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }
      expect(picked, ['swing']);
    });

    testWidgets('nothing for the text the box already held', (tester) async {
      final picked = <String>[];
      String? custom;
      await _pump(
        tester,
        initialText: 'buzz',
        onSelected: (o) => picked.add(o.id),
        onCustomSubmitted: (v) => custom = v,
      );
      await tester.showKeyboard(find.byKey(const ValueKey('move-input')));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(picked, isEmpty);
      expect(custom, isNull);
    });

    testWidgets('the first option in a picker, which only chooses a move', (
      tester,
    ) async {
      MoveOption? picked;
      await _pump(tester, onSelected: (o) => picked = o);
      await tester.enterText(find.byKey(const ValueKey('move-input')), 'gnat');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(picked?.id, 'box_the_gnat');
    });

    group('with the arrow keys,', () {
      late List<String> picked;
      String? custom;

      Future<void> type(WidgetTester tester, List<Object> input) async {
        picked = [];
        custom = null;
        await _pump(
          tester,
          onSelected: (o) => picked.add(o.id),
          onCustomSubmitted: (v) => custom = v,
        );
        for (final step in input) {
          if (step is LogicalKeyboardKey) {
            await tester.sendKeyEvent(step);
          } else {
            await tester.enterText(
              find.byKey(const ValueKey('move-input')),
              step as String,
            );
          }
          await tester.pumpAndSettle();
        }
      }

      Future<void> enter(WidgetTester tester) async {
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }

      List<String> marked(WidgetTester tester) => [
        for (final box in tester.widgetList<DecoratedBox>(
          find.byType(DecoratedBox),
        ))
          if (box case DecoratedBox(
            decoration: BoxDecoration(border: Border()),
            child: ListTile(title: Text(:final data?)),
          ))
            data,
      ];

      testWidgets(
        'the option they are on, which is marked and announced: first '
        'the first',
        (tester) async {
          await type(tester, ['sw']);
          expect(marked(tester), isEmpty);

          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expect(marked(tester), ['swing']);
          expect(
            tester.takeAnnouncements().map((a) => a.message),
            contains('swing'),
          );

          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          expect(marked(tester), ['swat the flea']);

          await enter(tester);
          expect(picked, ['swat_the_flea']);
          expect(custom, isNull);
        },
      );

      testWidgets('the only option', (tester) async {
        await type(tester, ['gnat', LogicalKeyboardKey.arrowDown]);
        await enter(tester);
        expect(picked, ['box_the_gnat']);
        expect(custom, isNull);
      });

      testWidgets('none once more is typed', (tester) async {
        await type(tester, ['s', LogicalKeyboardKey.arrowDown, 'sw']);
        expect(marked(tester), isEmpty);
        await enter(tester);
        expect(picked, isEmpty);
        expect(custom, 'sw');
      });

      testWidgets('none once Esc closed the options, until they open them '
          'again', (tester) async {
        await type(tester, [
          'gnat',
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.escape,
        ]);
        await enter(tester);
        expect(picked, isEmpty);
        expect(custom, 'gnat');

        await type(tester, [
          'flea',
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.escape,
          LogicalKeyboardKey.arrowDown,
        ]);
        expect(marked(tester), ['swat the flea']);
        await enter(tester);
        expect(picked, ['swat_the_flea']);
      });

      testWidgets(
        'the last with Ctrl, or Cmd on a Mac, though the list has to '
        'scroll far to it at large text',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = 3;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await type(tester, ['a']);
          final modifier = defaultTargetPlatform == TargetPlatform.macOS
              ? LogicalKeyboardKey.meta
              : LogicalKeyboardKey.control;
          await tester.sendKeyDownEvent(modifier);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.sendKeyUpEvent(modifier);
          await tester.pumpAndSettle();

          final last = find.byType(ListTile).last;
          final name = tester.widget<ListTile>(last).title! as Text;
          expect(marked(tester), [name.data]);
          final list = tester.getRect(
            find.ancestor(
              of: last,
              matching: find.byType(SingleChildScrollView),
            ),
          );
          expect(tester.getRect(last).overlaps(list), isTrue);
          // It was out of sight until then.
          expect(
            find
                .byType(ListTile)
                .evaluate()
                .fold<double>(0, (sum, tile) => sum + tile.size!.height),
            greaterThan(list.height * 1.5),
          );
          await enter(tester);
          expect(find.text(name.data!), findsOneWidget);
          expect(picked, hasLength(1));
          expect(custom, isNull);
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.linux,
          TargetPlatform.macOS,
        }),
      );

      testWidgets('none once the box was left', (tester) async {
        await type(tester, ['gnat', LogicalKeyboardKey.arrowDown]);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pumpAndSettle();
        await tester.showKeyboard(find.byKey(const ValueKey('move-input')));
        await tester.pumpAndSettle();
        expect(marked(tester), isEmpty);
        await enter(tester);
        expect(picked, isEmpty);
        expect(custom, 'gnat');
      });

      testWidgets('none when Shift makes them select text', (tester) async {
        await type(tester, ['N swing']);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        await enter(tester);
        expect(picked, isEmpty);
        expect(custom, 'N swing');
      });
    });
  });

  // A figure's editor closes with Esc, and the app goes back with it.
  testWidgets('what is around the box hears Esc only when no options show, and '
      'not one held down', (tester) async {
    final heard = <KeyEvent>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Focus(
            onKeyEvent: (_, event) {
              if (event is! KeyUpEvent) heard.add(event);
              return KeyEventResult.ignored;
            },
            child: MoveAutocomplete(
              taxonomy: contraTaxonomy,
              initialText: '',
              fieldKey: 'move',
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('move-input')), 'sw');
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    expect(heard, isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(heard, hasLength(1));
  });

  // October behaviour audit, AUTH-1, maintainer decision AUTH-1-move-blur =
  // (a): leaving a row's Move box without Enter applies an exact move name or
  // shorthand, as Enter would, and puts anything else back.
  group('leaving the box (AUTH-1)', () {
    /// A Move box over a row that holds [rowMove], with a second field to move
    /// focus to. The row takes what the box applies, as a figure row does, so
    /// the box is rebuilt with it.
    Future<
      ({
        List<MoveOption> picked,
        List<String> custom,
        PendingMoveTextController pending,
      })
    >
    pumpRow(
      WidgetTester tester, {
      String rowMove = 'balance',
      bool commitOnBlur = true,
      bool allowCustom = true,
      bool Function(String text)? submitsAsText,
    }) async {
      final picked = <MoveOption>[];
      final custom = <String>[];
      final pending = PendingMoveTextController();
      addTearDown(pending.dispose);
      var current = rowMove;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PendingMoveTextScope(
              controller: pending,
              child: StatefulBuilder(
                builder: (context, setState) => Column(
                  children: [
                    MoveAutocomplete(
                      taxonomy: contraTaxonomy,
                      initialText: current,
                      fieldKey: 'move',
                      commitOnBlur: commitOnBlur,
                      submitsAsText: submitsAsText,
                      onSelected: (o) {
                        picked.add(o);
                        setState(() => current = o.displayName);
                      },
                      onCustomSubmitted: allowCustom
                          ? (text) {
                              custom.add(text);
                              setState(() => current = text);
                            }
                          : null,
                    ),
                    const TextField(key: ValueKey('elsewhere')),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      return (picked: picked, custom: custom, pending: pending);
    }

    Finder box() => find.byKey(const ValueKey('move-input'));

    String boxText(WidgetTester tester) =>
        tester.widget<TextField>(box()).controller!.text;

    Future<void> typeThenLeave(WidgetTester tester, String text) async {
      await tester.enterText(box(), text);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elsewhere')));
      await tester.pumpAndSettle();
    }

    testWidgets('applies the move named exactly', (tester) async {
      final row = await pumpRow(tester);
      await typeThenLeave(tester, 'star');
      expect([for (final o in row.picked) o.id], ['star']);
      expect(boxText(tester), 'star');
    });

    testWidgets('puts back text that only part of a name matches', (
      tester,
    ) async {
      final row = await pumpRow(tester);
      await typeThenLeave(tester, 'sw');
      expect(row.picked, isEmpty);
      expect(row.custom, isEmpty);
      expect(boxText(tester), 'balance');
    });

    testWidgets('puts back text that matches nothing, rather than making a '
        'custom figure', (tester) async {
      final row = await pumpRow(tester);
      await typeThenLeave(tester, 'scoop them up');
      expect(row.custom, isEmpty);
      expect(boxText(tester), 'balance');
    });

    testWidgets('applies a shorthand', (tester) async {
      final row = await pumpRow(tester, submitsAsText: (t) => t == 'rl');
      await typeThenLeave(tester, 'rl');
      expect(row.picked, isEmpty);
      expect(row.custom, ['rl']);
    });

    testWidgets('does nothing when the box is not set to', (tester) async {
      final row = await pumpRow(tester, commitOnBlur: false);
      await typeThenLeave(tester, 'star');
      expect(row.picked, isEmpty);
      expect(boxText(tester), 'star');
    });

    testWidgets('after Enter, applies nothing a second time', (tester) async {
      final row = await pumpRow(tester);
      await tester.enterText(box(), 'star');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final afterEnter = row.picked.length;
      expect(row.picked.last.id, 'star');

      await tester.tap(find.byKey(const ValueKey('elsewhere')));
      await tester.pumpAndSettle();
      expect(row.picked, hasLength(afterEnter));
    });

    testWidgets('after Enter on a shorthand, applies it only once', (
      tester,
    ) async {
      final row = await pumpRow(tester, submitsAsText: (t) => t == 'rl');
      await tester.enterText(box(), 'rl');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elsewhere')));
      await tester.pumpAndSettle();
      expect(row.custom, ['rl']);
    });

    testWidgets('after Enter that applies nothing, leaving still puts the '
        'text back', (tester) async {
      final row = await pumpRow(tester, allowCustom: false);
      await tester.enterText(box(), 'zzz');
      await tester.pumpAndSettle();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(row.picked, isEmpty);
      expect(boxText(tester), 'balance');
    });

    testWidgets('settled by the scope while it keeps focus, it still tells '
        'the scope about what is typed next', (tester) async {
      final row = await pumpRow(tester);
      await tester.tap(box());
      await tester.enterText(box(), 'star');
      await tester.pumpAndSettle();
      row.pending.settle();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(box()).focusNode!.hasFocus, isTrue);

      await tester.enterText(box(), 'swing');
      await tester.pumpAndSettle();
      expect(row.pending.hasPendingText, isTrue);
      row.pending.settle();
      await tester.pumpAndSettle();
      expect([for (final o in row.picked) o.id], ['star', 'swing']);
    });

    testWidgets('a choice from the options wins over the exact name typed', (
      tester,
    ) async {
      final row = await pumpRow(tester);
      await tester.enterText(box(), 'star');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-option-star_through')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('elsewhere')));
      await tester.pumpAndSettle();
      expect([for (final o in row.picked) o.id], ['star_through']);
    });

    testWidgets('tells the scope while text would apply, and the scope can '
        'settle it', (tester) async {
      final row = await pumpRow(tester);
      await tester.tap(box());
      await tester.enterText(box(), 'sw');
      await tester.pumpAndSettle();
      expect(row.pending.hasPendingText, isFalse);
      await tester.enterText(box(), 'star');
      await tester.pumpAndSettle();
      expect(row.pending.hasPendingText, isTrue);

      row.pending.settle();
      await tester.pumpAndSettle();
      expect([for (final o in row.picked) o.id], ['star']);
      expect(row.pending.hasPendingText, isFalse);
    });

    group('on a phone', () {
      Future<void> openSheet(WidgetTester tester) async {
        await tester.tap(box(), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
      }

      Future<void> closeSheet(WidgetTester tester) async {
        // The barrier above the sheet, as a tap outside it.
        await tester.tapAt(const Offset(180, 20));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
      }

      testWidgets('opening the sheet changes nothing', (tester) async {
        await setScreenSize(tester, const Size(360, 720));
        final row = await pumpRow(tester);
        await openSheet(tester);
        await closeSheet(tester);
        expect(row.picked, isEmpty);
        expect(boxText(tester), 'balance');
      });

      testWidgets('closing the sheet applies the move named exactly', (
        tester,
      ) async {
        await setScreenSize(tester, const Size(360, 720));
        final row = await pumpRow(tester);
        await openSheet(tester);
        await tester.enterText(box(), 'star');
        await tester.pumpAndSettle();
        await closeSheet(tester);
        expect([for (final o in row.picked) o.id], ['star']);
      });

      testWidgets('closing the sheet drops text that only part of a name '
          'matches', (tester) async {
        await setScreenSize(tester, const Size(360, 720));
        final row = await pumpRow(tester);
        await openSheet(tester);
        await tester.enterText(box(), 'sw');
        await tester.pumpAndSettle();
        await closeSheet(tester);
        expect(row.picked, isEmpty);
        expect(boxText(tester), 'balance');
      });

      testWidgets('Enter in the sheet applies once', (tester) async {
        await setScreenSize(tester, const Size(360, 720));
        final row = await pumpRow(tester);
        await openSheet(tester);
        await tester.enterText(box(), 'star');
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsNothing);
        expect([for (final o in row.picked) o.id], ['star']);
      });
    });
  });
}
