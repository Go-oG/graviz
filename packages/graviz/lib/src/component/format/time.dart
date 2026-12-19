import 'package:d_util/d_util.dart';

import 'format_util.dart';
import 'formatter.dart';

class TimeFormatter implements Formatter<DateTime> {
  static const _tokens = 'yyyy|yy|MMMM|MMM|MM|M|dd|d|HH|H|mm|m|ss|s|SSS|T|Z';
  static final _patternParts = RegExp(r"('(?:[^']|'')*')|[a-zA-Z]+");
  static final _tokenRegExp = RegExp(_tokens);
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
      TimeUnit.year => pad4(value.year),
      TimeUnit.quarter => formatYearQuarter(value),
      TimeUnit.month => formatYearMonth(value),
      TimeUnit.week || TimeUnit.day => '${pad2(value.month)}-${pad2(value.day)}',
      TimeUnit.hour => '${pad2(value.hour)}:00',
      TimeUnit.minute => formatHourMinute(value),
      TimeUnit.second => '${pad2(value.minute)}:${pad2(value.second)}',
      TimeUnit.millisecond => '${pad2(value.second)}.${pad3(value.millisecond)}',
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
    'yyyy' => pad4(value.year),
    'yy' => pad2(value.year.abs() % 100),
    'MMMM' => _monthNames[value.month - 1],
    'MMM' => _monthNames[value.month - 1].substring(0, 3),
    'MM' => pad2(value.month),
    'M' => value.month.toString(),
    'dd' => pad2(value.day),
    'd' => value.day.toString(),
    'HH' => pad2(value.hour),
    'H' => value.hour.toString(),
    'mm' => pad2(value.minute),
    'm' => value.minute.toString(),
    'ss' => pad2(value.second),
    's' => value.second.toString(),
    'SSS' => pad3(value.millisecond),
    _ => token,
  };
}
