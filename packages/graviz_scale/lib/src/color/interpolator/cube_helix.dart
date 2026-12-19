import 'dart:math';
import 'dart:ui';

import '../color_interpolator.dart';
import '../type.dart';

/// CubeHelix 颜色空间插值器
class CubeHelixInterpolator extends ColorSpaceInterpolator<CubeHelixColor> {
  final bool useLong;
  final double gamma;

  const CubeHelixInterpolator({this.useLong = false, this.gamma = 1});

  static final _converted = Expando<CubeHelixColor>();

  @override
  CubeHelixColor convert(Color color) =>
      _converted[color] ??= CubeHelixColor.fromColor(color);

  @override
  Color mix(CubeHelixColor a, CubeHelixColor b, double alpha, double t) {
    return CubeHelixColor.lerpColor(
      a,
      b,
      t,
      alpha,
      useLong: useLong,
      lightnessT: gamma == 1 ? t : pow(t, gamma).toDouble(),
    );
  }
}
