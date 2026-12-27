import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/formation_colors_scope.dart';
import '../data/capitalize_figures_scope.dart';
import '../data/decimal_turns_scope.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../data/figure_count_format.dart';
import '../data/numbered_part_headings_scope.dart';
import '../data/perform_text_scale.dart'
    show kPerformMaxAutoScale, kPerformScaleStep, performMinAutoScale;
import '../../l10n/app_localizations.dart';
import '../widgets/bar_timing.dart';
import '../widgets/figure_count.dart';
import '../search/facet_labels.dart';
import '../theme/app_shapes.dart';
import '../theme/app_theme_extension.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../theme/app_typography.dart';
import '../theme/set_list_accents.dart';
import '../widgets/formation_color_badge.dart';
import '../widgets/emphasis_text.dart';
import '../widgets/figure_line_view.dart';
import '../widgets/import_gap_badge.dart';
import '../widgets/program_status_chip.dart';
import '../theme/app_breakpoints.dart';
import '../theme/state_fills.dart';

/// Shared large-print rendering for Performance mode (`docs/design/ux.md` §5).
///
/// Extracted from [PerformDanceScreen] so both the single-dance Perform view
/// and the program-mode Perform view render *identically* and never diverge.
/// The dance card reuses the same correctness path as the detail card — core
/// [deriveSections] for phrase grouping and [FigureRenderer.render] for the
/// dialect-applied figure text.

/// Composes the in-view large-print [scale] *on top of* the user's existing
/// system / accessibility text scaling rather than replacing it, so we never
/// shrink text below what the user's device preference asks for.
TextScaler _effectiveScaler(BuildContext context, double scale) {
  final systemScale = MediaQuery.of(context).textScaler.scale(1);
  return TextScaler.linear(systemScale * scale);
}

/// Fit keys retain typography metrics, not animated paint properties.
TextStyle? _fitTextStyle(TextStyle? style) => style == null
    ? null
    : TextStyle(
        inherit: style.inherit,
        fontFamily: style.fontFamily,
        fontFamilyFallback: style.fontFamilyFallback,
        fontSize: style.fontSize,
        fontWeight: style.fontWeight,
        fontStyle: style.fontStyle,
        letterSpacing: style.letterSpacing,
        wordSpacing: style.wordSpacing,
        textBaseline: style.textBaseline,
        height: style.height,
        leadingDistribution: style.leadingDistribution,
        locale: style.locale,
        fontFeatures: style.fontFeatures,
        fontVariations: style.fontVariations,
        overflow: style.overflow,
      );

TextTheme _fitTypography(TextTheme theme) => TextTheme(
  displayLarge: _fitTextStyle(theme.displayLarge),
  displayMedium: _fitTextStyle(theme.displayMedium),
  displaySmall: _fitTextStyle(theme.displaySmall),
  headlineLarge: _fitTextStyle(theme.headlineLarge),
  headlineMedium: _fitTextStyle(theme.headlineMedium),
  headlineSmall: _fitTextStyle(theme.headlineSmall),
  titleLarge: _fitTextStyle(theme.titleLarge),
  titleMedium: _fitTextStyle(theme.titleMedium),
  titleSmall: _fitTextStyle(theme.titleSmall),
  bodyLarge: _fitTextStyle(theme.bodyLarge),
  bodyMedium: _fitTextStyle(theme.bodyMedium),
  bodySmall: _fitTextStyle(theme.bodySmall),
  labelLarge: _fitTextStyle(theme.labelLarge),
  labelMedium: _fitTextStyle(theme.labelMedium),
  labelSmall: _fitTextStyle(theme.labelSmall),
);

Object _fitEnvironment(BuildContext context) => (
  _fitTypography(Theme.of(context).textTheme),
  Localizations.localeOf(context),
  Directionality.of(context),
  CapitalizeFiguresScope.of(context),
  DecimalTurnsScope.of(context),
  CanonicalDiscouragedTermsScope.of(context),
  NumberedPartHeadingsScope.of(context),
  Object.hashAll([
    for (final form in DanceForm.values)
      FigureCountFormatScope.of(context, form),
  ]),
);

/// Width, in dp, of each edge hit zone in program Perform (previous and next
/// dance). The program screen sizes its zones with it and the card keeps its
/// Show walkthrough button clear of it, so the two cannot drift (#3154).
const double kPerformEdgeZoneWidth = 56;

/// Factor applied to the card's fixed vertical chrome (inter-element spacing and
/// padding) so it shrinks together with the text when the *auto-size* fit search
/// scales below 1.0 (issue #527). Without this, the fixed `AppSpacing` chrome
/// would dominate a short viewport and stop the card fitting no matter how small
/// the text got. Clamped to 1.0 so manual mode and the auto-size grow-to-fill
/// path (scale >= 1.0) keep their current spacing exactly — only the
/// shrink-to-fit case is affected.
double _chromeScale(double scale) => scale < 1.0 ? scale : 1.0;

/// The auto-size floor for a card whose body text is drawn at [cardFontSize]:
/// the scale at which that text matches the app's OS-scaled body text
/// (`bodyLarge`), so auto-size never makes the card harder to read than the
/// rest of the app (see [performMinAutoScale]).
double _autoScaleFloor(BuildContext context, double? cardFontSize) =>
    performMinAutoScale(
      bodyFontSize: Theme.of(context).textTheme.bodyLarge?.fontSize ?? 16,
      cardFontSize: cardFontSize ?? 16,
    );

/// The system text scale a dance card's in-view scale is composed on, carried
/// past the card's own `MediaQuery` override so the card's smaller text can be
/// floored against it ([_atLeastOsBodySize]).
class _OsTextScale extends InheritedWidget {
  const _OsTextScale({required this.scale, required super.child});

  final double scale;

  static double? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_OsTextScale>()?.scale;

  @override
  bool updateShouldNotify(_OsTextScale oldWidget) => oldWidget.scale != scale;
}

/// Keeps [child]'s text, drawn at [fontSize], at least as large as the app's
/// OS-scaled body text (`bodyLarge`), however far the auto-size fit shrinks
/// the card.
///
/// The fit's floor ([_autoScaleFloor]) is computed from the figure lines, the
/// card's main text. Text drawn smaller than the figure lines (figure notes,
/// "not counted", the figure count, the status banner) would otherwise sit below the OS body
/// size at that floor. Raising each of them to the OS body size on its own
/// keeps the floor's promise for every line of the card without lowering the
/// floor for the figures.
///
/// [maxScaleFactor] keeps an existing cap (the figure count's); where the cap is
/// below the floor, the cap wins. This changes nothing wherever the text's own
/// composed scale already reaches the OS body size: always in manual mode
/// (whose in-view scale is at least 1.0), and in auto-size once the in-view
/// scale is at least `bodyLarge / fontSize`. Between the fit's floor and that
/// scale the text is raised, so a note can be larger relative to its figure
/// line than at the default size.
Widget _atLeastOsBodySize(
  BuildContext context, {
  required double? fontSize,
  double maxScaleFactor = double.infinity,
  required Widget child,
}) {
  final osScale = _OsTextScale.maybeOf(context);
  if (osScale == null || fontSize == null || fontSize <= 0) {
    return maxScaleFactor.isFinite
        ? MediaQuery.withClampedTextScaling(
            maxScaleFactor: maxScaleFactor,
            child: child,
          )
        : child;
  }
  final body = Theme.of(context).textTheme.bodyLarge?.fontSize ?? 16;
  return MediaQuery.withClampedTextScaling(
    minScaleFactor: math.min(osScale * body / fontSize, maxScaleFactor),
    maxScaleFactor: maxScaleFactor,
    child: child,
  );
}

/// Scrolls [controller] in [direction] (1 down, -1 up) for a Perform key:
/// most of a viewport by default (so a pedal that sends arrows needs few
/// presses to reach the end), or [step] pixels. Returns false, scrolling
/// nothing, when the view is already at that end or does not scroll, so the
/// caller can move on to the next slot instead (PLAT-10).
bool scrollPerformBy(
  ScrollController controller,
  int direction, {
  double? step,
}) {
  if (!controller.hasClients) return false;
  final position = controller.position;
  final target =
      (position.pixels + direction * (step ?? position.viewportDimension * 0.8))
          .clamp(position.minScrollExtent, position.maxScrollExtent);
  // Within a pixel of the end counts as there, so a rounding remainder cannot
  // swallow a key press.
  if ((target - position.pixels).abs() < 1) return false;
  controller.jumpTo(target);
  return true;
}

/// Large-print card body for a dance-backed slot: header (title / authors /
/// interpreters / formation / level / meter and key / Barnes reference /
/// status) + section-grouped figures + calling notes.
///
/// Applies the composed large-print [textScale] to its subtree so it renders
/// the same whether shown by the single-dance or program Perform view.
class PerformCard extends StatelessWidget {
  const PerformCard({
    super.key,
    required this.dance,
    required this.renderer,
    required this.dialect,
    required this.textScale,
    this.callerNote,
    this.callerNoteDialect,
    this.autoSize = false,
    this.authorNames = const [],
    this.interpreterNames = const [],
    this.difficultyLevel,
    this.fitScaleCache,
    this.scrollController,
    this.showForm = false,
    this.scaleOverride,
    this.onScaleChanged,
    this.onShowWalkthrough,
    this.walkthroughOpen = false,
    this.edgeInset = 0,
  });

  final Dance dance;
  final FigureRenderer renderer;
  final Dialect dialect;
  final double textScale;
  final double? scaleOverride;
  final ValueChanged<PerformScale?>? onScaleChanged;

  /// Opens the walkthrough overlay: the same handler as the control band's
  /// Show walkthrough button, owned by the Perform screen. A prose-only dance
  /// whose figures are empty points at its walkthrough with a button that
  /// calls this; null leaves the pointer line without a button.
  final VoidCallback? onShowWalkthrough;

  /// Whether the walkthrough overlay is open. The pointer's button stays in the
  /// layout, disabled, so the card's height, and so its auto-fit, does not
  /// depend on the overlay.
  final bool walkthroughOpen;

  /// Width, in dp, of the edge hit zones the host lays over the card's left and
  /// right sides (program Perform: [kPerformEdgeZoneWidth]); 0 where there are
  /// none (single-dance Perform). The pointer's button is indented so neither
  /// end sits inside a zone, where a tap would change dance instead.
  final double edgeInset;

  /// Whether the card names the dance's form beside its formation, as a
  /// program that mixes forms names it on every row (ADR-006 S5).
  final bool showForm;

  /// Optional caller note belonging to a program slot. Single-dance Perform
  /// leaves this null, so dance calling notes remain a separate field.
  final String? callerNote;

  /// The dialect [callerNote] is rendered in, when it differs from [dialect]:
  /// the note belongs to the program slot, not the dance, so it keeps the
  /// reader's dialect when the dance's own requires larks and robins
  /// (`dialectForDance`). Null renders it in [dialect].
  final Dialect? callerNoteDialect;

  /// When `true`, ignore [textScale] and auto-scale so the full card fits the
  /// viewport (ROADMAP G.1), but never below the OS body text size: a card too
  /// long to fit at that size scrolls (see [performMinAutoScale]). When `false`, use [textScale]
  /// (the manual A-/A+ size, Phase 5.1).
  final bool autoSize;

  /// Resolved author display names, rendered under the title with the
  /// dance's composed year (see `authorsWithYearLabel`).
  final List<String> authorNames;

  /// Resolved names of the dance's interpreters, rendered on their own line
  /// under the authors with the interpreted year (see
  /// `interpretersWithYearLabel`).
  final List<String> interpreterNames;
  final DifficultyLevel? difficultyLevel;

  /// Parent-owned auto-fit scale cache (see [PerformFitScaleCache]). Passed by a
  /// view that navigates between slots of different card types so the fit does
  /// not flash on revisit; null for one-off uses.
  final PerformFitScaleCache? fitScaleCache;

  /// Controls the card's scroll view, in both the manual and the auto-size
  /// layouts, so a parent can scroll an overflowing card from the keyboard
  /// (PLAT-10). Null leaves the scroll view its own.
  final ScrollController? scrollController;

  /// The padded card content at [scale], composed on top of the system text
  /// scaling. Produced without its own scroll view so [_FitToHeight] can
  /// measure its natural height; the manual path wraps it in a scroll view.
  Widget _body(BuildContext context, double scale) {
    final mediaQuery = MediaQuery.of(context);
    final chrome = _chromeScale(scale);
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    // Display-time check only: the stored text is rendered as stored.
    final hasNotes = dance.callingNotes.trim().isNotEmpty;
    final figuresSource = dance.figuresSource;
    final hasWalkthrough = dance.walkthrough.trim().isNotEmpty;
    final emptyFigures =
        figuresSource is DecodedFigures && figuresSource.figures.isEmpty;
    // Prose-only: no figures, but notes or a walkthrough to teach from.
    final proseOnly = emptyFigures && (hasNotes || hasWalkthrough);
    List<Widget> notesSection() => <Widget>[
      _SectionTitle(AppLocalizations.of(context).performCallingNotes),
      SizedBox(height: AppSpacing.xs * chrome),
      Text(
        canonicalDiscouragedTerms
            ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
                dance.callingNotes,
                dialect,
              )
            : renderer.renderFreeText(dance.callingNotes, dialect),
        style: Theme.of(
          context,
        ).textTheme.headlineSmall?.merge(AppTypography.performBody),
      ),
    ];
    return _OsTextScale(
      scale: mediaQuery.textScaler.scale(1),
      child: MediaQuery(
        data: mediaQuery.copyWith(textScaler: _effectiveScaler(context, scale)),
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg * chrome),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                dance: dance,
                callerNote: callerNote,
                callerNoteDialect: callerNoteDialect ?? dialect,
                authorNames: authorNames,
                interpreterNames: interpreterNames,
                renderer: renderer,
                dialect: dialect,
                canonicalizeDiscouragedTerms: canonicalDiscouragedTerms,
                difficultyLevel: difficultyLevel,
                chromeScale: chrome,
                showForm: showForm,
              ),
              SizedBox(height: AppSpacing.lg * chrome),
              // Prose-only dance: the notes are the usable material, so they
              // take the figures' place and the placeholder follows quietly.
              // Unreadable figures keep their warning first (A03).
              if (proseOnly) ...[
                if (hasNotes) ...[
                  ...notesSection(),
                  SizedBox(height: AppSpacing.lg * chrome),
                ],
                _NoFiguresNote(
                  hasWalkthrough: hasWalkthrough,
                  onShowWalkthrough: onShowWalkthrough,
                  walkthroughOpen: walkthroughOpen,
                  // The card's own padding already clears part of the zone.
                  edgeIndent: math.max(0.0, edgeInset - AppSpacing.lg * chrome),
                ),
              ] else ...[
                BarTimingScope.forDance(
                  dance,
                  child: switch (dance.figuresSource) {
                    DecodedFigures(:final figures) => _Figures(
                      figures: NumberedPartHeadingsScope.figuresFor(
                        context,
                        figures,
                      ),
                      phraseStructure: dance.phraseStructure,
                      freeForm: dance.isFreeForm,
                      renderer: renderer,
                      dialect: dialect,
                      chromeScale: chrome,
                    ),
                    UnreadableFigures() => Text(
                      AppLocalizations.of(context).danceFiguresUnreadable,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.merge(AppTypography.performBody)
                          .copyWith(color: Theme.of(context).colorScheme.error),
                    ),
                  },
                ),
                if (hasNotes) ...[
                  SizedBox(height: AppSpacing.lg * chrome),
                  ...notesSection(),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    if (autoSize) {
      return _FitToHeight(
        // The floor is the figure rows' size: they are the choreography the
        // caller reads, drawn in [AppTypography.performBody]. The card's
        // smaller text is floored separately ([_atLeastOsBodySize]).
        minScale: _autoScaleFloor(context, AppTypography.performBody.fontSize),
        maxScale: kPerformMaxAutoScale,
        resetToken: Object.hash(
          dance,
          callerNote,
          callerNoteDialect,
          dialect,
          canonicalDiscouragedTerms,
          Object.hashAll(authorNames),
          Object.hashAll(interpreterNames),
          difficultyLevel,
          showForm,
          _fitEnvironment(context),
          renderer,
        ),
        builder: _body,
        scaleCache: fitScaleCache,
        scrollController: scrollController,
        scaleOverride: scaleOverride,
        onScaleChanged: onScaleChanged,
      );
    }
    return SingleChildScrollView(
      controller: scrollController,
      child: _body(context, textScale),
    );
  }
}

/// Large-print card body for a free-text-only program slot (a waltz,
/// announcement…): the slot text rendered big, with no figures. Mirrors
/// [PerformCard]'s scaler composition so text size behaves identically.
class PerformTextCard extends StatelessWidget {
  const PerformTextCard({
    super.key,
    required this.text,
    required this.textScale,
    required this.renderer,
    required this.dialect,
    this.canonicalizeDiscouragedTerms = false,
    this.autoSize = false,
    this.fitScaleCache,
    this.scrollController,
    this.scaleOverride,
    this.onScaleChanged,
  });

  final String text;
  final double textScale;
  final FigureRenderer renderer;
  final Dialect dialect;
  final bool canonicalizeDiscouragedTerms;
  final double? scaleOverride;
  final ValueChanged<PerformScale?>? onScaleChanged;

  /// See [PerformCard.autoSize].
  final bool autoSize;

  /// See [PerformCard.fitScaleCache].
  final PerformFitScaleCache? fitScaleCache;

  /// See [PerformCard.scrollController].
  final ScrollController? scrollController;

  Widget _body(BuildContext context, double scale) {
    final theme = Theme.of(context);
    final mediaQuery = MediaQuery.of(context);
    final displayText = canonicalizeDiscouragedTerms
        ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(text, dialect)
        : text;
    return MediaQuery(
      data: mediaQuery.copyWith(textScaler: _effectiveScaler(context, scale)),
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg * _chromeScale(scale)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              displayText,
              key: const ValueKey('perform-text'),
              style: theme.textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (autoSize) {
      return _FitToHeight(
        minScale: _autoScaleFloor(
          context,
          Theme.of(context).textTheme.displaySmall?.fontSize,
        ),
        maxScale: kPerformMaxAutoScale,
        resetToken: Object.hash(
          text,
          canonicalizeDiscouragedTerms,
          dialect,
          _fitEnvironment(context),
          renderer,
        ),
        builder: _body,
        scaleCache: fitScaleCache,
        scrollController: scrollController,
        scaleOverride: scaleOverride,
        onScaleChanged: onScaleChanged,
      );
    }
    return SingleChildScrollView(
      controller: scrollController,
      child: _body(context, textScale),
    );
  }
}

typedef PerformScale = ({double scale, double minimum});

/// Dance-local adjustments live only in the open route, never in settings or
/// the resume snapshot. Text-only slots use their slot identity instead.
class PerformSizeSession {
  final Map<Object, double> _overrides = {};
  Object? _identity;
  PerformScale? current;

  double? overrideFor(Object identity) => _overrides[identity];

  void select(Object identity) {
    if (_identity == identity) return;
    _identity = identity;
    current = null;
  }

  bool report(Object identity, PerformScale? value) {
    if (_identity != identity || current == value) return false;
    current = value;
    return true;
  }

  void adjust(int direction) {
    final value = current;
    if (value == null) return;
    final next = (value.scale + direction * kPerformScaleStep).clamp(
      value.minimum,
      double.infinity,
    );
    _overrides[_identity!] = next;
    current = (scale: next, minimum: value.minimum);
  }

  void fit() => _overrides.remove(_identity);

  /// Drops [identity]'s adjustment, so that card auto-fits again: [fit] for a
  /// card that may no longer be the one on screen.
  void fitFor(Object identity) => _overrides.remove(identity);
}

/// Draws [child], text set at [fontSize], at a Perform card's in-view [scale]
/// composed on the system text scale exactly as the card's own text is, and,
/// like the card's text, never below the OS-scaled body text however far an
/// auto-size fit shrinks (#3117 F7). The walkthrough overlay uses it so it
/// reads at the card's size without joining the card's fit (#370).
class PerformCardTextScale extends StatelessWidget {
  const PerformCardTextScale({
    super.key,
    required this.scale,
    required this.fontSize,
    required this.child,
  });

  final double scale;
  final double? fontSize;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    return _OsTextScale(
      scale: mediaQuery.textScaler.scale(1),
      child: MediaQuery(
        data: mediaQuery.copyWith(textScaler: _effectiveScaler(context, scale)),
        child: Builder(
          builder: (context) =>
              _atLeastOsBodySize(context, fontSize: fontSize, child: child),
        ),
      ),
    );
  }
}

/// Measures one offstage card at a time with the visible card's constraints.
/// (In program Perform, a resume notice above the card (#3084) makes the
/// visible card shorter than the prewarm's area until the caller moves on;
/// the fit cache then measures that card again, which costs time, not
/// correctness.)
/// The queue yields between rendered fit probes and is discarded on context
/// changes or route disposal; it never mounts an entire large program at once.
class PerformFitPrewarm extends StatefulWidget {
  const PerformFitPrewarm({
    super.key,
    required this.count,
    required this.revision,
    required this.builder,
  });

  final int count;
  final Object revision;
  final Widget Function(int index, ValueChanged<PerformScale> onReady) builder;

  @override
  State<PerformFitPrewarm> createState() => _PerformFitPrewarmState();
}

class _PerformFitPrewarmState extends State<PerformFitPrewarm> {
  Object? _context;
  int _index = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final revision = (
        widget.revision,
        constraints,
        MediaQuery.textScalerOf(context),
        _fitEnvironment(context),
      );
      if (_context != revision) {
        _context = revision;
        _index = 0;
      }
      if (_index >= widget.count) return const SizedBox.shrink();
      final index = _index;
      return Offstage(
        child: ExcludeFocus(
          child: KeyedSubtree(
            key: ValueKey((revision, index)),
            child: widget.builder(index, (_) {
              if (!mounted || _context != revision || _index != index) return;
              setState(() => _index++);
            }),
          ),
        ),
      );
    },
  );
}

/// A structural program break uses the manual Perform scale, even when
/// auto-size is enabled for dance and free-text cards.
class PerformBreakCard extends StatelessWidget {
  const PerformBreakCard({
    super.key,
    required this.textScale,
    this.scrollController,
  });

  final double textScale;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final scaler = _effectiveScaler(context, textScale);
    final label = AppLocalizations.of(context).programsBreakSlotLabel;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          controller: scrollController,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.free_breakfast_outlined,
                    size: scaler.scale((style?.fontSize ?? 16) * 2),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(label, textAlign: TextAlign.center, style: style),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small, viewport-aware cache of converged auto-fit scales, keyed by a
/// slot's `resetToken`. Used by [_FitToHeight].
///
/// This is owned by the *parent* that drives slot navigation (e.g. the program
/// Perform screen) and threaded down through [PerformCard] / [PerformTextCard]
/// into [_FitToHeight]. Keeping it *above* the dance-vs-free-text card-type
/// switch is essential: navigating dance → free-text → dance replaces that
/// differently typed subtree and disposes the [_FitToHeight] state, so a cache
/// living inside that state would be lost and the fit would restart at
/// `minScale` (the "grow-in" flash) on the return visit. A parent-owned cache
/// survives the switch, so revisiting a slot reuses its remembered scale.
///
/// A converged scale depends on the available height, which in turn depends on
/// both the viewport size *and* the system/accessibility text scale (the
/// in-view fit is composed on top of `MediaQuery.textScaler` via
/// [_effectiveScaler]). The cache is therefore only valid for one
/// (viewport, systemTextScale) context: every entry is dropped when either the
/// viewport size (orientation / window resize) or the OS text size changes, so
/// a stale converged scale can never survive an enlargement and overflow.
class PerformFitScaleCache {
  final Map<Object?, double> _scales = <Object?, double>{};
  Size? _viewport;
  double? _systemTextScale;

  void _syncContext(Size viewport, double systemTextScale) {
    if (_viewport != viewport || _systemTextScale != systemTextScale) {
      _scales.clear();
      _viewport = viewport;
      _systemTextScale = systemTextScale;
    }
  }

  /// The remembered scale for [token] in the given
  /// ([viewport], [systemTextScale]) context, or null if none is cached. A
  /// context that differs from the cached one first clears the cache (a stale
  /// fit no longer holds), then returns null.
  double? scaleFor(Object? token, Size viewport, double systemTextScale) {
    _syncContext(viewport, systemTextScale);
    return _scales[token];
  }

  /// Records the converged [scale] for [token] in the given
  /// ([viewport], [systemTextScale]) context.
  void remember(
    Object? token,
    Size viewport,
    double systemTextScale,
    double scale,
  ) {
    _syncContext(viewport, systemTextScale);
    _scales[token] = scale;
  }
}

/// Auto-scales [builder]'s content to the largest text scale in
/// `[minScale, maxScale]` whose full natural height fits the available viewport
/// without scrolling (ROADMAP G.1), or settles at `minScale` and scrolls when
/// nothing in that range fits.
///
/// Uses a [LayoutBuilder] for the viewport and a post-frame measurement of the
/// content's natural (unbounded) height via a [GlobalKey], binary-searching the
/// scale across frames until it converges on the largest fitting value. The
/// content stays wrapped in a [SingleChildScrollView] so that even when the
/// smallest scale still overflows (a very long dance on a tiny screen) the text
/// is scrollable rather than clipped — content is never hidden.
///
/// The first fit for a given [resetToken] measures across a few hidden frames,
/// then reveals only the settled size. The converged scale is cached per
/// [resetToken] (for the current viewport and system text scale) in a
/// [PerformFitScaleCache]. Prewarming and revisiting a token reuse its
/// remembered scale and skip the search. The cache is invalidated when the
/// viewport size or the OS/accessibility text scale changes, so an enlargement
/// re-measures rather than reusing a now-too-large scale. Pass [scaleCache] from
/// a parent that outlives the dance-vs-free-text card-type switch so the cache
/// survives it; when omitted an internal cache is used (fine for callers that
/// never swap card types, such as the single-dance view).
class _FitToHeight extends StatefulWidget {
  const _FitToHeight({
    required this.minScale,
    required this.maxScale,
    required this.resetToken,
    required this.builder,
    this.scaleCache,
    this.scrollController,
    this.scaleOverride,
    this.onScaleChanged,
  });

  final double minScale;
  final double maxScale;
  final Object? resetToken;
  final Widget Function(BuildContext context, double scale) builder;
  final double? scaleOverride;
  final ValueChanged<PerformScale?>? onScaleChanged;

  /// Parent-owned cache of converged scales that survives the dance-vs-free-text
  /// card-type switch. When null, an internal per-state cache is used instead.
  final PerformFitScaleCache? scaleCache;

  /// See [PerformCard.scrollController].
  final ScrollController? scrollController;

  @override
  State<_FitToHeight> createState() => _FitToHeightState();
}

class _FitToHeightState extends State<_FitToHeight> {
  static const double _scaleEpsilon = 0.02;
  static const double _heightEpsilon = 0.5;

  /// Multiplier used to grow the trial scale upward while it still fits (see
  /// [_measureAndStep]). Growing geometrically from [minScale] — rather than
  /// jumping straight to the midpoint of `[minScale, maxScale]` — keeps the
  /// search from briefly rendering a scale far larger than the one it will
  /// settle on, which on a narrow viewport would overflow the card's figure
  /// rows horizontally for a frame (issue #527). The converged result is
  /// identical either way.
  static const double _growthFactor = 1.5;

  final GlobalKey _contentKey = GlobalKey();

  /// Fallback cache used only when no parent-owned [_FitToHeight.scaleCache] is
  /// supplied. It is disposed with this state — so it cannot survive a card-type
  /// switch (exactly why the program view passes a parent-owned cache instead).
  final PerformFitScaleCache _ownCache = PerformFitScaleCache();

  PerformFitScaleCache get _cache => widget.scaleCache ?? _ownCache;

  late double _lo = widget.minScale;
  late double _hi = widget.maxScale;
  late double _scale = widget.minScale;

  /// Phase flag: while true the search grows [_scale] upward from [minScale]
  /// (each fitting probe records [_lo] and tries a [_growthFactor]× larger one);
  /// the first probe that overflows brackets the fit in `[_lo, _hi]` and flips
  /// this to false, after which a bisection converges within [_scaleEpsilon].
  bool _growing = true;

  Size? _lastViewport;
  double? _lastSystemTextScale;
  Object? _lastToken;
  bool _converged = false;

  /// Prepares the search for [token] in the ([viewport], [systemTextScale])
  /// context: if a converged scale for it is cached (same context), reuse it
  /// directly and skip the search — no flash — else restart the search from
  /// [minScale].
  void _beginToken(Object? token, Size viewport, double systemTextScale) {
    final cached = _cache.scaleFor(token, viewport, systemTextScale);
    if (cached != null) {
      _lo = cached;
      _hi = widget.maxScale;
      _scale = cached;
      _growing = false;
      _converged = true;
    } else {
      _resetSearch();
    }
  }

  void _resetSearch() {
    _lo = widget.minScale;
    _hi = widget.maxScale;
    _scale = widget.minScale;
    _growing = true;
    _converged = false;
  }

  /// Records the converged [value], caches it so a return visit skips the
  /// search, and repaints if the last trial differs meaningfully *or* this is
  /// the transition into convergence — the latter matters even when [value]
  /// equals the current [_scale] (e.g. settling exactly at `minScale` /
  /// `maxScale`): [build] gates visibility on `_converged`, so skipping
  /// `setState` here would leave that
  /// rebuild unscheduled and the content stuck invisible forever.
  void _settle(double value, Size viewport, double systemTextScale) {
    final settled = value.clamp(widget.minScale, widget.maxScale);
    final wasConverged = _converged;
    _converged = true;
    _cache.remember(widget.resetToken, viewport, systemTextScale, settled);
    if (!wasConverged || (settled - _scale).abs() > _scaleEpsilon / 2) {
      setState(() => _scale = settled);
    }
  }

  void _measureAndStep(Size viewport, double systemTextScale) {
    if (!mounted || _converged || widget.scaleOverride != null) return;
    final box = _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final contentHeight = box.size.height;

    final fits = contentHeight <= viewport.height + _heightEpsilon;

    if (_growing) {
      if (!fits) {
        if (_scale <= widget.minScale + _scaleEpsilon) {
          // Even the smallest scale overflows (a long dance on a short window):
          // settle at min and let the scroll view keep the content reachable
          // rather than clipping it — the "content is never hidden" invariant.
          _settle(widget.minScale, viewport, systemTextScale);
        } else {
          // This probe overshot: bracket the fit in [_lo, _scale] and bisect.
          _hi = _scale;
          _growing = false;
          setState(() => _scale = (_lo + _hi) / 2);
        }
        return;
      }
      // Current scale fits; remember it and try a moderately larger one.
      _lo = _scale;
      final next = (_scale * _growthFactor).clamp(
        widget.minScale,
        widget.maxScale,
      );
      if (_scale >= widget.maxScale - _scaleEpsilon ||
          next - _scale <= _scaleEpsilon) {
        // Fits even at (near) the ceiling — nothing larger to try.
        _settle(_lo, viewport, systemTextScale);
        return;
      }
      setState(() => _scale = next);
      return;
    }

    // Bisection phase, between a fitting [_lo] and an overflowing [_hi].
    if (fits) {
      _lo = _scale;
    } else {
      _hi = _scale;
    }
    if (_hi - _lo <= _scaleEpsilon) {
      _settle(_lo, viewport, systemTextScale);
      return;
    }
    setState(() => _scale = (_lo + _hi) / 2);
  }

  @override
  Widget build(BuildContext context) {
    // Reading the system text scale here registers this element as a
    // MediaQuery dependent, so an OS/accessibility text-size change rebuilds
    // us. Because the in-view fit is composed on top of this scale, a change
    // must invalidate the cached converged scale and re-measure — otherwise an
    // enlargement would keep a stale (too-large) scale and overflow.
    final systemTextScale = MediaQuery.textScalerOf(context).scale(1);
    // Measure real layout without exposing trial sizes, including to semantics.
    // Prewarmed cards skip this hidden search and appear at their final size.
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        if (_lastViewport != viewport ||
            _lastSystemTextScale != systemTextScale) {
          _lastViewport = viewport;
          _lastSystemTextScale = systemTextScale;
          _lastToken = widget.resetToken;
          _beginToken(widget.resetToken, viewport, systemTextScale);
        } else if (_lastToken != widget.resetToken) {
          _lastToken = widget.resetToken;
          _beginToken(widget.resetToken, viewport, systemTextScale);
        }
        if (viewport.height.isFinite) {
          final token = widget.resetToken;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted ||
                _lastViewport != viewport ||
                _lastSystemTextScale != systemTextScale ||
                widget.resetToken != token) {
              return;
            }
            _measureAndStep(viewport, systemTextScale);
            if (widget.scaleOverride != null || _converged) {
              widget.onScaleChanged?.call((
                scale: (widget.scaleOverride ?? _scale).clamp(
                  widget.minScale,
                  double.infinity,
                ),
                minimum: widget.minScale,
              ));
            } else {
              widget.onScaleChanged?.call(null);
            }
          });
        }
        return Opacity(
          opacity: widget.scaleOverride != null || _converged ? 1.0 : 0.0,
          alwaysIncludeSemantics: false,
          child: SingleChildScrollView(
            controller: widget.scrollController,
            child: KeyedSubtree(
              key: _contentKey,
              child: widget.builder(
                context,
                (widget.scaleOverride ?? _scale).clamp(
                  widget.minScale,
                  double.infinity,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The A-/A+ large-print size control, shared by both Perform views as AppBar
/// actions. Keeps identical keys/tooltips so behaviour and tests match.
class PerformSizeControls extends StatelessWidget {
  const PerformSizeControls({
    super.key,
    required this.canDecrease,
    required this.onDecrease,
    required this.onIncrease,
    this.canIncrease = true,
  });

  final bool canDecrease;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final bool canIncrease;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const ValueKey('decrease-text-size'),
          tooltip: l10n.performDecreaseTextSize,
          icon: const Icon(Icons.text_decrease),
          onPressed: canDecrease ? onDecrease : null,
        ),
        IconButton(
          key: const ValueKey('increase-text-size'),
          tooltip: l10n.performIncreaseTextSize,
          icon: const Icon(Icons.text_increase),
          onPressed: canIncrease ? onIncrease : null,
        ),
      ],
    );
  }
}

/// Wraps a Perform screen's [Scaffold] in the high-contrast dark-stage
/// [Theme] when [enabled], and renders under the app's ambient/inherited theme
/// otherwise. Shared by both Perform views so the single-dance and program
/// views theme identically (`docs/design/ux.md` §5: "7:1 contrast themes,
/// dark-stage default"). Reuses the existing [AppTheme.highContrast] — the
/// outline-driven, 7:1-targeted dark scheme co-owned with Perform mode — rather
/// than inventing a palette. Wrapping the whole Scaffold means the AppBar is
/// themed too.
class PerformStageTheme extends StatelessWidget {
  const PerformStageTheme({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Theme(data: AppTheme.highContrast, child: child);
  }
}

/// In-view toggle for auto-sizing the Perform card to fit the viewport
/// (ROADMAP G.1), shared by both Perform views as an AppBar action. Initialised
/// from the General setting (on by default). When on, the card auto-scales; the
/// A-/A+ controls remain available and, when used, hand control back to the
/// manual size. This toggle lets a caller flip auto-fit back on within a
/// session. Pairs an icon with a state-dependent tooltip (never color-only) and
/// exposes its on/off STATE to assistive tech via [Semantics.toggled], matching
/// [PerformStageToggle].
class PerformAutoSizeToggle extends StatelessWidget {
  const PerformAutoSizeToggle({
    super.key,
    required this.autoSizeOn,
    required this.onChanged,
  });

  final bool autoSizeOn;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tooltip = autoSizeOn
        ? l10n.performAutoSizeOnTooltip
        : l10n.performAutoSizeOffTooltip;
    return MergeSemantics(
      child: Semantics(
        toggled: autoSizeOn,
        child: IconButton(
          key: const ValueKey('perform-autosize-toggle'),
          tooltip: tooltip,
          isSelected: autoSizeOn,
          icon: const Icon(Icons.fit_screen_outlined),
          selectedIcon: const Icon(Icons.fit_screen),
          onPressed: () => onChanged(!autoSizeOn),
        ),
      ),
    );
  }
}

/// In-view toggle for the dark-stage high-contrast theme, shared by both
/// Perform views as an AppBar action. Defaults on (see the screens' initial
/// state). The control pairs an icon with a state-dependent tooltip (never
/// color-only) and exposes its on/off STATE to assistive tech via
/// [Semantics.toggled], so a caller always knows whether stage mode is active.
class PerformStageToggle extends StatelessWidget {
  const PerformStageToggle({
    super.key,
    required this.stageOn,
    required this.onChanged,
  });

  final bool stageOn;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tooltip = stageOn
        ? l10n.performStageThemeOnTooltip
        : l10n.performStageThemeOffTooltip;
    // MergeSemantics + Semantics(toggled:) fold the on/off STATE into the
    // IconButton's own node, so AT announces one control that carries the
    // button role, name (tooltip), tap action, and current toggle state —
    // rather than a static label with no sense of whether stage mode is on.
    return MergeSemantics(
      child: Semantics(
        toggled: stageOn,
        child: IconButton(
          key: const ValueKey('perform-stage-toggle'),
          tooltip: tooltip,
          isSelected: stageOn,
          icon: const Icon(Icons.dark_mode_outlined),
          selectedIcon: const Icon(Icons.dark_mode),
          onPressed: () => onChanged(!stageOn),
        ),
      ),
    );
  }
}

/// One secondary Perform AppBar action, rendered as an item inside
/// [PerformOverflowMenu] when the AppBar collapses on narrow widths (issue
/// #433). [toggledOn] being non-null marks a toggle, rendered as a
/// [CheckedPopupMenuItem] so assistive tech announces its on/off state; the
/// [icon] is used as the leading glyph for plain (non-toggle) actions.
@immutable
class PerformMenuAction {
  const PerformMenuAction({
    required this.menuKey,
    required this.icon,
    required this.label,
    required this.onSelected,
    this.enabled = true,
    this.toggledOn,
  });

  final Key menuKey;
  final IconData icon;
  final String label;
  final VoidCallback onSelected;
  final bool enabled;
  final bool? toggledOn;
}

/// The "More actions" overflow control for the Perform AppBar (issue #433).
/// Collapses [actions] (the secondary controls) into a single
/// [PopupMenuButton] on narrow phone widths so the toolbar can't overflow,
/// while the primary stage-mode toggle stays inline. Carries a 'More actions'
/// tooltip/semantics label, and each item keeps a clear text label.
class PerformOverflowMenu extends StatelessWidget {
  const PerformOverflowMenu({super.key, required this.actions});

  final List<PerformMenuAction> actions;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      style: menuButtonStyle(context),
      key: const ValueKey('perform-overflow-menu'),
      icon: const Icon(Icons.more_vert),
      tooltip: AppLocalizations.of(context).performMoreActions,
      // onSelected fires after the menu has closed, so actions that open a
      // sheet (e.g. adjust/jump/tap-tempo) don't fight the menu's own pop.
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        for (final action in actions)
          if (action.toggledOn != null)
            CheckedPopupMenuItem<VoidCallback>(
              key: action.menuKey,
              value: action.onSelected,
              checked: action.toggledOn!,
              enabled: action.enabled,
              child: Text(action.label),
            )
          else
            PopupMenuItem<VoidCallback>(
              key: action.menuKey,
              value: action.onSelected,
              enabled: action.enabled,
              child: Row(
                children: [
                  Icon(action.icon),
                  const SizedBox(width: 12),
                  // Flexible so a long label wraps within the popup's width
                  // instead of RenderFlex-overflowing the menu item.
                  Flexible(child: Text(action.label)),
                ],
              ),
            ),
      ],
    );
  }
}

/// Builds a Perform AppBar's trailing [AppBar.actions] with responsive overflow
/// (issue #433). When [wide] (the caller measures the available width against
/// [AppBreakpoints.compact] with a [LayoutBuilder]) every action renders
/// inline in its original order ([leadingPrimary], then [secondaryInline], then
/// [trailingPrimary]) — the full tablet/large-window toolbar. Otherwise only
/// [leadingPrimary] and [trailingPrimary] (the stage-mode toggle, which must
/// stay reachable mid-gig) stay inline and the [secondaryInline] controls
/// collapse into a single [PerformOverflowMenu] built from [overflowActions],
/// so a 360–430px phone can't overflow. The full inline set needs about 544px
/// (leading + 10 icon buttons), so it always fits from the compact width up.
List<Widget> buildPerformAppBarActions({
  required bool wide,
  required Widget leadingPrimary,
  required List<Widget> secondaryInline,
  required List<PerformMenuAction> overflowActions,
  required Widget trailingPrimary,
}) {
  return [
    leadingPrimary,
    if (wide) ...secondaryInline else trailingPrimary,
    if (wide)
      trailingPrimary
    else
      PerformOverflowMenu(actions: overflowActions),
    const SizedBox(width: 8),
  ];
}

class _Header extends StatelessWidget {
  const _Header({
    required this.dance,
    this.callerNote,
    required this.callerNoteDialect,
    required this.authorNames,
    required this.interpreterNames,
    this.difficultyLevel,
    required this.renderer,
    required this.dialect,
    required this.canonicalizeDiscouragedTerms,
    this.chromeScale = 1.0,
    this.showForm = false,
  });

  /// See [PerformCard.showForm].
  final bool showForm;

  final Dance dance;
  final String? callerNote;
  final Dialect callerNoteDialect;
  final List<String> authorNames;
  final List<String> interpreterNames;
  final FigureRenderer renderer;
  final Dialect dialect;
  final bool canonicalizeDiscouragedTerms;
  final DifficultyLevel? difficultyLevel;

  /// See [_chromeScale] — shrinks this header's fixed vertical spacing together
  /// with the text when the auto-size fit scales below 1.0.
  final double chromeScale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final level =
        difficultyLevel ?? DifficultyLevel.knownForId(dance.difficultyLevelId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (callerNote != null && callerNote!.trim().isNotEmpty) ...[
          Text(
            '${l10n.performSlotCallerNote}: ${canonicalizeDiscouragedTerms ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(callerNote!.trim(), callerNoteDialect) : callerNote!.trim()}',
            key: const ValueKey('perform-slot-caller-note'),
            style: theme.textTheme.headlineSmall?.merge(
              AppTypography.performBody,
            ),
          ),
          SizedBox(height: AppSpacing.xs * chromeScale),
        ],
        Text(
          dance.title,
          key: const ValueKey('perform-title'),
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (authorsWithYearLabel(l10n, authorNames, dance.composedOn)
            case final authors?) ...[
          SizedBox(height: AppSpacing.xs * chromeScale),
          Text(
            authors,
            key: const ValueKey('perform-authors'),
            style: theme.textTheme.headlineSmall?.merge(
              AppTypography.performBody,
            ),
          ),
        ],
        if (interpretersWithYearLabel(
              l10n,
              interpreterNames,
              dance.interpretedOn,
            )
            case final interpreters?) ...[
          SizedBox(height: AppSpacing.xs * chromeScale),
          Text(
            interpreters,
            key: const ValueKey('perform-interpreters'),
            style: theme.textTheme.headlineSmall?.merge(
              AppTypography.performBody,
            ),
          ),
        ],
        SizedBox(height: AppSpacing.sm * chromeScale),
        _MetaRow(
          icon: formationIcon,
          text: [
            if (showForm) danceFormLabel(l10n, dance.form),
            formationDisplayLabel(
              l10n,
              dance.shownFormation,
              renderer,
              dialect,
              canonicalizeDiscouragedTerms: canonicalizeDiscouragedTerms,
            ),
          ].join(' · '),
          // Per-formation label colour (issue #367): highlight only when the
          // user overrode this shape (override-only).
          highlightColor: FormationColorsScope.of(
            context,
          )?.overrideFor(dance.formation.shape),
        ),
        if (level != null) ...[
          SizedBox(height: AppSpacing.xs * chromeScale),
          _MetaRow(
            icon: Icons.signal_cellular_alt_outlined,
            text: danceLevelLabel(l10n, level),
          ),
        ],
        if (tuneDetailsLabel(
              l10n,
              dance,
              render: (value) => canonicalizeDiscouragedTerms
                  ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(
                      value,
                      dialect,
                    )
                  : renderer.renderFreeText(value, dialect),
            )
            case final tuneDetails?) ...[
          SizedBox(height: AppSpacing.xs * chromeScale),
          _MetaRow(
            key: const ValueKey('perform-tune-details'),
            icon: tuneDetailsIcon,
            text: tuneDetails,
          ),
        ],
        if (dance.barnesReference.trim() case final barnes
            when barnes.isNotEmpty) ...[
          SizedBox(height: AppSpacing.xs * chromeScale),
          _MetaRow(
            key: const ValueKey('perform-barnes-reference'),
            icon: barnesReferenceIcon,
            // As typed, as the title is (the maintainer, decision sheet
            // question 18): see the dance page's Barnes books section.
            text: l10n.danceBarnesValue(barnes),
          ),
        ],
        if (dance.status != DanceStatus.active) ...[
          SizedBox(height: AppSpacing.md * chromeScale),
          _atLeastOsBodySize(
            context,
            fontSize: theme.textTheme.titleLarge?.fontSize,
            child: _StatusBanner(status: dance.status),
          ),
        ],
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    super.key,
    required this.icon,
    required this.text,
    this.highlightColor,
  });

  final IconData icon;
  final String text;

  /// When non-null, the [text] is wrapped in a [FormationColorBadge] of this
  /// colour (issue #367) with an auto-contrast foreground; otherwise it renders
  /// as plain meta text.
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.headlineSmall?.merge(
      AppTypography.performBody,
    );
    final iconSize =
        (style?.fontSize ?? 24) * MediaQuery.textScalerOf(context).scale(1);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: iconSize.clamp(24.0, 96.0)),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: highlightColor == null
              ? Text(text, style: style)
              : Align(
                  alignment: Alignment.centerLeft,
                  child: FormationColorBadge(
                    color: highlightColor!,
                    // Force the label onto the badge's contrast-safe
                    // foreground: the themed `style` carries a colour that
                    // would otherwise merge OVER the badge's DefaultTextStyle
                    // and defeat the auto-contrast (issue #367, ruling 1).
                    child: Text(
                      text,
                      style: (style ?? const TextStyle()).copyWith(
                        color: readableForegroundOn(highlightColor!),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// "No figures yet." for a dance with notes or a walkthrough but no figures:
/// quieter than the empty-figures line a dance with nothing gets, so missing
/// structured cues stay visible without competing with the notes. When the
/// dance has a walkthrough the line says so and a button opens it.
class _NoFiguresNote extends StatelessWidget {
  const _NoFiguresNote({
    required this.hasWalkthrough,
    required this.onShowWalkthrough,
    required this.walkthroughOpen,
    required this.edgeIndent,
  });

  final bool hasWalkthrough;
  final VoidCallback? onShowWalkthrough;
  final bool walkthroughOpen;

  /// Extra space, each side, that keeps the button out of the host's edge zones.
  final double edgeIndent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final style = theme.textTheme.headlineSmall
        ?.merge(AppTypography.performBody)
        .copyWith(fontSize: 18, color: theme.colorScheme.onSurfaceVariant);
    // Smaller than the figure lines the fit floor is derived from, so each is
    // raised to the OS body size like the card's other small lines.
    final line = _atLeastOsBodySize(
      context,
      fontSize: style?.fontSize,
      child: Text(
        hasWalkthrough
            ? l10n.performNoFiguresWalkthrough
            : l10n.performNoFigures,
        style: style,
      ),
    );
    final onShow = onShowWalkthrough;
    if (!hasWalkthrough || onShow == null) return line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line,
        const SizedBox(height: AppSpacing.xs),
        // The control band's own handler, so this opens the one overlay.
        Padding(
          padding: EdgeInsets.symmetric(horizontal: edgeIndent),
          child: TextButton.icon(
            key: const ValueKey('perform-card-show-walkthrough'),
            onPressed: walkthroughOpen ? null : onShow,
            icon: const Icon(Icons.menu_book_outlined),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            label: _atLeastOsBodySize(
              context,
              fontSize: 18,
              child: _WholeWordsLabel(
                l10n.performShowWalkthrough,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

final RegExp _wrapsBetweenLetters = RegExp(
  r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]',
);

/// A button label that wraps only between words (#3165).
///
/// The label's width is fixed by the button's indent from the edge zones, but
/// its text scale is the system scale composed with the card's fit scale, so a
/// single word can outgrow the width and the painter then breaks it mid-word.
/// This lowers the text scale just far enough for the longest word to fit, and
/// never below the OS body size ([_OsTextScale] times the theme's body size):
/// a word that still does not fit at that floor wraps as it would have.
///
/// It reads the width it is given through a [LayoutBuilder], so a parent that
/// asks the button for its intrinsic size (an IntrinsicWidth ancestor, a dry layout)
/// would throw; none of the card's ancestors does.
class _WholeWordsLabel extends StatelessWidget {
  const _WholeWordsLabel(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final resolved = DefaultTextStyle.of(context).style.merge(style);
    final locale = Localizations.maybeLocaleOf(context);
    final direction = Directionality.of(context);
    final osScale = _OsTextScale.maybeOf(context);
    final body = Theme.of(context).textTheme.bodyLarge?.fontSize ?? 16;
    final fontSize = style.fontSize;
    return LayoutBuilder(
      builder: (context, constraints) {
        var textScaler = scaler;
        if (fontSize != null &&
            fontSize > 0 &&
            osScale != null &&
            constraints.maxWidth.isFinite) {
          double longestWord(TextScaler s) {
            var widest = 0.0;
            for (final word in text.split(RegExp(r'\s+'))) {
              // A script that may wrap between letters has no whole word to
              // protect.
              if (word.isEmpty || _wrapsBetweenLetters.hasMatch(word)) continue;
              final painter = TextPainter(
                text: TextSpan(text: word, style: resolved),
                textDirection: direction,
                locale: locale,
                textScaler: s,
              )..layout();
              widest = math.max(widest, painter.width);
              painter.dispose();
            }
            return widest;
          }

          final wanted = scaler.scale(fontSize);
          final floor = math.min(osScale * body, wanted);
          final widest = longestWord(scaler);
          if (widest > constraints.maxWidth && wanted > floor) {
            // Width grows with size, so scale down in proportion, with a
            // little room for the rounding of glyph advances.
            final target = math.max(
              floor,
              wanted * constraints.maxWidth / widest * 0.99,
            );
            textScaler = TextScaler.linear(target / fontSize);
          }
        }
        return Text(text, style: style, textScaler: textScaler);
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      child: Text(
        text,
        style: theme.textTheme.headlineMedium
            ?.merge(AppTypography.performSectionHeader)
            .copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
      ),
    );
  }
}

/// Large-print, section-grouped figure list. Section derivation, beats and the
/// progression marker come from the core [deriveSections]; each figure's text
/// comes from [FigureRenderer.render] under the active [dialect], mirroring the
/// correctness path of the read-only detail table. A heading, a comment or a
/// diagram (ADR-014) is a line of its own ([FigureLineView]), and a figure left
/// out of the count has [NotCountedMark] under its words.
class _Figures extends StatelessWidget {
  const _Figures({
    required this.figures,
    required this.phraseStructure,
    required this.renderer,
    required this.dialect,
    this.chromeScale = 1.0,
    this.freeForm = false,
  });

  final List<Figure> figures;
  final PhraseStructure phraseStructure;

  /// Whether the dance is free form ([Dance.isFreeForm]): its figures have no
  /// phrase headings.
  final bool freeForm;
  final FigureRenderer renderer;
  final Dialect dialect;

  /// See [_chromeScale] — shrinks the fixed spacing between figure sections and
  /// rows together with the text when the auto-size fit scales below 1.0.
  final double chromeScale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (figures.isEmpty) {
      return Text(
        AppLocalizations.of(context).performNoFigures,
        style: theme.textTheme.headlineSmall?.merge(AppTypography.performBody),
      );
    }

    final sectioned = deriveSections(
      figures,
      phraseStructure,
      freeForm: freeForm,
    );
    final decimals = DecimalTurnsScope.of(context);
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    String substitute(String text) => canonicalDiscouragedTerms
        ? renderer.renderFreeTextWithCanonicalDiscouragedTerms(text, dialect)
        : renderer.renderFreeText(text, dialect);
    final children = <Widget>[];
    final lineStyles = _lineStyles(theme);
    final headings = phraseHeadings(sectioned);
    for (final (i, sf) in sectioned.indexed) {
      if (headings[i] case final label?) {
        final afterHeading =
            i > 0 && sectioned[i - 1].figure.lineKind == FigureLineKind.heading;
        children.add(
          Padding(
            padding: EdgeInsets.only(
              top: i == 0
                  ? 0
                  : (afterHeading ? AppSpacing.xs : AppSpacing.lg) *
                        chromeScale,
              bottom: AppSpacing.xs * chromeScale,
            ),
            child: Semantics(
              header: true,
              child: Text(
                label,
                style: theme.textTheme.headlineMedium
                    ?.merge(AppTypography.performSectionHeader)
                    .copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
              ),
            ),
          ),
        );
      }
      if (sf.figure.lineKind != null) {
        children.add(
          FigureLineView(
            line: sf.figure,
            substitute: substitute,
            styles: lineStyles,
            verticalPadding: AppSpacing.xs * chromeScale,
            headingSpace: i == 0 ? 0 : AppSpacing.lg * chromeScale,
            minPictureSize: _osBodySize(context),
            scaleText: (style, child) => _atLeastOsBodySize(
              context,
              fontSize: style?.fontSize,
              child: child,
            ),
          ),
        );
        continue;
      }
      // Custom-figure text is user-authored, so it may carry inline emphasis
      // markup. Parse the RAW text into styled spans and dialect-substitute
      // each span individually — stripping the delimiters BEFORE substitution
      // so markup can never interfere with role-term word boundaries (the
      // substitutor treats `_` as a word character). Non-custom lines are
      // canonical/derived and are rendered verbatim, never emphasis-parsed.
      List<EmphasisSpan>? mainSpans;
      if (sf.figure.isCustom) {
        final raw = (sf.figure.params['text'] as String?) ?? '';
        if (raw.isNotEmpty) {
          mainSpans = substitutedEmphasisSpans(raw, substitute);
        }
      }
      // Figure notes may also carry inline emphasis markup, so apply the same
      // parse-then-substitute-per-span treatment as [mainSpans] above (issue
      // #619): substituting the whole raw note in one pass would leave a role
      // token immediately touching a `_`/`*` delimiter unsubstituted, since the
      // delimiter-stripping happens downstream in [_FigureRow].
      List<EmphasisSpan>? noteSpans;
      final rawNote = sf.figure.note?.trim();
      if (rawNote != null && rawNote.isNotEmpty) {
        noteSpans = substitutedEmphasisSpans(rawNote, substitute);
      }
      children.add(
        FigureStartScope(
          startBeat: sf.startBeat,
          child: _FigureRow(
            text: canonicalDiscouragedTerms
                ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
                    sf.figure,
                    dialect,
                    decimals: decimals,
                  )
                : renderer.renderSummary(
                    sf.figure,
                    dialect,
                    decimals: decimals,
                  ),
            mainSpans: mainSpans,
            verboseText: canonicalDiscouragedTerms
                ? renderer.renderSummaryWithCanonicalDiscouragedTerms(
                    sf.figure,
                    dialect,
                    verbose: true,
                  )
                : renderer.renderSummary(sf.figure, dialect, verbose: true),
            beats: sf.figure.beats,
            uncounted: sf.figure.isUncounted,
            progression: sf.figure.progression,
            noteSpans: noteSpans,
            isImportGap:
                sf.figure.isCustom &&
                sf.figure.customOrigin == CustomOrigin.importGap,
            chromeScale: chromeScale,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

/// How Perform draws a line that isn't a step: a part's heading larger than a
/// phrase's label and in the colour of the text, a comment in the steps' size
/// and in italics.
FigureLineStyles _lineStyles(ThemeData theme) {
  final body = theme.textTheme.headlineSmall?.merge(AppTypography.performBody);
  final small = theme.textTheme.titleMedium?.copyWith(
    color: theme.colorScheme.onSurfaceVariant,
  );
  return (
    heading: theme.textTheme.headlineLarge
        ?.merge(AppTypography.performSectionHeader)
        .copyWith(
          fontSize: theme.textTheme.headlineLarge?.fontSize,
          fontWeight: FontWeight.bold,
        ),
    comment: body?.copyWith(fontStyle: FontStyle.italic),
    caption: small,
    picture: body,
    note: small?.copyWith(fontStyle: FontStyle.italic),
  );
}

/// The app's OS-scaled body text size, which no text of the card is drawn
/// smaller than ([_atLeastOsBodySize]), or null outside a card.
double? _osBodySize(BuildContext context) {
  final osScale = _OsTextScale.maybeOf(context);
  if (osScale == null) return null;
  return osScale * (Theme.of(context).textTheme.bodyLarge?.fontSize ?? 16);
}

/// Upper bound on the text scale of a figure row's beats label (UX4-2).
///
/// Maintainer decision D-7 = (a): cap the label's scale (rather than stack it
/// under the figure on narrow screens), at about 1.3×, keeping the beats column
/// aligned. The cap applies to the card's composed scale (system text times the
/// large-print A−/A+ size), which is the point: that composed scale is what
/// narrows the figure column. The column leads the figure since #2231, and is
/// measured at the same capped scale ([FigureCountCell]). Stacking the label
/// instead would mean replacing it in [_FigureRow]'s `Row`, and this constant
/// would go away with it.
const double kBeatsLabelMaxTextScale = 1.3;

class _FigureRow extends StatelessWidget {
  const _FigureRow({
    required this.text,
    required this.mainSpans,
    required this.verboseText,
    required this.beats,
    required this.uncounted,
    required this.progression,
    required this.noteSpans,
    required this.isImportGap,
    this.chromeScale = 1.0,
  });

  /// Terse, dialect-applied text shown on screen (non-custom figures).
  final String text;

  /// Pre-parsed, dialect-substituted emphasis spans for the main line of a
  /// user-authored custom figure, or null for canonical (non-custom) lines.
  final List<EmphasisSpan>? mainSpans;

  /// Verbose, spoken-friendly rendering announced to assistive tech in place of
  /// the terse [text] (figure-taxonomy.md §5.4 / accessibility baseline).
  final String verboseText;
  final int beats;

  /// Whether the figure is left out of the dance's count ([StepMarks]).
  final bool uncounted;
  final bool progression;

  /// Pre-parsed, dialect-substituted emphasis spans for the figure note, or
  /// null/empty when the figure has no note (issue #619).
  final List<EmphasisSpan>? noteSpans;

  /// Whether this is a parser-gap custom figure ([CustomOrigin.importGap]),
  /// which gets a badge + subtle row shading.
  final bool isImportGap;

  /// See [_chromeScale] — shrinks this row's fixed vertical padding together with
  /// the text when the auto-size fit scales below 1.0. This per-row padding
  /// accumulates across every figure, so scaling it is what lets a tall dance's
  /// section list collapse enough to fit a short viewport (issue #527).
  final double chromeScale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // In the format chosen for the dance's form (#2231); in bars for an
    // English dance by default (ADR-006 §5.5).
    final countLabel = figureCountLabel(context, beats);
    // Emphasis is a purely visual cue: announce the underlying words with the
    // markup delimiters stripped so a screen reader never voices stray `*`/`_`.
    // For a custom line, use the already delimiter-stripped + dialect-
    // substituted [mainSpans] so the label matches the on-screen words (the
    // verbose rendering can leave role tokens unsubstituted when an underscore
    // sits against them); otherwise strip the canonical verbose text. [noteText]
    // is built the same way from the pre-parsed [noteSpans], so it is already
    // delimiter-stripped and dialect-substituted — no further stripping needed.
    final noteText = noteSpans?.map((s) => s.text).join() ?? '';
    final mainSemantics = mainSpans != null
        ? mainSpans!.map((s) => s.text).join()
        : stripInlineEmphasis(verboseText);
    // Modelled as ONE ICU message (never fragment concatenation) so translators
    // control ordering. The localized import-gap explanation flows through a
    // placeholder so the whole semantics phrase stays a single ICU message.
    final semanticsLabel = l10n.performFigureSemantic(
      mainSemantics,
      isImportGap ? 'yes' : 'no',
      isImportGap ? l10n.importGapMessage : '',
      progression ? 'yes' : 'no',
      // In the unit shown, in words: in bars for an English dance
      // (pre-release audit A2-04), "8 beats" for "(8)" (#2231).
      figureCountSemantics(context, beats, uncounted: uncounted),
      noteText.isNotEmpty ? 'yes' : 'no',
      noteText,
    );
    final capitalize = CapitalizeFiguresScope.of(context);
    final textStyle = theme.textTheme.headlineSmall?.merge(
      AppTypography.performBody,
    );
    final markStyle = theme.textTheme.titleMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final noteStyle = markStyle?.copyWith(fontStyle: FontStyle.italic);
    final beatsStyle = theme.textTheme.titleMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: Container(
        color: isImportGap
            ? theme.colorScheme.tertiaryContainer.withValues(alpha: 0.35)
            : null,
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xs * chromeScale),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 32,
              child: progression
                  ? Tooltip(
                      message: l10n.performProgression,
                      child: Icon(
                        progressionIcon,
                        size: MediaQuery.textScalerOf(
                          context,
                        ).scale(textStyle?.fontSize ?? 24).clamp(20.0, 32.0),
                        color: theme.colorScheme.primary,
                      ),
                    )
                  : null,
            ),
            // The count leads the words, on the baseline of their first line,
            // so it stays beside them however wide the card is (#2231). Its
            // column is the same on every row, so it costs the figure text the
            // same width on every line: capped so the figure keeps its width at
            // large print sizes (UX4-2), and floored at the OS body size under
            // that cap when auto-size shrinks the card.
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  _atLeastOsBodySize(
                    context,
                    fontSize: beatsStyle?.fontSize,
                    maxScaleFactor: kBeatsLabelMaxTextScale,
                    child: FigureCountCell(
                      label: countLabel,
                      style: beatsStyle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (mainSpans != null)
                          Text.rich(
                            emphasisTextSpan(
                              capitalizedEmphasisLead(mainSpans!, capitalize),
                            ),
                            style: textStyle,
                          )
                        else
                          Text(
                            capitalizeFirstLetter(text, capitalize: capitalize),
                            style: textStyle,
                          ),
                        if (uncounted)
                          _atLeastOsBodySize(
                            context,
                            fontSize: markStyle?.fontSize,
                            child: NotCountedMark(style: markStyle),
                          ),
                        if (noteText.isNotEmpty)
                          _atLeastOsBodySize(
                            context,
                            fontSize: noteStyle?.fontSize,
                            child: Text.rich(
                              emphasisTextSpan(noteSpans!),
                              style: noteStyle,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (isImportGap) ...[
              const SizedBox(width: AppSpacing.md),
              const ImportGapBadge(),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final DanceStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    // The same glyph and §2 status token as the Collection list's chip, so a
    // status reads identically wherever it appears.
    final (:icon, :label) = danceStatusPresentation(status, l10n);
    final color = danceStatusColor(status, theme);
    final style = theme.textTheme.titleLarge?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final iconSize =
        (style?.fontSize ?? 22) * MediaQuery.textScalerOf(context).scale(1);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppThemeExtension.statusTintAlpha),
        borderRadius: AppShapes.borderRadiusSmall,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: iconSize.clamp(22.0, 72.0),
            color: AppThemeExtension.statusIconColor(color, theme.colorScheme),
          ),
          const SizedBox(width: AppSpacing.sm),
          // Flexible: at large Perform text sizes the label is wider than a
          // phone, and must wrap rather than overflow the row.
          Flexible(child: Text(label, style: style)),
        ],
      ),
    );
  }
}
