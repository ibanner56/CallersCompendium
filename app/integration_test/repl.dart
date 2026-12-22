// A live command channel into the running app, for working out the scenes:
// video/bin/repl.py writes work/repl/cmd.json; this executes it and answers in
// work/repl/out.json (what is on screen afterwards, plus a screenshot).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'director.dart';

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
  } else {
    throw ArgumentError('no finder in $c');
  }
  if (c['any'] != true) f = f.hitTestable();
  final i = c['i'] as int?;
  if (c['all'] == true) return f;
  return i == null || i < 0 ? f.last : f.at(i);
}

Future<void> repl(Director d) async {
  final dir = Directory('$kVideoDir/work/repl')..createSync(recursive: true);
  final cmd = File('${dir.path}/cmd.json');
  final out = File('${dir.path}/out.json');
  if (cmd.existsSync()) cmd.deleteSync();
  out.writeAsStringSync(jsonEncode({'ready': true}));
  while (true) {
    await d.hold(0.2);
    if (!cmd.existsSync()) continue;
    final c = jsonDecode(cmd.readAsStringSync()) as Map<String, dynamic>;
    cmd.deleteSync();
    final res = <String, dynamic>{'id': c['id']};
    try {
      switch (c['op']) {
        case 'quit':
          out.writeAsStringSync(jsonEncode(res..['ok'] = true));
          return;
        case 'click' when c['dx'] != null || c['dy'] != null:
          final r = d.t.getRect(by(c));
          await d.glideToPoint(
            r.center +
                Offset(
                  (c['dx'] as num? ?? 0).toDouble(),
                  (c['dy'] as num? ?? 0).toDouble(),
                ),
            secs: 0.3,
          );
          await d.hold(0.2);
          await d.clickHere(after: (c['after'] as num?)?.toDouble() ?? 0.6);
        case 'click':
          await d.click(
            by(c),
            after: (c['after'] as num?)?.toDouble() ?? 0.6,
            ensure: c['ensure'] == true,
            secs: 0.3,
          );
        case 'move':
          await d.glideTo(by(c), secs: 0.3, ensure: c['ensure'] == true);
        case 'type':
          await d.type(c['s'] as String, delayMs: 20);
        case 'key':
          await d.key(c['s'] as String);
        case 'paste':
          await d.setClipboard(c['s'] as String);
          await d.key('ctrl+v');
        case 'wheel':
          await d.wheel(c['n'] as int, each: 0.05);
        case 'hold':
          await d.hold((c['s'] as num).toDouble());
        case 'rect':
          final r = d.t.getRect(by(c));
          res['rect'] = [r.left, r.top, r.width, r.height];
        case 'count':
          res['count'] = by({...c, 'all': true}).evaluate().length;
      }
      res['ok'] = true;
    } catch (e) {
      res['error'] = '$e'.split('\n').take(6).join(' | ');
    }
    await d.hold((c['wait'] as num?)?.toDouble() ?? 0.3);
    d.dumpTexts('repl');
    res['texts'] = File(
      '${d.outDir}/${d.scene}.repl.texts.txt',
    ).readAsStringSync();
    if (c['shot'] != false) await d.screenshot('repl');
    out.writeAsStringSync(jsonEncode(res));
  }
}
