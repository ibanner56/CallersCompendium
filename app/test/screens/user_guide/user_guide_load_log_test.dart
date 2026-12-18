import 'dart:typed_data';

import 'package:compendium_app/src/diagnostics/crash_reporter.dart';
import 'package:compendium_app/src/diagnostics/error_log.dart';
import 'package:compendium_app/src/screens/user_guide/user_guide_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/l10n_harness.dart';

class _Sink implements CrashLogSink {
  final entries = <(Object, String)>[];

  @override
  void record(Object error, StackTrace? stack, {required String source}) =>
      entries.add((error, source));
}

/// A bundle whose manifest lists the hub guide but whose reads all fail, or
/// (with [failManifest]) whose manifest itself cannot be read.
class _FailingBundle extends AssetBundle {
  _FailingBundle({this.failManifest = false});

  final bool failManifest;

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin' && !failManifest) {
      return const StandardMessageCodec().encodeMessage(<String, Object>{
        'assets/docs/user/README.md': [
          {'asset': 'assets/docs/user/README.md'},
        ],
      })!;
    }
    throw FlutterError('Unreadable fixture $key');
  }

  @override
  Future<T> loadStructuredData<T>(
    String key,
    Future<T> Function(String value) parser,
  ) async => throw FlutterError('Unreadable fixture $key');
}

Future<void> _pump(WidgetTester tester, AssetBundle bundle) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: testLocalizationsDelegates,
      supportedLocales: testSupportedLocales,
      home: Scaffold(body: UserGuideScreen(bundle: bundle)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late _Sink sink;

  setUp(() {
    sink = _Sink();
    installCaughtErrorLog(sink);
  });
  tearDown(resetCaughtErrorLogForTesting);

  testWidgets('a guide page that fails to load is logged once', (tester) async {
    await _pump(tester, _FailingBundle());

    expect(
      find.byKey(const ValueKey('user-guide-open-online')),
      findsOneWidget,
    );
    expect(sink.entries, hasLength(1));
    expect(sink.entries.single.$2, 'user_guide_screen._loadCurrent');
    expect(sink.entries.single.$1.toString(), contains('Unreadable fixture'));

    // Rebuilding the FutureBuilder (a text-scale change reaches it through
    // MediaQuery without recreating the screen) must not log it again.
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    await tester.pumpAndSettle();
    expect(sink.entries, hasLength(1));
  });

  testWidgets('a guide list that fails to load is logged once', (tester) async {
    await _pump(tester, _FailingBundle(failManifest: true));

    expect(
      find.byKey(const ValueKey('user-guide-open-online')),
      findsOneWidget,
    );
    expect(sink.entries, hasLength(1));
    expect(sink.entries.single.$2, 'user_guide_screen._loadDocs');
  });
}
