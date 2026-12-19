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
  }) : interpolator = interpolator ?? ((t) => t);

  @override
  void rebuild() {
    if (breaks?.isNotEmpty == true) {
      throw ArgumentError('Axis breaks are unsupported by $runtimeType');
    }
    prepareDomainAndRange();
    setRange([interpolator(0), interpolator(1)]);
    final normalize = ScaleUtils.createNormalize(domain.first, domain.last);
    output = (value) {
      final t = normalize(value as num);
      final result = interpolator(clamp ? t.clamp(0.0, 1.0) : t);
      return round && result.isFinite ? result.round() : result;
    };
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
    if (breaks?.isNotEmpty == true) {
      throw ArgumentError('Axis breaks are unsupported by $runtimeType');
    }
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
  }

  /// 序列尺度当前不支持反向映射
  @override
  num? invert(num x) => null;

  @override
  ScaleType get scaleType => ScaleType.sequential;
}
