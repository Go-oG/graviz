import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz_scale/graviz_scale.dart';

const colors = [Color(0x80112233), Color(0xff99bbde), Color(0xffef8155)];

void main() {
  for (final interpolator in const <ColorInterpolator>[
    RgbInterpolator(),
    RgbBasicInterpolator(),
    RgbBasicClosedInterpolator(),
    LabInterpolator(),
    HclInterpolator(useLong: true),
    HslInterpolator(),
    CubeHelixInterpolator(gamma: 1.3),
    GammaInterpolator(2.2),
  ]) {
    test('${interpolator.runtimeType} compiles an immutable snapshot', () {
      final list = colors.toList();
      final compiled = interpolator.compile(list);
      final initial = compiled(0.25);
      list[0] = const Color(0xffdefeee);
      expect(interpolator.lerp(list, 0.25), isNot(initial));
      for (final t in [0.0, 0.15, 0.25, 0.5, 0.77, 1.0]) {
        expect(compiled(t), interpolator.lerp(colors, t));
      }
      final single = interpolator.compile([colors.first]);
      expect(single(0.7), colors.first);
      expect(single.invert(colors.first), 0);
    });
  }

  test('LUT is optional, preserves endpoints and uses only precomputed samples', () {
    var calls = 0;
    final s = ColorScale.palette(
      domainMin: 0,
      domainMax: 1,
      lutSize: 256,
      interpolator: (t) {
        calls++;
        return Color.lerp(colors.first, colors.last, t)!;
      },
    );
    expect(calls, 256);
    expect(s.map(0), colors.first);
    expect(s.map(1), colors.last);
    expect(s.invert(s.map(0.375)!), closeTo(0.375, 1e-5));
    expect(calls, 256);
    expect(() => const LabInterpolator().compile(colors, lutSize: 1), throwsArgumentError);
  });

  test('RGB and compiled LAB inversion undo log and power normalization', () {
    for (final interpolator in const <ColorInterpolator>[RgbInterpolator(), LabInterpolator()]) {
      for (final (a, b, x, type) in [
        (1, 100, 8.25, ScaleType.log),
        (-100, -1, -11.5, ScaleType.log),
        (-4, 2, -1.4, ScaleType.power),
      ]) {
        final scale = ColorScale(
          domainMin: a,
          domainMax: b,
          ranges: colors,
          interpolator: interpolator,
          valueScaleType: type,
        );
        expect(scale.invert(scale.map(x)!), closeTo(x, 1e-4));
      }
    }
  });

  test('palette factories share instances and search supports empty ranges and forward-only delegates', () {
    expect(identical(Palette.blues(), Palette.blues()), isTrue);
    for (final p in [Palette.blues(), Palette.rdBu(), Palette.viridis(), const _ForwardOnly()]) {
      final scale = ColorScale(domainMin: 0, domainMax: 1, ranges: colors, interpolator: p);
      final sample = scale.map(0.42)!;
      expect(scale.invert(sample), closeTo(0.42, 0.005));
    }
    final p = Palette.blues();
    expect(p.invert(const [], p.lerp(const [], 0.27)), closeTo(0.27, 1e-5));
  });

  test('search reuses one sample per refinement iteration', () {
    var calls = 0;
    final p = PaletteInterpolator((t) {
      calls++;
      return Color.from(alpha: 1, red: t, green: 0, blue: 0);
    });
    final result = p.invert(const [], const Color.from(alpha: 1, red: 0.321, green: 0, blue: 0));
    expect(result, closeTo(0.321, 1e-6));
    expect(calls, lessThanOrEqualTo(282));
  });
}

class _ForwardOnly implements ColorInterpolator {
  const _ForwardOnly();
  @override
  double invert(List<Color> colors, Color curColor) => throw UnsupportedError('no inverse');
  @override
  Color lerp(List<Color> colors, double t) => Color.lerp(colors.first, colors.last, t)!;
}
