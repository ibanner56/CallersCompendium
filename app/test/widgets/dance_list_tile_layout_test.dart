// The scannable row of #3095: a title line, one line of plain details and one
// line of chips you act on. These tests measure the laid-out tile with the
// bundled fonts, because what they guard is geometry.

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/collection_tile_fields_scope.dart';
import 'package:compendium_app/src/models/dance_list_entry.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/color_schemes.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/dance_list_tile.dart';
import 'package:compendium_app/src/widgets/dance_row_chip_line.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/screen_size.dart';

final _at = DateTime.utc(2026, 1, 1);

/// The issue's stress fixture, as the Collection builds its entry.
DanceListEntry stressEntry({String id = 'stress', bool unreadable = false}) =>
    DanceListEntry(
      dance: Dance(
        id: id,
        title: 'Harbour Lights',
        form: DanceForm.contra,
        formation: const Formation(FormationShape.dupleImproper),
        status: DanceStatus.draft,
        difficultyLevelId: DifficultyLevel.intermediateId,
        mixedLevel: true,
        mixer: true,
        rating: 5,
        figuresSource: unreadable ? const UnreadableFigures('[{') : null,
        createdAt: _at,
        updatedAt: _at,
      ),
      authorNames: const ['Ann Author'],
      tagNames: const ['Workshop', 'Gentle', 'Waltz-friendly'],
      tags: const [
        (id: 't-workshop', name: 'Workshop', color: null),
        (id: 't-gentle', name: 'Gentle', color: null),
        (id: 't-waltz', name: 'Waltz-friendly', color: null),
      ],
      listCustomFields: const [(label: 'Tempo', value: '116')],
      callCounts: const DanceCallCounts(all: 12, performed: 12),
    );

Future<void> _pumpTile(
  WidgetTester tester,
  DanceListEntry entry, {
  double width = 1024,
  double textScale = 1,
  Set<CollectionTileField>? visibleFields,
  ThemeData? theme,
}) async {
  await loadBundledFonts(tester);
  await setScreenSize(tester, Size(width, 768));
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: ListView(
          children: [
            DanceListTile(
              entry: entry,
              onTap: () {},
              onTagTap: (_) {},
              visibleFields: visibleFields,
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _more(String id) => find.byKey(ValueKey('dance-row-more-$id'));
Finder _less(String id) => find.byKey(ValueKey('dance-row-less-$id'));

/// Every value the row offers for the stress fixture, and its field group.
const _values = <String, CollectionTileField>{
  'Ann Author': CollectionTileField.authors,
  '×12': CollectionTileField.calledCount,
  'Improper': CollectionTileField.formation,
  'Draft': CollectionTileField.status,
  'Intermediate': CollectionTileField.level,
  'Mixed level': CollectionTileField.level,
  'Mixer': CollectionTileField.level,
  'Rating: 5 of 5 stars': CollectionTileField.rating,
  'Workshop': CollectionTileField.tags,
  'Gentle': CollectionTileField.tags,
  'Waltz-friendly': CollectionTileField.tags,
  'Tempo: 116': CollectionTileField.customFields,
};

/// The values the row offers: on screen, or named by "+N more".
Set<String> _offered(WidgetTester tester, String id) {
  final offered = <String>{};
  final details = find.byKey(ValueKey('dance-row-details-$id'));
  if (details.evaluate().isNotEmpty) {
    offered.addAll(tester.widget<Text>(details).semanticsLabel!.split(', '));
  }
  for (final label in _values.keys) {
    final chip = find.ancestor(
      of: find.text(label),
      matching: find.byType(RawChip),
    );
    if (chip.evaluate().isNotEmpty) offered.add(label);
  }
  if (_more(id).evaluate().isNotEmpty) {
    final spoken = tester.getSemantics(_more(id)).label;
    final hidden = spoken.substring(spoken.indexOf(': ') + 2).split(', ');
    // ×N is named by its counted appearances.
    offered.addAll([
      for (final h in hidden) h == '12 counted appearances' ? '×12' : h,
    ]);
  }
  return offered;
}

void main() {
  testWidgets('the stress row is shorter than before in a 1024dp window', (
    tester,
  ) async {
    // A 1024dp window shows the Collection beside the open dance, in a list
    // pane CollectionShell.listPaneWidth (400dp) wide.
    await _pumpTile(tester, stressEntry(), width: 400);
    // 350dp on main 8a10a8f0a, measured with the bundled fonts: every
    // value a chip in one wrapping run.
    expect(tester.getSize(find.byType(DanceListTile)).height, lessThan(350));
  });

  testWidgets('the details you only read are one line of plain text', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry());
    final details = tester.widget<Text>(
      find.byKey(const ValueKey('dance-row-details-stress')),
    );
    // The rating's star is an icon (WidgetSpan, U+FFFC in plain text).
    expect(
      details.textSpan!.toPlainText(),
      'Ann Author · Improper · Intermediate · Mixed level · Mixer · \uFFFC5',
    );
    expect(
      details.semanticsLabel,
      'Ann Author, Improper, Intermediate, Mixed level, Mixer, '
      'Rating: 5 of 5 stars',
    );
    for (final label in ['Improper', 'Intermediate', 'Mixed level', 'Mixer']) {
      expect(
        find.ancestor(of: find.text(label), matching: find.byType(RawChip)),
        findsNothing,
        reason: '$label is read, not acted on: it is no chip',
      );
    }
  });

  testWidgets('the status and warning chips sit on the title line', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry(unreadable: true));
    final title = tester.getRect(find.text('Harbour Lights'));
    for (final label in ['Draft', "Can't be read"]) {
      final chip = tester.getRect(
        find.ancestor(of: find.text(label), matching: find.byType(Chip)),
      );
      expect(
        chip.top < title.bottom && chip.bottom > title.top,
        isTrue,
        reason: '$label chip $chip should share the title line $title',
      );
    }
  });

  testWidgets('at 1024dp the chips you act on share one line', (tester) async {
    await _pumpTile(tester, stressEntry());
    // RawChip: the tags are ActionChips (they filter), the others Chips.
    final tops = {
      for (final label in [
        '×12',
        'Workshop',
        'Gentle',
        'Waltz-friendly',
        'Tempo: 116',
      ])
        tester
            .getRect(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(RawChip),
              ),
            )
            .center
            .dy,
    };
    expect(tops, hasLength(1), reason: 'chip centres: $tops');
  });

  testWidgets('"+N more" names what it hides, and nothing is lost', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pumpTile(tester, stressEntry(), width: 400);
    expect(_more('stress'), findsOneWidget);
    final spoken = tester.getSemantics(_more('stress')).label;
    expect(spoken, startsWith('Show '));
    expect(spoken, contains(' more for Harbour Lights: '));
    // The folded chips are named, in order, and none of them is on screen.
    final hidden = spoken.substring(spoken.indexOf(': ') + 2).split(', ');
    expect(hidden.last, 'Tempo: 116');
    for (final name in hidden) {
      expect(find.text(name), findsNothing, reason: '$name is folded away');
    }
    expect(spoken, startsWith('Show ${hidden.length} more'));
    expect(_offered(tester, 'stress'), _values.keys.toSet());
    semantics.dispose();
  });

  testWidgets('"+N more" opens the line in place; Show less folds it back', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry(), width: 400);
    final folded = tester.getSize(find.byType(DanceListTile)).height;
    await tester.tap(_more('stress'));
    await tester.pumpAndSettle();
    for (final label in [
      '×12',
      ...const ['Workshop', 'Gentle', 'Waltz-friendly'],
      'Tempo: 116',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(_more('stress'), findsNothing);
    expect(_less('stress'), findsOneWidget);
    // Focus moves to the chip that replaced the one pressed.
    expect(
      Focus.of(tester.element(find.text('Show less'))).hasPrimaryFocus,
      isTrue,
    );
    expect(
      tester.getSize(find.byType(DanceListTile)).height,
      greaterThan(folded),
    );

    await tester.tap(_less('stress'));
    await tester.pumpAndSettle();
    expect(_more('stress'), findsOneWidget);
    expect(tester.getSize(find.byType(DanceListTile)).height, folded);
    expect(
      Focus.of(tester.element(find.textContaining('more'))).hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('an opened row stays open with its dance as the list reorders '
      'and filters', (tester) async {
    await loadBundledFonts(tester);
    await setScreenSize(tester, const Size(400, 900));
    final expansion = DanceRowExpansion();
    addTearDown(expansion.dispose);
    final order = ValueNotifier<List<String>>(['a', 'b']);
    addTearDown(order.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: order,
            // No keys on the rows: the list reuses them by position, as a
            // builder does when it re-sorts.
            builder: (context, ids, _) => ListView(
              children: [
                for (final id in ids)
                  DanceListTile(
                    entry: stressEntry(id: id),
                    onTap: () {},
                    expansion: expansion,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_more('a'));
    await tester.pumpAndSettle();
    expect(_less('a'), findsOneWidget);
    expect(_more('b'), findsOneWidget);

    order.value = ['b', 'a']; // re-sorted
    await tester.pumpAndSettle();
    expect(_less('a'), findsOneWidget);
    expect(_more('b'), findsOneWidget);

    order.value = ['b']; // filtered out
    await tester.pumpAndSettle();
    expect(_more('b'), findsOneWidget);
    order.value = ['a', 'b']; // back
    await tester.pumpAndSettle();
    expect(_less('a'), findsOneWidget);
    expect(_more('b'), findsOneWidget);
  });

  testWidgets('without a screen to keep it, a row given another dance starts '
      'folded', (tester) async {
    await loadBundledFonts(tester);
    await setScreenSize(tester, const Size(400, 900));
    final id = ValueNotifier('a');
    addTearDown(id.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: testSupportedLocales,
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: id,
            builder: (context, value, _) => DanceListTile(
              entry: stressEntry(id: value),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(_more('a'));
    await tester.pumpAndSettle();
    expect(_less('a'), findsOneWidget);
    id.value = 'b';
    await tester.pumpAndSettle();
    expect(_more('b'), findsOneWidget);
  });

  group('each field group removes exactly its own values', () {
    for (final group in CollectionTileField.values) {
      testWidgets(group.name, (tester) async {
        await _pumpTile(
          tester,
          stressEntry(),
          width: 400,
          visibleFields: CollectionTileField.all.difference({group}),
        );
        expect(_offered(tester, 'stress'), {
          for (final MapEntry(:key, :value) in _values.entries)
            if (value != group) key,
        });
      });
    }
  });

  testWidgets('the warning shows with every field group off', (tester) async {
    await _pumpTile(
      tester,
      stressEntry(unreadable: true),
      visibleFields: const {},
    );
    expect(find.text("Can't be read"), findsOneWidget);
    expect(_offered(tester, 'stress'), isEmpty);
  });

  testWidgets('×N leads the line and never folds, even at 2x on a phone', (
    tester,
  ) async {
    await _pumpTile(tester, stressEntry(), width: 360, textScale: 2);
    expect(find.text('×12'), findsOneWidget);
    expect(_more('stress'), findsOneWidget);
    final called = tester.getRect(
      find.byKey(const ValueKey('called-count-stress')),
    );
    final more = tester.getRect(_more('stress'));
    // At this size the two cannot share a line, so the line wraps: ×N first.
    expect(
      called.top < more.top || called.left < more.left,
      isTrue,
      reason: '×12 at $called, +N more at $more',
    );
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the ×N button is at least 48dp each way at ${scale}x', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpTile(tester, stressEntry(), width: 360, textScale: scale);
      final chip = find.byKey(const ValueKey('called-count-stress'));
      for (final size in [
        tester.getSize(chip),
        tester.getSemantics(chip).rect.size,
      ]) {
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      semantics.dispose();
    });
  }

  group('2x text at 360dp', () {
    testWidgets('nothing is clipped and every target is at least 48dp', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pumpTile(
        tester,
        stressEntry(unreadable: true),
        width: 360,
        textScale: 2,
      );
      // No overflow was reported (the test would have failed), and every
      // text is laid out whole: none is cut to fewer lines than it needs.
      final tile = tester.getRect(find.byType(DanceListTile));
      for (final element
          in find
              .descendant(
                of: find.byType(DanceListTile),
                matching: find.byType(RichText),
              )
              .evaluate()) {
        final box = element.renderObject! as RenderParagraph;
        expect(box.didExceedMaxLines, isFalse);
        final rect = box.localToGlobal(Offset.zero) & box.size;
        expect(
          tile.contains(rect.topLeft) &&
              tile.contains(rect.bottomRight - const Offset(0.01, 0.01)),
          isTrue,
          reason: '${box.text.toPlainText()} at $rect is outside $tile',
        );
      }
      for (final target in [_more('stress')]) {
        final size = tester.getSemantics(target).rect.size;
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await tester.tap(_more('stress'));
      await tester.pumpAndSettle();
      for (final tag in const ['Workshop', 'Gentle', 'Waltz-friendly']) {
        final chip = find.ancestor(
          of: find.text(tag),
          matching: find.byType(ActionChip),
        );
        expect(
          tester.getSize(chip).height,
          greaterThanOrEqualTo(48),
          reason: tag,
        );
      }
      expect(
        tester.getSemantics(_less('stress')).rect.height,
        greaterThanOrEqualTo(48),
      );
      semantics.dispose();
    });
  });

  group('the chip line measures its chips as they lay out', () {
    final themes = {
      'light': AppTheme.light,
      'high contrast': AppTheme.highContrast,
      for (final s in AppThemeSelection.values)
        if (s.scheme case final scheme?) s.name: AppTheme.fromScheme(scheme),
    };
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final MapEntry(key: name, value: theme) in themes.entries) {
        testWidgets('$name at ${scale}x', (tester) async {
          await _pumpTile(
            tester,
            stressEntry(),
            theme: theme,
            textScale: scale,
            width: 4000,
          );
          final context = tester.element(find.byType(DanceRowChipLine));
          final style =
              ChipTheme.of(context).labelStyle ??
              Theme.of(context).textTheme.labelLarge;
          final shape = ChipTheme.of(context).shape;
          final border = shape is OutlinedBorder ? shape.side.width : 1.0;
          for (final (label, avatar) in [
            ('×12', true),
            ('Workshop', true),
            ('Tempo: 116', false),
          ]) {
            final painter = TextPainter(
              text: TextSpan(text: label, style: style),
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.linear(scale),
              maxLines: 1,
            )..layout();
            final predicted =
                painter.width +
                DanceRowChipLine.chromeWidth(
                  scale: scale,
                  borderWidth: border,
                  labelLineHeight: painter.height,
                  hasAvatar: avatar,
                );
            painter.dispose();
            final laid = tester
                .getSize(
                  find
                      .ancestor(
                        of: find.text(label),
                        matching: find.byType(RawChip),
                      )
                      .first,
                )
                .width;
            expect(
              laid,
              moreOrLessEquals(predicted, epsilon: 0.5),
              reason: label,
            );
          }
          // "+N more" (on a line too narrow for the rest) and Show less.
          expect(_more('stress'), findsNothing, reason: 'none folds at 4000dp');
          await _pumpTile(
            tester,
            stressEntry(),
            theme: theme,
            textScale: scale,
            width: 360,
          );
          for (final finder in [_more('stress')]) {
            final label = tester.widget<Text>(
              find.descendant(of: finder, matching: find.byType(Text)),
            );
            final painter = TextPainter(
              text: TextSpan(text: label.data, style: style),
              textDirection: TextDirection.ltr,
              textScaler: TextScaler.linear(scale),
              maxLines: 1,
            )..layout();
            final predicted =
                painter.width +
                DanceRowChipLine.actionChromeWidth(borderWidth: border);
            painter.dispose();
            final laid = tester
                .getSize(
                  find.descendant(of: finder, matching: find.byType(RawChip)),
                )
                .width;
            expect(
              laid,
              moreOrLessEquals(predicted, epsilon: 0.5),
              reason: label.data,
            );
          }
        });
      }
    }
  });

  testWidgets('the detail line reads at 4.5:1 or better in every theme, '
      'on every background a row sits on, focused or not', (tester) async {
    final schemes = {
      'light': AppColorSchemes.light,
      'dark': AppColorSchemes.dark,
      'high contrast': AppColorSchemes.highContrast,
      for (final s in AppThemeSelection.values) s.name: ?s.scheme,
    };
    for (final MapEntry(key: name, value: scheme) in schemes.entries) {
      final theme = name == 'high contrast'
          ? AppTheme.highContrast
          : AppTheme.fromScheme(scheme);
      await _pumpTile(tester, stressEntry(), theme: theme);
      final details = tester.widget<Text>(
        find.byKey(const ValueKey('dance-row-details-stress')),
      );
      // A screen's own background, a plain surface, and a modal sheet's
      // (the Perform sheets open the picker in one); each also under the
      // keyboard-focus overlay the row paints when focused.
      final grounds = {
        'scaffold': theme.scaffoldBackgroundColor,
        'surface': theme.colorScheme.surface,
        'sheet': theme.colorScheme.surfaceContainerLow,
      };
      for (final MapEntry(key: ground, value: base) in grounds.entries) {
        for (final (state, background) in [
          ('', base),
          (' focused', Color.alphaBlend(theme.focusColor, base)),
        ]) {
          expect(
            Wcag.contrastRatio(details.style!.color!, background),
            greaterThanOrEqualTo(Wcag.aaText),
            reason: '$name on $ground$state',
          );
        }
      }
    }
  });
}
