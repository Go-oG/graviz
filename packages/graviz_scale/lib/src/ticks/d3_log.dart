import 'dart:math' as math;

import 'package:graviz_scale/src/utils.dart';

import 'd3_linear.dart';
import 'tick_method.dart';

/// D3 对数 tick 配置
class D3LogTickOptions implements TickOption {
  /// 对数底数
  final num base;

  const D3LogTickOptions({this.base = 10});
}

class D3LogTickMethod implements TickMethod {
  const D3LogTickMethod();

  /// 生成 D3 对数 tick
  ///
  /// [a] 为对数范围起始值
  /// [b] 为对数范围结束值
  /// [n] 为期望 tick 数量，默认 5
  /// [options] 为 D3 对数 tick 配置
  @override
  List<num> ticks(num a, num b, [int? n = 5, TickOption? options]) {
    final logBase = options is D3LogTickOptions ? options.base : 10;
    ScaleUtils.checkLogScaleArgs(a, b, logBase);
    final shouldReflect = a < 0;
    final pow = LogTransforms.pows(logBase, shouldReflect);
    final log = LogTransforms.logs(logBase, shouldReflect);
    final reverse = b < a;
    final min = reverse ? b : a;
    final max = reverse ? a : b;
    var i = log(min);
    var j = log(max);
    List<num> ticks = [];
    final count = n ?? 5;
    if (logBase % 1 == 0 && j - i < count) {
      i = i.floor();
      j = j.ceil();
      if (shouldReflect) {
        for (var pIndex = i; pIndex <= j; pIndex += 1) {
          final p = pow(pIndex);
          for (var k = logBase - 1; k >= 1; k -= 1) {
            final t = p * k;
            if (t > max) break;
            if (t >= min) ticks.add(t);
          }
        }
      } else {
        for (var pIndex = i; pIndex <= j; pIndex += 1) {
          final p = pow(pIndex);
          for (var k = 1; k < logBase; k += 1) {
            final t = p * k;
            if (t > max) break;
            if (t >= min) ticks.add(t);
          }
        }
      }
      if (ticks.length * 2 < count) {
        ticks = const D3LinearTickMethod().ticks(min, max, count);
      }
    } else {
      final target = count == -1
          ? (j - i).round()
          : math.min((j - i).round(), count);
      ticks = const D3LinearTickMethod()
          .ticks(i, j, target)
          .map<num>((value) => pow(value))
          .toList();
    }
    return reverse ? ticks.reversed.toList() : ticks;
  }
}

class D3LogNiceTickMethod implements TickMethod {
  const D3LogNiceTickMethod();

  /// 生成 D3 对数 nice domain
  ///
  /// [a] 为对数范围起始值
  /// [b] 为对数范围结束值
  /// [count] 当前不参与计算，保留给统一接口
  /// [options] 为 D3 对数 tick 配置
  @override
  List<num> ticks(num a, num b, [int? count, TickOption? options]) {
    final logBase = options is D3LogTickOptions ? options.base : 10;
    ScaleUtils.checkLogScaleArgs(a, b, logBase);
    final shouldReflect = a < 0;
    final log = LogTransforms.logs(logBase, shouldReflect);
    final pow = LogTransforms.pows(logBase, shouldReflect);
    final reverse = a > b;
    final min = reverse ? b : a;
    final max = reverse ? a : b;
    final nice = <num>[pow(log(min).floor()), pow(log(max).ceil())];
    return reverse ? nice.reversed.toList() : nice;
  }
}

abstract final class LogTransforms {
  static num Function(num x) logs(num base, bool shouldReflect) {
    final baseCache = math.log(base);

    num logFun(num x) {
      if (base == math.e) return math.log(x);
      if (base == 10) return math.log(x) / math.ln10;
      if (base == 2) return math.log(x) / math.ln2;
      return math.log(x) / baseCache;
    }

    if (shouldReflect) {
      return (x) => -logFun(-x);
    }
    return logFun;
  }

  static num Function(num x) pows(num base, bool shouldReflect) {
    final b = base.toDouble();
    num pow(num value) =>
        b == math.e ? math.exp(value) : math.pow(b, value).toDouble();

    return shouldReflect ? (x) => -pow(-x) : pow;
  }
}
