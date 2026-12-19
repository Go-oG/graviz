import 'dart:ui';

import '../color_interpolator.dart';
import '../type.dart';

/// HCL 颜色空间插值器
class HclInterpolator extends ColorSpaceInterpolator<HClColor> {
  final bool useLong;

  const HclInterpolator({this.useLong = false});

  static final _converted = Expando<HClColor>();

  @override
  HClColor convert(Color color) =>
      _converted[color] ??= HClColor.fromColor(color);

  @override
  Color mix(HClColor a, HClColor b, double alpha, double t) {
    return HClColor.lerpColor(a, b, t, alpha, useLong: useLong);
  }
}
