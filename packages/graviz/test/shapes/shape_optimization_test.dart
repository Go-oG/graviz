import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _Canvas extends Canvas2 {
  final paths = <Path>[];
  final points = <Float32List>[];
  final imageRects = <(Rect, Rect)>[];

  _Canvas(Canvas canvas) : super.from(() {}, canvas, counter: CanvasCounter());

  @override
  void drawPath(Path path, Paint paint) {
    paths.add(path);
    super.drawPath(path, paint);
  }

  @override
  void drawRawPoints(PointMode mode, Float32List rawPoints, Paint paint) {
    points.add(rawPoints);
    super.drawRawPoints(mode, rawPoints, paint);
  }

  @override
  void drawImageRect(Image image, Rect src, Rect dst, Paint paint) {
    imageRects.add((src, dst));
    super.drawImageRect(image, src, dst, paint);
  }
}

class _Context extends Fake implements Context {
  @override
  final AnimScheduler animScheduler = _Scheduler();
}

class _Scheduler extends Fake implements AnimScheduler {
  @override
  void addAnimation(AnimNode node) {}

  @override
  void removeAnimation(AnimNode node) {}
}

class _CustomPolygon extends PolygonShape {
  _CustomPolygon() : super([Offset.zero, const Offset(10, 0), const Offset(0, 10), Offset.zero]);

  @override
  Path? lerp(covariant _CustomPolygon end, double t) => Path()..addRect(Rect.fromLTWH(100 * t, 0, 5, 5));
}

_Canvas _record(void Function(_Canvas) draw) {
  final recorder = PictureRecorder();
  final canvas = _Canvas(Canvas(recorder));
  try {
    draw(canvas);
  } finally {
    recorder.endRecording().dispose();
  }
  return canvas;
}

Future<Uint8List> _pixels(void Function(Canvas2) draw) async {
  final recorder = PictureRecorder();
  draw(Canvas2.from(() {}, Canvas(recorder)));
  final picture = recorder.endRecording();
  final image = await picture.toImage(100, 100);
  final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
  final result = Uint8List.fromList(bytes!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
  return result;
}

void _expectRect(Rect actual, Rect expected) {
  expect(actual.left, closeTo(expected.left, 1e-4));
  expect(actual.top, closeTo(expected.top, 1e-4));
  expect(actual.right, closeTo(expected.right, 1e-4));
  expect(actual.bottom, closeTo(expected.bottom, 1e-4));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fill = PaintStyle.fill(fillColor: Color(0xFFFF0000));
  const stroke = PaintStyle.stroke(strokeColor: Color(0xFFFF0000), strokeWidth: 2);

  test('带虚线配置的圆和矩形填充仍使用原生指令', () {
    final circle = CircleShape(center: const Offset(20, 20), radius: 10, dash: const [2, 2]);
    final rect = RectShape.fromRect(const Rect.fromLTWH(5, 5, 20, 20), dash: const [2, 2]);
    final canvas = _record((canvas) {
      circle.draw(canvas, null, fill);
      rect.draw(canvas, null, fill);
    });
    expect(canvas.counter!.drawCircleCount, 1);
    expect(canvas.counter!.drawRRectCount, 1);
    expect(canvas.paths, isEmpty);
    circle.dispose();
    rect.dispose();
  });

  test('简单几何和顶点家族复用插值路径且保持各帧位置', () {
    final pairs = <(Shape, Shape)>[
      (CircleShape(center: const Offset(20, 20), radius: 10), CircleShape(center: const Offset(60, 20), radius: 10)),
      (RectShape.fromRect(const Rect.fromLTWH(0, 0, 20, 20)), RectShape.fromRect(const Rect.fromLTWH(40, 0, 20, 20))),
      (LineShape(Offset.zero, const Offset(20, 20)), LineShape(const Offset(40, 0), const Offset(60, 20))),
      (
        CurveShape(start: Offset.zero, end: const Offset(20, 20), c1: const Offset(0, 10), c2: const Offset(20, 10)),
        CurveShape(
          start: const Offset(40, 0),
          end: const Offset(60, 20),
          c1: const Offset(40, 10),
          c2: const Offset(60, 10),
        ),
      ),
      (
        TriangleShape.fromRect(const Rect.fromLTWH(0, 0, 20, 20)),
        TriangleShape.fromRect(const Rect.fromLTWH(40, 0, 20, 20)),
      ),
      (
        PrismShape(center: Offset.zero, width: 20, height: 20),
        PrismShape(center: const Offset(40, 0), width: 20, height: 20),
      ),
      (
        PositiveShape(center: Offset.zero, radius: 10, sideCount: 6),
        PositiveShape(center: const Offset(40, 0), radius: 10, sideCount: 6),
      ),
      (StarShape(center: Offset.zero, or: 10, ir: 5), StarShape(center: const Offset(40, 0), or: 10, ir: 5)),
      (
        FunnelShape.fromRects(current: const Rect.fromLTWH(0, 0, 20, 20)),
        FunnelShape.fromRects(current: const Rect.fromLTWH(40, 0, 20, 20)),
      ),
    ];
    for (final (begin, end) in pairs) {
      final interpolate = begin.prepareLerp(end);
      final first = interpolate(0.25)!;
      final firstBounds = first.getBounds();
      final second = interpolate(0.75)!;
      expect(second, same(first), reason: '${begin.runtimeType} 应复用路径');
      _expectRect(second.getBounds(), firstBounds.shift(const Offset(20, 0)));
      begin.dispose();
      end.dispose();
    }
  });

  test('可变顶点图形重建后更新几何及填充缓存', () {
    final shape = PrismShape(center: const Offset(20, 20), width: 20, height: 20);
    final vertices = shape.vertexList.toList();
    final fillVertices = shape.closeVertices;
    final oldLength = shape.totalLength;
    final version = shape.geometryVersion;
    shape.width = 40;
    shape.rebuild();
    expect(shape.vertexList.first, isNot(vertices.first));
    expect(shape.boundary.asRect.width, 40);
    expect(shape.totalLength, greaterThan(oldLength));
    expect(shape.closeVertices, isNot(same(fillVertices)));
    expect(shape.geometryVersion, version + 1);
    shape.dispose();
  });

  test('自定义顶点子类继续使用自定义插值且不推断其运动边界', () {
    final begin = _CustomPolygon();
    final end = _CustomPolygon();
    expect(begin.prepareLerp(end)(0.5)!.getBounds(), const Rect.fromLTWH(50, 0, 5, 5));
    expect(begin.hasSameMorphGeometry(end), isFalse);
    expect(begin.morphBoundsTo(end), isNull);
    begin.dispose();
    end.dispose();
  });

  test('曲线和旋转圆弧的保守边界覆盖所有中间帧', () {
    final pairs = <(Shape, Shape)>[
      (
        CurveShape(
          start: Offset.zero,
          end: const Offset(10, 0),
          c1: const Offset(-100, 100),
          c2: const Offset(100, -100),
        ),
        CurveShape(
          start: const Offset(30, 0),
          end: const Offset(40, 0),
          c1: const Offset(50, -100),
          c2: const Offset(-50, 100),
        ),
      ),
      (
        ArcShape(center: const Offset(30, 30), innerRadius: 10, outRadius: 20, sweepAngle: const Angle.degrees(60)),
        ArcShape(
          center: const Offset(50, 50),
          innerRadius: 20,
          outRadius: 30,
          startAngle: const Angle.degrees(240),
          sweepAngle: const Angle.degrees(60),
        ),
      ),
    ];
    for (final (begin, end) in pairs) {
      final bounds = begin.morphBoundsTo(end)!.inflate(1e-3);
      final interpolate = begin.prepareLerp(end);
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final frame = interpolate(t)!.getBounds();
        expect(bounds.contains(frame.topLeft), isTrue);
        expect(bounds.contains(frame.bottomRight), isTrue);
      }
      begin.dispose();
      end.dispose();
    }
  });

  test('修改虚线保留多边形填充缓存并刷新描边', () {
    final shape = TriangleShape.fromRect(const Rect.fromLTWH(10, 10, 40, 40));
    final vertices = shape.closeVertices;
    final first = _record((canvas) => shape.draw(canvas, null, stroke));
    final version = shape.geometryVersion;
    shape.dash = const [3, 3];
    final second = _record((canvas) => shape.draw(canvas, null, stroke));
    expect(shape.closeVertices, same(vertices));
    expect(second.points.single, isNot(same(first.points.single)));
    expect(shape.geometryVersion, version + 1);
    shape.dispose();
  });

  test('顶点生长动画在可见边数量不变时复用缓冲区', () {
    final shape = TriangleShape.fromRect(const Rect.fromLTWH(10, 10, 40, 40))..animationT = 0.1;
    final first = _record((canvas) => shape.draw(canvas, null, stroke));
    final oldEnd = first.points.single.last;
    shape.animationT = 0.12;
    final second = _record((canvas) => shape.draw(canvas, null, stroke));
    expect(second.points.single, same(first.points.single));
    expect(second.points.single.last, isNot(oldEnd));
    shape.dispose();
  });

  test('曲线和外部路径的虚线缓存随配置和重建更新', () {
    final shapes = <Shape>[
      CurveShape(
        start: const Offset(10, 10),
        end: const Offset(80, 80),
        c1: const Offset(10, 60),
        c2: const Offset(80, 30),
      ),
      PathShape(Path()..addRect(const Rect.fromLTWH(10, 10, 60, 60)), true),
    ];
    for (final shape in shapes) {
      shape.dash = const [3, 3];
      final first = _record((canvas) => shape.draw(canvas, null, stroke)).paths.single;
      final second = _record((canvas) => shape.draw(canvas, null, stroke)).paths.single;
      expect(second, same(first));
      shape.dash = const [10, 5];
      final changed = _record((canvas) => shape.draw(canvas, null, stroke)).paths.single;
      expect(changed, isNot(same(first)));
      final version = shape.geometryVersion;
      shape.rebuild();
      expect(shape.geometryVersion, version + 1);
      expect(_record((canvas) => shape.draw(canvas, null, stroke)).paths.single, isNot(same(changed)));
      shape.dispose();
    }
  });

  test('曲线阴影只绘制一次并与统一阴影流程一致', () async {
    final shape = CurveShape(
      start: const Offset(20, 20),
      end: const Offset(60, 60),
      c1: const Offset(20, 50),
      c2: const Offset(60, 30),
    );
    const style = PaintStyle.stroke(
      strokeColor: Color(0xFFFF0000),
      strokeWidth: 2,
      shadow: [BoxShadow(color: Color(0x80000000), offset: Offset(5, 5))],
    );
    final actual = await _pixels((canvas) => shape.draw(canvas, null, style));
    final expected = await _pixels((canvas) {
      final path = shape.segments.toCurvePath(false);
      drawShadows(canvas, path, style.shadow);
      canvas.drawPath(path, style.asPaint(true));
    });
    expect(actual, orderedEquals(expected));
    shape.dispose();
  });

  test('普通路径半透明绘制省去图层且保留局部样式的整体合成', () async {
    final shape = PathsShape.fromVertex([const Offset(10, 10), const Offset(80, 80)])..alpha = 0.5;
    final simple = _record((canvas) => shape.draw(canvas, null, stroke));
    expect(simple.counter!.saveLayerCount, 0);
    final actual = await _pixels((canvas) => shape.draw(canvas, null, stroke));
    final expected = await _pixels((canvas) {
      canvas.saveLayer(null, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.5));
      shape.onDraw(canvas, null, stroke, 1);
      canvas.restore();
    });
    expect(actual, orderedEquals(expected));
    shape.addStyle(const PathStyleRange(start: 0, end: 20, style: stroke));
    expect(_record((canvas) => shape.draw(canvas, null, stroke)).counter!.saveLayerCount, 1);
    shape.dispose();
  });

  test('变宽轮廓在边界命中和绘制间复用并在重建后刷新', () {
    int calls = 0;
    double width = 10;
    final shape = PathsShape.fromVertex(
      [const Offset(10, 10), const Offset(80, 10)],
      widthByPercent: (_) {
        calls++;
        return width;
      },
    );
    expect(shape.boundary.asRect.height, 10);
    final warmedCalls = calls;
    shape.contains(const Offset(40, 12));
    _record((canvas) => shape.draw(canvas, null, stroke));
    expect(calls, warmedCalls);
    width = 30;
    shape.rebuild();
    expect(shape.boundary.asRect.height, 30);
    expect(calls, greaterThan(warmedCalls));
    final version = shape.geometryVersion;
    shape.strokeWidth = 5;
    expect(shape.geometryVersion, version + 1);
    shape.dispose();
  });

  test('替换颜色的样式过滤器仍使用整体透明度合成', () async {
    final shapes = <Shape>[
      CircleShape(center: const Offset(30, 30), radius: 20),
      CurveShape(
        start: const Offset(10, 10),
        end: const Offset(80, 80),
        c1: const Offset(10, 60),
        c2: const Offset(80, 30),
      ),
      PathShape(Path()..addRect(const Rect.fromLTWH(10, 10, 60, 60)), true),
      PathsShape.fromVertex([const Offset(10, 10), const Offset(80, 80)]),
      AreaShape(
        upVertexs: [
          [const Offset(10, 10), const Offset(80, 10)],
        ],
        downVertexs: [
          [const Offset(10, 80), const Offset(80, 80)],
        ],
      ),
    ];
    for (final shape in shapes) {
      final style = shape is AreaShape ? fill : stroke;
      shape.alpha = 0.5;
      shape.setStyleFilter(const TintFilter(Color(0xFF0000FF)));
      expect(_record((canvas) => shape.draw(canvas, null, style)).counter!.saveLayerCount, 1);
      final actual = await _pixels((canvas) => shape.draw(canvas, null, style));
      shape.alpha = 1;
      final expected = await _pixels((canvas) {
        canvas.saveLayer(null, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.5));
        shape.draw(canvas, null, style);
        canvas.restore();
      });
      // 有界与无界图层在抗锯齿边缘允许一个通道量化单位的误差
      expect(
        actual.indexed.every((entry) => (entry.$2 - expected[entry.$1]).abs() <= 1),
        isTrue,
        reason: '${shape.runtimeType} 应保留替色后的整体透明度',
      );
      shape.dispose();
    }
  });

  test('圆弧可重复重建且定位图形保留孔洞与子路径', () {
    final arc = ArcShape(innerRadius: 10, outRadius: 20, sweepAngle: const Angle.degrees(120));
    final bounds = arc.boundary.asRect;
    arc.rebuild();
    arc.rebuild();
    expect(arc.boundary.asRect, bounds);
    final position = PositionShape(x: 0, y: 0, width: 64, height: 64);
    final path = _record((canvas) => position.draw(canvas, null, fill)).paths.single;
    expect(path.fillType, PathFillType.evenOdd);
    expect(path.contains(const Offset(32, 27)), isFalse);
    expect(position.segments.where((segment) => segment == null), hasLength(1));
    final interpolated = position.lerp(PositionShape(x: 40, y: 0, width: 64, height: 64), 0.5)!;
    expect(interpolated.contains(const Offset(52, 27)), isFalse);
    arc.dispose();
    position.dispose();
  });

  test('面积重建后同步更新子区域和命中索引', () {
    final up = <Offset>[const Offset(10, 10), const Offset(30, 10)];
    final down = <Offset>[const Offset(10, 30), const Offset(30, 30)];
    final shape = AreaShape(upVertexs: [up], downVertexs: [down]);
    expect(shape.contains(const Offset(50, 20)), isFalse);
    up[1] = const Offset(70, 10);
    down[1] = const Offset(70, 30);
    shape.rebuild();
    expect(shape.boundary.asRect.right, 70);
    expect(shape.contains(const Offset(50, 20)), isTrue);
    final canvas = _record((canvas) => shape.draw(canvas, null, fill));
    expect(canvas.paths.single.getBounds().right, 70);
    shape.dispose();
  });

  test('水波虚线边框跨帧复用并在修改虚线后更新', () {
    final shape = LiquidShape(
      context: _Context(),
      repaint: () {},
      rect: const Rect.fromLTWH(10, 10, 60, 60),
      percent: 0.5,
      dash: const [3, 3],
    );
    final first = _record((canvas) => shape.draw(canvas, null, stroke)).paths.single;
    final second = _record((canvas) => shape.draw(canvas, null, stroke)).paths.single;
    expect(second, same(first));
    shape.dash = const [10, 5];
    expect(_record((canvas) => shape.draw(canvas, null, stroke)).paths.single, isNot(same(first)));
    expect(shape.supportsPathMorph, isFalse);
    shape.dispose();
  });

  test('图片适配结果跨帧复用且文字重建通知几何版本', () async {
    final recorder = PictureRecorder();
    Canvas(recorder).drawRect(const Rect.fromLTWH(0, 0, 4, 2), Paint());
    final picture = recorder.endRecording();
    final image = await picture.toImage(4, 2);
    final shape = ImageShape(image: image, position: const Rect.fromLTWH(10, 10, 20, 20));
    final canvas = _record((canvas) {
      shape.draw(canvas, null, fill);
      shape.draw(canvas, null, fill);
    });
    expect(canvas.imageRects.first.$1, same(canvas.imageRects.last.$1));
    expect(canvas.imageRects.first.$2, same(canvas.imageRects.last.$2));
    expect(canvas.imageRects.first.$2, const Rect.fromLTWH(10, 15, 20, 10));
    expect(shape.supportsPathMorph, isFalse);
    final text = TextShape(text: '文字');
    final version = text.geometryVersion;
    text.rebuild();
    expect(text.geometryVersion, version + 1);
    expect(text.supportsPathMorph, isFalse);
    text.dispose();
    shape.dispose();
    image.dispose();
    picture.dispose();
  });

  test('风向箭头固定长度插值与参数绘制保持一致', () {
    final begin = WindArrowShape(center: const Offset(30, 30), length: 30, angle: Angle.zero, windSpeed: 20);
    final end = WindArrowShape(
      center: const Offset(60, 60),
      length: 30,
      angle: const Angle.degrees(100),
      windSpeed: 20,
    );
    final interpolate = begin.prepareLerp(end);
    for (final t in [0.0, 0.25, 0.75, 1.0]) {
      _expectRect(interpolate(t)!.getBounds(), begin.lerp(end, t)!.getBounds());
    }
    begin.dispose();
    end.dispose();
  });
}
