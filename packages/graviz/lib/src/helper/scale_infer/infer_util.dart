import 'package:graviz/graviz.dart';

/// 单遍扫描值域得到的类型与极值统计，避免为连续尺度重复拷贝和排序
final class DomainStats {
  final int count;
  final int numberCount;
  final int finiteNumberCount;
  final int positiveFiniteNumberCount;
  final int timeCount;
  final int stringCount;
  final int otherCount;
  final DataType dataType;
  final bool hasOrdinalValue;
  final bool hasDateTime;
  final double minNum;
  final double maxNum;
  final double minPositiveNum;
  final double maxPositiveNum;
  final DateTime? minTime;
  final DateTime? maxTime;

  const DomainStats({
    required this.count,
    required this.numberCount,
    required this.finiteNumberCount,
    required this.positiveFiniteNumberCount,
    required this.timeCount,
    required this.stringCount,
    required this.otherCount,
    required this.dataType,
    required this.hasOrdinalValue,
    required this.hasDateTime,
    required this.minNum,
    required this.maxNum,
    required this.minPositiveNum,
    required this.maxPositiveNum,
    required this.minTime,
    required this.maxTime,
  });

  bool get isEmpty => count == 0;

  bool get isNotEmpty => count > 0;

  /// 是否全部为 num（允许跳过非有限数，但拒绝 String/其他类型）且至少包含一个有限数值
  bool get isStrictNumeric => count > 0 && numberCount == count && finiteNumberCount > 0;

  /// 是否全部为 DateTime 且非空
  bool get isStrictTime => count > 0 && timeCount == count && minTime != null && maxTime != null;
}

/// Scale 推断共享工具
abstract final class InferUtil {
  InferUtil._();

  /// 无中间列表分配地遍历并展平值域元素
  static void forEachFlatDomain(Iterable<Object> source, void Function(Object value) visit) {
    for (final item in source) {
      if (item is Iterable) {
        _visitNested(item, visit);
      } else {
        visit(item);
      }
    }
  }

  static void _visitNested(Iterable<Object?> iterable, void Function(Object value) visit) {
    for (final item in iterable) {
      if (item == null) {
        continue;
      }
      if (item is Iterable) {
        _visitNested(item, visit);
      } else {
        visit(item);
      }
    }
  }

  /// 单遍统计值域的数据类型、分类标志与数值/时间极值
  static DomainStats inspectDomains(Iterable<Object> source) {
    var count = 0;
    var numberCount = 0;
    var finiteNumberCount = 0;
    var positiveFiniteNumberCount = 0;
    var timeCount = 0;
    var stringCount = 0;
    var otherCount = 0;

    var numberFirst = -1;
    var timeFirst = -1;
    var stringFirst = -1;
    var otherFirst = -1;

    var hasOrdinalValue = false;
    var hasDateTime = false;

    var minNum = double.infinity;
    var maxNum = double.negativeInfinity;
    var minPositiveNum = double.infinity;
    var maxPositiveNum = double.negativeInfinity;
    DateTime? minTime;
    DateTime? maxTime;
    var minTimeMicros = 0;
    var maxTimeMicros = 0;

    void visit(Object value) {
      final index = count;
      count++;
      if (value is num) {
        numberCount++;
        if (numberFirst < 0) numberFirst = index;
        final d = value.toDouble();
        if (d.isFinite) {
          finiteNumberCount++;
          if (d < minNum) minNum = d;
          if (d > maxNum) maxNum = d;
          if (d > 0) {
            positiveFiniteNumberCount++;
            if (d < minPositiveNum) minPositiveNum = d;
            if (d > maxPositiveNum) maxPositiveNum = d;
          }
        }
      } else if (value is DateTime) {
        timeCount++;
        if (timeFirst < 0) timeFirst = index;
        hasDateTime = true;
        final micros = value.microsecondsSinceEpoch;
        if (minTime == null || micros < minTimeMicros) {
          minTime = value;
          minTimeMicros = micros;
        }
        if (maxTime == null || micros > maxTimeMicros) {
          maxTime = value;
          maxTimeMicros = micros;
        }
      } else if (value is String) {
        stringCount++;
        if (stringFirst < 0) stringFirst = index;
        hasOrdinalValue = true;
      } else {
        otherCount++;
        if (otherFirst < 0) otherFirst = index;
        if (value is bool) {
          hasOrdinalValue = true;
        }
      }
    }

    forEachFlatDomain(source, visit);

    final dataType = _resolveDominantType(
      count: count,
      numberCount: numberCount,
      timeCount: timeCount,
      stringCount: stringCount,
      otherCount: otherCount,
      numberFirst: numberFirst,
      timeFirst: timeFirst,
      stringFirst: stringFirst,
      otherFirst: otherFirst,
    );

    return DomainStats(
      count: count,
      numberCount: numberCount,
      finiteNumberCount: finiteNumberCount,
      positiveFiniteNumberCount: positiveFiniteNumberCount,
      timeCount: timeCount,
      stringCount: stringCount,
      otherCount: otherCount,
      dataType: dataType,
      hasOrdinalValue: hasOrdinalValue,
      hasDateTime: hasDateTime,
      minNum: minNum,
      maxNum: maxNum,
      minPositiveNum: minPositiveNum,
      maxPositiveNum: maxPositiveNum,
      minTime: minTime,
      maxTime: maxTime,
    );
  }

  /// 解析尺度使用的值域，显式 domain 优先
  static UniqueList<Object> resolveDomains(Iterable<Object> rawDomains, ScaleSpec spec, {required bool sort}) {
    final source = spec.domains.isNotEmpty ? spec.domains : rawDomains;
    if (!sort || !spec.sortDomain) {
      final result = UniqueList<Object>();
      forEachFlatDomain(source, result.add);
      return result;
    }

    final seen = <Object>{};
    final uniqueValues = <Object>[];
    forEachFlatDomain(source, (value) {
      if (seen.add(value)) {
        uniqueValues.add(value);
      }
    });
    sortDomainsIfNeed(uniqueValues, spec);
    return UniqueList<Object>()..addAll(uniqueValues);
  }

  /// 根据 ScaleSpec 配置排序值域
  static void sortDomainsIfNeed(List<Object> domains, ScaleSpec spec) {
    if (!spec.sortDomain) {
      return;
    }
    domains.sort((a, b) => CompareUtil.compareObj(a, b, reverse: spec.reverseDomain));
  }

  static bool shouldReverseSortedDomain(ScaleSpec spec) => spec.sortDomain && spec.reverseDomain;

  static List<T> sortRangeIfNeed<T>(T start, T end, ScaleSpec spec) {
    if (shouldReverseSortedDomain(spec)) {
      return [end, start];
    }
    return [start, end];
  }

  /// 将离散范围列表匹配到值域数量
  static List<V> fitDiscreteRanges<V>(int domainCount, List<V> ranges) {
    if (domainCount <= 0) {
      return <V>[];
    }
    if (ranges.isEmpty) {
      throw ArgumentError('ranges can not be empty');
    }
    if (ranges.length == domainCount) {
      return ranges;
    }
    if (ranges.length > domainCount) {
      return ranges.sublist(0, domainCount);
    }
    return List<V>.generate(domainCount, (i) => ranges[i % ranges.length], growable: false);
  }

  /// 归一化分段停靠点，并校验它们是否匹配 [rangeCount]
  static List<double> adjustStops(List<double>? stops, int rangeCount) {
    if (rangeCount < 2) {
      throw ArgumentError('rangeCount must >= 2');
    }
    if (stops != null && stops.isNotEmpty) {
      if (stops.length != rangeCount) {
        throw ArgumentError('stops length must equal ranges length');
      }
      if (stops.first != 0 || stops.last != 1) {
        throw ArgumentError('stops.first must be 0 and stops.last must be 1');
      }
      var prev = stops.first;
      if (!prev.isFinite) {
        throw ArgumentError('stops must be finite');
      }
      for (var i = 1; i < stops.length; i++) {
        final current = stops[i];
        if (!current.isFinite) {
          throw ArgumentError('stops must be finite');
        }
        if (current < prev) {
          throw ArgumentError('stops must be non-decreasing');
        }
        prev = current;
      }
      return List<double>.unmodifiable(stops);
    }

    return List<double>.generate(rangeCount, (i) => i / (rangeCount - 1), growable: false);
  }

  /// 将连续值域严格转换为插值尺度使用的有限 double（拒绝数字字符串，跳过非有限数）
  static List<double>? tryToContinuousValues(List<Object> domains, DataType dataType) {
    if (dataType.isTime) {
      final values = <double>[];
      for (final domain in domains) {
        if (domain is! DateTime) {
          return null;
        }
        values.add(domain.millisecondsSinceEpoch.toDouble());
      }
      return values.isEmpty ? null : values;
    }
    if (dataType.isNumber) {
      final values = <double>[];
      for (final domain in domains) {
        if (domain is! num) {
          return null;
        }
        final d = domain.toDouble();
        if (d.isFinite) {
          values.add(d);
        }
      }
      return values.isEmpty ? null : values;
    }
    return null;
  }

  /// 直接从单遍统计结果提取连续值域边界，避免为连续尺度分配中间 `List<double>`
  static Range<double>? tryContinuousRangeFromStats(DomainStats stats, DataType dataType, {required bool start0}) {
    if (dataType.isTime) {
      if (!stats.isStrictTime) {
        return null;
      }
      return normalizeNumberBounds(
        stats.minTime!.millisecondsSinceEpoch.toDouble(),
        stats.maxTime!.millisecondsSinceEpoch.toDouble(),
        start0: start0,
      );
    }
    if (dataType.isNumber) {
      if (!stats.isStrictNumeric) {
        return null;
      }
      return normalizeNumberBounds(stats.minNum, stats.maxNum, start0: start0);
    }
    return null;
  }

  /// 严格提取有限数值列表（用于 quantile/threshold，保留原始频次且不解析数字字符串）
  static List<double>? tryExtractStrictNumericValues(Iterable<Object> source, {bool allowDateTime = true}) {
    final values = <double>[];
    var valid = true;
    forEachFlatDomain(source, (domain) {
      if (!valid) {
        return;
      }
      if (domain is num) {
        final d = domain.toDouble();
        if (d.isFinite) {
          values.add(d);
        }
      } else if (allowDateTime && domain is DateTime) {
        values.add(domain.millisecondsSinceEpoch.toDouble());
      } else {
        valid = false;
      }
    });
    if (!valid || values.isEmpty) {
      return null;
    }
    return values;
  }

  /// 仅保留插值视觉尺度支持的连续尺度类型
  static ScaleType adjustContinuousScaleType(ScaleType? type) {
    if (type == ScaleType.log || type == ScaleType.power) {
      return type!;
    }
    return ScaleType.linear;
  }

  /// 判断对数尺度的归一化边界是否合法（有限、非零且同号）
  static bool isValidLogBounds(double domainMin, double domainMax) {
    if (!domainMin.isFinite || !domainMax.isFinite) {
      return false;
    }
    if (domainMin == 0 || domainMax == 0) {
      return false;
    }
    return (domainMin > 0 && domainMax > 0) || (domainMin < 0 && domainMax < 0);
  }

  /// 将数值连续值域归一化为非空的最小/最大值对
  /// 单值值域会被扩展，当尺度语义需要基线时，值域可以选择包含 0
  static Range<double> normalizeNumber(List<double> values, {required bool start0}) {
    if (values.isEmpty) {
      throw ArgumentError('numeric domain can not be empty');
    }

    var minValue = double.infinity;
    var maxValue = double.negativeInfinity;
    var hasFinite = false;
    for (final v in values) {
      if (!v.isFinite) {
        continue;
      }
      hasFinite = true;
      if (v < minValue) minValue = v;
      if (v > maxValue) maxValue = v;
    }
    if (!hasFinite) {
      throw ArgumentError('numeric domain must contain finite values');
    }
    return normalizeNumberBounds(minValue, maxValue, start0: start0);
  }

  /// 将数值极值对归一化为有效递增区间（保证 start < end 且包含原值）
  static Range<double> normalizeNumberBounds(double minValue, double maxValue, {required bool start0}) {
    if (!minValue.isFinite || !maxValue.isFinite) {
      throw ArgumentError('numeric domain bounds must be finite');
    }
    if (minValue > maxValue) {
      final tmp = minValue;
      minValue = maxValue;
      maxValue = tmp;
    }
    if (start0) {
      if (minValue > 0) {
        minValue = 0;
      } else if (maxValue < 0) {
        maxValue = 0;
      }
    }
    if (minValue == maxValue) {
      final v = minValue;
      final delta = v == 0 ? 1.0 : v.abs() * 0.5;
      if (start0) {
        minValue = v < 0 ? v - delta : 0.0;
        maxValue = v > 0 ? v + delta : (v == 0 ? 1.0 : 0.0);
      } else {
        minValue = v - delta;
        maxValue = v + delta;
      }
    }
    return Range(minValue, maxValue);
  }

  /// 根据时间范围和期望分割数推断合适的时间单位
  static TimeUnit inferTimeUnit(DateTime start, DateTime end, ScaleSpec spec) {
    final timeUnit = spec.timeUnit;
    if (timeUnit != null) {
      return timeUnit;
    }
    if (start.isAtSameMomentAs(end)) {
      return TimeUnit.day;
    }

    final splitCount = spec.splitCount <= 0 ? 5 : spec.splitCount;
    final step = start.duration(end).inMilliseconds / splitCount;
    if (step >= durationYear) return TimeUnit.year;
    if (step >= durationMonth * 3) return TimeUnit.quarter;
    if (step >= durationMonth) return TimeUnit.month;
    if (step >= durationWeek) return TimeUnit.week;
    if (step >= durationDay) return TimeUnit.day;
    if (step >= durationHour) return TimeUnit.hour;
    if (step >= durationMinute) return TimeUnit.minute;
    if (step >= durationSecond) return TimeUnit.second;
    return TimeUnit.millisecond;
  }

  /// 尝试将时间值域归一化为最小/最大值对
  static ({DateTime start, DateTime end, TimeUnit unit})? tryNormalizeTimeValues(
    Iterable<DateTime> values,
    ScaleSpec spec,
  ) {
    DateTime? minValue;
    DateTime? maxValue;
    var minMicros = 0;
    var maxMicros = 0;
    for (final value in values) {
      final micros = value.microsecondsSinceEpoch;
      if (minValue == null || micros < minMicros) {
        minValue = value;
        minMicros = micros;
      }
      if (maxValue == null || micros > maxMicros) {
        maxValue = value;
        maxMicros = micros;
      }
    }
    if (minValue == null || maxValue == null) {
      return null;
    }
    return normalizeTimeBounds(minValue, maxValue, spec);
  }

  /// 将时间值域归一化为最小/最大值对，并保证对齐到 [TimeUnit] 后至少有一个有效时间单位跨度
  static ({DateTime start, DateTime end, TimeUnit unit}) normalizeTimeValues(List<DateTime> values, ScaleSpec spec) {
    final result = tryNormalizeTimeValues(values, spec);
    if (result == null) {
      throw ArgumentError('time domain can not be empty');
    }
    return result;
  }

  /// 将时间极值对归一化为对齐 [TimeUnit] 后的非零跨度区间
  static ({DateTime start, DateTime end, TimeUnit unit}) normalizeTimeBounds(
    DateTime minValue,
    DateTime maxValue,
    ScaleSpec spec,
  ) {
    var start = minValue;
    var end = maxValue;
    if (start.microsecondsSinceEpoch > end.microsecondsSinceEpoch) {
      final tmp = start;
      start = end;
      end = tmp;
    }
    final timeUnit = inferTimeUnit(start, end, spec);
    final adjustedStart = start.startOf(timeUnit);
    var adjustedEnd = end.startOf(timeUnit);
    if (!adjustedEnd.isAfter(adjustedStart)) {
      adjustedEnd = adjustedStart.plus(1, timeUnit);
    }
    return (start: adjustedStart, end: adjustedEnd, unit: timeUnit);
  }

  /// 按主类型推断值域数据类型，平票时优先选择参与平票的类型中最早出现者
  static DataType inferDataType(Iterable<Object> domains) {
    if (domains.isEmpty) {
      return DataType.other;
    }
    var count = 0;
    var numberCount = 0;
    var timeCount = 0;
    var stringCount = 0;
    var otherCount = 0;
    var numberFirst = -1;
    var timeFirst = -1;
    var stringFirst = -1;
    var otherFirst = -1;

    for (final value in domains) {
      final index = count;
      count++;
      if (value is num) {
        numberCount++;
        if (numberFirst < 0) numberFirst = index;
      } else if (value is DateTime) {
        timeCount++;
        if (timeFirst < 0) timeFirst = index;
      } else if (value is String) {
        stringCount++;
        if (stringFirst < 0) stringFirst = index;
      } else {
        otherCount++;
        if (otherFirst < 0) otherFirst = index;
      }
    }

    return _resolveDominantType(
      count: count,
      numberCount: numberCount,
      timeCount: timeCount,
      stringCount: stringCount,
      otherCount: otherCount,
      numberFirst: numberFirst,
      timeFirst: timeFirst,
      stringFirst: stringFirst,
      otherFirst: otherFirst,
    );
  }

  static DataType _resolveDominantType({
    required int count,
    required int numberCount,
    required int timeCount,
    required int stringCount,
    required int otherCount,
    required int numberFirst,
    required int timeFirst,
    required int stringFirst,
    required int otherFirst,
  }) {
    if (count == 0) {
      return DataType.other;
    }
    var maxCount = numberCount;
    if (timeCount > maxCount) maxCount = timeCount;
    if (stringCount > maxCount) maxCount = stringCount;
    if (otherCount > maxCount) maxCount = otherCount;

    var bestType = DataType.other;
    var bestFirst = count + 1;
    if (numberCount == maxCount && numberFirst >= 0 && numberFirst < bestFirst) {
      bestFirst = numberFirst;
      bestType = DataType.number;
    }
    if (timeCount == maxCount && timeFirst >= 0 && timeFirst < bestFirst) {
      bestFirst = timeFirst;
      bestType = DataType.time;
    }
    if (stringCount == maxCount && stringFirst >= 0 && stringFirst < bestFirst) {
      bestFirst = stringFirst;
      bestType = DataType.string;
    }
    if (otherCount == maxCount && otherFirst >= 0 && otherFirst < bestFirst) {
      bestFirst = otherFirst;
      bestType = DataType.other;
    }
    return bestType;
  }

  static bool hasOrdinalValue(Iterable<Object> values) => values.any((e) => e is String || e is bool);

  static bool hasDateTime(Iterable<Object> values) => values.any((e) => e is DateTime);
}
