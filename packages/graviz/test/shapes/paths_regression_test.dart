import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _RecordingCanvas extends Canvas2 {
  final paths = <Path>[];
  int rawPointsCalls = 0;

  _RecordingCanvas(Canvas canvas) : super.from(() {}, canvas);

  @override
  void drawPath(Path path, Paint paint) => paths.add(Path.from(path));

  @override
  void drawRawPoints(PointMode mode, Float32List points, Paint paint) => rawPointsCalls++;
}

void main() {
  test('变宽边界包含轮廓且不会被中心线外的视口剔除', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0)],
      widthByPercent: (_) => 20,
    );
    expect(shape.boundary.contains(const Offset(50, 8)), isTrue);

    final recorder = PictureRecorder();
    final canvas = _RecordingCanvas(Canvas(recorder));
    shape.draw(canvas, RectBoundary.fromLTWH(20, 5, 20, 4), const PaintStyle());
    expect(canvas.paths, hasLength(1));
    recorder.endRecording().dispose();
  });

  test('更换宽度回调及 rebuild 会刷新变宽边界', () {
    double width = 10;
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0)],
      widthByPercent: (_) => width,
    );
    expect(shape.boundary.asRect.height, closeTo(10, 1e-6));
    width = 30;
    shape.rebuild();
    expect(shape.boundary.asRect.height, closeTo(30, 1e-6));
    shape.widthByPercent = (_) => 40;
    expect(shape.boundary.asRect.height, closeTo(40, 1e-6));
    shape.widthByPercent = null;
    expect(shape.boundary.asRect, shape.meta.bounds);
  });

  test('虚线和动画裁剪端点的宽度也包含在边界中', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0)],
      widthByPercent: (percent) => (percent - 0.03).abs() < 0.001 ? 20 : 2,
      dash: const [3, 3],
    );
    final recorder = PictureRecorder();
    final canvas = _RecordingCanvas(Canvas(recorder));
    final viewport = RectBoundary.fromLTWH(2, 7, 1, 1);
    shape.draw(canvas, viewport, const PaintStyle());
    expect(canvas.paths, hasLength(1));
    expect(shape.boundary.contains(const Offset(3, 9)), isTrue);

    shape.dash = const [];
    expect(shape.boundary.asRect.height, closeTo(2, 1e-6));
    shape.animationT = 3 / shape.meta.totalLength;
    shape.draw(canvas, viewport, const PaintStyle());
    expect(canvas.paths, hasLength(2));

    shape.animationT = null;
    shape.addStyle(const PathStyleRange(start: 0, end: 3, style: PaintStyle(strokeColor: Color(0xFFFF0000))));
    expect(shape.boundary.contains(const Offset(3, 9)), isTrue);
    expect(shape.contains(const Offset(2.9, 8)), isTrue);
    recorder.endRecording().dispose();
  });

  test('变宽命中测试使用可见轮廓且忽略固定线宽', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0)],
      widthByPercent: (_) => 20,
      strokeWidth: 100,
      dash: const [10, 10],
    )..animationT = 0.5;

    expect(shape.contains(const Offset(5, 8)), isTrue);
    expect(shape.contains(const Offset(5, 15)), isFalse);
    expect(shape.contains(const Offset(15, 0)), isFalse);
    expect(shape.contains(const Offset(65, 0)), isFalse);
    shape.animationT = 0;
    expect(shape.contains(const Offset(5, 0)), isFalse);
  });

  test('曲线范围端点与按长度采样返回同一位置和法线', () {
    final curve = Curve(
      start: Offset.zero,
      c1: const Offset(0, 100),
      c2: const Offset(100, 100),
      end: const Offset(100, 0),
    );
    final shape = PathsShape([
      [curve],
    ], curveSampleStep: 50);
    final clipped = shape.meta.pointsInRange(0, 25, shape.meta.subPathRanges.first).last;
    final sampled = shape.sampleAtLength(25)!;
    expect((clipped.position - curve.pointAtLength(25)).distance, lessThan(1e-6));
    expect(clipped.position, sampled.position);
    expect(clipped.normal, sampled.normal);

    final stored = shape.meta.points[1];
    final atSample = shape.meta.pointsInRange(0, stored.globalLen, shape.meta.subPathRanges.first).last;
    expect(atSample.normal, stored.normal);
  });

  test('转角处切分范围不会改变变宽轮廓', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0), const Offset(100, 100)],
      widthByPercent: (_) => 20,
      curveSampleStep: 1000,
    );
    final join = shape.meta.segList.first.endLen;
    final full = shape.meta.ribbonPathForRanges([DoubleRange(0, shape.meta.totalLength)], shape.widthByPercent!)!;
    final split = shape.meta.ribbonPathForRanges(
      [DoubleRange(0, join), DoubleRange(join, shape.meta.totalLength)],
      shape.widthByPercent!,
    )!;
    final difference = Path.combine(PathOperation.xor, full, split);
    expect(difference.computeMetrics().isEmpty, isTrue);
  });

  test('进入新片段时返回正确的片段索引和局部长度', () {
    final first = CurveUtil.ofLine(Offset.zero, const Offset(100, 0));
    final second = Curve(
      start: const Offset(100, 0),
      c1: const Offset(100, 100),
      c2: const Offset(200, 100),
      end: const Offset(200, 0),
    );
    final shape = PathsShape([
      [first, second],
    ], curveSampleStep: 50);
    final length = shape.meta.segList[1].startLen + 1;
    final point = shape.sampleAtLength(length)!;
    expect(point.curveIndex, 1);
    expect(point.localLen, closeTo(1, 1e-6));
    expect((point.position - second.pointAtLength(1)).distance, lessThan(1e-6));
  });

  test('空子路径和零长度片段不影响采样定位', () {
    final shape = PathsShape([
      [],
      [CurveUtil.ofLine(Offset.zero, Offset.zero), CurveUtil.ofLine(Offset.zero, const Offset(10, 0))],
      [],
      [CurveUtil.ofLine(const Offset(100, 0), const Offset(110, 0))],
    ]);
    final point = shape.sampleAtLength(15)!;
    expect(point.position.dx, closeTo(105, 1e-6));
    expect(point.subPathIndex, 3);
    expect(point.localLen, closeTo(5, 1e-6));
  });

  test('闭合轮廓接缝连续且内部保持镂空', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0), const Offset(100, 100), const Offset(0, 100)],
      closed: true,
      curveSampleStep: 10,
      widthByPercent: (_) => 20,
    );
    expect(shape.meta.points.first.normal, shape.meta.points.last.normal);
    final path = shape.meta.ribbonPathForRanges([DoubleRange(0, shape.meta.totalLength)], shape.widthByPercent!)!;
    expect(path.contains(const Offset(-5, -5)), isTrue);
    expect(path.contains(const Offset(50, 0)), isTrue);
    expect(path.contains(const Offset(50, 50)), isFalse);
    final partial = shape.meta.ribbonPathForRanges([const DoubleRange(0, 50)], shape.widthByPercent!)!;
    expect(partial.contains(const Offset(40, 0)), isTrue);
    expect(partial.contains(const Offset(100, 50)), isFalse);
  });

  test('闭合子路径的结束宽度沿用起点宽度', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0), const Offset(100, 100), const Offset(0, 100)],
      closed: true,
      curveSampleStep: 1000,
      widthByPercent: (percent) => percent == 1 ? 30 : 10,
    );
    final sub = shape.meta.subPathRanges.first;
    final ranges = [DoubleRange(sub.endLen - 2, sub.endLen)];
    final path = shape.meta.ribbonPathForRanges(ranges, shape.widthByPercent!)!;
    final expected = shape.meta.ribbonPathForRanges(ranges, (_) => 10)!;
    expect(Path.combine(PathOperation.xor, path, expected).computeMetrics().isEmpty, isTrue);
  });

  test('修改同一范围列表不会复用过期路径或直线数据', () {
    final shape = PathsShape.fromVertex([Offset.zero, const Offset(100, 0)]);
    final ranges = [const DoubleRange(0, 10)];
    shape.meta.pathForRanges(ranges);
    shape.meta.linePointsForRanges(ranges);
    ranges[0] = const DoubleRange(50, 60);
    final path = shape.meta.pathForRanges(ranges)!;
    final points = shape.meta.linePointsForRanges(ranges)!;
    expect(path.getBounds(), const Rect.fromLTRB(50, 0, 60, 0));
    expect(points[0], closeTo(50, 1e-5));
    expect(points[2], closeTo(60, 1e-5));
    expect(shape.meta.pathForRanges(ranges), same(path));
  });

  test('局部样式保留连续折线连接和闭合状态', () {
    for (final closed in [false, true]) {
      final shape = PathsShape.fromVertex(
        [Offset.zero, const Offset(100, 0), const Offset(100, 100)],
        closed: closed,
      );
      const style = PaintStyle(strokeWidth: 20);
      shape.addStyle(PathStyleRange(start: 0, end: shape.meta.totalLength, style: style));
      final recorder = PictureRecorder();
      final canvas = _RecordingCanvas(Canvas(recorder));
      shape.draw(canvas, null, style);
      expect(canvas.rawPointsCalls, 0);
      expect(canvas.paths, hasLength(1));
      expect(canvas.paths.single.computeMetrics().single.isClosed, closed);
      recorder.endRecording().dispose();
    }
  });

  test('labelIsFollow 与纯直线 linePointsForRanges 不触发密集点采样', () {
    final shape = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0), const Offset(100, 100)],
      labelIsFollow: true,
    )..animationT = 0.75;

    final recorder = PictureRecorder();
    final canvas = _RecordingCanvas(Canvas(recorder));
    shape.draw(canvas, null, const PaintStyle.stroke(strokeColor: Color(0xFF000000), strokeWidth: 2));
    expect(shape.meta.hasSampledPoints, isFalse);
    expect(shape.labelPosition(LabelPosition.follow).position.dx, closeTo(100, 1e-6));
    expect(shape.labelPosition(LabelPosition.follow).position.dy, closeTo(50, 1e-6));

    final rawPoints = shape.meta.linePointsForRanges([const DoubleRange(25, 125)]);
    expect(shape.meta.hasSampledPoints, isFalse);
    expect(rawPoints, isNotNull);
    expect(rawPoints!.length, 8);
    expect(rawPoints[0], closeTo(25, 1e-5));
    expect(rawPoints[1], closeTo(0, 1e-5));
    expect(rawPoints[2], closeTo(100, 1e-5));
    expect(rawPoints[3], closeTo(0, 1e-5));
    expect(rawPoints[4], closeTo(100, 1e-5));
    expect(rawPoints[5], closeTo(0, 1e-5));
    expect(rawPoints[6], closeTo(100, 1e-5));
    expect(rawPoints[7], closeTo(25, 1e-5));
    recorder.endRecording().dispose();
  });

  test('增量无虚线与虚线动画在前进、回退与半透明下与范围裁剪一致', () {
    final curve = Curve(
      start: Offset.zero,
      c1: const Offset(40, 120),
      c2: const Offset(120, -80),
      end: const Offset(180, 20),
    );
    final line = CurveUtil.ofLine(const Offset(180, 20), const Offset(280, 20));

    // 无虚线前进与回退
    final noDash = PathsShape([
      [curve, line],
    ]);
    const stroke = PaintStyle.stroke(strokeColor: Color(0xFF0000FF), strokeWidth: 2);
    for (final t in [0.15, 0.45, 0.75, 0.35, 0.9, 1.0]) {
      noDash.animationT = t;
      final recorder = PictureRecorder();
      final canvas = _RecordingCanvas(Canvas(recorder));
      noDash.draw(canvas, null, stroke);
      expect(canvas.paths, hasLength(1));
      final expected = noDash.meta.pathForRanges([DoubleRange(0, noDash.meta.totalLength * t)])!;
      final actualLen = canvas.paths.single.computeMetrics().fold<double>(0, (s, m) => s + m.length);
      final expectedLen = expected.computeMetrics().fold<double>(0, (s, m) => s + m.length);
      expect(actualLen, closeTo(expectedLen, 1e-2));
      expect(canvas.paths.single.getBounds().left, closeTo(expected.getBounds().left, 1e-2));
      expect(canvas.paths.single.getBounds().right, closeTo(expected.getBounds().right, 1e-2));
      recorder.endRecording().dispose();
    }
    expect(noDash.meta.hasSampledPoints, isFalse);

    // 虚线前进、回退与半透明合并绘制
    final dashed = PathsShape([
      [curve, line],
    ], dash: const [12, 8]);
    for (final t in [0.2, 0.6, 0.4, 0.85, 1.0]) {
      dashed.animationT = t;
      final recorder = PictureRecorder();
      final canvas = _RecordingCanvas(Canvas(recorder));
      dashed.draw(canvas, null, stroke);
      final actualLen = canvas.paths.fold<double>(
        0,
        (sum, p) => sum + p.computeMetrics().fold<double>(0, (s, m) => s + m.length),
      );
      final expected = dashed.meta.pathForRanges(dashed.meta.visibleDashRanges(dashed.meta.totalLength * t))!;
      final expectedLen = expected.computeMetrics().fold<double>(0, (s, m) => s + m.length);
      expect(actualLen, closeTo(expectedLen, 1e-2));
      recorder.endRecording().dispose();
    }
    // 半透明虚线应合并为单次 drawPath，避免线帽重叠双混合
    dashed
      ..alpha = 0.5
      ..animationT = 0.65;
    final alphaRecorder = PictureRecorder();
    final alphaCanvas = _RecordingCanvas(Canvas(alphaRecorder));
    dashed.draw(alphaCanvas, null, stroke);
    expect(alphaCanvas.paths, hasLength(1));
    alphaRecorder.endRecording().dispose();
    expect(dashed.meta.hasSampledPoints, isFalse);
  });

  test('多段交替局部样式合批绘制、缓存静态批次且支持虚线交集', () {
    final vertices = List<Offset>.generate(120, (i) => Offset(i * 5.0, (i.isEven ? 0.0 : 10.0)));
    final shape = PathsShape.fromVertex(vertices, dash: const [6, 4]);
    const red = PaintStyle.stroke(strokeColor: Color(0xFFFF0000), strokeWidth: 2);
    const green = PaintStyle.stroke(strokeColor: Color(0xFF00AA00), strokeWidth: 2);
    final segs = shape.meta.segList;
    shape.setStyles([
      for (var i = 0; i < segs.length; i++)
        PathStyleRange(start: segs[i].startLen, end: segs[i].endLen, style: i.isEven ? red : green),
    ]);

    final recorder = PictureRecorder();
    final canvas = _RecordingCanvas(Canvas(recorder));
    shape.draw(canvas, null, const PaintStyle.stroke(strokeColor: Color(0xFF000000), strokeWidth: 2));
    // 119 段交替红/绿合批为 2 次 drawPath
    expect(canvas.paths, hasLength(2));
    final totalLen = canvas.paths.fold<double>(
      0,
      (sum, p) => sum + p.computeMetrics().fold<double>(0, (s, m) => s + m.length),
    );
    final expectedLen = shape.meta
        .pathForRanges(shape.meta.dashRanges)!
        .computeMetrics()
        .fold<double>(0, (s, m) => s + m.length);
    expect(totalLen, closeTo(expectedLen, 1e-1));
    recorder.endRecording().dispose();
  });

  test('hasSameMorphGeometry 与动态变宽边界缓存正确生效并在更新后失效', () {
    final a = PathsShape.fromVertex([Offset.zero, const Offset(50, 20), const Offset(100, 0)], dash: const [4, 2]);
    final b = PathsShape.fromVertex([Offset.zero, const Offset(50, 20), const Offset(100, 0)], dash: const [4, 2]);
    final c = PathsShape.fromVertex([Offset.zero, const Offset(50, 25), const Offset(100, 0)], dash: const [4, 2]);
    expect(a.hasSameMorphGeometry(b), isTrue);
    expect(a.hasSameMorphGeometry(c), isFalse);
    b.dash = const [6, 2];
    expect(a.hasSameMorphGeometry(b), isFalse);

    int calls = 0;
    final ribbon = PathsShape.fromVertex(
      [Offset.zero, const Offset(100, 0)],
      dash: const [10, 5],
      widthByPercent: (_) {
        calls++;
        return 12;
      },
    )..animationT = 0.6;
    final b1 = ribbon.boundary;
    final warmed = calls;
    final b2 = ribbon.boundary;
    expect(identical(b1, b2), isTrue);
    expect(calls, warmed);
    expect(ribbon.contains(const Offset(50, 50)), isFalse);
    expect(calls, warmed);

    ribbon.animationT = 0.8;
    final b3 = ribbon.boundary;
    expect(identical(b1, b3), isFalse);
  });

  test('大小路径命中测试与包围盒预过滤均保持准确', () {
    final small = PathsShape.fromVertex([Offset.zero, const Offset(50, 0)], strokeWidth: 6);
    expect(small.contains(const Offset(25, 4)), isTrue);
    expect(small.contains(const Offset(25, 20)), isFalse);

    final largeVertices = List<Offset>.generate(40, (i) => Offset(i * 10.0, (i % 2) * 20.0));
    final large = PathsShape.fromVertex(largeVertices, strokeWidth: 4);
    expect(large.contains(const Offset(100, 0)), isTrue);
    expect(large.contains(const Offset(-50, 0)), isFalse);
    expect(large.contains(const Offset(100, 80)), isFalse);
  });
}
