import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:compendium_core/compendium_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:compendium_app/src/widgets/dance_form_icon.dart';

const _boundaryKey = ValueKey('glyph');
const _side = 48.0; // twice the 24-unit design grid, one pixel per half unit

/// Pumps [form]'s glyph under an [IconTheme] and returns its pixels as
/// straight (unpremultiplied) RGBA, [_side] pixels square.
Future<Uint8List> _render(
  WidgetTester tester,
  DanceForm form, {
  Color color = const Color(0xFFC0392B),
  double? opacity,
}) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: IconTheme(
          data: IconThemeData(color: color, size: _side, opacity: opacity),
          child: RepaintBoundary(key: _boundaryKey, child: DanceFormIcon(form)),
        ),
      ),
    ),
  );
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundaryKey),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    image.dispose();
    return data!.buffer.asUint8List();
  });
  return bytes!;
}

/// The alpha of the pixel at ([x], [y]).
int _alphaAt(Uint8List rgba, int x, int y) =>
    rgba[(y * _side.toInt() + x) * 4 + 3];

void main() {
  testWidgets('takes its size from the ambient IconTheme, like an Icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: IconTheme(
            data: IconThemeData(size: 20),
            child: DanceFormIcon(DanceForm.contra),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(DanceFormIcon)), const Size(20, 20));

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: IconTheme(
            data: IconThemeData(size: 20),
            child: DanceFormIcon(DanceForm.contra, size: 32),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(DanceFormIcon)), const Size(32, 32));
  });

  testWidgets('paints every form in the IconTheme colour, so it follows the '
      'avatar foreground in light and dark themes', (tester) async {
    const color = Color(0xFFC0392B);
    for (final form in DanceForm.values) {
      final rgba = await _render(tester, form, color: color);
      // Solid pixels only: unpremultiplying a faint anti-aliased edge
      // pixel rounds its colour.
      var solid = 0;
      for (var i = 0; i < rgba.length; i += 4) {
        if (rgba[i + 3] < 128) continue;
        solid++;
        expect(
          [rgba[i], rgba[i + 1], rgba[i + 2]],
          [
            within(distance: 2, from: 0xC0),
            within(distance: 2, from: 0x39),
            within(distance: 2, from: 0x2B),
          ],
          reason: '$form pixel ${i ~/ 4} is not the theme colour',
        );
      }
      expect(solid, greaterThan(100), reason: '$form painted nothing');
    }
  });

  testWidgets('honours the IconTheme opacity', (tester) async {
    // The middle of the top-left dancer of contra's hands four, fully covered
    // by the dot.
    final opaque = await _render(tester, DanceForm.contra);
    expect(_alphaAt(opaque, 14, 17), 255);
    final faded = await _render(tester, DanceForm.contra, opacity: 0.5);
    expect(_alphaAt(faded, 14, 17), closeTo(128, 2));
  });

  testWidgets('draws contra as one hands four, with the lines running on in '
      'smaller dancers above and below', (tester) async {
    final rgba = await _render(tester, DanceForm.contra);
    // Pixel n spans grid units n/2 to (n + 1)/2. Columns 14 and 34 span
    // 7–7.5 and 17–17.5, the two lines; each check is made in both.
    for (final x in [14, 34]) {
      // A hands-four dancer (centre 8.5, radius 2.8, top edge 5.7): solid at
      // rows 17 (8.5–9) and 13 (6.5–7).
      expect(_alphaAt(rgba, x, 17), 255, reason: 'hands four, column $x');
      expect(_alphaAt(rgba, x, 13), 255, reason: 'hands four edge, column $x');
      // The next dancer up the line (centre 2.5, radius 1.3, bottom edge
      // 3.8): solid at row 5 (2.5–3). Row 9 (4.5–5) is the middle of the gap
      // between it and the hands four.
      expect(_alphaAt(rgba, x, 5), 255, reason: 'next dancer, column $x');
      expect(_alphaAt(rgba, x, 9), 0, reason: 'gap above, column $x');
      // The mirror below: the next dancer down (centre 21.5, top edge 20.2)
      // is solid at row 43 (21.5–22); row 38 (19–19.5) is the middle of the
      // gap above it (the hands four's bottom edge is 18.3).
      expect(_alphaAt(rgba, x, 43), 255, reason: 'next dancer, column $x');
      expect(_alphaAt(rgba, x, 38), 0, reason: 'gap below, column $x');
    }
    // The next dancers are drawn smaller than the hands four: column 18
    // (9–9.5), 2 to 2.5 units right of the left line, is inside a hands-four
    // dot but clear of a next dancer's.
    expect(_alphaAt(rgba, 18, 17), 255);
    expect(_alphaAt(rgba, 18, 5), 0);
    expect(_alphaAt(rgba, 18, 43), 0);
  });

  testWidgets('draws each form differently', (tester) async {
    final images = {
      for (final form in DanceForm.values) form: await _render(tester, form),
    };
    for (final a in DanceForm.values) {
      for (final b in DanceForm.values) {
        if (a.index >= b.index) continue;
        expect(
          listEquals(images[a], images[b]),
          isFalse,
          reason: '$a and $b paint the same glyph',
        );
      }
    }
    // Only the figure eight crosses the middle of the glyph; the contra lines
    // and the square of couples leave it open.
    expect(_alphaAt(images[DanceForm.ecd]!, 23, 23), greaterThan(0));
    expect(_alphaAt(images[DanceForm.contra]!, 23, 23), 0);
    expect(_alphaAt(images[DanceForm.square]!, 23, 23), 0);
  });

  testWidgets('lays the figure eight on its side, a quarter turn from upright', (
    tester,
  ) async {
    // In grid units the upright eight's top is at (12, 3), pixel (24, 6) of this
    // 48-pixel glyph, and turned on its side its left end is at (3, 12), pixel
    // (6, 24). The upright eight never reaches pixel (6, 24) and the turned one
    // never reaches pixel (24, 6), so the two assertions tell the orientations
    // apart.
    final ecd = await _render(tester, DanceForm.ecd);
    expect(_alphaAt(ecd, 6, 24), greaterThan(0));
    expect(_alphaAt(ecd, 24, 6), 0);
  });
}
