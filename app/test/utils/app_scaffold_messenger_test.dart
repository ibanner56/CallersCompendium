import 'dart:io';

import 'package:compendium_app/src/utils/app_scaffold_messenger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Scaffold under an [AppScaffoldMessenger], with the messenger handed to
/// [onReady] once built. [accessibleNavigation] as assistive technology sets
/// it.
Widget _harness(
  void Function(ScaffoldMessengerState) onReady, {
  bool accessibleNavigation = false,
}) {
  return MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(accessibleNavigation: accessibleNavigation),
      child: child!,
    ),
    home: AppScaffoldMessenger(
      child: Scaffold(
        body: Builder(
          builder: (context) {
            onReady(ScaffoldMessenger.of(context));
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
}

SnackBar _notice(String text, {Key? key}) => SnackBar(
  key: key,
  content: Text(text),
  duration: const Duration(seconds: 2),
);

/// Plays out whatever the messenger holds, counting how many snackbars
/// reading [text] come on screen. Each shown snackbar gets its own key from
/// the messenger (a fresh fallback key), so two back to back with the same
/// text still count as two.
Future<int> _timesShown(WidgetTester tester, String text) async {
  final seen = <Key?>{};
  // A deadline rather than a fixed count: each notice takes 2 s plus its
  // entrance and exit, and 30 s is far more than this test ever queues.
  for (var elapsed = 0; elapsed < 30000; elapsed += 100) {
    await tester.pump(const Duration(milliseconds: 100));
    final bars = find.ancestor(
      of: find.text(text),
      matching: find.byType(SnackBar),
    );
    for (final element in bars.evaluate()) {
      seen.add(element.widget.key);
    }
  }
  return seen.length;
}

/// Every `ScaffoldMessenger(` constructed in [source], and every
/// `scaffoldMessengerKey:` (which would aim the app's key at MaterialApp's
/// stock messenger), by line, ignoring comments.
List<int> stockMessengerLines(String source) {
  final pattern = RegExp(
    r'(?<![A-Za-z_])ScaffoldMessenger\(|scaffoldMessengerKey\s*:',
  );
  final lines = source.split('\n');
  return [
    for (var i = 0; i < lines.length; i++)
      if (pattern.hasMatch(lines[i].split('//').first)) i + 1,
  ];
}

void main() {
  late ScaffoldMessengerState messenger;

  testWidgets('identical plain notices queued together show once', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    final first = messenger.showSnackBar(_notice('Sync decision applied.'));
    final second = messenger.showSnackBar(_notice('Sync decision applied.'));
    messenger.showSnackBar(_notice('Sync decision applied.'));
    // The repeat hands back the controller of the one already there.
    expect(identical(first, second), isTrue);
    expect(await _timesShown(tester, 'Sync decision applied.'), 1);
  });

  testWidgets('a repeat behind a different notice shows again, keeping the '
      'order', (tester) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    messenger
      ..showSnackBar(_notice('Sync decision applied.'))
      ..showSnackBar(_notice('Saved.'))
      ..showSnackBar(_notice('Sync decision applied.'));
    expect(await _timesShown(tester, 'Sync decision applied.'), 2);
  });

  testWidgets('a removed notice does not absorb the same one shown next', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    final first = messenger.showSnackBar(_notice('Sync decision applied.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Removed at once; its closed future settles only after this turn.
    messenger.removeCurrentSnackBar();
    final second = messenger.showSnackBar(_notice('Sync decision applied.'));
    expect(identical(first, second), isFalse);
    expect(await _timesShown(tester, 'Sync decision applied.'), 1);
  });

  testWidgets('a second remove in the same turn leaves the next notice '
      'absorbing nothing', (tester) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    messenger
      ..showSnackBar(_notice('One.'))
      ..showSnackBar(_notice('Two.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Both gone at once: 'Two.' must not stay counted as waiting.
    messenger
      ..removeCurrentSnackBar()
      ..removeCurrentSnackBar();
    messenger.showSnackBar(_notice('Two.'));
    expect(await _timesShown(tester, 'Two.'), 1);
  });

  testWidgets('different notices each show', (tester) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    messenger
      ..showSnackBar(_notice('One.'))
      ..showSnackBar(_notice('Two.'));
    var one = false;
    var two = false;
    for (var elapsed = 0; elapsed < 30000; elapsed += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      one |= find.text('One.').evaluate().isNotEmpty;
      two |= find.text('Two.').evaluate().isNotEmpty;
    }
    expect((one, two), (true, true));
  });

  testWidgets('the same notice after the first has gone shows again', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    messenger.showSnackBar(_notice('Sync decision applied.'));
    expect(await _timesShown(tester, 'Sync decision applied.'), 1);
    messenger.showSnackBar(_notice('Sync decision applied.'));
    expect(await _timesShown(tester, 'Sync decision applied.'), 1);
  });

  testWidgets('a notice that is leaving does not absorb a new one', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    final first = messenger.showSnackBar(_notice('Sync decision applied.'));
    // Two frames: the entrance starts on the first and has finished by the
    // second.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Hidden, and still on its way out, when the same message comes again.
    messenger.hideCurrentSnackBar();
    final second = messenger.showSnackBar(_notice('Sync decision applied.'));
    expect(identical(first, second), isFalse);
    expect(await _timesShown(tester, 'Sync decision applied.'), 2);
  });

  testWidgets('notices cleared from the queue no longer absorb new ones', (
    tester,
  ) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    messenger
      ..showSnackBar(_notice('Shown.'))
      ..showSnackBar(_notice('Queued.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // The messenger drops 'Queued.' without closing it; it must not stay
    // counted as waiting.
    messenger
      ..clearSnackBars()
      ..showSnackBar(_notice('Queued.'));
    expect(await _timesShown(tester, 'Queued.'), 1);
  });

  testWidgets('with assistive technology on, two hides in one turn leave the '
      'next notice absorbing nothing', (tester) async {
    await tester.pumpWidget(
      _harness((m) => messenger = m, accessibleNavigation: true),
    );
    messenger
      ..showSnackBar(_notice('One.'))
      ..showSnackBar(_notice('Two.'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // The messenger takes each out at once rather than animating it out.
    messenger
      ..hideCurrentSnackBar()
      ..hideCurrentSnackBar();
    messenger.showSnackBar(_notice('Two.'));
    expect(await _timesShown(tester, 'Two.'), 1);
  });

  testWidgets('a snackbar with an action never folds', (tester) async {
    await tester.pumpWidget(_harness((m) => messenger = m));
    SnackBar withAction() => SnackBar(
      content: const Text('Retry?'),
      duration: const Duration(seconds: 2),
      persist: false,
      action: SnackBarAction(label: 'Retry', onPressed: () {}),
    );
    final first = messenger.showSnackBar(withAction());
    final second = messenger.showSnackBar(withAction());
    expect(identical(first, second), isFalse);
    expect(await _timesShown(tester, 'Retry?'), 2);
  });

  test('every ScaffoldMessenger in lib/ is the app\'s own', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (path.startsWith('lib/l10n/')) continue;
      for (final line in stockMessengerLines(entity.readAsStringSync())) {
        offenders.add('$path:$line');
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Use AppScaffoldMessenger (lib/src/utils/app_scaffold_messenger.dart),'
          ' which folds repeats of a plain notice into one.',
    );
  });

  test(
    'the scan sees a stock messenger and ignores the app\'s and comments',
    () {
      expect(stockMessengerLines('child: ScaffoldMessenger(child: x),'), [1]);
      expect(stockMessengerLines('scaffoldMessengerKey: _key,'), [1]);
      expect(
        stockMessengerLines('child: AppScaffoldMessenger(child: x),'),
        isEmpty,
      );
      expect(stockMessengerLines('ScaffoldMessenger.of(context)'), isEmpty);
      expect(stockMessengerLines('// a ScaffoldMessenger( in prose'), isEmpty);
    },
  );
}
