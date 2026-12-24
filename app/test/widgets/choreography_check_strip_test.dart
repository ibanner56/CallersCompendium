import 'dart:async';

import 'package:compendium_core/compendium_core.dart';
import 'package:compendium_rubric/compendium_rubric.dart'
    show
        CannotCheckReason,
        CannotCheckYet,
        DoesNotProgress,
        FigureDidNotFit,
        Verification,
        Works,
        WorksIfProgressionAssumed;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:compendium_app/l10n/app_localizations_en.dart';
import 'package:compendium_app/src/data/app_theme_scope.dart';
import 'package:compendium_app/src/data/choreography_check.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/theme/app_theme_extension.dart';
import 'package:compendium_app/src/widgets/choreography_check_chip.dart';

import '../support/l10n_harness.dart';

// The choreography check's strip on a dance's details card (#3082). The
// editor's button (`ChoreographyCheckChip`) keeps its own tests, untouched, in
// choreography_check_chip_test.dart.

final _l10n = AppLocalizationsEn();

final _now = DateTime.utc(2026, 1, 1);

Dance _dance(String id) =>
    Dance(id: id, title: id, createdAt: _now, updatedAt: _now);

String? _describe(int index) => index < 3 ? 'figure ${index + 1} words' : null;

final _strip = find.byKey(const ValueKey('choreography-check-strip'));
final _running = find.byKey(const ValueKey('choreography-check-strip-running'));
final _info = find.byKey(const ValueKey('choreography-check-strip-info'));

Future<void> _pump(
  WidgetTester tester,
  Dance dance, {
  bool canEdit = true,
  ThemeData? theme,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme,
    localizationsDelegates: testLocalizationsDelegates,
    supportedLocales: testSupportedLocales,
    home: Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: ChoreographyCheckStrip(
          dance: dance,
          describeFigure: _describe,
          canEdit: canEdit,
        ),
      ),
    ),
  ),
);

/// The strip's leading icon: the first icon in it.
Icon _leadingIcon(WidgetTester tester, Finder strip) => tester
    .widgetList<Icon>(find.descendant(of: strip, matching: find.byType(Icon)))
    .first;

/// The box the strip's tint and top line are drawn in.
BoxDecoration _decoration(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.byType(TextButton),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

List<String> _sheetText(WidgetTester tester) {
  final sheet = find.byKey(const ValueKey('choreography-check-sheet'));
  expect(sheet, findsOneWidget);
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: sheet, matching: find.byType(Text)),
    ))
      text.data!,
  ];
}

/// The light theme with pale check tokens, well under 3:1 on their own
/// tints, whose icons [AppThemeExtension.statusIconColor] must move.
ThemeData _paleTokens() {
  final base = AppTheme.light;
  return base.copyWith(
    extensions: [
      base.extension<AppThemeExtension>()!.copyWith(
        statusFinalized: const Color(0xFF9FD8B0),
        statusBroken: const Color(0xFFF2A49C),
        statusDeprecated: const Color(0xFFC8CACC),
      ),
    ],
  );
}

void main() {
  late ChoreographyCheckRunner realRunner;
  setUp(() => realRunner = choreographyCheckRunner);
  tearDown(() => choreographyCheckRunner = realRunner);

  void answer(Verification result) =>
      choreographyCheckRunner = (_) async => result;

  // Each result, its label, icon and token: the editor's, unchanged.
  final results =
      <
        String,
        (Verification, String, IconData, Color Function(AppThemeExtension))
      >{
        'Verified': (
          const Works(),
          _l10n.danceCheckWorks,
          Icons.check_circle_outline,
          (e) => e.statusFinalized,
        ),
        'Verified, progression assumed': (
          const WorksIfProgressionAssumed([0]),
          _l10n.danceCheckWorksIfProgressionAssumed,
          Icons.help_outline,
          (e) => e.statusFinalized,
        ),
        "Doesn't progress": (
          const DoesNotProgress(),
          _l10n.danceCheckDoesNotProgress,
          Icons.error_outline,
          (e) => e.statusBroken,
        ),
        "A figure didn't fit": (
          const FigureDidNotFit(0),
          _l10n.danceCheckFigureDidNotFit,
          Icons.extension_off_outlined,
          (e) => e.statusBroken,
        ),
        "Can't check yet": (
          const CannotCheckYet(CannotCheckReason.freeText),
          _l10n.danceCheckCannotCheckYet,
          Icons.hourglass_empty,
          (e) => e.statusDeprecated,
        ),
      };

  group('each result shows the label, icon and colour, and an info icon', () {
    for (final themeEntry in {
      'light': AppTheme.light,
      'dark': AppTheme.dark,
      'high contrast': AppTheme.highContrast,
      // Pale tokens, whose icons are eased well apart from the token
      // (`AppThemeExtension.statusIconColor`), so the icon checks above can
      // tell the two apart.
      'pale tokens': _paleTokens(),
    }.entries) {
      for (final MapEntry(key: name, value: (result, label, icon, token))
          in results.entries) {
        testWidgets('$name, ${themeEntry.key}', (tester) async {
          answer(result);
          final theme = themeEntry.value;
          await _pump(tester, _dance('d'), theme: theme);
          await tester.pump();
          final ext = theme.extension<AppThemeExtension>()!;
          final color = token(ext);
          final scheme = theme.colorScheme;

          expect(_strip, findsOneWidget);
          expect(
            find.descendant(of: _strip, matching: find.text(label)),
            findsOneWidget,
          );
          final leading = _leadingIcon(tester, _strip);
          expect(leading.icon, icon);
          expect(
            leading.color,
            AppThemeExtension.statusIconColor(color, scheme, onContainer: true),
          );

          final decoration = _decoration(tester);
          expect(
            decoration.color,
            color.withValues(alpha: AppThemeExtension.statusTintAlpha),
          );
          final border = decoration.border! as Border;
          expect(border.top.color, color);
          expect(border.top.width, 1);
          for (final side in [border.left, border.right, border.bottom]) {
            expect(side, BorderSide.none);
          }

          final style = tester.widget<TextButton>(_strip).style!;
          expect(style.foregroundColor!.resolve({}), scheme.onSurface);
          // Hover and press lighten toward the surface, the overlay
          // palette_contrast_test.dart holds to AA.
          for (final state in [WidgetState.hovered, WidgetState.pressed]) {
            expect(
              style.overlayColor!.resolve({state})!.withValues(alpha: 1),
              scheme.surface.withValues(alpha: 1),
            );
          }

          // The trailing info icon, in the muted secondary colour, after
          // the label.
          expect(find.descendant(of: _strip, matching: _info), findsOneWidget);
          final info = tester.widget<Icon>(_info);
          expect(info.icon, Icons.info_outline);
          expect(info.color, scheme.onSurfaceVariant);
          expect(
            tester.getCenter(_info).dx,
            greaterThan(tester.getRect(find.text(label)).right),
          );
        });
      }
    }
  });

  test('the pale tokens\' icons are eased apart from the tokens, so the '
      'icon colour checks above can tell the two apart', () {
    final theme = _paleTokens();
    final ext = theme.extension<AppThemeExtension>()!;
    for (final token in [
      ext.statusFinalized,
      ext.statusBroken,
      ext.statusDeprecated,
    ]) {
      expect(
        AppThemeExtension.statusIconColor(
          token,
          theme.colorScheme,
          onContainer: true,
        ),
        isNot(token),
      );
    }
  });

  testWidgets('in high contrast the strip has no box of its own: only the '
      'result line across its top', (tester) async {
    answer(const Works());
    await _pump(tester, _dance('d'), theme: AppTheme.highContrast);
    await tester.pump();
    for (final states in [
      <WidgetState>{},
      {WidgetState.focused},
    ]) {
      final side = tester
          .widget<TextButton>(_strip)
          .style!
          .side
          ?.resolve(states);
      expect(side, BorderSide.none, reason: '$states');
    }
    final material = tester.widget<Material>(
      find.descendant(of: _strip, matching: find.byType(Material)).first,
    );
    expect((material.shape! as OutlinedBorder).side, BorderSide.none);
  });

  test('the card tier reaches only what sits on the details card: every '
      'other status icon is as it was before the strip (#3082)', () {
    // The default icon colour, pinned where the card tier moved it when #3082
    // added that tier: the Archived chip's outline in eleven light palettes and
    // Finalized's green in three. The values follow the palettes: they last
    // moved, by a step or two, when the gallery was tuned to clear its bars as
    // painted (#3104). Since then the outline clears 3:1 on the card as well in
    // the five palettes not in [movedOnCard].
    ThemeData themeOf(String name) =>
        AppTheme.fromScheme(AppThemeSelection.values.byName(name).scheme!);
    const archived = {
      'blulocoLight': 0xFF828386,
      'githubLight': 0xFF848688,
      'catppuccinLatte': 0xFF7D7F89,
      'gruvboxLight': 0xFF837E6B,
      'everforestLight': 0xFF83847F,
      'rosePineDawn': 0xFF85818B,
      'ayuLight': 0xFF858688,
      'tokyoNightLight': 0xFF727480,
      'nordLight': 0xFF797C83,
      'kanagawaLotus': 0xFF7E7C6E,
      'vitesseLight': 0xFF868785,
    };
    const movedOnCard = {
      'catppuccinLatte',
      'everforestLight',
      'rosePineDawn',
      'ayuLight',
      'tokyoNightLight',
      'kanagawaLotus',
    };
    for (final MapEntry(key: name, value: icon) in archived.entries) {
      final scheme = themeOf(name).colorScheme;
      expect(
        AppThemeExtension.statusIconColor(scheme.outline, scheme).toARGB32(),
        icon,
        reason: '$name Archived',
      );
      // Where the two differ, the pin above would catch the card tier reaching
      // the chip.
      expect(
        AppThemeExtension.statusIconColor(
              scheme.outline,
              scheme,
              onContainer: true,
            ).toARGB32() !=
            icon,
        movedOnCard.contains(name),
        reason: '$name Archived on the card',
      );
    }
    const finalized = {
      'light': 0xFF159641,
      'rosePineDawn': 0xFF45905E,
      'kanagawaLotus': 0xFF42895A,
    };
    for (final MapEntry(key: name, value: icon) in finalized.entries) {
      final theme = themeOf(name);
      final token = theme.extension<AppThemeExtension>()!.statusFinalized;
      expect(
        AppThemeExtension.statusIconColor(token, theme.colorScheme).toARGB32(),
        icon,
        reason: '$name Finalized',
      );
      // The strip's own icon does take the card tier into account.
      expect(
        AppThemeExtension.statusIconColor(
          token,
          theme.colorScheme,
          onContainer: true,
        ).toARGB32(),
        isNot(icon),
        reason: '$name Finalized on the card',
      );
    }
  });

  testWidgets('while it runs: untinted, no info icon, does nothing, and as '
      'tall as with any answer', (tester) async {
    // At a width where every label is one line: a label that wraps (large
    // text, a narrow screen) makes the strip taller rather than cut it off.
    final pending = Completer<Verification>();
    choreographyCheckRunner = (_) => pending.future;
    await _pump(tester, _dance('d'), theme: AppTheme.light);

    expect(_running, findsOneWidget);
    expect(_strip, findsNothing);
    expect(
      find.descendant(
        of: _running,
        matching: find.text(_l10n.danceCheckRunning),
      ),
      findsOneWidget,
    );
    expect(_leadingIcon(tester, _running).icon, Icons.fact_check_outlined);
    expect(_info, findsNothing);
    expect(find.byIcon(Icons.info_outline), findsNothing);
    expect(tester.widget<TextButton>(_running).onPressed, isNull);
    final decoration = _decoration(tester);
    expect(decoration.color, isNull);
    // No line: there is no result colour to draw.
    expect(decoration.border, isNull);

    // Nothing opens on a tap.
    await tester.tap(_running, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('choreography-check-sheet')),
      findsNothing,
    );

    final runningHeight = tester.getSize(_running).height;
    expect(runningHeight, greaterThanOrEqualTo(kMinInteractiveDimension));
    final runningTop = tester.getTopLeft(_running).dy;
    pending.complete(const WorksIfProgressionAssumed([0]));
    // Fake time: the tap above holds the next frame until its gesture
    // timers run out, as it does for the editor's button.
    await tester.pump(const Duration(seconds: 1));
    expect(_strip, findsOneWidget);
    expect(tester.getSize(_strip).height, runningHeight);
    expect(tester.getTopLeft(_strip).dy, runningTop);

    // And with every other answer.
    for (final (i, result) in results.values.map((r) => r.$1).indexed) {
      answer(result);
      await _pump(
        tester,
        _dance('d').copyWith(
          progression: Progression.values[i % Progression.values.length],
        ),
        theme: AppTheme.light,
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(_strip).height, runningHeight, reason: '$result');
    }
  });

  testWidgets('a tap opens the sheet, naming the figures', (tester) async {
    answer(const WorksIfProgressionAssumed([1, 2]));
    await _pump(tester, _dance('d'));
    await tester.pump();
    await tester.tap(_strip);
    await tester.pumpAndSettle();
    expect(_sheetText(tester), [
      _l10n.danceCheckTooltip,
      _l10n.danceCheckWorksIfProgressionAssumed,
      _l10n.danceCheckWorksIfProgressionAssumedBody,
      _l10n.danceCheckAssumedNote,
      'figure 2 words',
      'figure 3 words',
      _l10n.danceCheckAssumedHint,
      _l10n.danceCheckExperimentalNote,
    ]);
  });

  testWidgets('where the dance cannot be edited, the sheet has no editor '
      'hint', (tester) async {
    answer(const WorksIfProgressionAssumed([0]));
    await _pump(tester, _dance('d'), canEdit: false);
    await tester.pump();
    await tester.tap(_strip);
    await tester.pumpAndSettle();
    final text = _sheetText(tester);
    expect(text, contains(_l10n.danceCheckAssumedNote));
    expect(text, isNot(contains(_l10n.danceCheckAssumedHint)));
  });

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
    testWidgets('${key.keyLabel} on the focused strip opens the sheet', (
      tester,
    ) async {
      answer(const FigureDidNotFit(2));
      await _pump(tester, _dance('d'));
      await tester.pump();
      final focus = Focus.of(
        tester.element(
          find.descendant(
            of: _strip,
            matching: find.text(_l10n.danceCheckFigureDidNotFit),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(_sheetText(tester), [
        _l10n.danceCheckTooltip,
        _l10n.danceCheckFigureDidNotFit,
        _l10n.danceCheckFigureDidNotFitBody,
        'figure 3 words',
        _l10n.danceCheckExperimentalNote,
      ]);
    });
  }

  testWidgets('at 2× text every label wraps in full, nothing clipped, and '
      'the target stays at least 48 dp', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final pending = Completer<Verification>();
    choreographyCheckRunner = (_) => pending.future;
    await _pump(tester, _dance('d'));
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(_running).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );

    for (final (i, (result, label, _, _)) in results.values.indexed) {
      answer(result);
      await _pump(
        tester,
        _dance('d').copyWith(
          progression: Progression.values[i % Progression.values.length],
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: label);
      final text = find.descendant(of: _strip, matching: find.text(label));
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      expect(paragraph.maxLines, isNull, reason: label);
      expect(paragraph.overflow, isNot(TextOverflow.ellipsis), reason: label);
      final strip = tester.getRect(_strip);
      final labelRect = tester.getRect(text);
      expect(strip.width, 360, reason: label);
      expect(
        strip.height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
        reason: label,
      );
      // Laid out inside the strip, none of it outside the target.
      expect(strip.contains(labelRect.topLeft), isTrue, reason: label);
      expect(
        strip.contains(labelRect.bottomRight - const Offset(0.01, 0.01)),
        isTrue,
        reason: label,
      );
      expect(
        tester.getRect(_info).right,
        lessThanOrEqualTo(strip.right),
        reason: label,
      );
    }
  });

  testWidgets('screen readers hear one button: the label and the tooltip, '
      'not the info icon', (tester) async {
    final handle = tester.ensureSemantics();
    answer(const Works());
    await _pump(tester, _dance('d'));
    await tester.pump();
    final node = tester.getSemantics(_strip);
    expect(
      node,
      isSemantics(
        label: _l10n.danceCheckWorks,
        tooltip: _l10n.danceCheckTooltip,
        isButton: true,
        isEnabled: true,
        hasTapAction: true,
        isFocusable: true,
      ),
    );
    // Nothing else is said: the info icon adds no words and no node.
    expect(node.label, _l10n.danceCheckWorks);
    var children = 0;
    node.visitChildren((_) {
      children++;
      return true;
    });
    expect(children, 0);
    expect(
      find.ancestor(of: _info, matching: find.byType(ExcludeSemantics)),
      findsOneWidget,
    );
    // The tooltip shows over the whole strip, not only its label row.
    expect(
      tester.getRect(
        find.ancestor(of: _strip, matching: find.byType(Tooltip)).first,
      ),
      tester.getRect(_strip),
    );

    // While it runs: still one node, saying it is checking, not actionable.
    final pending = Completer<Verification>();
    choreographyCheckRunner = (_) => pending.future;
    await _pump(tester, _dance('d').copyWith(progression: Progression.double));
    final running = tester.getSemantics(_running);
    expect(running.label, _l10n.danceCheckRunning);
    expect(
      running,
      isSemantics(isButton: true, isEnabled: false, hasTapAction: false),
    );
    handle.dispose();
  });
}
