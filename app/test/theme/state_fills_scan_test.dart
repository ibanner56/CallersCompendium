import 'package:flutter_test/flutter_test.dart';

import '../support/source_scan.dart';

/// Ways a control would get Material's own hover, focus and pressed
/// fills, a tint of the label that takes the label under 4.5:1 (#3104):
///
/// * Material's `SnackBarAction`, which offers no way to change them; the app
///   uses `AppSnackBarAction`.
/// * `TextButton`, `OutlinedButton` or `MenuItemButton.styleFrom` with a
///   `foregroundColor` and no fills of its own, which drops the theme's. Use
///   `textButtonStyleIn`, or set `overlayColor`.
///
/// Not caught: a style built in a variable, or an `overlayColor` that is
/// itself unreadable.
final RegExp _call = RegExp(
  r'(?<![\w.])(?:SnackBarAction|(?:TextButton|OutlinedButton|MenuItemButton)\.styleFrom)'
  r'\s*\(',
);

List<int> materialFillLines(String source) {
  final code = codeOnly(source);
  return [
    for (final m in _call.allMatches(code))
      if (m.group(0)!.startsWith('SnackBarAction') ||
          _dropsFills(source, code, m.end - 1))
        lineAt(source, m.start),
  ];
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
'''),
      [1, 2, 3, 7],
    );
  });
}
