import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'emphasis_text.dart';
import 'selectable_content.dart';

/// The text styles a [FigureLineView] draws with, which differ between the
/// dance page and Perform.
typedef FigureLineStyles = ({
  TextStyle? heading,
  TextStyle? comment,
  TextStyle? caption,
  TextStyle? picture,
  TextStyle? note,
});

/// A heading, a comment or a diagram among a dance's figures (ADR-014 §3.1),
/// as the dance page and Perform show it.
///
/// It has no count and no phrase label, and starts at the left edge, above
/// the count column of the steps around it, so it doesn't read as one of
/// them. A heading is a heading to a screen reader too. The words of [line] are
/// shown as they are: line breaks and emphasis kept, the first letter left alone
/// whatever "Capitalize figures" says, role words through [substitute]. They are
/// the author's, or `Part 2` for a numbered heading when the reader chose that
/// (`NumberedPartHeadingsScope`), which the caller has applied.
///
/// A diagram's picture ([DiagramPicture]) is never reworded. A screen reader
/// hears the caption, or the picture's characters when there is none.
class FigureLineView extends StatelessWidget {
  const FigureLineView({
    super.key,
    required this.line,
    required this.substitute,
    required this.styles,
    this.verticalPadding = AppSpacing.xxs,
    this.headingSpace = AppSpacing.md,
    this.minPictureSize,
    this.scaleText = _asIs,
  });

  /// The entry of the dance's figures: one whose [FigureLines.lineKind] isn't
  /// null.
  final Figure line;

  /// Puts the author's words into the reader's terms.
  final String Function(String text) substitute;

  final FigureLineStyles styles;

  /// The space above and below the line.
  final double verticalPadding;

  /// The space above a heading, in place of [verticalPadding].
  final double headingSpace;

  /// See [DiagramPicture.minSize].
  final double? minPictureSize;

  /// Wraps each text drawn in a style of its own, for Perform's floor on small
  /// text.
  final Widget Function(TextStyle? style, Widget child) scaleText;

  static Widget _asIs(TextStyle? style, Widget child) => child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final kind = line.lineKind;
    final words = substitutedEmphasisSpans(line.lineText.trim(), substitute);
    final note = substitutedEmphasisSpans(line.note?.trim() ?? '', substitute);
    final rows = line.drawingRows;
    final spoken = emphasisPlainText(words);
    final spokenNote = emphasisPlainText(note);
    final isHeading = kind == FigureLineKind.heading;
    return Semantics(
      header: isHeading,
      label: [
        if (kind == FigureLineKind.diagram)
          l10n.danceFigureDiagram(spoken.isEmpty ? rows.join('\n') : spoken)
        else
          spoken,
        if (spokenNote.isNotEmpty) l10n.danceFigureNote(spokenNote),
      ].join(', '),
      excludeSemantics: true,
      child: Padding(
        padding: EdgeInsets.only(
          top: isHeading ? headingSpace : verticalPadding,
          bottom: verticalPadding,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (spoken.isNotEmpty)
              _words(words, switch (kind) {
                FigureLineKind.heading => styles.heading,
                FigureLineKind.diagram => styles.caption,
                _ => styles.comment,
              }),
            if (rows.isNotEmpty)
              DiagramPicture(
                rows: rows,
                style: styles.picture,
                minSize: minPictureSize,
              ),
            if (spokenNote.isNotEmpty) _words(note, styles.note),
          ],
        ),
      ),
    );
  }

  Widget _words(List<EmphasisSpan> spans, TextStyle? style) => scaleText(
    style,
    SelectableLine(
      copyText: (start, end) => emphasisMarkup(spans, start, end),
      child: Text.rich(emphasisTextSpan(spans), style: style),
    ),
  );
}

/// A diagram's picture ([FigureLines.drawingRows]) in a fixed-width font, so
/// its columns line up. A row is never wrapped: a picture wider than the room
/// it has scrolls sideways, with a scrollbar that shows there is more.
///
/// It reads the width it has through a [LayoutBuilder], so nothing above it
/// may ask for its intrinsic size.
class DiagramPicture extends StatefulWidget {
  const DiagramPicture({
    super.key,
    required this.rows,
    required this.style,
    this.minSize,
  });

  final List<String> rows;

  /// The style of the text around the picture, whose size and colour it takes
  /// ([AppTypography.diagram]).
  final TextStyle? style;

  /// The size in logical pixels, text scaling included, down to which a
  /// picture too wide for its room is drawn smaller before it scrolls, or null
  /// to keep the size of [style]. Perform sets it: a picture seen whole is
  /// worth more there than a large one that needs a hand to scroll it.
  final double? minSize;

  @override
  State<DiagramPicture> createState() => _DiagramPictureState();
}

class _DiagramPictureState extends State<DiagramPicture> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.diagram(
      widget.style ?? DefaultTextStyle.of(context).style,
    )!;
    final span = TextSpan(text: widget.rows.join('\n'), style: style);
    final strut = StrutStyle.fromTextStyle(style, forceStrutHeight: true);
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize = style.fontSize ?? 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        double widthAt(TextScaler scaler) {
          final painter = TextPainter(
            text: span,
            textDirection: TextDirection.ltr,
            textScaler: scaler,
            strutStyle: strut,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        var pictureScaler = scaler;
        var width = widthAt(scaler);
        final wanted = scaler.scale(fontSize);
        final floor = math.min(widget.minSize ?? wanted, wanted);
        if (width > constraints.maxWidth && wanted > floor) {
          // Width grows with size, so scale down in proportion, with a little
          // room for the rounding of glyph advances.
          final fitted = wanted * constraints.maxWidth / width * 0.99;
          pictureScaler = TextScaler.linear(math.max(floor, fitted) / fontSize);
          width = widthAt(pictureScaler);
        }
        // The picture's columns run left to right in every language.
        final picture = SelectableLine(
          child: Text.rich(
            span,
            softWrap: false,
            textDirection: TextDirection.ltr,
            textScaler: pictureScaler,
            strutStyle: strut,
          ),
        );
        if (width <= constraints.maxWidth) return picture;
        return SidewaysScroll(controller: _scroll, child: picture);
      },
    );
  }
}

/// [child] in a box it is too wide for, with a scrollbar below it that is
/// always shown, and dark enough to see on every theme: it is what says there
/// is more to the side. (On a phone a [Scrollbar]'s own colour is a faint
/// tint, made to be seen while it moves.)
class SidewaysScroll extends StatelessWidget {
  const SidewaysScroll({
    super.key,
    required this.controller,
    required this.child,
    this.topPadding = 0,
  });

  final ScrollController controller;
  final Widget child;

  /// Room above [child] for what it paints outside its box, which would
  /// otherwise be cut off.
  final double topPadding;

  @override
  Widget build(BuildContext context) => ScrollbarTheme(
    data: ScrollbarTheme.of(context).copyWith(
      thumbColor: WidgetStatePropertyAll(
        Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
    child: Scrollbar(
      controller: controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        // Room for the scrollbar below the last row.
        padding: EdgeInsets.only(top: topPadding, bottom: AppSpacing.sm),
        child: child,
      ),
    ),
  );
}
