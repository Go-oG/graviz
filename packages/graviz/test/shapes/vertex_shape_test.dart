import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _SpyCanvas extends Canvas2 {
  final rawPoints = <Float32List>[];
  int saveLayerCalls = 0;

  _SpyCanvas(Canvas canvas) : super.from(() {}, canvas);

  @override
  void saveLayer(Rect? bounds, Paint paint) {
    saveLayerCalls++;
    super.saveLayer(bounds, paint);
  }

  @override
  void drawRawPoints(PointMode mode, Float32List points, Paint paint) {
    rawPoints.add(points);
    super.drawRawPoints(mode, points, paint);
  }
}

Future<Uint8List> _renderPixels(void Function(Canvas2) draw) async {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fill = PaintStyle.fill(fillColor: Color(0xFFFF3300));
  const stroke = PaintStyle.stroke(strokeColor: Color(0xFF0033FF), strokeWidth: 3);

  test('凸多边形、星形、凹多边形与自交五角星的填充渲染与几何边界一致', () async {
    final convexHex = PositiveShape(center: const Offset(50, 50), radius: 30, sideCount: 6);
    final star = StarShape(center: const Offset(50, 50), or: 35, ir: 14, N: 5);
    final concaveL = PolygonShape(const [
      Offset(20, 20),
      Offset(80, 20),
      Offset(80, 40),
      Offset(40, 40),
      Offset(40, 80),
      Offset(20, 80),
      Offset(20, 20),
    ]);
    // 自交五角星（所有叉积同号但绕行 2 圈）：必须被凸判定拒绝并回退到 Path 填充
    final pentagramPoints = <Offset>[];
    for (var i = 0; i < 5; i++) {
      final angle = -math.pi / 2 + (i * 2 % 5) * (2 * math.pi / 5);
      pentagramPoints.add(Offset(50 + math.cos(angle) * 30, 50 + math.sin(angle) * 30));
    }
    pentagramPoints.add(pentagramPoints.first);
    final pentagram = PolygonShape(pentagramPoints);

    expect(convexHex.closeVertices, isNotNull);
    expect(star.closeVertices, isNotNull);
    expect(concaveL.closeVertices, isNotNull);
    expect(pentagram.closeVertices, isNull);

    for (final shape in <VertexShape>[convexHex, star, concaveL, pentagram]) {
      final actual = await _renderPixels((canvas) => shape.draw(canvas, null, fill));
      final expected = await _renderPixels((canvas) {
        final path = shape.getPath()!;
        canvas.drawPath(
          path,
          Paint()
            ..color = fill.fillColor!
            ..isAntiAlias = shape.closeVertices == null,
        );
      });
      // 检查非空渲染且与关闭抗锯齿的 Path 轮廓完全一致（drawVertices 为硬边缘三角光栅化）
      expect(actual.any((b) => b != 0), isTrue);
      var diffPixels = 0;
      for (var i = 0; i < actual.length; i += 4) {
        if ((actual[i] - expected[i]).abs() > 2 ||
            (actual[i + 1] - expected[i + 1]).abs() > 2 ||
            (actual[i + 2] - expected[i + 2]).abs() > 2 ||
            (actual[i + 3] - expected[i + 3]).abs() > 2) {
          diffPixels++;
        }
      }
      expect(diffPixels, lessThan(20), reason: '${shape.runtimeType} 渲染应与 Path 填充一致');
      shape.dispose();
    }
  });

  test('内置顶点图形纯填充内联透明度省去 saveLayer，纯描边保留 saveLayer', () async {
    final shape = PositiveShape(center: const Offset(50, 50), radius: 28, sideCount: 6)..alpha = 0.5;

    final fillRecorder = PictureRecorder();
    final fillSpy = _SpyCanvas(Canvas(fillRecorder));
    shape.draw(fillSpy, null, fill);
    expect(fillSpy.saveLayerCalls, 0);
    fillRecorder.endRecording().dispose();

    final actual = await _renderPixels((canvas) => shape.draw(canvas, null, fill));
    final expected = await _renderPixels((canvas) {
      canvas.saveLayer(null, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.5));
      shape.onDraw(canvas, null, fill, 1);
      canvas.restore();
    });
    // 允许 8-bit 通道量化 1 单位误差（与 shape_optimization_test 一致）
    expect(
      actual.indexed.every((entry) => (entry.$2 - expected[entry.$1]).abs() <= 1),
      isTrue,
    );

    final strokeRecorder = PictureRecorder();
    final strokeSpy = _SpyCanvas(Canvas(strokeRecorder));
    shape.draw(strokeSpy, null, stroke);
    expect(strokeSpy.saveLayerCalls, 1);
    strokeRecorder.endRecording().dispose();

    shape.dispose();
  });

  test('contains 包围盒预过滤与边/内部命中均准确，getPath 复用缓存路径', () {
    final poly = PolygonShape(const [
      Offset(10, 10),
      Offset(70, 10),
      Offset(70, 30),
      Offset(30, 30),
      Offset(30, 70),
      Offset(10, 70),
      Offset(10, 10),
    ]);
    expect(poly.contains(const Offset(-5, 20)), isFalse);
    expect(poly.contains(const Offset(10, 40)), isTrue);
    expect(poly.contains(const Offset(20, 20)), isTrue);
    expect(poly.contains(const Offset(55, 55)), isFalse);

    final p1 = poly.getPath();
    expect(p1, isNotNull);
    expect(identical(p1, poly.getPath()), isTrue);
    poly.dispose();

    final openLine = PolygonShape(const [Offset(0, 0), Offset(50, 0), Offset(50, 50)]);
    expect(openLine.contains(const Offset(25, 0)), isTrue);
    expect(openLine.contains(const Offset(25, 25)), isFalse);
    final op1 = openLine.getPath();
    expect(op1, isNotNull);
    expect(identical(op1, openLine.getPath()), isTrue);
    openLine.dispose();
  });

  test('虚线生长动画与 PathHelper.dashLine 坐标一致且段数不变时复用缓冲', () {
    final shape = PolygonShape(
      const [Offset(0, 0), Offset(40, 0), Offset(40, 40), Offset(0, 40), Offset(0, 0)],
      dash: const [6, 4],
    );

    // 校验 t = 0.35（跨越第 1 条边进入第 2 条边）与 PathHelper.dashLine 逐坐标一致
    shape.animationT = 0.35;
    final rec1 = PictureRecorder();
    final spy1 = _SpyCanvas(Canvas(rec1));
    shape.draw(spy1, null, stroke);
    rec1.endRecording().dispose();

    final expectedOffsets = <Offset>[
      ...PathHelper.dashLine(const Offset(0, 0), const Offset(40, 0), 0, const [6, 4], 1.0),
      ...PathHelper.dashLine(const Offset(40, 0), const Offset(40, 40), 40, const [6, 4], 16 / 40),
    ];
    final expectedRaw = ShapeHelper.encodePoints(expectedOffsets);
    expect(spy1.rawPoints, hasLength(1));
    final actualRaw = spy1.rawPoints.single;
    expect(actualRaw.length, expectedRaw.length);
    for (var i = 0; i < expectedRaw.length; i++) {
      expect(actualRaw[i], closeTo(expectedRaw[i], 1e-4));
    }

    // 稍微推进 t（仍处于同一虚线段内），应复用同一 Float32List 缓冲区
    shape.animationT = 0.36;
    final rec2 = PictureRecorder();
    final spy2 = _SpyCanvas(Canvas(rec2));
    shape.draw(spy2, null, stroke);
    rec2.endRecording().dispose();
    expect(spy2.rawPoints.single, same(actualRaw));

    // 修改 dash 后缓冲区失效重建
    shape.dash = const [12, 4];
    final rec3 = PictureRecorder();
    final spy3 = _SpyCanvas(Canvas(rec3));
    shape.draw(spy3, null, stroke);
    rec3.endRecording().dispose();
    expect(spy3.rawPoints.single, isNot(same(actualRaw)));

    shape.dispose();
  });
}
