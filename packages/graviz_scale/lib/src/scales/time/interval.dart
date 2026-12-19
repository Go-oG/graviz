import 'constant.dart';

class Interval {
  final int duration;
  final DateTime Function(DateTime date, [num? step]) floor;
  final DateTime Function(DateTime date, [num? step]) ceil;
  final List<DateTime> Function(
    DateTime start,
    DateTime stop,
    num step, [
    bool shouldAdjust,
  ])
  range;

  const Interval({
    required this.duration,
    required this.floor,
    required this.ceil,
    required this.range,
  });
}

abstract class Intervals {
  Intervals._();

  static final millisecond = _millisecond();
  static final second = _second();
  static final minute = _minute();
  static final hour = _hour();
  static final day = _day();
  static final week = _week();
  static final month = _month();
  static final year = _year();

  static final utcMillisecond = _millisecond(true);
  static final utcSecond = _second(true);
  static final utcMinute = _minute(true);
  static final utcHour = _hour(true);
  static final utcDay = _day(true);
  static final utcWeek = _week(true);
  static final utcMonth = _month(true);
  static final utcYear = _year(true);

  static Interval _millisecond([bool utc = false]) => createInterval(
    utc: utc,
    duration: 1,
    floorish: (d) => d.microsecond == 0
        ? d
        : d.subtract(Duration(microseconds: d.microsecond)),
    offset: (d, step) => d.add(Duration(milliseconds: step)),
    field: (d) => d.millisecondsSinceEpoch,
  );

  static Interval _second([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationSecond,
    floorish: (d) => d.subtract(
      Duration(milliseconds: d.millisecond, microseconds: d.microsecond),
    ),
    offset: (d, step) => d.add(Duration(seconds: step)),
    field: (d) => d.second,
  );

  static Interval _minute([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationMinute,
    floorish: (d) => d.subtract(
      Duration(
        seconds: d.second,
        milliseconds: d.millisecond,
        microseconds: d.microsecond,
      ),
    ),
    offset: (d, step) => d.add(Duration(minutes: step)),
    field: (d) => d.minute,
  );

  static Interval _hour([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationHour,
    floorish: (d) => d.subtract(
      Duration(
        minutes: d.minute,
        seconds: d.second,
        milliseconds: d.millisecond,
        microseconds: d.microsecond,
      ),
    ),
    offset: (d, step) => d.add(Duration(hours: step)),
    field: (d) => d.hour,
  );

  static DateTime _date(bool utc, int year, [int month = 1, int day = 1]) =>
      utc ? DateTime.utc(year, month, day) : DateTime(year, month, day);

  static Interval _day([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationDay,
    floorish: (d) => _date(utc, d.year, d.month, d.day),
    offset: (d, step) => _date(utc, d.year, d.month, d.day + step),
    field: (d) => d.day - 1,
  );

  static Interval _month([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationMonth,
    floorish: (d) => _date(utc, d.year, d.month),
    offset: (d, step) => _date(utc, d.year, d.month + step),
    field: (d) => d.month - 1,
  );

  static Interval _week([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationWeek,
    floorish: (d) => _date(utc, d.year, d.month, d.day - d.weekday % 7),
    offset: (d, step) => _date(utc, d.year, d.month, d.day + 7 * step),
    field: (d) => (d.day - 1) ~/ 7,
  );

  static Interval _year([bool utc = false]) => createInterval(
    utc: utc,
    duration: durationYear,
    floorish: (d) => _date(utc, d.year),
    offset: (d, step) => _date(utc, d.year + step),
    field: (d) => d.year,
  );

  /// 只在入口转换时区，后续运算始终使用同一时区的日历字段。
  static Interval createInterval({
    required int duration,
    required DateTime Function(DateTime d) floorish,
    required DateTime Function(DateTime d, int step) offset,
    required int Function(DateTime d) field,
    bool? utc,
  }) {
    int stride(num step) {
      if (!step.isFinite || step < 1) {
        throw ArgumentError.value(step, 'step', 'Expected a positive step');
      }
      return step.floor();
    }

    DateTime floor(DateTime date, [num? step]) {
      final d = floorish(
        utc == null
            ? date
            : utc
            ? date.toUtc()
            : date.toLocal(),
      );
      if (step == null || step == 1) return d;
      final delta = field(d) % stride(step);
      return delta == 0 ? d : offset(d, -delta);
    }

    DateTime advance(DateTime date, int step) {
      final next = offset(date, step);
      // 内置的日历偏移量直接生成对齐的时间，自定义间隔仍需调用 floorish。
      return utc == null ? floorish(next) : next;
    }

    DateTime ceil(DateTime date, [num? step]) {
      final d = floor(date, step);
      return d.isBefore(date) ? advance(d, stride(step ?? 1)) : d;
    }

    List<DateTime> range(
      DateTime start,
      DateTime stop,
      num step, [
      bool shouldAdjust = false,
    ]) {
      final ticks = <DateTime>[];
      final increment = stride(step);
      var t = ceil(start, shouldAdjust ? increment : null);
      while (t.isBefore(stop)) {
        ticks.add(t);
        final next = advance(t, increment);
        if (!next.isAfter(t)) throw StateError('Interval must advance');
        t = next;
      }
      return ticks;
    }

    return Interval(duration: duration, floor: floor, ceil: ceil, range: range);
  }
}
