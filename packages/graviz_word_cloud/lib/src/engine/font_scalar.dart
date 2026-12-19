import 'dart:math' as math;

abstract class FontScalar {
  double scale(double n, double maxValue);
}

class LinearFontScalar implements FontScalar {
  final int minFont;
  final int maxFont;

  const LinearFontScalar(this.minFont, this.maxFont)
    : assert(maxFont > minFont, "maxFont cannot be smaller than minFont");

  @override
  double scale(double value, double maxValue) {
    final leftSpan = maxValue.toDouble();
    final rightSpan = (maxFont - minFont).toDouble();
    final valueScaled = value / leftSpan;
    return minFont + (valueScaled * rightSpan);
  }
}

class LogFontScalar implements FontScalar {
  final int minFont;
  final int maxFont;

  const LogFontScalar(this.minFont, this.maxFont)
    : assert(maxFont > minFont, "maxFont cannot be smaller than minFont");

  @override
  double scale(double value, double maxValue) {
    final leftSpan = maxValue == 1 ? 1.0 : math.log(maxValue);
    final rightSpan = (maxFont - minFont);
    final valueScaled = (value == 1 ? 1.0 : math.log(value)) / leftSpan;
    return minFont + (valueScaled * rightSpan);
  }
}

class SqrtFontScalar implements FontScalar {
  final int minFont;
  final int maxFont;

  const SqrtFontScalar(this.minFont, this.maxFont)
    : assert(maxFont > minFont, "maxFont cannot be smaller than minFont");

  @override
  double scale(double value, double maxValue) {
    final leftSpan = math.sqrt(maxValue);
    final rightSpan = (maxFont - minFont);
    final valueScaled = math.sqrt(value) / leftSpan;
    return minFont + (valueScaled * rightSpan);
  }
}
