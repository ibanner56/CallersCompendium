import 'dart:async';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers the bundled font files under the family names the theme uses, so
/// a widget test measures text with real glyph widths. Call it from inside a
/// test, before pumping; from a setUpAll callback, use [registerBundledFonts].
///
/// The default Ahem test font draws every glyph as a full-em box, which
/// roughly doubles some overflows and hides others (it misled an earlier
/// dance-editor fix). Any test that asserts "this fits" at a given width or text
/// scale needs the real fonts. Run from the `app` directory, which
/// `flutter test` does.
///
/// It runs [registerBundledFonts] under [WidgetTester.runAsync]: the engine's
/// font-change messages arrive on real event-loop turns, which the test's
/// fake-async zone never waits for.
Future<void> loadBundledFonts(WidgetTester tester) =>
    tester.runAsync(registerBundledFonts);

/// [loadBundledFonts] for code outside a test's fake-async zone, such as a
/// setUpAll callback. Inside a widget test's body it would never return.
///
/// Each font file the engine loads posts a "fontsChange" system message, and
/// every text render object that hears it schedules a frame callback to
/// re-measure. This returns only once all of those messages have been
/// handled. One handled after the test has pumped its widgets leaves a frame
/// callback pending when the test ends, which fails the test with "An
/// animation is still running even after the widget tree was disposed"
/// (from Flutter 3.50, #2702).
Future<void> registerBundledFonts() async {
  var pending = 0;
  var allLoaded = false;
  final allHandled = Completer<void>();
  void onFontsChange() {
    pending--;
    if (allLoaded && pending == 0) allHandled.complete();
  }

  final systemFonts = PaintingBinding.instance.systemFonts
    ..addListener(onFontsChange);
  try {
    Future<void> load(String family, List<String> files) async {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(
          Future.value(
            ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync()),
          ),
        );
      }
      pending += files.length;
      await loader.load();
    }

    await load('AtkinsonHyperlegible', [
      'AtkinsonHyperlegible-Regular.ttf',
      'AtkinsonHyperlegible-Bold.ttf',
    ]);
    await load('Roboto', ['Roboto-VariableFont.ttf']);
    await load('Fraunces', ['Fraunces-VariableFont.ttf']);
    await load('DejaVuSansMono', ['DejaVuSansMono-Regular-Subset.ttf']);
    allLoaded = true;
    if (pending > 0) {
      await allHandled.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => throw StateError(
          '$pending font-change messages were never handled',
        ),
      );
    }
  } finally {
    systemFonts.removeListener(onFontsChange);
  }
}
