import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  testWidgets('悬停空白区域也可移动透明节点，只更新指定节点并使用内容坐标', (tester) async {
    final scene = await _showGraph(tester, GCircularLayout<int, int>());
    final other = scene.runtime.vertexList.last;
    final otherPosition = scene.layout.nodeDragPosition(scene.runtime, other);
    final coord = scene.context.viewManager.coordViewOfMark(scene.mark)!;
    coord.worldCamera!.scrollTo(const Offset(30, 20));
    coord.worldCamera!.zoomAtView(2, Offset.zero);
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final position = scene.view.globalOffset + const Offset(100, 80);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(scene.screen(position));
    await tester.pump();
    final expected = scene.view.globalToLocal(position, includeScroll: true);
    expect(scene.position, expected);
    expect(scene.runtime.element(scene.node)!.boundary.boxCenter, expected);
    expect(scene.layout.nodeDragPosition(scene.runtime, other), otherPosition);
    await mouse.moveTo(Offset.zero);
    await mouse.removePointer();
    await scene.close(tester);
  });

  testWidgets('按下空白后立即跟随，多指和非主按钮不干扰，移出图表后仍可取消', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    attr.fx = attr.x;
    final fixedX = attr.fx;
    final position = scene.view.globalOffset + const Offset(70, 60);
    final pointer = await tester.startGesture(scene.screen(position), pointer: 1);
    expect(scene.position, scene.view.globalToLocal(position, includeScroll: true));
    scene.follow.onPoint(
      scene.context,
      PointerDownEvent(
        pointer: 2,
        position: position + const Offset(30, 30),
        buttons: kPrimaryButton,
      ),
    );
    scene.follow.onPoint(scene.context, const PointerCancelEvent(pointer: 2));
    expect(scene.position, scene.view.globalToLocal(position, includeScroll: true));
    final outside = scene.view.globalOffset - const Offset(20, 20);
    await pointer.moveTo(scene.screen(outside));
    await tester.pump();
    expect(scene.position, scene.view.globalToLocal(outside, includeScroll: true));
    await pointer.cancel();
    expect(attr.fx, fixedX);
    expect(attr.fy, isNull);
    await tester.pumpAndSettle();
    final before = scene.position;
    final secondary = await tester.startGesture(
      scene.screen(position),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await secondary.moveBy(const Offset(20, 20));
    expect(scene.position, before);
    await secondary.up();
    await scene.close(tester);
  });

  testWidgets('悬停激活力模拟，其他节点继续运动，离开时恢复固定状态并冷却', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    final position = scene.view.globalOffset + const Offset(80, 70);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(scene.screen(position));
    await tester.pump();
    expect(attr.fx, attr.x);
    expect(attr.fy, attr.y);
    final other = scene.runtime.vertexList.last;
    final before = scene.layout.nodeDragPosition(scene.runtime, other);
    await tester.pump(const Duration(milliseconds: 50));
    expect(scene.layout.nodeDragPosition(scene.runtime, other), isNot(before));
    expect(scene.position, scene.view.globalToLocal(position, includeScroll: true));
    final next = position + const Offset(20, 10);
    await mouse.moveTo(scene.screen(next));
    await tester.pump();
    expect(scene.position, scene.view.globalToLocal(next, includeScroll: true));
    await mouse.moveTo(Offset.zero);
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    await scene.close(tester);
  });

  testWidgets('可在正常结束后保留固定，取消跟随不会新增固定', (tester) async {
    final scene = await _showGraph(tester, _forceLayout(), pinOnEnd: true);
    final position = scene.view.globalOffset + const Offset(80, 70);
    final pointer = await tester.startGesture(scene.screen(position));
    await pointer.up();
    final expected = scene.view.globalToLocal(position, includeScroll: true);
    expect(scene.runtime.pinnedPositions[scene.node.id], expected);
    await tester.pumpAndSettle();
    expect(scene.position, expected);
    scene.layout.unpinNode(scene.runtime, scene.node);
    final cancelled = await tester.startGesture(scene.screen(position));
    await cancelled.cancel();
    expect(scene.runtime.pinnedPositions, isEmpty);
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await tester.pumpAndSettle();
    await scene.close(tester);
  });

  testWidgets('限定目标图，忽略不存在的节点，并在禁用或销毁时释放跟随', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final position = scene.view.globalOffset + const Offset(80, 70);
    final before = scene.position;
    final wrongMark = GNodeFollowPointerInteraction<int, int>(nodeId: 'a', markId: 'other');
    final missingNode = GNodeFollowPointerInteraction<int, int>(nodeId: 'missing');
    final event = PointerDownEvent(position: position, buttons: kPrimaryButton);
    expect(wrongMark.hitTest(scene.context, position), false);
    wrongMark.onPoint(scene.context, event);
    missingNode.onPoint(scene.context, event);
    expect(scene.position, before);
    wrongMark.dispose();
    missingNode.dispose();
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final pointer = await tester.startGesture(scene.screen(position));
    scene.follow.enable = false;
    await pointer.moveBy(const Offset(20, 10));
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await pointer.up();
    await tester.pumpAndSettle();
    scene.follow.enable = true;
    final next = await tester.startGesture(scene.screen(position));
    expect(attr.fx, isNotNull);
    scene.follow.dispose();
    scene.follow.dispose();
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await next.cancel();
    await tester.pumpAndSettle();
    await scene.close(tester);
  });

  testWidgets('布局重建和卸载图表会清理跟随状态与动画', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final runtime = scene.runtime;
    final position = scene.view.globalOffset + const Offset(80, 70);
    final pointer = await tester.startGesture(scene.screen(position));
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(scene.runtime, isNot(same(runtime)));
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    final before = scene.position;
    await pointer.moveBy(const Offset(20, 10));
    expect(scene.position, before);
    await pointer.cancel();
    final next = await tester.startGesture(scene.screen(position));
    expect((scene.runtime[scene.node] as GForceVertexAttr).fx, isNotNull);
    await scene.close(tester);
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await next.cancel();
  });
}

GraphForceLayout<int, int> _forceLayout() => GraphForceLayout<int, int>(
  [LinkForce<int, int>()],
  maxIterations: 1,
  fpsRatio: 0,
  alphaDecay: 0.2,
);

Future<_Scene> _showGraph(
  WidgetTester tester,
  GraphLayout<int, int, LayoutAttr, LayoutAttr> layout, {
  bool pinOnEnd = false,
}) async {
  final graph = Graph<int, int>(
    vertices: [
      Vertex(id: 'a'),
      Vertex(id: 'b'),
    ],
  )..addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
  final provider = ConstGraphDataProvider(graph);
  final follow = GNodeFollowPointerInteraction<int, int>(
    nodeId: 'a',
    markId: 'graph',
    pinOnEnd: pinOnEnd,
  );
  final mark = GraphMark<int, int>(
    id: 'graph',
    layout: layout,
    dataProvider: provider,
    encoders: [
      Encoder.of(dim: Dim.style, fieldName: 'style', accessor: (_, _) => PaintStyle.empty),
    ],
  );
  final option = ChartOption(marks: [mark], interactions: [follow], toolTip: null);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
    ),
  );
  await tester.pumpAndSettle();
  final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
  return _Scene(
    provider,
    follow,
    mark,
    view,
    tester.renderObject<fw.RenderBox>(find.byType(Chart)),
  );
}

class _Scene {
  final ConstGraphDataProvider<int, int> provider;
  final GNodeFollowPointerInteraction<int, int> follow;
  final GraphMark<int, int> mark;
  final GraphView<int, int> view;
  final fw.RenderBox box;

  _Scene(this.provider, this.follow, this.mark, this.view, this.box);

  Context get context => view.context;
  GraphLayout<int, int, LayoutAttr, LayoutAttr> get layout => view.graphLayout;
  GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr> get runtime => view.renderData!;
  Vertex<int> get node => provider.graph.vertexOf('a');
  Offset get position => layout.nodeDragPosition(runtime, node)!;
  Offset screen(Offset position) => box.localToGlobal(position);

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    await tester.pump();
    follow.dispose();
    provider.dispose();
    layout.dispose();
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  }
}
