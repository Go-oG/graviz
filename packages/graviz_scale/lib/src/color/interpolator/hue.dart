/// 色相数值插值器
class HueInterpolator {
  const HueInterpolator();

  double lerp(
    double startHue,
    double endHue,
    double t, {
    bool useLong = false,
  }) {
    var d = endHue - startHue;
    if (d == 0 || d.isNaN) {
      return normalize(startHue.isNaN ? endHue : startHue);
    }
    if (!useLong && (d > 180 || d < -180)) {
      d -= 360 * (d / 360).round();
    }
    return normalize(startHue + d * t);
  }

  double normalize(double hue) {
    final normalized = hue % 360;
    if (normalized == 0) {
      return 0;
    }
    return normalized < 0 ? normalized + 360 : normalized;
  }
}
