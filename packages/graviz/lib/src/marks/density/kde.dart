import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

typedef KernelFunction = double Function(double value);

abstract class KdeTransform extends GeneralDataTransform {
  final List<String> fields;

  final KernelFunction method;

  final double? bandwidth;

  final List<String> groupBy;

  // 结果字段，单字段时，y 为 x 值对应的概率
  final List<String> asFields;

  const KdeTransform({
    required this.fields,
    required this.method,
    this.bandwidth,
    this.groupBy = const [],
    required this.asFields,
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(
    List<Map<String, Object?>> input,
  ) async {
    if (input.isEmpty) {
      return const [];
    }
    if (groupBy.isEmpty) {
      return transformGroup(input);
    }

    final grouped = DTransformUtil.groupRows(input, groupBy);
    final result = <Map<String, Object?>>[];
    for (final rows in grouped.values) {
      if (rows.isEmpty) {
        continue;
      }
      final groupRows = await transformGroup(rows);
      final retained = DTransformUtil.pickFields(rows.first, groupBy);
      for (final row in groupRows) {
        result.add({...retained, ...row});
      }
    }
    return result;
  }

  FutureOr<List<Map<String, Object?>>> transformGroup(
    List<Map<String, Object?>> input,
  );

  String get xField => DTransformUtil.fieldAt(asFields, 0, 'x');

  String get yField => DTransformUtil.fieldAt(asFields, 1, 'y');

  String get densityField => asFields.length > 2 ? asFields[2] : yField;
}

///regression 核函数概率密度回归 支持单字段或者双字段
class KdeRegressionTransform extends KdeTransform {
  // 数值范围，默认为 x 字段的数值范围
  final List<double>? extent;
  final int steps;

  /// 未指定 extent 时，在样本两端延长的带宽倍数。
  final double bandwidthPadding;

  const KdeRegressionTransform({
    required super.fields,
    super.method = KernelFuns.gaussian,
    this.extent,
    super.bandwidth,
    super.groupBy,
    super.asFields = const ['x', 'y'],
    this.steps = 100,
    this.bandwidthPadding = 0,
  }) : assert(bandwidthPadding >= 0 && bandwidthPadding < double.infinity);

  @override
  FutureOr<List<Map<String, Object?>>> transformGroup(
    List<Map<String, Object?>> input,
  ) {
    if (input.isEmpty || fields.isEmpty) {
      return const [];
    }

    if (fields.length == 1) {
      return _density(input);
    }
    return _regression(input);
  }

  List<Map<String, Object?>> _density(List<Map<String, Object?>> input) {
    final values = DTransformUtil.numbersOf(
      input.map((row) => row[fields[0]]),
      allowDateTime: true,
    );
    if (values.isEmpty) {
      return const [];
    }

    final bw = DTransformUtil.silvermanBandwidth(values, bandwidth);
    final range = DTransformUtil.extentFromValues(values, customExtent: extent);
    final xs = DTransformUtil.sequence(
      range.start - (extent == null ? bw * bandwidthPadding : 0),
      range.end + (extent == null ? bw * bandwidthPadding : 0),
      steps,
      defaultCount: 100,
    );
    return xs
        .map(
          (x) => {
            DTransformUtil.fieldAt(asFields, 0, 'x'): x,
            DTransformUtil.fieldAt(asFields, 1, 'y'): _estimateDensity(
              values,
              x,
              bw,
              method,
            ),
          },
        )
        .toList();
  }

  List<Map<String, Object?>> _regression(List<Map<String, Object?>> input) {
    final points = DTransformUtil.pointsOf(input, fields);
    if (points.isEmpty) {
      return const [];
    }

    final xValues = points.map((point) => point.x).toList();
    final bw = DTransformUtil.silvermanBandwidth(xValues, bandwidth);
    final range = DTransformUtil.extentFromValues(
      xValues,
      customExtent: extent,
    );
    final xs = DTransformUtil.sequence(
      range.start,
      range.end,
      steps,
      defaultCount: 100,
    );
    return xs
        .map(
          (x) => {
            DTransformUtil.fieldAt(asFields, 0, 'x'): x,
            DTransformUtil.fieldAt(asFields, 1, 'y'): _estimateRegression(
              points,
              x,
              bw,
              method,
            ),
          },
        )
        .toList();
  }

  double _estimateDensity(
    List<double> values,
    double x,
    double bw,
    KernelFunction kernel,
  ) {
    final sum = values.fold<double>(
      0,
      (total, value) => total + kernel((x - value) / bw),
    );
    return sum / (values.length * bw);
  }

  double _estimateRegression(
    List<Offset> points,
    double x,
    double bw,
    KernelFunction kernel,
  ) {
    var numerator = 0.0;
    var denominator = 0.0;
    for (final point in points) {
      final weight = kernel((x - point.x) / bw);
      numerator += weight * point.y;
      denominator += weight;
    }
    return denominator == 0 ? double.nan : numerator / denominator;
  }
}

///density 核函数概率密度分布
//用于画核函数概率密度分布热力图，双字段
class KdeDensityTransform extends KdeTransform {
  final List<List<double>>? extent;
  final List<int> steps;

  /// 可选的非负样本权重字段。未设置时各样本等权。
  final String? weightField;

  const KdeDensityTransform({
    required super.fields,
    this.extent,
    this.steps = const [50, 50],
    this.weightField,
    super.method = KernelFuns.gaussian,
    super.bandwidth,
    super.groupBy,
    super.asFields = const ['x', 'y', 'density'],
  });

  @override
  FutureOr<List<Map<String, Object?>>> transformGroup(
    List<Map<String, Object?>> input,
  ) {
    if (input.isEmpty || fields.length < 2) {
      return const [];
    }

    final xs = <double>[];
    final ys = <double>[];
    final weights = <double>[];
    final weightKey = weightField;
    var totalWeight = 0.0;
    for (final row in input) {
      final x = DTransformUtil.toFiniteDouble(
        row[fields[0]],
        allowDateTime: true,
      );
      final y = DTransformUtil.toFiniteDouble(
        row[fields[1]],
        allowDateTime: true,
      );
      final weight = weightKey == null
          ? 1.0
          : DTransformUtil.toFiniteDouble(row[weightKey]);
      if (x == null || y == null || weight == null || weight <= 0) continue;
      xs.add(x);
      ys.add(y);
      weights.add(weight);
      totalWeight += weight;
    }
    if (totalWeight == 0) return const [];

    final bw = DTransformUtil.silvermanBandwidth([...xs, ...ys], bandwidth);
    final xRange = DTransformUtil.extentFromValues(
      xs,
      customExtent: _customExtentAt(0),
    );
    final yRange = DTransformUtil.extentFromValues(
      ys,
      customExtent: _customExtentAt(1),
    );
    final xSeq = DTransformUtil.sequence(
      xRange.start,
      xRange.end,
      steps.isNotEmpty ? steps[0] : 50,
      defaultCount: 50,
    );
    final ySeq = DTransformUtil.sequence(
      yRange.start,
      yRange.end,
      steps.length > 1 ? steps[1] : 50,
      defaultCount: 50,
    );
    // 二维核可分离，沿各轴缓存核值，避免为每个网格交点重复求值。
    final yKernels = [
      for (final y in ySeq)
        [for (final sample in ys) method((y - sample) / bw)],
    ];
    final normalizer = totalWeight * bw * bw;
    final xOutput = DTransformUtil.fieldAt(asFields, 0, 'x');
    final yOutput = DTransformUtil.fieldAt(asFields, 1, 'y');
    final densityOutput = DTransformUtil.fieldAt(asFields, 2, 'density');
    final result = <Map<String, Object?>>[];
    for (final x in xSeq) {
      final xKernel = [
        for (var i = 0; i < xs.length; i++)
          method((x - xs[i]) / bw) * weights[i],
      ];
      for (var j = 0; j < ySeq.length; j++) {
        final yKernel = yKernels[j];
        var density = 0.0;
        for (var i = 0; i < xKernel.length; i++) {
          density += xKernel[i] * yKernel[i];
        }
        result.add({
          xOutput: x,
          yOutput: ySeq[j],
          densityOutput: density / normalizer,
        });
      }
    }
    return result;
  }

  List<double>? _customExtentAt(int index) {
    final custom = extent;
    if (custom != null && index < custom.length && custom[index].length >= 2) {
      return custom[index];
    }
    return null;
  }
}

final class KernelFuns {
  KernelFuns._();

  static double cosine(double u) =>
      u.abs() <= 1 ? math.pi / 4 * math.cos(math.pi * u / 2) : 0.0;

  static double epanechnikov(double u) =>
      u.abs() <= 1 ? 0.75 * (1 - u * u) : 0.0;

  static double quartic(double u) =>
      u.abs() <= 1 ? 15 / 16 * math.pow(1 - u * u, 2).toDouble() : 0.0;

  static double triangular(double u) => u.abs() <= 1 ? 1 - u.abs() : 0.0;

  static double tricube(double u) => u.abs() <= 1
      ? 70 / 81 * math.pow(1 - math.pow(u.abs(), 3), 3).toDouble()
      : 0.0;

  static double triWeight(double u) =>
      u.abs() <= 1 ? 35 / 32 * math.pow(1 - u * u, 3).toDouble() : 0.0;

  static double uniform(double u) => u.abs() <= 1 ? 0.5 : 0.0;

  static double gaussian(double u) =>
      1 / math.sqrt(2 * math.pi) * math.exp(-0.5 * u * u);
}
