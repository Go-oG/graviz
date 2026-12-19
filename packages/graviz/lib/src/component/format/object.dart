import 'formatter.dart';
import 'number.dart';
import 'time.dart';

class ObjectFormatter implements Formatter<Object> {
  final Formatter<num> numberFormatter;
  final Formatter<DateTime> timeFormatter;

  const ObjectFormatter({this.numberFormatter = const NumberFormatter(), this.timeFormatter = const TimeFormatter()});

  @override
  String format(Object? value, [FormatHint? hint]) {
    return switch (value) {
      null => '',
      String() => value,
      num() => numberFormatter.format(value, hint),
      DateTime() => timeFormatter.format(value, hint),
      Enum() => value.name,
      _ => value.toString(),
    };
  }
}
