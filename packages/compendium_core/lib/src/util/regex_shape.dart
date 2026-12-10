/// Reads a regular expression's shape for what lets a backtracking engine
/// take time that grows steeply with its input.
///
/// Dart's [RegExp] backtracks, and its matching cannot be counted from
/// outside, so a test cannot bound that work by counting it. What it can
/// check is the shape. A part of the pattern that can repeat while matching
/// the same text more than one way can make a failed match exponential, and a
/// repeated group or a backreference is where that can happen. Without those,
/// a failed search takes polynomial time, of a degree up to one more than the
/// number of unbounded repeats one after another (the one more is for trying
/// each start). Two of them side by side raise it for nothing, so they are
/// reported too; what remains still grows with the input, so the readers these
/// checks cover also cap what they read, and test that cap on its own.
///
/// Nothing in production reads this. `compendium_core.dart` does not export
/// this file; tests reach [regExpRepeatHazards] through
/// `package:compendium_core/testing.dart`.
library;

/// Each place in [regExp]'s pattern that makes a backtracking search cost
/// more than it need, described with its offset; empty when there is none:
///
/// * a group that can repeat: `(…)`, `(?:…)` or a lookaround followed by
///   `*`, `+`, or a `{…}` that allows more than one, such as `(a+)+`,
///   `(?:a|ab)*` or `(a|b){30}`. `?` on a group is not reported: a group
///   that is there at most once doubles the ways at most once.
/// * a backreference, `\1` to `\9` or `\k<name>`, which can make matching
///   as hard as any search.
/// * two unbounded repeats in a row: one character, escape or class repeated
///   with `*`, `+` or `{n,}`, then another, with nothing between them that
///   has to match a character, such as `\s*\s*`, `[-/.]+[-/.]+`,
///   `(\s+)\s+`, `a+b?a+` or `a+(?=a)a+`. What can match no character does
///   not part the two: an anchor (`^`, `$`, `\b`, `\B`), a lookaround, where a
///   group opens or closes, and a character or group that may be left out
///   (`?`, `{0,n}`). Within a group, the first repeat can end any of its
///   alternatives (`(?:a+|b)c+`) and the second can start any of them
///   (`a+(?:c|b+)`). This is reported even when the two cannot match the
///   same character (`\d+[a-z]+`).
///
/// A single repeat of one character, escape or class (`\s+`, `[-/.]*`,
/// `\d{1,2}`) is not reported. Nor are these, which can cost as much:
///
/// * a pair with something between them that has to match a character, when
///   both can match it too, such as `\s+ \s+`: the space between can be any
///   of a run of spaces;
/// * bounded repeats, however large their limit: on input shorter than its
///   limit, `a{0,1000}a{0,1000}` costs what `a*a*` does.
List<String> regExpRepeatHazards(RegExp regExp) {
  final s = regExp.pattern;
  final hazards = <String>[];
  final groups = <_Group>[];
  // Where the last unbounded repeat of one character, escape or class ended,
  // or the end of what has followed it while matching no character: an atom
  // starting there and repeated without limit is the second of a pair.
  var lastRepeatEnd = -1;
  var i = 0;

  // Reads the quantifier, if any, after the atom from [start] to [end].
  void atom(int start, int end) {
    final repeat = _repeatAt(s, end);
    i = repeat?.end ?? end;
    if (repeat == null) return;
    if (!repeat.unbounded) {
      // Left out, it matches no character.
      if (repeat.optional && start == lastRepeatEnd) lastRepeatEnd = i;
      return;
    }
    if (start == lastRepeatEnd) {
      hazards.add(
        'two unbounded repeats in a row at $start: '
        '${s.substring(start, i)}',
      );
    }
    lastRepeatEnd = i;
  }

  // An anchor matches no character, so it does not part two repeats.
  void anchor(int start, int end) {
    if (start == lastRepeatEnd) lastRepeatEnd = end;
    i = end;
  }

  while (i < s.length) {
    final start = i;
    final c = s[i];
    if (c == r'\') {
      if (i + 1 >= s.length) break;
      final e = s[i + 1];
      if ('123456789'.contains(e)) {
        hazards.add('a backreference \\$e at $i');
      } else if (e == 'k' && i + 2 < s.length && s[i + 2] == '<') {
        hazards.add('a named backreference at $i');
      }
      if (e == 'b' || e == 'B') {
        anchor(start, i + 2);
        continue;
      }
      // One escape is one character, however many it is written with: in a
      // Unicode pattern `\p{…}`, `\P{…}` and `\u{…}` carry braces that are
      // not a repeat (elsewhere `\p` is just `p`, and a `{` after it is read
      // as usual); `\xHH`, `\uHHHH` and `\cX` are one character too.
      var end = i + 2;
      if (regExp.isUnicode &&
          'pPu'.contains(e) &&
          i + 2 < s.length &&
          s[i + 2] == '{') {
        final close = s.indexOf('}', i + 3);
        end = close < 0 ? s.length : close + 1;
      } else if (e == 'x' && _hexAt(s, i + 2, 2)) {
        end = i + 4;
      } else if (e == 'u' && _hexAt(s, i + 2, 4)) {
        end = i + 6;
      } else if (e == 'c' &&
          i + 2 < s.length &&
          RegExp('[A-Za-z]').hasMatch(s[i + 2])) {
        end = i + 3;
      }
      atom(start, end);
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
      atom(start, i + 1);
      continue;
    }
    if (c == '(') {
      i++;
      var lookaround = false;
      // `(?:`, `(?=`, `(?!`, `(?<=`, `(?<!` and `(?<name>` open a group; the
      // `?` is not a repeat.
      if (i < s.length && s[i] == '?') {
        i++;
        if (i < s.length && s[i] == '<' && i + 1 < s.length) {
          if (s[i + 1] == '=' || s[i + 1] == '!') {
            lookaround = true;
            i += 2;
          } else {
            final close = s.indexOf('>', i);
            i = close < 0 ? s.length : close + 1;
          }
        } else {
          lookaround = i < s.length && (s[i] == '=' || s[i] == '!');
          i++;
        }
      }
      final group = _Group(
        start,
        lookaround: lookaround,
        carriedIn: start == lastRepeatEnd,
      );
      groups.add(group);
      lastRepeatEnd = group.alternativeStart(i);
      continue;
    }
    if (c == ')') {
      final group = groups.isEmpty ? null : groups.removeLast();
      final groupStart = group?.start ?? i;
      if (lastRepeatEnd == i) group?.anAlternativeEndsInRepeat = true;
      i++;
      final repeat = _repeatAt(s, i);
      if (repeat != null && repeat.repeats) {
        hazards.add(
          'a repeated group at $groupStart: '
          '${s.substring(groupStart, i)}${s.substring(i, repeat.end)}',
        );
      }
      i = repeat?.end ?? i;
      final carriesOut =
          group != null &&
          (repeat == null || !repeat.repeats) &&
          // A lookaround matches no character, whatever it holds.
          (group.lookaround
              ? group.carriedIn
              : group.anAlternativeEndsInRepeat ||
                    (group.carriedIn && (repeat?.optional ?? false)));
      lastRepeatEnd = carriesOut ? i : -1;
      continue;
    }
    if (c == '|') {
      final group = groups.isEmpty ? null : groups.last;
      if (lastRepeatEnd == i) group?.anAlternativeEndsInRepeat = true;
      i++;
      // Each alternative starts where its group did.
      lastRepeatEnd = group?.alternativeStart(i) ?? -1;
      continue;
    }
    if (c == '^' || c == r'$') {
      anchor(start, i + 1);
      continue;
    }
    atom(start, i + 1);
  }
  return hazards;
}

/// A group [regExpRepeatHazards] is inside, opened at [start].
class _Group {
  _Group(this.start, {required this.lookaround, required this.carriedIn});

  final int start;

  /// `(?=`, `(?!`, `(?<=` or `(?<!`: what it holds is matched where it
  /// stands and then let go, so it pairs with nothing outside it.
  final bool lookaround;

  /// Whether an unbounded repeat, with nothing that has to match a character
  /// after it, came right before the group.
  final bool carriedIn;

  /// Whether one of the group's alternatives so far ends in an unbounded
  /// repeat, so that a repeat right after the group can follow it.
  bool anAlternativeEndsInRepeat = false;

  /// Where an unbounded repeat at [i], the start of one of the group's
  /// alternatives, would follow the repeat before the group; -1 when nothing
  /// would.
  int alternativeStart(int i) => carriedIn && !lookaround ? i : -1;
}

/// Whether [s] holds [count] hexadecimal digits from [i].
bool _hexAt(String s, int i, int count) =>
    i + count <= s.length &&
    RegExp('^[0-9A-Fa-f]{$count}\$').hasMatch(s.substring(i, i + count));

/// The quantifier starting at [i] in [s], if there is one: where it ends
/// (after a lazy `?`), whether it allows more than one of what it follows,
/// whether it has no upper limit, and whether it allows none.
({int end, bool repeats, bool unbounded, bool optional})? _repeatAt(
  String s,
  int i,
) {
  if (i >= s.length) return null;
  final c = s[i];
  ({int end, bool repeats, bool unbounded, bool optional}) lazy(
    int end, {
    required bool repeats,
    required bool unbounded,
    required bool optional,
  }) => (
    end: end < s.length && s[end] == '?' ? end + 1 : end,
    repeats: repeats,
    unbounded: unbounded,
    optional: optional,
  );
  if (c == '*' || c == '+') {
    return lazy(i + 1, repeats: true, unbounded: true, optional: c == '*');
  }
  if (c == '?') {
    return lazy(i + 1, repeats: false, unbounded: false, optional: true);
  }
  if (c != '{') return null;
  final match = RegExp(r'\{(\d+)(,(\d*))?\}').matchAsPrefix(s, i);
  // A `{` that does not start `{n}`, `{n,}` or `{n,m}` is a literal brace.
  if (match == null) return null;
  // A count too large for an int is read as more than one.
  final least = int.tryParse(match.group(1)!);
  final optional = least == 0;
  if (match.group(2) == null) {
    return lazy(
      match.end,
      repeats: least == null || least > 1,
      unbounded: false,
      optional: optional,
    );
  }
  final mostText = match.group(3)!;
  if (mostText.isEmpty) {
    return lazy(match.end, repeats: true, unbounded: true, optional: optional);
  }
  final most = int.tryParse(mostText);
  return lazy(
    match.end,
    repeats: most == null || most > 1,
    unbounded: false,
    optional: optional,
  );
}
