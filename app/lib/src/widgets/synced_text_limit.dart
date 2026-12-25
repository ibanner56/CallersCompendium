import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/services.dart';

import 'container_title_length_limit.dart';

int _codeUnits(String text) => text.length;

/// [ContainerTitleLengthLimit] for text Device Sync sends, measured as typed.
/// (Over-long text one such field has held can also be pasted into another;
/// Device Sync names both.)
///
/// An Android keyboard composes every word, so there, and on Windows, the limit
/// applies while it composes, as Flutter's own does. Elsewhere a composition is
/// an input method building characters that must not be cut part-way, so it is
/// held to the limit when it ends.
class SyncedTextLimit extends ContainerTitleLengthLimit {
  const SyncedTextLimit(int max) : super(measure: _codeUnits, max: max);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (LengthLimitingTextInputFormatter.getDefaultMaxLengthEnforcement() !=
        MaxLengthEnforcement.enforced) {
      return super.formatEditUpdate(oldValue, newValue);
    }
    final kept = super.formatEditUpdate(
      oldValue.copyWith(composing: TextRange.empty),
      newValue.copyWith(composing: TextRange.empty),
    );
    // Unchanged, or refused whole: keep what the keyboard is composing.
    if (kept.text == newValue.text) return newValue;
    return kept.text == oldValue.text ? oldValue : kept;
  }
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
