import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

class _Context extends Fake implements Context {}

typedef _RuntimeType = LayoutRuntime<Object, Object, Object, LayoutAttr, LayoutAttr>;

class _Runtime extends Fake implements _RuntimeType {}

class _View extends Fake implements CoreMarkView {}

class _CachedLine extends LineShape {
  _CachedLine(super.start, super.end);
  Path? cachedPath() => getPath();
}

class _CachedCircle extends CircleShape {
  _CachedCircle({required super.center, required super.radius});
  Path? cachedPath() => getPath();
}

class _CountingLayout extends IterativeMarkLayout<int, Object, Object, Object, _RuntimeType> {
  int ticks = 0;
  _CountingLayout() : super(maxIterations: 6, fpsRatio: 0, maxFrameBudget: const Duration(seconds: 1));
  @override
  _RuntimeType invert(Context context, Mark mark, Object data, List<LeafElement> nodeList, _RuntimeType? oldDR) =>
      throw UnimplementedError();
  @override
  int onBuildTickData(CoreMarkView view, _RuntimeType dr) => 0;
  @override
  HandleResult onTickLayout(CoreMarkView view, _RuntimeType dr, int tickIndex, double deltaTime, int tickData) {
    ticks++;
    return HandleResult.continuance;
  }
}

class _Element extends MarkElement {
  _Element(Shape shape, PaintStyle style) : super(_Context()) {
    this.shape = shape;
    this.style = style;
  }
  @override
  String get id => 'element';
  @override
  Mark get mark => throw UnimplementedError();
  @override
  PaintStyle onSyncStyle() => style;
  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;
}

CanvasCounter _record(void Function(Canvas2) draw) {
  final recorder = PictureRecorder();
  final counter = CanvasCounter();
  draw(Canvas2.from(() {}, Canvas(recorder), counter: counter));
  recorder.endRecording().dispose();
  return counter;
}

Future<Uint8List> _pixels(List<MarkElement> elements, bool batched) async {
  final recorder = PictureRecorder();
  final canvas = Canvas2.from(() {}, Canvas(recorder));
  final viewport = RectBoundary.fromLTWH(0, 0, 100, 100);
  if (batched) {
    final batch = PrimitiveBatchPainter(canvas, viewport);
    for (final element in elements) {
      batch.draw(element, labels: false);
    }
    batch.flush();
  } else {
    for (final element in elements) {
      element.drawNode(canvas, viewport);
    }
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(100, 100);
  final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
  final pixels = Uint8List.fromList(bytes!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
  return pixels;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fill = PaintStyle.fill(fillColor: Color(0xFFFF0000));
  const stroke = PaintStyle.stroke(strokeColor: Color(0xFFFF0000), strokeWidth: 2);

  testWidgets('同一预算内多次模拟只发布最终几何与一次重绘', (tester) async {
    final layout = _CountingLayout();
    final publications = <int>[];
    var repaints = 0;
    var ends = 0;
    layout.doLayout(
      _View(),
      _Runtime(),
      LayoutCallback(
        onRebuildNodesShape: () {
          publications.add(layout.ticks);
        },
        onUpdateNodesShapePosition: () {
          publications.add(layout.ticks);
        },
        onRepaint: () {
          repaints++;
        },
        onLayoutEnd: () {
          ends++;
        },
      ),
    );
    await tester.pump();
    expect(layout.ticks, 6);
    expect(publications, [6]);
    expect(repaints, 1);
    expect(ends, 1);
    layout.dispose();
  });

  test('批量提交同样式直线和圆点，矩形合并路径', () {
    final elements = <MarkElement>[
      for (var i = 0; i < 100; i++) _Element(LineShape(Offset(i.toDouble(), 0), Offset(i.toDouble(), 10)), stroke),
      for (var i = 0; i < 100; i++) _Element(CircleShape(center: Offset(i.toDouble(), 20), radius: 2), fill),
      for (var i = 0; i < 100; i++) _Element(RectShape.fromRect(Rect.fromLTWH(i.toDouble(), 30, 2, 2)), fill),
    ];
    final counter = _record((canvas) {
      final batch = PrimitiveBatchPainter(canvas, RectBoundary.fromLTWH(-5, -5, 120, 120));
      for (final element in elements) {
        batch.draw(element, labels: false);
      }
      batch.flush();
    });
    expect(counter.drawRawPointsCount, 2);
    expect(counter.drawPathCount, 1);
    expect(counter.drawCircleCount + counter.drawLineCount + counter.drawRRectCount, 0);
    for (final element in elements) {
      element.dispose();
    }
  });

  test('批量绘制保留重叠图形颜色顺序及透明图形混合', () async {
    final elements = <MarkElement>[
      _Element(RectShape.fromRect(const Rect.fromLTWH(10, 10, 45, 45)), fill),
      _Element(
        RectShape.fromRect(const Rect.fromLTWH(30, 30, 45, 45)),
        const PaintStyle.fill(fillColor: Color(0xFF0000FF)),
      ),
      _Element(
        RectShape.fromRect(const Rect.fromLTWH(20, 20, 45, 45)),
        const PaintStyle.fill(fillColor: Color(0x8000FF00)),
      ),
      _Element(CircleShape(center: const Offset(70, 70), radius: 8), fill),
      _Element(LineShape(const Offset(5, 80), const Offset(90, 80)), stroke),
    ];
    final original = await _pixels(elements, false);
    final batched = await _pixels(elements, true);
    // 不同原生圆点后端可能在抗锯齿边缘产生少量误差
    var changed = 0;
    var totalError = 0;
    for (var i = 0; i < original.length; i++) {
      final error = (original[i] - batched[i]).abs();
      if (error > 0) changed++;
      totalError += error;
    }
    expect(changed, lessThan(400));
    expect(totalError, lessThan(5000));
    for (final element in elements) {
      element.dispose();
    }
  });

  test('几何复用更新路径缓存与命中范围', () {
    final line = _CachedLine(Offset.zero, const Offset(10, 0));
    line.cachedPath();
    final version = line.geometryVersion;
    line.updateGeometry(const Offset(20, 30), const Offset(40, 30));
    expect(line.geometryVersion, greaterThan(version));
    expect(line.contains(const Offset(30, 30)), true);
    expect(line.contains(const Offset(5, 0)), false);
    expect(line.cachedPath()!.getBounds(), const Rect.fromLTRB(20, 30, 40, 30));
    final circle = _CachedCircle(center: Offset.zero, radius: 2);
    circle.cachedPath();
    circle.updateGeometry(const Offset(20, 20), 5);
    expect(circle.boundary.asRect, const Rect.fromLTWH(15, 15, 10, 10));
    expect(circle.contains(Offset.zero), false);
    line.dispose();
    circle.dispose();
  });

  test('空间查询包含视口外节点的标签及粗描边', () {
    final element = _Element(
      LineShape(const Offset(-5, 0), const Offset(-5, 100)),
      const PaintStyle.stroke(strokeWidth: 20),
    );
    element.labels = [Text2(text: '标签', alignPoint: const Offset(50, 50))];
    final store = RTreeStore()..add(element);
    expect(store.search(const Rect.fromLTWH(0, 20, 1, 1)), contains(element));
    expect(store.search(const Rect.fromLTWH(49, 49, 2, 2)), contains(element));
    element.dispose();
  });

  test('世界瓦片支持负坐标、局部失效和容量淘汰', () {
    final cache = WorldPictureCache(capacity: 3, tileExtent: 100);
    var builds = 0;
    PaintResult painter(Canvas2 canvas, Rect rect) {
      builds++;
      canvas.drawRect(rect, Paint()..color = const Color(0xFFFF0000));
      return PaintResult.painted;
    }

    void paint(Rect rect) => _record((canvas) {
      cache.paint(canvas, rect, 1, painter);
    });
    const viewport = Rect.fromLTWH(-100, 0, 200, 100);
    paint(viewport);
    expect(builds, 2);
    paint(viewport);
    expect(builds, 2);
    cache.invalidate([const Rect.fromLTWH(-90, 10, 5, 5)]);
    paint(viewport);
    expect(builds, 3);
    paint(const Rect.fromLTWH(200, 0, 200, 100));
    expect(cache.tileCount, 3);
    cache.dispose();
    expect(cache.tileCount, 0);
  });

  test('超大视口限制空网格扫描与瓦片录制数量', () {
    final element = _Element(CircleShape(center: Offset.zero, radius: 2), fill);
    final store = HashGridStore()..add(element);
    const viewport = Rect.fromLTWH(-1e9, -1e9, 2e9, 2e9);
    expect(store.search(viewport), [element]);
    expect(store.search(const Rect.fromLTWH(1e9, 1e9, 1e9, 1e9)), isEmpty);
    final cache = WorldPictureCache(capacity: 16);
    var builds = 0;
    _record(
      (canvas) => cache.paint(canvas, viewport, 1, (_, _) {
        builds++;
        return PaintResult.none;
      }),
    );
    expect(builds, lessThanOrEqualTo(16));
    cache.dispose();
    element.dispose();
  });

  test('CanvasCounter.snapshot 返回不可变统计快照', () {
    final counter = CanvasCounter()
      ..drawRawPoints()
      ..drawRawPoints()
      ..drawPath()
      ..drawAtlas()
      ..drawCircle()
      ..drawParagraph();
    final snap = counter.snapshot(paintDurationMicros: 2500);
    counter.reset();
    expect(snap.drawRawPointsCount, 2);
    expect(snap.drawPathCount, 1);
    expect(snap.drawAtlasCount, 1);
    expect(snap.drawCircleCount, 1);
    expect(snap.drawParagraphCount, 1);
    expect(snap.batchedCallCount, 4);
    expect(snap.individualPrimitiveCount, 1);
    expect(snap.drawCallCount, 6);
    expect(snap.paintDurationMs, closeTo(2.5, 1e-6));
    expect(counter.drawCallCount, 0);
  });
}
