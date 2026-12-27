import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;

import '../../../l10n/app_localizations.dart';
import '../../data/reduce_motion_scope.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_spacing.dart';
import 'user_guide_docs.dart';
import '../../theme/app_shapes.dart';

/// Renders a single bundled user-guide document as Markdown.
///
/// Headings, lists, tables, and fenced code come from
/// `flutter_markdown_plus` (GitHub-flavored). Three seams are wired for the
/// offline, in-app experience:
///
///  * **Links** are handed to [onTapLink] verbatim; the panel
///    ([user_guide_screen.dart]) classifies them via `UserGuideDocs` and either
///    navigates within the panel, opens a browser, or reports a not-yet-written
///    guide.
///  * **Anchors** resolve: every heading is tagged with the slug GitHub would
///    give it, so a link ending in `#some-heading` scrolls this view to that
///    heading — whether the link points at another guide or at a section of the
///    guide already open. Without this, an "on this page" link would work on
///    GitHub but silently do nothing in the app.
/// * **Images** are bundled with the guides (`assets/docs/user/images/`,
///   mirrored from `docs/user/images/`). A reference such as `images/x.png`
///   renders that asset via [_GuideImage], announced to screen readers as an
///   image labelled with its alt text (an empty alt marks it decorative).
///   Nothing is fetched from the network. A reference that is not a bundled
///   guide image, or whose asset fails to load, renders as a subtle italic
///   caption of its alt text instead of a broken-image icon.
///
/// * **Reading points** (#3086): [UserGuideDocViewState.readingPoint] records
///   where the reader is as the heading above the top of the view plus the
///   distance scrolled past it, and [restore] puts them back there. Anchoring to
///   a heading rather than a raw offset keeps the passage on screen when a
///   screenshot above it lays out late. If the view's width, text size or
///   text has changed since, the passage has reflowed and the distance means
///   nothing, so the reader lands on the heading instead, or on the nearest
///   one before it that is still there. A heading opened by
///   [anchor] (from Find or a link) is held the same way (#3156): the
///   screenshots above it take no space until they have loaded, so without
///   the hold they would push it down, off screen in a desktop window.
///
/// The Markdown lays out inside a [SingleChildScrollView] rather than letting
/// the renderer own a lazy [ListView], so every heading is built and therefore
/// reachable by [Scrollable.ensureVisible]. A guide is a few screens of prose,
/// so laying one out in full is cheap.
class UserGuideDocView extends StatefulWidget {
  const UserGuideDocView({
    super.key,
    required this.docId,
    required this.data,
    required this.onTapLink,
    this.anchor,
    this.anchorRequest = 0,
    this.restore,
    this.controller,
  });

  /// The id of the guide being shown (relative to `assets/docs/user`).
  final String docId;

  /// The Markdown of [docId], as `UserGuideDocs.read` returns it.
  final String data;

  /// Called with the raw `href` of any tapped link.
  final ValueChanged<String> onTapLink;

  /// The heading slug to scroll to once laid out, if any. The heading is then
  /// held at the top while late layout moves it, until the reader scrolls.
  final String? anchor;

  /// Bumped by the panel each time a link asks for an anchor, so following the
  /// same in-page link twice scrolls again instead of looking like no change.
  final int anchorRequest;

  /// Where to put the reader when this view first lays out: the point they
  /// left this history entry at. Wins over [anchor], which is how they first
  /// arrived; a new navigation passes no reading point, so its anchor wins.
  final GuideReadingPoint? restore;

  /// Optional scroll controller so the panel can reset scroll on navigation.
  final ScrollController? controller;

  @override
  State<UserGuideDocView> createState() => UserGuideDocViewState();
}

/// Where a reader was in a guide: the heading at or above the top of the view
/// and how far past it they had scrolled, with the layout that distance was
/// measured in. Held per history entry in memory only; never stored.
@immutable
class GuideReadingPoint {
  const GuideReadingPoint({
    required this.slug,
    required this.pastHeading,
    required this.width,
    required this.textScale,
    required this.data,
    this.earlier = const [],
  });

  /// The heading's anchor slug, or `null` above the first heading, where
  /// [pastHeading] is measured from the top of the guide.
  final String? slug;

  /// How far the top of the view was below the heading's top, in logical
  /// pixels.
  final double pastHeading;

  /// The view's width when measured.
  final double width;

  /// The text scale when measured (the scaled size of 1 logical pixel).
  final double textScale;

  /// The guide's text when measured. A phone and a tablet show different text
  /// (`guideTextFor`), so a foldable can change it.
  final String data;

  /// The headings before [slug], nearest first, for when the reader comes back
  /// to text that has left [slug] out.
  final List<String> earlier;
}

class UserGuideDocViewState extends State<UserGuideDocView> {
  /// Owned only when the caller supplies none, so we dispose only our own.
  ScrollController? _ownedController;

  /// One stable key per heading slug in the guide on screen, so a heading keeps
  /// the same key across rebuilds and [_scheduleAnchorScroll] can find the
  /// element it was attached to.
  final Map<String, GlobalKey> _headingKeys = <String, GlobalKey>{};

  ScrollController get _controller =>
      widget.controller ?? (_ownedController ??= ScrollController());

  /// The reading point being held on screen while late layout (a screenshot
  /// decoding, a window settling) moves the passage: the one Back restored,
  /// or the heading an anchor opened. Released when the reader scrolls or
  /// another navigation asks for a place; otherwise held while this view
  /// shows the entry, so a screenshot that loads at any point cannot move
  /// the passage.
  GuideReadingPoint? _pinned;

  /// The scroll to [UserGuideDocView.anchor] while it animates, so its frames
  /// are not taken for the reader's scrolling.
  Future<void>? _anchorMove;

  /// The point [_scheduleAnchorScroll] pinned, while it is [_pinned]. Its
  /// [GuideReadingPoint.pastHeading] is measured again on each apply, as
  /// what is above the guide's Markdown (the English-only notice) can reflow.
  GuideReadingPoint? _anchorPin;

  @override
  void initState() {
    super.initState();
    if (widget.restore != null) {
      _scheduleRestore();
    } else {
      _scheduleAnchorScroll();
    }
  }

  @override
  void didUpdateWidget(UserGuideDocView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.docId != widget.docId || oldWidget.data != widget.data) {
      // A different guide has different headings; start its key map clean so
      // stale slugs can't resolve to the guide the reader just left.
      _headingKeys.clear();
    }
    if (oldWidget.docId != widget.docId ||
        oldWidget.anchor != widget.anchor ||
        oldWidget.anchorRequest != widget.anchorRequest) {
      _pinned = null;
      _scheduleAnchorScroll();
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  /// Scrolls to [UserGuideDocView.anchor] after the frame that lays the guide
  /// out, which is when the target heading's element first has a context, and
  /// pins it there as [_pinned].
  void _scheduleAnchorScroll() {
    final anchor = widget.anchor;
    if (anchor == null || anchor.isEmpty) return;
    final docId = widget.docId;
    final request = widget.anchorRequest;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A newer navigation may have superseded this request between frames.
      if (!mounted ||
          widget.docId != docId ||
          widget.anchor != anchor ||
          widget.anchorRequest != request) {
        return;
      }
      final target = _headingKeys[anchor]?.currentContext;
      // An anchor naming no heading in this guide leaves the reader at the top
      // of the guide rather than failing — the guide still opened.
      if (target == null) return;
      // Hold the heading at the top while the screenshots above it load
      // (#3156): [_onMetricsChanged] puts it back each time they move it.
      _pinned = _anchorPin = _pointAtTop(anchor);
      // Respect "Reduce motion" (ROADMAP G.7, WCAG 2.3.3): jump instantly when
      // it's on. Read here rather than in initState, which runs before this
      // element may depend on an inherited widget.
      final reduceMotion = ReduceMotionScope.of(context);
      // The scroll starts synchronously; its start is the view's own.
      _jumping = true;
      final Future<void> move;
      try {
        move = Scrollable.ensureVisible(
          target,
          alignment: 0,
          duration: reduceMotion ? Duration.zero : AppMotion.medium,
          curve: Curves.easeOut,
        );
      } finally {
        _jumping = false;
      }
      _anchorMove = move;
      // Completes when the animation ends or anything interrupts it. Until
      // then the pin waits, so the animation is not cut short; the
      // screenshots that loaded meanwhile are made up for at its end.
      move.whenComplete(() {
        if (!mounted || !identical(_anchorMove, move)) return;
        _anchorMove = null;
        final controller = _controller;
        // Still scrolling: another scroll (an assistive or programmatic one)
        // took this one over without starting a new one. That is the
        // reader's.
        if (controller.hasClients &&
            controller.position.isScrollingNotifier.value) {
          _pinned = null;
          return;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _applyPin();
        });
        WidgetsBinding.instance.scheduleFrame();
      });
    });
  }

  /// The reading point that puts the heading tagged [slug] at the top of the
  /// view, as [Scrollable.ensureVisible] with alignment 0 does, or `null` if
  /// it is not laid out.
  ///
  /// [_headingOffset] measures from the top of the guide's Markdown, which is
  /// a list nested inside the scroll view; the distance from the top of the
  /// scroll view's content down to that list (its padding, and the
  /// English-only notice) is the point's [GuideReadingPoint.pastHeading],
  /// zero or more, so [_applyPin] and Back's reading points measure the same
  /// way.
  GuideReadingPoint? _pointAtTop(String slug) {
    final controller = _controller;
    final heading = _headingKeys[slug]?.currentContext?.findRenderObject();
    final scroll = controller.hasClients
        ? controller.position.context.notificationContext?.findRenderObject()
        : null;
    final base = _headingOffset(slug);
    if (heading is! RenderBox ||
        scroll is! RenderBox ||
        !heading.attached ||
        !scroll.attached ||
        base == null) {
      return null;
    }
    // How far the heading's top is below the top of the view.
    final below = heading.localToGlobal(Offset.zero, ancestor: scroll).dy;
    return GuideReadingPoint(
      slug: slug,
      pastHeading: controller.position.pixels + below - base,
      width: context.size?.width ?? 0,
      textScale: _textScale,
      data: widget.data,
    );
  }

  /// The scroll offset at which the heading tagged [slug] sits at the top of
  /// the view, or `null` if it is not laid out.
  double? _headingOffset(String slug) {
    final object = _headingKeys[slug]?.currentContext?.findRenderObject();
    if (object == null || !object.attached) return null;
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (viewport == null) return null;
    return viewport.getOffsetToReveal(object, 0).offset;
  }

  double get _textScale => MediaQuery.textScalerOf(context).scale(100) / 100;

  /// Where the reader is now, for the panel to keep with this history entry.
  /// `null` before the guide has laid out.
  GuideReadingPoint? readingPoint() {
    final controller = _controller;
    if (!mounted || !controller.hasClients) return null;
    final pixels = controller.position.pixels;
    // Not `context.size`: the panel also asks while it is being rebuilt for a
    // new screen size, before that size is laid out.
    final box = context.findRenderObject();
    final width = box is RenderBox && box.hasSize ? box.size.width : 0.0;
    String? slug;
    var top = 0.0;
    final earlier = <String>[];
    // Headings register in document order, so the last one at or above the
    // top of the view is the section being read.
    for (final entry in _headingKeys.keys) {
      final offset = _headingOffset(entry);
      if (offset == null) continue;
      if (offset <= pixels + 0.5 && (slug == null || offset >= top)) {
        if (slug != null) earlier.insert(0, slug);
        slug = entry;
        top = offset;
      }
    }
    return GuideReadingPoint(
      slug: slug,
      pastHeading: pixels - (slug == null ? 0 : top),
      width: width,
      textScale: _textScale,
      data: widget.data,
      earlier: earlier,
    );
  }

  void _scheduleRestore() {
    final point = widget.restore;
    if (point == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.restore != point) return;
      // Reflowed text (another width, text size or text) moves the passage
      // within its section by an amount nobody measured: land on the heading,
      // or on the nearest one before it if this text leaves it out.
      final reflowed =
          (point.width - (context.size?.width ?? 0)).abs() > 0.5 ||
          (point.textScale - _textScale).abs() > 0.001 ||
          point.data != widget.data;
      if (!reflowed) {
        _pinned = point;
      } else {
        for (final slug in [?point.slug, ...point.earlier]) {
          _pinned = _anchorPin = _pointAtTop(slug);
          if (_pinned != null) break;
        }
      }
      _applyPin();
    });
  }

  /// Puts the pinned reading point at the top of the view. Waits while the
  /// scroll to an anchor animates; that scroll applies it when it ends.
  void _applyPin() {
    var point = _pinned;
    final controller = _controller;
    if (point == null || _anchorMove != null || !controller.hasClients) {
      return;
    }
    if (identical(point, _anchorPin)) {
      final slug = point.slug;
      final now = slug == null ? null : _pointAtTop(slug);
      if (now != null) point = _pinned = _anchorPin = now;
    }
    final slug = point.slug;
    final base = slug == null ? 0.0 : _headingOffset(slug);
    // The heading is gone (the guide changed under the entry): stay put.
    if (base == null) return;
    final position = controller.position;
    final target = (base + point.pastHeading).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if ((position.pixels - target).abs() <= 0.5) return;
    _jumping = true;
    try {
      controller.jumpTo(target);
    } finally {
      _jumping = false;
    }
  }

  /// Set while [_applyPin] moves the view, so its own scroll is not taken
  /// for the reader's.
  bool _jumping = false;

  bool _onScrollNotification(ScrollNotification notification) {
    // Any scroll the reader starts (a drag, a wheel, a key) lets go of the
    // passage; only the view's own nested lists are ignored.
    if (notification.depth == 0 &&
        !_jumping &&
        (notification is ScrollStartNotification ||
            notification is UserScrollNotification)) {
      _pinned = null;
    }
    return false;
  }

  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth == 0 && _pinned != null) {
      // Applying a jump during layout is not allowed; do it after this frame.
      // This notification arrives after the frame that changed the metrics,
      // so ask for the frame the callback runs in: nothing else may.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyPin();
      });
      WidgetsBinding.instance.scheduleFrame();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headings = _AnchoredHeadingBuilder(keyForSlug: _keyForSlug);
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetricsChanged,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: _buildScroll(context, theme, headings),
      ),
    );
  }

  Widget _buildScroll(
    BuildContext context,
    ThemeData theme,
    _AnchoredHeadingBuilder headings,
  ) {
    return SingleChildScrollView(
      key: ValueKey('user-guide-scroll-${widget.docId}'),
      controller: _controller,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The bundled guide is English only (PLAT-13). Every guide page
          // renders through this view, including ones opened directly by a
          // help link, so the notice lives here rather than on the hub.
          if (Localizations.localeOf(context).languageCode != 'en')
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                AppLocalizations.of(context).userGuideEnglishOnly,
                key: const ValueKey('user-guide-english-only'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          // flutter_markdown_plus still builds with Flutter's own Material
          // library, not package:material_ui, so it reads the SDK `Theme` and
          // `MaterialLocalizations`, which the app does not provide. The bridge
          // maps the app's colour scheme, text theme and density onto them for
          // this subtree only (#2702). Not app-wide: it inserts an SDK
          // IconTheme whose default colour material_ui's IconButton does not
          // recognise, which turns the app's unthemed icon buttons near-black.
          // Deprecated only as a temporary migration aid: remove it once
          // flutter_markdown_plus moves to material_ui.
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(
            child: Markdown(
              key: ValueKey('user-guide-doc-${widget.docId}'),
              data: widget.data,
              selectable: true,
              // The enclosing scroll view does the scrolling; the renderer's own list
              // must lay every block out so heading anchors are reachable.
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              // The app's own toolbar, not the package's default SDK one: the
              // menu is built in the root overlay, outside the bridge, where
              // the SDK one finds neither the app's theme nor the SDK
              // localizations it labels its buttons from (#2702).
              contextMenuBuilder: (context, editableTextState) =>
                  AdaptiveTextSelectionToolbar.editableText(
                    editableTextState: editableTextState,
                  ),
              builders: {
                for (final tag in const ['h1', 'h2', 'h3', 'h4', 'h5', 'h6'])
                  tag: headings,
              },
              // Only the app's overrides: flutter_markdown_plus merges them onto
              // its default sheet, built from the SDK Material theme the bridge
              // above maps from the app's (#2702).
              styleSheet: MarkdownStyleSheet(
                // Links in the theme's primary colour, underlined so colour is
                // not the only cue (#3118). The package default is #2196F3
                // with no underline, 2.89:1 on the light page; primary clears
                // 4.5:1 on the page and on a quote's fill in every theme.
                a: TextStyle(
                  color: theme.colorScheme.primary,
                  decoration: TextDecoration.underline,
                  decorationColor: theme.colorScheme.primary,
                ),
                // Give tables a visible frame in both light and dark themes.
                tableBorder: TableBorder.all(
                  color: theme.colorScheme.outlineVariant,
                ),
                tableCellsPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xxs,
                ),
                blockquoteDecoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: AppShapes.borderRadiusSmall,
                ),
              ),
              onTapLink: (text, href, title) {
                if (href != null) widget.onTapLink(href);
              },
              imageBuilder: (uri, title, alt) =>
                  _GuideImage(uri: uri, alt: alt),
            ),
          ),
        ],
      ),
    );
  }

  GlobalKey _keyForSlug(String slug) => _headingKeys.putIfAbsent(
    slug,
    () => GlobalKey(debugLabel: 'user guide heading #$slug'),
  );
}

/// Tags each heading with the key its GitHub-style anchor slug maps to, so
/// [Scrollable.ensureVisible] can bring it into view when a link's `#fragment`
/// names it.
///
/// Guide headings are plain text by convention (see `docs/user/style-guide.md`),
/// so rendering the heading's text in the stylesheet's heading style matches
/// what the default renderer produces.
class _AnchoredHeadingBuilder extends MarkdownElementBuilder {
  _AnchoredHeadingBuilder({required this.keyForSlug});

  /// Returns the stable key the view uses to locate a heading by slug.
  final GlobalKey Function(String slug) keyForSlug;

  /// How many headings have already claimed each slug in this render, so a
  /// guide that repeats a heading gets `-1`, `-2`, … suffixes the way GitHub
  /// does instead of tripping over duplicate global keys.
  final Map<String, int> _slugUses = <String, int>{};

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final text = element.textContent;
    final base = UserGuideDocs.slugify(text);
    final uses = _slugUses.update(base, (n) => n + 1, ifAbsent: () => 0);
    final slug = uses == 0 ? base : '$base-$uses';
    return KeyedSubtree(
      key: keyForSlug(slug),
      child: SelectableText(text, style: preferredStyle),
    );
  }
}

/// Where the guides' bundled screenshots live, relative to the app's asset
/// root. Only files under here are ever loaded for a guide image.
const String _guideAssetDir = 'assets/docs/user/';
const String _guideImageAssetDir = '${_guideAssetDir}images/';

/// The widest a screenshot is drawn, in logical pixels. The captures are up to
/// 1800 px wide; letting them span a very wide window would only blow them up.
const double _guideImageMaxWidth = 720;

/// The bundled asset key a guide's image [uri] names, or `null` when it is not
/// a guide image (an `http(s)` URL, an absolute path, or anything that resolves
/// outside `images/`). Guides reference images relative to themselves
/// (`images/x.png`), and every guide sits at the top of `assets/docs/user`.
String? _guideImageAssetKey(Uri uri) {
  if (uri.hasScheme || uri.hasAuthority || uri.path.startsWith('/')) {
    return null;
  }
  final key = Uri.parse(_guideAssetDir).resolveUri(uri).path;
  return key.startsWith(_guideImageAssetDir) ? key : null;
}

/// An image the guide references: the bundled screenshot when there is one,
/// else its alt text as a subtle italic caption.
///
/// The picture is exposed to assistive technology as one image labelled with
/// the alt text (and its pixels excluded, so the label is not read twice). An
/// empty alt marks the image decorative: it is hidden from assistive
/// technology, and a decorative image that cannot load renders nothing.
class _GuideImage extends StatelessWidget {
  const _GuideImage({required this.uri, required this.alt});

  final Uri uri;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    final text = alt?.trim() ?? '';
    final caption = _GuideImageCaption(alt: text);
    final key = _guideImageAssetKey(uri);
    // Whichever of picture or caption is drawn, it is one labelled image.
    Widget labelled(Widget child) => text.isEmpty
        ? ExcludeSemantics(child: child)
        : Semantics(image: true, label: text, child: child);
    if (key == null) return labelled(caption);

    // Decode no wider than the picture is drawn, so a guide with several
    // screenshots does not hold each one at full resolution.
    final cacheWidth =
        (_guideImageMaxWidth * MediaQuery.devicePixelRatioOf(context)).round();
    final picture = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _guideImageMaxWidth),
          child: Image.asset(
            key,
            fit: BoxFit.contain,
            cacheWidth: cacheWidth,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
            errorBuilder: (context, error, stackTrace) => caption,
          ),
        ),
      ),
    );
    return labelled(picture);
  }
}

/// The text stand-in for an image the guide references but cannot show: its alt
/// text as a subtle italic caption, so the page stays readable. Carries no
/// semantics of its own: [_GuideImage] labels it.
class _GuideImageCaption extends StatelessWidget {
  const _GuideImageCaption({required this.alt});

  final String alt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (alt.isEmpty) {
      return const SizedBox.shrink();
    }
    // The label is on the enclosing Semantics; the text must not repeat it.
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Text(
          alt,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }
}
