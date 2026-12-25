import 'package:flutter_test/flutter_test.dart';

import '../support/source_scan.dart';

/// Ways a control would get Material's own hover, focus and pressed
/// fills, a tint of the label that takes the label under 4.5:1 (#3104):
///
/// * Material's `SnackBarAction`, which offers no way to change them; the app
///   uses `AppSnackBarAction`.
/// * a button's `styleFrom` with a `foregroundColor` and no fills of its own,
///   which drops the theme's. Use `textButtonStyleIn` or `iconButtonStyleIn`,
///   or set `overlayColor`.
/// * an `IconButton` with a `color`, which does the same. Use
///   `iconButtonStyleIn`.
/// * a tonal or filled variant whose `style` sets no fills: it would take ones
///   made for another background from the theme. Use `tonalButtonStyle`, or
///   set `overlayColor`.
/// * a `PopupMenuButton` shown as an icon whose `style` sets no fills. Use
///   `menuButtonStyle`.
///
/// Not caught: a style built in a variable, an `overlayColor` that is itself
/// unreadable, a `backgroundColor` with no fills beside it, or the buttons
/// Material builds and colors itself (an app bar's action icons, a snackbar's
/// close button, the date and time pickers' icon buttons).
final RegExp _call = RegExp(
  r'(?<![\w.])(?:SnackBarAction|IconButton|PopupMenuButton(?:<[^(]*>)?|'
  r'(?:FilledButton\.tonal|IconButton\.(?:filled|outlined))\w*|'
  r'(?:Text|Outlined|MenuItem|Icon|Filled|Segmented)(?:Button)\.styleFrom)'
  r'\s*\(',
);

List<int> materialFillLines(String source) {
  final code = codeOnly(source);
  return [
    for (final m in _call.allMatches(code))
      if (_takesMaterials(m.group(0)!, source, code, m.end - 1))
        lineAt(source, m.start),
  ];
}

bool _takesMaterials(String call, String source, String code, int open) {
  if (call.startsWith('SnackBarAction')) return true;
  if (call.contains('.styleFrom')) return _dropsFills(source, code, open);
  final args = {
    for (final a in callArgs(source, open, code: code)) a.name: a.text,
  };
  final fills = RegExp(
    r'tonalButtonStyle|menuButtonStyle|overlayColor',
  ).hasMatch(codeOnly(args['style'] ?? ''));
  if (call.startsWith('PopupMenu')) {
    return !args.containsKey('child') && !fills;
  }
  return args.containsKey('color') || (call.contains('.') && !fills);
}

bool _dropsFills(String source, String code, int open) {
  final close = closingDelimiter(code, open);
  final names = {for (final a in callArgs(source, open, code: code)) a.name};
  return names.contains('foregroundColor') &&
      !names.contains('overlayColor') &&
      !RegExp(
        r'^\s*\.copyWith\(\s*overlayColor:',
      ).hasMatch(code.substring(close + 1));
}

void main() {
  test("no control in the app takes Material's own fills", () {
    final offenders = [
      for (final (path, source) in dartSources('lib'))
        for (final line in materialFillLines(source)) '$path:$line',
    ];
    expect(offenders, isEmpty);
  });

  test('the scan finds what it looks for, and only that', () {
    expect(
      materialFillLines('''
final a = SnackBarAction(label: 'Undo', onPressed: undo);
final b = TextButton.styleFrom(foregroundColor: red);
final c = OutlinedButton.styleFrom(
  minimumSize: size,
  foregroundColor: red,
);
final h = MenuItemButton.styleFrom(foregroundColor: red);
final d = AppSnackBarAction(label: 'Undo', onPressed: undo);
final e = TextButton.styleFrom(minimumSize: size);
final f = TextButton.styleFrom(foregroundColor: red, overlayColor: blue);
final g = TextButton.styleFrom(foregroundColor: red).copyWith(
  overlayColor: fills.overlay,
);
final i = IconButton(color: red, icon: icon, onPressed: go);
final j = IconButton(icon: Icon(add, color: red), onPressed: go);
final k = FilledButton.tonalIcon(onPressed: go, label: label);
final l = FilledButton.tonal(style: tonalButtonStyle(s), onPressed: go);
final m = IconButton.filled(onPressed: go, icon: icon);
final n = FilledButton.styleFrom(foregroundColor: red);
final o = FilledButton(onPressed: go, child: label);
final p = PopupMenuButton<int>(icon: icon, itemBuilder: items);
final q = PopupMenuButton<int>(child: label, itemBuilder: items);
final r = PopupMenuButton<int>(
  style: menuButtonStyle(context),
  itemBuilder: items,
);
final u = FilledButton.tonal(style: ButtonStyle(), onPressed: go);
final v = FilledButton.tonal(
  style: ButtonStyle(
    // TODO: overlayColor
  ),
  onPressed: go,
);
'''),
      [1, 2, 3, 7, 14, 16, 18, 19, 21, 27, 28],
    );
  });
}
