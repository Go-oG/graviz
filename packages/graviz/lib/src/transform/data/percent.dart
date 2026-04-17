import 'dart:async';

import 'package:graviz/graviz.dart';

/// percent 总和百分比
/// 统计某个维度下某个字段的值的和占总和的比例（可以分组）
/// field 是统计发生的字段（求和，求百分比），dimension 是统计的维度字段，
/// 也就是"每个不同的 dimension 下，field 值占总和的百分比"，
/// groupBy 则是分组字段，每一个分组内部独立求百分比（每一个分组内，最后的 percent 字段相加之和为 1）
class PercentTransform extends GeneralDataTransform {
  final String field;
  final String dimension;
  final List<String> groupBy;
  final String asField;

  const PercentTransform({
    required this.field,
    required this.dimension,
    this.groupBy = const [],
    this.asField = 'percent',
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty) {
      return input;
    }

    final grouped = DTransformUtil.groupRows(input, groupBy);
    for (final rows in grouped.values) {
      final dimensionSums = <String, double>{};
      for (final row in rows) {
        final value = DTransformUtil.toFiniteDouble(row[field]);
        if (value == null) {
          continue;
        }
        final key = DTransformUtil.groupKey(row, [dimension]);
        dimensionSums[key] = (dimensionSums[key] ?? 0) + value;
      }

      final total = dimensionSums.values.fold<double>(0, (sum, value) => sum + value);
      for (final row in rows) {
        final key = DTransformUtil.groupKey(row, [dimension]);
        row[asField] = total == 0 ? 0.0 : (dimensionSums[key] ?? 0) / total;
      }
    }
    return input;
  }
}

/// proportion 行数百分比
/// 统计某个维度下某个字段的数据条数占总条数的比例（可以分组）
/// 和 [PercentTransform] 类似，但统计的是数据条目的占比，而不是数据总和的占比
class ProportionTransform extends GeneralDataTransform {
  final String dimension;
  final List<String> groupBy;
  final String asField;

  const ProportionTransform({required this.dimension, this.groupBy = const [], this.asField = 'proportion'});

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty) {
      return input;
    }

    final grouped = DTransformUtil.groupRows(input, groupBy);
    for (final rows in grouped.values) {
      final dimensionCounts = <String, int>{};
      for (final row in rows) {
        final key = DTransformUtil.groupKey(row, [dimension]);
        dimensionCounts[key] = (dimensionCounts[key] ?? 0) + 1;
      }

      final total = rows.length;
      for (final row in rows) {
        final key = DTransformUtil.groupKey(row, [dimension]);
        row[asField] = total == 0 ? 0.0 : (dimensionCounts[key] ?? 0) / total;
      }
    }
    return input;
  }
}
