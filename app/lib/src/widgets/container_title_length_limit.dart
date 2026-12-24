import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show FocusManager;

/// Keeps a group title's field within [kMaxContainerTitleLength] as the title
/// will be STORED, so Save never cuts what the field shows.
///
/// Two things make the stored form longer than what is typed, and a plain
/// `maxLength` sees neither:
/// - Save canonicalizes role words ("men" becomes "role1s"), so the length is
///   [measure]d after that rewrite; the dance editor passes the same
///   canonicalization it saves with.
/// - The model counts UTF-16 code units ([normalizeContainerTitle]), while
///   `maxLength` counts characters as a reader sees them, so 41 emoji pass a
///   limit of 80 there.
///
/// An edit that would go past the limit keeps as much of what it inserted as
/// fits, never inside a surrogate pair, and leaves the rest of the text and
/// the caret where the reader expects: typing into a full field changes
/// nothing, rather than dropping the title's last character.
///
/// Text already too long (from a dialect change, or an import) can be edited,
/// but nothing can be added that makes it longer, and nothing that was there is
/// cut. Deleting from it is always taken, even where what is left is stored
/// longer ("many" to "man"). Over-long text that a field with this limit has
/// held is also let back in: Undo goes through a field's formatters like typing
/// does, so shortening could otherwise not be undone.
///
/// While an input method is composing, the edit is left alone; when the
/// composition is committed, what it added is held to the limit like any
/// insertion. Leaving the field ends a composition without an edit, so what was
/// composed stays then.
class ContainerTitleLengthLimit extends TextInputFormatter {
  const ContainerTitleLengthLimit({
    required this.measure,
    this.max = kMaxContainerTitleLength,
  });

  /// The stored length of a typed title.
  final int Function(String text) measure;

  /// The longest stored length allowed.
  final int max;

  /// The over-long texts fields have held, by limit: hashes, not the texts.
  static final Set<int> _held = <int>{};
  static const int _maxHeld = 10000;

  /// What the last edit left while an input method was still composing, all that
  /// it has composed, and the text before that. Only one field composes at a
  /// time.
  ///
  /// A composing value that is not this one, or not part of it, is text the
  /// field already had: marking it, as an Android keyboard does to the word under
  /// the caret on a tap, reaches no formatter. Leaving a field ends a composition
  /// without one too, so that forgets this. Moving the caret away and back to the
  /// same word does not, and the word is then still held to the limit.
  static ({String text, TextRange range, String before})? _composing;

  static void _forgetComposing() {
    _composing = null;
    FocusManager.instance.removeListener(_forgetComposing);
  }

  int _hash(String text) => Object.hash(max, text.length, text);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final next = newValue.text;
    final last = _composing;
    _composing = null;
    final unfinished =
        last != null &&
        last.text == oldValue.text &&
        oldValue.composing.isValid &&
        // An input method may convert part of what it composed.
        oldValue.composing.start >= last.range.start &&
        oldValue.composing.end <= last.range.end;
    // The text the edit is judged against: before the whole composition, when
    // it is part of one.
    final before = unfinished ? last.before : oldValue.text;
    final beforeLength = measure(before);
    if (beforeLength > max) {
      if (_held.length >= _maxHeld) _held.remove(_held.first);
      _held.add(_hash(before));
    }
    if (newValue.composing.isValid) {
      var range = newValue.composing;
      if (unfinished) {
        final grown = next.length - oldValue.text.length;
        range = TextRange(
          start: math.min(range.start, last.range.start),
          end: math.max(range.end, last.range.end + grown),
        );
      }
      _composing = (text: next, range: range, before: before);
      FocusManager.instance
        ..removeListener(_forgetComposing)
        ..addListener(_forgetComposing);
      return newValue;
    }
    final allowed = math.max(max, beforeLength);
    if (measure(next) <= allowed || _held.contains(_hash(next))) {
      return newValue;
    }

    final (start, stop) = _insertedSpan(before, next, newValue.selection.end);
    // Only deletes, though what is left is stored longer ("many" to "man"). In
    // a title that fitted, that would put it past the limit, so it is refused
    // below.
    if (start == stop && beforeLength > max) return newValue;
    final head = next.substring(0, start);
    final tail = next.substring(stop);
    final inserted = next.substring(start, stop);
    String withKept(int keep) => '$head${inserted.substring(0, keep)}$tail';
    bool fits(int keep) => measure(withKept(keep)) <= allowed;

    // Every place the insertion may be cut, none inside a surrogate pair.
    final ends = [
      for (var keep = 0; keep <= inserted.length; keep++)
        if (keep == 0 ||
            keep == inserted.length ||
            _safeEnd(inserted, keep) == keep)
          keep,
    ];
    // The longest cut that fits, by binary search. `low` only moves to a cut
    // that fits, so only the empty cut can fail, which the walk below
    // handles. The measure is not monotone in the length kept (a word can
    // shrink once it stops being a role word), so the result always fits but
    // may not be the longest cut that does.
    var low = 0;
    var high = ends.length - 1;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (fits(ends[mid])) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    var index = low;
    while (index >= 0 && !fits(ends[index])) {
      index--;
    }
    if (index < 0) {
      // Even without the insertion it is too long: back to what was there.
      return unfinished
          ? TextEditingValue(
              text: before,
              selection: TextSelection.collapsed(
                offset: before.length - tail.length,
              ),
            )
          : oldValue;
    }
    final keep = ends[index];
    return TextEditingValue(
      text: withKept(keep),
      selection: TextSelection.collapsed(offset: start + keep),
    );
  }

  /// Where in [next] an edit of [old] put its text: what lies between the text
  /// kept at the start and at the end, never from inside a surrogate pair.
  ///
  /// Where the inserted text begins like the text after it ("call" typed before
  /// "cat"), more than one place fits, and it is the one that ends at [caret].
  static (int, int) _insertedSpan(String old, String next, int caret) {
    final (start, stop) = _changedSpan(old, next);
    if (caret < 0 || caret > next.length) return (start, stop);
    final tail = next.length - caret;
    if (tail > old.length || !old.endsWith(next.substring(caret))) {
      return (start, stop);
    }
    final kept = old.length - tail;
    var from = 0;
    while (from < kept &&
        from < caret &&
        old.codeUnitAt(from) == next.codeUnitAt(from)) {
      from++;
    }
    if (from > 0 && _isHighSurrogate(next.codeUnitAt(from - 1))) from--;
    return caret - from <= stop - start ? (from, caret) : (start, stop);
  }

  static (int, int) _changedSpan(String old, String next) {
    var start = 0;
    while (start < old.length &&
        start < next.length &&
        old.codeUnitAt(start) == next.codeUnitAt(start)) {
      start++;
    }
    if (start > 0 && _isHighSurrogate(next.codeUnitAt(start - 1))) start--;
    var tail = 0;
    while (tail < old.length - start &&
        tail < next.length - start &&
        old.codeUnitAt(old.length - 1 - tail) ==
            next.codeUnitAt(next.length - 1 - tail)) {
      tail++;
    }
    if (tail > 0 && _isLowSurrogate(next.codeUnitAt(next.length - tail))) {
      tail--;
    }
    return (start, next.length - tail);
  }

  /// [end], moved back one unit when it would split a surrogate pair.
  static int _safeEnd(String text, int end) {
    if (end <= 0 || end >= text.length) return end;
    return _isHighSurrogate(text.codeUnitAt(end - 1)) ? end - 1 : end;
  }

  static bool _isHighSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isLowSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
}
