import 'package:d_util/d_util.dart';

import 'formatter.dart';

class TimeFormatter implements Formatter<DateTime> {
  static const _tokens = 'yyyy|yy|MMMM|MMM|MM|M|dd|d|HH|H|mm|m|ss|s|SSS|T|Z';
  static final RegExp _patternParts = RegExp(r"('(?:[^']|'')*')|[a-zA-Z]+");
  static final RegExp _tokenRegExp = RegExp(_tokens);
  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  final TimeUnit timeUnit;
  final String? pattern;

  const TimeFormatter({this.timeUnit = TimeUnit.day, this.pattern});

  @override
  String format(DateTime? value, [FormatHint? hint]) {
    if (value == null) {
      return '';
    }

    final resolvedPattern = hint?.pattern ?? pattern;
    if (resolvedPattern != null && resolvedPattern.isNotEmpty) {
      return _formatPattern(value, resolvedPattern);
    }

    final unit = hint?.timeUnit ?? timeUnit;
    return switch (unit) {
      TimeUnit.year => _padYear4(value.year),
      TimeUnit.quarter => '${_padYear4(value.year)} Q${((value.month - 1) ~/ 3) + 1}',
      TimeUnit.month => '${_padYear4(value.year)}-${_pad2(value.month)}',
      TimeUnit.week => '${_pad2(value.month)}-${_pad2(value.day)}',
      TimeUnit.day => '${_pad2(value.month)}-${_pad2(value.day)}',
      TimeUnit.hour => '${_pad2(value.hour)}:00',
      TimeUnit.minute => '${_pad2(value.hour)}:${_pad2(value.minute)}',
      TimeUnit.second => '${_pad2(value.minute)}:${_pad2(value.second)}',
      TimeUnit.millisecond => '${_pad2(value.second)}.${_pad3(value.millisecond)}',
    };
  }

  String _formatPattern(DateTime value, String pattern) {
    return pattern.replaceAllMapped(_patternParts, (match) {
      final literal = match[1];
      if (literal != null) {
        return literal.length == 2 ? "'" : literal.substring(1, literal.length - 1).replaceAll("''", "'");
      }
      final word = match[0]!;
      var token = _tokenRegExp.matchAsPrefix(word);
      if (token == null) return word;
      final result = StringBuffer();
      while (token != null) {
        result.write(_formatToken(value, token[0]!));
        if (token.end == word.length) return result.toString();
        token = _tokenRegExp.matchAsPrefix(word, token.end);
      }
      return word;
    });
  }

  String _formatToken(DateTime value, String token) => switch (token) {
    'yyyy' => _padYear4(value.year),
    'yy' => _pad2(value.year.abs() % 100),
    'MMMM' => _monthNames[value.month - 1],
    'MMM' => _monthNames[value.month - 1].substring(0, 3),
    'MM' => _pad2(value.month),
    'M' => value.month.toString(),
    'dd' => _pad2(value.day),
    'd' => value.day.toString(),
    'HH' => _pad2(value.hour),
    'H' => value.hour.toString(),
    'mm' => _pad2(value.minute),
    'm' => value.minute.toString(),
    'ss' => _pad2(value.second),
    's' => value.second.toString(),
    'SSS' => _pad3(value.millisecond),
    _ => token,
  };

  static String _pad2(int value) => value < 10 ? '0$value' : value.toString();

  static String _pad3(int value) {
    if (value < 10) return '00$value';
    if (value < 100) return '0$value';
    return value.toString();
  }

  static String _padYear4(int year) {
    final sign = year < 0 ? '-' : '';
    final absYear = year.abs();
    if (absYear < 10) return '${sign}000$absYear';
    if (absYear < 100) return '${sign}00$absYear';
    if (absYear < 1000) return '${sign}0$absYear';
    return '$sign$absYear';
  }
}
