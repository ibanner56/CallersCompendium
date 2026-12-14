import 'package:compendium_app/src/widgets/settings_dropdown_row.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/real_fonts.dart';
import '../support/screen_size.dart';

Future<void> _pump(WidgetTester tester, double width) async {
  await setScreenSize(tester, Size(width, 800));
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SettingsDropdownRow(
          title: 'Label',
          subtitle: const Text('Subtitle'),
          dropdownBuilder: (expanded, label) => AppDropdownField<int>(
            key: const ValueKey('row-dropdown'),
            compact: true,
            semanticLabel: label,
            fillWidth: expanded,
            value: 1,
            onChanged: (_) {},
            entries: const [
              AppDropdownEntry(value: 1, label: 'One'),
              AppDropdownEntry(value: 2, label: 'Two'),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // The title is a node of its own, so a dropdown that is not given it
  // announces only its value, "One, button" (#2906).
  for (final width in [800.0, 320.0]) {
    testWidgets('the dropdown is named by the row title at $width dp', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, width);
      expect(
        tester.widget<ListTile>(find.byType(ListTile)).trailing,
        width == 800 ? isNotNull : isNull,
        reason: 'inline at 800 dp, on its own line at 320 dp',
      );
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byKey(const ValueKey('row-dropdown')),
            matching: find.byType(TextField),
          ),
        ),
        isSemantics(label: 'Label', value: 'One', isButton: true),
      );
      handle.dispose();
    }, variant: TargetPlatformVariant.all());
  }

  testWidgets('with room, the dropdown is the ListTile trailing', (
    tester,
  ) async {
    await _pump(tester, 800);

    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.trailing, isNotNull);
    expect(
      tester
          .widget<AppDropdownField<int>>(
            find.byKey(const ValueKey('row-dropdown')),
          )
          .fillWidth,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 360 dp phone at default text size stays inline', (
    tester,
  ) async {
    await _pump(tester, 360);

    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.trailing, isNotNull);
    expect(
      tester
          .widget<AppDropdownField<int>>(
            find.byKey(const ValueKey('row-dropdown')),
          )
          .fillWidth,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('without room, the expanded dropdown sits below the label', (
    tester,
  ) async {
    await _pump(tester, 320);

    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.trailing, isNull);
    final dropdown = find.byKey(const ValueKey('row-dropdown'));
    expect(tester.widget<AppDropdownField<int>>(dropdown).fillWidth, isTrue);
    expect(
      tester.getTopLeft(dropdown).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('Label')).dy),
    );
    expect(find.text('Subtitle'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wide surface still wraps once the text scale is large', (
    tester,
  ) async {
    await setScreenSize(tester, const Size(700, 800));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: SettingsDropdownRow(
            title: 'Label',
            dropdownBuilder: (expanded, label) => AppDropdownField<int>(
              key: const ValueKey('row-dropdown'),
              compact: true,
              semanticLabel: label,
              fillWidth: expanded,
              value: 1,
              onChanged: (_) {},
              entries: const [AppDropdownEntry(value: 1, label: 'One')],
            ),
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<AppDropdownField<int>>(
            find.byKey(const ValueKey('row-dropdown')),
          )
          .fillWidth,
      isTrue,
    );
  });

  // On a wide screen a row stays inline at large text, where a list tile's
  // trailing slot is at most 56 dp tall (48 dp at a desktop's compact
  // density): the field must fit it, its value not cut off top or bottom.
  for (final scale in [1.5, 2.0]) {
    testWidgets('inline at ${scale}x text on a wide screen, the value is not '
        'cut off', (tester) async {
      await loadBundledFonts(tester);
      await setScreenSize(tester, const Size(1600, 800));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SettingsDropdownRow(
              title: 'Label',
              dropdownBuilder: (expanded, label) => AppDropdownField<int>(
                key: const ValueKey('row-dropdown'),
                compact: true,
                semanticLabel: label,
                fillWidth: expanded,
                value: 1,
                onChanged: (_) {},
                entries: const [
                  AppDropdownEntry(value: 1, label: 'Monthly'),
                  AppDropdownEntry(value: 2, label: 'Weekly'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<ListTile>(find.byType(ListTile)).trailing,
        isNotNull,
      );
      final editable = tester.renderObject<RenderEditable>(
        find.descendant(
          of: find.byKey(const ValueKey('row-dropdown')),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_Editable',
          ),
        ),
      );
      expect(
        editable.size.height,
        greaterThanOrEqualTo(editable.preferredLineHeight - 0.5),
      );
      final field = tester.getRect(find.byKey(const ValueKey('row-dropdown')));
      expect(field.height, greaterThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('inline at ${scale}x text on a wide desktop, the value is not '
        'cut off', (tester) async {
      await loadBundledFonts(tester);
      await setScreenSize(tester, const Size(1600, 800));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(visualDensity: VisualDensity.compact),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SettingsDropdownRow(
              title: 'Label',
              dropdownBuilder: (expanded, label) => AppDropdownField<int>(
                key: const ValueKey('row-dropdown'),
                compact: true,
                semanticLabel: label,
                fillWidth: expanded,
                value: 1,
                onChanged: (_) {},
                entries: const [
                  AppDropdownEntry(value: 1, label: 'Monthly'),
                  AppDropdownEntry(value: 2, label: 'Weekly'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<ListTile>(find.byType(ListTile)).trailing,
        isNotNull,
      );
      final editable = tester.renderObject<RenderEditable>(
        find.descendant(
          of: find.byKey(const ValueKey('row-dropdown')),
          matching: find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_Editable',
          ),
        ),
      );
      expect(
        editable.size.height,
        greaterThanOrEqualTo(editable.preferredLineHeight - 0.5),
      );
      expect(tester.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  }

  testWidgets('above 2x text the dropdown always has its own line, however '
      'wide the screen', (tester) async {
    await setScreenSize(tester, const Size(2400, 800));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.5)),
          child: child!,
        ),
        home: Scaffold(
          body: SettingsDropdownRow(
            title: 'Label',
            dropdownBuilder: (expanded, label) => AppDropdownField<int>(
              key: const ValueKey('row-dropdown'),
              compact: true,
              semanticLabel: label,
              fillWidth: expanded,
              value: 1,
              onChanged: (_) {},
              entries: const [AppDropdownEntry(value: 1, label: 'One')],
            ),
          ),
        ),
      ),
    );
    expect(tester.widget<ListTile>(find.byType(ListTile)).trailing, isNull);
  });

  // A dropdown as wide as its longest entry, in a row too narrow for it, filled
  // the whole tile, which a ListTile refuses to lay out. The date formats do
  // it: each entry carries an example date.
  testWidgets(
    'a dropdown wider than the row is capped, leaving the title room',
    (tester) async {
      await setScreenSize(tester, const Size(480, 800));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsDropdownRow(
              title: 'Date format',
              subtitle: const Text('Subtitle'),
              dropdownBuilder: (expanded, label) => AppDropdownField<int>(
                key: const ValueKey('row-dropdown'),
                compact: true,
                semanticLabel: label,
                fillWidth: expanded,
                value: 1,
                onChanged: (_) {},
                entries: [
                  AppDropdownEntry(value: 1, label: 'A' * 80),
                  const AppDropdownEntry(value: 2, label: 'Two'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.widget<ListTile>(find.byType(ListTile)).trailing,
        isNotNull,
        reason: 'the row is still inline at 480 dp',
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('row-dropdown'))).width,
        lessThanOrEqualTo(480 * SettingsDropdownRow.maxInlineDropdownShare),
      );
    },
  );
}
