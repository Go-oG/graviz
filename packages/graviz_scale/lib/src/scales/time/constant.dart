import 'package:d_util/d_util.dart';

const durationSecond = 1000;
const durationMinute = durationSecond * 60;
const durationHour = durationMinute * 60;
const durationDay = durationHour * 24;
const durationWeek = durationDay * 7;
const durationMonth = durationDay * 30;
const durationYear = durationDay * 365;

/// 将 TimeUnit 转换为时间 tick 方法使用的间隔毫秒数
num durationOfTimeUnit(TimeUnit unit) {
  return switch (unit) {
    TimeUnit.year => durationYear,
    TimeUnit.quarter => durationMonth * 3,
    TimeUnit.month => durationMonth,
    TimeUnit.week => durationWeek,
    TimeUnit.day => durationDay,
    TimeUnit.hour => durationHour,
    TimeUnit.minute => durationMinute,
    TimeUnit.second => durationSecond,
    TimeUnit.millisecond => 1,
  };
}
