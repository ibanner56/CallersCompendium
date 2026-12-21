// #3153 F-16: a screen's labelled floating button must sit wholly on screen.
// At large text the extended button grows with its label; where it would be
// wider than the window less its margins it folds to its icon, with the label
// as its tooltip and its screen-reader name. Checked for every call site's
// label, in English, French and German, from 320 to 440 dp and 2.0x to 3.12x.
import 'dart:io';

import 'package:compendium_app/l10n/app_localizations.dart';
import 'package:compendium_app/src/theme/app_theme.dart';
import 'package:compendium_app/src/widgets/adaptive_fab.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/l10n_harness.dart';
import '../support/real_fonts.dart';
import '../support/source_scan.dart';

/// Every call site's label, by the [AppLocalizations] getter it passes, with
/// the getter of its spoken name when it passes a separate one. The scan
/// below keeps this list in step with app/lib.
final _labels =
    <
      String,
      (String Function(AppLocalizations), String Function(AppLocalizations)?)
    >{
      'programsNewProgram': ((l) => l.programsNewProgram, null),
      'collectionNewDance': ((l) => l.collectionNewDance, null),
      'programsEditProgram': ((l) => l.programsEditProgram, null),
      'customFiguresNewFigure': ((l) => l.customFiguresNewFigure, null),
      'eventRulesNewRule': ((l) => l.eventRulesNewRule, null),
      'programTemplateNew': ((l) => l.programTemplateNew, null),
      'venueNew': ((l) => l.venueNew, null),
      'themeScreenNewCustomTheme': (
        (l) => l.themeScreenNewCustomTheme,
        (l) => l.themeScreenNewCustomThemeSemantic,
      ),
      'customFieldsNewField': ((l) => l.customFieldsNewField, null),
      'importAction': ((l) => l.importAction, null),
      'danceEditFab': ((l) => l.danceEditFab, null),
      'shorthandMappingsNew': ((l) => l.shorthandMappingsNew, null),
    };

const _locales = [Locale('en'), Locale('fr'), Locale('de')];
const _widths = [320.0, 360.0, 375.0, 393.0, 440.0];
const _scales = [2.0, 2.35, 2.76, 3.12];

// A portrait phone: tall enough that the short-window fold never applies.
const _height = 844.0;

Future<void> _pump(
  WidgetTester tester, {
  required Locale locale,
  required double width,
  required double scale,
  required String label,
  String? semanticLabel,
  double height = _height,
  EdgeInsets insets = EdgeInsets.zero,
  bool boldText = false,
  ThemeData? theme,
}) async {
  final size = Size(width, height);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    return tester.binding.setSurfaceSize(null);
  });
  await tester.binding.setSurfaceSize(size);
  tester.view.physicalSize = size * tester.view.devicePixelRatio;
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      locale: locale,
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          padding: insets,
          viewPadding: insets,
          boldText: boldText,
        ),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          floatingActionButton: adaptiveExtendedFab(
            context,
            key: const ValueKey('fab'),
            heroTag: 'fab',
            onPressed: () {},
            icon: const Icon(Icons.add),
            label: label,
            semanticLabel: semanticLabel,
          ),
          body: const SizedBox.expand(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

FloatingActionButton _fab(WidgetTester tester) =>
    tester.widget<FloatingActionButton>(find.byKey(const ValueKey('fab')));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the label list names every adaptiveExtendedFab call site', () {
    final found = <String>{};
    final unread = <String>[];
    for (final (path, source) in dartSources('lib')) {
      final code = codeOnly(source);
      for (final m in RegExp(r'\badaptiveExtendedFab\(').allMatches(code)) {
        // The declaration itself.
        if (code.substring(0, m.start).trimRight().endsWith('Widget')) continue;
        final args = namedArgs(source, m.end - 1, code: code);
        final label = RegExp(r'^l10n\.(\w+)$').firstMatch(args['label'] ?? '');
        if (label == null) {
          unread.add('$path:${lineAt(source, m.start)}');
          continue;
        }
        found.add(label.group(1)!);
        final spoken = args['semanticLabel'];
        expect(
          spoken == null ? null : RegExp(r'^l10n\.(\w+)$').firstMatch(spoken),
          _labels[label.group(1)]?.$2 == null ? isNull : isNotNull,
          reason: '$path:${lineAt(source, m.start)} semanticLabel',
        );
      }
    }
    expect(unread, isEmpty, reason: 'a label this test cannot read');
    expect(found, _labels.keys.toSet());
    // A positive control: the scan reads the call sites it should.
    expect(found.length, greaterThanOrEqualTo(12));
    expect(File('lib/src/widgets/adaptive_fab.dart').existsSync(), isTrue);
  });

  for (final locale in _locales) {
    for (final scale in _scales) {
      testWidgets('${locale.languageCode} at ${scale}x: every label\'s '
          'button is wholly on screen, 320 to 440 dp', (tester) async {
        final semantics = tester.ensureSemantics();
        await loadBundledFonts(tester);
        final l10n = await AppLocalizations.delegate.load(locale);
        for (final width in _widths) {
          for (final MapEntry(key: name, value: (label, spoken))
              in _labels.entries) {
            final text = label(l10n);
            final speech = spoken?.call(l10n);
            await _pump(
              tester,
              locale: locale,
              width: width,
              scale: scale,
              label: text,
              semanticLabel: speech,
            );
            final where = '$name "$text" at ${width}dp';
            final rect = tester.getRect(find.byKey(const ValueKey('fab')));
            expect(
              rect.left,
              greaterThanOrEqualTo(0),
              reason: '$where starts off screen at ${rect.left}',
            );
            expect(
              rect.right,
              lessThanOrEqualTo(width),
              reason: '$where ends off screen at ${rect.right}',
            );
            final fab = _fab(tester);
            if (fab.isExtended) {
              // The visible label is the name; no tooltip repeats it, and
              // the whole label is on screen.
              expect(fab.tooltip, isNull, reason: where);
              // Extended only where it fits with its margin on both sides.
              expect(
                rect.left,
                greaterThanOrEqualTo(16 - 0.01),
                reason: '$where keeps no margin at ${rect.left}',
              );
              final shown = tester.getRect(find.text(text));
              expect(shown.left, greaterThanOrEqualTo(0), reason: where);
              expect(shown.right, lessThanOrEqualTo(width), reason: where);
            } else {
              expect(fab.tooltip, speech ?? text, reason: where);
              // The tooltip is the button's name for a screen reader.
              expect(
                tester.getSemantics(find.byKey(const ValueKey('fab'))),
                isSemantics(tooltip: speech ?? text, isButton: true),
                reason: '$where keeps its screen-reader name folded',
              );
              expect(find.text(text), findsNothing, reason: where);
            }
          }
        }
        semantics.dispose();
      });
    }
  }

  testWidgets('a label that fits keeps the extended button', (tester) async {
    await loadBundledFonts(tester);
    for (final locale in _locales) {
      final l10n = await AppLocalizations.delegate.load(locale);
      for (final MapEntry(key: name, value: (label, spoken))
          in _labels.entries) {
        // Default text at the narrowest width, and a large window at 2x:
        // each has room for every label.
        for (final (width, scale) in [(320.0, 1.0), (1024.0, 2.0)]) {
          await _pump(
            tester,
            locale: locale,
            width: width,
            scale: scale,
            label: label(l10n),
            semanticLabel: spoken?.call(l10n),
          );
          expect(
            _fab(tester).isExtended,
            isTrue,
            reason: '${locale.languageCode} $name at ${width}dp, ${scale}x',
          );
        }
      }
    }
  });

  testWidgets('at large text a label that fits keeps the extended button', (
    tester,
  ) async {
    await loadBundledFonts(tester);
    // "New program" is 244 dp wide at 2.0x and 285 dp at 2.35x.
    for (final (width, scale) in [
      (360.0, 2.0),
      (393.0, 2.0),
      (440.0, 2.0),
      (440.0, 2.35),
    ]) {
      await _pump(
        tester,
        locale: const Locale('en'),
        width: width,
        scale: scale,
        label: 'New program',
      );
      expect(
        _fab(tester).isExtended,
        isTrue,
        reason: 'New program at ${width}dp, ${scale}x',
      );
    }
  });

  testWidgets('side insets narrow the room the button has', (tester) async {
    await loadBundledFonts(tester);
    // A tall window, so no short-window fold, with a 48 dp inset on each
    // side (a landscape tablet's cutout or navigation). "Neuer
    // Veranstaltungsort" at 2.0x is 393 dp: it fits 440 dp less the margins,
    // but not less the insets too.
    const insets = EdgeInsets.symmetric(horizontal: 48);
    final l10n = await AppLocalizations.delegate.load(const Locale('de'));
    await _pump(
      tester,
      locale: const Locale('de'),
      width: 440,
      scale: 2,
      label: l10n.venueNew,
      insets: insets,
    );
    final rect = tester.getRect(find.byKey(const ValueKey('fab')));
    expect(rect.left, greaterThanOrEqualTo(insets.left), reason: '$rect');
    expect(_fab(tester).isExtended, isFalse);
    expect(_fab(tester).tooltip, l10n.venueNew);
  });

  testWidgets('Bold Text: the label is measured in the weight it is drawn in', (
    tester,
  ) async {
    await loadBundledFonts(tester);
    // The app's label style is already bold, so here the label is set in the
    // regular weight, which Bold Text then thickens.
    final base = AppTheme.light;
    final theme = base.copyWith(
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        extendedTextStyle: base.textTheme.labelLarge!.copyWith(
          fontWeight: FontWeight.w400,
        ),
      ),
    );
    const label = 'Neuer Veranstaltungsort';
    Future<void> pump(double width, {required bool bold}) => _pump(
      tester,
      locale: const Locale('de'),
      width: width,
      scale: 2,
      label: label,
      boldText: bold,
      theme: theme,
    );
    // The regular-weight button's own width, in a window with room to spare.
    await pump(2000, bold: false);
    final regular = tester.getSize(find.byKey(const ValueKey('fab'))).width;
    // A window just wide enough for it and its margins.
    final width = regular + 32 + 0.5;
    await pump(width, bold: false);
    expect(_fab(tester).isExtended, isTrue, reason: 'the control fits');
    await pump(width, bold: true);
    final rect = tester.getRect(find.byKey(const ValueKey('fab')));
    expect(
      _fab(tester).isExtended,
      isFalse,
      reason: 'bold, the label no longer fits: $rect in ${width}dp',
    );
  });

  testWidgets('a short window still folds the button at default text', (
    tester,
  ) async {
    await _pump(
      tester,
      locale: const Locale('en'),
      width: 844,
      height: 390,
      scale: 1,
      label: 'New program',
    );
    expect(_fab(tester).isExtended, isFalse);
    expect(_fab(tester).tooltip, 'New program');
  });
}
