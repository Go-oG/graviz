import 'formatter.dart';
import 'number.dart';
import 'time.dart';

class ObjectFormatter implements Formatter<Object> {
  final Formatter<num> numberFormatter;
  final Formatter<DateTime> timeFormatter;

  const ObjectFormatter({this.numberFormatter = const NumberFormatter(), this.timeFormatter = const TimeFormatter()});

  @override
  String format(Object? value, [FormatHint? hint]) {
    if (value == null) {
      return '';
    }
    if (value is String) {
      return value;
    }
    if (value is num) {
      return numberFormatter.format(value, hint);
    }
    if (value is DateTime) {
      return timeFormatter.format(value, hint);
    }
    if (value is Enum) {
      return value.name;
    }
    return value.toString();
  }
}
