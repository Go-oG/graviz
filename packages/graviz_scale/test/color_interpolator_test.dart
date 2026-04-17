import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

void main() {
  test('RGB basis 插值缓存不改变结果', () {
    const interpolator = RgbBasicInterpolator();
    final colors = [const Color(0xFF102030), const Color(0xFFA0B0C0), const Color(0xFFFFFFFF)];
    final otherColors = [const Color(0xFF102030), const Color(0xFFA0B0C0), const Color(0xFFFFFFFF)];

    for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final first = interpolator.lerp(colors, t);
      expect(interpolator.lerp(colors, t), first);
      expect(interpolator.lerp(otherColors, t), first);
    }
  });

  test('闭合 RGB basis 插值缓存不改变结果', () {
    const interpolator = RgbBasicClosedInterpolator();
    final colors = [const Color(0xFF102030), const Color(0xFFA0B0C0), const Color(0xFFFFFFFF)];
    final otherColors = [const Color(0xFF102030), const Color(0xFFA0B0C0), const Color(0xFFFFFFFF)];

    for (final t in const [0.0, 0.25, 0.5, 0.75, 1.0]) {
      final first = interpolator.lerp(colors, t);
      expect(interpolator.lerp(colors, t), first);
      expect(interpolator.lerp(otherColors, t), first);
    }
  });
}
