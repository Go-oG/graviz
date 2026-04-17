import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:graviz_scale/graviz_scale.dart';

/// 将 DateTime 映射到连续数值位置的时间尺度
class TimeScale extends ContinuousScale<DateTime, num> {
  static const int _maxAxisUnitTicks = 2000;

  final TimeUnit timeUnit;
  final LabelAlign labelAlign;
  final double outPadding;

  String? mask;
  bool utc;

  TimeScale({
    required DateTime startTime,
    required DateTime endTime,
    this.timeUnit = TimeUnit.day,
    this.labelAlign = LabelAlign.start,
    this.outPadding = 0,
    super.range = const [0, 1],
    super.unknown = double.nan,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    super.interpolate = ScaleUtils.createInterpolateValue,
    super.tickCount = 5,
    super.tickMethod = const D3TimeTickMethod(),
    super.niceTickMethod = const D3TimeNiceTickMethod(),
    this.mask,
    this.utc = false,
  }) : super(domain: [_adjust(startTime, timeUnit), _adjust(endTime, timeUnit)]);

  /// 创建时间和毫秒时间戳之间的变换
  @override
  List<ScaleTransform> chooseTransforms() => [
    (x) => (x as DateTime).millisecondsSinceEpoch,
    (x) => DateTime.fromMillisecondsSinceEpoch(asNum(x).round(), isUtc: utc),
  ];

  @override
  TickOption getTickOption() => D3TimeTickOptions(interval: durationOfTimeUnit(timeUnit), utc: utc);

  @override
  num domainToTickValue(DateTime value) => value.millisecondsSinceEpoch;

  @override
  DateTime tickValueToDomain(num value) {
    return DateTime.fromMillisecondsSinceEpoch(value.round(), isUtc: utc);
  }

  String Function(DateTime) getFormatter() {
    final map = utc ? utcIntervalMap : localIntervalMap;
    return (d) {
      final time = utc ? d.toUtc() : d;
      return formatDate(time, mask ?? chooseNiceTimeMask(time, map));
    };
  }

  @override
  AxisShowData computeShowData(AxisComputeOption options) {
    final queryRange = options.visibleRange;
    final data = <ScaleData>[];
    final values = _visibleTickValues(queryRange, options);
    for (final value in values) {
      final index = indexOfTime(value);
      final pos = mapDomainPosition(value);
      if (pos == null || !isNearRange(pos, queryRange)) continue;
      data.add(ScaleData(index: index, allIndex: timeAllCount, pos: Normalized(pos.clamp(0.0, 1.0)), value: value));
    }

    return indexedAxisResult(options, queryRange: queryRange, data: data, bands: bandsBetween(data));
  }

  @override
  ScaleData? labelAtPosition(Normalized pos) {
    if (timeAllCount <= 0) {
      return null;
    }
    final value = invert(pos.value);
    if (value == null) {
      return null;
    }
    final index = math.max(0, math.min(indexOfTime(value), timeAllCount - 1));
    final time = timeOfIndex(index);
    return ScaleData(
      index: index,
      allIndex: timeAllCount,
      pos: Normalized((mapDomainPosition(time) ?? pos.value).clamp(0.0, 1.0)),
      band: null,
      value: time,
    );
  }

  @override
  ScaleType get scaleType => ScaleType.time;

  DateTime get startTime => domain.first;

  DateTime get endTime => domain.last;

  /// 按时间单位计算的总时间点数量
  int get timeAllCount => math.max(1, startTime.diff(endTime, timeUnit) + 1);

  /// 按索引获取对应时间点
  DateTime timeOfIndex(int index) => startTime.plus(index * _timeDirection, timeUnit);

  /// 查询时间点对应的索引
  int indexOfTime(DateTime value) {
    final adjusted = _adjust(value, timeUnit);
    final diff = startTime.diff(adjusted, timeUnit);
    return diff.clamp(0, timeAllCount - 1);
  }

  int get _timeDirection => startTime.isAfter(endTime) ? -1 : 1;

  /// 生成可见范围内的时间 tick，过密时自动降采样
  List<DateTime> _visibleTickValues(NormalizedRange queryRange, AxisComputeOption option) {
    final begin = invert(queryRange.begin.value) ?? startTime;
    final end = invert(queryRange.end.value) ?? endTime;
    var lo = begin.isBefore(end) ? begin : end;
    var hi = begin.isBefore(end) ? end : begin;
    lo = _adjust(lo, timeUnit);
    hi = _adjust(hi, timeUnit);
    final unitCount = math.max(1, lo.diff(hi, timeUnit) + 1);
    if (unitCount <= _maxAxisUnitTicks) {
      return lo.rangeTo(hi, unit: timeUnit);
    }
    return d3Time(lo, hi, option.effectiveSplitCount, null, utc);
  }
}

/// 将时间对齐到指定时间单位的起点
DateTime _adjust(DateTime dt, TimeUnit unit) => dt.startOf(unit);
