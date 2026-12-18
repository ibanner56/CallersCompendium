import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../data/canonical_discouraged_terms_scope.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'perform_card.dart' show PerformCardTextScale;

/// A toggleable, self-scrolling overlay panel that shows a dance's free-form
/// [Dance.walkthrough] on demand in Perform mode (issue #370).
///
/// Deliberately kept **separate from the auto-size performance card**: it is a
/// sibling overlay (rendered in a [Stack] above the card), never routed through
/// [PerformCard]'s `_FitToHeight` measurement, so surfacing the walkthrough can
/// never shrink or compete with the A1/B1 notation. It owns its own scroll view
/// and is height-capped to the lower portion of the viewport so the notation
/// stays visible behind it.
///
/// Its text is nonetheless drawn at the card's current size ([textScale]), so
/// A−/A+ size both together (#3117 F7); only that number is shared, never the
/// card's fit measurement.
///
/// The walkthrough is dialect-aware free text rendered through
/// [FigureRenderer.renderFreeText] — the same escaping/rendering path as calling
/// notes — so there is no rich-markup / injection surface.
class PerformWalkthroughOverlay extends StatelessWidget {
  const PerformWalkthroughOverlay({
    super.key,
    required this.walkthrough,
    required this.renderer,
    required this.dialect,
    required this.onClose,
    required this.textScale,
    this.scrollController,
    this.aboveBarrier = const [],
  });

  /// The dance's raw walkthrough text (may be empty — an empty state is shown).
  final String walkthrough;
  final FigureRenderer renderer;
  final Dialect dialect;

  /// Invoked when the caller dismisses the overlay (close button / scrim tap).
  final VoidCallback onClose;

  /// The card's in-view text scale: the fitted size while the card auto-sizes,
  /// otherwise the A−/A+ size. The body is drawn at it, composed on the system
  /// text scale as the card's own text is (#3117 F7).
  final double textScale;

  /// Widgets laid between the dismissing barrier and the panel, in the
  /// overlay's coordinates: program Perform's edge zones, so a tap on an edge
  /// still changes slot (closing the walkthrough) instead of only closing it,
  /// while a tap on the panel itself never does (#3117 F6).
  final List<Widget> aboveBarrier;

  /// Drives the body's scroll view, so a host that keeps keyboard focus
  /// outside the overlay (the program screen's slot-navigation shortcuts) can
  /// scroll the walkthrough with the arrow and page keys instead of letting
  /// them fall through to the default scroll action, which cannot choose
  /// between this scroll view and the card's.
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final canonicalDiscouragedTerms = CanonicalDiscouragedTermsScope.of(
      context,
    );
    final text = walkthrough.trim();

    return Stack(
      children: [
        // A transparent, tap-absorbing barrier so pointer events can't reach the
        // notation behind the panel while it is open (it behaves like a
        // modal), and an outside tap dismisses it. Kept transparent so the
        // notation stays fully visible behind the panel — the overlay must
        // never obscure or shrink it (#370). Only [aboveBarrier] (the edge
        // zones) sits over it.
        Positioned.fill(
          child: ModalBarrier(
            color: Colors.transparent,
            dismissible: true,
            onDismiss: onClose,
          ),
        ),
        ...aboveBarrier,
        Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            // Cap to the lower ~55% of the viewport so the notation behind stays
            // visible; the body scrolls within this bound for long walkthroughs.
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.55,
            ),
            child: Material(
              key: const ValueKey('perform-walkthrough-overlay'),
              elevation: 8,
              color: theme.colorScheme.surface,
              surfaceTintColor: theme.colorScheme.surfaceTint,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppSpacing.md),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.sm,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.performWalkthrough,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('perform-walkthrough-close'),
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).closeButtonTooltip,
                            icon: const Icon(Icons.close),
                            onPressed: onClose,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Flexible(
                        child: SingleChildScrollView(
                          controller: scrollController,
                          child: PerformCardTextScale(
                            scale: textScale,
                            fontSize: AppTypography.performBody.fontSize,
                            child: Text(
                              text.isEmpty
                                  ? l10n.performWalkthroughEmpty
                                  : canonicalDiscouragedTerms
                                  ? renderer
                                        .renderFreeTextWithCanonicalDiscouragedTerms(
                                          text,
                                          dialect,
                                        )
                                  : renderer.renderFreeText(text, dialect),
                              style: theme.textTheme.titleMedium?.merge(
                                AppTypography.performBody,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
