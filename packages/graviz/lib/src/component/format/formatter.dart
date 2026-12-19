import 'package:graviz/graviz.dart';

typedef FormatterFun = String? Function(Object? value);

abstract interface class Formatter<T> {
  const Formatter();
  String format(T? value, [FormatHint? hint]);
}

class FormatHint {
  final TimeUnit? timeUnit;
  final int? fractionDigits;
  final String? suffix;
  final String? pattern;

  const FormatHint({this.timeUnit, this.fractionDigits, this.suffix, this.pattern});
}

class ProxyFormatter<T> implements Formatter<T> {
  final Fun3<T?, FormatHint?, String> formatFun;

  const ProxyFormatter(this.formatFun);

  @override
  String format(T? value, [FormatHint? hint]) => formatFun(value, hint);
}
