import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:graviz/graviz.dart';

/// regression 回归曲线;计算两个字段的回归拟合曲线
class RegressionTransform extends GeneralDataTransform {
  final RegressionMethod method;

  // 统计字段
  final List<String> fields;

  // 步长
  final double? bandwidth;
  final int stepCount;

  // 结果集里，x的数值范围
  final List<double>? extent;

  // 结果字段
  final List<String> asFields;

  final int order;

  const RegressionTransform({
    this.method = RegressionMethods.linear,
    required this.fields,
    this.bandwidth,
    this.extent,
    this.asFields = const ['x', 'y'],
    this.order = 2,
    this.stepCount = 300,
  });

  @override
  FutureOr<List<Map<String, Object?>>> transform(List<Map<String, Object?>> input) {
    if (input.isEmpty || fields.length < 2) {
      return const [];
    }

    final points = DTransformUtil.pointsOf(input, fields);
    if (points.length < 2) {
      return const [];
    }

    final fn = method(points, order);
    if (fn == null) {
      return const [];
    }

    final xExtent = DTransformUtil.extentFromValues(points.map((point) => point.x), customExtent: extent);
    final step = _step(xExtent);
    if (step <= 0 || !step.isFinite) {
      return const [];
    }

    final result = <Map<String, Object?>>[];
    for (var x = xExtent.start; x <= xExtent.end + step / 2; x += step) {
      final y = fn(x);
      if (y.isFinite) {
        result.add({DTransformUtil.fieldAt(asFields, 0, 'x'): x, DTransformUtil.fieldAt(asFields, 1, 'y'): y});
      }
    }
    return result;
  }

  double _step(({double start, double end}) extent) {
    final value = bandwidth;
    if (value != null && value > 0 && value.isFinite) {
      return value;
    }
    return (extent.end - extent.start) / stepCount;
  }
}

typedef RegressionPredictor = double Function(double x);

typedef RegressionMethod = RegressionPredictor? Function(List<Offset> points, int order);

final class RegressionMethods {
  RegressionMethods._();

  /// 线性回归 y = a + bx
  static RegressionPredictor? linear(List<Offset> points, int order) {
    final value = _linearCoeff(points);
    if (value == null) return null;
    return (x) => value.$1 + value.$2 * x;
  }

  /// 指数回归 y = ae^(bx)
  static RegressionPredictor? exponential(List<Offset> points, int order) {
    final transformed = <Offset>[];
    for (final point in points) {
      if (point.y <= 0) continue;
      transformed.add(Offset(point.x, math.log(point.y)));
    }
    final value = _linearCoeff(transformed);
    if (value == null) return null;
    return (x) => math.exp(value.$1 + value.$2 * x);
  }

  /// 对数回归 y = a + b ln(x)
  static RegressionPredictor? logarithmic(List<Offset> points, int order) {
    final transformed = <Offset>[];
    for (final point in points) {
      if (point.x <= 0) continue;
      transformed.add(Offset(math.log(point.x), point.y));
    }
    final value = _linearCoeff(transformed);
    if (value == null) return null;
    return (x) => x <= 0 ? double.nan : value.$1 + value.$2 * math.log(x);
  }

  /// 幂回归 y = ax^b
  static RegressionPredictor? power(List<Offset> points, int order) {
    final transformed = <Offset>[];
    for (final point in points) {
      if (point.x <= 0 || point.y <= 0) continue;
      transformed.add(Offset(math.log(point.x), math.log(point.y)));
    }
    final value = _linearCoeff(transformed);
    if (value == null) return null;
    return (x) => x <= 0 ? double.nan : math.exp(value.$1) * math.pow(x, value.$2).toDouble();
  }

  /// 多项式回归 y = a0 + a1x + ... + anx^n
  static RegressionPredictor? polynomial(List<Offset> points, int order) {
    final degree = order <= 0 ? 2 : order;
    if (points.length < degree + 1) {
      return null;
    }

    final size = degree + 1;
    final matrix = List.generate(size, (_) => List<double>.filled(size + 1, 0));
    for (var row = 0; row < size; row++) {
      for (var col = 0; col < size; col++) {
        matrix[row][col] = points.fold<double>(0, (sum, point) => sum + math.pow(point.x, row + col).toDouble());
      }
      matrix[row][size] = points.fold<double>(0, (sum, point) => sum + point.y * math.pow(point.x, row).toDouble());
    }

    final value = _solve(matrix);
    if (value == null) {
      return null;
    }
    return (x) {
      var y = 0.0;
      for (var i = 0; i < value.length; i++) {
        y += value[i] * math.pow(x, i).toDouble();
      }
      return y;
    };
  }

  static (double, double)? _linearCoeff(List<Offset> points) {
    if (points.length < 2) {
      return null;
    }
    final n = points.length;
    final sumX = points.fold<double>(0, (sum, point) => sum + point.x);
    final sumY = points.fold<double>(0, (sum, point) => sum + point.y);
    final sumXY = points.fold<double>(0, (sum, point) => sum + point.x * point.y);
    final sumXX = points.fold<double>(0, (sum, point) => sum + point.x * point.x);
    final denominator = n * sumXX - sumX * sumX;
    if (denominator == 0) {
      return null;
    }
    final slope = (n * sumXY - sumX * sumY) / denominator;
    final intercept = (sumY - slope * sumX) / n;
    return (intercept, slope);
  }

  static List<double>? _solve(List<List<double>> matrix) {
    final n = matrix.length;
    for (var i = 0; i < n; i++) {
      var pivot = i;
      for (var row = i + 1; row < n; row++) {
        if (matrix[row][i].abs() > matrix[pivot][i].abs()) {
          pivot = row;
        }
      }
      if (matrix[pivot][i].abs() < 1e-12) {
        return null;
      }
      if (pivot != i) {
        final temp = matrix[i];
        matrix[i] = matrix[pivot];
        matrix[pivot] = temp;
      }

      final divisor = matrix[i][i];
      for (var col = i; col <= n; col++) {
        matrix[i][col] /= divisor;
      }
      for (var row = 0; row < n; row++) {
        if (row == i) continue;
        final factor = matrix[row][i];
        for (var col = i; col <= n; col++) {
          matrix[row][col] -= factor * matrix[i][col];
        }
      }
    }
    return List<double>.generate(n, (i) => matrix[i][n]);
  }
}
