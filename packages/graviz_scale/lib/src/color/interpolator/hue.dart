/// 色相数值插值器
class HueInterpolator {
  const HueInterpolator();

  double lerp(double startHue, double endHue, double t) {
    var d = endHue - startHue;
    if (d == 0 || d.isNaN) {
      return _normalizeHue(startHue.isNaN ? endHue : startHue);
    }
    if (d > 180 || d < -180) {
      d -= 360 * (d / 360).round();
    }
    return _normalizeHue(startHue + d * t);
  }

  double _normalizeHue(double hue) {
    final normalized = hue % 360;
    if (normalized == 0) {
      return 0;
    }
    return normalized < 0 ? normalized + 360 : normalized;
  }
}
