// Text and icons drawn on a selection fill (`secondaryContainer`) must be
// legible on it in every shipped theme (#3118, audit F13). High contrast's fill
// is a pale mint under a near-white `onSurface`, so a surface that keeps the
// canvas's foreground on the fill reads at about 1.2:1 there.
//
// Each surface is rendered for real and every glyph painted inside the filled
// region is checked: text against 4.5:1 and icons (Material icon glyphs and
// the dance-form glyphs) against 3:1, after compositing any alpha over the
// fill.
import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/repositories_scope.dart';
import 'package:compendium_app/src/data/suggestions_scope.dart';
import 'package:compendium_app/src/screens/program_editor_screen.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/theme/on_selection_fill.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/focus_ring_layer.dart';
import 'package:compendium_app/src/widgets/command_palette.dart';
import 'package:compendium_app/src/widgets/insertion_banner.dart';
import 'package:compendium_app/src/widgets/notice_card.dart';
import 'package:compendium_app/src/widgets/online_search_toggle.dart';
import 'package:compendium_app/src/widgets/dance_form_icon.dart';
import 'package:compendium_app/src/widgets/program_slot_list_editor.dart';
import 'package:compendium_app/src/widgets/saved_search_field.dart';
import 'package:compendium_app/src/widgets/search_panel_bar.dart';

import '../support/l10n_harness.dart';
import '../support/test_repositories.dart';

/// Every pinned theme: Blue Hour light and dark, Soft dark, High contrast and
/// each gallery palette. `system` resolves to one of the first two.
final _selections = [
  for (final s in AppThemeSelection.values)
    if (s.scheme != null) s,
];

ThemeData _themeFor(AppThemeSelection s) =>
    s.isHighContrast ? AppTheme.highContrast : AppTheme.fromScheme(s.scheme!);

/// One glyph run painted inside a region: what it says, the colour it is
/// painted in, and whether it is an icon (held to 3:1) or text (4.5:1).
typedef _Glyph = ({String what, Color color, bool icon});

void _collectSpan(InlineSpan span, Color? inherited, List<_Glyph> out) {
  if (span is! TextSpan) return;
  final color = span.style?.color ?? inherited;
  final text = span.text;
  if (text != null && text.trim().isNotEmpty && color != null) {
    final family = span.style?.fontFamily ?? '';
    out.add((what: text, color: color, icon: family.contains('MaterialIcons')));
  }
  for (final child in span.children ?? const <InlineSpan>[]) {
    _collectSpan(child, color, out);
  }
}

/// Every text and icon glyph painted inside [region].
List<_Glyph> _glyphsIn(WidgetTester tester, Finder region) {
  final out = <_Glyph>[];
  for (final p in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: region, matching: find.byType(RichText)),
  )) {
    _collectSpan(p.text, null, out);
  }
  for (final e
      in find
          .descendant(of: region, matching: find.byType(DanceFormIcon))
          .evaluate()) {
    final icon = e.widget as DanceFormIcon;
    final color = icon.color ?? IconTheme.of(e).color;
    if (color != null) {
      out.add((what: 'dance-form glyph', color: color, icon: true));
    }
  }
  return out;
}

/// Every glyph in [region] that does not clear AA on [fill], added to [out]
/// under [context] so one run reports every failing theme.
void _checkLegible(
  WidgetTester tester,
  Finder region,
  Color fill,
  String context,
  List<String> out,
) {
  expect(region, findsOneWidget, reason: '$context: region not found');
  final glyphs = _glyphsIn(tester, region);
  expect(glyphs, isNotEmpty, reason: '$context: nothing painted on the fill');
  for (final g in glyphs) {
    final painted = Color.alphaBlend(g.color, fill);
    final ratio = Wcag.contrastRatio(painted, fill);
    final target = g.icon ? Wcag.aaNonText : Wcag.aaText;
    if (ratio < target) {
      out.add(
        '$context: ${g.icon ? 'icon' : 'text'} "${g.what}" '
        '${ratio.toStringAsFixed(2)}:1 < $target:1',
      );
    }
  }
}

Color _fill(AppThemeSelection s) {
  final scheme = _themeFor(s).colorScheme;
  return Color.alphaBlend(scheme.secondaryContainer, scheme.surface);
}

Widget _app(
  AppThemeSelection s,
  Widget home, {
  CompendiumRepositories? repos,
}) => MaterialApp(
  // A fresh tree per theme, so no state (an open tool, a highlight) carries
  // over from the theme before.
  key: ValueKey(s),
  theme: _themeFor(s),
  localizationsDelegates: testLocalizationsDelegates,
  supportedLocales: testSupportedLocales,
  builder: repos == null
      ? null
      : (context, child) => RepositoriesScope(
          repositories: repos,
          child: SuggestionsEnabledScope(
            notifier: ValueNotifier(false),
            child: child!,
          ),
        ),
  home: home,
);

// --- Focus ring and outlines on the fill (#3136) ----------------------------

/// The theme's border for [button] in [states]: its own `style.side`, else the
/// button theme's, else Material's default (an outlined button's `outline`).
BorderSide? _sideOf(
  ThemeData t,
  ButtonStyleButton button,
  Set<WidgetState> states,
) {
  final themed = switch (button) {
    OutlinedButton() => t.outlinedButtonTheme.style,
    FilledButton() => t.filledButtonTheme.style,
    TextButton() => t.textButtonTheme.style,
    IconButton() => t.iconButtonTheme.style,
    // IconButton builds a private button of its own, which is what is found.
    _ when button.runtimeType.toString().contains('IconButton') =>
      t.iconButtonTheme.style,
    _ => null,
  };
  final side = button.style?.side ?? themed?.side;
  if (side != null) return side.resolve(states);
  return button is OutlinedButton
      ? BorderSide(color: t.colorScheme.outline)
      : null;
}

/// Every button in [region]: the focus ring its theme draws and its outline,
/// resting and focused, each held to 3:1 against [fill].
void _checkRingAndOutline(
  WidgetTester tester,
  Finder region,
  Color fill,
  String context,
  List<String> out, {
  Color? ringOn,
}) {
  expect(region, findsOneWidget, reason: '$context: region not found');
  final buttons = find
      .descendant(
        of: region,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      )
      .evaluate()
      .toList();
  expect(buttons, isNotEmpty, reason: '$context: no button on the fill');
  for (final e in buttons) {
    final t = Theme.of(e);
    final ring =
        OnSelectionFillScope.maybeOf(e) ??
        t.extension<AppThemeExtension>()!.focusRing;
    final name = e.widget.runtimeType;
    void check(String what, Color c) {
      final ratio = Wcag.contrastRatio(Color.alphaBlend(c, fill), fill);
      if (ratio < Wcag.aaNonText) {
        out.add(
          '$context: $name $what ${ratio.toStringAsFixed(2)}:1 < ${Wcag.aaNonText}:1',
        );
      }
    }

    // A ring drawn outside the fill (its own fill's) is judged on [ringOn].
    final ringRatio = Wcag.contrastRatio(ring, ringOn ?? fill);
    if (ringRatio < Wcag.aaNonText) {
      out.add(
        '$context: $name focus ring ${ringRatio.toStringAsFixed(2)}:1 < ${Wcag.aaNonText}:1',
      );
    }
    for (final states in [
      <WidgetState>{},
      {WidgetState.focused},
    ]) {
      final side = _sideOf(t, e.widget as ButtonStyleButton, states);
      if (side != null && side.style != BorderStyle.none) {
        check('outline${states.isEmpty ? '' : ' (focused)'}', side.color);
      }
    }
  }
}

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

/// The insertion banner with nothing of the builder round it, naming the slot
/// the builder's test names.
final _bannerAlone = Scaffold(
  body: InsertionBanner(
    targetTitle: 'Chorus Jig',
    after: false,
    onCancel: () {},
  ),
);

/// What [region] paints: its own fill, then every glyph in it.
List<Object?> _paintedIn(WidgetTester tester, Finder region) => [
  tester.widget<Material>(region).color,
  ..._glyphsIn(tester, region),
];

final _selectedTile = find.byWidgetPredicate(
  (w) => w is ListTile && w.selected,
);

void main() {
  test('every pinned theme is under test', () {
    // Blue Hour light/dark, Soft dark, High contrast and 30 gallery palettes.
    expect(_selections, hasLength(34));
  });

  testWidgets('command palette: the highlighted result', (tester) async {
    final repos = openTestRepositories();
    await repos.dances.create(_dance('d1', 'Broken Sixpence'));
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(s, const Scaffold(body: CommandPalette()), repos: repos),
      );
      await tester.pumpAndSettle();
      _checkLegible(tester, _selectedTile, _fill(s), s.name, failures);
    }
    expect(failures, isEmpty);
  });

  testWidgets('saved searches: the highlighted row', (tester) async {
    final repos = openTestRepositories();
    // The rows open only once something is saved.
    await repos.savedSearches.create(
      name: 'Becket',
      spec: SavedSearchSpec.fromPanelState(
        CollectionPanelState(text: 'Becket'),
        today: _now,
      ).value!,
    );
    final controller = TextEditingController();
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    final failures = <String>[];
    for (final s in _selections) {
      controller.clear();
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  SavedSearchField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: true,
                    revision: 0,
                    onLoad: (_) {},
                    onSubmitted: () {},
                    fieldBuilder: (context, onSubmitted) => TextField(
                      key: const ValueKey('field'),
                      controller: controller,
                      focusNode: focusNode,
                    ),
                  ),
                ],
              ),
            ),
          ),
          repos: repos,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('field')));
      await tester.pumpAndSettle();
      // Typing highlights the first row, "Search for …".
      await tester.enterText(find.byKey(const ValueKey('field')), 'beck');
      await tester.pumpAndSettle();
      _checkLegible(tester, _selectedTile, _fill(s), s.name, failures);
      // Drop focus so the next theme starts closed.
      focusNode.unfocus();
      await tester.pumpAndSettle();
    }
    expect(failures, isEmpty);
  });

  testWidgets('search tools: the open tool\'s chip', (tester) async {
    const key = ValueKey('panel-a');
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(
            body: SearchPanelBar(
              storageId: 'contrast-${s.name}',
              panels: [
                SearchPanelSpec(
                  key: key,
                  label: 'Filters · 3',
                  builder: (_) => const Text('Filters body'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(find.text('Filters body'), findsOneWidget);
      _checkLegible(tester, find.byKey(key), _fill(s), s.name, failures);
    }
    expect(failures, isEmpty);
  });

  testWidgets('program builder: the insertion-target row', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final target = find.byKey(const ValueKey('slot-b-insertion-target'));
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(
            body: ProgramSlotListEditor(
              slots: [
                ProgramSlot(id: 'a', position: 0, danceId: 'd-a'),
                // Performed, with a note, so the check mark and subtitle are
                // painted on the fill too; a middle row, so neither move
                // button is disabled.
                ProgramSlot(
                  id: 'b',
                  position: 1,
                  danceId: 'd-b',
                  text: 'Slow walkthrough',
                  performedAt: _now,
                ),
                ProgramSlot(id: 'c', position: 2, danceId: 'd-c'),
              ],
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => const Formation(FormationShape.becketCcw),
              mixerFor: (_) => false,
              insertionTargetSlotIds: const {'b'},
              // View details is built only with a callback.
              onViewDanceDetails: (_) {},
              // A rule marker, painted on the fill too.
              ruleMarkers: const {
                'b': SlotRuleMarker(ifCalled: false, rules: []),
              },
              onReorder: (_) {},
              onSlotChanged: (_, _) {},
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
              onPickReplacementDance: (_) async => null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('slot-1-view-details')), findsOneWidget);
      _checkLegible(tester, target, _fill(s), s.name, failures);
    }
    expect(failures, isEmpty);
  });

  testWidgets('program builder: the alternate insertion-target row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final target = find.byKey(const ValueKey('slot-b-insertion-target'));
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(
            body: ProgramSlotListEditor(
              slots: [
                ProgramSlot(id: 'a', position: 0, danceId: 'd-a'),
                // An alternate: its arrow and ALT badge are painted too.
                ProgramSlot(id: 'b', position: 1, danceId: 'd-b', isAlt: true),
                // A placeholder: its Fill button is painted on the fill.
                ProgramSlot(
                  id: 'p',
                  position: 2,
                  text: 'Something new',
                  placeholderSearchId: 'search-1',
                ),
                ProgramSlot(id: 'c', position: 3, danceId: 'd-c'),
              ],
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => null,
              mixerFor: (_) => false,
              insertionTargetSlotIds: const {'b', 'p'},
              onFillPlaceholder: (_) {},
              onReorder: (_) {},
              onSlotChanged: (_, _) {},
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
              onPickReplacementDance: (_) async => null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      _checkLegible(tester, target, _fill(s), s.name, failures);
      expect(find.byKey(const ValueKey('slot-2-fill')), findsOneWidget);
      _checkLegible(
        tester,
        find.byKey(const ValueKey('slot-p-insertion-target')),
        _fill(s),
        '${s.name} placeholder',
        failures,
      );
    }
    expect(failures, isEmpty);
  });

  // The banner by itself in every theme; the test after this one holds it to
  // what the whole builder shows.
  testWidgets('program builder: the insertion banner, Cancel included', (
    tester,
  ) async {
    final banner = find.byKey(const ValueKey('insertion-banner'));
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(_app(s, _bannerAlone));
      expect(
        tester.widget<Material>(banner).color,
        _themeFor(s).colorScheme.secondaryContainer,
        reason: '${s.name}: the fill the checks below judge against',
      );
      expect(
        find.descendant(
          of: banner,
          matching: find.byKey(const ValueKey('insertion-banner-cancel')),
        ),
        findsOneWidget,
      );
      _checkLegible(tester, banner, _fill(s), s.name, failures);
      _checkRingAndOutline(tester, banner, _fill(s), s.name, failures);
    }
    expect(failures, isEmpty);
  });

  // The whole screen is slow to build, so it is built for a few themes only.
  testWidgets('program builder: the banner on the screen paints as it does '
      'by itself', (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final repos = openTestRepositories();
    for (final (id, title) in [('d-a', 'Dance A'), ('d-b', 'Chorus Jig')]) {
      await repos.dances.create(_dance(id, title));
    }
    await repos.programs.create(
      Program(
        id: 'p1',
        title: 'Night',
        slots: [
          ProgramSlot(id: 'a', position: 0, danceId: 'd-a'),
          ProgramSlot(id: 'b', position: 1, danceId: 'd-b'),
        ],
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    final banner = find.byKey(const ValueKey('insertion-banner'));
    final failures = <String>[];
    for (final s in const [
      AppThemeSelection.light,
      AppThemeSelection.dark,
      AppThemeSelection.highContrast,
    ]) {
      await tester.pumpWidget(_app(s, _bannerAlone));
      final alone = _paintedIn(tester, banner);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          s,
          ProgramEditorScreen(programId: 'p1', onSaved: (_) {}),
          repos: repos,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-1-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('slot-1-add-before')));
      await tester.pumpAndSettle();
      expect(_paintedIn(tester, banner), alone, reason: s.name);
      _checkLegible(tester, banner, _fill(s), s.name, failures);
      _checkRingAndOutline(tester, banner, _fill(s), s.name, failures);
      // A fresh screen for the next theme.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    }
    expect(failures, isEmpty);
  });

  // A sibling the issue does not list (#3118, agent's call): a notice's own
  // text and icon take its on-container colour, but a text or icon button
  // inside it kept the theme's primary or onSurfaceVariant, as the insertion
  // banner's Cancel did. Device Sync's notices carry both.
  testWidgets('notices: text and icon buttons on every kind\'s fill', (
    tester,
  ) async {
    final failures = <String>[];
    for (final s in _selections) {
      final scheme = _themeFor(s).colorScheme;
      for (final (kind, fill) in [
        (NoticeKind.info, scheme.secondaryContainer),
        (NoticeKind.warning, scheme.tertiaryContainer),
        (NoticeKind.error, scheme.errorContainer),
      ]) {
        await tester.pumpWidget(
          _app(
            s,
            Scaffold(
              body: NoticeCard(
                key: const ValueKey('notice'),
                kind: kind,
                title: 'Title',
                child: Column(
                  children: [
                    const Text('Body'),
                    TextButton(onPressed: () {}, child: const Text('Action')),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.content_copy_outlined),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        _checkLegible(
          tester,
          find.byKey(const ValueKey('notice')),
          Color.alphaBlend(fill, scheme.surface),
          '${s.name} ${kind.name}',
          failures,
        );
      }
    }
    expect(failures, isEmpty);
  });

  testWidgets('focus ring and outlines: buttons in a notice on the fill', (
    tester,
  ) async {
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(
            body: NoticeCard(
              key: const ValueKey('notice'),
              kind: NoticeKind.info,
              child: Column(
                children: [
                  OutlinedButton(onPressed: () {}, child: const Text('Out')),
                  FilledButton(onPressed: () {}, child: const Text('Fill')),
                  TextButton(onPressed: () {}, child: const Text('Text')),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.content_copy_outlined),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      _checkRingAndOutline(
        tester,
        find.byKey(const ValueKey('notice')),
        _fill(s),
        s.name,
        failures,
      );
    }
    expect(failures, isEmpty);
  });

  testWidgets('focus ring and outlines: the online-search toggle when on', (
    tester,
  ) async {
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(body: OnlineSearchToggle(enabled: true, onChanged: (_) {})),
        ),
      );
      _checkRingAndOutline(
        tester,
        find.byType(OnlineSearchToggle),
        _fill(s),
        s.name,
        failures,
        // Its ring is outside the fill, on the bar behind it.
        ringOn: _themeFor(s).colorScheme.surface,
      );
    }
    expect(failures, isEmpty);
  });

  testWidgets('focus ring and outlines: the insertion-target row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final failures = <String>[];
    for (final s in _selections) {
      await tester.pumpWidget(
        _app(
          s,
          Scaffold(
            body: ProgramSlotListEditor(
              slots: [
                ProgramSlot(id: 'a', position: 0, danceId: 'd-a'),
                ProgramSlot(
                  id: 'p',
                  position: 1,
                  text: 'Something new',
                  placeholderSearchId: 'search-1',
                ),
                ProgramSlot(id: 'c', position: 2, danceId: 'd-c'),
              ],
              danceTitles: (id) => 'Dance $id',
              formationFor: (_) => null,
              mixerFor: (_) => false,
              insertionTargetSlotIds: const {'p'},
              onFillPlaceholder: (_) {},
              onReorder: (_) {},
              onSlotChanged: (_, _) {},
              onPromoteAlternate: (_, _) {},
              onRemove: (_) {},
              onCreateDance: (_) {},
              onPickReplacementDance: (_) async => null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      _checkRingAndOutline(
        tester,
        find.byKey(const ValueKey('slot-p-insertion-target')),
        _fill(s),
        s.name,
        failures,
      );
    }
    expect(failures, isEmpty);
  });

  testWidgets('a route opened from the fill does not take its focus ring', (
    tester,
  ) async {
    final theme = AppTheme.highContrast;
    final on = theme.colorScheme.onSecondaryContainer;
    Color? inside;
    var routeBuilt = false;
    Color? inRoute = const Color(0x00000000);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: OnSelectionFill(
            color: on,
            child: Builder(
              builder: (context) {
                inside = OnSelectionFillScope.maybeOf(context);
                return TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (dialog) {
                      routeBuilt = true;
                      inRoute = OnSelectionFillScope.maybeOf(dialog);
                      return const AlertDialog(content: Text('Hi'));
                    },
                  ),
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      ),
    );
    expect(inside, on);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(routeBuilt, isTrue);
    expect(inRoute, isNull);
  });

  testWidgets('the focus ring is painted in the fill\'s foreground there', (
    tester,
  ) async {
    final theme = AppTheme.highContrast;
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: FocusRingLayer(
          child: Scaffold(
            body: NoticeCard(
              kind: NoticeKind.info,
              child: TextButton(
                focusNode: node,
                onPressed: () {},
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      ),
    );
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    node.requestFocus();
    await tester.pumpAndSettle();
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<FocusRingPainter>()
        .single;
    expect(painter.color, theme.colorScheme.onSecondaryContainer);
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
  });
}
