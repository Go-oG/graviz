import 'dart:math';

import 'package:d_util/d_util.dart';
import 'package:equatable/equatable.dart';

import 'd3_log.dart';
import 'tick_method.dart';

final class LinearNice {
  LinearNice._();

  static const List<double> _niceFractions = [1, 2, 2.5, 5, 10];

  static LinearNiceResult nice(
    num minValue,
    num maxValue, {
    int? splitCount,
    double? minInterval,
    double? maxInterval,
    double? interval,
    bool forceSplitNumber = false,
    bool start0 = true,
  }) {
    double min = minValue.toDouble();
    double max = maxValue.toDouble();
    if (!min.isFinite || !max.isFinite) {
      throw ArgumentError('minValue and maxValue must be finite');
    }

    if (min > max) {
      final t = min;
      min = max;
      max = t;
    }

    if (start0) {
      if (min > 0) {
        min = 0;
      } else if (max < 0) {
        max = 0;
      }
    }

    if (interval != null) {
      if (interval <= 0 || !interval.isFinite) {
        throw ArgumentError('interval must be positive and finite');
      }
      return _buildResult(min, max, interval);
    }

    if (maxInterval != null &&
        minInterval != null &&
        minInterval > maxInterval) {
      final tt = minInterval;
      minInterval = maxInterval;
      maxInterval = tt;
    }

    if (minInterval != null && (minInterval <= 0 || !minInterval.isFinite)) {
      throw ArgumentError('minInterval must be positive and finite');
    }
    if (maxInterval != null && (maxInterval <= 0 || !maxInterval.isFinite)) {
      throw ArgumentError('maxInterval must be positive and finite');
    }

    if (min == max) {
      final offset = _singleValueOffset(max);
      min -= offset;
      max += offset;
      if (start0) {
        if (min > 0) {
          min = 0;
        } else if (max < 0) {
          max = 0;
        }
      }
    }

    final range = max - min;
    final targetSplitCount = (splitCount != null && splitCount > 0)
        ? splitCount
        : 5;
    double rawInterval = range / targetSplitCount;
    if (forceSplitNumber) {
      return _buildResult(min, max, rawInterval);
    }

    if (minInterval != null && rawInterval < minInterval) {
      rawInterval = minInterval;
    }
    if (maxInterval != null && rawInterval > maxInterval) {
      rawInterval = maxInterval;
    }

    double niceInterval = _niceInterval(rawInterval);
    if (minInterval != null && niceInterval < minInterval) {
      niceInterval = minInterval;
    }
    if (maxInterval != null && niceInterval > maxInterval) {
      niceInterval = maxInterval;
    }

    final result = _buildResult(min, max, niceInterval);

    if (result.minValue > min + 1e-8 || result.maxValue < max - 1e-8) {
      throw StateError("nice error");
    }

    return result;
  }

  static double _singleValueOffset(double value) {
    final absValue = value.abs();
    if (absValue == 0) {
      return 1.0;
    }
    final exp = (log(absValue) / ln10).floorToDouble();
    return pow(10, exp).toDouble();
  }

  static double _niceInterval(double rawInterval) {
    if (rawInterval <= 0) return 1.0;
    double exponent = (log(rawInterval) / ln10).floorToDouble();
    double fraction = rawInterval / pow(10, exponent);
    double niceFraction = _niceFractions.firstWhere(
      (f) => f >= fraction,
      orElse: () => _niceFractions.last,
    );
    return niceFraction * pow(10, exponent);
  }

  static LinearNiceResult _buildResult(
    num minValue,
    num maxValue,
    double interval,
  ) {
    if (interval <= 0 || !interval.isFinite) {
      throw ArgumentError('interval must be positive and finite');
    }

    final min = minValue.toDouble();
    final max = maxValue.toDouble();
    var niceMin = (min / interval).floorToDouble() * interval;
    var niceMax = (max / interval).ceilToDouble() * interval;
    if ((niceMin - min).abs() <= 1e-10) niceMin = min;
    if ((niceMax - max).abs() <= 1e-10) niceMax = max;
    if (niceMin == -0.0) niceMin = 0.0;
    if (niceMax == -0.0) niceMax = 0.0;
    if (niceMin == niceMax) {
      niceMax = niceMin + interval;
    }
    return LinearNiceResult(
      minValue: niceMin,
      maxValue: niceMax,
      interval: interval,
    );
  }
}

final class LinearNiceResult extends Equatable {
  final double minValue;
  final double maxValue;
  final double interval;

  const LinearNiceResult({
    required this.minValue,
    required this.maxValue,
    required this.interval,
  });

  int get step => ((maxValue - minValue) / interval).round();

  List<double> asList() {
    final count = step;
    return List.generate(
      count + 1,
      (i) => i == count ? maxValue : minValue + i * interval,
    );
  }

  @override
  List<Object?> get props => [minValue, maxValue, interval];
}

final class LogNice {
  LogNice._();

  static const List<double> _denseMultipliers = [1, 2, 5];

  static const List<double> _fullMultipliers = [1, 2, 3, 4, 5, 6, 7, 8, 9];

  /// [minValue], [maxValue] 必须 > 0
  /// [splitCount] 期望 tick 数量。log 轴里它只是一个“密度参考”不是 linear 那种严格拆分数
  ///
  /// [dense] 为 true 时每个 decade 使用 `[1,2,5]`
  /// 为 false 时优先只生成 major ticks（即 1 * base^k）
  /// [includeMinor] 为 true 时根据密度策略补充 minor ticks
  /// [startAtPower] 为 true 时 domain 吸附到整数幂边界；
  /// 为 false 时当跨度较小时，优先吸附到 `[1,2,5]` * base^k
  static LogNiceResult nice(
    num minValue,
    num maxValue, {
    double base = 10,
    int? splitCount,
    bool dense = true,
    bool includeMinor = true,
    bool startAtPower = true,
    List<double>? multipliers,
  }) {
    if (base <= 1) {
      throw ArgumentError('base must be > 1');
    }
    if (minValue <= 0 || maxValue <= 0) {
      throw ArgumentError('Log scale requires minValue > 0 and maxValue > 0');
    }

    if (minValue > maxValue) {
      final t = minValue;
      minValue = maxValue;
      maxValue = t;
    }

    if (minValue == maxValue) {
      final center = minValue.toDouble();
      final exp = _logBase(center, base).floor();
      final niceMin = pow(base, exp).toDouble();
      final niceMax = pow(base, exp + 1).toDouble();
      final ticks = _buildTicks(
        niceMin,
        niceMax,
        base: base,
        splitCount: splitCount,
        dense: dense,
        includeMinor: includeMinor,
        multipliers: multipliers,
      );
      return LogNiceResult(
        minValue: niceMin,
        maxValue: niceMax,
        base: base,
        ticks: ticks,
      );
    }

    final rawMin = minValue.toDouble();
    final rawMax = maxValue.toDouble();

    final niceDomain = _niceDomain(
      rawMin,
      rawMax,
      base: base,
      startAtPower: startAtPower,
      multipliers: multipliers,
    );

    final ticks = _buildTicks(
      niceDomain.start,
      niceDomain.end,
      base: base,
      splitCount: splitCount,
      dense: dense,
      includeMinor: includeMinor,
      multipliers: multipliers,
    );

    return LogNiceResult(
      minValue: niceDomain.start,
      maxValue: niceDomain.end,
      base: base,
      ticks: ticks,
    );
  }

  static DoubleRange _niceDomain(
    double minValue,
    double maxValue, {
    required double base,
    required bool startAtPower,
    List<double>? multipliers,
  }) {
    final logMin = _logBase(minValue, base);
    final logMax = _logBase(maxValue, base);
    final span = logMax - logMin;

    // 跨度足够大，或者显式要求按整数幂吸附
    if (startAtPower || span >= 1.0) {
      final minExp = logMin.floor();
      final maxExp = logMax.ceil();
      return DoubleRange(
        pow(base, minExp).toDouble(),
        pow(base, maxExp).toDouble(),
      );
    }

    // 跨度较小时，用 1/2/5 × base^k 吸附，避免 [8,11] -> [1,100] 这种过度扩张
    final niceMultipliers =
        _normalizeMultipliers(multipliers) ?? _denseMultipliers;

    final minExp = logMin.floor() - 1;
    final maxExp = logMax.ceil() + 1;

    double? niceMin;
    double? niceMax;

    for (int e = minExp; e <= maxExp; e++) {
      final p = pow(base, e).toDouble();
      for (final m in niceMultipliers) {
        final value = m * p;
        if (value <= minValue) {
          if (niceMin == null || value > niceMin) {
            niceMin = value;
          }
        }

        if (value >= maxValue) {
          if (niceMax == null || value < niceMax) {
            niceMax = value;
          }
        }
      }
    }

    niceMin ??= pow(base, logMin.floor()).toDouble();
    niceMax ??= pow(base, logMax.ceil()).toDouble();

    if (niceMin <= 0 || niceMax <= 0 || niceMin >= niceMax) {
      final minExp2 = logMin.floor();
      final maxExp2 = logMax.ceil();
      return DoubleRange(
        pow(base, minExp2).toDouble(),
        pow(base, maxExp2).toDouble(),
      );
    }

    return DoubleRange(niceMin, niceMax);
  }

  static List<double> _buildTicks(
    double minValue,
    double maxValue, {
    required double base,
    required int? splitCount,
    required bool dense,
    required bool includeMinor,
    List<double>? multipliers,
  }) {
    final minExp = _logBase(minValue, base).floor();
    final maxExp = _logBase(maxValue, base).ceil();
    final majorCount = maxExp - minExp + 1;
    int majorExponentStep = 1;
    if (splitCount != null && splitCount > 0 && majorCount > splitCount) {
      majorExponentStep = (majorCount / splitCount).ceil();
    }

    final result = <double>[];
    if (!includeMinor) {
      for (int e = minExp; e <= maxExp; e += majorExponentStep) {
        final v = pow(base, e).toDouble();
        if (_inRange(v, minValue, maxValue)) {
          result.add(v);
        }
      }
      return _uniqueSorted(result);
    }

    List<double> usedMultipliers;
    if (multipliers != null && multipliers.isNotEmpty) {
      usedMultipliers = _normalizeMultipliers(multipliers)!;
    } else {
      usedMultipliers = dense ? _denseMultipliers : const [1];
    }

    if (splitCount != null && splitCount > 0) {
      final estimated =
          ((maxExp - minExp + 1) * usedMultipliers.length / majorExponentStep)
              .ceil();
      if (estimated > splitCount * 1.5) {
        if (splitCount <= majorCount) {
          usedMultipliers = const [1];
        } else if (dense) {
          usedMultipliers = _denseMultipliers;
        }
      }
    }

    for (int e = minExp; e <= maxExp; e += majorExponentStep) {
      final p = pow(base, e).toDouble();
      for (final m in usedMultipliers) {
        final v = m * p;
        if (_inRange(v, minValue, maxValue)) {
          result.add(v);
        }
      }
    }
    if (result.length <= 2 && usedMultipliers.length == 1) {
      result.clear();
      for (int e = minExp; e <= maxExp; e++) {
        final p = pow(base, e).toDouble();
        for (final m in _denseMultipliers) {
          final v = m * p;
          if (_inRange(v, minValue, maxValue)) {
            result.add(v);
          }
        }
      }
    }
    return _uniqueSorted(result);
  }

  static bool _inRange(double v, double min, double max) {
    const eps = 1e-10;
    return v >= min - eps && v <= max + eps;
  }

  static List<double> _uniqueSorted(List<double> values) {
    values.sort();
    final result = <double>[];
    for (final v in values) {
      if (result.isEmpty || (result.last - v).abs() > 1e-10) {
        result.add(v);
      }
    }
    return result;
  }

  static List<double>? _normalizeMultipliers(List<double>? values) {
    if (values == null || values.isEmpty) return null;
    final list = values.where((e) => e > 0).map((e) => e.toDouble()).toList()
      ..sort();
    if (list.isEmpty) return null;
    return _uniqueSorted(list);
  }

  static LogNiceResult niceFull(
    num minValue,
    num maxValue, {
    double base = 10,
    int? splitCount,
    bool startAtPower = true,
  }) {
    return nice(
      minValue,
      maxValue,
      base: base,
      splitCount: splitCount,
      dense: true,
      includeMinor: true,
      startAtPower: startAtPower,
      multipliers: _fullMultipliers,
    );
  }

  static LogNiceResult niceMajor(
    num minValue,
    num maxValue, {
    double base = 10,
    int? splitCount,
    bool startAtPower = true,
  }) {
    return nice(
      minValue,
      maxValue,
      base: base,
      splitCount: splitCount,
      dense: false,
      includeMinor: false,
      startAtPower: startAtPower,
      multipliers: const [1],
    );
  }
}

final class LogNiceResult extends Equatable {
  final double minValue;
  final double maxValue;
  final double base;

  ///最终可用的 tick 列表
  final List<double> ticks;

  const LogNiceResult({
    required this.minValue,
    required this.maxValue,
    required this.base,
    required this.ticks,
  });

  /// decade 跨度
  double get logSpan => log(maxValue / minValue) / log(base);

  /// tick 数量
  int get step => ticks.length <= 1 ? 0 : ticks.length - 1;

  @override
  List<Object?> get props => [minValue, maxValue, base, ticks];
}

final class PowNice {
  PowNice._();

  static PowNiceResult nice(
    num minValue,
    num maxValue, {
    required double exponent,
    int? splitCount,
    double? minInterval,
    double? maxInterval,
    double? interval,
    bool forceSplitNumber = false,
    bool start0 = true,
    bool clampToZeroWhenPositive = true,
  }) {
    if (exponent <= 0) {
      throw ArgumentError('exponent must be > 0');
    }

    double min = minValue.toDouble();
    double max = maxValue.toDouble();

    if (min > max) {
      final t = min;
      min = max;
      max = t;
    }

    if (min == max) {
      if (min == 0) {
        max = 1;
      } else {
        final offset = min.abs() * 0.1;
        min -= offset;
        max += offset;
      }
    }

    if (start0 && clampToZeroWhenPositive) {
      if (min > 0) {
        min = 0;
      } else if (max < 0) {
        max = 0;
      }
    }

    final transformedMin = _signedPow(min, exponent);
    final transformedMax = _signedPow(max, exponent);

    double? transformedInterval;
    if (interval != null) {
      if (interval <= 0) {
        throw ArgumentError('interval must be > 0');
      }
      transformedInterval = _signedPow(interval, exponent);
    }

    double? transformedMinInterval;
    if (minInterval != null) {
      if (minInterval <= 0) {
        throw ArgumentError('minInterval must be > 0');
      }
      transformedMinInterval = _signedPow(minInterval, exponent);
    }

    double? transformedMaxInterval;
    if (maxInterval != null) {
      if (maxInterval <= 0) {
        throw ArgumentError('maxInterval must be > 0');
      }
      transformedMaxInterval = _signedPow(maxInterval, exponent);
    }

    final linearResult = LinearNice.nice(
      transformedMin,
      transformedMax,
      splitCount: splitCount,
      minInterval: transformedMinInterval,
      maxInterval: transformedMaxInterval,
      interval: transformedInterval,
      forceSplitNumber: forceSplitNumber,
      start0: false,
    );

    final transformedTicks = linearResult.asList();
    final ticks = transformedTicks.map((e) => _inverse(e, exponent)).toList();
    final niceMin = _inverse(linearResult.minValue, exponent);
    final niceMax = _inverse(linearResult.maxValue, exponent);

    return PowNiceResult(
      minValue: niceMin,
      maxValue: niceMax,
      exponent: exponent,
      linearMinValue: linearResult.minValue,
      linearMaxValue: linearResult.maxValue,
      linearInterval: linearResult.interval,
      ticks: ticks,
    );
  }

  static double _inverse(double value, double exponent) {
    if (value == 0) {
      return 0;
    }
    final sign = value < 0 ? -1.0 : 1.0;
    return sign * pow(value.abs(), 1 / exponent).toDouble();
  }
}

final class PowNiceResult extends Equatable {
  final double minValue;
  final double maxValue;

  /// pow 指数
  final double exponent;

  /// 在线性变换空间中的 nice 后最小值
  final double linearMinValue;

  /// 在线性变换空间中的 nice 后最大值
  final double linearMaxValue;

  /// 在线性变换空间中的 interval
  final double linearInterval;

  /// 原始值空间中的最终 ticks
  final List<double> ticks;

  const PowNiceResult({
    required this.minValue,
    required this.maxValue,
    required this.exponent,
    required this.linearMinValue,
    required this.linearMaxValue,
    required this.linearInterval,
    required this.ticks,
  });

  int get step => ticks.length <= 1 ? 0 : ticks.length - 1;

  @override
  List<Object?> get props => [
    minValue,
    maxValue,
    exponent,
    linearMinValue,
    linearMaxValue,
    linearInterval,
    ticks,
  ];
}

/// 保留负值符号的幂变换
double _signedPow(double value, double exponent) {
  if (value == 0) return 0;
  final sign = value < 0 ? -1.0 : 1.0;
  return sign * pow(value.abs(), exponent).toDouble();
}

double _logBase(num value, double base) => log(value) / log(base);

/// 将 nice 系列算法接入 TickScale，可作为 tickMethod 或 niceTickMethod。
class LinearNiceTickMethod implements TickMethod {
  const LinearNiceTickMethod();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) {
    final values = LinearNice.nice(
      start,
      stop,
      splitCount: count,
      start0: false,
    ).asList();
    return start > stop ? values.reversed.toList() : values;
  }
}

class LogNiceTickMethod implements TickMethod {
  const LogNiceTickMethod();

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) {
    final base = options is D3LogTickOptions ? options.base.toDouble() : 10.0;
    if (start == 0 || stop == 0 || start.isNegative != stop.isNegative) {
      throw ArgumentError('Log domain must have the same nonzero sign');
    }
    final values = LogNice.nice(
      start.abs(),
      stop.abs(),
      base: base,
      splitCount: count,
    ).ticks;
    final signed = start < 0 ? values.reversed.map((e) => -e).toList() : values;
    return start > stop ? signed.reversed.toList() : signed;
  }
}

class PowNiceTickMethod implements TickMethod {
  final double exponent;
  const PowNiceTickMethod({required this.exponent});

  @override
  List<num> ticks(num start, num stop, [int? count, TickOption? options]) {
    final values = PowNice.nice(
      start,
      stop,
      exponent: exponent,
      splitCount: count,
      start0: false,
    ).ticks;
    return start > stop ? values.reversed.toList() : values;
  }
}
