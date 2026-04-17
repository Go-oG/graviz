import 'package:d_util/d_util.dart' hide asNum;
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
    super.niceTickMethod = TickMethods.d3Ticks,
  }) : interpolator = interpolator ?? ((t) => t) {
    _rescaleDiverging();
  }

  /// 重建发散尺度的三段输出映射
  void _rescaleDiverging() {
    checkArgs(domain.length >= 3, 'domain length must >= 3');
    range = [interpolator(0), interpolator(0.5), interpolator(1)];
    final transform = chooseTransforms()[0];
    final clampFn = chooseClamp(transform);
    final d = domain.map((value) => transform(value)).map(asNum).toList(growable: false);
    final normalizeLeftValue = ScaleUtils.createNormalize(d[0], d[1]);
    final normalizeRightValue = ScaleUtils.createNormalize(d[1], d[2]);
    final interpolateLeft = ScaleUtils.createInterpolateNumber(0, 0.5);
    final interpolateRight = ScaleUtils.createInterpolateNumber(0.5, 1);
    num normalizeLeft(Object? value) => interpolateLeft(normalizeLeftValue(asNum(value)));
    num normalizeRight(Object? value) => interpolateRight(normalizeRightValue(asNum(value)));
    num normalizeDomain(Object? value) {
      final xv = asNum(value);
      if (d[0] > d[2]) {
        return xv < d[1] ? normalizeRight(xv) : normalizeLeft(xv);
      }
      return xv < d[1] ? normalizeLeft(xv) : normalizeRight(xv);
    }

    final interp = round
        ? (Object? t) {
            final res = interpolator(asNum(t));
            return res.round();
          }
        : (Object? t) => interpolator(asNum(t));
    output = ScaleUtils.compose(interp, normalizeDomain, clampFn, transform);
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
    _rescaleDiverging();
  }

  @override
  num? invert(num x) => null;

  @override
  ScaleType get scaleType => ScaleType.diverging;
}
