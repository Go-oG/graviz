import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'support/linked_layout.dart';

void main() {
  testWidgets('静态拖拽复用图形和索引，仅同步相邻边且同帧请求合并', (tester) async {
    final scene = await _showGraph(tester, LinkedCircularLayout());
    final element = scene.runtime.element(scene.node)!;
    final other = scene.runtime.element(scene.runtime.vertexList.last)!;
    final shape = element.shape;
    final otherShape = other.shape;
    final otherVersion = otherShape.geometryVersion;
    final edgeShape = scene.runtime.edgeElementList.single.shape;
    final store = scene.view.elementStore;
    final position = scene.position + const Offset(20, 10);
    scene.layout.dragNode(scene.view, scene.runtime, scene.node, position);
    final first = scene.view.refreshNodePositions(node: scene.node);
    final second = scene.view.refreshNodePositions(node: scene.node);
    expect(identical(first, second), true);
    await tester.pump();
    await first;
    expect(scene.view.elementStore, same(store));
    expect(element.shape, same(shape));
    expect(other.shape, same(otherShape));
    expect(otherShape.geometryVersion, otherVersion);
    expect(scene.runtime.edgeElementList.single.shape, same(edgeShape));
    expect(element.boundary.boxCenter, position);
    expect(scene.view.hitTestElements(position), contains(element));
    await scene.close(tester);
  });

  testWidgets('冷却后的力布局可拖拽，保持按下偏移并同步节点、标签和连线', (tester) async {
    final scene = await _showGraph(tester, _forceLayout(), labels: true);
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final initial = scene.position;
    final pointer = await tester.startGesture(scene.screen(initial + const Offset(3, 2)));
    expect(attr.fx, attr.x);
    expect(attr.fy, attr.y);
    expect(scene.context.controller.mouseCursorObs.value, fw.SystemMouseCursors.grabbing);

    await pointer.moveBy(const Offset(50, 25));
    await tester.pump();
    expect(scene.position, initial + const Offset(50, 25));
    expect(scene.runtime.element(scene.node)!.boundary.boxCenter, scene.position);
    expect(scene.runtime.element(scene.node)!.labels, isNotEmpty);
    final edge = scene.runtime.edgeElementList.single.shape as LineShape;
    expect(edge.start, scene.position);

    final other = scene.runtime.vertexList.last;
    final before = scene.layout.nodeDragPosition(scene.runtime, other)!;
    await tester.pump(const Duration(milliseconds: 50));
    expect(scene.layout.nodeDragPosition(scene.runtime, other), isNot(before));
    expect(scene.position, initial + const Offset(50, 25));

    await pointer.up();
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    expect(scene.context.controller.mouseCursorObs.value, fw.MouseCursor.defer);
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    await scene.close(tester);
  });

  testWidgets('缩放和平移后仍按内容坐标拖动，并捕获视图外的取消事件', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final coord = scene.context.viewManager.coordViewOfMark(scene.mark)!;
    coord.worldCamera!.scrollTo(const Offset(80, 60));
    coord.worldCamera!.zoomAtView(2, fw.Offset.zero);
    await tester.pump();
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final initial = scene.position;
    final pointer = await tester.startGesture(scene.screen(initial));
    await pointer.moveBy(const Offset(40, 20));
    await tester.pump();
    expect(scene.position, initial + const Offset(20, 10));

    final outside = scene.view.globalOffset - const Offset(30, 30);
    await pointer.moveTo(tester.renderObject<fw.RenderBox>(find.byType(Chart)).localToGlobal(outside));
    await tester.pump();
    expect(scene.position, scene.view.globalToLocal(outside, includeScroll: true));
    await pointer.cancel();
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await tester.pumpAndSettle();
    await scene.close(tester);
  });

  testWidgets('释放恢复原有固定坐标，其他指针不能移动或释放当前节点', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    attr.fx = attr.x;
    final originalFixedX = attr.fx;
    final initial = scene.position;
    final pointer = await tester.startGesture(scene.screen(initial), pointer: 1);
    scene.drag.onScrollUpdate(
      scene.context,
      GestureEvent(
        type: GestureType.scrollMove,
        rawEvent: PointerMoveEvent(pointer: 2, position: initial + const Offset(20, 10)),
      ),
    );
    scene.drag.onScrollEnd(
      scene.context,
      GestureEvent(type: GestureType.scrollEnd, rawEvent: const PointerUpEvent(pointer: 2)),
    );
    expect(scene.position, initial);
    expect(attr.fy, isNotNull);
    await pointer.moveBy(const Offset(30, 15));
    await tester.pump();
    await pointer.up();
    expect(attr.fx, originalFixedX);
    expect(attr.fy, isNull);
    await tester.pumpAndSettle();
    expect(attr.x, originalFixedX);
    await scene.close(tester);
  });

  testWidgets('只命中指定图节点，忽略边、空白、非主按钮和禁用状态', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final wrongMark = GNodeDragInteraction<int, int>(markId: 'other');
    expect(
      wrongMark.hitTest(scene.context, scene.view.localToGlobal(scene.position, includeScroll: true)),
      false,
    );
    wrongMark.dispose();
    final edge = scene.runtime.edgeElementList.single.shape as LineShape;
    expect(
      scene.drag.hitTest(
        scene.context,
        scene.view.localToGlobal((edge.start + edge.end) / 2, includeScroll: true),
      ),
      false,
    );
    expect(scene.drag.hitTest(scene.context, scene.view.globalOffset + const Offset(5, 5)), false);

    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final pointer = await tester.startGesture(
      scene.screen(scene.position),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    expect(attr.fx, isNull);
    await pointer.up();
    scene.drag.enable = false;
    expect(
      scene.drag.hitTest(scene.context, scene.view.localToGlobal(scene.position, includeScroll: true)),
      false,
    );
    await scene.close(tester);
  });

  for (final (name, layout) in <(String, GraphLayout<int, int, LayoutAttr, LayoutAttr>)>[
    ('显式连线的静态布局', LinkedCircularLayout()),
    ('力导向布局', GraphForceDirectedLayout<int, int>(maxIterations: 1, fpsRatio: 0)),
    ('ForceAtlas2', ForceAtlas2Layout<int, int>(maxIterations: 1, fpsRatio: 0)),
  ]) {
    testWidgets('$name 暂停布局后保留拖拽坐标及布局连线定义', (tester) async {
      final scene = await _showGraph(tester, layout);
      final initial = scene.position;
      final pointer = await tester.startGesture(scene.screen(initial));
      await pointer.moveBy(const Offset(-40, 20));
      await tester.pump();
      expect((scene.position - initial - const Offset(-40, 20)).distance, lessThan(1e-6));
      final edge = scene.runtime.edgeElementList.single.shape;
      if (layout is LinkedCircularLayout) {
        expect((edge as LineShape).start, scene.position);
      } else if (edge is LineShape) {
        expect(edge.start, edge.end);
      } else {
        expect(edge, isA<EmptyShape>());
      }
      await pointer.up();
      await tester.pumpAndSettle();
      expect((scene.position - initial - const Offset(-40, 20)).distance, lessThan(1e-6));
      await scene.close(tester);
    });
  }

  testWidgets('拖拽中卸载图表会恢复固定状态并清理动画', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final pointer = await tester.startGesture(scene.screen(scene.position));
    await pointer.moveBy(const Offset(30, 15));
    await tester.pump();
    await scene.close(tester);
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    await pointer.cancel();
    scene.drag.dispose();
  });

  testWidgets('初始迭代尚未结束时拖拽不会被旧模拟的清理中断', (tester) async {
    final scene = await _showGraph(
      tester,
      GraphForceLayout<int, int>([LinkForce<int, int>()], maxFrameBudget: Duration.zero, alphaDecay: 0.2),
      settle: false,
    );
    final initial = scene.position;
    final pointer = await tester.startGesture(scene.screen(initial));
    await pointer.moveBy(const Offset(40, 20));
    await tester.pump(const Duration(milliseconds: 50));
    expect(scene.position, initial + const Offset(40, 20));
    final other = scene.runtime.vertexList.last;
    final before = scene.layout.nodeDragPosition(scene.runtime, other);
    await tester.pump(const Duration(milliseconds: 50));
    expect(scene.layout.nodeDragPosition(scene.runtime, other), isNot(before));
    await pointer.up();
    await tester.pumpAndSettle();
    await scene.close(tester);
  });

  testWidgets('拖拽中重建布局会释放旧节点且不会移动新运行时', (tester) async {
    final scene = await _showGraph(tester, _forceLayout());
    final attr = scene.runtime[scene.node] as GForceVertexAttr;
    final oldRuntime = scene.runtime;
    final pointer = await tester.startGesture(scene.screen(scene.position));
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(scene.runtime, isNot(same(oldRuntime)));
    final position = scene.position;
    await pointer.moveBy(const Offset(30, 15));
    await tester.pump();
    expect(scene.position, position);
    expect(attr.fx, isNull);
    expect(attr.fy, isNull);
    expect(scene.context.controller.mouseCursorObs.value, fw.MouseCursor.defer);
    await pointer.up();
    await scene.close(tester);
  });
}

GraphForceLayout<int, int> _forceLayout() =>
    GraphForceLayout<int, int>([LinkForce<int, int>()], maxIterations: 1, fpsRatio: 0, alphaDecay: 0.2);

Future<_Scene> _showGraph(
  WidgetTester tester,
  GraphLayout<int, int, LayoutAttr, LayoutAttr> layout, {
  bool labels = false,
  bool settle = true,
}) async {
  final graph = Graph<int, int>(
    vertices: [
      Vertex(id: 'a'),
      Vertex(id: 'b'),
    ],
  );
  graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
  final provider = ConstGraphDataProvider(graph);
  final drag = GNodeDragInteraction<int, int>(markId: 'graph');
  final mark = GraphMark<int, int>(
    id: 'graph',
    layout: layout,
    dataProvider: provider,
    label: labels ? DataLabel(text: (_) => LabelData([LabelItem('节点')])) : null,
  );
  final option = ChartOption(marks: [mark], interactions: [drag]);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
  return _Scene(provider, drag, mark, view, tester.renderObject<fw.RenderBox>(find.byType(Chart)));
}

class _Scene {
  final ConstGraphDataProvider<int, int> provider;
  final GNodeDragInteraction<int, int> drag;
  final GraphMark<int, int> mark;
  final GraphView<int, int> view;
  final fw.RenderBox box;

  _Scene(this.provider, this.drag, this.mark, this.view, this.box);

  Context get context => view.context;
  GraphLayout<int, int, LayoutAttr, LayoutAttr> get layout => view.graphLayout;
  GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr> get runtime => view.renderData!;
  Vertex<int> get node => provider.graph.vertexOf('a');
  Offset get position => layout.nodeDragPosition(runtime, node)!;
  Offset screen(Offset position) => box.localToGlobal(view.localToGlobal(position, includeScroll: true));

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    await tester.pump();
    drag.dispose();
    provider.dispose();
    layout.dispose();
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);
  }
}
