import 'dart:math' as math;

import 'package:graviz/graviz.dart';

class BinTransform extends MarkTransform {
  final int? thresholdsX;
  final int? thresholdsY;
  final List<Dim> groupBy;
  final Map<Dim, Reducer> reducers;

  const BinTransform({this.thresholdsX, this.thresholdsY, this.groupBy = const [Dim.style], this.reducers = const {}});

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    return _bin(input, const [Dim.x, Dim.y], thresholds: {Dim.x: thresholdsX, Dim.y: thresholdsY});
  }

  List<DataRow> _bin(List<DataRow> input, List<Dim> binDims, {required Map<Dim, int?> thresholds}) {
    if (input.isEmpty) return const [];
    final validRows = input.where((row) => binDims.every((dim) => row.getNumber(dim) != null)).toList();
    if (validRows.isEmpty) return const [];

    final binSpecs = <Dim, _BinSpec>{};
    for (final dim in binDims) {
      final values = validRows.map((row) => row.getNumber(dim)!).toList();
      final threshold = thresholds[dim];
      final count = threshold != null && threshold > 0 ? threshold : _thresholdAuto(values);
      binSpecs[dim] = _BinSpec.fromValues(values, count);
    }

    final binGroups = <String, List<DataRow>>{};
    final binIndexes = <String, Map<Dim, int>>{};
    for (final row in validRows) {
      final indexByDim = <Dim, int>{};
      for (final dim in binDims) {
        indexByDim[dim] = binSpecs[dim]!.indexOf(row.getNumber(dim)!);
      }
      final key = GroupUtil.groupKey([...groupBy.map((dim) => row[dim]), ...binDims.map((dim) => indexByDim[dim])]);
      binGroups.putIfAbsent(key, () => <DataRow>[]).add(row);
      binIndexes.putIfAbsent(key, () => indexByDim);
    }

    final binOutputDims = <Dim>{...binDims, ...binDims.map(_endDimOf)};
    final skippedDims = {...binOutputDims, ...reducers.keys}.map((dim) => dim.name);
    final result = <DataRow>[];
    var outputIndex = 0;
    for (final entry in binGroups.entries) {
      final group = entry.value;
      final seed = group.first;
      final out = DataRow(rawData: TransformUtil.mergeRawData(group), index: outputIndex++);
      TransformUtil.copyPresentDims(seed, out, skippedDims);

      final indexes = group.map((row) => row.index).toList(growable: false);
      for (final reducer in reducers.entries.where((entry) => !binOutputDims.contains(entry.key))) {
        final hasChannel = group.any((row) => row.containsKey(reducer.key));
        final values = hasChannel
            ? group.map((row) => row[reducer.key]).toList(growable: false)
            : group.map((row) => row.rawData.firstOrNull ?? row).toList(growable: false);
        out[reducer.key] = reducer.value(indexes, values);
      }

      final indexByDim = binIndexes[entry.key]!;
      for (final dim in binDims) {
        _setBinRange(out, dim, binSpecs[dim]!.rangeOf(indexByDim[dim]!));
      }
      result.add(out);
    }
    return result;
  }

  void _setBinRange(DataRow row, Dim dim, DoubleRange range) {
    row[dim] = range.start;
    row[_endDimOf(dim)] = range.end;
  }

  Dim _endDimOf(Dim dim) => dim == Dim.x ? Dim.x1 : Dim.y1;

  int _thresholdAuto(List<double> values) {
    if (values.length <= 1) return 1;
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final deviation = TransformUtil.deviation(values);
    if (deviation <= 0) return 1;
    final count = ((max - min) * math.pow(values.length, 1 / 3) / (3.49 * deviation)).ceil();
    return math.min(200, count).clamp(1, 200);
  }

  @override
  List<Object?> get props => [thresholdsX, thresholdsY, groupBy, reducers];

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([Dim.x, Dim.y]);
}

class BinXTransform extends BinTransform {
  final int? thresholds;

  const BinXTransform({this.thresholds, super.groupBy = const [Dim.style], super.reducers});

  @override
  List<Object?> get props => [thresholds, groupBy, reducers];

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    return _bin(input, const [Dim.x], thresholds: {Dim.x: thresholds});
  }

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([Dim.x]);
}

class _BinSpec {
  final double start;
  final double end;
  final double step;
  final int count;
  final double increment;

  const _BinSpec(this.start, this.end, this.step, this.count, this.increment);

  factory _BinSpec.fromValues(List<double> values, int count) {
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final safeCount = count <= 0 ? 1 : count;
    if (min == max) return _BinSpec(min, max, 0, 1, double.nan);

    final niceRange = _niceRange(min, max, safeCount);
    final increment = _tickIncrement(niceRange.start, niceRange.end, safeCount.toDouble());
    if (!increment.isFinite || increment == 0) {
      return _BinSpec(min, max, max - min, 1, max - min);
    }

    final step = increment > 0 ? increment : 1 / -increment;
    var end = niceRange.end;
    if (max >= end) {
      end = increment > 0
          ? (end / increment).floorToDouble() * increment + increment
          : ((end * -increment).ceilToDouble() + 1) / -increment;
    }
    final binCount = increment > 0
        ? ((end - niceRange.start) / increment).round()
        : ((end - niceRange.start) * -increment).round();
    return _BinSpec(niceRange.start, end, step, math.max(1, binCount), increment);
  }

  int indexOf(double value) {
    if (step == 0) return 0;
    final int raw;
    if (increment > 0) {
      raw = ((value - start) / increment).floor();
    } else {
      final index = ((start - value) * increment).floor();
      final boundary = (start * -increment).round() + index + 1;
      raw = index + (boundary / -increment <= value ? 1 : 0);
    }
    if (raw < 0) return 0;
    if (raw >= count) return count - 1;
    return raw;
  }

  DoubleRange rangeOf(int index) {
    if (step == 0) return DoubleRange(start, end);
    if (increment > 0) {
      final rangeStart = start + index * increment;
      return DoubleRange(rangeStart, rangeStart + increment);
    }
    final startIndex = (start * -increment).round();
    return DoubleRange((startIndex + index) / -increment, (startIndex + index + 1) / -increment);
  }
}

({double start, double end}) _niceRange(double start, double end, int count) {
  double? previousStep;
  while (true) {
    final step = _tickIncrement(start, end, count.toDouble());
    if (step == previousStep || step == 0 || !step.isFinite) return (start: start, end: end);
    if (step > 0) {
      start = (start / step).floorToDouble() * step;
      end = (end / step).ceilToDouble() * step;
    } else {
      start = (start * step).ceilToDouble() / step;
      end = (end * step).floorToDouble() / step;
    }
    previousStep = step;
  }
}

double _tickIncrement(double start, double end, double count) => _tickSpec(start, end, count).increment;

_TickSpec _tickSpec(double start, double end, double count) {
  final step = (end - start) / math.max(0, count);
  if (step <= 0 || !step.isFinite) return const _TickSpec(0, -1, double.nan);
  final power = (math.log(step) / math.ln10).floor();
  final error = step / math.pow(10, power);
  final factor = error >= math.sqrt(50)
      ? 10
      : error >= math.sqrt(10)
      ? 5
      : error >= math.sqrt(2)
      ? 2
      : 1;
  int first;
  int last;
  double increment;
  if (power < 0) {
    increment = math.pow(10, -power).toDouble() / factor;
    first = (start * increment).round();
    last = (end * increment).round();
    if (first / increment < start) first++;
    if (last / increment > end) last--;
    increment = -increment;
  } else {
    increment = math.pow(10, power).toDouble() * factor;
    first = (start / increment).round();
    last = (end / increment).round();
    if (first * increment < start) first++;
    if (last * increment > end) last--;
  }
  if (last < first && count >= 0.5 && count < 2) return _tickSpec(start, end, count * 2);
  return _TickSpec(first, last, increment);
}

final class _TickSpec {
  final int first;
  final int last;
  final double increment;

  const _TickSpec(this.first, this.last, this.increment);
}
