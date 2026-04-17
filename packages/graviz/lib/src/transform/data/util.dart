import 'dart:math' as math;
import 'dart:ui';

import 'package:d_util/d_util.dart';

import '../../utils/group_util.dart';

final class DTransformUtil {
  DTransformUtil._();

  static double? toFiniteDouble(Object? value, {bool allowDateTime = false}) {
    final number = asNum(value, allowDateTime: allowDateTime);
    if (number == null) {
      return null;
    }
    final result = number.toDouble();
    return result.isFinite ? result : null;
  }

  static List<double> numbersOf(
    Iterable<Object?> values, {
    bool allowDateTime = false,
  }) {
    final result = <double>[];
    for (final value in values) {
      final number = toFiniteDouble(value, allowDateTime: allowDateTime);
      if (number != null) {
        result.add(number);
      }
    }
    return result;
  }

  static List<Offset> pointsOf(
    List<Map<String, Object?>> rows,
    List<String> fields, {
    bool allowXDateTime = true,
    bool allowYDateTime = false,
  }) {
    if (fields.length < 2) {
      return const [];
    }
    final result = <Offset>[];
    for (final row in rows) {
      final x = toFiniteDouble(row[fields[0]], allowDateTime: allowXDateTime);
      final y = toFiniteDouble(row[fields[1]], allowDateTime: allowYDateTime);
      if (x != null && y != null) {
        result.add(Offset(x, y));
      }
    }
    return result;
  }

  static String fieldAt(List<String> fields, int index, String fallback) {
    return index < fields.length ? fields[index] : fallback;
  }

  static ({double start, double end}) extentFromValues(
    Iterable<double> values, {
    List<double>? customExtent,
  }) {
    if (customExtent != null &&
        customExtent.length >= 2 &&
        customExtent[0].isFinite &&
        customExtent[1].isFinite &&
        customExtent[0] != customExtent[1]) {
      return customExtent[0] < customExtent[1]
          ? (start: customExtent[0], end: customExtent[1])
          : (start: customExtent[1], end: customExtent[0]);
    }
    double? minValue;
    double? maxValue;
    for (final value in values) {
      minValue = minValue == null ? value : math.min(minValue, value);
      maxValue = maxValue == null ? value : math.max(maxValue, value);
    }
    if (minValue == null || maxValue == null) {
      throw StateError('No element');
    }
    return minValue == maxValue
        ? (start: minValue, end: minValue + 1)
        : (start: minValue, end: maxValue);
  }

  static List<double> sequence(
    double start,
    double end,
    int count, {
    required int defaultCount,
  }) {
    final safeCount = count <= 1 ? defaultCount : count;
    final step = (end - start) / (safeCount - 1);
    return List<double>.generate(safeCount, (i) => start + i * step);
  }

  static double silvermanBandwidth(List<double> values, double? bandwidth) {
    if (bandwidth != null && bandwidth > 0 && bandwidth.isFinite) {
      return bandwidth;
    }
    if (values.length <= 1) {
      return 1.0;
    }
    final std = standardDeviation(values);
    final bw = 1.06 * std * math.pow(values.length, -1 / 5);
    return bw > 0 && bw.isFinite ? bw.toDouble() : 1.0;
  }

  static void keepFields(Map<String, Object?> row, Set<String> fields) {
    row.removeWhere((key, value) => !fields.contains(key));
  }

  static Map<String, List<Map<String, Object?>>> groupRows(
    List<Map<String, Object?>> rows,
    List<String> fields,
  ) {
    if (fields.isEmpty) {
      return {'': rows};
    }
    final result = <String, List<Map<String, Object?>>>{};
    for (final row in rows) {
      final key = groupKey(row, fields);
      result.putIfAbsent(key, () => <Map<String, Object?>>[]).add(row);
    }
    return result;
  }

  static String groupKey(Map<String, Object?> row, Iterable<String> fields) {
    return groupKeyOfValues(fields.map((field) => row[field]));
  }

  static String groupKeyOfValues(Iterable<Object?> values) => GroupUtil.groupKey(values);

  static Map<String, Object?> pickFields(
    Map<String, Object?> row,
    Iterable<String> fields,
  ) {
    final result = <String, Object?>{};
    for (final field in fields) {
      if (row.containsKey(field)) {
        result[field] = row[field];
      }
    }
    return result;
  }

  static void copyFields(
    Map<String, Object?> from,
    Map<String, Object?> to,
    Iterable<String> fields,
  ) {
    for (final field in fields) {
      if (from.containsKey(field)) {
        to[field] = from[field];
      }
    }
  }

  static int compareRows(
    Map<String, Object?> a,
    Map<String, Object?> b,
    Iterable<String> fields,
  ) {
    for (final field in fields) {
      final result = compareValues(a[field], b[field]);
      if (result != 0) {
        return result;
      }
    }
    return 0;
  }

  static int compareValues(Object? a, Object? b) {
    if (identical(a, b)) {
      return 0;
    }
    if (a == null) {
      return -1;
    }
    if (b == null) {
      return 1;
    }

    final an = toFiniteDouble(a, allowDateTime: true);
    final bn = toFiniteDouble(b, allowDateTime: true);
    if (an != null && bn != null) {
      return an.compareTo(bn);
    }

    if (a is Comparable && a.runtimeType == b.runtimeType) {
      return a.compareTo(b);
    }
    return a.toString().compareTo(b.toString());
  }

  static List<double>? extentOf(
    Iterable<Object?> values, {
    bool allowDateTime = false,
  }) {
    double? minValue;
    double? maxValue;
    for (final value in values) {
      final number = toFiniteDouble(value, allowDateTime: allowDateTime);
      if (number == null) {
        continue;
      }
      minValue = minValue == null ? number : math.min(minValue, number);
      maxValue = maxValue == null ? number : math.max(maxValue, number);
    }
    if (minValue == null || maxValue == null) {
      return null;
    }
    return [minValue, maxValue];
  }

  static double median(List<double> values) {
    if (values.isEmpty) {
      return double.nan;
    }
    final sorted = values.toList()..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) {
      return sorted[mid];
    }
    return (sorted[mid - 1] + sorted[mid]) / 2;
  }

  static double quantile(List<double> values, double p) {
    if (values.isEmpty) {
      return double.nan;
    }
    final sorted = values.toList()..sort();
    final clamped = p.clamp(0.0, 1.0).toDouble();
    final index = (sorted.length - 1) * clamped;
    final lower = index.floor();
    final upper = index.ceil();
    if (lower == upper) {
      return sorted[lower];
    }
    final t = index - lower;
    return sorted[lower] * (1 - t) + sorted[upper] * t;
  }

  static double variance(List<double> values) {
    if (values.isEmpty) {
      return double.nan;
    }
    final mean =
        values.fold<double>(0, (sum, value) => sum + value) / values.length;
    final total = values.fold<double>(0, (sum, value) {
      final diff = value - mean;
      return sum + diff * diff;
    });
    return total / values.length;
  }

  static double standardDeviation(List<double> values) {
    final result = variance(values);
    return result.isNaN ? result : math.sqrt(result);
  }

  static int thresholdAuto(List<double> values) {
    if (values.length <= 1) {
      return 1;
    }
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    if (minValue == maxValue) {
      return 1;
    }
    final deviation = standardDeviation(values);
    if (deviation <= 0 || !deviation.isFinite) {
      return math.sqrt(values.length).ceil().clamp(1, 200);
    }
    final width = 3.5 * deviation / math.pow(values.length, 1 / 3);
    if (width <= 0 || !width.isFinite) {
      return 1;
    }
    return ((maxValue - minValue) / width).ceil().clamp(1, 200);
  }
}
