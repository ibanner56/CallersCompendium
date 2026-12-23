import 'package:collection/collection.dart';
import 'package:meta/meta.dart';

import '../model/figure.dart';
import 'snippet_signature.dart';
import '../util/text_sanitizer.dart';

/// Upper bound on the number of distinct entries a [WalkthroughSnippetLibrary]
/// may hold (#411). The library is personal and user-authored — a few dozen to a
/// few hundred figure signatures in practice — so this generous cap exists only
/// to bound a hostile/oversized import (memory / render-time DoS). Enforcement
/// is **soft**: [WalkthroughSnippetLibrary.fromJson] keeps the first
/// [kMaxSnippetLibraryEntries] entries (in sorted-key order, deterministically)
/// and drops the rest rather than throwing.
const int kMaxSnippetLibraryEntries = 2000;

/// Upper bound on the retained alternatives ([WalkthroughSnippetLibrary
/// .conflicts]) for one signature. Also soft: the constructor keeps the first
/// this many in sorted order and drops the rest, and says so
/// ([WalkthroughSnippetLibrary.dropsConflicts]). Device Sync's Combine both
/// warns before writing a union this would cut (`combineSyncCollection`).
const int kMaxSnippetConflictValues = 32;

const MapEquality<String, String> _mapEq = MapEquality<String, String>();

/// The user's personal, locally-authored **walkthrough snippet library** (#411):
/// a map of figure signature (see `figureSnippetSignature`) → the preferred
/// step-description text for that figure. Immutable value object; mutations
/// return a new instance.
///
/// The stored text is untrusted free text (it round-trips through backup /
/// share / import), so every entry is soft-clamped to
/// [kMaxWalkthroughSnippetLength] and blank entries are dropped. Rendering is
/// always via the dialect renderer's `renderFreeText` at display time — the
/// library never stores or emits markup.
@immutable
class WalkthroughSnippetLibrary {
  factory WalkthroughSnippetLibrary(
    Map<String, String> snippets, {
    Map<String, List<String>> conflicts = const {},
  }) {
    final (kept, dropped) = _normalizeConflicts(conflicts);
    return WalkthroughSnippetLibrary._(
      Map.unmodifiable(_normalize(snippets)),
      Map.unmodifiable(kept),
      dropsConflicts: dropped,
    );
  }

  const WalkthroughSnippetLibrary._(
    this._snippets,
    this._conflicts, {
    required this.dropsConflicts,
  });

  /// An empty library (no snippets).
  static final WalkthroughSnippetLibrary empty = WalkthroughSnippetLibrary(
    const {},
  );

  final Map<String, String> _snippets;
  final Map<String, List<String>> _conflicts;

  /// Read-only view of all snippets, keyed by figure signature.
  Map<String, String> get snippets => _snippets;

  /// Values retained when a signature migration merged distinct old keys, at
  /// most [kMaxSnippetConflictValues] for each signature.
  Map<String, List<String>> get conflicts => _conflicts;

  /// Whether building this library left out some of the distinct [conflicts]
  /// it was given, because they were past the limits. Describes the building,
  /// not the contents: it is not stored, and does not count for equality.
  final bool dropsConflicts;

  /// Number of stored snippets.
  int get length => _snippets.length;

  bool get isEmpty => _snippets.isEmpty;
  bool get isNotEmpty => _snippets.isNotEmpty;

  /// The stored snippet for [signature], or `null` when there is none (or
  /// [signature] itself is `null`, e.g. a custom figure).
  String? resolve(String? signature) =>
      signature == null ? null : _snippets[signature];

  bool contains(String signature) => _snippets.containsKey(signature);

  /// Returns a copy with [signature] set to [text] (soft-clamped). A blank
  /// [text] REMOVES the entry. A new signature that would exceed
  /// [kMaxSnippetLibraryEntries] is ignored (the library is returned unchanged),
  /// so growth is bounded; updating an existing key is always allowed.
  WalkthroughSnippetLibrary withSnippet(String signature, String text) {
    final clamped = _clamp(text);
    final next = Map<String, String>.of(_snippets);
    if (clamped.trim().isEmpty) {
      next.remove(signature);
    } else {
      if (!next.containsKey(signature) &&
          next.length >= kMaxSnippetLibraryEntries) {
        return this;
      }
      next[signature] = clamped;
    }
    if (_mapEq.equals(next, _snippets)) return this;
    return WalkthroughSnippetLibrary(next, conflicts: _conflicts);
  }

  /// Returns a copy without the entry for [signature].
  WalkthroughSnippetLibrary without(String signature) {
    if (!_snippets.containsKey(signature)) return this;
    final next = Map<String, String>.of(_snippets)..remove(signature);
    return WalkthroughSnippetLibrary(next, conflicts: _conflicts);
  }

  /// Serializes to `{'snippets': {signature: text, …}}`.
  Map<String, Object?> toJson() => {
    'version': kFigureSnippetSignatureVersion,
    'snippets': Map<String, String>.of(_snippets),
    if (_conflicts.isNotEmpty) 'conflicts': _conflicts,
  };

  /// Reconstructs a library from [toJson] output. Tolerant: a missing/typewrong
  /// `snippets` section yields an empty library; non-string values are skipped;
  /// each value is soft-clamped and blank entries dropped; and no more than
  /// [kMaxSnippetLibraryEntries] entries are kept (first in sorted-key order).
  static WalkthroughSnippetLibrary fromJson(Map<String, Object?> json) {
    final raw = json['snippets'];
    if (raw is! Map) return empty;
    final collected = <String, String>{};
    final conflicts = <String, List<String>>{};
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is! String) continue;
      final clamped = _clamp(value);
      if (clamped.trim().isEmpty) continue;
      final key = json['version'] == kFigureSnippetSignatureVersion
          ? entry.key.toString()
          : migrateFigureSnippetSignature(entry.key.toString());
      final prior = collected[key];
      if (prior != null && prior != clamped) {
        conflicts.putIfAbsent(key, () => [prior]).add(clamped);
        collected[key] = [
          prior,
          clamped,
        ].reduce((a, b) => a.compareTo(b) <= 0 ? a : b);
      } else {
        collected[key] = clamped;
      }
    }
    final rawConflicts = json['conflicts'];
    if (rawConflicts is Map) {
      for (final entry in rawConflicts.entries) {
        final values = entry.value;
        if (values is! List) continue;
        final key = migrateFigureSnippetSignature(entry.key.toString());
        conflicts
            .putIfAbsent(key, () => [])
            .addAll(values.whereType<String>().map(_clamp));
      }
    }
    if (collected.length <= kMaxSnippetLibraryEntries) {
      return WalkthroughSnippetLibrary(collected, conflicts: conflicts);
    }
    final keys = collected.keys.toList()..sort();
    final capped = <String, String>{
      for (final k in keys.take(kMaxSnippetLibraryEntries)) k: collected[k]!,
    };
    return WalkthroughSnippetLibrary(capped, conflicts: conflicts);
  }

  /// Normalizes every value on the way in — the single chokepoint all
  /// construction paths ([WalkthroughSnippetLibrary.new], [fromJson],
  /// [withSnippet]) pass through. Each snippet is **sanitized** (control / bidi /
  /// format spoofing characters stripped, matching the archive/`note` decode
  /// path — OWASP) and soft-clamped; entries that end up blank are dropped so a
  /// hostile all-spoofing snippet can never persist or resurface.
  static Map<String, String> _normalize(Map<String, String> input) {
    final out = <String, String>{};
    for (final entry in input.entries) {
      final cleaned = _clamp(sanitizeImportedText(entry.value));
      if (cleaned.trim().isEmpty) continue;
      out[entry.key] = cleaned;
    }
    return out;
  }

  /// [input] cleaned and cut to the limits, and whether the cut dropped any.
  static (Map<String, List<String>>, bool) _normalizeConflicts(
    Map<String, List<String>> input,
  ) {
    final keys = input.keys.toList()..sort();
    final out = <String, List<String>>{};
    var dropped = false;
    for (final (index, key) in keys.indexed) {
      final values =
          input[key]!
              .map(sanitizeImportedText)
              .map(_clamp)
              .where((value) => value.trim().isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      if (values.isEmpty) continue;
      if (index >= kMaxSnippetLibraryEntries) {
        dropped = true;
        break;
      }
      if (values.length > kMaxSnippetConflictValues) dropped = true;
      out[key] = List.unmodifiable(values.take(kMaxSnippetConflictValues));
    }
    return (out, dropped);
  }

  static String _clamp(String text) =>
      text.length <= kMaxWalkthroughSnippetLength
      ? text
      : text.substring(0, kMaxWalkthroughSnippetLength);

  @override
  bool operator ==(Object other) =>
      other is WalkthroughSnippetLibrary &&
      _mapEq.equals(other._snippets, _snippets) &&
      const DeepCollectionEquality().equals(other._conflicts, _conflicts);

  @override
  int get hashCode => Object.hash(
    _mapEq.hash(_snippets),
    const DeepCollectionEquality().hash(_conflicts),
  );
}
