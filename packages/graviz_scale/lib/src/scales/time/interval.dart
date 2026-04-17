import 'constant.dart';

class Interval {
  final int duration;
  final DateTime Function(DateTime date, [num? step]) floor;
  final DateTime Function(DateTime date, [num? step]) ceil;
  final List<DateTime> Function(DateTime start, DateTime stop, num step, [bool shouldAdjust]) range;

  const Interval({required this.duration, required this.floor, required this.ceil, required this.range});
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

  static DateTime _dt(
    DateTime d,
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
    int second = 0,
    int millisecond = 0,
  ]) {
    return d.isUtc
        ? DateTime.utc(year, month, day, hour, minute, second, millisecond)
        : DateTime(year, month, day, hour, minute, second, millisecond);
  }

  static Interval _millisecond([bool utc = false]) => createInterval(
    duration: 1,
    floorish: (d) => d,
    offset: (d, step) => DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch + step, isUtc: d.isUtc),
    field: (d) => d.millisecondsSinceEpoch,
  );

  static Interval _second([bool utc = false]) => createInterval(
    duration: durationSecond,
    floorish: (d) => _dt(
      d,
      utc ? d.toUtc().year : d.year,
      utc ? d.toUtc().month : d.month,
      utc ? d.toUtc().day : d.day,
      utc ? d.toUtc().hour : d.hour,
      utc ? d.toUtc().minute : d.minute,
      utc ? d.toUtc().second : d.second,
    ),
    offset: (d, step) =>
        DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch + durationSecond * step, isUtc: d.isUtc),
    field: (d) => utc ? d.toUtc().second : d.second,
  );

  static Interval _minute([bool utc = false]) => createInterval(
    duration: durationMinute,
    floorish: (d) => _dt(
      d,
      utc ? d.toUtc().year : d.year,
      utc ? d.toUtc().month : d.month,
      utc ? d.toUtc().day : d.day,
      utc ? d.toUtc().hour : d.hour,
      utc ? d.toUtc().minute : d.minute,
    ),
    offset: (d, step) =>
        DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch + durationMinute * step, isUtc: d.isUtc),
    field: (d) => utc ? d.toUtc().minute : d.minute,
  );

  static Interval _hour([bool utc = false]) => createInterval(
    duration: durationHour,
    floorish: (d) => _dt(
      d,
      utc ? d.toUtc().year : d.year,
      utc ? d.toUtc().month : d.month,
      utc ? d.toUtc().day : d.day,
      utc ? d.toUtc().hour : d.hour,
    ),
    offset: (d, step) =>
        DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch + durationHour * step, isUtc: d.isUtc),
    field: (d) => utc ? d.toUtc().hour : d.hour,
  );

  static Interval _day([bool utc = false]) => createInterval(
    duration: durationDay,
    floorish: (d) =>
        _dt(d, utc ? d.toUtc().year : d.year, utc ? d.toUtc().month : d.month, utc ? d.toUtc().day : d.day, 0, 0, 0, 0),
    offset: (d, step) => _dt(
      d,
      utc ? d.toUtc().year : d.year,
      utc ? d.toUtc().month : d.month,
      (utc ? d.toUtc().day : d.day) + step,
      utc ? d.toUtc().hour : d.hour,
      utc ? d.toUtc().minute : d.minute,
      utc ? d.toUtc().second : d.second,
      utc ? d.toUtc().millisecond : d.millisecond,
    ),
    field: (d) => (utc ? d.toUtc().day : d.day) - 1,
  );

  static Interval _month([bool utc = false]) => createInterval(
    duration: durationMonth,
    floorish: (d) => _dt(d, utc ? d.toUtc().year : d.year, utc ? d.toUtc().month : d.month, 1, 0, 0, 0, 0),
    offset: (d, step) => _dt(
      d,
      utc ? d.toUtc().year : d.year,
      (utc ? d.toUtc().month : d.month) + step,
      utc ? d.toUtc().day : d.day,
      utc ? d.toUtc().hour : d.hour,
      utc ? d.toUtc().minute : d.minute,
      utc ? d.toUtc().second : d.second,
      utc ? d.toUtc().millisecond : d.millisecond,
    ),
    field: (d) => (utc ? d.toUtc().month : d.month) - 1,
  );

  static Interval _week([bool utc = false]) {
    late Interval monthInterval;
    monthInterval = _month(utc);
    return createInterval(
      duration: durationWeek,
      floorish: (d) {
        final dayOfWeek = utc ? d.toUtc().weekday % 7 : d.weekday % 7;
        final base = utc ? d.toUtc() : d;
        return _dt(d, base.year, base.month, base.day - dayOfWeek, 0, 0, 0, 0);
      },
      offset: (d, step) =>
          DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch + durationWeek * step, isUtc: d.isUtc),
      field: (d) {
        final start = monthInterval.floor(d);
        return ((d.millisecondsSinceEpoch - start.millisecondsSinceEpoch) / durationWeek).floor();
      },
    );
  }

  static Interval _year([bool utc = false]) => createInterval(
    duration: durationYear,
    floorish: (d) => _dt(d, utc ? d.toUtc().year : d.year, 1, 1, 0, 0, 0, 0),
    offset: (d, step) => _dt(
      d,
      (utc ? d.toUtc().year : d.year) + step,
      utc ? d.toUtc().month : d.month,
      utc ? d.toUtc().day : d.day,
      utc ? d.toUtc().hour : d.hour,
      utc ? d.toUtc().minute : d.minute,
      utc ? d.toUtc().second : d.second,
      utc ? d.toUtc().millisecond : d.millisecond,
    ),
    field: (d) => utc ? d.toUtc().year : d.year,
  );

  /// 创建可 floor、ceil 和 range 的时间间隔
  static Interval createInterval({
    required int duration,
    required DateTime Function(DateTime d) floorish,
    required DateTime Function(DateTime d, int step) offset,
    required int Function(DateTime d) field,
  }) {
    DateTime adjust(DateTime date, num step) {
      var d = date;
      var i = step.floor();
      while (i != 0 && field(d) % step != 0) {
        d = offset(d, -1);
        i -= 1;
      }
      return d;
    }

    DateTime floor(DateTime date, [num? step]) {
      var d = _copy(date);
      if (step != null) d = adjust(d, step);
      return floorish(d);
    }

    DateTime ceil(DateTime date, [num? step]) {
      var d = DateTime.fromMillisecondsSinceEpoch(date.millisecondsSinceEpoch - 1, isUtc: date.isUtc);
      d = floor(d, step);
      d = offset(d, (step ?? 1).floor());
      return floorish(d);
    }

    List<DateTime> range(DateTime start, DateTime stop, num step, [bool shouldAdjust = false]) {
      final ticks = <DateTime>[];
      final roundStep = step.floor();
      var t = shouldAdjust ? ceil(start, step) : ceil(start);
      while (t.isBefore(stop)) {
        ticks.add(_copy(t));
        t = floorish(offset(t, roundStep));
      }
      return ticks;
    }

    return Interval(duration: duration, floor: floor, ceil: ceil, range: range);
  }
}

DateTime _copy(DateTime d, {bool? utc}) {
  final useUtc = utc ?? d.isUtc;
  return useUtc
      ? DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch, isUtc: true)
      : DateTime.fromMillisecondsSinceEpoch(d.millisecondsSinceEpoch);
}
