import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What a screen reader is sent, not the framework's own tree: a node merged
/// into its parent is in the framework's tree but never reaches the platform,
/// and neither do the nodes grafted under it (#2581, #2906). So these tests
/// read the semantics updates the engine receives and walk them as a screen
/// reader would, in traversal order from the root.
void main() {
  _UpdateSpyBinding();

  Future<void> pump(WidgetTester tester, Widget field) async {
    _sent.clear();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: Center(child: field)),
      ),
    );
    await tester.pumpAndSettle();
  }

  AppDropdownField<int> field({
    String? semanticLabel,
    bool filterable = false,
  }) => AppDropdownField<int>(
    key: const ValueKey('field'),
    compact: true,
    fillWidth: false,
    filterable: filterable,
    semanticLabel: semanticLabel,
    value: 10,
    onChanged: (_) {},
    entries: const [
      AppDropdownEntry(value: 10, label: '10 seconds'),
      AppDropdownEntry(value: 20, label: '20 seconds'),
    ],
  );

  for (final filterable in [false, true]) {
    testWidgets('a named compact field is sent with its name and value, and '
        'its open menu stays reachable (filterable: $filterable)', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        field(semanticLabel: 'Undo prompt', filterable: filterable),
      );
      expect(_reachable(), contains('Undo prompt|10 seconds'));

      await tester.tap(find.byKey(const ValueKey('field')));
      await tester.pumpAndSettle();
      final open = _reachable();
      expect(open, contains('Undo prompt|10 seconds'));
      expect(
        open,
        contains('20 seconds|'),
        reason: 'the entries are reachable',
      );
      handle.dispose();
    }, variant: TargetPlatformVariant.all());
  }

  // Positive control: the walk does see a menu go missing. Merging the field
  // with a name around it is the fix that looks right and is not.
  testWidgets(
    'the walk sees MergeSemantics drop the open menu',
    (tester) async {
      final handle = tester.ensureSemantics();
      await pump(
        tester,
        MergeSemantics(
          child: Semantics(label: 'Undo prompt', child: field()),
        ),
      );
      expect(_reachable(), contains('Undo prompt|10 seconds'));
      await tester.tap(find.byKey(const ValueKey('field')));
      await tester.pumpAndSettle();
      expect(_reachable(), isNot(contains('20 seconds|')));
      handle.dispose();
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}

/// Every node the engine has been sent, by id: its label, value and children
/// in traversal order. A later update to a node replaces the earlier one.
final _sent = <int, (String, String, List<int>)>{};

/// The `label|value` of each node with either, reachable from the root in
/// traversal order.
List<String> _reachable() {
  final out = <String>[];
  void walk(int id) {
    final node = _sent[id];
    if (node == null) return;
    final (label, value, children) = node;
    if (label.isNotEmpty || value.isNotEmpty) out.add('$label|$value');
    children.forEach(walk);
  }

  walk(0);
  return out;
}

class _UpdateSpyBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  ui.SemanticsUpdateBuilder createSemanticsUpdateBuilder() => _UpdateSpy();
}

class _UpdateSpy extends Fake implements ui.SemanticsUpdateBuilder {
  final ui.SemanticsUpdateBuilder _builder = ui.SemanticsUpdateBuilder();

  @override
  void updateNode({
    required int id,
    required ui.SemanticsFlags flags,
    required int actions,
    required int maxValueLength,
    required int currentValueLength,
    required int textSelectionBase,
    required int textSelectionExtent,
    required int platformViewId,
    required int scrollChildren,
    required int scrollIndex,
    required int? traversalParent,
    required double scrollPosition,
    required double scrollExtentMax,
    required double scrollExtentMin,
    required Rect rect,
    required String identifier,
    required String label,
    List<ui.StringAttribute>? labelAttributes,
    required String value,
    List<ui.StringAttribute>? valueAttributes,
    required String increasedValue,
    List<ui.StringAttribute>? increasedValueAttributes,
    required String decreasedValue,
    List<ui.StringAttribute>? decreasedValueAttributes,
    required String hint,
    List<ui.StringAttribute>? hintAttributes,
    String? tooltip,
    TextDirection? textDirection,
    required Float64List transform,
    required Float64List hitTestTransform,
    required Int32List childrenInTraversalOrder,
    required Int32List childrenInHitTestOrder,
    required Int32List additionalActions,
    int headingLevel = 0,
    String? linkUrl,
    ui.SemanticsRole role = ui.SemanticsRole.none,
    required List<String>? controlsNodes,
    ui.SemanticsValidationResult validationResult =
        ui.SemanticsValidationResult.none,
    ui.SemanticsHitTestBehavior hitTestBehavior =
        ui.SemanticsHitTestBehavior.defer,
    required ui.SemanticsInputType inputType,
    required ui.Locale? locale,
    required String minValue,
    required String maxValue,
  }) {
    _sent[id] = (label, value, childrenInTraversalOrder.toList());
  }

  @override
  void updateCustomAction({
    required int id,
    String? label,
    String? hint,
    int overrideId = -1,
  }) => _builder.updateCustomAction(
    id: id,
    label: label,
    hint: hint,
    overrideId: overrideId,
  );

  @override
  ui.SemanticsUpdate build() => _builder.build();
}
