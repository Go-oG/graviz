import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// bin.histogram 直方图分箱
final class HistogramBinTransform extends GeneralDataTransform {
  // 对应数轴上的一个点
  final String field;

  // 分箱个数
  final int? bins;

  // 分箱步长（会覆盖bins选项）
  final double? binWidth;

  // 分箱偏移量
  final double offset;

  // 分组（用于层叠直方图）
  final List<String> groupBy;

  // x 为数组，存储了某个分箱的上下限 [x0, x1]
  final List<String> asFields;

  const HistogramBinTransform({
    required this.field,
    this.bins = 30,
    this.binWidth,
    this.offset = 0,
    this.groupBy = const [],
    this.asFields = const ['x', 'count'],
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty) {
      return const [];
    }

    final result = <Map<String, Object?>>[];
    final groups = DTransformUtil.groupRows(input, groupBy);
    for (final rows in groups.values) {
      final values = DTransformUtil.numbersOf(rows.map((row) => row[field]), allowDateTime: true);
      final spec = _BinSpec.fromValues(values, bins: bins, binWidth: binWidth, offset: offset);
      if (spec == null) {
        continue;
      }

      final buckets = <int, int>{};
      for (final value in values) {
        final index = spec.indexOf(value);
        buckets[index] = (buckets[index] ?? 0) + 1;
      }

      final sortedIndexes = buckets.keys.toList()..sort();
      for (final index in sortedIndexes) {
        final output = <String, Object?>{};
        if (rows.isNotEmpty) {
          DTransformUtil.copyFields(rows.first, output, groupBy);
        }
        final range = spec.rangeOf(index);
        output[DTransformUtil.fieldAt(asFields, 0, 'x')] = [range.start, range.end];
        output[DTransformUtil.fieldAt(asFields, 1, 'count')] = buckets[index];
        result.add(output);
      }
    }
    return result;
  }
}

/// bin.quantile 分位值分箱
final class QuantileBinTransform extends GeneralDataTransform {
  // 计算分为值的字段
  final String field;

  // 保存分为值的数组字段
  final String asField;
  final List<String> groupBy;

  // 可选，默认四分位
  final int? fraction;

  // 可选，p参数列表，与 fraction 二选一
  final List<double>? p;

  const QuantileBinTransform({
    required this.field,
    this.asField = '_bin',
    this.groupBy = const [],
    this.fraction = 4,
    this.p,
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty) {
      return input;
    }

    final groups = DTransformUtil.groupRows(input, groupBy);
    for (final rows in groups.values) {
      final values = DTransformUtil.numbersOf(rows.map((row) => row[field]), allowDateTime: true);
      final probabilities = _probabilities();
      final quantiles = probabilities.map((item) => DTransformUtil.quantile(values, item)).toList();
      for (final row in rows) {
        row[asField] = quantiles;
      }
    }
    return input;
  }

  List<double> _probabilities() {
    final custom = p;
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }

    final count = fraction == null || fraction! <= 1 ? 4 : fraction!;
    return List<double>.generate(count - 1, (i) => (i + 1) / count);
  }
}

/// bin.hexagon 六边形分箱
final class HexagonBinTransform extends GeneralDataTransform {
  // 对应坐标轴上的一个点
  final List<String> fields;

  // 两个方向上的分箱个数
  final List<int>? bins;

  // 两个方向上的分箱步长（会覆盖bins的配置）
  final List<double>? binWidth;

  // 两个方向上的分箱偏移量
  final List<double> offset;

  // 是否根据分箱个数调整分箱大小（六边形的半径）
  final bool sizeByCount;

  // 这个点落在的六边形的顶点坐标集，以及每个分箱内的数据条数 default ['x', 'y', 'count']
  final List<String> asFields;

  const HexagonBinTransform({
    required this.fields,
    this.bins = const [30, 30],
    this.binWidth,
    this.offset = const [0, 0],
    this.sizeByCount = false,
    this.asFields = const ['x', 'y', 'count'],
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty || fields.length < 2) {
      return const [];
    }

    final points = DTransformUtil.pointsOf(input, fields, allowYDateTime: true);
    if (points.isEmpty) {
      return const [];
    }

    final width = _binWidth(points.map((point) => point.x), 0);
    final height = _binWidth(points.map((point) => point.y), 1);
    final radius = math.min(width / math.sqrt(3), height / 2);
    if (radius <= 0 || !radius.isFinite) {
      return const [];
    }

    final buckets = <String, List<Offset>>{};
    final bucketCenters = <String, Offset>{};
    for (final point in points) {
      final center = _nearestHexCenter(point, radius);
      final key = '${center.x}:${center.y}';
      buckets.putIfAbsent(key, () => <Offset>[]).add(point);
      bucketCenters[key] = center;
    }

    final maxCount = buckets.values.fold<int>(0, (maxValue, bucket) => math.max(maxValue, bucket.length));
    final result = <Map<String, Object?>>[];
    for (final entry in buckets.entries) {
      final center = bucketCenters[entry.key]!;
      final count = entry.value.length;
      final actualRadius = sizeByCount && maxCount > 0 ? radius * math.sqrt(count / maxCount) : radius;
      final vertices = _hexVertices(center, actualRadius);
      result.add({
        DTransformUtil.fieldAt(asFields, 0, 'x'): vertices.map((point) => point.x).toList(),
        DTransformUtil.fieldAt(asFields, 1, 'y'): vertices.map((point) => point.y).toList(),
        DTransformUtil.fieldAt(asFields, 2, 'count'): count,
      });
    }
    return result;
  }

  Offset _nearestHexCenter(Offset point, double radius) {
    final dx = math.sqrt(3) * radius;
    final dy = 1.5 * radius;
    final ox = offset.isNotEmpty ? offset[0] : 0.0;
    final oy = offset.length > 1 ? offset[1] : 0.0;
    final row = ((point.y - oy) / dy).round();
    final colOffset = row.isOdd ? dx / 2 : 0.0;
    final col = ((point.x - ox - colOffset) / dx).round();
    return Offset(ox + col * dx + colOffset, oy + row * dy);
  }

  List<Offset> _hexVertices(Offset center, double radius) {
    const angles = [math.pi / 2, math.pi / 6, -math.pi / 6, -math.pi / 2, -5 * math.pi / 6, 5 * math.pi / 6];
    return angles
        .map((angle) => Offset(center.x + math.cos(angle) * radius, center.y + math.sin(angle) * radius))
        .toList();
  }

  double _binWidth(Iterable<double> values, int index) {
    final width = binWidth != null && index < binWidth!.length ? binWidth![index] : null;
    if (width != null && width > 0 && width.isFinite) {
      return width;
    }
    final count = bins != null && index < bins!.length && bins![index] > 0 ? bins![index] : 30;
    double? minValue;
    double? maxValue;
    for (final value in values) {
      minValue = minValue == null ? value : math.min(minValue, value);
      maxValue = maxValue == null ? value : math.max(maxValue, value);
    }
    minValue ??= 0;
    maxValue ??= minValue;
    return minValue == maxValue ? 1.0 : (maxValue - minValue) / count;
  }
}

/// bin.rectangle 矩形分箱
final class RectangleBinTransform extends GeneralDataTransform {
  final List<String> fields;
  final List<int>? bins;
  final List<double>? binWidth;
  final List<double> offset;
  final bool sizeByCount;
  final List<String> asFields;

  const RectangleBinTransform({
    required this.fields,
    this.bins = const [30, 30],
    this.binWidth,
    this.offset = const [0, 0],
    this.sizeByCount = false,
    this.asFields = const ['x', 'y', 'count'],
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty || fields.length < 2) {
      return const [];
    }

    final points = DTransformUtil.pointsOf(input, fields, allowYDateTime: true);
    if (points.isEmpty) {
      return const [];
    }

    final xSpec = _BinSpec.fromValues(
      points.map((point) => point.x),
      bins: bins != null && bins!.isNotEmpty ? bins![0] : 30,
      binWidth: binWidth != null && binWidth!.isNotEmpty ? binWidth![0] : null,
      offset: offset.isNotEmpty ? offset[0] : 0.0,
    );
    final ySpec = _BinSpec.fromValues(
      points.map((point) => point.y),
      bins: bins != null && bins!.length > 1 ? bins![1] : 30,
      binWidth: binWidth != null && binWidth!.length > 1 ? binWidth![1] : null,
      offset: offset.length > 1 ? offset[1] : 0.0,
    );
    if (xSpec == null || ySpec == null) {
      return const [];
    }

    final buckets = <String, int>{};
    final indexes = <String, (int, int)>{};
    for (final point in points) {
      final xi = xSpec.indexOf(point.x);
      final yi = ySpec.indexOf(point.y);
      final key = '$xi:$yi';
      buckets[key] = (buckets[key] ?? 0) + 1;
      indexes[key] = (xi, yi);
    }

    final maxCount = buckets.values.fold<int>(0, math.max);
    final result = <Map<String, Object?>>[];
    for (final entry in buckets.entries) {
      final index = indexes[entry.key]!;
      final xRange = xSpec.rangeOf(index.$1);
      final yRange = ySpec.rangeOf(index.$2);
      var x0 = xRange.start;
      var x1 = xRange.end;
      var y0 = yRange.start;
      var y1 = yRange.end;
      if (sizeByCount && maxCount > 0) {
        final ratio = math.sqrt(entry.value / maxCount);
        final cx = (x0 + x1) / 2;
        final cy = (y0 + y1) / 2;
        final hw = (x1 - x0) * ratio / 2;
        final hh = (y1 - y0) * ratio / 2;
        x0 = cx - hw;
        x1 = cx + hw;
        y0 = cy - hh;
        y1 = cy + hh;
      }
      result.add({
        DTransformUtil.fieldAt(asFields, 0, 'x'): [x0, x1, x1, x0],
        DTransformUtil.fieldAt(asFields, 1, 'y'): [y0, y0, y1, y1],
        DTransformUtil.fieldAt(asFields, 2, 'count'): entry.value,
      });
    }
    return result;
  }
}

final class _BinSpec {
  final double start;
  final double width;

  const _BinSpec(this.start, this.width);

  static _BinSpec? fromValues(Iterable<double> values, {int? bins, double? binWidth, double offset = 0}) {
    double? minValue;
    double? maxValue;
    final needsAutoThreshold = bins == null || bins <= 0;
    final collected = needsAutoThreshold ? <double>[] : null;
    for (final value in values) {
      minValue = minValue == null ? value : math.min(minValue, value);
      maxValue = maxValue == null ? value : math.max(maxValue, value);
      collected?.add(value);
    }
    if (minValue == null || maxValue == null) {
      return null;
    }
    final width = binWidth != null && binWidth > 0 && binWidth.isFinite
        ? binWidth
        : (minValue == maxValue
              ? 1.0
              : (maxValue - minValue) / (needsAutoThreshold ? DTransformUtil.thresholdAuto(collected!) : bins));
    if (width <= 0 || !width.isFinite) {
      return null;
    }
    final start = offset + ((minValue - offset) / width).floor() * width;
    return _BinSpec(start, width);
  }

  int indexOf(double value) {
    return ((value - start) / width).floor();
  }

  ({double start, double end}) rangeOf(int index) {
    final rangeStart = start + index * width;
    return (start: rangeStart, end: rangeStart + width);
  }
}
