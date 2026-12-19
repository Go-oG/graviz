import 'dart:math';
import 'dart:ui';

import 'interpolator/hue.dart';

/// LAB 颜色空间中的颜色值
class LABColor {
  final double l; // 0..100
  final double a;
  final double b;

  const LABColor(this.l, this.a, this.b);

  factory LABColor.fromColor(Color c) {
    final r = _pivotRgb(c.r);
    final g = _pivotRgb(c.g);
    final b = _pivotRgb(c.b);

    var x = r * 0.4124564 + g * 0.3575761 + b * 0.1804375;
    var y = r * 0.2126729 + g * 0.7151522 + b * 0.0721750;
    var z = r * 0.0193339 + g * 0.1191920 + b * 0.9503041;

    x /= 0.95047;
    y /= 1.00000;
    z /= 1.08883;

    x = _pivotXYZ(x);
    y = _pivotXYZ(y);
    z = _pivotXYZ(z);

    final l = 116 * y - 16;
    final a = 500 * (x - y);
    final bb = 200 * (y - z);
    return LABColor(l, a, bb);
  }

  /// 将 LAB 颜色转换为 Flutter Color
  Color toColor({double alpha = 1.0}) => _rgb(l, a, b, alpha);

  static Color _rgb(double l, double a, double b, double alpha) {
    var y = (l + 16) / 116;
    var x = a / 500 + y;
    var z = y - b / 200;

    x = _pivotXYZInverse(x) * 0.95047;
    y = _pivotXYZInverse(y) * 1.00000;
    z = _pivotXYZInverse(z) * 1.08883;

    final r = _pivotRgbInverse(x * 3.2404542 + y * -1.5371385 + z * -0.4985314);
    final g = _pivotRgbInverse(x * -0.9692660 + y * 1.8760108 + z * 0.0415560);
    final bb = _pivotRgbInverse(x * 0.0556434 + y * -0.2040259 + z * 1.0572252);

    return Color.from(
      alpha: alpha.clamp(0.0, 1.0).toDouble(),
      red: r.clamp(0.0, 1.0).toDouble(),
      green: g.clamp(0.0, 1.0).toDouble(),
      blue: bb.clamp(0.0, 1.0).toDouble(),
    );
  }

  /// 将 RGB 通道转换到线性空间
  static double _pivotRgb(double n) {
    return n <= 0.04045 ? n / 12.92 : pow((n + 0.055) / 1.055, 2.4).toDouble();
  }

  /// 将线性 RGB 通道转换回显示空间
  static double _pivotRgbInverse(double n) {
    final v = n.clamp(0.0, 1.0);
    return v <= 0.0031308
        ? 12.92 * v
        : 1.055 * pow(v, 1 / 2.4).toDouble() - 0.055;
  }

  /// 将 XYZ 分量转换到 LAB 空间
  static double _pivotXYZ(double n) {
    return n > 0.008856 ? pow(n, 1 / 3).toDouble() : (7.787 * n + 16 / 116);
  }

  /// 将 LAB 分量转换回 XYZ 空间
  static double _pivotXYZInverse(double n) {
    return n > 0.206893 ? n * n * n : (n - 16 / 116) / 7.787;
  }

  /// 直接将插值分量转换为输出颜色，省去中间 LAB 对象。
  static Color lerpColor(LABColor a, LABColor b, double t, double alpha) =>
      _rgb(
        a.l + (b.l - a.l) * t,
        a.a + (b.a - a.a) * t,
        a.b + (b.b - a.b) * t,
        alpha,
      );

  /// 在两个 LAB 颜色之间线性插值
  static LABColor lerp(LABColor a, LABColor b, double t) {
    return LABColor(
      a.l + (b.l - a.l) * t,
      a.a + (b.a - a.a) * t,
      a.b + (b.b - a.b) * t,
    );
  }
}

/// HCL 颜色空间中的颜色值
class HClColor {
  static const double _epsilon = 1e-10;

  final double h;
  final double c;
  final double l;

  const HClColor(this.h, this.c, this.l);

  /// 从 Flutter Color 转换为 HCL 颜色
  factory HClColor.fromColor(Color color) {
    final lab = LABColor.fromColor(color);
    var h = atan2(lab.b, lab.a) * 180 / pi;
    if (h < 0) h += 360;
    final chroma = sqrt(lab.a * lab.a + lab.b * lab.b);
    return HClColor(h, chroma, lab.l);
  }

  /// 将 HCL 颜色转换为 Flutter Color
  Color toColor({double alpha = 1.0}) => _rgb(h, c, l, alpha);

  static Color _rgb(double h, double c, double l, double alpha) {
    final aa = c * cos(h * pi / 180);
    final bb = c * sin(h * pi / 180);
    return LABColor._rgb(l, aa, bb, alpha);
  }

  static Color lerpColor(
    HClColor a,
    HClColor b,
    double t,
    double alpha, {
    required bool useLong,
  }) => _rgb(
    _lerpHue(a, b, t, useLong: useLong),
    a.c + (b.c - a.c) * t,
    a.l + (b.l - a.l) * t,
    alpha,
  );

  /// 在两个 HCL 颜色之间按短色相路径插值
  static HClColor lerp(HClColor a, HClColor b, double t) {
    final h = _lerpHue(a, b, t, useLong: false);
    final c = a.c + (b.c - a.c) * t;
    final l = a.l + (b.l - a.l) * t;
    return HClColor(h, c, l);
  }

  /// 在两个 HCL 颜色之间按长色相路径插值
  static HClColor lerpLong(HClColor a, HClColor b, double t) {
    final h = _lerpHue(a, b, t, useLong: true);
    final c = a.c + (b.c - a.c) * t;
    final l = a.l + (b.l - a.l) * t;
    return HClColor(h, c, l);
  }

  static double _lerpHue(
    HClColor a,
    HClColor b,
    double t, {
    required bool useLong,
  }) {
    if (a.c <= _epsilon) {
      return b.h;
    }
    if (b.c <= _epsilon) {
      return a.h;
    }

    return const HueInterpolator().lerp(a.h, b.h, t, useLong: useLong);
  }
}

/// CubeHelix 颜色空间中的颜色值
class CubeHelixColor {
  static const double _a = -0.14861;
  static const double _b = 1.78277;
  static const double _c = -0.29227;
  static const double _d = -0.90649;
  static const double _e = 1.97294;
  static const double _ed = _e * _d;
  static const double _eb = _e * _b;
  static const double _bcad = _b * _c - _a * _d;

  final double h;
  final double s;
  final double l;

  const CubeHelixColor(this.h, this.s, this.l);

  /// 从 Flutter Color 转换为 CubeHelix 颜色
  factory CubeHelixColor.fromColor(Color color) {
    final r = color.r;
    final g = color.g;
    final b = color.b;
    final l = (_bcad * b + _ed * r - _eb * g) / (_bcad + _ed - _eb);
    final bl = b - l;
    final k = (_e * (g - l) - _c * bl) / _d;
    final s = l == 0 || l == 1
        ? double.nan
        : sqrt(k * k + bl * bl) / (_e * l * (1 - l));
    var h = s.isNaN ? double.nan : atan2(k, bl) * 180 / pi - 120;
    if (!h.isNaN && h < 0) {
      h += 360;
    }
    return CubeHelixColor(h, s, l);
  }

  /// 将 CubeHelix 颜色转换为 Flutter Color
  Color toColor({double alpha = 1.0}) => toRgb(h, s, l, alpha);

  /// 用 CubeHelix 分量直接生成颜色，无需构造中间对象
  static Color toRgb(double h, double s, double l, [double alpha = 1.0]) {
    final hue = h.isNaN ? 0.0 : h;
    final hRadians = (hue + 120) * pi / 180;
    final a = s.isNaN ? 0.0 : s * l * (1 - l);
    final cosH = cos(hRadians);
    final sinH = sin(hRadians);
    return Color.from(
      alpha: alpha.clamp(0.0, 1.0).toDouble(),
      red: (l + a * (_a * cosH + _b * sinH)).clamp(0.0, 1.0).toDouble(),
      green: (l + a * (_c * cosH + _d * sinH)).clamp(0.0, 1.0).toDouble(),
      blue: (l + a * (_e * cosH)).clamp(0.0, 1.0).toDouble(),
    );
  }

  static Color lerpColor(
    CubeHelixColor a,
    CubeHelixColor b,
    double t,
    double alpha, {
    required bool useLong,
    required double lightnessT,
  }) => toRgb(
    const HueInterpolator().lerp(a.h, b.h, t, useLong: useLong),
    _lerpOptional(a.s, b.s, t),
    _lerpOptional(a.l, b.l, lightnessT),
    alpha,
  );

  /// 在两个 CubeHelix 颜色之间插值
  static CubeHelixColor lerp(
    CubeHelixColor a,
    CubeHelixColor b,
    double t, {
    required bool useLong,
    double? lightnessT,
  }) {
    return CubeHelixColor(
      const HueInterpolator().lerp(a.h, b.h, t, useLong: useLong),
      _lerpOptional(a.s, b.s, t),
      _lerpOptional(a.l, b.l, lightnessT ?? t),
    );
  }

  static double _lerpOptional(double a, double b, double t) {
    final d = b - a;
    if (d == 0 || d.isNaN) {
      return a.isNaN ? b : a;
    }
    return a + d * t;
  }
}
