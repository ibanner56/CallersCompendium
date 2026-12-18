import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';

/// Persistence key for the user's per-[FormationShape] color overrides
/// (issue #367). Stored as a JSON object mapping a shape's stable enum `.name`
/// to a packed ARGB int ([Color.toARGB32]). Only shapes the user explicitly
/// overrode are stored; every other shape falls back to the family palette.
const String kFormationColorOverridesKey = 'formation_color_overrides';

/// Resolves a persisted settings value into the per-shape color-override map
/// (issue #367).
///
/// Defensive by construction — this map is user/settings input that gets
/// serialized and reloaded, so a corrupt or hostile payload must never crash or
/// render an invisible label:
///
/// - A `null`, non-`Map`, or otherwise unexpected top-level value yields an
///   empty (mutable) map — the "no overrides" state, so no label is colored
///   (set-list rows keep their family tint).
/// - Only keys that exactly match a known [FormationShape] `.name` are kept;
///   unknown/removed shape keys are ignored gracefully (naturally bounding the
///   result to at most [FormationShape.values] entries).
/// - Each value is validated and normalized by [normalizeArgb], the shared
///   rule set (non-numeric, non-finite, fractional, negative and out-of-32-bit
///   values are rejected; whatever survives is forced fully opaque so a stored
///   zero-/low-alpha value can never make a highlight vanish). Tag colours
///   (issue #786) go through the same helper, so a hostile value is treated
///   identically wherever it entered from.
Map<FormationShape, Color> formationColorOverridesFromStored(Object? stored) {
  final result = <FormationShape, Color>{};
  if (stored is! Map) return result;
  final byName = {for (final s in FormationShape.values) s.name: s};
  stored.forEach((key, value) {
    if (result.length >= FormationShape.values.length) return;
    if (key is! String) return;
    final shape = byName[key];
    if (shape == null) return;
    final argb = normalizeArgb(value);
    if (argb == null) return;
    result[shape] = Color(argb);
  });
  return result;
}

/// Encodes the per-shape color-override map to a JSON-encodable object for
/// storage (issue #367): shape `.name` → packed ARGB int. Colors are stored
/// fully opaque so a round-trip is stable.
Map<String, int> encodeFormationColorOverrides(
  Map<FormationShape, Color> overrides,
) => {
  for (final entry in overrides.entries)
    entry.key.name: entry.value.toARGB32() | 0xFF000000,
};

/// Owns the user's per-[FormationShape] label-color overrides (issue #367) and
/// exposes them live to the widget tree.
///
/// Mirrors [CustomThemesController]: backed by the free-form
/// `SettingsRepository`, every mutation persists immediately and notifies
/// listeners so the formation labels re-tint live. Only shapes the user
/// explicitly set are stored; clearing a shape removes its override, so its
/// rows and label show no color again and its set-list rows go back to the
/// family tint.
class FormationColorsController extends ChangeNotifier {
  FormationColorsController(this._settings);

  final SettingsRepository _settings;

  final Map<FormationShape, Color> _overrides = {};

  /// Read-only view of the current overrides (only shapes the user set).
  Map<FormationShape, Color> get overrides => Map.unmodifiable(_overrides);

  /// The user's override color for [shape], or `null` when unset (the label
  /// then renders without a badge; only set-list rows fall back to the family
  /// tint, through `setListAccentForRow`).
  Color? overrideFor(FormationShape shape) => _overrides[shape];

  /// Loads persisted overrides from storage. Safe to call once at startup;
  /// malformed payloads degrade to "no overrides" rather than throwing.
  ///
  /// Transactional: the read finishes before the overrides are replaced, so a
  /// failing read leaves the previous overrides untouched.
  Future<void> load() async {
    final loaded = formationColorOverridesFromStored(
      await _settings.get(kFormationColorOverridesKey),
    );
    _overrides
      ..clear()
      ..addAll(loaded);
    notifyListeners();
  }

  /// Sets [shape]'s override to [color] (forced fully opaque), persists, and
  /// notifies.
  Future<void> setColor(FormationShape shape, Color color) async {
    _overrides[shape] = Color(color.toARGB32() | 0xFF000000);
    await _persist();
    notifyListeners();
  }

  /// Clears [shape]'s override (so only set lists tint it, with its family
  /// color), persists,
  /// and notifies. No-op if the shape had no override.
  Future<void> clearColor(FormationShape shape) async {
    if (_overrides.remove(shape) == null) return;
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() => _settings.set(
    kFormationColorOverridesKey,
    encodeFormationColorOverrides(_overrides),
  );
}
