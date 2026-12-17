// SPIKE (B03): profile-mode benchmark for Find highlighting in the user guide.
// Throwaway; see spike/b03-highlight/REPORT.md. Build and run:
//   flutter build linux --profile -t lib/spike_b03_bench.dart
//   xvfb-run -s '-screen 0 1280x1024x24' build/linux/x64/profile/bundle/compendium_app
// Prints one JSON line prefixed "B03BENCH " and exits.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'src/screens/user_guide/user_guide_doc_view.dart';
import 'src/theme/app_theme.dart';

final _host = GlobalKey<_HostState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final bytes = await rootBundle.load('assets/docs/user/imports.md');
  final data = utf8.decode(bytes.buffer.asUint8List());
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery.withNoTextScaling(
        child: Builder(
          builder: (context) => MediaQuery(
            // Reveal jumps instead of animating, so one step is one frame.
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: _Host(key: _host, data: data),
          ),
        ),
      ),
    ),
  );
  unawaited(_run());
}

class _Host extends StatefulWidget {
  const _Host({super.key, required this.data});
  final String data;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  String query = '';
  int current = -1;
  int generation = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: UserGuideDocView(
      key: ValueKey(generation),
      docId: 'imports.md',
      data: widget.data,
      onTapLink: (_) {},
      findQuery: query,
      currentMatch: current,
    ),
  );
}

final List<FrameTiming> _timings = [];

Future<void> _settle() async {
  await SchedulerBinding.instance.endOfFrame;
  await Future<void>.delayed(const Duration(milliseconds: 50));
}

/// Applies [change], then returns the UI-thread wall time until the frame
/// that shows it is done, plus that frame's engine build/raster timings.
Future<Map<String, double>> _step(void Function(_HostState) change) async {
  await _settle();
  _timings.clear();
  final sw = Stopwatch()..start();
  _host.currentState!.setState(() => change(_host.currentState!));
  await SchedulerBinding.instance.endOfFrame;
  final wall = sw.elapsedMicroseconds / 1000;
  // Frame timings arrive batched: collect for a while and keep the worst
  // frame, which is the one that rebuilt the guide.
  await Future<void>.delayed(const Duration(milliseconds: 1200));
  final t = _timings.isEmpty
      ? null
      : _timings.reduce((a, b) => a.buildDuration > b.buildDuration ? a : b);
  stdout.writeln('B03   frames in window: ${_timings.length}');
  return {
    'wall': wall,
    if (t != null) 'build': t.buildDuration.inMicroseconds / 1000,
    if (t != null) 'raster': t.rasterDuration.inMicroseconds / 1000,
  };
}

Future<void> _run() async {
  SchedulerBinding.instance.addTimingsCallback(_timings.addAll);
  await Future<void>.delayed(const Duration(seconds: 3));
  final results = <String, List<Map<String, double>>>{};
  stdout.writeln('B03 started');
  void add(String k, Map<String, double> v) {
    stdout.writeln('B03 step $k $v');
    results.putIfAbsent(k, () => []).add(v);
  }

  const keys = ['s', 'sp', 'spr', 'spre', 'sprea', 'spreadsheet'];
  for (var round = 0; round < 3; round++) {
    // Baseline: re-open the chapter from scratch with no query.
    add('reopen chapter, no query', await _step((s) {
      s.query = '';
      s.current = -1;
      s.generation++;
    }));
    for (final q in keys) {
      add('type "$q"', await _step((s) {
        s.query = q;
        s.current = -1;
      }));
    }
    add('settle: current = 0 (reveal)', await _step((s) => s.current = 0));
    add('next match', await _step((s) => s.current = 1));
    add('next match', await _step((s) => s.current = 2));
    add('clear query', await _step((s) {
      s.query = '';
      s.current = -1;
    }));
  }

  Map<String, double> median(List<Map<String, double>> xs) {
    final out = <String, double>{};
    for (final k in xs.first.keys) {
      final v = xs.map((x) => x[k] ?? double.nan).toList()..sort();
      out[k] = double.parse(v[v.length ~/ 2].toStringAsFixed(1));
    }
    out['n'] = xs.length.toDouble();
    return out;
  }

  final summary = {
    for (final e in results.entries) e.key: median(e.value.skip(1).toList()),
  };
  stdout.writeln('B03BENCH ${jsonEncode(summary)}');
  await stdout.flush();
  exit(0);
}
