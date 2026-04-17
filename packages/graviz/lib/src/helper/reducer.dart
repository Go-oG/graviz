import 'package:graviz/graviz.dart';

typedef Reducer<I, O> = O Function(Object obj, List<I> inputs);

class Reducers {
  Reducers._();

  static int count(
    Object obj,
    List<dynamic> inputs, {
    bool includeNull = false,
  }) {
    if (includeNull) {
      return inputs.length;
    }
    var c = 0;
    for (var v in inputs) {
      if (v != null) {
        c++;
      }
    }
    return c;
  }

  static num sum(Object obj, List<Object?> inputs) {
    double total = 0.0;
    for (final v in inputs) {
      final value = asNum(v, allowDateTime: false);
      if (value != null) {
        total += value;
      }
    }
    return total;
  }

  static num mean(Object obj, List<Object?> inputs) {
    if (inputs.isEmpty) return double.nan;
    double total = 0.0;
    int count = 0;
    for (final v in inputs) {
      final value = asNum(v, allowDateTime: false);
      if (value != null) {
        total += value;
        count++;
      }
    }
    return count == 0 ? double.nan : total / count;
  }

  static num max(Object obj, List<Object?> inputs) {
    if (inputs.isEmpty) return double.nan;

    List<num> values = inputs
        .map((e) => asNum(e, allowDateTime: true))
        .nonNulls
        .toList();
    if (values.isEmpty) {
      return double.nan;
    }
    values.sort();
    return values.last;
  }

  static num min(Object obj, List<Object?> inputs) {
    if (inputs.isEmpty) return double.nan;

    List<num> values = inputs
        .map((e) => asNum(e, allowDateTime: true))
        .nonNulls
        .toList();
    if (values.isEmpty) {
      return double.nan;
    }
    values.sort();
    return values.first;
  }

  static num median(Object obj, List<Object?> inputs) {
    final numList =
        inputs.map((e) => asNum(e, allowDateTime: false)).nonNulls.toList()
          ..sort();
    if (numList.isEmpty) return double.nan;
    final mid = numList.length ~/ 2;
    if (numList.length.isOdd) return numList[mid].toDouble();
    return (numList[mid - 1] + numList[mid]) / 2;
  }

  static Object? first(Object obj, List<Object?> inputs) {
    return inputs.firstOrNull;
  }

  static Object? last(Object obj, List<Object?> inputs) {
    return inputs.lastOrNull;
  }
}
