import 'dart:math' as math;

import 'package:d_util/d_util.dart';

import '../graviz_scale.dart';

/// 将数值或时间值转换成可参与计算的数值
num asNum(Object? x) {
  if (x is DateTime) return x.millisecondsSinceEpoch;
  if (x is num) return x;
  throw ArgumentError('Expected num or DateTime, got $x');
}

abstract class ScaleUtils {
  ScaleUtils._();

  /// 判断输入值是否可用于尺度映射
  static bool isValid(Object? x) {
    if (x == null) return false;
    if (x is num && x.isNaN) return false;
    return true;
  }

  static num pow10(num exponent) => math.pow(10.0, exponent).toDouble();

  /// 在 14 位有效数字内消除尾差，整数保持原值，以免大数值下相邻刻度合并
  static num prettyNumber(num n) {
    if (n == 0) return n is int ? 0 : 0.0;
    if (n is int || !n.isFinite || n == n.truncateToDouble()) return n;
    final magnitude = (math.log(n.abs()) / math.ln10).floor();
    final digitsAfterPoint = 13 - magnitude;
    final factor = pow10(digitsAfterPoint.abs());
    if (!factor.isFinite) return n;
    final rounded = digitsAfterPoint <= 0
        ? (n / factor).roundToDouble() * factor
        : (n * factor).roundToDouble() / factor;
    // 只消除浮点尾差，避免将大数值上仍可分辨的小数部分一起抹去。
    const tolerance = 4 * 2.220446049250313e-16;
    return (rounded - n).abs() <= tolerance * n.abs() ? rounded : n;
  }

  /// 超过 double 的连续整数精度后，缩放再舍入反而可能引入尾差
  static num round12(num n) {
    if (n is int || !n.isFinite || n.abs() >= 9007199254740992 / 1e12) return n;
    return (n * 1e12).roundToDouble() / 1e12;
  }

  /// 将多个转换函数从右到左组合
  static ScaleTransform compose(
    ScaleTransform fn, [
    ScaleTransform? b,
    ScaleTransform? c,
    ScaleTransform? d,
  ]) {
    if (b == null && c == null && d == null) return fn;
    return (x) {
      if (d != null) x = d(x);
      if (c != null) x = c(x);
      if (b != null) x = b(x);
      return fn(x);
    };
  }

  /// 在有序数组中查找插入位置
  static int bisect(
    List<Object> array,
    num x, [
    int? lo,
    int? hi,
    num Function(Object)? getter,
  ]) {
    var i = lo ?? 0;
    var j = hi ?? array.length;
    final get = getter ?? (Object v) => v as num;
    while (i < j) {
      final mid = (i + j) >> 1;
      if (get(array[mid]) > x) {
        j = mid;
      } else {
        i = mid + 1;
      }
    }
    return i;
  }

  /// 创建将数值限制在闭区间内的函数
  static num Function(num) createClamp(num a, num b) {
    final lo = b < a ? b : a;
    final hi = a > b ? a : b;
    return (x) => math.min(math.max(lo, x), hi);
  }

  /// 创建将输入归一化到 0 到 1 的函数
  static num Function(num) createNormalize(num a, num b) {
    if (a == b) return (_) => 0.5;
    final invSpan = 1 / (b - a);
    return (t) => (t - a) * invSpan;
  }

  /// 创建数值线性插值函数
  static num Function(num) createInterpolateNumber(num a, num b) {
    return (t) => a * (1 - t) + b * t;
  }

  /// 根据值类型创建默认插值函数
  static Object Function(num) createInterpolateValue(Object a, Object b) {
    if (a is num && b is num) return createInterpolateNumber(a, b);
    return (_) => a;
  }

  /// 对负数保留符号的幂运算
  static double signedPow(num value, num exponent) {
    final v = value.toDouble();
    if (exponent == 1) return v;
    if (exponent == 2) return v * v.abs();
    if (exponent == 0.5) return v < 0 ? -math.sqrt(-v) : math.sqrt(v);
    return v < 0
        ? -math.pow(-v, exponent).toDouble()
        : math.pow(v, exponent).toDouble();
  }

  static void checkLogScaleArgs(num domainMin, num domainMax, num base) {
    checkArgs(base > 0 && base != 1, 'log base must > 0 and != 1');
    checkArgs(
      domainMin != 0 && domainMax != 0,
      'log domain can not contain zero',
    );
    checkArgs(
      (domainMin > 0 && domainMax > 0) || (domainMin < 0 && domainMax < 0),
      'log domain values must have the same sign',
    );
  }

  /// 按尺度类型将数值归一化到 0 到 1
  static num normalizeValue(
    num value,
    num domainMin,
    num domainMax,
    ScaleType scaleType,
    num exponent,
  ) {
    return ValueNormalizer(
      domainMin,
      domainMax,
      scaleType,
      exponent,
    ).normalize(value);
  }
}

/// 预计算非线性尺度的变换端点，正反向映射使用相同的变换空间
final class ValueNormalizer {
  final num min, max;
  final ScaleType type;
  final num exponent;
  late final double _start, _span, _invSpan;

  ValueNormalizer(this.min, this.max, this.type, this.exponent) {
    if (type == ScaleType.log) ScaleUtils.checkLogScaleArgs(min, max, 10);
    if (type == ScaleType.power && (!exponent.isFinite || exponent == 0)) {
      throw ArgumentError.value(
        exponent,
        'exponent',
        'Expected a finite nonzero exponent',
      );
    }
    _start = _transform(min);
    _span = _transform(max) - _start;
    checkArgs(
      _span != 0 && _span.isFinite,
      'domain values must normalize to distinct finite values',
    );
    _invSpan = 1 / _span;
  }

  double _transform(num x) => switch (type) {
    ScaleType.log => x < 0 ? -math.log(-x) : math.log(x),
    ScaleType.power => ScaleUtils.signedPow(x, exponent),
    _ => x.toDouble(),
  };

  double normalize(num x) {
    if (type == ScaleType.log) {
      checkArgs(
        min > 0 ? x > 0 : x < 0,
        'log value must have the same sign as domain',
      );
    }
    if (x == min) return 0;
    if (x == max) return 1;
    return (_transform(x) - _start) * _invSpan;
  }

  num denormalize(double t) {
    if (t == 0) return min;
    if (t == 1) return max;
    final v = _start + t * _span;
    return switch (type) {
      ScaleType.log => min < 0 ? -math.exp(-v) : math.exp(v),
      ScaleType.power => ScaleUtils.signedPow(v, 1 / exponent),
      _ => v,
    };
  }
}

/// 欧氏余数在极小的负数上可能舍入到 1，周期采样必须回到起点
double wrapT(double t) {
  if (t >= 0 && t < 1) return t;
  if (!t.isFinite) return 0;
  final fraction = t % 1.0;
  return fraction == 1 ? 0 : fraction;
}

double clampT(double t) => t.isNaN ? 0.0 : t.clamp(0.0, 1.0);
