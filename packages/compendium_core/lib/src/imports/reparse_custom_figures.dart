import '../model/bar_timing.dart';
import '../model/enums.dart';
import '../model/figure.dart';
import '../model/phrase_structure.dart';
import '../storage/figure_reparse.dart';
import '../taxonomy/form_figures.dart';
import '../taxonomy/taxonomy.dart';
import 'beat_implied_balance.dart';
import 'borrowed_figure_reading.dart';
import 'callersbox_figure_dialect.dart';
import 'contradb_figure_dialect.dart' show mentionsStarPromenade;
import 'ecd_bars.dart';
import 'while_container.dart' show forwardAndBackSide;
import 'ecd_figure_parser.dart';
import 'figure_front_end_fan_out.dart';
import 'free_text_entry.dart';
import '../taxonomy/user_figure_use.dart';

/// Upper bound on the length of stored custom text we will feed back through
/// the parser. Import-gap text is a single figure line (typically a few dozen
/// characters); anything beyond this is treated as malformed/hostile stored
/// data and left untouched rather than doing unbounded recognition work. The
/// stored text may have originated from an online import, so per OWASP we treat
/// it as untrusted even though it now lives locally.
const int maxReparseTextLength = 2000;

/// Re-runs the fan-out parser ([parseFigureLineFanOut]), after the Caller's
/// Box reading of a move with trailing facing or shape clauses
/// ([lineWithTrailingFacings]), over the stored text of
/// every [CustomOrigin.importGap] custom figure in [figures], upgrading in place
/// any that now map to a structured taxonomy move.
///
/// This is the local-first heart of issue #417: an import-gap custom only ever
/// existed because the parser could not map its source line at import time
/// (#398). Improved taxonomy/recognizers since then — and now the fan-out across
/// all three source front-ends (ContraDB > CallersBox > CallersCompanion) — can
/// structure some of those lines without the user deleting and re-importing
/// (which would lose their tags, ratings, notes, etc.).
///
/// Contract:
/// - Only figures with `isCustom && customOrigin == CustomOrigin.importGap` are
///   ever considered. [CustomOrigin.userEntered] customs and structured figures
///   pass through byte-identical — this is the whole point of the #398 flag.
/// - A figure is replaced ONLY when its re-parse yields a non-null, non-custom
///   figure of the dance's own form ([figureFitsForm] for [taxonomy]'s form):
///   a square's line is never upgraded to a contra call. The one exception
///   is a figure borrowed from another form (ADR-010 §4.4): with
///   [borrowing], in a contra or English dance, a line the dance's
///   own grammar does not read is read with the other form's, and replaced
///   when the whole line reads as that form's figures, none of them shadowed
///   in the dance ([readBorrowedFigures]): `siding` in a contra dance becomes
///   ECD's siding. A square dance's line never is. If the re-parse still
///   degrades to custom (no confident match), the original figure is kept
///   unchanged (still import-gap). This makes the operation idempotent: a
///   second run finds nothing further to upgrade.
/// - Untrusted stored text is guarded before parsing (must be a non-empty
///   String no longer than [maxReparseTextLength]; beats coerced to a safe
///   non-negative int). [parseFigureLineFanOut] itself never throws (parse-
///   never-fails), so a malformed line degrades to custom rather than crashing.
/// - A line naming a star promenade is never upgraded (#2789): its stored text
///   does not say whether its subject is ContraDB's center or The Caller's
///   Box's `who`, so only a re-import structures it.
/// - When nothing changes the input list is returned unchanged (identity
///   preserved) so repository callers can cheaply skip the write.
///
/// An English line's leading bar range counts by [meter], or, with no meter
/// stated, by [phraseStructure]'s beats per bar ([ecdMeterForBars]). Where
/// [phraseStructure]'s phrases differ in beats per bar (#2303) the meter does
/// not count it: each range is counted from where its figure starts, each bar
/// as long as the phrase it falls in ([BarTiming.byPhrase]). A figure starts
/// where the figures before it, as re-read, end; a step of a sequence where
/// the steps before it end.
///
/// A line that re-reads as a sequence (a Caller's Box grand right and left or
/// weave the ring) is upgraded only where it is no longer than
/// [phraseStructure]'s phrase at the beat it starts; with no
/// [phraseStructure] it stays custom.
///
/// [borrowing] is off only for "Convert English dances"
/// (`migrateEcdDance`), which re-reads an English dance's lines with the ECD
/// grammar alone, as it always has.
FigureReparseOutcome reparseImportGapFigures(
  List<Figure> figures, {
  Taxonomy? taxonomy,
  String? meter,
  PhraseStructure? phraseStructure,
  bool borrowing = true,
}) {
  final borrowFor = borrowing ? taxonomy?.form : null;
  BarTiming? timing;
  if (phraseStructure != null) {
    if (phraseStructure.hasMixedMeter) {
      timing = BarTiming.byPhrase(phraseStructure);
    } else {
      meter = ecdMeterForBars(meter, phraseStructure);
    }
  }
  List<Figure>? rewritten;
  var upgraded = 0;
  // Where the next figure starts: each earlier figure's beats as re-read.
  var startBeat = 0;

  for (var i = 0; i < figures.length; i++) {
    final figure = figures[i];
    final result = figure.isContainer
        ? _tryUpgradeContainer(
            figure,
            taxonomy,
            borrowFor: borrowFor,
            containerDepth: 1,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            startBeat: startBeat,
          )
        : _tryUpgradeLeaf(
            figure,
            taxonomy,
            borrowFor: borrowFor,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            startBeat: startBeat,
          );
    final replacement = result?.figure;
    startBeat += (replacement ?? figure).beats;
    if (replacement == null) continue;
    rewritten ??= List<Figure>.of(figures);
    rewritten[i] = replacement;
    upgraded += result!.count;
  }

  return FigureReparseOutcome(
    figures: rewritten ?? figures,
    upgradedCount: upgraded,
  );
}

/// Recurses into any structural container, calling [_tryUpgrade] on each
/// leaf and itself on each legal other-kind child. If any descendant
/// upgrades, rebuilds the container preserving the container's [Figure.beats] —
/// the group total is the authoritative section-math count and must not be
/// replaced by child beats.
///
/// A replacement that would create same-kind or deeper nesting is **declined**
/// (left unchanged) rather than nested or flattened. Flattening would splice
/// children that share a different beat total into this container, silently
/// corrupting section maths.
///
/// [upgradedCount] in the returned record counts upgraded custom descendants,
/// consistent with the top-level counter semantics.
///
/// Returns `null` when [figure] is not a container, or when no child upgrades.
({Figure figure, int count})? _tryUpgradeContainer(
  Figure figure,
  Taxonomy? taxonomy, {
  DanceForm? borrowFor,
  required int containerDepth,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  int startBeat = 0,
}) {
  if (!figure.isContainer) return null;
  final children = figure.subFigures;
  List<Figure>? newChildren;
  var upgraded = 0;
  // A sequence's steps follow one another; a meanwhile's sides and a
  // modifier's parts all start with the container.
  var childStart = startBeat;
  for (var i = 0; i < children.length; i++) {
    final child = children[i];
    final result = child.isContainer
        ? _tryUpgradeContainer(
            child,
            taxonomy,
            borrowFor: borrowFor,
            containerDepth: containerDepth + 1,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            startBeat: childStart,
          )
        : _tryUpgradeLeaf(
            child,
            taxonomy,
            borrowFor: borrowFor,
            allowContainerReplacement: containerDepth < kMaxContainerDepth,
            // A side is upgraded in place: the container keeps its kind. A
            // stored meanwhile does not say whether it was a `||` line or a
            // `while` line (ContraDB or typed), and only the second becomes a
            // modifier on a fresh import (`whileModifierContainer`), so Re-check does
            // not rebuild one.
            side: !figure.isSequence,
            meter: meter,
            timing: timing,
            phraseStructure: phraseStructure,
            startBeat: childStart,
          );
    final replacement = result?.figure;
    // A side of a meanwhile or a part of a modifier is read on import one
    // figure at a time, never as a sequence, so a grand right and left or
    // weave the ring there stays custom (dance 1834, `Square through 4 (…) ||
    // Grand right and left (…)`). Re-check keeps it so too, rather than give
    // it a sequence of the side's 0 beats that no even split checked. Other
    // sequences (an ECD line's bars) are not affected.
    final declined =
        replacement == null ||
        (replacement.isContainer &&
            (containerDepth >= kMaxContainerDepth ||
                !_isLegalContainerChild(figure, replacement) ||
                (!figure.isSequence && isPassListSequence(replacement))));
    // The next step starts where this one ends as it will be saved: a
    // replacement that is declined leaves the step as it was.
    if (figure.isSequence) {
      childStart += (declined ? child : replacement).beats;
    }
    if (declined) continue;
    newChildren ??= List<Figure>.of(children);
    newChildren[i] = replacement;
    upgraded += result!.count;
  }
  if (newChildren == null) return null;
  return (
    // Use copyWith so every field the container may carry — walkthroughOverride,
    // customOrigin, assumedSubject, schemaVersion, and any future params — is
    // preserved by construction rather than by remembering to name it.
    // Only params['figures'] is replaced; beats lives at params['beats'] and
    // comes through the spread automatically.
    figure: figure.copyWith(
      params: {
        ...figure.params,
        'figures': List<Figure>.unmodifiable(newChildren),
      },
    ),
    count: upgraded,
  );
}

bool _isLegalContainerChild(Figure parent, Figure child) {
  if (!child.isContainer || child.move == parent.move) return false;
  return child.subFigures.every((grandchild) => !grandchild.isContainer);
}

({Figure figure, int count})? _tryUpgradeLeaf(
  Figure figure,
  Taxonomy? taxonomy, {
  DanceForm? borrowFor,
  bool allowContainerReplacement = true,
  bool side = false,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  int startBeat = 0,
}) {
  final replacement = _tryUpgrade(
    figure,
    taxonomy,
    borrowFor: borrowFor,
    side: side,
    meter: meter,
    timing: timing,
    phraseStructure: phraseStructure,
    startBeat: startBeat,
  );
  if (replacement == null ||
      (!allowContainerReplacement && replacement.isContainer)) {
    return null;
  }
  return (figure: replacement, count: 1);
}

/// Returns a structured replacement for [figure] if it is an import-gap custom
/// whose stored text now parses to a structured move, else `null` (leave as-is).
///
/// The line is read with [taxonomy]'s grammar first. With [borrowFor], the
/// form of the dance it is in, a line that grammar leaves unread is read
/// with the other borrowing form's, and taken when the whole line reads as
/// that form's figures, none shadowed in the dance (ADR-010 §4.4,
/// [readBorrowedFigures]).
Figure? _tryUpgrade(
  Figure figure,
  Taxonomy? taxonomy, {
  DanceForm? borrowFor,
  bool side = false,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  int startBeat = 0,
}) {
  if (!figure.isCustom || figure.customOrigin != CustomOrigin.importGap) {
    return null;
  }
  // A use of a figure of your own (#1023) is never an import gap, whatever
  // its origin says: re-parsing its line would drop the reference.
  if (hasUserFigureReferenceKeys(figure)) return null;

  final rawText = figure.params['text'];
  if (rawText is! String) return null;
  // Reject an oversized raw string BEFORE trimming/copying it: `trim()` on a
  // multi-megabyte malformed value would already do the unbounded work we want
  // to avoid. Guard on the raw length first, then normalise.
  if (rawText.length > maxReparseTextLength) return null;
  final text = rawText.trim();
  if (text.isEmpty) return null;

  final rawBeats = figure.params['beats'];
  final beats = rawBeats is int && rawBeats > 0 ? rawBeats : 0;

  final line = splitForReparse(text, beats);
  if (line == null) return null;

  Figure? readWith(Taxonomy? taxonomy) => _upgradeFromLine(
    figure,
    line,
    taxonomy,
    side: side,
    meter: meter,
    timing: timing,
    phraseStructure: phraseStructure,
    startBeat: startBeat,
  );
  final own = readWith(taxonomy);
  if (own != null) return own;
  return readBorrowedFigures(borrowFor, (lender) {
    final read = readWith(lender);
    return read == null ? null : [read];
  })?.single;
}

/// [figure]'s stored [line], read with [taxonomy]'s grammar alone, as its
/// structured replacement, or null when that grammar does not read it as a
/// figure of [taxonomy]'s form. See [_tryUpgrade].
Figure? _upgradeFromLine(
  Figure figure,
  ({String text, int beats}) line,
  Taxonomy? taxonomy, {
  required bool side,
  String? meter,
  BarTiming? timing,
  PhraseStructure? phraseStructure,
  required int startBeat,
}) {
  // An English dance's line is read by the ECD grammar, never into a contra
  // move (ADR-006 §5.1, W6); a contra figure borrowed into it is read after
  // this, with contra's grammar ([_tryUpgrade]). It does not see the dance's formation, so a
  // ring's fraction ("circle half way") stays a note rather than a guessed
  // count of places. A leading bar range counts in bars of [meter].
  if (taxonomy?.form == DanceForm.ecd) {
    final read = parseEcdFigureLine(
      line.text,
      beats: line.beats,
      progression: figure.progression,
      meter: meter,
      timing: timing,
      startBeat: startBeat,
    );
    if (read == null || read.isCustom) return null;
    return read.copyWith(
      note: _mergeNotes(figure.note, read.note),
      walkthroughOverride: figure.walkthroughOverride,
    );
  }
  // A star promenade stays custom (#2789): the stored text does not say whose
  // wording it is, and the two sources read its subject differently. ContraDB's
  // names the dancers in the center, The Caller's Box's the dancer picked up
  // (`who`), and the fan-out reads it the second way. A ContraDB custom is
  // structured only by a re-import, which knows its source *(agent's call,
  // 2026-12-12; rejected: reading it as The Caller's Box's, which put
  // ContraDB's center in `who` from v26 on; routing by the dance's source is
  // #2891)*.
  if (mentionsStarPromenade(line.text)) return null;

  // A move with trailing facing or shape clauses reads as the Caller's Box
  // importer reads it ([lineWithTrailingFacings]): the single-line reader
  // below never splits at `;`.
  final read =
      lineWithTrailingFacings(
        line.text,
        beats: line.beats,
        progression: figure.progression,
        taxonomy: taxonomy,
        // The move itself must read as the reader below would read it, or
        // this would undo the demotion described there.
        firstClauseReads: (clause) {
          final head = parseFigureLineFanOut(
            clause,
            taxonomy: taxonomy,
            demoteNoteTails: true,
          );
          return head != null && !head.isCustom;
        },
      ) ??
      parseFigureLineFanOut(
        line.text,
        beats: line.beats,
        progression: figure.progression,
        taxonomy: taxonomy,
        // Same rule as free-text entry: a saved import-gap custom whose line
        // only parses with a leftover move/`and back`/number note must stay
        // custom, or this upgrade would undo the demotion that made it one.
        demoteNoteTails: true,
      );
  // A side of a meanwhile, or a part of a modifier, reads a forward and back
  // as an import now reads that side ([forwardAndBackSide], #2808), so a
  // side stored before then as custom text is upgraded too.
  final parsed = side && (read == null || read.isCustom)
      ? forwardAndBackSide(line.text, taxonomy: taxonomy) ?? read
      : read;

  // Keep the original when the re-parse is empty or still custom: an import-gap
  // figure that re-parses to custom stays exactly as it was (idempotent).
  if (parsed == null || parsed.isCustom) return null;
  // Only the dance's own form's calls (Hudson, 24 November 2026): contra's
  // grammar reads a square's line into contra's calls, so until squares have
  // a grammar of their own such a line stays as it is.
  if (taxonomy != null && !figureFitsForm(parsed, taxonomy.form)) return null;
  // A sequence read from one line (a grand right and left or weave the ring)
  // must fit the phrase it starts in, as the Caller's Box importer requires
  // and the editor will not hold a longer one. With no [phraseStructure] it
  // cannot be checked, so the line stays custom *(agent's call, 2026-12-11:
  // the fail-safe; the app's Re-check always passes the dance's own)*.
  if (parsed.isSequence &&
      (phraseStructure == null ||
          parsed.beats > phraseStructure.phraseBeatsAt(startBeat))) {
    return null;
  }

  // Carry the authored per-figure walkthrough snippet across the upgrade: the
  // editor persists one for a custom figure, and an "upgrade" must not discard
  // user text. (A `wordingOverride` is never persisted on a custom, #1394, so
  // there is nothing of it to carry.)
  // The stored custom is a whole import line, so unless it is a `;` line its
  // beats are the figure's own and imply a box circulate's or square
  // through's balance as they do on import (#1975).
  return beatImpliedBalance(line.text, parsed).copyWith(
    note: _mergeNotes(figure.note, parsed.note),
    walkthroughOverride: figure.walkthroughOverride,
  );
}

/// Combines the [original] custom figure's note with the newly structured
/// figure's recognizer [parsed] note so neither is silently dropped when a
/// figure is upgraded. Keeps the single note when only one is present (or they
/// are equal), and joins two distinct notes with `'; '` in a stable order
/// (original first) when both exist.
String? _mergeNotes(String? original, String? parsed) {
  if (original == null || original == parsed) return parsed;
  if (parsed == null) return original;
  return '$original; $parsed';
}
