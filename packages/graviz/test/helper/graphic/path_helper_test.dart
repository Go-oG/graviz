import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  group('PathHelper.sampleCurve', () {
    test('直线按步长线性采样且端点精确', () {
      final curve = Curve(
        start: Offset.zero,
        c1: Offset.zero,
        c2: const Offset(100, 0),
        end: const Offset(100, 0),
      );

      final samples = PathHelper.sampleCurve(curve, step: 10);

      expect(samples.first.position, Offset.zero);
      expect(samples.first.length, 0);
      expect(samples.last.position, const Offset(100, 0));
      expect(samples.last.length, closeTo(100, 1e-9));
      expect(samples, hasLength(11));
      for (final sample in samples) {
        expect(sample.position.dy, 0);
        expect(sample.position.dx, closeTo(sample.length, 1e-9));
      }
    });

    test('长直线限制采样点数', () {
      final curve = Curve(
        start: Offset.zero,
        c1: Offset.zero,
        c2: const Offset(6400, 0),
        end: const Offset(6400, 0),
      );

      final samples = PathHelper.sampleCurve(curve, step: 2);

      expect(samples.first.position, Offset.zero);
      expect(samples.last.position, const Offset(6400, 0));
      expect(samples.length, lessThanOrEqualTo(66));
    });

    test('曲线仍按长度采样并以终点结束', () {
      final curve = Curve(
        start: Offset.zero,
        c1: const Offset(0, 100),
        c2: const Offset(100, 100),
        end: const Offset(100, 0),
      );

      final samples = PathHelper.sampleCurve(curve, step: 10);

      expect(curve.isLine, isFalse);
      expect(samples.first.position, Offset.zero);
      expect(samples.last.position, const Offset(100, 0));
      expect(samples.last.length, closeTo(curve.length, 1e-6));
      for (var i = 1; i < samples.length; i++) {
        expect(samples[i].length, greaterThan(samples[i - 1].length));
      }
    });
  });
}
