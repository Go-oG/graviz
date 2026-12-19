import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  for (final transposed in [false, true]) {
    testWidgets('松开后只显示选中散点，转置=$transposed', (tester) async {
      final zoom = BrushZoomInteraction();
      final coord = Cartesian(transposed: transposed);
      final mark = _points();
      final c = await _pump(tester, zoom, [coord], marks: [mark]);
      final view = c.viewManager.coordView!;
      final points = c.viewManager.markViewMap[mark]!;
      final selected = points.getAllElements().whereType<LeafElement>().singleWhere((e) => e.datum.origin == 75);
      final center = points.localToGlobal(selected.boundary.asRect.center, includeScroll: true);
      final rect = Rect.fromCenter(center: center, width: 60, height: 60);
      final overlay = view.children.whereType<BrushView>().single;
      zoom.onScrollStart(
        c,
        GestureEvent(
          type: GestureType.scrollStart,
          rawEvent: PointerDownEvent(position: rect.bottomRight),
        ),
      );
      zoom.onScrollUpdate(
        c,
        GestureEvent(
          type: GestureType.scrollMove,
          rawEvent: PointerMoveEvent(position: rect.topLeft),
        ),
      );
      await tester.pump();
      expect(overlay.visible, true);
      expect(view.xViewPort.zoom, 1);
      final changes = <CoordViewportEvent>[];
      final sub = view.viewport.listen(changes.add);
      zoom.onScrollEnd(
        c,
        GestureEvent(
          type: GestureType.scrollEnd,
          rawEvent: PointerUpEvent(position: rect.topLeft),
        ),
      );
      expect(changes, hasLength(1));
      sub.dispose();
      expect(overlay.visible, isFalse);
      await tester.pumpAndSettle();
      final visible = points.getAllElements().whereType<LeafElement>().where(
        (point) => points.visibleContentBox.contains(point.boundary.asRect.center),
      );
      expect(visible.map((e) => e.datum.origin), [75]);
      expect(c.dataManager.markDatums(mark), hasLength(5));
      zoom.reset();
      await tester.pumpAndSettle();
      expect(view.xViewPort.dataRange, NormalizedRange.full);
      expect(view.yViewPort.dataRange, NormalizedRange.full);
      expect(view.xViewPort.maxZoom, 1);
    });
  }

  for (final mode in [BrushMode.x, BrushMode.y]) {
    testWidgets('单轴框选沿屏幕方向累积，保留另一轴范围 $mode', (tester) async {
      final zoom = BrushZoomInteraction(brush: Brush(mode: mode, minSelectionSize: 10));
      final coord = Cartesian(transposed: true);
      final c = await _pump(tester, zoom, [coord]);
      final view = c.viewManager.coordView!;
      final axis = mode == BrushMode.x ? view.xViewPort : view.yViewPort;
      final other = mode == BrushMode.x ? view.yViewPort : view.xViewPort;
      other.setMaxZoom(2);
      other.zoomToRange(NormalizedRange.of(0.1, 0.6));
      final initial = other.dataRange;
      final plot = _plot(view);
      zoom.moveToSelection(c, coord, Rect.fromLTWH(plot.left, plot.top, 5, 5));
      expect(axis.zoom, 1);
      for (var i = 0; i < 2; i++) {
        zoom.moveToSelection(c, coord, Rect.fromPoints(plot.center, plot.bottomRight), notifyEvent: false);
        expect(view.children.whereType<BrushView>().single.visible, isFalse);
        await tester.pumpAndSettle();
      }
      expect(axis.dataRange.start.value, closeTo(0.75, 1e-8));
      expect(axis.dataRange.end.value, closeTo(1, 1e-8));
      expect(other.dataRange, initial);
      zoom.reset();
      expect(axis.zoom, 1);
      expect(other.dataRange, initial);
    });
  }

  testWidgets('多视图使用各自的全局偏移，互不影响，可单独重置', (tester) async {
    final zoom = BrushZoomInteraction();
    final left = Cartesian();
    final right = Polar(transposed: true);
    final c = await _pump(tester, zoom, [left, right]);
    final a = c.viewManager.coordViewOf(left)!;
    final b = c.viewManager.coordViewOf(right)!;
    final plot = _plot(b);
    expect(plot.left, greaterThan(_plot(a).center.dx));
    final before = b.visibleContentRect;
    final gesture = await tester.startGesture(plot.center - const Offset(30, 30));
    await gesture.moveTo(plot.center);
    await gesture.moveTo(plot.bottomRight);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(b.visibleContentRect, Rect.fromPoints(before.center, before.bottomRight));
    expect(a.xViewPort.zoom, 1);
    zoom.moveToSelection(c, left, Rect.fromPoints(_plot(a).topLeft, _plot(a).center));
    expect(a.xViewPort.zoom, 2);
    zoom.reset(coord: right);
    expect(b.visibleContentRect, before);
    expect(a.xViewPort.zoom, 2);
    zoom.reset();
    expect(a.xViewPort.zoom, 1);
  });

  testWidgets('叠放视图只放大命中的顶层，重置可以取消未完成的拖拽', (tester) async {
    final zoom = BrushZoomInteraction();
    final c = await _pump(tester, zoom, [Cartesian(), Cartesian()], layered: true);
    final views = c.viewManager.coordViews;
    final plot = _plot(views.last);
    final start = plot.center - const Offset(30, 30);
    final cancelled = await tester.startGesture(start);
    await cancelled.moveTo(plot.center);
    await cancelled.moveTo(plot.bottomRight);
    zoom.reset();
    await cancelled.up();
    await tester.pumpAndSettle();
    expect(views.last.xViewPort.zoom, 1);
    expect(views.last.children.whereType<BrushView>().single.visible, false);

    final gesture = await tester.startGesture(start);
    await gesture.moveTo(plot.center);
    await gesture.moveTo(plot.bottomRight);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(views.first.xViewPort.zoom, 1);
    expect(views.last.xViewPort.zoom, 2);
  });

  testWidgets('极坐标按投影后的矩形放大，图元绘制与命中位置一致', (tester) async {
    final zoom = BrushZoomInteraction();
    final coord = Polar();
    final mark = _points();
    final c = await _pump(tester, zoom, [coord], marks: [mark]);
    final view = c.viewManager.coordView!;
    final points = c.viewManager.markViewMap[mark]!;
    final point = points.getAllElements().whereType<LeafElement>().singleWhere((e) => e.datum.origin == 25);
    final center = point.boundary.asRect.center;
    final global = points.localToGlobal(center, includeScroll: true);
    final selection = Rect.fromCenter(center: global, width: 40, height: 50);
    zoom.moveToSelection(c, coord, selection);
    await tester.pumpAndSettle();

    final plot = _plot(view);
    final hits = InteractionUtil.hitElementsByView(view.markViews, plot.center);
    expect(hits[points], [point]);
    final recorder = PictureRecorder();
    final canvas = Canvas2.from(() {}, Canvas(recorder));
    view.paintContent(canvas, () {
      final matrix = canvas.getTransform();
      expect(center.dx * matrix[0] + matrix[12], closeTo(plot.width / 2, 1e-3));
      expect(center.dy * matrix[5] + matrix[13], closeTo(plot.height / 2, 1e-3));
    });
    recorder.endRecording().dispose();
    zoom.reset();
    expect(points.localToGlobal(center, includeScroll: true), global);
  });

  for (final coord in [
    Polar(),
    Theta(),
    Radar(),
    Helix(),
    Parallel(),
    Calendar(range: Pair(DateTime(2025), DateTime(2026))),
  ]) {
    testWidgets('${coord.type} 在布局后的平面缩放并保持坐标互逆', (tester) async {
      final zoom = BrushZoomInteraction();
      final c = await _pump(tester, zoom, [coord]);
      final view = c.viewManager.coordView!;
      final plot = _plot(view);
      final before = view.visibleContentRect;
      for (var i = 0; i < 2; i++) {
        zoom.moveToSelection(c, coord, Rect.fromPoints(plot.topLeft, plot.center));
        await tester.pumpAndSettle();
      }
      final expected = Rect.fromLTWH(before.left, before.top, before.width / 4, before.height / 4);
      expect(view.visibleContentRect, expected);
      expect(view.contentToView(expected.center), plot.center - plot.topLeft);
      expect(view.viewToContent(plot.center - plot.topLeft), expected.center);
      zoom.reset();
      expect(view.visibleContentRect, before);
    });
  }

  testWidgets('无限画布连续放大突破原上限，重置恢复相机', (tester) async {
    final zoom = BrushZoomInteraction();
    final coord = CustomCoord();
    final c = await _pump(tester, zoom, [coord]);
    final view = c.viewManager.coordView!;
    final camera = view.worldCamera!;
    camera.zoomAtView(2, Offset.zero);
    camera.scrollTo(const Offset(-60, 30));
    final plot = _plot(view);
    final before = view.visibleContentRect;
    for (var i = 0; i < 4; i++) {
      zoom.moveToSelection(c, coord, Rect.fromPoints(plot.center, plot.bottomRight));
    }
    expect(camera.scale, const Offset(32, 32));
    expect(view.visibleContentRect.bottomRight, before.bottomRight);
    zoom.reset();
    expect(camera.scale, const Offset(2, 2));
    expect(camera.x.maxZoom, 10);
    expect(view.visibleContentRect, before);
  });
}

Rect _plot(CoordView view) => view.windowBox.shift(view.globalOffset);

PointMark<int> _points() => PointMark<int>(
  dataProvider: ConstDataProvider([0, 25, 50, 75, 100]),
  animation: AnimationSpec.none,
  encoders: [
    Encoder.of(dim: Dim.x, fieldName: 'x', accessor: (n, _) => n),
    Encoder.of(dim: Dim.y, fieldName: 'y', accessor: (n, _) => n),
  ],
);

Future<Context> _pump(
  WidgetTester tester,
  BrushZoomInteraction zoom,
  List<Coord> coords, {
  List<Mark> marks = const [],
  bool layered = false,
}) async {
  final controller = ChartController();
  addTearDown(controller.dispose);
  final option = ChartOption(
    marks: marks,
    coord: coords,
    composition: layered
        ? null
        : SpaceFlex(children: [for (final coord in coords) FlexItem(composition: CoordComposition(coord.id))]),
    interactions: [zoom],
  );
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: TextDirection.ltr,
      child: Chart(option, controller: controller),
    ),
  );
  await tester.pumpAndSettle();
  return controller.context!;
}
