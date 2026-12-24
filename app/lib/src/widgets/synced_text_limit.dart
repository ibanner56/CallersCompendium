import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';

import 'container_title_length_limit.dart';

int _codeUnits(String text) => text.length;

/// Holds a field to [max] UTF-16 code units by cutting or refusing what an edit
/// adds past it. Text already longer can be edited, but not made longer.
///
/// [ContainerTitleLengthLimit] does the cutting. Two things differ:
/// - Over-long text that a field with this limit has held is let back in. Undo
///   goes through a field's formatters like typing does, so shortening a long
///   text could otherwise not be undone. (So is the same text pasted into
///   another such field; Device Sync names both.)
/// - An Android keyboard composes every word, so there, and on Windows, the
///   limit applies while it composes, as Flutter's own does. Elsewhere a
///   composition is an input method building characters that must not be cut
///   part-way, so it is held to the limit when it ends: the text may then be as
///   long as it was before. Leaving the field ends it without an edit, so what
///   was composed stays then, and Device Sync names the item if it is too long.
class SyncedTextLimit extends TextInputFormatter {
  const SyncedTextLimit(this.max);

  final int max;

  /// The over-long texts fields have held, by limit: hashes, not the texts.
  static final Set<int> _held = <int>{};
  static const int _maxHeld = 10000;

  /// What the last edit left while an input method was still composing, and how
  /// long the text was before that composition. Only one field composes at a
  /// time. Marking text already there reaches no formatter, so a composing value
  /// that is not this one is text the field already had.
  static ({String text, int lengthBefore})? _composing;

  int _hash(String text) => Object.hash(max, text.length, text);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final (old, next) = (oldValue.text, newValue.text);
    final composing = _composing;
    _composing = null;
    final unfinished = composing != null && composing.text == old;
    if (old.length > max && !unfinished) {
      if (_held.length >= _maxHeld) _held.remove(_held.first);
      _held.add(_hash(old));
    }

    if (LengthLimitingTextInputFormatter.getDefaultMaxLengthEnforcement() ==
        MaxLengthEnforcement.enforced) {
      if (next.length <= max || _held.contains(_hash(next))) return newValue;
      final kept = _limit(max).formatEditUpdate(
        oldValue.copyWith(composing: TextRange.empty),
        newValue.copyWith(composing: TextRange.empty),
      );
      // Unchanged, or refused whole: keep what the keyboard is composing.
      if (kept.text == next) return newValue;
      return kept.text == old ? oldValue : kept;
    }

    final lengthBefore = unfinished ? composing.lengthBefore : old.length;
    if (newValue.composing.isValid) {
      _composing = (text: next, lengthBefore: lengthBefore);
      return newValue;
    }
    if (next.length <= math.max(max, lengthBefore) ||
        _held.contains(_hash(next))) {
      return newValue;
    }
    return _limit(
      math.max(max, lengthBefore),
    ).formatEditUpdate(oldValue, newValue);
  }

  static ContainerTitleLengthLimit _limit(int max) =>
      ContainerTitleLengthLimit(measure: _codeUnits, max: max);
}

/// The limits a field's text has to be sent by Device Sync, applied as it is
/// typed or pasted ([syncTextLimits], sync-spec §6.9). Counted in code units,
/// as the check that holds a record back counts them; `TextField.maxLength`
/// counts characters as a reader sees them, so emoji could pass it and still
/// be held back.
///
/// Text already longer, from an import or an earlier version of the app, is
/// left as it is and can be edited down: only an edit that makes it longer is
/// refused ([SyncedTextLimit]).
///
/// For a name, title or other short field.
const List<TextInputFormatter> kShortTextLimit = [
  SyncedTextLimit(maxSyncShortTextLength),
];

/// As [kShortTextLimit], for notes and other long text, and for a move's or a
/// figure's wording: what a wording may hold ([kMaxMoveWordingLength]) is
/// counted in its stored form, which can be shorter than what is typed, and its
/// editor says when that is passed.
const List<TextInputFormatter> kLongTextLimit = [
  SyncedTextLimit(maxSyncLongTextLength),
];

/// As [kShortTextLimit], for a web link.
const List<TextInputFormatter> kLinkLimit = [
  SyncedTextLimit(maxSyncLinkLength),
];
