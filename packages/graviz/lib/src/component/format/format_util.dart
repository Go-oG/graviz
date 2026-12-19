import 'package:graviz/graviz.dart';

typedef CompactUnit = ({double value, String suffix});

String formatRange(Object? start, Object? end, {Scale? scale, TimeUnit? timeUnit}) {
  final startText = formatValue(start, scale: scale, timeUnit: timeUnit);
  final endText = formatValue(end, scale: scale, timeUnit: timeUnit);
  if (startText.isEmpty) {
    return endText;
  }
  if (endText.isEmpty || startText == endText) {
    return startText;
  }
  return '$startText ~ $endText';
}

String formatDouble(double value) {
  if (!value.isFinite) {
    return value.toString();
  }
  if (value == 0) {
    return '0';
  }
  if (value == value.truncateToDouble() && value.abs() < 1e15) {
    return value.toInt().toString();
  }
  // 消除浮点加减（如堆叠差值 y1 - y0）引入的微小尾数误差（如 0.30000000000000004）
  final fixed = value.toStringAsPrecision(12);
  if (hasExponent(fixed)) {
    return value.toString();
  }
  return trimTrailingZeros(fixed);
}

String formatDateTime(DateTime value, TimeUnit? unit) {
  if (unit != null) {
    return switch (unit) {
      TimeUnit.year => pad4(value.year),
      TimeUnit.quarter => formatYearQuarter(value),
      TimeUnit.month => formatYearMonth(value),
      TimeUnit.week || TimeUnit.day =>
        (value.hour != 0 || value.minute != 0 || value.second != 0)
            ? '${formatYearMonthDay(value)} ${formatHourMinute(value)}'
            : formatYearMonthDay(value),
      TimeUnit.hour || TimeUnit.minute => '${formatYearMonthDay(value)} ${formatHourMinute(value)}',
      TimeUnit.second => '${formatYearMonthDay(value)} ${formatHourMinuteSecond(value)}',
      TimeUnit.millisecond =>
        '${formatYearMonthDay(value)} ${formatHourMinuteSecond(value)}.${pad3(value.millisecond)}',
    };
  }
  if (value.hour == 0 && value.minute == 0 && value.second == 0 && value.millisecond == 0) {
    return formatYearMonthDay(value);
  }
  return '${formatYearMonthDay(value)} ${formatHourMinuteSecond(value)}';
}

String formatValue(Object? value, {Scale? scale, TimeUnit? timeUnit}) {
  return switch (value) {
    null => '',
    String() => value,
    int() => value.toString(),
    double() => formatDouble(value),
    DateTime() => formatDateTime(value, timeUnit ?? (scale is TimeScale ? scale.timeUnit : null)),
    Enum() => value.name,
    Iterable() => formatIterable(value, scale: scale, timeUnit: timeUnit),
    _ => '$value',
  };
}

String formatIterable(Iterable<Object?> values, {Scale? scale, TimeUnit? timeUnit}) {
  final parts = <String>[];
  for (final item in values) {
    final text = formatValue(item, scale: scale, timeUnit: timeUnit);
    if (text.isNotEmpty) {
      parts.add(text);
    }
  }
  if (parts.isEmpty) {
    return '';
  }
  if (parts.length == 2) {
    return '${parts[0]} ~ ${parts[1]}';
  }
  return parts.join(', ');
}

bool hasExponent(String text) => text.contains('e') || text.contains('E');

int clampFractionDigits(int digits) {
  if (digits <= 0) return 0;
  if (digits >= 20) return 20;
  return digits;
}

String trimTrailingZeros(String text) {
  final dotIndex = text.indexOf('.');
  if (dotIndex == -1) {
    return text;
  }
  var end = text.length;
  while (end > dotIndex + 1 && text.codeUnitAt(end - 1) == 48) {
    end--;
  }
  if (end == dotIndex + 1) {
    end = dotIndex;
  }
  return end == text.length ? text : text.substring(0, end);
}

CompactUnit promoteCompactUnit(List<CompactUnit> units, int index, double absValue, int digits) {
  if (index == 0) {
    return units[index];
  }
  final unit = units[index];
  final nextUnit = units[index - 1];
  final ratio = nextUnit.value / unit.value;
  final scaled = absValue / unit.value;
  final clampedDigits = clampFractionDigits(digits);
  final rounded = double.parse(scaled.toStringAsFixed(clampedDigits));
  return rounded >= ratio ? nextUnit : unit;
}

String? formatCompactNumber(double value, int digits, {required List<CompactUnit> units, required bool grouping}) {
  final absValue = value.abs();
  for (var i = 0; i < units.length; i++) {
    final unit = units[i];
    if (absValue >= unit.value) {
      final selected = promoteCompactUnit(units, i, absValue, digits);
      final formatted = formatFixedNumber(value / selected.value, digits, grouping: grouping);
      return '$formatted${selected.suffix}';
    }
  }
  return null;
}

String formatFixedNumber(double value, int fractionDigits, {required bool grouping}) {
  final text = _trimFixed(value, fractionDigits);
  if (!grouping) {
    return text;
  }
  return _addGrouping(text);
}

String trimExponential(double value, int fractionDigits) {
  if (value == 0) {
    return '0e0';
  }
  final clamped = clampFractionDigits(fractionDigits);
  final raw = value.toStringAsExponential(clamped);
  final expIndex = raw.indexOf('e');
  if (expIndex == -1) {
    return raw;
  }
  var mantissa = trimTrailingZeros(raw.substring(0, expIndex));
  if (mantissa == '-0') {
    mantissa = '0';
  }
  var exponent = raw.substring(expIndex + 1);
  if (exponent.startsWith('+')) {
    exponent = exponent.substring(1);
  }
  return '${mantissa}e$exponent';
}

String applySignedAffixes(String unsignedText, {required bool isNegative, String prefix = '', String suffix = ''}) {
  final sign = isNegative && unsignedText != '0' && unsignedText != '0e0' ? '-' : '';
  return '$sign$prefix$unsignedText$suffix';
}

String _trimFixed(double value, int fractionDigits) {
  final clamped = clampFractionDigits(fractionDigits);
  final raw = value.toStringAsFixed(clamped);
  if (raw == '-0') {
    return '0';
  }
  if (hasExponent(raw)) {
    return raw;
  }
  final text = trimTrailingZeros(raw);
  return text == '-0' ? '0' : text;
}

String _addGrouping(String value) {
  if (hasExponent(value)) {
    return value;
  }
  final sign = value.startsWith('-') ? '-' : '';
  final unsigned = sign.isEmpty ? value : value.substring(1);
  final dotIndex = unsigned.indexOf('.');
  final integer = dotIndex == -1 ? unsigned : unsigned.substring(0, dotIndex);
  if (integer.length <= 3) {
    return value;
  }
  final decimal = dotIndex == -1 ? '' : unsigned.substring(dotIndex);
  final buffer = StringBuffer(sign);

  for (var i = 0; i < integer.length; i++) {
    final reverseIndex = integer.length - i;
    buffer.write(integer[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write(',');
    }
  }
  buffer.write(decimal);
  return buffer.toString();
}

String pad2(int value) => value < 10 ? '0$value' : '$value';

String pad3(int value) {
  if (value < 10) return '00$value';
  if (value < 100) return '0$value';
  return '$value';
}

String pad4(int year) {
  final sign = year < 0 ? '-' : '';
  final abs = year.abs();
  if (abs < 10) return '${sign}000$abs';
  if (abs < 100) return '${sign}00$abs';
  if (abs < 1000) return '${sign}0$abs';
  return '$sign$abs';
}

String formatYearQuarter(DateTime value) => '${pad4(value.year)} Q${((value.month - 1) ~/ 3) + 1}';

String formatYearMonth(DateTime value) => '${pad4(value.year)}-${pad2(value.month)}';

String formatYearMonthDay(DateTime value) => '${pad4(value.year)}-${pad2(value.month)}-${pad2(value.day)}';

String formatHourMinute(DateTime value) => '${pad2(value.hour)}:${pad2(value.minute)}';

String formatHourMinuteSecond(DateTime value) => '${pad2(value.hour)}:${pad2(value.minute)}:${pad2(value.second)}';
