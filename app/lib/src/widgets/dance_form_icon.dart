import 'dart:math' as math;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/widgets.dart';

/// The glyph for a dance form: each form's set drawn as callers sketch it.
///
/// * **Contra** — one hands four, with the next dancer in each line drawn
///   small above and below it: a minor set inside the long lines.
/// * **ECD** — a figure eight.
/// * **Square** — four couples, one on each side of the square.
///
/// Used for the Collection tile's leading avatar and the command palette's
/// dance rows, where it is paired with the form's name so meaning is never
/// carried by the glyph alone (`docs/design/iconography.md`). The Formation
/// colours settings screen also leads each formation with the tile's avatar,
/// to preview the formation's colour; there the glyph stands for no form of
/// its own, and the row's label names the formation.
///
/// Drawn rather than taken from the Material icon font, which has no glyph for
/// any of the three sets. Takes its size, colour and opacity as an [Icon] does:
/// [size] and [color] default to the ambient [IconTheme] (so a [CircleAvatar]'s
/// or a selected [ListTile]'s foreground colour applies), and the theme's
/// opacity is honoured. Unlike an [Icon] it does not grow with the text size
/// when its theme asks icons to, nor draw shadows; the app asks for neither.
/// Like an [Icon] without a label it adds nothing to the semantics tree; its
/// paired label (the Collection avatar's tooltip, the palette row's subtitle,
/// the settings row's formation name) is what a screen reader reads.
class DanceFormIcon extends StatelessWidget {
  const DanceFormIcon(this.form, {super.key, this.size, this.color});

  final DanceForm form;

  /// The glyph's width and height; the ambient [IconTheme]'s size if null.
  final double? size;

  /// The glyph's colour; the ambient [IconTheme]'s colour if null.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final side = size ?? iconTheme.size ?? 24;
    var paint = color ?? iconTheme.color ?? const Color(0xFF000000);
    final opacity = iconTheme.opacity ?? 1.0;
    if (opacity != 1.0) paint = paint.withValues(alpha: paint.a * opacity);
    return SizedBox.square(
      dimension: side,
      child: CustomPaint(painter: DanceFormIconPainter(form, paint)),
    );
  }
}

/// Paints [form]'s glyph in [color], scaled from a 24-unit grid to the canvas.
class DanceFormIconPainter extends CustomPainter {
  const DanceFormIconPainter(this.form, this.color);

  final DanceForm form;
  final Color color;

  static const double _dotRadius = 2.1;

  /// Contra: the four dancers of one hands four, two from each line. Drawn
  /// larger than the square's dots, since there are half as many of them.
  static const double _handsFourRadius = 2.8;
  static const List<Offset> _handsFourDots = [
    Offset(7, 8.5),
    Offset(17, 8.5),
    Offset(7, 15.5),
    Offset(17, 15.5),
  ];

  /// Contra: the next dancer in each line, above and below the hands four,
  /// drawn small so the lines read as running on past the glyph.
  static const double _lineDotRadius = 1.3;
  static const List<Offset> _lineDots = [
    Offset(7, 2.5),
    Offset(17, 2.5),
    Offset(7, 21.5),
    Offset(17, 21.5),
  ];

  /// Square: a couple on each side of the set.
  static const List<Offset> _squareDots = [
    Offset(8.5, 3.5),
    Offset(15.5, 3.5),
    Offset(20.5, 8.5),
    Offset(20.5, 15.5),
    Offset(15.5, 20.5),
    Offset(8.5, 20.5),
    Offset(3.5, 15.5),
    Offset(3.5, 8.5),
  ];

  /// ECD: a figure eight whose strokes cross at the centre.
  static Path _figureEight() => Path()
    ..moveTo(7, 17)
    ..cubicTo(7, 13, 17, 11, 17, 7)
    ..cubicTo(17, 4.5, 14.5, 3, 12, 3)
    ..cubicTo(9.5, 3, 7, 4.5, 7, 7)
    ..cubicTo(7, 11, 17, 13, 17, 17)
    ..cubicTo(17, 19.5, 14.5, 21, 12, 21)
    ..cubicTo(9.5, 21, 7, 19.5, 7, 17)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final fill = Paint()
      ..color = color
      ..isAntiAlias = true;
    switch (form) {
      case DanceForm.contra:
        for (final dot in _handsFourDots) {
          canvas.drawCircle(dot, _handsFourRadius, fill);
        }
        for (final dot in _lineDots) {
          canvas.drawCircle(dot, _lineDotRadius, fill);
        }
      case DanceForm.square:
        for (final dot in _squareDots) {
          canvas.drawCircle(dot, _dotRadius, fill);
        }
      case DanceForm.ecd:
        // Turned a quarter turn about the grid's centre, so the eight lies on
        // its side. The eight is symmetric about both axes, so turning it the
        // other way gives the same picture.
        canvas.save();
        canvas.translate(12, 12);
        canvas.rotate(math.pi / 2);
        canvas.translate(-12, -12);
        canvas.drawPath(
          _figureEight(),
          Paint()
            ..color = color
            ..isAntiAlias = true
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(DanceFormIconPainter oldDelegate) =>
      oldDelegate.form != form || oldDelegate.color != color;
}
