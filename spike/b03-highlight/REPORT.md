# B03 spike: word-by-word Find highlighting in the user guide

This is a throwaway spike on branch `claude/b03-spike-find-highlight` and is not for merge.
It answers one question: can matched words be highlighted in the rendered guide, how good does it look, and what would it cost?

**Short answer:** yes. Highlights work in headings, body text, lists, links and table cells, with accent and case folding, and links keep working.
The highlighting itself is cheap. The cost is that every query change re-renders the whole chapter. On the longest chapter that is about 0.35–0.5 s of UI-thread build in a profile build on this VM, the same order as opening the chapter.
Live highlighting on every keystroke needs per-block rebuilding. Highlighting once the query settles works with what is here.

All results below were taken on commit `b5a93f421`, except the two desktop captures. Those were re-taken on the report commit, which changes only their query in the spike test. It sits on `origin/main` at `5016d37e0`.

## Approach

The renderer is `flutter_markdown_plus` 1.0.12 on `markdown` 7.x. It has no hook between parsing and building: `Markdown` parses `data` itself, inside a private state class.
So the spike adds `HighlightingMarkdownBody` (`app/lib/src/screens/user_guide/guide_find_highlight.dart`). It is a small `MarkdownBuilderDelegate` that:

1. parses the guide with the same `md.Document` settings the package uses (GFM, `encodeHtml: false`);
2. runs **`highlightMatches`**, an AST transform that wraps every match in a `<mark>` element;
3. hands the AST to the package's public `MarkdownBuilder`, with a `GuideMarkBuilder` registered for `mark`.

`GuideMarkBuilder` returns a `Text.rich` holding one styled `TextSpan`. The builder merges that span into the paragraph's own `SelectableText.rich`, so wrapping, selection and line height don't change.

- **Folding** (`foldForFind`): lowercase; precomposed Latin accents stripped by a table (Latin-1 Supplement and Latin Extended-A); combining marks dropped; whitespace runs collapsed. Every folded UTF-16 unit keeps the original `[start, end)` range it came from:
  - a dropped combining mark widens the previous unit, so a highlight covers the whole grapheme;
  - an expansion maps each output unit to the same source range (`ß` → `ss`, `æ` → `ae`, `İ` → `i̇` → `i`);
  - astral characters keep UTF-16 offsets.
- **Runs:** a match is searched within one block (`p`, `h1`–`h6`, `li`, `td`, `th`, `blockquote`). Text nodes under inline elements (`strong`, `em`, `a`) are joined first, so a match across a bold boundary (`**ca**fé`) is found. It becomes several `<mark>`s that share one match index.
- **Code:** text under `code` or `pre` is never searched or highlighted. It also breaks the run, so no match straddles it.
- **Links:** a `<mark>` inside a link carries the link's `href`. `GuideMarkBuilder` gives the highlighted span its own `TapGestureRecognizer` that calls the same `onTapLink`.
- **Headings:** the doc view's existing `_AnchoredHeadingBuilder` used to render `element.textContent` as plain text. It now builds spans from the heading's children, so marks show there too. Anchor slugs are unchanged, because `textContent` is unchanged.
- **Next / previous:** after the frame, `revealCurrentMatch` walks the `RenderEditable`s under the body and finds the span painted in the current-match colour. It measures the span with `getBoxesForSelection`, then scrolls the guide's own `ScrollPosition` so the match sits a third of the way down the viewport (`getOffsetToReveal(…, 0.33)`). It jumps instead of animating when Reduce motion is on.
- **Colours** (my call): theme tokens only.
  - All matches: `tertiaryContainer` background, `onTertiaryContainer` text.
  - The current match: `tertiary` background, `onTertiary` text, and a 2.5× underline, so it is told apart by more than colour.
  - I rejected `primaryContainer` because guide links are already primary-coloured, and the highlight would blur with them.

I tried only one approach, because it worked. Two others were considered and set aside without being tried:

- a custom `InlineSyntax` on the source. Inline syntaxes match raw Markdown, so accent folding would have to see through escapes and entities, and could match inside link URLs.
- a custom text builder. `MarkdownElementBuilder.visitText` is keyed by the enclosing *block* tag only, so it would drop inline styles and links.

The diff against `origin/main`:

- `guide_find_highlight.dart` (new, 626 lines including comments);
- `user_guide_doc_view.dart` (+66/−14): new parameters, a heading builder that renders marks, and the swap from `Markdown` to `HighlightingMarkdownBody`;
- three lookups in `user_guide_screen_test.dart` changed from `find.byType(Markdown)` to the new widget. Those were the only failures the swap caused; all 48 user-guide tests pass with it.
- spike tests and captures: `app/test/spike/b03_highlight_test.dart`, `app/lib/spike_b03_bench.dart`.

## What worked

All of these come from `app/test/spike/b03_highlight_test.dart` (19 tests, all passing on `b5a93f421`).

- **Accent and case folding**:
  - `cafe` finds `café`, both precomposed and as `e` + U+0301;
  - `emile` finds `Émile`, and an accented query finds plain text;
  - `strasse` finds `Straße`; `stras` highlights the whole `Straße`;
  - `istanbul` finds `İstanbul`;
  - offsets stay right after an emoji;
  - a soft line break inside a phrase still matches.

  I mutated the folding so a combining mark doesn't widen the highlight: the test went red (`(3, 7)` instead of `(3, 8)`). I mutated the transform so code is searched: the test went red (6 matches instead of 5). Both were restored from the commit.
- **Every element type** in one fixture: heading, body text, a link, a list item and a table cell are highlighted. A code span is not. There is exactly one current match, and the count reads "1 of 5".
- **Links still work:** tapping the highlighted part of a link, and tapping its unhighlighted part, both call `onTapLink` with the link's `href`. This was a real tap at the laid-out glyph position, not a direct handler call.
- **Next / previous** on `imports.md` (390×844 dp): over five steps of "next", the current match's rectangle is inside the guide's viewport each time, and the scroll offset moves down the chapter.
- **Real examples from the bundled guides** (captures below):
  - `emile` → *Émile* in `collection.md`, body text. The `` `emile` `` code span next to it is correctly not highlighted.
  - `ecole` → *École* in a `collection.md` list item, in italics.
  - `import` in `imports.md` (240 matches) → H2 and H3 headings, bold text, list items, link text in table cells, and mid-word in "Re-**import**" and "**import**s". Matching is substring matching.

## What didn't, or needs a decision

1. **Per-keystroke cost (main finding).** Every query change re-renders the whole chapter. The highlighting itself is cheap: about 27 ms per query in a debug-mode test (parse + mark 71 ms vs parse 44 ms). Layout of the rebuilt chapter is the cost.
   - `flutter_markdown_plus` gives every paragraph a `UniqueKey()` (`builder.dart`, `_buildRichText`), so no paragraph element survives a rebuild and every paragraph is laid out again.
   - Moving to the next match costs the same as typing, because the current match's style changes.
   - Ways out: highlight only once the query settles (debounce plus a minimum length; "s" alone gives 5,040 matches in `imports.md`), and/or split the AST into top-level blocks, each built and keyed separately, so only blocks whose marks change rebuild. The second is the real work in shipping this.
2. **A highlighted link becomes two links for a screen reader.** With `fields` in `collection.md`, "Make your own fields" is exposed as two link nodes, "Make your own " and "fields". The text is unchanged. With `emile` (no link hit) the semantics tree is identical: 482 labelled nodes before and after.
   - Cause: the paragraph builds one semantics node per span that has a recognizer.
   - Fixes to try when shipping: give the whole link one span and paint the highlight some other way, or accept the split. Not tried in the spike.
3. **High-contrast theme:** `tertiary` and `tertiaryContainer` are the same colour there (1.00:1). So in that theme the current match differs from the other matches only by its underline. Text contrast is still 14.87:1. It needs its own token choice.
4. **Light theme subtlety:** the match background against the page is 1.15:1, a pale yellow on near-white. Text on it is 13.78:1, so it is readable, but in the captures the non-current matches are easy to overlook. A stronger token is a design call.
5. **Matching semantics to settle with the section-level Find** (questions, not bugs):
   - Substring vs word-start: `import` matches inside "Re-import" and "imports".
   - Whether code spans count. They are excluded here; if the section-level Find counts them, its counts and these highlights will disagree.
   - `æ`→`ae` and `ø`→`o`.
   - Image alt text is not searched: images render through `_GuideImage`, outside this path.
6. **Finding the current match by its colour** is a spike shortcut. It would break if any other span shared that background. A shipped version should tag the span (for example keep the match index on a side map built during the build) or wrap the block in a keyed widget.
7. **Not checked:**
   - selecting text across a highlight;
   - right-to-left text;
   - the web build;
   - a real screen reader (TalkBack or VoiceOver): only the semantics tree was compared;
   - real devices: all numbers are from this 4-vCPU Linux VM.

## Measurements

### Profile-mode build (`app/lib/spike_b03_bench.dart`)

How it was taken:

- `flutter build linux --profile -t lib/spike_b03_bench.dart`, run under `xvfb-run`, on `b5a93f421`;
- Impeller on software OpenGL, so the **raster numbers are not representative**; the build numbers are the CPU cost;
- 1280×1024 window, `imports.md` (98,915 characters, the largest bundled guide), light theme, real bundled fonts;
- each step changes the host's state once. *Wall* is from `setState` to `endOfFrame`. *Build* and *raster* are the slowest `FrameTiming` within 1.2 s after the step;
- three rounds; round 1 is discarded as warm-up; each figure is the **larger of the two remaining samples** (n = 5 for "next match").

Raw output: `profile-bench.txt`.

| Step | Wall ms | Build ms | Raster ms |
| --- | ---: | ---: | ---: |
| Re-open the chapter, no query (baseline) | 620 | 455 | 25 |
| Type "s" | 546 | 424 | 28 |
| Type "sp" | 567 | 342 | 28 |
| Type "spr" | 714 | 496 | 40 |
| Type "spre" | 673 | 477 | 21 |
| Type "sprea" | 523 | 344 | 22 |
| Type "spreadsheet" (18 matches) | 558 | 362 | 25 |
| Query settled, reveal the first match | 506 | 345 | 36 |
| Next match | 506 | 345 | 27 |
| Clear the query | 683 | 445 | 22 |

An earlier run of the same benchmark, before the change that centres the revealed match, gave the same picture: 420–890 ms build per step.

### Debug-mode widget test (`cost` group; `cost.txt`)

JIT, test binding, no rasterization, real fonts, 390×844 dp. These are useful for ratios only. They were taken on `58e3cb6a4`, whose `lib/` is identical to `b5a93f421`'s; an earlier run on `b5a93f421` was 20–25% slower throughout:

- parse only: 44 ms;
- parse + mark "spreadsheet": 71 ms;
- one pump after a query change: median 795–990 ms;
- one pump after the next-match step: 982 ms;
- a rebuild with nothing changed: 67 ms. This shows the widget skips re-rendering when its inputs are equal.

### Semantics (`semantics.txt`)

The whole semantics tree of `collection.md` was walked with and without a query, and the labels compared. The text content was identical every time; node boundaries differ only where a link is highlighted (item 2 above).

### 2× text scale

Captured, not measured. Highlights wrap with the text and keep their line height. The table cells reflow and the highlighted link cells stay legible (`phone-dark-2x-import.png`). Only the test harness's own Find bar crowds at 2× (`phone-light-2x-emile.png`); that bar is not a design proposal.

### Contrast (`contrast.txt`, WCAG ratio)

| Theme | Match text / bg | Current text / bg | Match bg / page | Current bg / match bg |
| --- | ---: | ---: | ---: | ---: |
| Light | 13.78 | 6.69 | 1.15 | 5.38 |
| Dark | 7.57 | 8.01 | 1.86 | 5.67 |
| High contrast | 14.87 | 14.87 | 14.22 | 1.00 |

## Captures

Golden-style widget-test captures at device pixel ratio 2. The bar at the top is a minimal test harness for driving Find, not a design proposal.

| File | Shows |
| --- | --- |
| `phone-light-emile.png`, `phone-dark-emile.png` | 390 dp. `emile` → *Émile* (accent fold), current match; the `emile` code span next to it is not highlighted |
| `phone-light-ecole.png`, `phone-dark-ecole.png` | `ecole` → *École*, italic, in a list item |
| `desktop-light-import.png`, `desktop-dark-import.png` | 1200 dp. `import`: H2/H3 headings, bold text, list items, link text in table cells, mid-word matches; current match (7 of 240) underlined in a table link |
| `phone-light-2x-emile.png`, `phone-dark-2x-import.png` | 2× text scale; body text, and (`import a`) table link cells |
| `phone-light-cafe-code-span.png` | `cafe`: its only occurrences in `imports.md` are code spans, so "No matches" |

Fonts: the app's Atkinson Hyperlegible, Fraunces and Roboto, loaded from `app/assets/fonts` with the repo's `test/support/real_fonts.dart`.

- Code spans ask for the generic `monospace` family, which the app does not bundle; DejaVu Sans Mono stands in for the platform's monospace font.
- Icons use the Flutter SDK's Material icon font.
- The `▸` in "Settings ▸ General" draws as a box: the bundled fonts lack it, and the test has no system fallback. A device would fall back to a system font.

## Risks

- **Accessibility:**
  - the split link nodes (item 2);
  - the high-contrast current-match token (item 3);
  - the current match is told apart by underline plus colour; screen readers are not told which match is current. A shipped version should announce "match N of M" through a live region, which this spike does not do.
- **Maintenance against `flutter_markdown_plus` upgrades:**
  - the spike re-creates about 60 lines of the package's private `_MarkdownWidgetState`: the parse settings, `createLink`, `formatText`, and the fallback stylesheet from `MarkdownStyleSheet.fromTheme` plus `textScaler`;
  - it relies on `MarkdownBuilder` (public, but with a long required-parameter constructor) and on how the builder merges an inline builder's `Text.rich` into the paragraph;
  - a package release that changes either fails visibly: the tests here would catch the merge.
  - The `MaterialUiCompatibilityBridge` dependency (#2702) is unchanged.
- **Offset-mapping edge cases:**
  - a match that ends inside an expansion highlights the whole source character (`stras` → `Straße`);
  - folding covers Latin-1 and Latin Extended-A only, which is every accented letter in today's guides; other scripts fold by `toLowerCase` alone;
  - whitespace collapses, so `foo bar` matches across a soft line break but not across a hard break (`<br>`), which is its own node;
  - matches never cross a block, a code span or a code block.
- **Pre-existing, not checked:** reading the code, `Markdown` re-parses in `didChangeDependencies` (for example after a text-scale change) using whatever `builders` map its widget last had. If the parent view doesn't rebuild first, the reused `_AnchoredHeadingBuilder` keeps its slug counter, and repeated headings could get shifted `-1` suffixes. I have not reproduced this.

## Size estimate to ship: M if highlights appear when the query settles; L for live per-keystroke highlighting

**M:**

- the transform and folding are written and tested here;
- productising means:
  - a Find bar with l10n and a live-region match count;
  - debounce and a minimum query length;
  - a semantics answer for highlighted links;
  - a high-contrast token;
  - tagging the current match properly;
  - replacing the colour lookup;
  - tests and the guide docs;
- performance is then one whole-chapter rebuild (about 0.35–0.5 s here on the largest guide) per settled query or match step.

**L:**

- everything in M, plus rendering each top-level block as its own keyed widget, so typing and "next" rebuild only the blocks whose marks change;
- that means building per block while sharing the heading-slug counter and list numbering across blocks;
- it keys around the package's per-paragraph `UniqueKey`;
- it is the part most exposed to `flutter_markdown_plus` internals.

## How to reproduce

```sh
cd app
flutter test test/spike/b03_highlight_test.dart --update-goldens   # tests, text measurements, captures
flutter build linux --profile -t lib/spike_b03_bench.dart
xvfb-run -a -s '-screen 0 1280x1024x24' build/linux/x64/profile/bundle/compendium_app | grep B03BENCH
```
