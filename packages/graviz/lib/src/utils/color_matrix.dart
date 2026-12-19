import 'dart:math';
import 'dart:ui';

final class ColorMatrix {
  ColorMatrix._();

  static const halfAlphaMatrix = ColorFilter.matrix([1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0.5, 0]);

  static const List<double> grayscale = [
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  static const List<double> invert = [-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0];

  /// 可调亮度 -1~1，负数降低，正数增强
  static List<double> alpha(double value) {
    value = value.clamp(-1, 1);
    return [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, value, 0];
  }

  /// 可调亮度 -1~1，负数降低，正数增强
  static List<double> brightness(double value) {
    value = value.clamp(-1, 1);
    double v = value * 255;
    return [1, 0, 0, 0, v, 0, 1, 0, 0, v, 0, 0, 1, 0, v, 0, 0, 0, 1, 0];
  }

  /// 可调对比度 0~4
  static List<double> contrast(double value) {
    double t = 128 * (1 - value);
    return [value, 0, 0, 0, t, 0, value, 0, 0, t, 0, 0, value, 0, t, 0, 0, 0, 1, 0];
  }

  /// 可调饱和度 0~2
  static List<double> saturation(double s) {
    double inv = 1 - s;
    double r = 0.2126 * inv;
    double g = 0.7152 * inv;
    double b = 0.0722 * inv;
    return [r + s, g, b, 0, 0, r, g + s, b, 0, 0, r, g, b + s, 0, 0, 0, 0, 0, 1, 0];
  }

  /// 色相旋转 0~360
  static List<double> hueRotate(double degrees) {
    double rad = degrees * pi / 180;
    double c = cos(rad);
    double s = sin(rad);
    const lumR = 0.213;
    const lumG = 0.715;
    const lumB = 0.072;

    return [
      lumR + c * (1 - lumR) + s * (-lumR),
      lumG + c * (-lumG) + s * (-lumG),
      lumB + c * (-lumB) + s * (1 - lumB),
      0,
      0,
      lumR + c * (-lumR) + s * (0.143),
      lumG + c * (1 - lumG) + s * (0.140),
      lumB + c * (-lumB) + s * (-0.283),
      0,
      0,
      lumR + c * (-lumR) + s * (-(1 - lumR)),
      lumG + c * (-lumG) + s * (lumG),
      lumB + c * (1 - lumB) + s * (lumB),
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  /// 色彩叠加 tint，可调 0~1
  static List<double> tint(Color color, double amount) {
    double r = color.r * amount;
    double g = color.g * amount;
    double b = color.b * amount;

    return [1 - r, 0, 0, 0, r * 255, 0, 1 - g, 0, 0, g * 255, 0, 0, 1 - b, 0, b * 255, 0, 0, 0, 1, 0];
  }

  /// 矩阵相乘，组合多个特效
  static List<double> multiply(List<double> a, List<double> b) {
    List<double> out = List.filled(20, 0.0);
    for (int row = 0; row < 4; row++) {
      for (int col = 0; col < 5; col++) {
        out[row * 5 + col] =
            a[row * 5 + 0] * b[0 + col] +
            a[row * 5 + 1] * b[5 + col] +
            a[row * 5 + 2] * b[10 + col] +
            a[row * 5 + 3] * b[15 + col] +
            (col == 4 ? a[row * 5 + 4] : 0);
      }
    }
    return out;
  }
}

extension ColorMatrixExt on List<double> {
  ColorFilter get asColorFilter {
    if (length != 20) {
      throw ArgumentError("matrix length must is 20");
    }
    return ColorFilter.matrix(this);
  }
}
