import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide isTrue;

class _RecordingCanvas extends Canvas2 {
  final paths = <Path>[];

  _RecordingCanvas(Canvas canvas) : super.from(() {}, canvas);

  @override
  void drawPath(Path path, Paint paint) => paths.add(Path.from(path));
}

List<Path> _recordPaths(void Function(Canvas2) draw) {
  final recorder = PictureRecorder();
  final canvas = _RecordingCanvas(Canvas(recorder));
  draw(canvas);
  recorder.endRecording().dispose();
  return canvas.paths;
}

class _CountingLineStyle implements LineStyle {
  final LineStyle inner;
  int applyCount = 0;

  _CountingLineStyle(this.inner);

  @override
  List<Curve> apply(List<Offset> list) {
    applyCount++;
    return inner.apply(list);
  }
}

class _CubicLineStyle implements LineStyle {
  const _CubicLineStyle();

  @override
  List<Curve> apply(List<Offset> list) {
    final result = <Curve>[];
    for (var i = 0; i < list.length - 1; i++) {
      final a = list[i];
      final b = list[i + 1];
      final dx = b.dx - a.dx;
      result.add(
        Curve(
          start: a,
          c1: Offset(a.dx + dx / 3, a.dy - 12),
          c2: Offset(a.dx + dx * 2 / 3, b.dy + 12),
          end: b,
        ),
      );
    }
    return result;
  }
}

void main() {
  const fill = PaintStyle.fill(fillColor: Color(0xFF3366FF));
  const stroke = PaintStyle.stroke(strokeColor: Color(0xFF000000), strokeWidth: 2);
  const fillAndStroke = PaintStyle(
    fillColor: Color(0xFF3366FF),
    strokeColor: Color(0xFF000000),
    strokeWidth: 2,
  );

  test('getSideShape 直接复用已拟合顶部曲线，不重复触发 lineStyle.apply', () {
    final counting = _CountingLineStyle(const _CubicLineStyle());
    final shape = AreaShape(
      upVertexs: const [
        [Offset(0, 10), Offset(50, 5), Offset(100, 15)],
      ],
      downVertexs: const [
        [Offset(0, 60), Offset(50, 60), Offset(100, 60)],
      ],
      lineStyle: counting,
      dash: const [6, 3],
    );

    // 构造期仅拟合 up/down 各一次
    expect(counting.applyCount, 2);

    final recorder = PictureRecorder();
    final canvas = _RecordingCanvas(Canvas(recorder));
    shape.draw(canvas, null, fillAndStroke);
    expect(counting.applyCount, 2);
    expect(canvas.paths, hasLength(2));
    recorder.endRecording().dispose();

    // 仅描边且无阴影时跳过空填充通道，仅绘制顶部边线
    final strokeRecorder = PictureRecorder();
    final strokeCanvas = _RecordingCanvas(Canvas(strokeRecorder));
    shape.draw(strokeCanvas, null, stroke);
    expect(strokeCanvas.paths, hasLength(1));
    strokeRecorder.endRecording().dispose();
    shape.dispose();
  });

  test('drawGeometry 使用绝对透明度绘制原始填充与顶部描边', () {
    final shape = AreaShape(
      upVertexs: const [
        [Offset(10, 20), Offset(110, 20)],
      ],
      downVertexs: const [
        [Offset(10, 60), Offset(110, 60)],
      ],
    );
    final strokeBounds = _recordPaths((canvas) => shape.draw(canvas, null, stroke)).single.getBounds();
    final morph = MorphState(path: Path()..addRect(const Rect.fromLTWH(0, 0, 10, 10)), style: fill);
    shape
      ..alpha = 0
      ..morphState = morph;

    final strokePaths = _recordPaths((canvas) => shape.drawGeometry(canvas, stroke, 0.5));
    expect(strokePaths.single.getBounds(), strokeBounds);
    final combinedPaths = _recordPaths((canvas) => shape.drawGeometry(canvas, fillAndStroke, 0.5));
    expect(combinedPaths.map((path) => path.getBounds()), [const Rect.fromLTRB(10, 20, 110, 60), strokeBounds]);
    expect(_recordPaths((canvas) => shape.drawGeometry(canvas, fillAndStroke, 0)), isEmpty);
    expect(shape.alpha, 0);
    expect(shape.morphState, same(morph));
    shape.dispose();
  });

  test('折线与曲线面积生长动画支持前进、回退与单槽缓存复用', () {
    for (final lineStyle in const <LineStyle>[NormalLineStyle(), _CubicLineStyle()]) {
      final shape = AreaShape(
        upVertexs: const [
          [Offset(0, 10), Offset(50, 10), Offset(100, 10)],
          [Offset(120, 20), Offset(170, 20), Offset(220, 20)],
        ],
        downVertexs: const [
          [Offset(0, 50), Offset(50, 50), Offset(100, 50)],
          [Offset(120, 50), Offset(170, 50), Offset(220, 50)],
        ],
        lineStyle: lineStyle,
      );

      double prevRight = -1;
      for (final t in [0.15, 0.35, 0.65, 0.9, 1.0]) {
        shape.animationT = t;
        final recorder = PictureRecorder();
        final canvas = _RecordingCanvas(Canvas(recorder));
        shape.draw(canvas, null, fill);
        expect(canvas.paths, isNotEmpty);
        final right = canvas.paths.map((p) => p.getBounds().right).reduce((a, b) => a > b ? a : b);
        expect(right, greaterThanOrEqualTo(prevRight - 1e-3));
        prevRight = right;
        recorder.endRecording().dispose();
      }

      // 动画回退应正确裁剪回较小边界
      shape.animationT = 0.25;
      final backRecorder = PictureRecorder();
      final backCanvas = _RecordingCanvas(Canvas(backRecorder));
      shape.draw(backCanvas, null, fill);
      expect(backCanvas.paths, hasLength(1));
      expect(backCanvas.paths.single.getBounds().right, closeTo(50, 2.0));
      backRecorder.endRecording().dispose();

      // 相同 animationT 连续绘制命中单槽缓存且几何一致
      final repeatRecorder = PictureRecorder();
      final repeatCanvas = _RecordingCanvas(Canvas(repeatRecorder));
      shape.draw(repeatCanvas, null, fill);
      expect(repeatCanvas.paths.single.getBounds(), backCanvas.paths.single.getBounds());
      repeatRecorder.endRecording().dispose();

      shape.dispose();
    }
  });

  test('首次绘制前设置 totalLength 仍按子区域弧长推进', () {
    final shape =
        AreaShape(
            upVertexs: const [
              [Offset(0, 10), Offset(40, 10)],
              [Offset(60, 10), Offset(120, 10)],
            ],
            downVertexs: const [
              [Offset(0, 50), Offset(40, 50)],
              [Offset(60, 50), Offset(120, 50)],
            ],
          )
          ..totalLength = 120
          ..animationT = 0.5;

    final paths = _recordPaths((canvas) => shape.draw(canvas, null, fill));
    expect(paths.map((path) => path.getBounds().right), [40, 80]);

    shape.rebuild();
    expect(shape.totalLength, 100);
    final rebuilt = _recordPaths((canvas) => shape.draw(canvas, null, fill));
    expect(rebuilt.map((path) => path.getBounds().right), [40, 70]);
    shape.dispose();
  });

  test('下边界收缩为一点时面积仍连续生长', () {
    final shape = AreaShape(
      upVertexs: const [
        [Offset(10, 20), Offset(110, 20)],
      ],
      downVertexs: const [
        [Offset(60, 60), Offset(60, 60)],
      ],
    );
    const laterPoint = Offset(75, 25);
    shape.animationT = 0.25;
    final early = _recordPaths((canvas) => shape.draw(canvas, null, fill)).single;
    expect(early.contains(const Offset(25, 25)), isTrue);
    expect(early.contains(laterPoint), isFalse);

    shape.animationT = 0.75;
    final later = _recordPaths((canvas) => shape.draw(canvas, null, fill)).single;
    expect(later.contains(laterPoint), isTrue);
    expect(later.getBounds().right, 85);
    shape.dispose();
  });

  test('getPath 直接复用单子区域路径并在多子区域合并与 rebuild 后刷新', () {
    final up = <Offset>[const Offset(0, 10), const Offset(40, 10)];
    final down = <Offset>[const Offset(0, 40), const Offset(40, 40)];
    final single = AreaShape(upVertexs: [up], downVertexs: [down]);
    final p1 = single.getPath();
    expect(p1, isNotNull);
    expect(p1!.getBounds(), const Rect.fromLTRB(0, 10, 40, 40));
    expect(identical(p1, single.getPath()), isTrue);

    up[1] = const Offset(80, 10);
    down[1] = const Offset(80, 40);
    single.rebuild();
    final p2 = single.getPath();
    expect(p2, isNotNull);
    expect(p2!.getBounds(), const Rect.fromLTRB(0, 10, 80, 40));
    single.dispose();

    final multi = AreaShape(
      upVertexs: const [
        [Offset(0, 10), Offset(20, 10)],
        [Offset(50, 10), Offset(70, 10)],
      ],
      downVertexs: const [
        [Offset(0, 30), Offset(20, 30)],
        [Offset(50, 30), Offset(70, 30)],
      ],
    );
    final mp = multi.getPath();
    expect(mp, isNotNull);
    expect(mp!.contains(const Offset(10, 20)), isTrue);
    expect(mp.contains(const Offset(35, 20)), isFalse);
    expect(mp.contains(const Offset(60, 20)), isTrue);
    multi.dispose();
  });

  test('hasSameMorphGeometry 准确区分相同与不同几何及配置', () {
    final a = AreaShape(
      upVertexs: const [
        [Offset(0, 10), Offset(50, 20)],
      ],
      downVertexs: const [
        [Offset(0, 60), Offset(50, 60)],
      ],
      dash: const [4, 2],
    );
    final b = AreaShape(
      upVertexs: const [
        [Offset(0, 10), Offset(50, 20)],
      ],
      downVertexs: const [
        [Offset(0, 60), Offset(50, 60)],
      ],
      dash: const [4, 2],
    );
    final diffDown = AreaShape(
      upVertexs: const [
        [Offset(0, 10), Offset(50, 20)],
      ],
      downVertexs: const [
        [Offset(0, 60), Offset(50, 70)],
      ],
      dash: const [4, 2],
    );
    expect(a.hasSameMorphGeometry(b), isTrue);
    expect(a.hasSameMorphGeometry(diffDown), isFalse);
    b.dash = const [8, 2];
    expect(a.hasSameMorphGeometry(b), isFalse);
    a.dispose();
    b.dispose();
    diffDown.dispose();
  });

  test('多子区域（>16）RTree 与小数量直接遍历在命中测试和视口裁剪下均准确', () {
    final upList = <List<Offset>>[];
    final downList = <List<Offset>>[];
    for (var i = 0; i < 24; i++) {
      final x = i * 30.0;
      upList.add([Offset(x, 10), Offset(x + 20, 10)]);
      downList.add([Offset(x, 40), Offset(x + 20, 40)]);
    }
    final shape = AreaShape(upVertexs: upList, downVertexs: downList);
    expect(shape.contains(const Offset(10, 25)), isTrue);
    expect(shape.contains(const Offset(25, 25)), isFalse);
    expect(shape.contains(const Offset(610, 25)), isTrue);
    expect(shape.contains(const Offset(900, 25)), isFalse);

    final recorder = PictureRecorder();
    final canvas = _RecordingCanvas(Canvas(recorder));
    shape.draw(canvas, RectBoundary.fromLTWH(28, 0, 65, 50), fill);
    // 视口 [28, 93] 仅覆盖第 1(30..50)、2(60..80)、3(90..110) 三个子区域
    expect(canvas.paths, hasLength(3));
    recorder.endRecording().dispose();
    shape.dispose();
  });

  test('样条超出原始顶点的部分可命中且通过视口剔除', () {
    const up = [Offset(0, 20), Offset(20, 20), Offset(40, 20), Offset(60, 50)];
    const down = [Offset(0, 60), Offset(20, 60), Offset(40, 60), Offset(60, 60)];
    const point = Offset(30, 17);
    final viewport = RectBoundary.fromLTWH(25, 13, 10, 6);

    for (final childCount in [1, 2, 17]) {
      final shape = AreaShape(
        upVertexs: List.generate(childCount, (i) => [for (final p in up) p.translate(i * 80.0, 0)]),
        downVertexs: List.generate(childCount, (i) => [for (final p in down) p.translate(i * 80.0, 0)]),
        lineStyle: const CatmullRomOpenCurve(smooth: 1),
      );
      expect(shape.getPath()!.contains(point), isTrue);
      expect(shape.contains(point), isTrue);
      final paths = _recordPaths((canvas) => shape.draw(canvas, viewport, fill));
      expect(paths.single.contains(point), isTrue);
      shape.dispose();
    }
  });

  test('buildShapes 堆叠与空值断点构建正确且无多余基线分配错误', () {
    final shapes = AreaShape.buildShapes(
      [
        [const Offset(0, 30), const Offset(20, 25), null, const Offset(40, 20), const Offset(60, 15)],
        [const Offset(0, 10), const Offset(20, 5), null, const Offset(40, 8), const Offset(60, 4)],
      ],
      const [],
      const NormalLineStyle(),
      50,
    );
    expect(shapes, hasLength(2));
    expect(shapes[0]!.stackIndex, 0);
    expect(shapes[1]!.stackIndex, 1);
    expect(shapes[0]!.contains(const Offset(10, 40)), isTrue);
    expect(shapes[0]!.contains(const Offset(30, 40)), isFalse);
    expect(shapes[1]!.contains(const Offset(10, 15)), isTrue);
    expect(shapes[1]!.contains(const Offset(10, 40)), isFalse);
    shapes[0]!.dispose();
    shapes[1]!.dispose();
  });
}
