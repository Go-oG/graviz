import 'dart:math' as math;

import 'tick_method.dart';
import 'tick_steps.dart';
import '../utils.dart';
import '../scales/time/interval.dart';
import '../scales/time/interval_map.dart';

/// D3 时间 tick 配置
class D3TimeTickOptions implements TickOption {
  /// 固定时间间隔毫秒数
  final num? interval;

  /// 是否使用 UTC 时间间隔
  final bool utc;

  const D3TimeTickOptions({this.interval, this.utc = false});
}

/// D3 风格时间 tick 生成算法
class D3TimeTickMethod implements TickMethod {
  const D3TimeTickMethod();

  @override
  List<num> ticks(num min, num max, [int? count = 5, TickOption? options]) {
    final timeOptions = options is D3TimeTickOptions
        ? options
        : const D3TimeTickOptions();
    return d3Time(
      _dateFromTickValue(min, timeOptions.utc),
      _dateFromTickValue(max, timeOptions.utc),
      count,
      timeOptions.interval,
      timeOptions.utc,
    ).map((date) => date.millisecondsSinceEpoch).toList();
  }
}

/// D3 风格时间 nice domain 生成算法
class D3TimeNiceTickMethod implements TickMethod {
  const D3TimeNiceTickMethod();

  @override
  List<num> ticks(num min, num max, [int? count = 5, TickOption? options]) {
    final timeOptions = options is D3TimeTickOptions
        ? options
        : const D3TimeTickOptions();
    return d3TimeNice(
      _dateFromTickValue(min, timeOptions.utc),
      _dateFromTickValue(max, timeOptions.utc),
      count,
      timeOptions.interval,
      timeOptions.utc,
    ).map((date) => date.millisecondsSinceEpoch).toList();
  }
}

DateTime _dateFromTickValue(num value, bool utc) {
  return DateTime.fromMillisecondsSinceEpoch(value.round(), isUtc: utc);
}

/// 生成 D3 风格时间 tick 列表
List<DateTime> d3Time(
  DateTime min,
  DateTime max, [
  int? count = 5,
  num? interval,
  bool utc = false,
  Object? _,
]) {
  final reverse = min.isAfter(max);
  final lo = reverse ? max : min;
  final hi = reverse ? min : max;
  final found = findTickInterval(lo, hi, count, interval, utc == true);
  final ticks = found.interval.range(
    lo,
    DateTime.fromMillisecondsSinceEpoch(
      hi.millisecondsSinceEpoch + 1,
      isUtc: hi.isUtc,
    ),
    found.step,
    true,
  );
  return reverse ? ticks.reversed.toList() : ticks;
}

/// 生成 D3 风格时间 nice 起止值
List<DateTime> d3TimeNice(
  DateTime min,
  DateTime max, [
  int? count = 5,
  num? interval,
  bool utc = false,
  Object? _,
]) {
  final reverse = min.isAfter(max);
  final lo = reverse ? max : min;
  final hi = reverse ? min : max;
  final found = findTickInterval(lo, hi, count, interval, utc == true);
  final domain = [
    found.interval.floor(lo, found.step),
    found.interval.ceil(hi, found.step),
  ];
  return reverse ? domain.reversed.toList() : domain;
}

final _utcChoices = _choices(utcIntervalMap);
final _localChoices = _choices(localIntervalMap);

List<TickIntervalChoice> _choices(IntervalMap intervalMap) =>
    <TickIntervalChoice>[
      TickIntervalChoice(intervalMap.second, 1),
      TickIntervalChoice(intervalMap.second, 5),
      TickIntervalChoice(intervalMap.second, 15),
      TickIntervalChoice(intervalMap.second, 30),
      TickIntervalChoice(intervalMap.minute, 1),
      TickIntervalChoice(intervalMap.minute, 5),
      TickIntervalChoice(intervalMap.minute, 15),
      TickIntervalChoice(intervalMap.minute, 30),
      TickIntervalChoice(intervalMap.hour, 1),
      TickIntervalChoice(intervalMap.hour, 3),
      TickIntervalChoice(intervalMap.hour, 6),
      TickIntervalChoice(intervalMap.hour, 12),
      TickIntervalChoice(intervalMap.day, 1),
      TickIntervalChoice(intervalMap.day, 2),
      TickIntervalChoice(intervalMap.week, 1),
      TickIntervalChoice(intervalMap.month, 1),
      TickIntervalChoice(intervalMap.month, 3),
      TickIntervalChoice(intervalMap.year, 1),
    ];

/// 根据时间跨度和期望数量选择合适的时间间隔
TickIntervalChoice findTickInterval(
  DateTime start,
  DateTime stop,
  int? count,
  num? interval,
  bool? utc,
) {
  final intervalMap = utc == true ? utcIntervalMap : localIntervalMap;
  final tickIntervals = utc == true ? _utcChoices : _localChoices;
  final lo = start.millisecondsSinceEpoch;
  final hi = stop.millisecondsSinceEpoch;
  num getter(Object entry) {
    final item = entry as TickIntervalChoice;
    return item.interval.duration * item.step;
  }

  if (interval != null && (!interval.isFinite || interval <= 0)) {
    throw ArgumentError.value(interval, 'interval');
  }
  final span = (hi - lo).abs();
  final targetCount = interval == null
      ? math.max(1, count ?? 5)
      : math.max(1, (span / interval).round());
  final targetInterval = interval ?? span / targetCount;
  final i = ScaleUtils.bisect(
    tickIntervals,
    targetInterval,
    0,
    tickIntervals.length,
    getter,
  );
  if (i == tickIntervals.length) {
    if (targetInterval == intervalMap.year.duration) return tickIntervals.last;
    final step = interval == null
        ? TickSteps.tickStep(0, span / intervalMap.year.duration, targetCount)
        : (interval / intervalMap.year.duration).ceil();
    return TickIntervalChoice(intervalMap.year, math.max(1, step));
  }
  if (i != 0) {
    final closeToLow =
        targetInterval / getter(tickIntervals[i - 1]) <
        getter(tickIntervals[i]) / targetInterval;
    final match = closeToLow ? tickIntervals[i - 1] : tickIntervals[i];
    final step = interval != null
        ? (interval / match.interval.duration).ceil()
        : match.step;
    return step == match.step
        ? match
        : TickIntervalChoice(match.interval, step);
  }
  final step = math.max(
    interval ?? TickSteps.tickStep(0, span, targetCount),
    1,
  );
  return TickIntervalChoice(intervalMap.millisecond, step);
}

/// 根据时间粒度选择合适的格式化掩码
String chooseNiceTimeMask(DateTime date, IntervalMap intervalMap) {
  if (intervalMap.second.floor(date).isBefore(date)) return '.SSS';
  if (intervalMap.minute.floor(date).isBefore(date)) return ':ss';
  if (intervalMap.hour.floor(date).isBefore(date)) return 'HH:mm';
  if (intervalMap.day.floor(date).isBefore(date)) return 'HH';
  if (intervalMap.month.floor(date).isBefore(date)) {
    if (intervalMap.week.floor(date).isBefore(date)) return 'MMM DD';
    return 'EEE DD';
  }
  if (intervalMap.year.floor(date).isBefore(date)) return 'MMMM';
  return 'YYYY';
}

/// 时间 tick 间隔和步长的选择结果
class TickIntervalChoice {
  final Interval interval;
  final num step;

  const TickIntervalChoice(this.interval, this.step);
}
