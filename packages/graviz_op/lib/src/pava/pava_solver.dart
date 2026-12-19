import 'dart:math' as math;

/// 拟合值沿输入顺序的单调方向
enum PavaOrder {
  /// 单调递增
  nondecreasing,

  /// 单调递减
  nonincreasing,
}

/// 一个待拟合点的目标值及约束
class PavaPoint {
  const PavaPoint({
    required this.target,
    this.weight = 1,
    this.lowerBound,
    this.upperBound,
    this.minGapFromPrevious,
  });

  /// 希望拟合值尽量接近的有限坐标
  final num target;

  /// 平方误差的权重权重越大，偏离目标值的代价越高
  /// 权重必须为有限的正数
  final num weight;

  /// 原始坐标系中的下界`null` 或负无穷表示无下界
  final num? lowerBound;

  /// 原始坐标系中的上界`null` 或正无穷表示无上界
  /// 上下界相等时，该点固定在这个坐标
  final num? upperBound;

  /// 沿 [PavaOrder] 指定的方向，本点与前一点之间的最小间距
  /// 为 `null` 时使用求解器的 `minGap`，首项没有前一点，须留空
  /// 指定的间距必须是有限的非负数
  final num? minGapFromPrevious;
}

/// 使用加权最小二乘法进行保序回归，时间和空间复杂度均为 O(n)
///
/// 按显示顺序传入标签的中心坐标，
/// 就能在保持标签顺序的同时调整它们的位置
///
/// ```dart
/// final labelCenters = const PavaSolver().solve(
///   const [
///     PavaPoint(target: 20, lowerBound: 6, upperBound: 54),
///     PavaPoint(target: 23, lowerBound: 6, upperBound: 54),
///     PavaPoint(target: 45, lowerBound: 6, upperBound: 54),
///   ],
///   minGap: 12,
/// ); // [15.5, 27.5, 45.0]
/// ```
///
class PavaSolver {
  const PavaSolver();

  /// 在 [order] 和 [minGap] 指定的约束下拟合 [points]
  ///
  /// 顺序、上下界和间距约束无法同时满足时，抛出 [StateError]
  List<double> solve(
    List<PavaPoint> points, {
    num minGap = 0,
    PavaOrder order = PavaOrder.nondecreasing,
  }) {
    final fitted = trySolve(points, minGap: minGap, order: order);
    if (fitted == null) {
      throw StateError('The PAVA bounds, order, and gaps are infeasible.');
    }
    return fitted;
  }

  /// 在满足 [order]、各点上下界和相邻间距的条件下，拟合 [points] 并最小化加权平方误差之和。
  ///
  /// [minGap] 是相邻点的默认最小间距，必须为有限的非负数。
  /// 后一个点可用 [PavaPoint.minGapFromPrevious] 覆盖该对点的间距。
  ///
  /// **返回值**
  ///
  /// - 求解成功时返回 `List<double>`，其中第 `i` 项是 `points[i]` 在原始坐标系中的拟合坐标
  ///   列表与 [points] 等长，并保留输入顺序
  /// - 输入为空且参数有效时，返回空列表
  /// - 上下界、单调方向和间距约束无法同时满足时，返回 `null`
  ///
  /// 参数无效时抛出 [ArgumentError]。拟合坐标超出双精度浮点数的有限范围时，抛出 [StateError]
  List<double>? trySolve(
    List<PavaPoint> points, {
    num minGap = 0,
    PavaOrder order = PavaOrder.nondecreasing,
  }) {
    final count = points.length;
    final increasing = order == PavaOrder.nondecreasing;
    final defaultGap = _checkGap(minGap, 'minimumGap');

    // 减去累计间距后，带间距约束的问题就转化成普通保序回归
    // 展开各数据块前，先用结果列表暂存这些偏移量
    final fitted = List<double>.filled(count, 0);
    final blocks = <_PavaBlock>[];
    var offset = 0.0;
    var prefixLower = -double.infinity;
    var feasible = true;

    for (var i = 0; i < count; i++) {
      final point = points[i];
      final gapOverride = point.minGapFromPrevious;
      if (i > 0) {
        offset += gapOverride == null
            ? defaultGap
            : _checkGap(gapOverride, 'points[$i].minimumGapFromPrevious');
        if (!offset.isFinite) {
          throw ArgumentError('The cumulative minimum gap must be finite.');
        }
      } else if (gapOverride != null) {
        throw ArgumentError.value(
          gapOverride,
          'points[0].minimumGapFromPrevious',
          'the first point has no predecessor',
        );
      }
      fitted[i] = offset;

      final target = point.target.toDouble();
      if (!target.isFinite) {
        throw ArgumentError.value(
          target,
          'points[$i].target',
          'must be finite',
        );
      }
      final weight = point.weight.toDouble();
      if (!weight.isFinite || weight <= 0) {
        throw ArgumentError.value(
          weight,
          'points[$i].weight',
          'must be finite and positive',
        );
      }
      final lower = point.lowerBound?.toDouble() ?? -double.infinity;
      final upper = point.upperBound?.toDouble() ?? double.infinity;
      if (lower.isNaN || lower == double.infinity) {
        throw ArgumentError.value(
          lower,
          'points[$i].lowerBound',
          'invalid bound',
        );
      }
      if (upper.isNaN || upper == -double.infinity) {
        throw ArgumentError.value(
          upper,
          'points[$i].upperBound',
          'invalid bound',
        );
      }

      final blockLower = _removeGap(increasing ? lower : -upper, offset);
      final blockUpper = _removeGap(increasing ? upper : -lower, offset);
      final mean = _removeGap(increasing ? target : -target, offset);
      prefixLower = math.max(prefixLower, blockLower);
      feasible = feasible && prefixLower <= blockUpper;
      if (!feasible) continue;

      var block = _PavaBlock(
        start: i,
        end: i + 1,
        mean: mean,
        weightScale: weight,
        scaledWeight: 1,
        lower: blockLower,
        upper: blockUpper,
      );
      while (blocks.isNotEmpty && blocks.last.value > block.value) {
        block = blocks.removeLast().merge(block);
      }
      blocks.add(block);
    }
    if (!feasible) return null;

    for (final block in blocks) {
      final value = block.value;
      for (var i = block.start; i < block.end; i++) {
        final coordinate = value + fitted[i];
        if (!coordinate.isFinite) {
          throw StateError('A fitted coordinate exceeds the finite range.');
        }
        fitted[i] = increasing ? coordinate : -coordinate;
      }
    }
    return fitted;
  }
}

double _checkGap(num value, String name) {
  if (!value.isFinite || value < 0) {
    throw ArgumentError.value(value, name, 'must be finite and nonnegative');
  }
  return value.toDouble();
}

double _removeGap(double coordinate, double offset) {
  final shifted = coordinate - offset;
  if (coordinate.isFinite && !shifted.isFinite) {
    throw ArgumentError(
      'A coordinate exceeds the finite range after applying gaps.',
    );
  }
  return shifted;
}

class _PavaBlock {
  const _PavaBlock({
    required this.start,
    required this.end,
    required this.mean,
    required this.weightScale,
    required this.scaledWeight,
    required this.lower,
    required this.upper,
  });

  final int start;
  final int end;
  final double mean;
  final double weightScale;
  final double scaledWeight;
  final double lower;
  final double upper;

  double get value => mean.clamp(lower, upper);

  _PavaBlock merge(_PavaBlock right) {
    // 用两块中较大的单项权重作为缩放基准，避免块权重之和溢出
    final scale = math.max(weightScale, right.weightScale);
    final leftWeight = scaledWeight * (weightScale / scale);
    final rightWeight = right.scaledWeight * (right.weightScale / scale);
    final total = leftWeight + rightWeight;
    final difference = right.mean - mean;
    // 从权重较大的块均值出发进行插值幅度较大的异号均值相减溢出时，
    // 改用归一化权重直接求加权和
    final combinedMean = !difference.isFinite
        ? mean * (leftWeight / total) + right.mean * (rightWeight / total)
        : leftWeight >= rightWeight
        ? mean + difference * (rightWeight / total)
        : right.mean - difference * (leftWeight / total);
    return _PavaBlock(
      start: start,
      end: right.end,
      mean: combinedMean,
      weightScale: scale,
      scaledWeight: total,
      lower: math.max(lower, right.lower),
      upper: math.min(upper, right.upper),
    );
  }
}
