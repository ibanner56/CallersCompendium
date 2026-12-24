// Runs steps given as data, so scenes can be worked out and changed without a
// rebuild:
//   repl  a live command channel: video/bin/repl.py writes one step to
//         cmd.json; this runs it and answers in out.json (what is on screen
//         afterwards, plus a screenshot).
//   play  a whole scene: SCENE_FILE is a JSON list of steps, made from
//         video/script/tour_scenes.py. This is how the tour is recorded.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'director.dart';

/// The widget a step names: text (exact), has (contains), tip (tooltip), key,
/// sem (semantics label) or type (widget class). Of several matches, `i` picks
/// one, else the last. `row` keeps the match nearest the height of that text;
/// `any` also takes widgets that are not hit-testable (field hints, labels).
Finder by(Map<String, dynamic> c) {
  Finder f;
  if (c['text'] != null) {
    f = find.text(c['text'] as String);
  } else if (c['has'] != null) {
    f = find.textContaining(c['has'] as String);
  } else if (c['tip'] != null) {
    f = find.byTooltip(c['tip'] as String);
  } else if (c['key'] != null) {
    f = find.byKey(ValueKey<String>(c['key'] as String));
  } else if (c['sem'] != null) {
    f = find.bySemanticsLabel(RegExp(c['sem'] as String));
  } else if (c['type'] != null) {
    f = find.byWidgetPredicate(
      (w) => '${w.runtimeType}'.split('<').first == c['type'],
    );
  } else {
    throw ArgumentError('no finder in $c');
  }
  if (c['any'] != true) f = f.hitTestable();
  final i = c['i'] as int?;
  if (c['all'] == true) return f;
  return i == null || i < 0 ? f.last : f.at(i);
}

double _num(Object? v, double otherwise) =>
    (v as num?)?.toDouble() ?? otherwise;

/// Where a step points: a widget's centre (or `ax`,`ay` as fractions of its
/// size), moved by `dx`,`dy`; the matrix cell of `cellrow` and `cellcol`; or
/// the bare point `x`,`y`.
Offset _point(Director d, Map<String, dynamic> c) {
  if (c['x'] != null) return Offset(_num(c['x'], 0), _num(c['y'], 0));
  if (c['cellrow'] != null) {
    final r = d.t.getRect(
      find.textContaining(c['cellrow'] as String).hitTestable().first,
    );
    final k = d.t.getRect(
      find.textContaining(c['cellcol'] as String).hitTestable().first,
    );
    return Offset(k.center.dx, r.center.dy);
  }
  Rect r;
  if (c['row'] != null) {
    final y = d.t
        .getRect(find.textContaining(c['row'] as String).hitTestable().last)
        .center
        .dy;
    final all = by({...c, 'all': true});
    final rects =
        [for (var i = 0; i < all.evaluate().length; i++) d.t.getRect(all.at(i))]
          ..sort(
            (a, b) =>
                (a.center.dy - y).abs().compareTo((b.center.dy - y).abs()),
          );
    r = rects.first;
  } else {
    r = d.t.getRect(by(c));
  }
  return Offset(
    r.left + r.width * _num(c['ax'], 0.5) + _num(c['dx'], 0),
    r.top + r.height * _num(c['ay'], 0.5) + _num(c['dy'], 0),
  );
}

Future<void> _go(Director d, Map<String, dynamic> c, double secs) async {
  if (c['ensure'] == true) {
    await d.t.ensureVisible(by({...c, 'any': true}));
    await d.hold(0.3);
  }
  await d.t.pump();
  await d.glideToPoint(_point(d, c), secs: _num(c['secs'], secs));
}

/// Runs one step; [res] collects any answer it has.
Future<void> doStep(
  Director d,
  Map<String, dynamic> c,
  Map<String, dynamic> res,
) async {
  switch (c['op']) {
    case 'click':
      await _go(d, c, 0.6);
      await d.hold(0.2);
      await d.clickHere(after: _num(c['after'], 0.8));
    case 'move':
      await _go(d, c, 0.7);
      await d.hold(_num(c['after'], 0));
    case 'press':
      await d.clickHere(after: _num(c['after'], 0.8));
    case 'drag': // from the named widget by `by_x`,`by_y`, slowly
      await _go(d, c, 0.6);
      await d.hold(0.2);
      await d.drag(
        Offset(_num(c['by_x'], 0), _num(c['by_y'], 0)),
        secs: _num(c['over'], 1.0),
      );
      await d.hold(_num(c['after'], 0.8));
    case 'type':
      await d.type(
        c['file'] != null
            ? File('$kVideoDir/${c['file']}').readAsStringSync()
            : c['s'] as String,
        delayMs: c['delay'] as int? ?? 70,
        after: _num(c['after'], 0.4),
      );
    case 'save': // a text field's text to `file`, for a `type` step elsewhere
      final f = d.t.widget<EditableText>(by({...c, 'type': 'EditableText'}));
      File('$kVideoDir/${c['file']}').writeAsStringSync(f.controller.text);
    case 'key':
      await d.key(c['s'] as String, after: _num(c['after'], 0.4));
    case 'clip':
      await d.setClipboard(c['s'] as String);
    case 'wheel':
      await d.wheel(c['n'] as int, each: _num(c['each'], 0.12));
    case 'hold':
      await d.hold(_num(c['s'], 0.5));
    case 'wait':
      await d.waitFor(by({...c, 'all': true}), timeout: _num(c['for'], 60));
    case 'gone':
      final f = by({...c, 'all': true});
      for (var i = 0; f.evaluate().isNotEmpty; i++) {
        if (i > 600) throw TestFailure('still there: $c');
        await d.hold(0.1);
      }
    case 'line':
      d.line(c['id'] as String, gap: _num(c['gap'], 0.6));
    case 'end':
      await d.endLine(gapOnly: c['tight'] == true);
    case 'at': // wait until `s` seconds into the current line
      await d.untilInLine(_num(c['s'], 0));
    case 'roll':
      await d.roll(lead: _num(c['lead'], 0.5));
    case 'cut':
      d.cutIn();
    case 'resume':
      d.cutOut();
    case 'texts':
      d.dumpTexts(c['tag'] as String? ?? 'here');
    case 'shot':
      await d.screenshot(c['tag'] as String? ?? 'here');
    case 'rect':
      final r = d.t.getRect(by(c));
      res['rect'] = [r.left, r.top, r.width, r.height];
    case 'count':
      res['count'] = by({...c, 'all': true}).evaluate().length;
    case 'types': // widget classes on screen, for finding switches and fields
      final n = <String, int>{};
      for (final e
          in find.byWidgetPredicate((_) => true).hitTestable().evaluate()) {
        n.update('${e.widget.runtimeType}', (v) => v + 1, ifAbsent: () => 1);
      }
      res['types'] = n;
    default:
      throw ArgumentError('unknown step $c');
  }
}

Future<void> play(Director d) async {
  final file = Platform.environment['SCENE_FILE']!;
  final steps = jsonDecode(File(file).readAsStringSync()) as List<dynamic>;
  for (var i = 0; i < steps.length; i++) {
    final c = steps[i] as Map<String, dynamic>;
    try {
      // `if`: only when that text is on screen.
      final cond = c['if'] as String?;
      if (cond != null &&
          find.textContaining(cond).hitTestable().evaluate().isEmpty) {
        continue;
      }
      await doStep(d, c, {});
    } catch (e) {
      throw TestFailure(
        'step ${i + 1} $c: ${'$e'.split('\n').take(4).join(' | ')}',
      );
    }
  }
}

Future<void> repl(Director d) async {
  final dir = Directory(
    Platform.environment['REPL_DIR'] ?? '$kVideoDir/work/repl',
  )..createSync(recursive: true);
  final cmd = File('${dir.path}/cmd.json');
  final out = File('${dir.path}/out.json');
  if (cmd.existsSync()) cmd.deleteSync();
  out.writeAsStringSync(jsonEncode({'ready': true}));
  while (true) {
    await d.hold(0.1);
    if (!cmd.existsSync()) continue;
    final c = jsonDecode(cmd.readAsStringSync()) as Map<String, dynamic>;
    cmd.deleteSync();
    final res = <String, dynamic>{'id': c['id']};
    if (c['op'] == 'quit') {
      out.writeAsStringSync(jsonEncode(res));
      return;
    }
    try {
      final steps = c['steps'] as List<dynamic>? ?? [c];
      for (final s in steps) {
        await doStep(d, s as Map<String, dynamic>, res);
      }
    } catch (e) {
      res['error'] = '$e'.split('\n').take(6).join(' | ');
    }
    await d.hold(_num(c['wait'], 0.3));
    d.dumpTexts('repl');
    res['texts'] = File(
      '${d.outDir}/${d.scene}.repl.texts.txt',
    ).readAsStringSync();
    if (c['shot'] != false) {
      await Process.run(
        'import',
        ['-window', 'root', '-resize', '50%', '${dir.path}/shot.png'],
        environment: {'DISPLAY': kDisplay},
      );
    }
    out.writeAsStringSync(jsonEncode(res));
  }
}
