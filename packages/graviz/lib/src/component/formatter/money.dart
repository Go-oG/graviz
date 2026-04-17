import 'formatter.dart';
import 'number.dart';

class MoneyFormatter implements Formatter<num> {
  final String symbol;
  final int fractionDigits;
  final bool compact;
  final bool grouping;

  const MoneyFormatter({this.symbol = '¥', this.fractionDigits = 2, this.compact = true, this.grouping = true});

  @override
  String format(num? value, [FormatHint? hint]) {
    if (value == null) {
      return '';
    }
    if (value.isNaN) {
      return 'NaN';
    }
    if (value.isInfinite) {
      return '${value < 0 ? '-' : ''}$symbol${value.abs()}';
    }

    final digits = clampFractionDigits(hint?.fractionDigits ?? fractionDigits);
    final suffix = hint?.suffix ?? '';
    final isNegative = value < 0;
    final absValue = value.abs().toDouble();

    if (compact) {
      final compactText = _compact(absValue, digits);
      if (compactText != null) {
        final sign = isNegative && compactText != '0' ? '-' : '';
        return '$sign$symbol$compactText$suffix';
      }
    }

    final numberText = formatFixedNumber(absValue, digits, grouping: grouping);
    final sign = isNegative && numberText != '0' ? '-' : '';
    return '$sign$symbol$numberText$suffix';
  }

  String? _compact(double absValue, int digits) {
    const units = [(value: 1e8, suffix: '亿'), (value: 1e4, suffix: '万')];

    for (var i = 0; i < units.length; i++) {
      final unit = units[i];
      if (absValue >= unit.value) {
        final selected = promoteCompactUnit(units, i, absValue, digits);
        final numberText = formatFixedNumber(absValue / selected.value, digits, grouping: grouping);
        return '$numberText${selected.suffix}';
      }
    }
    return null;
  }
}
