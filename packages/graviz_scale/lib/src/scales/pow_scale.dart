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
    final power = _validateExponent(exponent);
    final inverse = 1 / power;
    if (power == 1) return [ContinuousScale.identity, ContinuousScale.identity];
    return [
      (x) => ScaleUtils.signedPow(x as num, power),
      (x) => ScaleUtils.signedPow(x as num, inverse),
    ];
  }

  static num _validateExponent(num value) {
    if (!value.isFinite || value == 0) {
      throw ArgumentError.value(
        value,
        'exponent',
        'Expected a finite nonzero exponent',
      );
    }
    return value;
  }

  @override
  void update({
    List<num>? domain,
    List<num>? range,
    num? unknown,
    bool? nice,
    bool? clamp,
    bool? round,
    Object Function(num t) Function(Object a, Object b)? interpolate,
    int? tickCount,
    TickMethod? tickMethod,
    TickMethod? niceTickMethod,
    List<BreakOptions>? breaks,
    num? exponent,
  }) {
    if (exponent != null) this.exponent = _validateExponent(exponent);
    super.update(
      domain: domain,
      range: range,
      unknown: unknown,
      nice: nice,
      clamp: clamp,
      round: round,
      interpolate: interpolate,
      tickCount: tickCount,
      tickMethod: tickMethod,
      niceTickMethod: niceTickMethod,
      breaks: breaks,
    );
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
