import 'dart:math' as math;
import 'dart:ui' show PictureRecorder;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('矩形的所有标签位置都返回对应的锚点和对齐方式', () {
    final boundary = RectBoundary.fromLTWH(10, 20, 40, 20);
    const cases = [
      (LabelPosition.topLeft, Offset(10, 20), Alignment.bottomRight),
      (LabelPosition.top, Offset(30, 20), Alignment.bottomCenter),
      (LabelPosition.topRight, Offset(50, 20), Alignment.bottomLeft),
      (LabelPosition.center, Offset(30, 30), Alignment.center),
      (LabelPosition.bottomLeft, Offset(10, 40), Alignment.topRight),
      (LabelPosition.bottomRight, Offset(50, 40), Alignment.topLeft),
      (LabelPosition.bottom, Offset(30, 40), Alignment.topCenter),
      (LabelPosition.centerLeft, Offset(10, 30), Alignment.centerRight),
      (LabelPosition.centerRight, Offset(50, 30), Alignment.centerLeft),
      (LabelPosition.inside, Offset(30, 30), Alignment.center),
      (LabelPosition.outside, Offset(30, 20), Alignment.bottomCenter),
      (LabelPosition.spider, Offset(30, 10), Alignment.bottomCenter),
      (LabelPosition.follow, Offset(30, 30), Alignment.center),
    ];

    for (final (position, anchor, alignment) in cases) {
      final result = position.apply(boundary);
      expect(result.position, anchor, reason: '$position');
      expect(result.align, alignment, reason: '$position');
    }
  });

  test('扇环的标签位置区分内外弧和角度两侧', () {
    final boundary = PolarBoundary(
      center: const Offset(10, 20),
      ir: 2,
      or: 6,
      startAngle: 0.asDegrees,
      endAngle: 90.asDegrees,
    );
    const diagonal = math.sqrt1_2;
    const middle = Offset(10 + 4 * diagonal, 20 + 4 * diagonal);
    const outerMiddle = Offset(10 + 6 * diagonal, 20 + 6 * diagonal);
    const outerAlignment = Alignment(-diagonal, -diagonal);
    const cases = [
      (LabelPosition.topLeft, Offset(16, 20), Alignment.centerLeft),
      (LabelPosition.top, outerMiddle, outerAlignment),
      (LabelPosition.topRight, Offset(10, 26), Alignment.topCenter),
      (LabelPosition.center, middle, Alignment.center),
      (LabelPosition.bottomLeft, Offset(12, 20), Alignment.centerRight),
      (LabelPosition.bottomRight, Offset(10, 22), Alignment.bottomCenter),
      (LabelPosition.bottom, Offset(10 + 2 * diagonal, 20 + 2 * diagonal), Alignment(diagonal, diagonal)),
      (LabelPosition.centerLeft, Offset(14, 20), Alignment.bottomCenter),
      (LabelPosition.centerRight, Offset(10, 24), Alignment.centerRight),
      (LabelPosition.inside, middle, Alignment.center),
      (LabelPosition.outside, outerMiddle, outerAlignment),
      (LabelPosition.spider, outerMiddle, outerAlignment),
      (LabelPosition.follow, middle, Alignment.center),
    ];

    for (final (position, anchor, alignment) in cases) {
      final result = position.apply(boundary);
      expect((result.position - anchor).distance, lessThan(1e-9), reason: '$position');
      expect(result.align.x, closeTo(alignment.x, 1e-9), reason: '$position');
      expect(result.align.y, closeTo(alignment.y, 1e-9), reason: '$position');
    }
  });

  test('图形以裁剪边界定位标签，缩放后再叠加偏移', () {
    final shape = RectShape.fromRect(const Rect.fromLTWH(0, 0, 16, 24))
      ..clipBox = RectBoundary.fromLTWH(4, 6, 8, 8)
      ..transformOrigin = const Offset(2, 4)
      ..setScale(2, 3);
    addTearDown(shape.dispose);

    final result = shape.labelPosition(LabelPosition.top);
    expect(result.position, const Offset(14, 10));
    expect(result.align, Alignment.bottomCenter);
    expect(
      LabelHelper.computeOfShape(shape, LabelPosition.top, const Offset(1, -2)).position,
      const Offset(15, 8),
    );
  });

  test('路径的 follow 标签随可见路径端点移动', () {
    final shape = PathsShape.fromVertex([Offset.zero, const Offset(20, 0)], labelIsFollow: true);
    addTearDown(shape.dispose);
    expect(shape.labelPosition(LabelPosition.follow).position, const Offset(10, 0));

    final recorder = PictureRecorder();
    shape.animationT = 0.75;
    shape.draw(Canvas2.from(() {}, Canvas(recorder)), null, const PaintStyle());
    recorder.endRecording().dispose();

    final result = shape.labelPosition(LabelPosition.follow);
    expect(result.position.dx, closeTo(15, 1e-6));
    expect(result.position.dy, 0);
    expect(result.align, Alignment.center);
  });
}
