import 'format_util.dart';
import 'formatter.dart';

class MoneyFormatter implements Formatter<num> {
  static const List<CompactUnit> _compactUnits = [(value: 1e8, suffix: '亿'), (value: 1e4, suffix: '万')];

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

    final text =
        (compact ? formatCompactNumber(absValue, digits, units: _compactUnits, grouping: grouping) : null) ??
        formatFixedNumber(absValue, digits, grouping: grouping);
    return applySignedAffixes(text, isNegative: isNegative, prefix: symbol, suffix: suffix);
  }
}
