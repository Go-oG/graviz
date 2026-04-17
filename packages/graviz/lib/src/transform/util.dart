import 'dart:math' as math;

import 'package:graviz/graviz.dart';

final class TransformUtil {
  TransformUtil._();

  static num? readNumber(DataRow row, Object dim) {
    final value = row.get(dim);
    if (value is num) {
      if (value.isFinite) return value;
    }
    return null;
  }

  static List<Dim> dimsOfChannels(Iterable<String> channels) {
    return channels.map(Dim.of).toList();
  }

  static double? toFiniteDouble(Object? value) {
    if (value is num) {
      final d = value.toDouble();
      return d.isFinite ? d : null;
    }
    if (value is DateTime) {
      return value.millisecondsSinceEpoch.toDouble();
    }
    return null;
  }

  static String groupKeyOfRow(DataRow row, Iterable<Object> dims) =>
      GroupUtil.groupKey(dims.map((dim) => row[dim]));

  static String groupKeyOfDatum(Datum datum, Iterable<Object> dims) =>
      GroupUtil.groupKey(dims.map((dim) => datum.rowDimData(dim)));

  static Map<String, List<DataRow>> groupRows(
    List<DataRow> rows,
    Iterable<Object> dims,
  ) {
    final result = <String, List<DataRow>>{};
    for (final row in rows) {
      final key = groupKeyOfRow(row, dims);
      result.putIfAbsent(key, () => <DataRow>[]).add(row);
    }
    return result;
  }

  static Map<String, List<Datum>> groupDatum(
    List<Datum> datumList,
    Iterable<Object> dims,
  ) {
    final result = <String, List<Datum>>{};
    for (final datum in datumList) {
      result
          .putIfAbsent(groupKeyOfDatum(datum, dims), () => <Datum>[])
          .add(datum);
    }
    return result;
  }

  static void copyDims(DataRow from, DataRow to, Iterable<Object> dims) {
    for (final dim in dims) {
      to[dim] = from[dim];
    }
  }

  static void copyPresentDims(DataRow from, DataRow to, Iterable<Object> skip) {
    final skipped = skip.toSet();
    for (final dim in from.keys) {
      if (!skipped.contains(dim)) {
        to.set(dim, from[dim]);
      }
    }
  }

  static void copyAllDims(DataRow from, DataRow to) {
    for (final key in from.keys) {
      to[key] = from[key];
    }
  }

  static void keepDims(DataRow row, Set<String> fields) {
    row.removeWhere((key, value) => !fields.contains(key));
  }

  static List<Object> mergeRawData(List<DataRow> rows) {
    final result = <Object>[];
    for (final row in rows) {
      result.addAll(row.rawData);
    }
    return result;
  }

  static DatumPosition? findBandX(Datum datum) {
    for (final value in datum.xList) {
      if (value.band != null) return value;
    }
    return null;
  }

  static DatumPosition? findBandY(Datum datum) {
    for (final value in datum.yList) {
      if (value.band != null) return value;
    }
    return null;
  }

  static DatumPosition copyPosition(DatumPosition base, double value) {
    return base.copyWith(pos: Normalized(value));
  }

  static double median(List<num> values) {
    if (values.isEmpty) return 0;
    final sorted = values.map((e) => e.toDouble()).toList()..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2;
  }

  static double deviation(List<num> values) {
    if (values.length <= 1) return 0;
    final mean =
        values.fold<double>(0, (sum, value) => sum + value) / values.length;
    final variance =
        values
            .map((value) => math.pow(value - mean, 2).toDouble())
            .fold<double>(0, (sum, value) => sum + value) /
        (values.length - 1);
    return math.sqrt(variance);
  }

  static Object? rowSeriesKey(DataRow row) {
    return row[Dim.series] ?? row[Dim.color] ?? row[Dim.style] ?? '';
  }

  static num? rowChannelValue(DataRow row, Dim channel) {
    final value = row[channel];
    if (value == null) return null;
    if (value is num) return value;
    if (value is Iterable) {
      Object? first;
      Object? last;
      var hasValue = false;
      for (final item in value) {
        if (!hasValue) {
          first = item;
          hasValue = true;
        }
        last = item;
      }
      if (!hasValue) {
        return null;
      }
      final firstNumber = _channelNum(first);
      final lastNumber = _channelNum(last);
      if (firstNumber != null && lastNumber != null) {
        return (lastNumber - firstNumber).abs();
      }
      return lastNumber ?? firstNumber;
    }
    final number = TransformUtil.toFiniteDouble(value);
    if (number != null) return number;

    return num.tryParse(value.toString());
  }

  static num? _channelNum(Object? value) {
    return TransformUtil.toFiniteDouble(value) ?? asNum(value);
  }

  static SeriesKey datumSeriesKey(Datum datum) {
    return datum.series ?? datum.pickSeriesValue();
  }

  static int compareDatumSeries(Datum a, Datum b) {
    final sa = datumSeriesKey(a);
    final sb = datumSeriesKey(b);
    final c = sa.index.compareTo(sb.index);
    if (c != 0) return c;
    return CompareUtil.compareObj(sa.value, sb.value);
  }
}
