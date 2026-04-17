import 'interval.dart';

/// 按时间粒度组织的间隔集合
class IntervalMap {
  final Interval millisecond;
  final Interval second;
  final Interval minute;
  final Interval hour;
  final Interval day;
  final Interval week;
  final Interval month;
  final Interval year;

  const IntervalMap({
    required this.millisecond,
    required this.second,
    required this.minute,
    required this.hour,
    required this.day,
    required this.week,
    required this.month,
    required this.year,
  });
}

final localIntervalMap = IntervalMap(
  millisecond: Intervals.millisecond,
  second: Intervals.second,
  minute: Intervals.minute,
  hour: Intervals.hour,
  day: Intervals.day,
  week: Intervals.week,
  month: Intervals.month,
  year: Intervals.year,
);
final utcIntervalMap = IntervalMap(
  millisecond: Intervals.utcMillisecond,
  second: Intervals.utcSecond,
  minute: Intervals.utcMinute,
  hour: Intervals.utcHour,
  day: Intervals.utcDay,
  week: Intervals.utcWeek,
  month: Intervals.utcMonth,
  year: Intervals.utcYear,
);
