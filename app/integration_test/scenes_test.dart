// Intro-video scenes. Each scene is one testWidgets run, selected with
// the SCENE environment variable; the Director (director.dart) records it.
// Lives only on the intro-video branch; see video/README.md. Not for main.
import 'dart:io';

import 'package:compendium_app/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'director.dart';
import 'repl.dart';
import 'pitch_scenes.dart';

final String kScene = Platform.environment['SCENE'] ?? 'probe';

typedef Scene = Future<void> Function(Director d);

final Map<String, Scene> scenes = {
  'probe': probe,
  'repl': repl,
  ...pitchScenes,
};

Future<void> probe(Director d) async {
  await d.hold(2);
  d.dumpTexts('start');
  await d.screenshot('start');
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Let the real X pointer and keyboard (xdotool) reach the app, as a person's would.
  binding.shouldPropagateDevicePointerEvents = true;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets(kScene, (t) async {
    // Scenes without Dart of their own are played from a step file.
    final scene =
        scenes[kScene] ??
        (Platform.environment['SCENE_FILE'] == null ? null : play);
    final err = File('$kVideoDir/work/rec/$kScene.error');
    if (err.existsSync()) err.deleteSync();
    var code = 0;
    Director? d;
    try {
      if (scene == null) throw ArgumentError('unknown scene $kScene');
      // OPEN_FILE starts the app as if that file had been opened with it.
      final open = Platform.environment['OPEN_FILE'];
      app.main([?open]);
      // The bootstrap (database open, seed, migrations) finishes on its own time.
      for (
        var i = 0;
        find.text('Collection').hitTestable().evaluate().isEmpty;
        i++
      ) {
        if (i > 600) throw StateError('the app never reached the Collection');
        await t.pump(const Duration(milliseconds: 100));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      d = Director(t, kScene);
      await d.init();
      await d.hold(1.5);
      // A scene calls d.roll() once its off-camera preparation is done.
      await scene(d);
    } catch (e, st) {
      // The driver connection drops on exit, so say what went wrong here.
      err.writeAsStringSync('$e\n$st');
      stderr.writeln('SCENE FAILED: $e');
      await d?.screenshot('error');
      code = 1;
    } finally {
      if (d != null && d.rolling) await d.stopRecording();
      d?.dumpTexts('end');
    }
    exit(code);
  }, timeout: const Timeout(Duration(minutes: 40)));
}
