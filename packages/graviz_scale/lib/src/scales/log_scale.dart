import 'package:graviz_scale/graviz_scale.dart';

/// 对数连续尺度
class LogScale extends ContinuousScale<num, num> {
  num base;

  LogScale({
    super.domain = const [1, 10],
    super.range = const [0, 1],
    super.unknown,
    super.nice = false,
    super.clamp = false,
    super.round = false,
    this.base = 10,
    super.tickMethod = TickMethods.d3Log,
    super.niceTickMethod = TickMethods.d3LogNice,
    super.interpolate = ScaleUtils.createInterpolateValue,
    super.tickCount = 5,
  }) {
    ScaleUtils.checkLogScaleArgs(domain.first, domain.last, base);
  }

  @override
  TickOption getTickOption() => D3LogTickOptions(base: base);

  /// 创建对数和指数反变换
  @override
  List<ScaleTransform> chooseTransforms() {
    ScaleUtils.checkLogScaleArgs(domain.first, domain.last, base);
    final shouldReflect = asNum(domain.first) < 0;
    final log = LogTransforms.logs(base, shouldReflect);
    final pow = LogTransforms.pows(base, shouldReflect);
    return [(x) => log(asNum(x)), (x) => pow(asNum(x))];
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
    num? base,
  }) {
    if (base != null) this.base = base;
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
  ScaleType get scaleType => ScaleType.log;
}
