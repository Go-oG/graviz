import 'dart:math' as math;

import 'package:d_util/d_util.dart' hide asNum;
import 'package:graviz_scale/graviz_scale.dart';

/// 将 DateTime 映射到连续数值位置的时间尺度
class TimeScale extends ContinuousScale<DateTime, num>
    implements ScaleIndexQuery {
  static const int _maxAxisUnitTicks = 2000;

  TimeUnit timeUnit;
  LabelAlign labelAlign;

  /// 两端各预留的时间单位数，允许小数。
  double outPadding;
  DateTime _start;
  DateTime _end;
  List<num> _sourceRange;
  late int _count;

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
  }) : _start = startTime,
       _end = endTime,
       _sourceRange = List.unmodifiable(range),
       super(domain: [startTime, endTime]);

  @override
  void rebuild() {
    if (outPadding < 0 || !outPadding.isFinite) {
      throw ArgumentError.value(outPadding, 'outPadding');
    }
    setDomain([_adjust(_start), _adjust(_end)]);
    setRange(_sourceRange);
    super.rebuild();
  }

  @override
  void prepareDomainAndRange() {
    super.prepareDomainAndRange();
    _count = startTime.diff(endTime, timeUnit) + 1;
    if (outPadding == 0) return;
    final delta =
        (range.last - range.first) * outPadding / (_count - 1 + 2 * outPadding);
    setRange([range.first + delta, range.last - delta]);
  }

  @override
  void update({
    List<DateTime>? domain,
    DateTime? startTime,
    DateTime? endTime,
    TimeUnit? timeUnit,
    LabelAlign? labelAlign,
    double? outPadding,
    bool? utc,
    String? mask,
    List<num>? range,
    num? unknown,
    bool? nice,
    bool? clamp,
    bool? round,
    Object Function(num t) Function(Object a, Object b)? interpolate,
    int? tickCount,
    TickMethod? tickMethod,
    TickMethod? niceTickMethod,
    List<BreakOptions>? breaks,
  }) {
    if (domain != null && domain.length != 2) {
      throw ArgumentError.value(domain, 'domain', 'Expected two dates');
    }
    _start = startTime ?? domain?.first ?? _start;
    _end = endTime ?? domain?.last ?? _end;
    if (range != null) _sourceRange = List.unmodifiable(range);
    if (timeUnit != null) this.timeUnit = timeUnit;
    if (labelAlign != null) this.labelAlign = labelAlign;
    if (outPadding != null) this.outPadding = outPadding;
    if (utc != null) this.utc = utc;
    if (mask != null) this.mask = mask;
    super.update(
      unknown: unknown,
      nice: nice,
      clamp: clamp,
      round: round,
      interpolate: interpolate,
      tickCount: tickCount,
      tickMethod: tickMethod,
      niceTickMethod: niceTickMethod,
      breaks: breaks,
    );
  }

  /// 创建时间和毫秒时间戳之间的变换
  @override
  List<ScaleTransform> chooseTransforms() => [
    (x) => (x as DateTime).millisecondsSinceEpoch,
    (x) => DateTime.fromMillisecondsSinceEpoch(asNum(x).round(), isUtc: utc),
  ];

  @override
  TickOption getTickOption() =>
      D3TimeTickOptions(interval: durationOfTimeUnit(timeUnit), utc: utc);

  @override
  num domainToTickValue(DateTime value) => value.millisecondsSinceEpoch;

  @override
  DateTime tickValueToDomain(num value) {
    return DateTime.fromMillisecondsSinceEpoch(value.round(), isUtc: utc);
  }

  String Function(DateTime) getFormatter() {
    final map = utc ? utcIntervalMap : localIntervalMap;
    return (d) {
      final time = utc ? d.toUtc() : d.toLocal();
      return formatDate(time, mask ?? chooseNiceTimeMask(time, map));
    };
  }

  @override
  AxisShowData computeShowData(AxisComputeOption options) {
    final queryRange = options.queryRange(isCategory: false);
    final data = <ScaleData>[];
    final values = _visibleTickValues(queryRange, options);
    for (final value in values) {
      final pos = map(value)?.toDouble();
      if (pos == null || !isNearRange(pos, queryRange)) continue;
      data.add(
        ScaleData(
          index: indexOfTime(value),
          allIndex: timeAllCount,
          pos: Normalized(pos.clamp(0.0, 1.0)),
          value: value,
        ),
      );
    }

    return indexedAxisResult(
      options,
      queryRange: queryRange,
      data: data,
      bands: bandsBetween(data),
    );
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
    return labelAt(index);
  }

  @override
  ScaleData tickAt(int index) => labelAt(index);

  @override
  ScaleData labelAt(int index) {
    RangeError.checkValueInInterval(index, 0, timeAllCount - 1, 'index');
    final time = timeOfIndex(index);
    return ScaleData(
      index: index,
      allIndex: timeAllCount,
      pos: Normalized(map(time)!.clamp(0.0, 1.0).toDouble()),
      band: null,
      value: time,
    );
  }

  @override
  ScaleType get scaleType => ScaleType.time;

  DateTime get startTime => domain.first;

  DateTime get endTime => domain.last;

  /// 按时间单位计算的总时间点数量
  int get timeAllCount => _count;

  /// 按索引获取对应时间点
  DateTime timeOfIndex(int index) =>
      startTime.plus(index * _timeDirection, timeUnit);

  /// 查询时间点对应的索引
  int indexOfTime(DateTime value) {
    final adjusted = _adjust(value);
    if (startTime.isAfter(endTime)
        ? adjusted.isAfter(startTime)
        : adjusted.isBefore(startTime)) {
      return 0;
    }
    final diff = startTime.diff(adjusted, timeUnit);
    return diff.clamp(0, timeAllCount - 1);
  }

  int get _timeDirection => startTime.isAfter(endTime) ? -1 : 1;

  /// 生成可见范围内的时间 tick，过密时自动降采样
  List<DateTime> _visibleTickValues(
    NormalizedRange queryRange,
    AxisComputeOption option,
  ) {
    final minPos = math.min(range.first, range.last);
    final maxPos = math.max(range.first, range.last);
    final begin =
        invert(queryRange.begin.value.clamp(minPos, maxPos)) ?? startTime;
    final end = invert(queryRange.end.value.clamp(minPos, maxPos)) ?? endTime;
    final lo = begin.isBefore(end) ? begin : end;
    final hi = begin.isBefore(end) ? end : begin;
    final span = hi.millisecondsSinceEpoch - lo.millisecondsSinceEpoch;
    if (span == 0) return [lo];
    final unitCount = lo.diff(hi, timeUnit) + 1;
    final visible = option.visibleRange.range;
    final count = option.splitCountFor(queryRange);
    final zoomed = visible < 1 && span < count * durationOfTimeUnit(timeUnit);
    final interval = option.interval;
    final fixed =
        interval != null &&
        interval.isFinite &&
        interval > 0 &&
        span / interval <= 10000;
    if (!zoomed &&
        !fixed &&
        unitCount <= _maxAxisUnitTicks &&
        tickMethod is D3TimeTickMethod) {
      // rangeTo 内部已对两端调用 startOf，细分刻度分支仍需使用原始时间
      return lo.rangeTo(hi, unit: timeUnit);
    }
    final tickOptions = D3TimeTickOptions(
      interval: fixed ? interval : null,
      utc: utc,
    );
    if (tickMethod is D3TimeTickMethod) {
      return d3Time(lo, hi, count, tickOptions.interval, utc);
    }
    return tickMethod
        .ticks(
          lo.millisecondsSinceEpoch,
          hi.millisecondsSinceEpoch,
          count,
          tickOptions,
        )
        .map(tickValueToDomain)
        .toList(growable: false);
  }

  DateTime _adjust(DateTime dt) =>
      (utc ? dt.toUtc() : dt.toLocal()).startOf(timeUnit);
}
