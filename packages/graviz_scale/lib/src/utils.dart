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

  static num pow10(num exponent) => math.pow(10, exponent).toDouble();

  /// 将极小浮点误差规整成较稳定的数值
  static num prettyNumber(num n) {
    if (n.abs() < 1e-14) return n;
    return num.parse(n.toStringAsFixed(14));
  }

  /// 将数值保留到 12 位小数精度
  static num round12(num n) => (n * 1e12).round() / 1e12;

  /// 将多个转换函数从右到左组合
  static ScaleTransform compose(ScaleTransform fn, [ScaleTransform? b, ScaleTransform? c, ScaleTransform? d]) {
    final fns = [fn, b, c, d].whereType<ScaleTransform>().toList();
    return (x) {
      Object? value = x;
      for (var i = fns.length - 1; i >= 0; i -= 1) {
        value = fns[i](value);
      }
      return value;
    };
  }

  /// 在有序数组中查找插入位置
  static int bisect(List<Object> array, num x, [int? lo, int? hi, num Function(Object)? getter]) {
    var i = lo ?? 0;
    var j = hi ?? array.length;
    final get = getter ?? (Object v) => v as num;
    while (i < j) {
      final mid = ((i + j) / 2).floor();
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
    return b - a != 0 ? (t) => (t - a) / (b - a) : (_) => 0.5;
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
    final v = value;
    return v < 0 ? -math.pow(-v, exponent).toDouble() : math.pow(v, exponent).toDouble();
  }

  static void checkLogScaleArgs(num domainMin, num domainMax, num base) {
    checkArgs(base > 0 && base != 1, 'log base must > 0 and != 1');
    checkArgs(domainMin != 0 && domainMax != 0, 'log domain can not contain zero');
    checkArgs(
      (domainMin > 0 && domainMax > 0) || (domainMin < 0 && domainMax < 0),
      'log domain values must have the same sign',
    );
  }

  /// 按尺度类型将数值归一化到 0 到 1
  static num normalizeValue(num value, num domainMin, num domainMax, ScaleType scaleType, num exponent) {
    if (scaleType == ScaleType.log) {
      checkLogScaleArgs(domainMin, domainMax, 10);
      checkArgs(value != 0, 'log value can not be zero');
      checkArgs(
        (domainMin > 0 && value > 0) || (domainMin < 0 && value < 0),
        'log value must have the same sign as domain',
      );
    }
    final minValue = switch (scaleType) {
      ScaleType.log => _signedLog(domainMin),
      ScaleType.power => signedPow(domainMin, exponent),
      _ => domainMin,
    };
    final maxValue = switch (scaleType) {
      ScaleType.log => _signedLog(domainMax),
      ScaleType.power => signedPow(domainMax, exponent),
      _ => domainMax,
    };
    final normalized = switch (scaleType) {
      ScaleType.log => _signedLog(value),
      ScaleType.power => signedPow(value, exponent),
      _ => value,
    };
    checkArgs(maxValue != minValue, 'domain values must not normalize to the same value');
    return (normalized - minValue) / (maxValue - minValue);
  }

  static num _signedLog(num value) {
    return value < 0 ? -math.log(-value) / math.ln10 : math.log(value) / math.ln10;
  }
}

double clampT(double t) => t.clamp(0.0, 1.0);
