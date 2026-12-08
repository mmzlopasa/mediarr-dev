import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

/// The brand's gold, for screens that no photo leads.
const brandGold = Color(0xFFFFC83D);

/// The dark ground under every scene.
const sceneGround = Color(0xFF0C0A0B);

/// The light ground, when the person chose the light theme.
const sceneGroundLight = Color(0xFFF4EFEC);

/// WCAG relative luminance.
double luminanceOf(Color color) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// WCAG contrast ratio between two opaque colours, from 1 to 21.
double contrastBetween(Color a, Color b) {
  final la = luminanceOf(a);
  final lb = luminanceOf(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// One accent and the dark text that sits on it.
class SceneColors {
  const SceneColors(this.accent, this.deep);

  /// Taken from the photo and lifted: marks the current tab, the upload button and what is on.
  final Color accent;

  /// Text and icons on [accent]: the same hue, nearly black.
  final Color deep;

  /// The accent for screens without a photo.
  static final gold = liftAccent(brandGold);

  @override
  bool operator ==(Object other) =>
      other is SceneColors && other.accent == accent && other.deep == deep;

  @override
  int get hashCode => Object.hash(accent, deep);
}

(double, double, double) _hsl(Color color) {
  final r = color.r, g = color.g, b = color.b;
  final hi = math.max(r, math.max(g, b));
  final lo = math.min(r, math.min(g, b));
  final l = (hi + lo) / 2;
  if (hi == lo) return (0, 0, l);
  final d = hi - lo;
  final s = l > 0.5 ? d / (2 - hi - lo) : d / (hi + lo);
  double h;
  if (hi == r) {
    h = (g - b) / d + (g < b ? 6 : 0);
  } else if (hi == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return (h * 60, s, l);
}

Color _fromHsl(double h, double s, double l) {
  double hue(double p, double q, double t) {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1 / 6) return p + (q - p) * 6 * t;
    if (t < 1 / 2) return q;
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
    return p;
  }

  if (s == 0) return Color.from(alpha: 1, red: l, green: l, blue: l);
  final q = l < 0.5 ? l * (1 + s) : l + s - l * s;
  final p = 2 * l - q;
  final t = h / 360;
  return Color.from(
    alpha: 1,
    red: hue(p, q, t + 1 / 3),
    green: hue(p, q, t),
    blue: hue(p, q, t - 1 / 3),
  );
}

/// Lifts a colour from a photo into an accent: pale enough that its own dark text reads on it at
/// 4.5:1, and at least 3:1 against the dark ground. Greys stay grey; colours keep their hue.
SceneColors liftAccent(Color base) {
  final (h, s0, l0) = _hsl(base);
  // A colour keeps enough of itself to be told apart; a near grey is not made into a colour.
  final s = s0 < 0.12 ? s0 : s0.clamp(0.45, 0.95).toDouble();
  final deep = _fromHsl(h, math.min(s, 0.7), 0.11);
  // Pastel, as approved: the lift starts no lower than this.
  var l = math.max(l0, 0.76);
  var accent = _fromHsl(h, s, l);
  while (l < 0.97 &&
      (contrastBetween(accent, deep) < 4.5 ||
          contrastBetween(accent, sceneGround) < 3)) {
    l += 0.01;
    accent = _fromHsl(h, s, l);
  }
  return SceneColors(_opaque(accent), _opaque(deep));
}

Color _opaque(Color color) => Color.fromARGB(
  255,
  (color.r * 255).round(),
  (color.g * 255).round(),
  (color.b * 255).round(),
);

/// The colour that leads a picture, from its pixels (RGBA, row after row): the hue that carries the
/// most colour, averaged over the pixels that have it. A picture with no colour gives its mean grey.
int pickAccent(Uint8List rgba) {
  const bins = 24;
  final weight = List<double>.filled(bins, 0);
  final sumR = List<double>.filled(bins, 0);
  final sumG = List<double>.filled(bins, 0);
  final sumB = List<double>.filled(bins, 0);
  var allR = 0.0, allG = 0.0, allB = 0.0, all = 0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final r = rgba[i] / 255, g = rgba[i + 1] / 255, b = rgba[i + 2] / 255;
    allR += r;
    allG += g;
    allB += b;
    all += 1;
    final hi = math.max(r, math.max(g, b));
    final lo = math.min(r, math.min(g, b));
    final chroma = hi - lo;
    // Nearly black, nearly white and grey pixels say little about the colour of a scene.
    if (chroma < 0.08 || hi < 0.12) continue;
    double h;
    if (hi == r) {
      h = ((g - b) / chroma) % 6;
    } else if (hi == g) {
      h = (b - r) / chroma + 2;
    } else {
      h = (r - g) / chroma + 4;
    }
    final bin = ((h / 6) * bins).floor().clamp(0, bins - 1);
    final w = chroma * chroma;
    weight[bin] += w;
    sumR[bin] += r * w;
    sumG[bin] += g * w;
    sumB[bin] += b * w;
  }
  if (all == 0) return brandGold.toARGB32();
  var best = 0;
  for (var i = 1; i < bins; i++) {
    if (weight[i] > weight[best]) best = i;
  }
  // Less colour than a handful of pixels: the picture is grey.
  if (weight[best] < all * 0.002) {
    return Color.fromARGB(
      255,
      (allR / all * 255).round(),
      (allG / all * 255).round(),
      (allB / all * 255).round(),
    ).toARGB32();
  }
  // Neighbouring hues are one colour.
  var w = weight[best], r = sumR[best], g = sumG[best], b = sumB[best];
  for (final side in [(best + 1) % bins, (best + bins - 1) % bins]) {
    w += weight[side];
    r += sumR[side];
    g += sumG[side];
    b += sumB[side];
  }
  return Color.fromARGB(
    255,
    (r / w * 255).round().clamp(0, 255),
    (g / w * 255).round().clamp(0, 255),
    (b / w * 255).round().clamp(0, 255),
  ).toARGB32();
}

/// Side of the blurred picture behind a scene.
const blurSide = 16;

/// A picture shrunk to [blurSide] squared and blurred, more saturated, for the backdrop: drawn large,
/// it is a soft wash of the photo's colours, with no live blur to pay for.
Uint8List blurPixels(Uint8List rgba, int width, int height) {
  const n = blurSide;
  var out = Float64List(n * n * 3);
  // Shrink: each cell is the mean of its part of the picture.
  for (var y = 0; y < n; y++) {
    final y0 = y * height ~/ n, y1 = math.max(y0 + 1, (y + 1) * height ~/ n);
    for (var x = 0; x < n; x++) {
      final x0 = x * width ~/ n, x1 = math.max(x0 + 1, (x + 1) * width ~/ n);
      var r = 0.0, g = 0.0, b = 0.0, count = 0;
      for (var yy = y0; yy < y1 && yy < height; yy++) {
        for (var xx = x0; xx < x1 && xx < width; xx++) {
          final i = (yy * width + xx) * 4;
          r += rgba[i];
          g += rgba[i + 1];
          b += rgba[i + 2];
          count++;
        }
      }
      final o = (y * n + x) * 3;
      if (count > 0) {
        out[o] = r / count;
        out[o + 1] = g / count;
        out[o + 2] = b / count;
      }
    }
  }
  // Three passes of a small box blur come close to a gaussian.
  for (var pass = 0; pass < 3; pass++) {
    final next = Float64List(n * n * 3);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var r = 0.0, g = 0.0, b = 0.0, count = 0;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final yy = (y + dy).clamp(0, n - 1), xx = (x + dx).clamp(0, n - 1);
            final i = (yy * n + xx) * 3;
            r += out[i];
            g += out[i + 1];
            b += out[i + 2];
            count++;
          }
        }
        final o = (y * n + x) * 3;
        next[o] = r / count;
        next[o + 1] = g / count;
        next[o + 2] = b / count;
      }
    }
    out = next;
  }
  final pixels = Uint8List(n * n * 4);
  for (var i = 0; i < n * n; i++) {
    final r = out[i * 3], g = out[i * 3 + 1], b = out[i * 3 + 2];
    // Saturation 1.5, as in the approved screens.
    final grey = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    pixels[i * 4] = (grey + (r - grey) * 1.5).round().clamp(0, 255);
    pixels[i * 4 + 1] = (grey + (g - grey) * 1.5).round().clamp(0, 255);
    pixels[i * 4 + 2] = (grey + (b - grey) * 1.5).round().clamp(0, 255);
    pixels[i * 4 + 3] = 255;
  }
  return pixels;
}
