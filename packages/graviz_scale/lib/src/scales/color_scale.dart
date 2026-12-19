import 'dart:ui';

import 'package:d_util/d_util.dart';
import 'package:graviz_scale/graviz_scale.dart';

import '../utils.dart' show ValueNormalizer;

/// 将连续数值映射为颜色的尺度
///
/// 默认预编译精确插值。可设置 lutSize（如 256 或 512）以相邻样本间的
/// RGB 线性插值近似原色带。反查也使用选定的采样方式
final class ColorScale extends Scale<num, Color, num?> {
  final ValueNormalizer _normalizer;
  late final CompiledColorRamp _ramp;
  final ScaleType valueScaleType;
  final double exponent;
  final ColorInterpolator? interpolator;
  final Color Function(double t)? paletteInterpolator;

  ColorScale({
    required num domainMin,
    required num domainMax,
    required List<Color> ranges,
    required ColorInterpolator interpolator,
    int? lutSize,
    this.valueScaleType = ScaleType.color,
    this.exponent = 2,
  }) : interpolator = interpolator,
       _normalizer = ValueNormalizer(
         domainMin,
         domainMax,
         valueScaleType,
         exponent,
       ),
       paletteInterpolator = null,
       super(domain: [domainMin, domainMax], range: ranges) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    checkArgs(ranges.isNotEmpty, 'ranges can not be empty');
    _ramp = interpolator.compile(range, lutSize: lutSize);
  }

  /// 使用已经归一化的颜色插值函数创建颜色尺度
  ColorScale.palette({
    required num domainMin,
    required num domainMax,
    required Color Function(double t) interpolator,
    int? lutSize,
    this.valueScaleType = ScaleType.color,
    this.exponent = 2,
  }) : interpolator = null,
       _normalizer = ValueNormalizer(
         domainMin,
         domainMax,
         valueScaleType,
         exponent,
       ),
       paletteInterpolator = interpolator,
       super(domain: [domainMin, domainMax], range: const []) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    final ramp = CompiledColorRamp(interpolator);
    _ramp = lutSize == null ? ramp : ramp.withLookupTable(lutSize);
  }

  @override
  ScaleType get scaleType => ScaleType.color;

  @override
  Color? map(num x) => _ramp(clampT(_normalizer.normalize(x)));

  /// 取颜色最接近的一个位置。循环或离散色带的反查结果可能不唯一。
  @override
  num? invert(Color x) => _normalizer.denormalize(_ramp.invert(x));
}
