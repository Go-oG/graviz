import 'package:d_util/d_util.dart' show checkArgs;
import 'package:graviz_scale/graviz_scale.dart';

/// 以中点为分界的发散型连续尺度
class DivergingScale extends LinearScale {
  num Function(num) interpolator;

  DivergingScale({
    super.domain = const [0, 0.5, 1],
    super.unknown,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    num Function(num)? interpolator,
    super.tickCount = 5,
    super.tickMethod = TickMethods.d3Ticks,
    super.niceTickMethod = TickMethods.d3LinearNice,
  }) : interpolator = interpolator ?? ((t) => t);

  /// 重建发散尺度的三段输出映射
  @override
  void rebuild() {
    if (breaks?.isNotEmpty == true) {
      throw ArgumentError('Axis breaks are unsupported by $runtimeType');
    }
    prepareDomainAndRange();
    checkArgs(domain.length >= 3, 'domain length must >= 3');
    setRange([interpolator(0), interpolator(0.5), interpolator(1)]);
    final left = ScaleUtils.createNormalize(domain[0], domain[1]);
    final right = ScaleUtils.createNormalize(domain[1], domain[2]);
    final mid = domain[1];
    final descending = domain[0] > domain[2];
    output = (value) {
      final x = value as num;
      final t = (x < mid) != descending ? left(x) * 0.5 : (1 + right(x)) * 0.5;
      final result = interpolator(clamp ? t.clamp(0.0, 1.0) : t);
      return round && result.isFinite ? result.round() : result;
    };
  }

  /// 更新发散尺度配置并保持发散插值语义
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

  @override
  num? invert(num x) => null;

  @override
  ScaleType get scaleType => ScaleType.diverging;
}
