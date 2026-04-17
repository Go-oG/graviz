import 'dart:math' as math;

import 'package:graviz/graviz.dart';

/// Y 方向对称转换
/// 按分组计算纵向中线，并移动各组 Y 值，使所有组围绕共同中线对齐
class SymmetryTransform extends MarkTransform {

  final bool isY;
  final List<Dim> groupBy;
  const SymmetryTransform({this.groupBy = const [], this.isY = true});
  const SymmetryTransform.ofX({this.groupBy = const [], this.isY = false});

  List<Dim> get dimSet => isY ? Dim.yDimSet : Dim.xDimSet;
  Dim get dim => isY ? Dim.y : Dim.x;
  Dim get startDim => isY ? Dim.y0 : Dim.x0;
  Dim get endDim => isY ? Dim.y1 : Dim.x1;

  @override
  List<DataRow> onPreBuild(Context context, Mark mark, List<DataRow> input) {
    if (input.isEmpty) return input;
    final groups = _groupRows(input);
    final ranges = <_SymmetryGroupRange>[];
    final centers = <double>[];

    for (final group in groups) {
      final range = _rangeOfGroup(mark, group);
      if (range == null) continue;
      ranges.add(_SymmetryGroupRange(group, range));
      centers.add(range.center);
    }
    if (centers.isEmpty) return input;

    final target = centers.reduce(math.max);
    for (final groupRange in ranges) {
      final offset = target - groupRange.range.center;
      for (final row in groupRange.rows) {
        if (offset == 0) {
          _materializeImplicitRange(mark, row, offset);
        } else {
          _offsetRow(mark, row, offset);
        }
      }
    }
    return input;
  }

  Iterable<List<DataRow>> _groupRows(List<DataRow> input) {
    if (groupBy.isEmpty) {
      return input.map((row) => [row]);
    }
    return TransformUtil.groupRows(input, groupBy).values;
  }

  _SymmetryRange? _rangeOfGroup(Mark mark, List<DataRow> group) {
    double? minValue;
    double? maxValue;
    for (final row in group) {
      final range = _rangeOfRow(mark, row);
      if (range == null) continue;
      minValue = minValue == null ? range.min : math.min(minValue, range.min);
      maxValue = maxValue == null ? range.max : math.max(maxValue, range.max);
    }
    if (minValue == null || maxValue == null) return null;
    return _SymmetryRange(minValue, maxValue);
  }

  _SymmetryRange? _rangeOfRow(Mark mark, DataRow row) {
    final values = <double>[];
    for (final value in row.resolvePosValues(!isY)) {
      final number = TransformUtil.toFiniteDouble(value);
      if (number != null) values.add(number);
    }
    if (values.isEmpty) return null;
    if (values.length == 1 && _usesZeroBaseline(mark)) {
      values.add(0);
    }
    return _SymmetryRange(values.reduce(math.min), values.reduce(math.max));
  }

  bool _usesZeroBaseline(Mark mark) {
    return dim.isPosDim && mark.markType.baseLineBegin0;
  }

  void _offsetRow(Mark mark, DataRow row, double offset) {
    if (_materializeImplicitRange(mark, row, offset)) {
      return;
    }
    for (final dim in dimSet) {
      final value = row.get(dim);
      final shifted = _offsetValue(value, offset);
      if (shifted != null) row[dim] = shifted;
    }
  }

  bool _materializeImplicitRange(Mark mark, DataRow row, double offset) {
    if (!_usesZeroBaseline(mark)) return false;

    final presentDims = dimSet.where(row.containsKey).toList();
    if (presentDims.length != 1) return false;

    final value = row.get(presentDims.first);
    if (value is Iterable) return false;

    final number = TransformUtil.toFiniteDouble(value);
    if (number == null) return false;

    final start = offset;
    final end = number + offset;
    row[startDim] = start;
    row[endDim] = end;
    row[dim] = math.max(start, end);
    return true;
  }

  Object? _offsetValue(Object? value, double offset) {
    final number = TransformUtil.toFiniteDouble(value);
    if (number != null) {
      return number + offset;
    }
    if (value is Iterable) {
      var changed = false;
      final result = value.map((item) {
        final shifted = _offsetValue(item, offset);
        if (shifted != null) {
          changed = true;
          return shifted;
        }
        return item;
      }).toList();
      return changed ? result : null;
    }
    return null;
  }

  @override
  List<Object?> get props => [groupBy, isY];

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([...groupBy]);
}

final class _SymmetryRange {
  final double min;
  final double max;

  const _SymmetryRange(this.min, this.max);

  double get center => (min + max) / 2;
}

final class _SymmetryGroupRange {
  final List<DataRow> rows;
  final _SymmetryRange range;

  const _SymmetryGroupRange(this.rows, this.range);
}
