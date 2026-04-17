import 'dart:async';
import 'dart:ui';

import 'package:flutter/animation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' show LinearGradient;
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart' hide Curve, isTrue;

class _TrackingScheduler extends Fake implements AnimScheduler {
  final added = <AnimNode>[];
  final removed = <AnimNode>[];

  @override
  void addAnimation(AnimNode animation) => added.add(animation);

  @override
  void removeAnimation(AnimNode animation) {
    removed.add(animation);
    animation.stop();
  }
}

class _FlingBase extends AbstractDisposable implements ContextProvider {
  @override
  final Context context;

  _FlingBase(this.context);
}

class _FlingHost extends _FlingBase with FlingAnimMixin {
  _FlingHost(super.context);
}

class _FakeContext extends Fake implements Context {
  @override
  final _TrackingScheduler animScheduler = _TrackingScheduler();
}

class _DisposableShape extends RectShape {
  bool disposed = false;
  int disposeCount = 0;

  _DisposableShape({super.left = 0, super.top = 0, super.right = 20, super.bottom = 20});

  @override
  void dispose() {
    disposed = true;
    disposeCount++;
    super.dispose();
  }
}

class _TestElement extends MarkElement {
  @override
  final String id;

  _TestElement(super.context, this.id, Shape initialShape) {
    shape = initialShape;
    style = const PaintStyle.fill(fillColor: Color(0xFFFF0000));
  }

  @override
  Mark get mark => throw UnimplementedError();

  @override
  void applyStateResolver() {}

  @override
  Future<Shape> onSyncShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) async => shape;

  @override
  Future<PaintStyle> onSyncStyle() async => style;

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;
}

class _TestGroup extends ElementGroup {
  _TestGroup(super.context, {required super.series, required super.elementList});

  @override
  Future<Shape> onBuildShape(MarkView view, {List<double>? dash, ShapeSpec? type, LineStyle? lineStyle}) async =>
      shape;

  @override
  Future<PaintStyle> onSyncStyle() async => style;

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip toolTip) => null;
}

class _DummyMarkView extends Fake implements MarkView {
  @override
  Mark get mark => PointMark<Map<String, Object>>(encoders: const [], dataProvider: constData(const []));

  @override
  CoordView get coord => _DummyCoordView();

  @override
  Scale? scaleOf(Mark mark, Dim dim) => null;
}

class _DummyCoordView extends Fake implements CoordView {
  @override
  final Coord coord = Cartesian();

  @override
  CoordType get coordType => CoordType.grid;

  @override
  CoordViewport get viewport => CoordViewport(
    x: FiniteViewport(viewSize: 800),
    y: FiniteViewport(viewSize: 600),
  );

  @override
  Size get contentSize => const Size(800, 600);

  @override
  Boundary? get paintBoundary => RectBoundary.fromLTWH(0, 0, 800, 600);
}

class _DrawSpyGroup extends ViewGroupNode {
  _DrawSpyGroup(super.context) {
    setBounds(const Offset(10, 20), const Size(120, 80));
  }
}

class _DrawSpyChild extends ViewNode {
  Rect? observedClip;

  _DrawSpyChild(super.context) {
    setBounds(const Offset(5, 6), const Size(40, 30));
  }

  @override
  Clipper get clipper => RectClipper(const Rect.fromLTWH(0, 0, 40, 30));

  @override
  void onDraw(Canvas2 canvas) {
    observedClip = canvas.getLocalClipBounds();
    canvas.drawRect(const Rect.fromLTWH(2, 2, 10, 10), Paint()..color = const Color(0xFF00AA00));
  }
}

CanvasCounter _record(void Function(Canvas2 canvas) draw) {
  final recorder = PictureRecorder();
  final counter = CanvasCounter();
  final canvas = Canvas2.from(() {}, Canvas(recorder), counter: counter);
  try {
    draw(canvas);
  } finally {
    recorder.endRecording().dispose();
  }
  return counter;
}

Future<void> _pumpChart(WidgetTester tester, ChartOption option, ChartController controller) async {
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: TextDirection.ltr,
      child: fw.SizedBox(
        width: 400,
        height: 300,
        child: Chart(option, controller: controller),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _disposeChart(WidgetTester tester, ChartController controller) async {
  await tester.pumpWidget(const fw.SizedBox.shrink());
  controller.dispose();
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 1 回归测试', () {
    test('FlingAnimMixin.stopAllFling 会真正移除调度器中的动画节点', () {
      final ctx = _FakeContext();
      final host = _FlingHost(ctx);
      final node1 = host.startFling(500, (_, _) => true);
      final node2 = host.startFling(-400, (_, _) => true);

      expect(ctx.animScheduler.added, [node1, node2]);
      host.stopAllFling();
      expect(ctx.animScheduler.removed, containsAll([node1, node2]));
      expect(node1.isFinished, isTrue);
      expect(node2.isFinished, isTrue);
    });

    test('Debouncer(leading: true, trailing: true) 单次事件不重复触发，多次事件首尾各触发一次', () async {
      final hits = <int>[];
      final debouncer = Debouncer<int>(
        wait: const Duration(milliseconds: 20),
        leading: true,
        trailing: true,
        callback: hits.add,
      );

      debouncer(1);
      expect(hits, [1]);
      await Future<void>.delayed(const Duration(milliseconds: 35));
      expect(hits, [1]);

      debouncer(2);
      debouncer(3);
      debouncer(4);
      expect(hits, [1, 2]);
      await Future<void>.delayed(const Duration(milliseconds: 35));
      expect(hits, [1, 2, 4]);

      debouncer.dispose();
    });

    test('TweenAnimNode 使用过冲曲线 easeOutBack 不会提前结束', () {
      final node = TweenAnimNode<double>(
        from: 0,
        to: 100,
        spec: const AnimData(
          animation: FadeInAnimation(),
          duration: Duration(milliseconds: 100),
          curve: Curves.easeOutBack,
        ),
      );
      // easeOutBack 在 raw=0.6 时曲线值 > 1.0，但动画尚未到达 raw=1.0
      final midResult = node.onFrame(0, 60000, 16000);
      expect(midResult, AnimFrameResult.repaint);
      expect(node.valueObs.value, greaterThan(100));

      final endResult = node.onFrame(0, 100000, 16000);
      expect(endResult, AnimFrameResult.completed);
      expect(node.valueObs.value, closeTo(100, 1e-6));
      node.dispose();
    });

    test('EmptyShape 单例保持不可变，修改属性或释放不会污染共享实例', () {
      final a = EmptyShape();
      final b = EmptyShape();
      expect(identical(a, b), isTrue);

      a.alpha = 0.2;
      a.dash = const [4, 4];
      a.rotation = const Angle.degrees(45);
      a.translateX = 99;
      a.scaleX = 3;
      a.setStyleFilter(const TintFilter(Color(0xFF0000FF)));
      a.dispose();
      a.rebuild();

      expect(b.alpha, 1.0);
      expect(b.dash, isEmpty);
      expect(b.rotation, Angle.zero);
      expect(b.translateX, 0);
      expect(b.scaleX, 1);
      expect(b.fillStyleFilter, isNull);
      expect(b.strokeStyleFilter, isNull);
    });

    test('PaintStyle.asPaint 复用画笔时在渐变前重置颜色与透明度', () {
      const semiSolid = PaintStyle.fill(fillColor: Color(0x40FF0000));
      final p1 = semiSolid.asPaint(false);
      expect((p1.color.a * 255).round(), 0x40);

      const grad = LinearGradient(colors: [Color(0xFFFF0000), Color(0xFF0000FF)]);
      const gradStyle = PaintStyle.fill(fillGradient: grad);
      final shader = grad.createShader(const Rect.fromLTWH(0, 0, 100, 100));
      final p2 = gradStyle.asPaint(false, shader: shader);
      expect(p2.color, const Color(0xFFFFFFFF));
      expect(p2.shader, same(shader));
      shader.dispose();
    });

    test('ElementStore.sortedValues 跨次复用排序结果并在 drawOrder 变化后自动刷新', () {
      final ctx = _FakeContext();
      final e1 = _TestElement(ctx, '1', RectShape(left: 0, top: 0, right: 10, bottom: 10))..drawOrder = 2;
      final e2 = _TestElement(ctx, '2', RectShape(left: 20, top: 0, right: 30, bottom: 10))..drawOrder = 1;
      final store = RTreeStore()..addAll([e1, e2]);

      final first = store.sortedValues();
      expect(first, [e2, e1]);
      final second = store.sortedValues();
      expect(second, same(first));

      e2.drawOrder = 10;
      final third = store.sortedValues();
      expect(third, [e1, e2]);

      final grid = HashGridStore()..addAll([e1, e2]);
      expect(grid.search(const Rect.fromLTWH(0, 0, 15, 15)), [e1]);
      expect(grid.search(const Rect.fromLTWH(20, 0, 15, 15)), [e2]);

      store.clear();
      grid.clear();
      e1.dispose();
      e2.dispose();
    });

    test('ElementGroup 会绘制并释放自身 labels', () {
      final ctx = _FakeContext();
      final leaf = LeafElement(
        ctx,
        datum: Datum(
          'd1',
          mark: PointMark<int>(encoders: const [], dataProvider: constData(const [])),
          markIndex: 0,
          rowData: DataRow.of(rawData: 1, index: 0),
          index: 0,
        ),
      )
        ..shape = RectShape(left: 0, top: 0, right: 10, bottom: 10)
        ..style = const PaintStyle.fill(fillColor: Color(0xFFFF0000));
      final group = _TestGroup(
        ctx,
        series: const SeriesKey(index: 0, value: 'g', dim: Dim.series),
        elementList: [leaf],
      );
      group.labels.add(Text2(text: '组标签', alignPoint: const Offset(10, 10)));

      final counter = _record((canvas) => group.drawLabel(canvas, null));
      expect(counter.drawParagraphCount, 1);

      group.disposeLabel();
      expect(group.labels, isEmpty);
      group.dispose();
    });

    test('DiffLayout 在更新动画期间保留旧 Shape 并在动画结束后释放', () async {
      final ctx = _FakeContext();
      final beginShape = _DisposableShape(left: 0, top: 0, right: 10, bottom: 10);
      final endShape = _DisposableShape(left: 30, top: 0, right: 40, bottom: 10);
      final element = _TestElement(ctx, 'same', beginShape);

      var ended = false;
      final diff = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [element],
        newNodeList: [element],
        onLayout: (nodes) {
          for (final n in nodes) {
            n.shape = endShape;
          }
        },
        onAnimateFrameUpdate: (_, _, _, _) {},
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 100)),
        ),
        onAnimateStart: (_) {},
        onAnimateEnd: (_) => ended = true,
      );

      final anims = await diff.layout();
      expect(anims, hasLength(1));
      final capturedAnim = anims.single;
      // 动画进行中，旧 shape 不得提前 dispose
      expect(beginShape.disposed, isFalse);

      capturedAnim.advanceFrame(0);
      capturedAnim.advanceFrame(100000);
      expect(ended, isTrue);
      // 动画结束后，旧 shape 正确释放且当前 shape 保持存活
      expect(beginShape.disposed, isTrue);
      expect(endShape.disposed, isFalse);
      element.dispose();
    });
  });

  group('Stage 2 回归测试', () {
    test('MarkType.area 标记为复合元素，避免按散点切分 512 块瓦片', () {
      expect(MarkType.area.isCompositeElement, isTrue);
      expect(TilePlanUtil.requiresDataLimit(MarkType.area), isFalse);
    });

    test('RenderNode 单画布绘制保留局部偏移与裁剪，且零开销无多余 saveLayer', () {
      final ctx = _FakeContext();
      final group = _DrawSpyGroup(ctx);
      final child = _DrawSpyChild(ctx);
      group.addViewInner(child, relayout: false);

      final counter = _record((canvas) => group.draw(canvas));
      expect(child.observedClip, const Rect.fromLTWH(0, 0, 40, 30));
      expect(counter.saveLayerCount, 0);
      expect(counter.drawRectCount, 1);

      group.dispose();
    });

    test('TileCellPlanner 5000 点位紧凑候选规划产出有效 TileMeta', () {
      final rects = List<Rect>.generate(
        5000,
        (i) => Rect.fromLTWH((i % 100) * 8.0, (i ~/ 100) * 10.0, 4, 4),
      );
      final buildCtx = TileBuildContext(
        view: _DummyMarkView(),
        dataCount: rects.length,
        contentRect: const Rect.fromLTWH(0, 0, 800, 600),
        viewportRect: const Rect.fromLTWH(0, 0, 800, 600),
        markType: MarkType.point,
        elementRects: rects,
        elementScale: 1.0,
      );

      final sw = Stopwatch()..start();
      final meta = TileCellPlanner.build(buildCtx);
      sw.stop();

      expect(meta.colCount, greaterThanOrEqualTo(7));
      expect(meta.rowCount, greaterThanOrEqualTo(7));
      expect(meta.allTileCount, lessThanOrEqualTo(hardMaxTiles));
      expect(sw.elapsedMilliseconds, lessThan(200));
    });

    test('AdaptiveTileCacher 小数据量在大画布下直绘且按 drawArea 精确裁剪', () {
      final meta = TileMeta(contentSize: const Size(1200, 800), colCount: 1, rowCount: 1, cellWidth: 1200, cellHeight: 800);
      Rect? paintedRect;
      final cacher = AdaptiveTileCacher(
        meta: meta,
        devicePixelRatio: 2.0,
        dataCount: 100,
        tilePainter: (canvas, area) {
          paintedRect = area;
          canvas.drawRect(area, Paint()..color = const Color(0xFF0000FF));
          return PaintResult.painted;
        },
      );

      final counter = _record((canvas) {
        cacher.paint(canvas, const Rect.fromLTWH(50, 60, 200, 150), (_, _) => PaintResult.none);
      });
      expect(paintedRect, const Rect.fromLTWH(50, 60, 200, 150));
      expect(counter.drawRectCount, 1);
      expect(counter.drawAtlasCount, 0);
      expect(counter.drawPictureCount, 0);
      cacher.dispose();
    });

    test('AtlasTileCacher 在 toImage 期间 invalidate 不死锁，重建成功后清理脏 Picture', () async {
      final meta = TileMeta(contentSize: const Size(100, 100), colCount: 2, rowCount: 2, cellWidth: 50, cellHeight: 50);
      var repaintCount = 0;
      final cacher = AtlasTileCacher(
        meta: meta,
        devicePixelRatio: 1.0,
        dirtyRatioThreshold: 0.2,
        tilePainter: (canvas, area) {
          canvas.drawRect(area, Paint()..color = const Color(0xFFFF0000));
          return PaintResult.painted;
        },
      );

      void paintOnce() {
        final recorder = PictureRecorder();
        final canvas = Canvas2.from(() => repaintCount++, Canvas(recorder));
        cacher.paint(canvas, const Rect.fromLTWH(0, 0, 100, 100), cacher.tilePainter);
        recorder.endRecording().dispose();
      }

      // 第 1 帧启动异步 toImage
      paintOnce();
      expect(cacher.hasAtlas, isFalse);

      // 异步构建期间触发失效 + 再次绘制（旧逻辑此处会永久卡死在 _fullPicture）
      cacher.invalidate(const [Rect.fromLTWH(0, 0, 20, 20)]);
      paintOnce();

      // 等待首次过期构建返回并触发下一轮构建完成
      await Future<void>.delayed(const Duration(milliseconds: 50));
      paintOnce();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(cacher.hasAtlas, isTrue);
      expect(repaintCount, greaterThan(0));
      cacher.dispose();
    });

    test('PictureTileCacher 强制执行 maxCachedTileCount LRU 淘汰并跳过空 Picture 缓存', () {
      final meta = TileMeta(contentSize: const Size(400, 100), colCount: 4, rowCount: 1, cellWidth: 100, cellHeight: 100);
      final cacher = PictureTileCacher(meta: meta, maxCachedTileCount: 2);
      var paintCalls = 0;

      PaintResult painter(Canvas2 canvas, Rect rect) {
        paintCalls++;
        if (rect.left >= 300) {
          return PaintResult.none;
        }
        canvas.drawRect(rect, Paint()..color = const Color(0xFF00FF00));
        return PaintResult.painted;
      }

      // 绘制 tile 0, 1 -> 缓存满 (2)
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(0, 0, 200, 100), painter));
      expect(paintCalls, 2);

      // 再次命中 tile 0 -> 提升为 MRU，tile 1 成为最久未使用
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(0, 0, 100, 100), painter));
      expect(paintCalls, 2);

      // 绘制 tile 2 -> 淘汰 tile 1，保留 tile 0 & tile 2
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(200, 0, 100, 100), painter));
      expect(paintCalls, 3);

      // tile 0 仍在缓存，不重绘
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(0, 0, 100, 100), painter));
      expect(paintCalls, 3);

      // tile 1 已被淘汰，重绘一次
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(100, 0, 100, 100), painter));
      expect(paintCalls, 4);

      // 空 tile 3 首次绘制后记为 PaintResult.none，后续跳过录制
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(300, 0, 100, 100), painter));
      expect(paintCalls, 5);
      _record((canvas) => cacher.paint(canvas, const Rect.fromLTWH(300, 0, 100, 100), painter));
      expect(paintCalls, 5);

      cacher.dispose();
    });

    test('PathsShape 静态/动画/虚线绘制延迟采样点集，按需采样结果准确', () {
      final vertices = List<Offset>.generate(200, (i) => Offset(i * 4.0, (i % 7) * 15.0));
      final shape = PathsShape.fromVertex(vertices);
      const stroke = PaintStyle.stroke(strokeColor: Color(0xFF0000FF), strokeWidth: 2);

      // 完整绘制与动画裁剪绘制都不触发密集点采样
      _record((canvas) => shape.draw(canvas, null, stroke));
      expect(shape.meta.hasSampledPoints, isFalse);

      shape.animationT = 0.5;
      _record((canvas) => shape.draw(canvas, null, stroke));
      expect(shape.meta.hasSampledPoints, isFalse);

      shape.dash = const [6, 4];
      _record((canvas) => shape.draw(canvas, null, stroke));
      expect(shape.meta.hasSampledPoints, isFalse);

      // 显式按百分比采样时按需触发
      final mid = shape.sampleAtPercent(0.5);
      expect(mid, isNotNull);
      expect(shape.meta.hasSampledPoints, isTrue);
      expect(mid!.globalLen, closeTo(shape.meta.totalLength * 0.5, 1e-3));

      shape.dispose();
    });

    test('FrameCoalescer 支持首帧立即触发、同帧 merge 合并及 flush/dispose', () {
      final received = <int>[];
      final coalescer = FrameCoalescer<int>(
        callback: received.add,
        merge: (a, b) => a + b,
      );

      coalescer(10);
      expect(received, [10]);
      coalescer(5);
      coalescer(7);
      expect(received, [10]);
      expect(coalescer.hasPending, isTrue);

      coalescer.flush();
      expect(received, [10, 12]);
      expect(coalescer.hasPending, isFalse);

      coalescer.dispose();
      coalescer(99);
      expect(received, [10, 12]);
    });

    testWidgets('CalendarCoordView.onPixelOf 缓存有序节点后返回精确格子中心', (tester) async {
      final controller = ChartController();
      final start = DateTime(2025, 1, 1);
      final end = DateTime(2025, 3, 31);
      final coord = Calendar(range: Pair(start, end), cellSize: const [16, 16]);
      final option = ChartOption(coord: [coord], marks: const [], interactions: const []);

      await _pumpChart(tester, option, controller);

      final view = controller.context!.viewManager.coordViewOf(coord)! as CalendarCoordView;
      final firstRect = view.convert2(start);
      final lastRect = view.convert2(end);
      final midDate = start.add(const Duration(days: 45));
      final midRect = view.convert2(midDate);

      final mark = PointMark<int>(encoders: const [], dataProvider: constData(const []));
      final xBinding = ScaleBinding(mark: mark, encoder: const NoneEncoder(dim: Dim.x));
      final yBinding = ScaleBinding(mark: mark, encoder: const NoneEncoder(dim: Dim.y));

      expect(view.onPixelOf(xBinding, Normalized.zero), closeTo(firstRect.center.dx, 1e-6));
      expect(view.onPixelOf(yBinding, Normalized.zero), closeTo(firstRect.center.dy, 1e-6));
      expect(view.onPixelOf(xBinding, Normalized.one), closeTo(lastRect.center.dx, 1e-6));
      expect(view.onPixelOf(yBinding, Normalized.one), closeTo(lastRect.center.dy, 1e-6));
      // 90 天区间 (0..89)，第 45 天归一化值为 45/89
      expect(view.onPixelOf(xBinding, const Normalized(45 / 89)), closeTo(midRect.center.dx, 1e-6));
      expect(view.onPixelOf(yBinding, const Normalized(45 / 89)), closeTo(midRect.center.dy, 1e-6));

      await _disposeChart(tester, controller);
    });

    testWidgets('SliderWheel 双轴滚轮缩放合并为单次 CoordViewportEvent', (tester) async {
      final controller = ChartController();
      final coord = Cartesian();
      final wheel = SliderWheel(x: SliderWheelDirection.always, y: SliderWheelDirection.always);
      final option = ChartOption(
        coord: [coord],
        marks: const [],
        interactions: [wheel],
      );

      await _pumpChart(tester, option, controller);

      final context = controller.context!;
      final coordView = context.viewManager.coordViewOf(coord)!;
      coordView.xViewPort.setMaxZoom(10);
      coordView.yViewPort.setMaxZoom(10);
      var viewportEvents = 0;
      final sub = coordView.viewport.listen((_) => viewportEvents++);

      final center = coordView.windowBox.shift(coordView.globalOffset).center;
      final scrollEvent = PointerScrollEvent(position: center, scrollDelta: const Offset(0, -10));
      wheel.onScrollUpdate(
        context,
        GestureEvent(
          type: GestureType.scrollMove,
          rawEvent: scrollEvent,
          delta: const Offset(0, -10),
        ),
      );

      // X 和 Y 都在同一次 batch 中提交，仅触发 1 次视口变更事件
      expect(viewportEvents, 1);
      expect(coordView.xViewPort.dataRange.end.value - coordView.xViewPort.dataRange.start.value, lessThan(1.0));
      expect(coordView.yViewPort.dataRange.end.value - coordView.yViewPort.dataRange.start.value, lessThan(1.0));

      sub.dispose();
      await _disposeChart(tester, controller);
    });

    test('GestureDispatcher 捕获拖拽回调中注销自身与其他节点不抛 ConcurrentModificationError 且跳过已注销节点', () {
      final ctx = _FakeContext();
      final dispatcher = GestureDispatcher(const GestureConfig());
      final received = <String>[];

      late final GestureNode nodeA;
      late final GestureNode nodeB;
      late final GestureNode nodeC;

      nodeA = GestureNode(
        priority: Priority.high,
        dragBehavior: GestureDragBehavior.captureOnStart,
        hintFun: (_, _) => true,
      )..registerScroll(
          (_, _) {},
          (_, _) {
            received.add('A');
            dispatcher.removeGestureNode(nodeA);
            dispatcher.removeGestureNode(nodeB);
          },
          (_, _) {},
        );
      nodeB = GestureNode(
        priority: Priority.normal,
        dragBehavior: GestureDragBehavior.captureOnStart,
        hintFun: (_, _) => true,
      )..registerScroll(
          (_, _) {},
          (_, _) {
            received.add('B');
          },
          (_, _) {},
        );
      nodeC = GestureNode(
        priority: Priority.low,
        dragBehavior: GestureDragBehavior.captureOnStart,
        hintFun: (_, _) => true,
      )..registerScroll(
          (_, _) {},
          (_, _) {
            received.add('C');
          },
          (_, _) {},
        );

      dispatcher.addGestureNode(nodeA);
      dispatcher.addGestureNode(nodeB);
      dispatcher.addGestureNode(nodeC);

      const move = PointerMoveEvent(position: Offset(10, 10), delta: Offset(5, 0));
      dispatcher.onScrollStart(ctx, move);
      expect(() => dispatcher.onScrollUpdateWithDelta(ctx, move, const Offset(5, 0)), returnsNormally);
      // nodeA 注销了自己和 nodeB，仅 nodeA 与仍存活的 nodeC 收到该次回调
      expect(received, ['A', 'C']);

      received.clear();
      dispatcher.onScrollUpdateWithDelta(ctx, move, const Offset(5, 0));
      expect(received, ['C']);

      dispatcher.dispose();
    });

    test('重叠异步 DiffLayout 共享同一起始 Shape 时，旧任务取消不会提前释放新过渡使用的图形', () async {
      final ctx = _FakeContext();
      final startShape = _DisposableShape(left: 0, top: 0, right: 10, bottom: 10);
      final endShape2 = _DisposableShape(left: 50, top: 0, right: 60, bottom: 10);
      final element = _TestElement(ctx, 'shared', startShape);

      final round1Gate = Completer<void>();
      var round1Active = true;
      var round2Ended = false;

      final diff1 = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [element],
        newNodeList: [element],
        onLayout: (_) => round1Gate.future,
        onAnimateFrameUpdate: (_, _, _, _) {},
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 100)),
        ),
        onAnimateStart: (_) {},
        onAnimateEnd: (_) {},
        isActive: () => round1Active,
      );

      final future1 = diff1.layout();

      // 第一轮仍在等待 onLayout 时，第二轮启动并复用同一个 startShape
      round1Active = false;
      final diff2 = DiffLayout<MarkElement>(
        view: _DummyMarkView(),
        oldNodeList: [element],
        newNodeList: [element],
        onLayout: (nodes) {
          for (final n in nodes) {
            n.shape = endShape2;
          }
        },
        onAnimateFrameUpdate: (_, _, _, _) {},
        removeDataCall: (_) {},
        optionFun: (_) => const AnimationSpec(
          enter: null,
          exit: null,
          update: AnimData(animation: MorphAnimation(), duration: Duration(milliseconds: 100)),
        ),
        onAnimateStart: (_) {},
        onAnimateEnd: (_) => round2Ended = true,
      );

      final anims2 = await diff2.layout();
      expect(anims2, hasLength(1));
      expect(startShape.disposed, isFalse);

      // 第一轮异步恢复并因 isActive=false 取消清理，不应释放第二轮仍在使用的 startShape
      round1Gate.complete();
      expect(await future1, isEmpty);
      expect(startShape.disposed, isFalse);

      // 第二轮动画结束后，startShape 恰好被释放一次
      anims2.single.advanceFrame(0);
      anims2.single.advanceFrame(100000);
      expect(round2Ended, isTrue);
      expect(startShape.disposed, isTrue);
      expect(startShape.disposeCount, 1);
      expect(endShape2.disposed, isFalse);
      element.dispose();
    });

    testWidgets('SliderWheel 同帧跨坐标系滚动不丢失前一个坐标系的缩放增量', (tester) async {
      final controller = ChartController();
      final coordA = Cartesian(id: 'a');
      final coordB = Cartesian(id: 'b');
      final wheel = SliderWheel(x: SliderWheelDirection.always, y: SliderWheelDirection.never);
      final option = ChartOption(
        coord: [coordA, coordB],
        marks: const [],
        interactions: [wheel],
        composition: SpaceFlex(
          children: [
            FlexItem(composition: CoordComposition('a'), ratio: 1),
            FlexItem(composition: CoordComposition('b'), ratio: 1),
          ],
        ),
      );

      await _pumpChart(tester, option, controller);

      final context = controller.context!;
      final viewA = context.viewManager.coordViewOf(coordA)!;
      final viewB = context.viewManager.coordViewOf(coordB)!;
      viewA.xViewPort.setMaxZoom(10);
      viewB.xViewPort.setMaxZoom(10);

      final centerA = viewA.windowBox.shift(viewA.globalOffset).center;
      final centerB = viewB.windowBox.shift(viewB.globalOffset).center;

      void sendWheel(Offset pos, double dy) {
        final raw = PointerScrollEvent(position: pos, scrollDelta: Offset(0, dy));
        wheel.onScrollUpdate(
          context,
          GestureEvent(type: GestureType.scrollMove, rawEvent: raw, delta: Offset(0, dy)),
        );
      }

      // 1) 首事件立即执行于 coordA，进入同帧合并窗口
      sendWheel(centerA, -10);
      final spanAAfterFirst = viewA.xViewPort.dataRange.end.value - viewA.xViewPort.dataRange.start.value;
      expect(spanAAfterFirst, lessThan(1.0));
      expect(viewB.xViewPort.dataRange.end.value - viewB.xViewPort.dataRange.start.value, closeTo(1.0, 1e-9));

      // 2) 同一帧内先收到 coordA 的待处理滚轮，再收到 coordB 的滚轮
      sendWheel(centerA, -15);
      sendWheel(centerB, -20);

      // 下一帧回调触发后，coordA 的二次缩放与 coordB 的缩放都应生效
      await tester.pump();
      final spanAFinal = viewA.xViewPort.dataRange.end.value - viewA.xViewPort.dataRange.start.value;
      final spanBFinal = viewB.xViewPort.dataRange.end.value - viewB.xViewPort.dataRange.start.value;
      expect(spanAFinal, lessThan(spanAAfterFirst));
      expect(spanBFinal, lessThan(1.0));

      await _disposeChart(tester, controller);
    });
  });
}
