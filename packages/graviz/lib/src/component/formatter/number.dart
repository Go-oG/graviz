import 'package:flutter/foundation.dart';

import 'formatter.dart';

class NumberFormatter implements Formatter<num> {
  final int fractionDigits;
  final bool compact;
  final bool grouping;
  final double scientificThreshold;

  const NumberFormatter({
    this.fractionDigits = 2,
    this.compact = true,
    this.grouping = true,
    this.scientificThreshold = 0.001,
  });

  @override
  String format(num? value, [FormatHint? hint]) {
    if (value == null) {
      return '';
    }
    if (value.isNaN || value.isInfinite) {
      return value.toString();
    }
    final suffix = hint?.suffix ?? '';
    final pattern = _NumberFormatPattern.tryParse(hint?.pattern);
    if (pattern != null) {
      return pattern.format(value.toDouble(), extraSuffix: suffix);
    }

    final digits = clampFractionDigits(hint?.fractionDigits ?? fractionDigits);
    final doubleValue = value.toDouble();
    final absValue = doubleValue.abs();
    if (absValue == 0) {
      return '0$suffix';
    }
    if (scientificThreshold > 0 && absValue < scientificThreshold) {
      return '${trimExponential(doubleValue, digits)}$suffix';
    }
    if (compact) {
      final compactText = _compact(doubleValue, digits);
      if (compactText != null) {
        return '$compactText$suffix';
      }
    }

    final text = formatFixedNumber(doubleValue, digits, grouping: grouping);
    return '$text$suffix';
  }

  String? _compact(double value, int digits) {
    const units = [
      (value: 1e12, suffix: 'T'),
      (value: 1e9, suffix: 'B'),
      (value: 1e6, suffix: 'M'),
      (value: 1e3, suffix: 'K'),
    ];

    final absValue = value.abs();
    for (var i = 0; i < units.length; i++) {
      final unit = units[i];
      if (absValue >= unit.value) {
        final selected = promoteCompactUnit(units, i, absValue, digits);
        final formatted = formatFixedNumber(value / selected.value, digits, grouping: false);
        return '$formatted${selected.suffix}';
      }
    }
    return null;
  }
}

class _NumberFormatPattern {
  static final RegExp _precisionRegExp = RegExp(r'\.(\d+)');
  static final Map<String, _NumberFormatPattern?> _cache = {};
  static const int _maxCacheSize = 64;

  final String prefix;
  final String suffix;
  final int fractionDigits;
  final bool grouping;
  final _NumberFormatType type;

  const _NumberFormatPattern({
    required this.prefix,
    required this.suffix,
    required this.fractionDigits,
    required this.grouping,
    required this.type,
  });

  static _NumberFormatPattern? tryParse(String? pattern) {
    if (pattern == null || pattern.isEmpty) {
      return null;
    }
    if (_cache.containsKey(pattern)) {
      return _cache[pattern];
    }
    final parsed = _parse(pattern);
    if (_cache.length >= _maxCacheSize) {
      _cache.clear();
    }
    _cache[pattern] = parsed;
    return parsed;
  }

  static _NumberFormatPattern? _parse(String pattern) {
    var text = pattern;
    if (text.startsWith('%')) {
      text = text.substring(1);
    }
    if (text.isEmpty) {
      return null;
    }

    var prefix = '';
    if (text.startsWith(r'$')) {
      prefix = r'$';
      text = text.substring(1);
    } else if (text.startsWith('¥')) {
      prefix = '¥';
      text = text.substring(1);
    }

    final grouping = text.contains(',');
    text = text.replaceAll(',', '');

    var fractionDigits = 2;
    final precisionMatch = _precisionRegExp.firstMatch(text);
    if (precisionMatch != null) {
      fractionDigits = clampFractionDigits(int.parse(precisionMatch.group(1)!));
      text = text.replaceFirst(precisionMatch.group(0)!, '');
    }

    final typeChar = text.isEmpty ? 'f' : text[text.length - 1];
    final type = switch (typeChar) {
      's' => _NumberFormatType.compact,
      'f' => _NumberFormatType.fixed,
      'd' => _NumberFormatType.integer,
      'e' => _NumberFormatType.exponential,
      '%' => _NumberFormatType.percent,
      _ => null,
    };
    if (type == null) {
      return null;
    }

    return _NumberFormatPattern(
      prefix: prefix,
      suffix: type == _NumberFormatType.percent ? '%' : '',
      fractionDigits: type == _NumberFormatType.integer ? 0 : fractionDigits,
      grouping: grouping,
      type: type,
    );
  }

  String format(double value, {String extraSuffix = ''}) {
    final isNegative = value < 0;
    final absValue = value.abs();
    final text = switch (type) {
      _NumberFormatType.compact => NumberFormatter(
        fractionDigits: fractionDigits,
        compact: true,
        grouping: grouping,
      ).format(absValue),
      _NumberFormatType.fixed => formatFixedNumber(absValue, fractionDigits, grouping: grouping),
      _NumberFormatType.integer => formatFixedNumber(absValue, 0, grouping: grouping),
      _NumberFormatType.exponential => trimExponential(absValue, fractionDigits),
      _NumberFormatType.percent => formatFixedNumber(absValue * 100, fractionDigits, grouping: grouping),
    };
    final sign = isNegative && text != '0' && text != '0e0' ? '-' : '';
    return '$sign$prefix$text$suffix$extraSuffix';
  }
}

enum _NumberFormatType { compact, fixed, integer, exponential, percent }

@internal
int clampFractionDigits(int digits) {
  if (digits <= 0) return 0;
  if (digits >= 20) return 20;
  return digits;
}

@internal
({double value, String suffix}) promoteCompactUnit(
  List<({double value, String suffix})> units,
  int index,
  double absValue,
  int digits,
) {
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

@internal
String formatFixedNumber(double value, int fractionDigits, {required bool grouping}) {
  final text = _trimFixed(value, fractionDigits);
  if (!grouping) {
    return text;
  }
  return _addGrouping(text);
}

String _trimFixed(double value, int fractionDigits) {
  final clamped = clampFractionDigits(fractionDigits);
  var text = value.toStringAsFixed(clamped);
  if (text == '-0') {
    return '0';
  }
  if (text.contains('e') || text.contains('E')) {
    return text;
  }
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
  if (end != text.length) {
    text = text.substring(0, end);
  }
  return text == '-0' ? '0' : text;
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
  var mantissa = raw.substring(0, expIndex);
  var exponent = raw.substring(expIndex + 1);
  if (exponent.startsWith('+')) {
    exponent = exponent.substring(1);
  }
  final dotIndex = mantissa.indexOf('.');
  if (dotIndex != -1) {
    var end = mantissa.length;
    while (end > dotIndex + 1 && mantissa.codeUnitAt(end - 1) == 48) {
      end--;
    }
    if (end == dotIndex + 1) {
      end = dotIndex;
    }
    if (end != mantissa.length) {
      mantissa = mantissa.substring(0, end);
    }
  }
  if (mantissa == '-0') {
    mantissa = '0';
  }
  return '${mantissa}e$exponent';
}

String _addGrouping(String value) {
  if (value.contains('e') || value.contains('E')) {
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
