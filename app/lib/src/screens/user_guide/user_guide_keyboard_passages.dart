import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../theme/app_breakpoints.dart';

/// Passages of a guide about a hardware keyboard, which a phone leaves out.
///
/// A guide wraps such a passage in two HTML comments, `<!-- keyboard -->` and
/// `<!-- /keyboard -->`, either each alone on a line around whole blocks or
/// inside a paragraph, list item or table cell. GitHub and the website show
/// the passage and not the comments. `docs/user/style-guide.md` ("Passages
/// about a keyboard") has the authoring rules, and
/// `tools/ci/sync_user_docs.py --check` enforces them.

/// A marker comment. The first form is one alone on its line, which goes with
/// its line break, so taking it out leaves no stray line behind.
final RegExp _marker = RegExp(
  r'^[ \t]*<!--\s*(/?)\s*keyboard\s*-->[ \t]*(?:\r?\n|$)'
  r'|<!--\s*(/?)\s*keyboard\s*-->',
  multiLine: true,
  caseSensitive: false,
);

/// Whether every keyboard passage in [data] is opened once and closed once,
/// with none inside another.
bool guideKeyboardMarkersAreBalanced(String data) {
  var open = false;
  for (final marker in _marker.allMatches(data)) {
    final closes = _closes(marker);
    if (closes != open) return false;
    open = !closes;
  }
  return !open;
}

/// A guide's Markdown [data] as the reader should get it: without the marker
/// comments, and without the passages between them unless [showKeyboard].
///
/// If the markers are unbalanced or nested, nobody can say where a passage was
/// meant to end, so everything is shown rather than losing part of a guide.
String guideTextFor(String data, {required bool showKeyboard}) {
  if (showKeyboard || !guideKeyboardMarkersAreBalanced(data)) {
    return data.replaceAll(_marker, '');
  }
  final shown = StringBuffer();
  var from = 0;
  for (final marker in _marker.allMatches(data)) {
    if (!_closes(marker)) shown.write(data.substring(from, marker.start));
    from = marker.end;
  }
  shown.write(data.substring(from));
  return shown.toString();
}

bool _closes(RegExpMatch marker) => (marker.group(1) ?? marker.group(2)) == '/';

/// Whether the guide shows its keyboard passages here: everywhere except a
/// phone, meaning Android or iOS on a display whose shortest side is under
/// [AppBreakpoints.compact], which is the same whichever way it is held.
///
/// Measured on the display, not the app's window, so a tablet sharing its
/// screen between two apps is still a tablet. A display that reports no size
/// is taken to be as big as the window.
///
/// The maintainer decided that phones leave these passages out. That a tablet
/// keeps them, because one often has a keyboard attached, is Claude's call, and
/// so is measuring the display.
bool guideShowsKeyboard(BuildContext context) {
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return true;
  }
  final window = MediaQuery.sizeOf(context);
  final display = View.of(context).display;
  final size = display.size.isEmpty || display.devicePixelRatio <= 0
      ? window
      : display.size / display.devicePixelRatio;
  return size.shortestSide >= AppBreakpoints.compact;
}
