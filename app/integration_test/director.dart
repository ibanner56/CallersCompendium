// Intro-video recording harness: the Director drives the real app the way a
// person would, so the recording shows a real cursor, real hover and real
// typing. It moves and clicks the X pointer through a long-lived XTest helper
// (video/bin/pointer.py) in smooth, eased glides, types and places the window
// with xdotool, records the screen with ffmpeg, and writes a cue log the
// assembler uses to place each narration line and jump cut.
//
// Lives only on the intro-video branch; see video/README.md. Not for main.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Read when the app starts, so one build records every scene, on any display.
final String kVideoDir = Platform.environment['VIDEO_DIR']!;
final String kDisplay = Platform.environment['DISPLAY'] ?? ':99';
// WIN_SIZE (such as 1360x1480) records a smaller window, for scenes that show
// two devices side by side.
final List<int> _size = (Platform.environment['WIN_SIZE'] ?? '2880x1620')
    .split('x')
    .map(int.parse)
    .toList();
final int kScreenW = _size[0], kScreenH = _size[1];

double get _now => DateTime.now().microsecondsSinceEpoch / 1e6;

class Director {
  Director(this.t, this.scene);

  final WidgetTester t;
  final String scene;
  final Map<String, double> _pace = {};
  late final IOSink _cues;
  Process? _ff;
  double dpr = 2;
  int winX = 0, winY = 0;
  double _lineEnd = 0;

  String get outDir => '$kVideoDir/work/rec';

  Future<void> init() async {
    Directory(outDir).createSync(recursive: true);
    final pace = File('$kVideoDir/vo/pace.json');
    if (pace.existsSync()) {
      (jsonDecode(pace.readAsStringSync()) as Map<String, dynamic>).forEach(
        (k, v) => _pace[k] = (v as num).toDouble(),
      );
    }
    _cues = File('$outDir/$scene.cues').openWrite();
    dpr = t.view.devicePixelRatio;
    await _startPointer();
    await _placeWindow();
    // Park the pointer somewhere neutral before the camera rolls.
    await _moveTo(Offset(kScreenW * 2 / 3, kScreenH / 2));
  }

  /// Size the app window to fill the virtual screen and note where it is.
  Future<void> _placeWindow() async {
    String? id;
    for (var i = 0; i < 100 && (id == null || id.isEmpty); i++) {
      final r = await _x(['search', '--onlyvisible', '--name', 'Compendium']);
      id = (r.stdout as String)
          .trim()
          .split('\n')
          .where((s) => s.isNotEmpty)
          .lastOrNull;
      if (id == null) await hold(0.1);
    }
    if (id == null) throw StateError('app window not found');
    await _x(['windowmove', id, '0', '0']);
    await _x(['windowsize', id, '$kScreenW', '$kScreenH']);
    await hold(1.0);
    final g = (await _x(['getwindowgeometry', id])).stdout as String;
    final m = RegExp(r'Position: (\d+),(\d+)').firstMatch(g);
    if (m != null) {
      winX = int.parse(m.group(1)!);
      winY = int.parse(m.group(2)!);
    }
  }

  Future<ProcessResult> _x(List<String> args) =>
      Process.run('xdotool', args, environment: {'DISPLAY': kDisplay});

  void cue(String label) =>
      _cues.writeln('$scene $label ${_now.toStringAsFixed(3)}');

  // ---- time ---------------------------------------------------------------

  /// Waits in real time while the app keeps drawing frames.
  Future<void> hold(double secs) async {
    final end = _now + secs;
    while (_now < end) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      await t.pump();
    }
  }

  /// Starts narration line [id]: logs its cue and returns its spoken length.
  /// Actions that follow happen while it is spoken; [endLine] waits out the rest.
  double line(String id, {double gap = 0.6}) {
    cue('line $id');
    final d = _pace[id] ?? 4.0; // as in assemble.py
    _gap = gap;
    _lineStart = _now;
    _lineEnd = _now + d + gap;
    return d;
  }

  /// Waits until the current line (plus its gap) has finished. With
  /// [gapOnly], only the line itself (a beat already overran it).
  Future<void> endLine({bool gapOnly = false}) async {
    final left = _lineEnd - _now - (gapOnly ? _gap : 0);
    if (left > 0) await hold(left);
  }

  double _gap = 0.6;
  double _lineStart = 0;

  /// Waits until [secs] into the current line, so a beat lands on the word
  /// that names it.
  Future<void> untilInLine(double secs) async {
    final left = _lineStart + secs - _now;
    if (left > 0) await hold(left);
  }

  // ---- recording ----------------------------------------------------------

  bool rolling = false;

  /// Starts the camera (after any off-camera setup) and holds a beat.
  Future<void> roll({double lead = 0.5}) async {
    await startRecording();
    rolling = true;
    await hold(lead);
  }

  /// Marks a jump cut: footage between [cutIn] and the matching [cutOut] is
  /// dropped by the assembler (used for waits and for repeat navigation, never
  /// to hurry an action the viewer is meant to follow).
  /// Time inside a cut does not count toward the line being spoken: the
  /// viewer never sees it, so the line's wait is extended by the cut's length.
  void cutIn() {
    cue('cut_in');
    _cutAt = _now;
  }

  void cutOut() {
    cue('cut_out');
    if (_cutAt != null) {
      _lineEnd += _now - _cutAt!;
      _lineStart += _now - _cutAt!;
    }
    _cutAt = null;
  }

  double? _cutAt;

  Future<void> startRecording() async {
    final out = '$outDir/$scene.mp4';
    _ff = await Process.start('ffmpeg', [
      '-y',
      '-loglevel',
      'info',
      '-f',
      'x11grab',
      '-draw_mouse',
      '1',
      '-framerate',
      '30',
      '-video_size',
      '${kScreenW}x$kScreenH',
      '-i',
      '$kDisplay.0+0,0',
      '-c:v',
      'libx264',
      '-preset',
      'ultrafast',
      '-crf',
      '16',
      '-pix_fmt',
      'yuv420p',
      out,
    ]);
    // The cue clock is the first captured frame's wall-clock time, which
    // x11grab prints as the input's "start:" in ffmpeg's banner. (The first
    // progress line arrives ~0.6 s later, so using it would place every line
    // and cut early.)
    final started = Completer<void>();
    var log = '';
    _ff!.stderr.transform(utf8.decoder).listen((s) {
      if (started.isCompleted) return;
      log += s;
      final m = RegExp(r'start: (\d+\.\d+)').firstMatch(log);
      if (m != null && log.contains('frame=')) {
        _cues.writeln('$scene ffstart ${m.group(1)}');
        started.complete();
      }
    });
    _ff!.stdout.drain<void>();
    try {
      await started.future.timeout(const Duration(seconds: 20));
    } catch (_) {
      _ff!.kill();
      rethrow;
    }
  }

  Future<void> stopRecording() async {
    cue('stop');
    // Save the cues before anything below can throw.
    await _cues.flush();
    await _cues.close();
    _ptr?.kill();
    _ff?.stdin.write('q');
    await _ff?.stdin.flush();
    await _ff?.exitCode.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _ff?.kill();
        return -1;
      },
    );
  }

  // ---- pointer and keyboard -------------------------------------------------

  Offset _screen(Offset logical) =>
      Offset(winX + logical.dx * dpr, winY + logical.dy * dpr);

  // The pointer runs through one long-lived helper (video/bin/pointer.py):
  // forking xdotool from this large process cost ~0.3 s per call, which made
  // glides steppy and padded every click.
  Process? _ptr;
  final _ptrReplies = <Completer<String>>[];
  Offset _pos = Offset.zero;

  Future<void> _startPointer() async {
    _ptr = await Process.start(
      '$kVideoDir/.venv/bin/python',
      ['-I', '$kVideoDir/bin/pointer.py'],
      environment: {'DISPLAY': kDisplay},
    );
    _ptr!.stdout.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (l) {
        if (_ptrReplies.isNotEmpty) _ptrReplies.removeAt(0).complete(l);
      },
    );
    _ptr!.stderr.transform(utf8.decoder).listen(stderr.write);
    final w = (await _send('where')).split(' ');
    _pos = Offset(double.parse(w[0]), double.parse(w[1]));
  }

  Future<String> _send(String cmd) {
    final c = Completer<String>();
    _ptrReplies.add(c);
    _ptr!.stdin.writeln(cmd);
    return c.future.timeout(const Duration(seconds: 10));
  }

  Future<void> _moveTo(Offset p) async {
    _pos = p;
    await _send('move ${p.dx.round()} ${p.dy.round()}');
  }

  /// Glides the pointer to [f] (its centre, or [at] as a fraction of its size)
  /// over [secs], eased, so a viewer can follow it.
  Future<void> glideTo(
    Finder f, {
    double secs = 0.75,
    Offset at = const Offset(0.5, 0.5),
    bool ensure = false,
  }) async {
    if (ensure) await t.ensureVisible(f.first);
    await t.pump();
    final r = t.getRect(f.first);
    await glideToPoint(
      Offset(r.left + r.width * at.dx, r.top + r.height * at.dy),
      secs: secs,
    );
  }

  Future<void> glideToPoint(Offset logical, {double secs = 0.75}) async {
    final to = _screen(logical);
    final from = _pos;
    final dist = (to - from).distance;
    final dur = dist < 4
        ? 0.0
        : math.max(0.25, math.min(secs, 0.25 + dist / 2400));
    final start = _now;
    while (true) {
      final k = dur == 0 ? 1.0 : ((_now - start) / dur).clamp(0.0, 1.0);
      final e = k < 0.5 ? 4 * k * k * k : 1 - math.pow(-2 * k + 2, 3) / 2;
      final p = Offset.lerp(from, to, e.toDouble())!;
      await _moveTo(p);
      await t.pump();
      if (k >= 1) break;
    }
  }

  /// Glide, pause a beat so the viewer sees the target, click, then let the
  /// result settle on screen for [after] seconds.
  Future<void> click(
    Finder f, {
    double after = 0.8,
    double secs = 0.6,
    bool ensure = false,
    Offset at = const Offset(0.5, 0.5),
  }) async {
    await glideTo(f, secs: secs, ensure: ensure, at: at);
    await hold(0.2);
    await _send('click');
    await hold(after);
  }

  /// Clicks wherever the pointer is now.
  Future<void> clickHere({double after = 0.8}) async {
    await _send('click');
    await hold(after);
  }

  /// Presses, drags by [by] over [secs] and lets go.
  Future<void> drag(Offset by, {double secs = 1.0}) async {
    final from = _pos, start = _now;
    await _send('down');
    await hold(0.35);
    for (var k = 0.0; k < 1;) {
      k = ((_now - start - 0.35) / secs).clamp(0.0, 1.0);
      await _moveTo(from + by * dpr * k);
      await t.pump();
    }
    await hold(0.3);
    await _send('up');
  }

  /// Types like a person (about 14 characters a second).
  Future<void> type(String text, {int delayMs = 70, double after = 0.4}) async {
    await _x(['type', '--delay', '$delayMs', text]);
    await hold(after);
  }

  Future<void> key(String keys, {double after = 0.4}) async {
    await _x(['key', keys]);
    await hold(after);
  }

  /// Scrolls the wheel over the pointer: positive [notches] scrolls down.
  Future<void> wheel(int notches, {double each = 0.12}) async {
    for (var i = 0; i < notches.abs(); i++) {
      await _send('wheel ${notches > 0 ? 1 : -1}');
      await hold(each);
    }
  }

  /// Puts text on the clipboard (for a paste the viewer sees land at once).
  Future<void> setClipboard(String text) async {
    final p = await Process.start(
      'xclip',
      ['-selection', 'clipboard'],
      environment: {'DISPLAY': kDisplay},
    );
    p.stdin.write(text);
    await p.stdin.close();
    await p.exitCode;
  }

  /// Waits (without recording-time pressure) until [f] appears.
  Future<void> waitFor(Finder f, {double timeout = 30}) async {
    final end = _now + timeout;
    while (f.evaluate().isEmpty) {
      if (_now > end) throw TestFailure('timed out waiting for $f');
      await hold(0.1);
    }
  }

  /// Every visible text on screen, for working out what to click.
  void dumpTexts(String tag) {
    final seen = <String>[];
    for (final e in find.byType(Text).hitTestable().evaluate()) {
      final w = e.widget as Text;
      final s = w.data ?? w.textSpan?.toPlainText() ?? '';
      if (s.trim().isNotEmpty) seen.add(s.replaceAll('\n', ' '));
    }
    File('$outDir/$scene.$tag.texts.txt').writeAsStringSync(seen.join('\n'));
  }

  Future<void> screenshot(String tag) async {
    await Process.run(
      'import',
      ['-window', 'root', '$outDir/$scene.$tag.png'],
      environment: {'DISPLAY': kDisplay},
    );
  }
}
