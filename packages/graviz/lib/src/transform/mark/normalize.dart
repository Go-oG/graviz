import 'dart:math' as math;

import 'package:graviz/graviz.dart';

/// 值归一化转换
/// 按分组计算基准值，并将目标通道的区间值除以该基准
final class NormalizeMarkTransform extends MarkTransform {
  final Dim channel;

  /// 用于独立计算归一化基准的分组维度
  final List<Dim> groupBy;

  /// 归一化基准类型，决定如何计算归一化的基准值
  final NormalizeType basis;

  /// 自定义归一化基准函数，当提供时将优先于 [basis] 使用
  final NormalizeBasisFn? customBasis;

  /// 是否将比值归一化结果限定在 [0, 1] 区间，默认 true
  /// 当数据包含负值或基准可能为负时，可设为 false 保留原始比例
  final bool clamp;

  const NormalizeMarkTransform({
    this.groupBy = const [Dim.x],
    this.channel = Dim.y,
    this.basis = NormalizeType.max,
    this.customBasis,
    this.clamp = true,
  });

  //
  // const NormalizeMarkTransform.ofX({
  //   this.groupBy = const [Dim.y],
  //   this.channel = Dim.x,
  //   this.basis = NormalizeType.max,
  //   this.customBasis,
  //   this.clamp = true,
  // });

  @override
  List<Object?> get props => [groupBy, channel, basis, customBasis, clamp];

  @override
  Set<Dim> get dataDimSets => Set.unmodifiable([...groupBy, channel]);

  @override
  List<DataRow> onPreBuild(context, mark, List<DataRow> input) {
    if (input.isEmpty) return input;

    final groups = _groupIndices(input, groupBy);

    for (final entry in groups.entries) {
      final indices = entry.value;
      if (indices.isEmpty) continue;

      final groupRows = <DataRow>[];
      final values = <num>[];

      for (final i in indices) {
        final row = input[i];
        groupRows.add(row);
        values.addAll(rowDimValues(row, channel).map(_toFiniteNum).nonNulls);
      }

      if (values.isEmpty) continue;

      final nb = _computeBasis(values, indices, groupRows);
      if (nb == null) continue;

      for (final row in groupRows) {
        _normalizeChannel(row, nb);
      }
    }

    return input;
  }

  Map<String, List<int>> _groupIndices(List<DataRow> input, List<Dim> groupBy) {
    final result = <String, List<int>>{};

    for (var i = 0; i < input.length; i++) {
      final d = input[i];
      final key = groupBy
          .map(
            (channel) =>
                '$channel:${GroupUtil.groupKey(rowDimValues(d, channel))}',
          )
          .join('|');

      result.putIfAbsent(key, () => <int>[]).add(i);
    }

    return result;
  }

  /// 根据 [basis] 类型或 [customBasis] 计算归一化基准
  /// 返回 null 表示该组数据无法归一化（如基准为零或数据不足）
  _NormalizeBasis? _computeBasis(
    List<num> values,
    List<int> indices,
    List<DataRow> groupRows,
  ) {
    // customBasis 优先
    if (customBasis != null) {
      final b = customBasis!(indices, groupRows, values);
      if (!b.isFinite || b == 0) return null;
      return _NormalizeBasis.ratio(b);
    }

    switch (basis) {
      case NormalizeType.deviation:
        if (values.length <= 1) return null;
        final mean = values.fold<num>(0, (a, b) => a + b) / values.length;
        final variance =
            values
                .map((v) {
                  final d = v - mean;
                  return (d * d) as num;
                })
                .fold<num>(0, (a, b) => a + b) /
            (values.length - 1);
        final stddev = math.sqrt(variance);
        if (stddev == 0) return null;
        return _NormalizeBasis.deviation(mean, stddev);

      case NormalizeType.first:
        final b = values.first;
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);

      case NormalizeType.last:
        final b = values.last;
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);

      case NormalizeType.max:
        final b = values.reduce((a, b) => a > b ? a : b);
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);

      case NormalizeType.min:
        final b = values.reduce((a, b) => a < b ? a : b);
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);

      case NormalizeType.mean:
        final b = values.fold<num>(0, (a, b) => a + b) / values.length;
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);

      case NormalizeType.median:
        final b = TransformUtil.median(values);
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);

      case NormalizeType.sum:
        final b = values.fold<num>(0, (a, b) => a + b);
        if (b == 0) return null;
        return _NormalizeBasis.ratio(b);
    }
  }

  void _normalizeChannel(DataRow d, _NormalizeBasis nb) {
    if (channel.isXPos) {
      _normalizeDim(d, Dim.x, nb);
      _normalizeDim(d, Dim.x0, nb);
      _normalizeDim(d, Dim.x1, nb);
      return;
    }
    if (channel.isYPos) {
      _normalizeDim(d, Dim.y, nb);
      _normalizeDim(d, Dim.y0, nb);
      _normalizeDim(d, Dim.y1, nb);
      return;
    }
    _normalizeDim(d, channel, nb);
  }

  void _normalizeDim(DataRow row, Dim dim, _NormalizeBasis nb) {
    final normalized = _normalizeValue(row.get(dim), nb);
    if (normalized != null) {
      row.set(dim, normalized);
    }
  }

  Object? _normalizeValue(Object? value, _NormalizeBasis nb) {
    if (value is num) {
      if (!value.isFinite) return value;
      if (nb.isDeviation) {
        // z-score: (value - mean) / stddev
        return ((value - nb.offset) / nb.basis).toDouble();
      }
      // 比值归一化: value / basis
      final normalized = value / nb.basis;
      return clamp
          ? normalized.clamp(0.0, 1.0).toDouble()
          : normalized.toDouble();
    }
    if (value is Iterable) {
      return value.map((e) => _normalizeValue(e, nb) ?? e).toList();
    }
    return null;
  }

  num? _toFiniteNum(Object? value) {
    if (value is num && value.isFinite) {
      return value;
    }
    return null;
  }
}

/// 内部类，封装归一化基准信息
final class _NormalizeBasis {
  /// 基准值（比值归一化时为分母，偏差归一化时为标准差）
  final num basis;

  /// 偏移量（偏差归一化时为均值，比值归一化时为 0）
  final num offset;

  /// 是否为偏差（z-score）归一化
  final bool isDeviation;

  const _NormalizeBasis._({
    required this.basis,
    required this.offset,
    required this.isDeviation,
  });

  /// 创建比值归一化基准
  factory _NormalizeBasis.ratio(num basis) =>
      _NormalizeBasis._(basis: basis, offset: 0, isDeviation: false);

  /// 创建偏差（z-score）归一化基准
  factory _NormalizeBasis.deviation(num mean, num stddev) =>
      _NormalizeBasis._(basis: stddev, offset: mean, isDeviation: true);
}

/// 自定义归一化基准函数
///
/// 接收分组内的索引列表、数据行列表和已提取的数值列表，
/// 返回一个数值作为归一化分母。
typedef NormalizeBasisFn =
    num Function(List<int> indices, List<DataRow> group, List<num> values);

/// 归一化基准类型
/// 各类型对应的归一化公式：
/// - [deviation]: z-score 标准化，`(value - mean) / stddev`，无区间限制
/// - [first]: 以首个值为基准，`value / firstValue`，默认限定在 [0, 1]
/// - [last]: 以末个值为基准，`value / lastValue`，默认限定在 [0, 1]
/// - [max]: 以最大值为基准，`value / max`，默认限定在 [0, 1]
/// - [mean]: 以均值为基准，`value / mean`，默认限定在 [0, 1]
/// - [median]: 以中位数为基准，`value / median`，默认限定在 [0, 1]
/// - [min]: 以最小值为基准，`value / min`，默认限定在 [0, 1]
/// - [sum]: 以总和为基准，`value / sum`（占比），默认限定在 [0, 1]
enum NormalizeType { deviation, first, last, max, mean, median, min, sum }
