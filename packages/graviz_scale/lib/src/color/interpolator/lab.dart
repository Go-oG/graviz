import 'dart:ui';

import '../color_interpolator.dart';
import '../type.dart';

/// LAB 颜色空间插值器
class LabInterpolator extends ColorSpaceInterpolator<LABColor> {
  const LabInterpolator();

  static final _converted = Expando<LABColor>();

  @override
  LABColor convert(Color color) =>
      _converted[color] ??= LABColor.fromColor(color);

  @override
  Color mix(LABColor a, LABColor b, double alpha, double t) {
    return LABColor.lerpColor(a, b, t, alpha);
  }
}
