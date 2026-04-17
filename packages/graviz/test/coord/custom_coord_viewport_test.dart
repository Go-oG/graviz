import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';

void main() {
  test('CustomCoord默认使用双轴无限视口并同步窗口尺寸', () {
    final view = CustomCoordView(_FakeContext(), CustomCoord());

    view.layout(LayoutReason.firstLayout, 0, 0, 400, 300);

    expect(view.xViewPort, isA<InfiniteViewport>());
    expect(view.yViewPort, isA<InfiniteViewport>());
    expect(view.viewport, isA<WorldCamera>());
    expect(view.worldCamera, same(view.viewport));
    expect(view.xViewPort.viewSize, 400);
    expect(view.yViewPort.viewSize, 300);
    expect(view.contentSize, const Size(400, 300));
  });

  test('坐标动作按窗口像素滚动并围绕指定焦点缩放', () {
    final context = _FakeContext();
    final view = CustomCoordView(context, CustomCoord());
    final handler = CoordActionHandler(view);
    view.layout(LayoutReason.firstLayout, 0, 0, 400, 300);

    handler.handleAction(
      context,
      CoordZoomAction(
        coord: view.coord,
        scaleXDelta: 2,
        scaleYDelta: 1,
        localPoint: const Offset(100, 150),
      ),
    );

    expect(view.xViewPort.zoom, 2);
    expect(view.xViewPort.scroll, 50);
    expect(view.xViewPort.contentToView(100), 100);
    expect(view.yViewPort.zoom, 1);

    handler.handleAction(
      context,
      CoordScrollAction(coord: view.coord, scrollX: -40, scrollTo: false),
    );

    expect(view.xViewPort.scroll, 30);
    handler.dispose();
  });

  test('CoordView将相机转换应用到真实Canvas', () {
    final view = CustomCoordView(_FakeContext(), CustomCoord());
    view.layout(LayoutReason.firstLayout, 0, 0, 400, 300);
    final camera = view.worldCamera!;
    camera.scrollTo(const Offset(50, 10));
    camera.zoomAtView(2, Offset.zero);

    final recorder = PictureRecorder();
    final canvas = Canvas2.from(() {}, Canvas(recorder));
    late List<double> transform;

    view.paintContent(canvas, () {
      transform = canvas.getTransform().toList();
    });

    expect(transform[0], 2);
    expect(transform[5], 2);
    expect(transform[12], -100);
    expect(transform[13], -20);
    expect(
      view.transformContentDirtyRect(const Rect.fromLTRB(100, 50, 120, 70)),
      const Rect.fromLTRB(100, 80, 140, 120),
    );
    recorder.endRecording().dispose();
  });

  testWidgets('CustomCoord绘制视图的窗口坐标和世界坐标互为逆变换', (tester) async {
    final pan = CoordPanInteraction(enableXDrag: true, enableYDrag: true);
    final zoom = CoordZoomInteraction(enableX: true, enableY: false);
    final mark = AggregateMark<int>(
      datas: ConstDataProvider<int>([1]),
      layout: const _EmptyAggregateLayout(),
      idFun: (values) => values.join('-'),
    );
    final controller = ChartController();
    final option = ChartOption(marks: [mark], interactions: [pan, zoom]);

    await tester.pumpWidget(
      fw.Directionality(
        textDirection: fw.TextDirection.ltr,
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option, controller: controller)),
      ),
    );
    await tester.pumpAndSettle();

    final context = controller.context!;
    final coord = context.viewManager.coordViewOfMark(mark)!;
    final markView = context.viewManager.markViewMap[mark]!;
    expect(coord, isA<CustomCoordView>());
    expect(markView.parent, same(coord));
    expect(coord.markViews, contains(markView));
    expect(coord.xViewPort.viewSize, coord.width);
    expect(coord.yViewPort.viewSize, coord.height);

    const viewPoint = Offset(80, 60);
    final globalPoint = markView.globalOffset + viewPoint;
    pan.onScrollStart(
      context,
      GestureEvent(
        type: GestureType.scrollStart,
        rawEvent: PointerDownEvent(position: globalPoint),
      ),
    );
    pan.onScrollUpdate(
      context,
      GestureEvent(
        type: GestureType.scrollMove,
        rawEvent: PointerMoveEvent(position: globalPoint),
        delta: const Offset(-20, 10),
      ),
    );
    expect(coord.xViewPort.scroll, 20);
    expect(coord.yViewPort.scroll, -10);

    final worldPoint = markView.globalToLocal(globalPoint, includeScroll: true);

    expect(worldPoint, const Offset(100, 50));
    expect(markView.localToGlobal(worldPoint, includeScroll: true), globalPoint);

    zoom.onZoomStart(
      context,
      GestureEvent(
        type: GestureType.zoomStart,
        rawEvent: PointerDownEvent(position: globalPoint),
        focalPoint: globalPoint,
      ),
    );
    zoom.onZoomUpdate(
      context,
      GestureEvent(
        type: GestureType.zoomUpdate,
        rawEvent: PointerMoveEvent(position: globalPoint),
        focalPoint: globalPoint,
        scale: 2,
      ),
    );
    await tester.pump();

    expect(coord.xViewPort.zoom, 2);
    expect(coord.yViewPort.zoom, 1);
    expect(markView.globalToLocal(globalPoint, includeScroll: true), worldPoint);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    controller.dispose();
  });
}

final class _EmptyAggregateLayout extends AggregateLayout<int> {
  const _EmptyAggregateLayout();

  @override
  List<AggregateSets<int>> layout(List<int> datas) {
    return [
      AggregateSets(
        id: 'set',
        values: [for (var index = 0; index < datas.length; index++) AggregateValue(index: index, value: datas[index])],
      ),
    ];
  }

  @override
  Shape buildShape(CoreMarkView view, AggregateSets<int> datas) => EmptyShape();
}

final class _FakeContext extends Fake implements Context {}
