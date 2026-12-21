// Keyboard Tab order in the program builder: two-pane mode walks one pane
// completely before the other, and the slot list walks each row's controls
// left to right before the next row.
import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';

import 'support/l10n_harness.dart';
import 'support/test_repositories.dart';

final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id, String title) => Dance(
  id: id,
  title: title,
  authorIds: const [],
  tagIds: const [],
  form: DanceForm.contra,
  formation: const Formation(FormationShape.dupleImproper),
  status: DanceStatus.active,
  figures: const [],
  customFields: const [],
  hook: '',
  createdAt: _now,
  updatedAt: _now,
);

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  double textScale = 1,
}) async {
  final repos = openTestRepositories();
  for (var i = 1; i <= 3; i++) {
    await repos.dances.create(_dance('d$i', 'Dance $i'));
  }
  await repos.programs.create(
    Program(
      id: 'p1',
      title: 'Night',
      slots: [
        for (var i = 1; i <= 3; i++)
          ProgramSlot(id: 's$i', position: i - 1, danceId: 'd$i'),
      ],
      createdAt: _now,
      updatedAt: _now,
    ),
  );
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: RepositoriesScope(repositories: repos, child: child!),
      ),
      home: ProgramEditorScreen(programId: 'p1', onSaved: (_) {}),
    ),
  );
  await tester.pumpAndSettle();
}

/// Where the focused widget sits: `picker`, `slot-<n>-<control>`, or `editor`.
String _where() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return 'none';
  var label = 'editor';
  ctx.visitAncestorElements((e) {
    final key = e.widget.key;
    if (key is ValueKey<String>) {
      if (key.value == 'inline-picker') {
        label = 'picker';
        return false;
      }
      if (RegExp(r'^slot-\d+-').hasMatch(key.value)) {
        label = key.value;
        return false;
      }
    }
    return true;
  });
  return label;
}

/// Focuses the title field, then Tabs (or Shift+Tabs) until focus comes back
/// to it, returning where each stop was.
Future<List<String>> _cycle(WidgetTester tester, {bool reverse = false}) async {
  await tester.tap(find.byKey(const ValueKey('program-title')));
  await tester.pump();
  final start = FocusManager.instance.primaryFocus;
  final stops = <String>[];
  for (var i = 0; i < 200; i++) {
    if (reverse) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    if (FocusManager.instance.primaryFocus == start) return stops;
    final box = FocusManager.instance.primaryFocus?.context?.findRenderObject();
    if (box is RenderBox && box is! RenderView) {
      final window = tester.view.physicalSize;
      // A stop covering the window shows no focus ring (the ring layer skips
      // it), so it is a stop the keyboard user cannot see.
      expect(
        box.size.width * box.size.height,
        lessThan(window.width * window.height * 0.5),
        reason: 'stop ${stops.length} covers the window: $stops',
      );
    }
    stops.add(_where());
  }
  fail('Tab never returned to the title field: $stops');
}

/// Pane changes around the whole Tab cycle. The cycle starts and ends at the
/// title field (in the editor), so a pane visited completely costs one change
/// in and one out: two for the picker, however long its run.
int _switches(List<String> stops) {
  final cycle = ['editor', ...stops, 'editor'];
  var n = 0;
  for (var i = 1; i < cycle.length; i++) {
    if ((cycle[i] == 'picker') != (cycle[i - 1] == 'picker')) n++;
  }
  return n;
}

/// The row index of each slot-control stop, in visit order.
List<int> _rows(List<String> stops) => [
  for (final s in stops)
    if (RegExp(r'^slot-(\d+)-').firstMatch(s) case final m?)
      int.parse(m.group(1)!),
];

void main() {
  for (final (label, size, scale) in [
    ('1280 wide', const Size(1280, 800), 1.0),
    ('360 dp at 2x text, single pane', const Size(360, 4000), 2.0),
    ('wide at 2x text', const Size(1280, 800), 2.0),
  ]) {
    testWidgets('slot rows are tabbed row by row: $label', (tester) async {
      await _pump(tester, size: size, textScale: scale);
      for (final reverse in [false, true]) {
        final rows = _rows(await _cycle(tester, reverse: reverse));
        expect(rows.toSet().length, greaterThan(1));
        final ordered = [...rows]..sort();
        expect(
          rows,
          reverse ? ordered.reversed.toList() : ordered,
          reason: 'reverse=$reverse',
        );
      }
    });
  }

  for (final reverse in [false, true]) {
    testWidgets('two-pane Tab finishes one pane before the other '
        '(reverse=$reverse)', (tester) async {
      await _pump(tester, size: const Size(1280, 800));
      final stops = await _cycle(tester, reverse: reverse);
      expect(stops, contains('picker'));
      expect(_switches(stops), 2, reason: '$stops');
    });
  }
}
