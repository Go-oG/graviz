import 'dart:math' as math;

import 'package:graviz_scale/graviz_scale.dart';

/// 幂函数连续尺度
class PowScale extends ContinuousScale<num, num> {
  num exponent;

  PowScale({
    super.domain = const [0, 1],
    super.range = const [0, 1],
    super.unknown,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    this.exponent = 2,
    super.interpolate = ScaleUtils.createInterpolateValue,
    super.tickCount = 5,
    super.tickMethod = TickMethods.d3Ticks,
    super.niceTickMethod = TickMethods.d3LinearNice,
  });

  @override
  List<ScaleTransform> chooseTransforms() {
    if (exponent == 1) return [(x) => x, (x) => x];
    ScaleTransform transform = (x) => asNum(x) < 0 ? -math.pow(-asNum(x), exponent) : math.pow(asNum(x), exponent);
    num untransform(x) => asNum(x) < 0 ? -math.pow(-asNum(x), 1 / exponent) : math.pow(asNum(x), 1 / exponent);
    if (exponent == 0.5) {
      transform = (x) => asNum(x) < 0 ? -math.sqrt(-asNum(x)) : math.sqrt(asNum(x));
    }
    return [transform, untransform];
  }

  @override
  ScaleType get scaleType => ScaleType.power;
}

/// 平方根尺度，是指数为 0.5 的幂尺度
class SqrtScale extends PowScale {
  SqrtScale({
    super.domain,
    super.range,
    super.unknown,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    super.interpolate = ScaleUtils.createInterpolateValue,
    super.tickCount = 5,
    super.tickMethod = TickMethods.d3Ticks,
  }) : super(exponent: 0.5);
}
