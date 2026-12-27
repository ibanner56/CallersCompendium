# Design: Iconography convention

*UX review item 6.3 · v0.1 (2026-07-15).*

## The rule

**Outlined = idle / unselected. Filled = active / selected.**

Within any one surface, idle and decorative inline icons share a single weight
(**outlined**). The **filled** weight is reserved for genuinely active, selected,
or toggled-on states. This keeps visual weight consistent so the eye isn't
drawn to an arbitrarily "heavier" glyph that carries no extra meaning.

Applies to:

- **Toggles / selectable controls** — supply an outlined `icon` for the idle
  state and the filled counterpart as `selectedIcon`, gated by `isSelected`
  (e.g. the Perform app bar's auto-size and stage toggles, and the nav rail /
  navigation bar destinations).
- **Decorative / metadata markers** — the chip avatars on Collection rows
  (times called, tags, unreadable figures) and the Perform header's meta rows
  use the **outlined** weight.
- **Status indicators** — status glyphs (`error_outline`,
  `warning_amber_outlined`, `check_circle_outline`) use the outlined weight;
  severity is carried by color + label, not by icon fill.
- **App-bar action icons** — keep one weight within a single bar.

## Centralized glyphs

Concept glyphs live in one place so the same idea always reads the same way:

- `formationIcon` and `progressionIcon` — `app/lib/src/search/facet_labels.dart`.
- **Dialect** = `Icons.groups_outlined` / `Icons.groups` (idle / active). Used by
  the dialect quick-switch (dance view and Perform). Perform has no separate
  canonical-terms toggle: two identical glyphs side by side in one toolbar could
  not be told apart, and Canonical is already a choice in the quick-switch.
- **Dance form** = `DanceFormIcon` (`app/lib/src/widgets/dance_form_icon.dart`),
  each form's set drawn as callers sketch it: contra is one hands four, with
  the next dancer in each line drawn small above and below it, ECD a figure
  eight, square a couple on each side of the square. The
  Material font has no glyph for any of the three sets, so these are painted;
  they take their size and colour from the ambient `IconTheme`, as an `Icon`
  does. **Dancer level** = `Icons.signal_cellular_alt_outlined` (Perform
  header and program summary; the Level filter chips use
  `Icons.signal_cellular_alt`). Neither reuses the
  Dialect pair above, so a form or level marker is never mistaken for the
  dialect quick-switch.
- **Already in this program** = `Icons.playlist_add_check`: on a picker row,
  and beside "Also in slot 7" in the builder's list. `progressionIcon` is the
  repeat arrows, so a repeated dance does not use those.
- **App language (app locale)** = `Icons.translate_outlined` /
  `Icons.translate`. Settings no longer has a section of its own for it (the
  language selector now sits in General), so nothing draws it today.
  `Icons.translate` is reserved for app-language/locale only and must **not** be
  reused for dialect selection (they are different concepts).

## Exceptions

If a glyph has **no** outlined counterpart in the Material Icons set, it is
acceptable to keep the filled glyph rather than substitute a mismatched one that
hurts recognizability. Document any such exception here.

- **Dance form glyphs** (`DanceFormIcon`) are painted, not Material glyphs, and
  do not follow the outlined/filled pair: the contra and square glyphs are
  solid dots, one per dancer, while the ECD figure eight is a stroked line. The
  maintainer chose this set from mock-ups that also showed the dots as outlined
  rings, which were faint at the Collection avatar's 20 px. The dots stay filled
  whatever the state, since the glyph is never a toggle.
- **The rating on a Collection row** (`DanceListTile`) is a filled `Icons.star`
  beside its number: the glyph of a set star in the editor's rating control.

Note: many line-based glyphs (e.g. `search`, `add`, `close`, `sort`,
`more_vert`, `link`) expose an `_outlined` alias that is visually identical to
the base glyph. These carry no filled/outlined distinction, so they are left at
their default name — mechanical renaming would add noise without changing the
rendered UI.
