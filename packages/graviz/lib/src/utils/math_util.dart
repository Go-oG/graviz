import 'dart:math';

import 'package:d_util/d_util.dart';

double clampNum(double value, {double? fixed, double? minValue, double? maxValue}) {
  final fixedV = fixed;
  var minV = minValue;
  var maxV = maxValue;

  if (fixedV == null && minV == null && maxV == null) {
    return value;
  }

  var result = fixedV ?? value;
  if (minV != null && maxV != null && minV > maxV) {
    minV = maxV;
  }
  if (minV != null && result < minV) {
    result = minV;
  }
  if (maxV != null && result > maxV) {
    result = maxV;
  }
  return result;
}

double? validNum(double? value, {bool moreThan0 = true}) {
  if (value == null || !value.isFinite) {
    return null;
  }
  if (moreThan0 && value < 0) {
    return null;
  }
  return value;
}

double safeValue(num? value) => value == null ? 0.0 : (value.isFinite && value > 0 ? value.toDouble() : 0.0);

/// 保留负值符号的幂变换
double signedPow(double value, double exponent) {
  if (value == 0) return 0;
  final sign = value < 0 ? -1.0 : 1.0;
  return sign * pow(value.abs(), exponent).toDouble();
}

/// 归一化幂指数，无效值默认使用 2(平方)
double adjustPowerExponent(double? exponent, {double defaultExponent = 2}) {
  if (exponent == null || exponent <= 0 || !exponent.isFinite) {
    return defaultExponent;
  }
  return exponent.toDouble();
}

List<Angle> angleExtent(Angle a, Angle b) {
  return a <= b ? [a, b] : [b, a];
}
