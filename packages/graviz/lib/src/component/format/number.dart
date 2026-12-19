import 'format_util.dart';
import 'formatter.dart';

class NumberFormatter implements Formatter<num> {
  static const double _defaultScientificThreshold = 0.001;
  static const List<CompactUnit> _compactUnits = [
    (value: 1e12, suffix: 'T'),
    (value: 1e9, suffix: 'B'),
    (value: 1e6, suffix: 'M'),
    (value: 1e3, suffix: 'K'),
  ];

  final int fractionDigits;
  final bool compact;
  final bool grouping;
  final double scientificThreshold;

  const NumberFormatter({
    this.fractionDigits = 2,
    this.compact = true,
    this.grouping = true,
    this.scientificThreshold = _defaultScientificThreshold,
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
    final text = _formatValue(
      value.toDouble(),
      digits: digits,
      compact: compact,
      grouping: grouping,
      scientificThreshold: scientificThreshold,
    );
    return '$text$suffix';
  }

  static String _formatValue(
    double value, {
    required int digits,
    required bool compact,
    required bool grouping,
    required double scientificThreshold,
  }) {
    final absValue = value.abs();
    if (absValue == 0) {
      return '0';
    }
    if (scientificThreshold > 0 && absValue < scientificThreshold) {
      return trimExponential(value, digits);
    }
    if (compact) {
      final compactText = formatCompactNumber(value, digits, units: _compactUnits, grouping: false);
      if (compactText != null) {
        return compactText;
      }
    }
    return formatFixedNumber(value, digits, grouping: grouping);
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
      _NumberFormatType.compact => NumberFormatter._formatValue(
        absValue,
        digits: fractionDigits,
        compact: true,
        grouping: grouping,
        scientificThreshold: NumberFormatter._defaultScientificThreshold,
      ),
      _NumberFormatType.fixed => formatFixedNumber(absValue, fractionDigits, grouping: grouping),
      _NumberFormatType.integer => formatFixedNumber(absValue, 0, grouping: grouping),
      _NumberFormatType.exponential => trimExponential(absValue, fractionDigits),
      _NumberFormatType.percent => formatFixedNumber(absValue * 100, fractionDigits, grouping: grouping),
    };
    final fullSuffix = extraSuffix.isEmpty ? suffix : '$suffix$extraSuffix';
    return applySignedAffixes(text, isNegative: isNegative, prefix: prefix, suffix: fullSuffix);
  }
}

enum _NumberFormatType { compact, fixed, integer, exponential, percent }
