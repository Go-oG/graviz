import 'dart:ui';

import 'package:d_util/d_util.dart';
import 'package:flutter/painting.dart';
import 'package:graviz_scale/graviz_scale.dart';

/// 将连续数值映射为颜色的尺度
final class ColorScale extends Scale<num, Color, num?> {
  final ScaleType valueScaleType;
  final double exponent;
  final ColorInterpolator? interpolator;
  final Color Function(double t)? paletteInterpolator;

  ColorScale({
    required num domainMin,
    required num domainMax,
    required List<Color> ranges,
    required this.interpolator,
    this.valueScaleType = ScaleType.color,
    this.exponent = 2,
  }) : paletteInterpolator = null,
       super(domain: [domainMin, domainMax], range: ranges) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    checkArgs(ranges.isNotEmpty, 'ranges can not be empty');
    _checkScaleType(valueScaleType, domainMin, domainMax, exponent);
  }

  /// 使用已经归一化的颜色插值函数创建颜色尺度
  ColorScale.palette({
    required num domainMin,
    required num domainMax,
    required Color Function(double t) interpolator,
    this.valueScaleType = ScaleType.color,
    this.exponent = 2,
  }) : interpolator = null,
       paletteInterpolator = interpolator,
       super(domain: [domainMin, domainMax], range: const []) {
    checkArgs(domainMax > domainMin, 'domainMax must > domainMin');
    _checkScaleType(valueScaleType, domainMin, domainMax, exponent);
  }

  static void _checkScaleType(ScaleType scaleType, num domainMin, num domainMax, double exponent) {
    if (scaleType == ScaleType.log) {
      ScaleUtils.checkLogScaleArgs(domainMin, domainMax, 10);
    }
    if (scaleType == ScaleType.power) {
      checkArgs(exponent != 0, 'exponent must not be zero');
    }
  }

  @override
  ScaleType get scaleType => ScaleType.color;

  @override
  Color? map(num x) {
    final t = ScaleUtils.normalizeValue(
      x,
      domain.first,
      domain.last,
      valueScaleType,
      exponent,
    ).clamp(0.0, 1.0).toDouble();
    final paletteInterpolator = this.paletteInterpolator;
    if (paletteInterpolator != null) {
      return paletteInterpolator(t);
    }
    return interpolator!.lerp(range, t);
  }

  @override
  num? invert(Color x) => throw UnsupportedError('ColorScale does not support invert');
}
