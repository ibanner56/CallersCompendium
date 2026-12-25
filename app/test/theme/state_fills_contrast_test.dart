import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/custom_theme.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/theme/destructive_button_style.dart';
import 'package:compendium_app/src/theme/oklch.dart';
import 'package:compendium_app/src/theme/palette_schemes.dart';
import 'package:compendium_app/src/theme/state_fills.dart';
import 'package:compendium_app/src/theme/wcag.dart';
import 'package:compendium_app/src/widgets/adaptive_fab.dart';
import 'package:compendium_app/src/widgets/app_dropdown_field.dart';
import 'package:compendium_app/src/widgets/app_snack_bar_action.dart';
import 'package:compendium_app/src/widgets/notice_card.dart';
import 'package:compendium_app/src/widgets/notice_with_link.dart';
import 'package:compendium_app/src/widgets/online_search_toggle.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';

/// Text stays readable while its control is hovered, focused or pressed, in
/// every bundled theme (#3104).

/// `theme/role on background/state` to the reason it may miss its bar. An
/// entry that no longer misses fails the test, so the list can only shrink.
const Map<String, String> _exemptions = {};

ThemeData _themeOf(AppThemeSelection s) => switch (s) {
  AppThemeSelection.highContrast => AppTheme.highContrast,
  AppThemeSelection.light => AppTheme.light,
  AppThemeSelection.dark => AppTheme.dark,
  _ => AppTheme.fromScheme(s.scheme!),
};

final List<AppThemeSelection> _pinned = [
  for (final s in AppThemeSelection.values)
    if (s.isPinned) s,
];

typedef _Fills = ({Color hover, Color focus, Color highlight, Color ripple});

_Fills _rowFills(ThemeData t) => (
  hover: t.hoverColor,
  focus: t.focusColor,
  highlight: t.highlightColor,
  ripple: t.splashColor,
);

/// A button's fills: Material asks its overlay for each state, and draws the
/// pressed one as both the highlight and the ripple.
_Fills _buttonFills(ButtonStyle style, {Set<WidgetState> also = const {}}) {
  Color at(WidgetState state) => style.overlayColor!.resolve({...also, state})!;
  return (
    hover: at(WidgetState.hovered),
    focus: at(WidgetState.focused),
    highlight: at(WidgetState.pressed),
    ripple: at(WidgetState.pressed),
  );
}

/// The floating button's fills. Its highlight is not in the theme: the pixel
/// test below checks the app's own button paints this one.
_Fills _fabFills(ThemeData t) => (
  hover: t.floatingActionButtonTheme.hoverColor!,
  focus: t.floatingActionButtonTheme.focusColor!,
  highlight: StateFills.onFab(t.colorScheme).pressed,
  ripple: t.floatingActionButtonTheme.splashColor!,
);

/// The buttons with a fill of their own.
List<({String name, Color background, Color label, _Fills fills})>
_filledButtons(ThemeData t) {
  final s = t.colorScheme;
  return [
    (
      name: 'filled button',
      background: s.primary,
      label: s.onPrimary,
      fills: _buttonFills(t.filledButtonTheme.style!),
    ),
    (
      name: 'Delete button',
      background: s.error,
      label: s.onError,
      fills: _buttonFills(destructiveFilledButtonStyle(s)),
    ),
    (
      name: 'marked dance start',
      background: s.tertiary,
      label: s.onTertiary,
      fills: _buttonFills(
        ButtonStyle(
          overlayColor: StateFills.solid(
            s,
            background: s.tertiary,
            text: s.onTertiary,
          ).overlay,
        ),
      ),
    ),
    (
      name: 'tonal button',
      background: s.secondaryContainer,
      label: s.onSecondaryContainer,
      fills: _buttonFills(tonalButtonStyle(s)),
    ),
    (
      name: 'selected segment',
      background: s.secondaryContainer,
      label: s.onSecondaryContainer,
      fills: _buttonFills(
        t.segmentedButtonTheme.style!,
        also: {WidgetState.selected},
      ),
    ),
    (
      name: 'floating button',
      background: s.primaryContainer,
      label: s.onPrimaryContainer,
      fills: _fabFills(t),
    ),
  ];
}

/// Every combination a control paints, in paint order.
Map<String, List<Color>> _states(_Fills f) => {
  for (final (name, under) in [
    ('', const <Color>[]),
    ('hover', [f.hover]),
    ('focus', [f.focus]),
    ('hover+focus', [f.hover, f.focus]),
    ('focus+hover', [f.focus, f.hover]),
  ]) ...{
    name: under,
    '$name+pressed': [...under, f.highlight],
    '$name+pressed, ripple at peak': [...under, f.ripple, f.highlight],
  },
};

Color _rounded(Color c) => Color(c.toARGB32());

/// [layers] over [base] as the screen paints them, at 8 bits a channel.
Color _painted(Color base, List<Color> layers) => layers.fold(
  _rounded(base),
  (under, layer) => _rounded(Color.alphaBlend(layer, under)),
);

typedef _Case = ({
  String what,
  Color background,
  Color read,
  double bar,
  _Fills fills,
  Color? over,
});

/// What misses its bar: the case and state, and the ratio.
Map<String, double> _misses(List<_Case> cases) => {
  for (final c in cases)
    for (final MapEntry(key: state, value: layers) in _states(c.fills).entries)
      if (Wcag.contrastRatio(
            _rounded(c.read),
            _painted(c.background, [...layers, ?c.over]),
          )
          case final ratio when ratio < c.bar)
        '${c.what}/${state.isEmpty ? 'rest' : state}': ratio,
};

Map<String, Color> _tiers(ColorScheme s) => {
  'surface': s.surface,
  'surfaceContainerLowest': s.surfaceContainerLowest,
  'surfaceContainerLow': s.surfaceContainerLow,
  'surfaceContainer': s.surfaceContainer,
  'surfaceContainerHigh': s.surfaceContainerHigh,
  'surfaceContainerHighest': s.surfaceContainerHighest,
};

List<_Case> _casesFor(
  AppThemeSelection selection,
  ThemeData theme, {
  _Fills? rows,
}) {
  final s = theme.colorScheme;
  final ext = theme.extension<AppThemeExtension>()!;
  final name = selection.name;
  final highContrast = selection == AppThemeSelection.highContrast;
  final text = highContrast ? 7.0 : Wcag.aaText;
  final row = rows ?? _rowFills(theme);
  _Case read(
    String role,
    Color color,
    String on,
    Color background,
    _Fills fills, {
    double? bar,
    Color? over,
  }) => (
    what: '$name/$role on $on',
    background: background,
    read: color,
    bar: bar ?? text,
    fills: fills,
    over: over,
  );

  return [
    for (final MapEntry(key: tier, value: background) in _tiers(s).entries) ...[
      for (final (role, color) in [
        ('onSurface', s.onSurface),
        ('onSurfaceVariant', s.onSurfaceVariant),
        ('primary', s.primary),
        ('secondary', s.secondary),
        ('tertiary', s.tertiary),
        ('error', s.error),
      ])
        read(role, color, tier, background, row),
      read('outline', s.outline, tier, background, row, bar: Wcag.aaNonText),
      for (final (button, style, color) in [
        ('text button', theme.textButtonTheme.style!, s.primary),
        ('outlined button', theme.outlinedButtonTheme.style!, s.primary),
        ('menu entry', theme.menuButtonTheme.style!, s.onSurface),
        ('Delete menu entry', theme.menuButtonTheme.style!, s.error),
        ('segment', theme.segmentedButtonTheme.style!, s.onSurface),
        ('icon button', theme.iconButtonTheme.style!, s.onSurfaceVariant),
      ])
        read(button, color, tier, background, _buttonFills(style)),
    ],
    read(
      'onSecondaryContainer',
      s.onSecondaryContainer,
      'secondaryContainer',
      s.secondaryContainer,
      row,
    ),
    for (final tier in ['surface', 'surfaceContainerLow'])
      for (final (status, token) in [
        ('Draft', ext.statusDraft),
        ('Finalized', ext.statusFinalized),
        ('Performed', ext.statusPerformed),
        ('Deprecated', ext.statusDeprecated),
        ('Broken', ext.statusBroken),
      ])
        for (final (part, color, bar) in [
          ('label', s.onSurface, text),
          ('icon', AppThemeExtension.statusIconColor(token, s), Wcag.aaNonText),
        ])
          read(
            '$status chip $part',
            color,
            tier,
            _tiers(s)[tier]!,
            row,
            bar: bar,
            over: token.withValues(alpha: AppThemeExtension.statusTintAlpha),
          ),
    for (final b in _filledButtons(theme))
      read(b.name, b.label, 'its fill', b.background, b.fills),
    // A DropdownMenu's highlighted entry: the SDK gives it a background of
    // its own, and the focus fill for every state.
    (
      what: '$name/highlighted dropdown entry on surfaceContainer',
      background: _painted(s.surfaceContainer, [
        s.onSurface.withValues(alpha: 0.12),
      ]),
      read: s.onSurface,
      bar: text,
      fills: (
        hover: theme.focusColor,
        focus: theme.focusColor,
        highlight: theme.focusColor,
        ripple: theme.focusColor,
      ),
      over: null,
    ),
    // High contrast's own label is under 7:1 here at rest.
    read(
      'snackbar button',
      s.inversePrimary,
      'inverseSurface',
      s.inverseSurface,
      _buttonFills(snackBarButtonStyle(s)),
      bar: Wcag.aaText,
    ),
    for (final (fill, background, color) in [
      ('errorContainer', s.errorContainer, s.onErrorContainer),
      ('tertiaryContainer', s.tertiaryContainer, s.onTertiaryContainer),
      ('secondaryContainer', s.secondaryContainer, s.onSecondaryContainer),
    ])
      read(
        'notice button',
        color,
        fill,
        background,
        _buttonFills(
          textButtonStyleIn(
            color,
            fills: StateFills.on(s, background: background, text: color),
          ),
        ),
      ),
  ];
}

void main() {
  test('there is a theme to check for every pinned selection', () {
    expect(_pinned, hasLength(34));
  });

  for (final selection in _pinned) {
    test('${selection.name}: text reads under every combination of hover, '
        'focus and pressed', () {
      final misses = _misses(_casesFor(selection, _themeOf(selection)));
      final prefix = '${selection.name}/';
      final exempt = _exemptions.keys.where((k) => k.startsWith(prefix));
      expect({
        for (final MapEntry(:key, :value) in misses.entries)
          if (!_exemptions.containsKey(key)) key: value,
      }, isEmpty);
      expect(
        exempt.where((k) => !misses.containsKey(k)),
        isEmpty,
        reason: 'these read now: take them off the list',
      );
    });

    test('${selection.name}: the fills can be seen', () {
      final theme = _themeOf(selection);
      final s = theme.colorScheme;
      final (:hover, :focus, :highlight, :ripple) = _rowFills(theme);
      double seen(List<Color> layers) =>
          colorDifference(s.surface, _painted(s.surface, layers));
      // About 2 is a difference just noticed side by side. The maintainer
      // chose about 8.5 for focus; the palest and the lowest-contrast
      // palettes leave room for less.
      expect(seen([hover]), greaterThan(2), reason: 'hover');
      expect(seen([focus]), greaterThan(4), reason: 'focus');
      expect(seen([ripple, highlight]), greaterThan(4), reason: 'pressed');
      final button = _buttonFills(snackBarButtonStyle(s));
      expect(
        colorDifference(
          s.inverseSurface,
          _painted(s.inverseSurface, [button.ripple, button.highlight]),
        ),
        greaterThan(3),
        reason: 'pressed on a snackbar',
      );
      for (final b in _filledButtons(theme)) {
        double onFill(List<Color> layers) =>
            colorDifference(b.background, _painted(b.background, layers));
        expect(onFill([b.fills.focus]), greaterThan(4), reason: b.name);
        expect(
          onFill([b.fills.ripple, b.fills.highlight]),
          greaterThan(4),
          reason: '${b.name}, pressed',
        );
      }
    });
  }

  // The rows' tint, used on a selected segment too, made the two look alike.
  test('a selected segment still looks selected under every fill', () {
    for (final selection in _pinned) {
      final theme = _themeOf(selection);
      final s = theme.colorScheme;
      final style = theme.segmentedButtonTheme.style!;
      final on = _states(_buttonFills(style, also: {WidgetState.selected}));
      final off = _states(_buttonFills(style));
      final rest = colorDifference(s.secondaryContainer, s.surface);
      for (final state in on.keys) {
        expect(
          colorDifference(
            _painted(s.secondaryContainer, on[state]!),
            _painted(s.surface, off[state]!),
          ),
          greaterThan(math.min(rest, 5) * 0.9),
          reason: '${selection.name}, $state',
        );
      }
    }
  });

  test("this measurement fails Material's own fills", () {
    final theme = ThemeData(colorScheme: AppTheme.dark.colorScheme);
    final misses = _misses(
      _casesFor(AppThemeSelection.dark, AppTheme.dark, rows: _rowFills(theme)),
    );
    expect(misses, isNotEmpty);
    expect(misses.values.reduce(math.min), lessThan(3));
  });

  group('a theme the app did not tune', () {
    /// Each row pair must keep its bar, or its ratio at rest when that is
    /// under the bar.
    void expectNoneWorse(ColorScheme s) {
      final theme = AppTheme.fromScheme(s);
      for (final MapEntry(key: tier, value: background) in _tiers(s).entries) {
        for (final (role, color) in [
          ('onSurface', s.onSurface),
          ('onSurfaceVariant', s.onSurfaceVariant),
          ('primary', s.primary),
          ('error', s.error),
        ]) {
          final rest = Wcag.contrastRatio(
            _rounded(color),
            _rounded(background),
          );
          for (final MapEntry(key: state, value: layers) in _states(
            _rowFills(theme),
          ).entries) {
            expect(
              Wcag.contrastRatio(_rounded(color), _painted(background, layers)),
              greaterThanOrEqualTo(math.min(rest, Wcag.aaText) - 1e-9),
              reason: '$role on $tier, $state',
            );
          }
        }
      }
    }

    ColorScheme withRoles(ColorScheme from, Map<String, int> roles) =>
        CustomTheme(
          id: 'copy',
          name: 'Copy',
          brightness: from.brightness,
          roles: {...CustomTheme.rolesFromScheme(from), ...roles},
        ).toScheme();

    test('keeps text under its bar no worse than at rest', () {
      final scheme = withRoles(GalleryPalettes.nord, {
        'onSurfaceVariant': 0xFF7B8394,
        'error': 0xFF9A5058,
      });
      expect(
        Wcag.contrastRatio(scheme.onSurfaceVariant, scheme.surface),
        lessThan(Wcag.aaText),
      );
      expectNoneWorse(scheme);
    });

    test('stays gray when its colors are gray', () {
      final scheme = withRoles(AppTheme.light.colorScheme, {
        'surface': 0xFFFAFAFA,
        'primary': 0xFF333333,
      });
      final fills = StateFills.forScheme(
        scheme,
        AppThemeExtension.fromColorScheme(scheme),
      );
      expect(toOklch(fills.focus).chroma, lessThan(0.004));
    });

    test('still gets fills when its text is on both sides of its '
        'backgrounds', () {
      final scheme = withRoles(AppTheme.dark.colorScheme, {
        'surfaceContainerHighest': 0xFFF5F5F5,
      });
      final theme = AppTheme.fromScheme(scheme);
      expect(theme.focusColor.a, greaterThan(0));
      for (final layers in _states(_rowFills(theme)).values) {
        expect(
          Wcag.contrastRatio(
            scheme.onSurface,
            _painted(scheme.surface, layers),
          ),
          greaterThanOrEqualTo(Wcag.aaText),
        );
      }
    });
  });

  test('a theme is searched once, not on every build', () {
    final scheme = AppTheme.dark.colorScheme;
    final ext = AppThemeExtension.fromColorScheme(scheme);
    expect(
      StateFills.forScheme(scheme, ext),
      same(StateFills.forScheme(scheme.copyWith(), ext)),
    );
  });

  testWidgets('buttons on a notice or a snackbar draw the fills made for that '
      'background', (tester) async {
    for (final selection in [
      AppThemeSelection.light,
      AppThemeSelection.dark,
      AppThemeSelection.highContrast,
    ]) {
      final theme = _themeOf(selection);
      final s = theme.colorScheme;
      Future<void> pump(Widget child) => tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: theme,
          home: Scaffold(body: child),
        ),
      );
      void expectFills(Type button, Color background, Color text, String what) {
        final ink = tester.widget<InkWell>(
          find.descendant(
            of: find.byType(button),
            matching: find.byType(InkWell),
          ),
        );
        final fills = StateFills.on(s, background: background, text: text);
        for (final (state, fill) in [
          (WidgetState.hovered, fills.hover),
          (WidgetState.focused, fills.focus),
          (WidgetState.pressed, fills.pressed),
        ]) {
          expect(
            ink.overlayColor!.resolve({state}),
            fill,
            reason: '${selection.name}, $what, $button, $state',
          );
        }
      }

      for (final (kind, background, text) in [
        (NoticeKind.info, s.secondaryContainer, s.onSecondaryContainer),
        (NoticeKind.warning, s.tertiaryContainer, s.onTertiaryContainer),
        (NoticeKind.error, s.errorContainer, s.onErrorContainer),
      ]) {
        await pump(
          NoticeCard(
            kind: kind,
            child: Row(
              children: [
                TextButton(onPressed: () {}, child: const Text('Go')),
                IconButton(onPressed: () {}, icon: const Icon(Icons.close)),
              ],
            ),
          ),
        );
        expectFills(TextButton, background, text, kind.name);
        expectFills(IconButton, background, text, kind.name);
      }
      for (final (what, child) in [
        ('action', AppSnackBarAction(label: 'Undo', onPressed: () {})),
        (
          'link',
          NoticeWithLink(message: 'Done', linkLabel: 'Open', onPressed: () {}),
        ),
      ]) {
        await pump(child);
        expectFills(TextButton, s.inverseSurface, s.inversePrimary, what);
      }
    }
  });

  testWidgets('controls that set their own style keep the fills made for '
      'them', (tester) async {
    for (final selection in [
      AppThemeSelection.light,
      AppThemeSelection.kanagawaLotus,
      AppThemeSelection.highContrast,
    ]) {
      final theme = _themeOf(selection);
      final s = theme.colorScheme;
      final row = _buttonFills(theme.iconButtonTheme.style!);
      for (final (what, expected, control) in [
        (
          'online search, on',
          _buttonFills(tonalButtonStyle(s)),
          OnlineSearchToggle(enabled: true, onChanged: (_) {}),
        ),
        (
          'online search, off',
          row,
          OnlineSearchToggle(enabled: false, onChanged: (_) {}),
        ),
        (
          'a menu button',
          row,
          Builder(
            builder: (context) => PopupMenuButton<int>(
              style: menuButtonStyle(context),
              itemBuilder: (_) => const [],
            ),
          ),
        ),
        (
          "a compact dropdown's arrow",
          row,
          AppDropdownField<int>(
            value: 1,
            compact: true,
            entries: const [AppDropdownEntry(value: 1, label: 'One')],
            onChanged: (_) {},
          ),
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: theme,
            localizationsDelegates: testLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: Center(child: control)),
          ),
        );
        await tester.pump();
        final overlay = tester
            .widget<InkWell>(
              find
                  .descendant(
                    of: find.byType(IconButton),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .overlayColor!;
        for (final (state, fill) in [
          (WidgetState.hovered, expected.hover),
          (WidgetState.focused, expected.focus),
          (WidgetState.pressed, expected.highlight),
        ]) {
          expect(
            overlay.resolve({state}),
            fill,
            reason: '${selection.name}, $what, $state',
          );
        }
      }
    }
  });

  test('High contrast keeps its own bar under OnSelectionFill', () {
    final s = AppTheme.highContrast.colorScheme;
    expect(
      StateFills.onSelection(s.copyWith(outline: s.onSecondaryContainer)),
      StateFills.onSelection(s),
    );
  });

  // The contrast tests rest on how Material lays the fills. A Flutter
  // upgrade that changed it would leave those tests green and wrong.
  testWidgets('Material paints the fills the way these tests add them up', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    tester.view
      ..physicalSize = const Size(400, 300)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();

    Future<Color> pixelAt(Offset at) async {
      late Color color;
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final i = (at.dy.round() * image.width + at.dx.round()) * 4;
        color = Color.fromARGB(
          255,
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
        image.dispose();
      });
      return color;
    }

    // Ink fades take at most a second; none of them repeats.
    Future<void> settle() => tester.pumpAndSettle();

    for (final selection in [
      AppThemeSelection.light,
      AppThemeSelection.dark,
      AppThemeSelection.highContrast,
      AppThemeSelection.githubDark,
    ]) {
      final theme = _themeOf(selection);
      final s = theme.colorScheme;
      final filled = {for (final b in _filledButtons(theme)) b.name: b.fills};
      for (final (what, ground, fills, build) in [
        (
          'row',
          s.surface,
          _rowFills(theme),
          (FocusNode n) =>
              ListTile(focusNode: n, title: const Text('A'), onTap: () {}),
        ),
        (
          'text button',
          s.surface,
          _buttonFills(theme.textButtonTheme.style!),
          (FocusNode n) => TextButton(
            focusNode: n,
            onPressed: () {},
            child: const Text('A'),
          ),
        ),
        (
          'icon button',
          s.surface,
          _buttonFills(theme.iconButtonTheme.style!),
          (FocusNode n) =>
              IconButton(focusNode: n, onPressed: () {}, icon: const Text('A')),
        ),
        (
          'filled button',
          s.primary,
          filled['filled button']!,
          (FocusNode n) => FilledButton(
            focusNode: n,
            onPressed: () {},
            child: const Text('A'),
          ),
        ),
        (
          'Delete button',
          s.error,
          filled['Delete button']!,
          (FocusNode n) => FilledButton(
            style: destructiveFilledButtonStyle(s),
            focusNode: n,
            onPressed: () {},
            child: const Text('A'),
          ),
        ),
        (
          'tonal button',
          s.secondaryContainer,
          filled['tonal button']!,
          (FocusNode n) => FilledButton.tonal(
            style: tonalButtonStyle(s),
            focusNode: n,
            onPressed: () {},
            child: const Text('A'),
          ),
        ),
        (
          'selected segment',
          s.secondaryContainer,
          filled['selected segment']!,
          (FocusNode n) => SegmentedButton<int>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 0, label: Text('A'))],
            selected: const {0},
            onSelectionChanged: (_) {},
          ),
        ),
        (
          'floating button',
          s.primaryContainer,
          filled['floating button']!,
          (FocusNode n) => Builder(
            builder: (context) => adaptiveExtendedFab(
              context,
              key: const ValueKey('fab'),
              heroTag: 'fab',
              onPressed: () {},
              icon: const Text('A'),
              label: 'New',
            ),
          ),
        ),
        (
          'snackbar button',
          s.inverseSurface,
          _buttonFills(snackBarButtonStyle(s)),
          (FocusNode n) => AppSnackBarAction(label: 'A', onPressed: () {}),
        ),
      ]) {
        final node = FocusNode();
        await tester.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            theme: theme,
            home: RepaintBoundary(
              key: boundary,
              child: Material(
                color: ground,
                child: Center(
                  // A tooltip's own long press would hold back the tap.
                  child: TooltipVisibility(
                    visible: false,
                    child: SizedBox(width: 300, height: 60, child: build(node)),
                  ),
                ),
              ),
            ),
          ),
        );
        await settle();
        const at = Offset(320, 150);
        Future<void> expectPainted(String state) async {
          final expected = _painted(ground, _states(fills)[state]!);
          final actual = await pixelAt(at);
          for (final (a, b) in [
            (expected.r, actual.r),
            (expected.g, actual.g),
            (expected.b, actual.b),
          ]) {
            expect(
              ((a - b) * 255).abs().round(),
              lessThanOrEqualTo(1),
              reason:
                  '${selection.name} $what, $state: '
                  'expected $expected, painted $actual',
            );
          }
        }

        await expectPainted('');
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(at);
        await settle();
        await expectPainted('hover');
        await mouse.moveTo(Offset.zero);
        await settle();
        final focused = node.context == null
            ? Focus.of(tester.element(find.text('A')))
            : node;
        focused.requestFocus();
        await settle();
        await expectPainted('focus');
        await mouse.moveTo(at);
        await settle();
        await expectPainted('focus+hover');
        await mouse.moveTo(Offset.zero);
        await settle();
        final press = await tester.startGesture(at);
        await settle();
        await expectPainted('focus+pressed, ripple at peak');
        await press.cancel();
        await settle();
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox());
        node.dispose();
      }
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
