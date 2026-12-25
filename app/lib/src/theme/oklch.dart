import 'dart:math' as math;
import 'dart:ui' show Color;

/// Colour arithmetic for the state fills (`state_fills.dart`): OKLCH, whose
/// lightness, chroma and hue can be moved one at a time, and CIEDE2000, which
/// says how different two colours look.

double _linear(double c) =>
    c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
double _encoded(double c) =>
    c <= 0.0031308 ? 12.92 * c : 1.055 * math.pow(c, 1 / 2.4) - 0.055;
double _cubeRoot(double x) => math.pow(x, 1 / 3).toDouble();

/// [color] in OKLCH; the hue is in radians, and means nothing at chroma 0.
({double lightness, double chroma, double hue}) toOklch(Color color) {
  final r = _linear(color.r), g = _linear(color.g), b = _linear(color.b);
  final l = _cubeRoot(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = _cubeRoot(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = _cubeRoot(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  final labA = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
  final labB = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
  return (
    lightness: 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    chroma: math.sqrt(labA * labA + labB * labB),
    hue: math.atan2(labB, labA),
  );
}

/// The opaque 8-bit sRGB colour at an OKLCH position, with the chroma reduced
/// until the colour is in gamut.
Color fromOklch(double lightness, double chroma, double hue) {
  (double, double, double) at(double c) {
    final a = c * math.cos(hue), b = c * math.sin(hue);
    double cube(double x) => x * x * x;
    final l = cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
    final m = cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
    final s = cube(lightness - 0.0894841775 * a - 1.2914855480 * b);
    return (
      4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    );
  }

  bool shows((double, double, double) rgb) =>
      [rgb.$1, rgb.$2, rgb.$3].every((x) => x >= -1e-6 && x <= 1 + 1e-6);

  var rgb = at(chroma);
  if (!shows(rgb)) {
    var low = 0.0, high = chroma;
    for (var i = 0; i < 12; i++) {
      final middle = (low + high) / 2;
      if (shows(at(middle))) {
        low = middle;
      } else {
        high = middle;
      }
    }
    rgb = at(low);
  }
  int channel(double x) =>
      (_encoded(x.clamp(0.0, 1.0)).clamp(0.0, 1.0) * 255).round();
  return Color.fromARGB(255, channel(rgb.$1), channel(rgb.$2), channel(rgb.$3));
}

(double, double, double) _cielab(Color c) {
  final r = _linear(c.r), g = _linear(c.g), b = _linear(c.b);
  double f(double t) =>
      t > 216 / 24389 ? _cubeRoot(t) : (24389 / 27 * t + 16) / 116;
  final x = f((0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / 0.95047);
  final y = f(0.2126729 * r + 0.7151522 * g + 0.0721750 * b);
  final z = f((0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / 1.08883);
  return (116 * y - 16, 500 * (x - y), 200 * (y - z));
}

/// How different [first] and [second] look (CIEDE2000): 0 for the same
/// colour, about 2 for a difference just noticed side by side.
double colorDifference(Color first, Color second) {
  final (l1, a1, b1) = _cielab(first);
  final (l2, a2, b2) = _cielab(second);
  double length(double a, double b) => math.sqrt(a * a + b * b);
  double radians(double degrees) => degrees * math.pi / 180;
  double weight(double c) {
    final c7 = math.pow(c, 7).toDouble();
    return math.sqrt(c7 / (c7 + 6103515625)); // 25^7
  }

  final g = 0.5 * (1 - weight((length(a1, b1) + length(a2, b2)) / 2));
  final x1 = a1 * (1 + g), x2 = a2 * (1 + g);
  final c1 = length(x1, b1), c2 = length(x2, b2);
  double degrees(double a, double b) =>
      a == 0 && b == 0 ? 0 : (math.atan2(b, a) * 180 / math.pi) % 360;
  final h1 = degrees(x1, b1), h2 = degrees(x2, b2);
  final gray = c1 * c2 == 0;
  var turn = gray ? 0.0 : h2 - h1;
  if (turn > 180) turn -= 360;
  if (turn < -180) turn += 360;
  final hueStep = 2 * math.sqrt(c1 * c2) * math.sin(radians(turn / 2));
  final l = (l1 + l2) / 2, c = (c1 + c2) / 2;
  final double h;
  if (gray) {
    h = h1 + h2;
  } else if ((h1 - h2).abs() <= 180) {
    h = (h1 + h2) / 2;
  } else {
    h = h1 + h2 < 360 ? (h1 + h2 + 360) / 2 : (h1 + h2 - 360) / 2;
  }
  final t =
      1 -
      0.17 * math.cos(radians(h - 30)) +
      0.24 * math.cos(radians(2 * h)) +
      0.32 * math.cos(radians(3 * h + 6)) -
      0.20 * math.cos(radians(4 * h - 63));
  final fromMiddle = (l - 50) * (l - 50);
  final dl = (l2 - l1) / (1 + 0.015 * fromMiddle / math.sqrt(20 + fromMiddle));
  final dc = (c2 - c1) / (1 + 0.045 * c);
  final dh = hueStep / (1 + 0.015 * c * t);
  final rotation =
      -math.sin(radians(60 * math.exp(-math.pow((h - 275) / 25, 2)))) *
      2 *
      weight(c);
  return math.sqrt(dl * dl + dc * dc + dh * dh + rotation * dc * dh);
}
