import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

void main() {
  group('PathsShape 构建', () {
    test('多子路径在 segments 中以 null 分隔', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(10, 0))],
        [CurveUtil.ofLine(const Offset(0, 10), const Offset(10, 10))],
      ]);

      expect(shape.segments.length, 3);
      expect(shape.segments[1], isNull);
      expect(shape.meta.segGroups.length, 2);
    });

    test('拒绝非正的采样步长', () {
      final curves = [
        CurveUtil.ofLine(Offset.zero, const Offset(10, 0)),
      ];
      expect(() => PathsShape([curves], curveSampleStep: 0), throwsArgumentError);
      expect(() => PathsShape([curves], curveSampleStep: -1), throwsArgumentError);
      expect(() => PathsShape([curves], curveSampleStep: double.nan), throwsArgumentError);
    });

    test('闭合子路径会补齐首尾点', () {
      final shape = PathsShape.fromVertex(
        [const Offset(0, 0), const Offset(10, 0), const Offset(0, 10)],
        closed: true,
      );

      expect(shape.rawSegList.first.last.end, const Offset(0, 0));
    });
  });

  group('长度采样', () {
    test('按长度与百分比采样', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ]);

      expect(shape.meta.totalLength, closeTo(100, 1e-6));
      expect(shape.sampleAtLength(50)!.position.dx, closeTo(50, 1e-6));
      expect(shape.sampleAtPercent(0.25)!.position.dx, closeTo(25, 1e-6));
      expect(shape.sampleAtLength(1000)!.position, const Offset(100, 0));
      expect(shape.sampleAtLength(-10)!.position, const Offset(0, 0));
    });

    test('多子路径长度连续且跨间隔采样正确', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(10, 0))],
        [CurveUtil.ofLine(const Offset(0, 10), const Offset(10, 10))],
      ]);

      expect(shape.meta.totalLength, closeTo(20, 1e-6));
      final point = shape.sampleAtLength(15)!;
      expect(point.position.dx, closeTo(5, 1e-6));
      expect(point.position.dy, closeTo(10, 1e-6));
      expect(point.subPathIndex, 1);
    });
  });

  group('虚线', () {
    test('按 dash 生成可见长度范围并随动画裁剪', () {
      final shape = PathsShape(
        [
          [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
        ],
        dash: const [10, 5],
      );

      expect(shape.meta.dashRanges.take(2).toList(), [
        const DoubleRange(0, 10),
        const DoubleRange(15, 25),
      ]);

      final visible = shape.meta.visibleDashRanges(17);
      expect(visible.last, const DoubleRange(15, 17));
      expect(shape.meta.visibleDashRanges(shape.meta.totalLength), same(shape.meta.dashRanges));
    });
  });

  group('路径范围', () {
    test('按长度范围裁剪路径并命中缓存', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ]);
      final ranges = [const DoubleRange(10, 20)];

      final path = shape.meta.pathForRanges(ranges);
      expect(path, isNotNull);
      expect(path!.getBounds(), const Rect.fromLTRB(10, 0, 20, 0));
      expect(identical(path, shape.meta.pathForRanges(ranges)), isTrue);
    });
  });

  group('命中测试', () {
    test('使用 2px 容差', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ]);

      expect(shape.contains(const Offset(50, 1)), isTrue);
      expect(shape.contains(const Offset(50, 10)), isFalse);
    });
  });

  group('样式范围', () {
    test('rangeStyles 为只读视图且支持增量添加', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ]);
      const style = PaintStyle(strokeColor: Color(0xFFFF0000));

      shape.addStyle(const PathStyleRange(start: 0, end: 10, style: style));
      shape.addStyle(const PathStyleRange(start: 20, end: 30, style: style));

      expect(shape.rangeStyles.length, 2);
      expect(
        () => shape.rangeStyles.add(const PathStyleRange(start: 0, end: 1, style: style)),
        throwsUnsupportedError,
      );
      expect(
        () => shape.setStyles([const PathStyleRange(start: double.nan, end: 1, style: style)]),
        throwsArgumentError,
      );
    });
  });

  group('变宽路径', () {
    test('直线按回调生成对称的填充轮廓', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ], widthByPercent: (_) => 10);

      final path = shape.meta.ribbonPathForRanges(
        [const DoubleRange(0, 100)],
        shape.widthByPercent!,
      );

      expect(path, isNotNull);
      final bounds = path!.getBounds();
      expect(bounds.left, closeTo(0, 1e-6));
      expect(bounds.top, closeTo(-5, 1e-6));
      expect(bounds.right, closeTo(100, 1e-6));
      expect(bounds.bottom, closeTo(5, 1e-6));
    });

    test('线宽随路径百分比变化', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ], widthByPercent: (percent) => 20 * percent);

      final path = shape.meta.ribbonPathForRanges(
        [const DoubleRange(0, 100)],
        shape.widthByPercent!,
      );

      expect(path, isNotNull);
      final bounds = path!.getBounds();
      expect(bounds.left, closeTo(0, 1e-6));
      expect(bounds.right, closeTo(100, 1e-6));
      expect(bounds.top, closeTo(-10, 1e-6));
      expect(bounds.bottom, closeTo(10, 1e-6));
    });

    test('按长度范围裁剪变宽轮廓', () {
      final shape = PathsShape([
        [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
      ], widthByPercent: (_) => 10);

      final path = shape.meta.ribbonPathForRanges(
        [const DoubleRange(20, 60)],
        shape.widthByPercent!,
      );

      expect(path, isNotNull);
      final bounds = path!.getBounds();
      expect(bounds.left, closeTo(20, 1e-6));
      expect(bounds.right, closeTo(60, 1e-6));
      expect(bounds.top, closeTo(-5, 1e-6));
      expect(bounds.bottom, closeTo(5, 1e-6));
    });

    test('fromVertex 透传变宽回调', () {
      final shape = PathsShape.fromVertex(
        [const Offset(0, 0), const Offset(10, 0)],
        widthByPercent: (_) => 6,
      );

      expect(shape.widthByPercent, isNotNull);
      expect(shape.widthByPercent!(0.5), 6);
    });
  });

  test('PathPoint.copyWith 使用与字段一致的参数名', () {
    const point = PathPoint(
      position: Offset.zero,
      tangent: Offset(1, 0),
      normal: Offset(0, 1),
      globalLen: 0,
      localLen: 0,
      subPathIndex: 0,
      curveIndex: 0,
    );

    final copied = point.copyWith(globalLen: 5, localLen: 2);
    expect(copied.globalLen, 5);
    expect(copied.localLen, 2);
  });

  test('绘制流程覆盖直线、曲线、虚线与样式区间', () {
    final line = PathsShape.fromVertex(
      [const Offset(0, 0), const Offset(50, 20), const Offset(100, 0)],
      dash: const [6, 3],
    )..animationT = 0.5;

    final curve = PathsShape(
      [
        [
          Curve(
            start: const Offset(0, 0),
            c1: const Offset(20, 40),
            c2: const Offset(80, -40),
            end: const Offset(100, 0),
          ),
        ],
      ],
      dash: const [8, 4],
      curveDashByPath: false,
    )..animationT = 0.35;

    final styled =
        PathsShape(
            [
              [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
            ],
            dash: const [5, 5],
          )
          ..animationT = 0.6
          ..setStyles([
            const PathStyleRange(start: 0, end: 30, style: PaintStyle(strokeColor: Color(0xFFFF0000))),
            const PathStyleRange(start: 40, end: 80, style: PaintStyle(strokeColor: Color(0xFF00FF00))),
          ]);

    final recorder = PictureRecorder();
    final canvas = Canvas2.from(() {}, Canvas(recorder));
    const style = PaintStyle(strokeColor: Color(0xFF000000));

    line.draw(canvas, null, style);
    curve.draw(canvas, null, style);
    styled.draw(canvas, null, style);

    final ribbon =
        PathsShape(
            [
              [CurveUtil.ofLine(const Offset(0, 0), const Offset(100, 0))],
            ],
            dash: const [10, 5],
            widthByPercent: (percent) => 2 + 18 * percent,
          )
          ..animationT = 0.5
          ..setStyles([
            const PathStyleRange(start: 0, end: 40, style: PaintStyle(strokeColor: Color(0xFFFF0000))),
            const PathStyleRange(start: 50, end: 90, style: PaintStyle(fillColor: Color(0xFF00FF00))),
          ]);
    ribbon.draw(canvas, null, style);

    final ribbonCurve = PathsShape([
      [
        Curve(
          start: const Offset(0, 0),
          c1: const Offset(20, 40),
          c2: const Offset(80, -40),
          end: const Offset(100, 0),
        ),
      ],
    ], widthByPercent: (percent) => 30 * percent)..animationT = 0.7;
    ribbonCurve.draw(canvas, null, style);

    recorder.endRecording().dispose();
  });
}
