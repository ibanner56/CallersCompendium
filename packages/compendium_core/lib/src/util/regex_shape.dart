/// Reads a regular expression's shape for the one thing that lets a
/// backtracking engine take time exponential in its input: a part of the
/// pattern that can repeat while matching the same text more than one way.
///
/// Dart's [RegExp] backtracks, and its matching cannot be counted from
/// outside, so a test cannot bound that work by counting it. What it can
/// check is the shape: with no group repeated and no backreference, a failed
/// match tries at most a polynomial number of ways, of a degree no more than
/// the number of unbounded repeats one after another. That remaining cost
/// grows with the input, so the readers these checks cover also cap what they
/// read, and test that cap on its own.
///
/// Nothing in production reads this. `compendium_core.dart` does not export
/// this file; tests reach [regExpRepeatHazards] through
/// `package:compendium_core/testing.dart`.
library;

/// Each place in [regExp]'s pattern that a backtracking match could take
/// exponential time over, described with its offset; empty when there is
/// none. Two shapes are reported:
///
/// * a group that can repeat: `(…)`, `(?:…)` or a lookaround followed by
///   `*`, `+`, or a `{…}` that allows more than one, such as `(a+)+`,
///   `(?:a|ab)*` or `(a|b){30}`. `?` on a group is not reported: a group
///   that is there at most once doubles the ways at most once.
/// * a backreference, `\1` to `\9` or `\k<name>`, which can make matching
///   as hard as any search.
///
/// A repeat of one character, escape or class (`\s+`, `[-/.]*`, `\d{1,2}`) is
/// not reported.
List<String> regExpRepeatHazards(RegExp regExp) {
  final s = regExp.pattern;
  final hazards = <String>[];
  final groupStarts = <int>[];
  var i = 0;
  while (i < s.length) {
    final c = s[i];
    if (c == r'\') {
      if (i + 1 >= s.length) break;
      final e = s[i + 1];
      if ('123456789'.contains(e)) {
        hazards.add('a backreference \\$e at $i');
      } else if (e == 'k' && i + 2 < s.length && s[i + 2] == '<') {
        hazards.add('a named backreference at $i');
      }
      // `\p{…}`, `\P{…}` and `\u{…}` carry braces that are not a repeat.
      if ('pPu'.contains(e) && i + 2 < s.length && s[i + 2] == '{') {
        final close = s.indexOf('}', i + 3);
        i = close < 0 ? s.length : close + 1;
      } else {
        i += 2;
      }
      continue;
    }
    if (c == '[') {
      // A class is one character, whatever it holds: skip to its end. In
      // this syntax the first `]` not escaped closes it, even right after
      // `[` or `[^`.
      i++;
      while (i < s.length && s[i] != ']') {
        i += s[i] == r'\' ? 2 : 1;
      }
      i++;
      continue;
    }
    if (c == '(') {
      groupStarts.add(i);
      i++;
      // `(?:`, `(?=`, `(?!`, `(?<=`, `(?<!` and `(?<name>` open a group; the
      // `?` is not a repeat.
      if (i < s.length && s[i] == '?') {
        i++;
        if (i < s.length && s[i] == '<' && i + 1 < s.length) {
          if (s[i + 1] == '=' || s[i + 1] == '!') {
            i += 2;
          } else {
            final close = s.indexOf('>', i);
            i = close < 0 ? s.length : close + 1;
          }
        } else {
          i++;
        }
      }
      continue;
    }
    if (c == ')') {
      final start = groupStarts.isEmpty ? i : groupStarts.removeLast();
      i++;
      final repeat = _repeatAt(s, i);
      if (repeat != null && repeat.repeats) {
        hazards.add(
          'a repeated group at $start: '
          '${s.substring(start, i)}${s.substring(i, repeat.end)}',
        );
      }
      continue;
    }
    i++;
  }
  return hazards;
}

/// The quantifier starting at [i] in [s], if there is one: where it ends and
/// whether it allows more than one of what it follows.
({int end, bool repeats})? _repeatAt(String s, int i) {
  if (i >= s.length) return null;
  final c = s[i];
  if (c == '*' || c == '+') return (end: i + 1, repeats: true);
  if (c == '?') return (end: i + 1, repeats: false);
  if (c != '{') return null;
  final match = RegExp(r'\{(\d+)(,(\d*))?\}').matchAsPrefix(s, i);
  // A `{` that does not start `{n}`, `{n,}` or `{n,m}` is a literal brace.
  if (match == null) return null;
  final least = int.parse(match.group(1)!);
  final most = match.group(2) == null
      ? least
      : (match.group(3)!.isEmpty ? null : int.parse(match.group(3)!));
  return (end: match.end, repeats: most == null || most > 1);
}
