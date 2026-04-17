import 'package:graviz_scale/graviz_scale.dart';

/// 使用单向插值器的连续序列尺度
class SequentialScale extends LinearScale {
  num Function(num) interpolator;

  SequentialScale({
    super.domain = const [0, 1],
    super.range = const [0, 1],
    super.unknown,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    super.tickCount = 5,
    super.tickMethod = TickMethods.d3Ticks,
    super.niceTickMethod,
    num Function(num)? interpolator,
  }) : interpolator = interpolator ?? ((t) => t) {
    rebuild();
  }

  @override
  void rebuild() {
    range = [interpolator(0), interpolator(1)];
    final transform = chooseTransforms()[0];
    final clampFn = chooseClamp(transform);
    final transformedDomain = domain.map((value) => transform(value)).map(asNum).toList(growable: false);
    final normalizeValue = ScaleUtils.createNormalize(transformedDomain[0], transformedDomain[1]);
    num normalize(Object? value) => normalizeValue(asNum(value));
    final interp = round
        ? (Object? t) {
            final res = interpolator(asNum(t));
            return res.round();
          }
        : (Object? t) => interpolator(asNum(t));
    output = ScaleUtils.compose(interp, normalize, clampFn, transform);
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
    num Function(num)? interpolator,
  }) {
    if (interpolator != null) this.interpolator = interpolator;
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
    rebuild();
  }

  /// 序列尺度当前不支持反向映射
  @override
  num? invert(num x) => null;

  @override
  ScaleType get scaleType => ScaleType.sequential;
}
