import 'dart:async';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'support/linked_layout.dart';

void main() {
  test('选择按标识去重并解析当前图数据，未变化时不通知', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    var notifications = 0;
    selection.addListener(() => notifications++);
    expect(selection.isEmpty, true);
    final node = graph.vertexOf('a');
    final edge = graph.edgeOf('ab');
    expect(
      selection.add(
        nodes: [
          node,
          Vertex(id: 'a'),
        ],
        edges: [edge, _edge('ab')],
      ),
      true,
    );
    expect(selection.selectedNodes.single, same(node));
    expect(selection.selectedEdges.single, same(edge));
    expect(selection.containsNode(Vertex(id: 'a')), true);
    expect(selection.containsEdge(_edge('ab')), true);
    expect(selection.isNotEmpty, true);
    expect(notifications, 1);
    expect(
      selection.add(
        nodes: [Vertex(id: 'a')],
        edges: [_edge('ab')],
      ),
      false,
    );
    expect(selection.replace(nodes: [node], edges: [edge]), false);
    expect(selection.remove(nodes: [graph.vertexOf('b')]), false);
    expect(notifications, 1);
  });

  test('替换、追加、移除和切换统一通知，重复输入只切换一次', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    var notifications = 0;
    selection.addListener(() => notifications++);
    final a = graph.vertexOf('a');
    final b = graph.vertexOf('b');
    final edge = graph.edgeOf('ab');
    selection.replace(nodes: [a], edges: [edge]);
    selection.add(nodes: [b]);
    expect(selection.selectedNodes, {a, b});
    expect(selection.toggle(nodes: [a, a], edges: [edge, edge]), true);
    expect(selection.selectedNodes, {b});
    expect(selection.selectedEdges, isEmpty);
    selection.toggle(nodes: [a], edges: [edge]);
    expect(selection.selectedNodes, {a, b});
    selection.remove(nodes: [b], edges: [edge]);
    expect(selection.selectedNodes, {a});
    expect(selection.selectedEdges, isEmpty);
    selection.replace(edges: [edge]);
    expect(selection.selectedNodes, isEmpty);
    expect(selection.selectedEdges, {edge});
    expect(selection.clear(), true);
    expect(selection.clear(), false);
    expect(notifications, 7);
  });

  test('选择集合是不可变快照，输入无效时不会部分修改状态', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    selection.replace(nodes: [graph.vertexOf('a')], edges: [graph.edgeOf('ab')]);
    final nodes = selection.selectedNodes;
    final edges = selection.selectedEdges;
    expect(() => nodes.clear(), throwsUnsupportedError);
    expect(() => edges.clear(), throwsUnsupportedError);
    var notifications = 0;
    selection.addListener(() => notifications++);
    expect(
      () => selection.replace(nodes: [graph.vertexOf('b')], edges: [_edge('missing')]),
      throwsArgumentError,
    );
    expect(() => selection.add(nodes: [Vertex(id: 'missing')]), throwsArgumentError);
    expect(() => selection.toggle(edges: [_edge('missing')]), throwsArgumentError);
    expect(selection.selectedNodes, nodes);
    expect(selection.selectedEdges, edges);
    expect(notifications, 0);
    selection.clear();
    expect(nodes.single.id, 'a');
    expect(edges.single.id, 'ab');
  });

  test('图数据变化后同步删除选择，并替换相同标识的数据引用', () {
    final graph = _graph();
    final selection = GSelectionModel(graph);
    addTearDown(selection.dispose);
    selection.replace(nodes: graph.vertexIterator, edges: graph.edgeIterator);
    final oldNode = graph.vertexOf('a');
    final oldEdge = graph.edgeOf('ab');
    graph.vertexMap['a'] = Vertex(id: 'a', data: 42);
    graph.removeEdge('ab');
    graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b', value: 42);
    var notifications = 0;
    selection.addListener(() => notifications++);
    expect(selection.synchronize(), true);
    expect(selection.selectedNodes.first, isNot(same(oldNode)));
    expect(selection.selectedNodes.first.data, 42);
    expect(selection.selectedEdges.single, isNot(same(oldEdge)));
    expect(selection.synchronize(), false);
    graph.removeVertex('b');
    expect(selection.synchronize(), true);
    expect(selection.selectedNodes.map((node) => node.id), ['a']);
    expect(selection.selectedEdges, isEmpty);
    expect(notifications, 2);
  });

  testWidgets('公共命中结果区分节点与边并携带坐标、视图和运行时', (tester) async {
    final scene = await _showGraph(tester);
    const hitTester = GraphHitTester<int, int>();
    final runtime = scene.view.renderData!;
    final node = scene.graph.vertexOf('a');
    final position = runtime.element(node)!.boundary.boxCenter;
    final global = scene.view.localToGlobal(position, includeScroll: true);
    final hits = hitTester.hitTestAll(scene.views, global);
    expect(hits.first, isA<GraphNodeHitResult<int, int>>());
    final hit = hits.first as GraphNodeHitResult<int, int>;
    expect(hit.type, GraphHitType.node);
    expect(hit.node, same(node));
    expect(hit.element, same(runtime.element(node)));
    expect(hit.view, same(scene.view));
    expect(hit.runtime, same(runtime));
    expect(hit.globalPosition, global);
    expect(hit.localPosition, position);
    expect(hit.isCurrent, true);
    expect(hits.whereType<GraphEdgeHitResult<int, int>>(), hasLength(1));

    final edge = runtime.edgeElementList.single.shape as LineShape;
    final midpoint = (edge.start + edge.end) / 2;
    final edgeHit =
        hitTester.hitTest(scene.views, scene.view.localToGlobal(midpoint, includeScroll: true))!
            as GraphEdgeHitResult<int, int>;
    expect(edgeHit.type, GraphHitType.edge);
    expect(edgeHit.edge, same(scene.graph.edgeOf('ab')));
    expect(edgeHit.element, same(runtime.edgeElementList.single));
    expect(edgeHit.localPosition, midpoint);
    expect(hitTester.hitTest(scene.views, scene.view.globalOffset + const Offset(5, 5)), isNull);
    expect(hitTester.hitTest(scene.views, scene.view.globalOffset - const Offset(5, 5)), isNull);

    final coord = scene.view.context.viewManager.coordViewOfMark(scene.view.mark)!;
    coord.worldCamera!.scrollTo(const Offset(30, 20));
    coord.worldCamera!.zoomAtView(2, Offset.zero);
    await tester.pump();
    final zoomedGlobal = scene.view.localToGlobal(position, includeScroll: true);
    expect(hitTester.hitTest(scene.views, zoomedGlobal)!.localPosition, position);
    await scene.close(tester);
    expect(hit.isCurrent, false);
    expect(edgeHit.isCurrent, false);
  });

  testWidgets('视图过滤、重叠顺序和自定义边元素共用同一命中接口', (tester) async {
    final scene = await _showGraph(tester, overlay: true);
    final runtime = scene.view.renderData!;
    final nodePosition = runtime.element(scene.graph.vertexOf('a'))!.boundary.boxCenter;
    final global = scene.view.localToGlobal(nodePosition, includeScroll: true);
    final hit = const GraphHitTester<int, int>().hitTest(scene.views, global)!;
    expect(hit.view.mark.id, 'overlay');
    expect(const GraphHitTester<int, int>().hitTest(scene.views.reversed, global)!.view.mark.id, 'overlay');
    const hitTester = GraphHitTester<int, int>(markId: 'graph');
    expect(hitTester.hitTest(scene.views, global)!.view, same(scene.view));
    expect(const GraphHitTester<int, int>(markId: 'missing').hitTest(scene.views, global), isNull);
    expect(const GraphHitTester<String, int>().hitTest(scene.views, global), isNull);

    final edge = scene.graph.edgeOf('ab');
    final oldElement = runtime.edgeMap[edge]!;
    final shape = oldElement.shape as LineShape;
    final oldHit = hitTester.hitTest(
      scene.views,
      scene.view.localToGlobal((shape.start + shape.end) / 2, includeScroll: true),
    )!;
    final custom = _CustomEdgeElement(scene.view.context, scene.view.mark)
      ..shape = LineShape(shape.start, shape.end)
      ..drawOrder = 999;
    final midpoint = (shape.start + shape.end) / 2;
    runtime.edgeMap[edge] = custom;
    scene.view.setNodeSet([...runtime.vertexElementList, custom]);
    oldElement.dispose();
    expect(oldHit.isCurrent, false);
    final customHit =
        hitTester.hitTest(scene.views, scene.view.localToGlobal(midpoint, includeScroll: true))!
            as GraphEdgeHitResult<int, int>;
    expect(customHit.element, same(custom));
    expect(customHit.edge, same(edge));
    expect(hitTester.hitTest(scene.views, global), isA<GraphNodeHitResult<int, int>>());
    custom.removed = true;
    expect(customHit.isCurrent, false);
    expect(hitTester.hitTest(scene.views, scene.view.localToGlobal(midpoint, includeScroll: true)), isNull);
    await scene.close(tester);
  });

  testWidgets('选择可消费命中，跨布局保留状态并忽略过期和其他图的命中', (tester) async {
    final scene = await _showGraph(tester);
    final selection = GSelectionModel(scene.graph);
    final foreignSelection = GSelectionModel(_graph());
    addTearDown(selection.dispose);
    addTearDown(foreignSelection.dispose);
    var notifications = 0;
    selection.addListener(() => notifications++);
    const hitTester = GraphHitTester<int, int>();
    final position = scene.view.renderData!.element(scene.graph.vertexOf('a'))!.boundary.boxCenter;
    final global = scene.view.localToGlobal(position, includeScroll: true);
    final hit = hitTester.hitTest(scene.views, global)!;
    expect(foreignSelection.selectHit(hit), false);
    expect(selection.selectHit(hit), true);
    expect(selection.selectHit(hit), false);
    scene.view.requestLayout(LayoutReason.other);
    await tester.pumpAndSettle();
    expect(hit.isCurrent, false);
    expect(selection.selectHit(hit), false);
    expect(selection.selectedNodes.single, same(scene.graph.vertexOf('a')));
    final line = scene.view.renderData!.edgeElementList.single.shape as LineShape;
    final edgeHit = hitTester.hitTest(
      scene.views,
      scene.view.localToGlobal((line.start + line.end) / 2, includeScroll: true),
    )!;
    expect(selection.selectHit(edgeHit, additive: true), true);
    expect(selection.selectedNodes, hasLength(1));
    expect(selection.selectedEdges, hasLength(1));
    expect(notifications, 2);
    scene.graph.removeEdge('ab');
    expect(edgeHit.isCurrent, false);
    expect(selection.selectHit(edgeHit), false);
    expect(selection.synchronize(), true);
    expect(selection.selectedEdges, isEmpty);
    await scene.close(tester);
  });
}

Graph<int, int> _graph() => Graph<int, int>(
  vertices: [
    Vertex(id: 'a'),
    Vertex(id: 'b'),
  ],
)..addEdge(id: 'ab', fromVid: 'a', toVid: 'b');

Edge<int> _edge(String id) => Edge(id: id, from: 'a', to: 'b', directed: false);

Future<_Scene> _showGraph(WidgetTester tester, {bool overlay = false}) async {
  GraphMark<int, int> mark(String id) =>
      GraphMark(id: id, layout: _TestLayout(), dataProvider: ConstGraphDataProvider(_graph()));
  final option = ChartOption(
    coord: [CustomCoord()],
    marks: [mark('graph'), if (overlay) mark('overlay')],
    interactions: const [],
  );
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
    ),
  );
  await tester.pumpAndSettle();
  return _Scene(option, [
    for (final mark in option.marks) option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>,
  ]);
}

class _Scene {
  final ChartOption option;
  final List<GraphView<int, int>> views;

  _Scene(this.option, this.views);

  GraphView<int, int> get view => views.first;
  Graph<int, int> get graph => view.renderData!.data;

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const fw.SizedBox.shrink());
    for (final mark in option.marks.cast<GraphMark<int, int>>()) {
      mark.dataProvider.dispose();
      mark.transformLayout.dispose();
    }
    expect(tester.takeException(), isNull);
  }
}

class _TestLayout extends RectStaticGraphLayout<int, int> {
  @override
  LineLayoutAttr buildEdgeAttr(Edge<int> edge) => LinkedLineAttr(edge);

  @override
  void onLayout(CoreMarkView view, GRectRuntime<int, int> runtime, LayoutCallback refresher) {
    for (var index = 0; index < runtime.vertexList.length; index++) {
      runtime[runtime.vertexList[index]]
        ..x = 80 + index * 160
        ..y = 80;
    }
  }
}

class _CustomEdgeElement extends MarkElement {
  @override
  final Mark mark;

  _CustomEdgeElement(super.context, this.mark);

  @override
  String get id => 'render-ab';

  @override
  FutureOr<PaintStyle> onSyncStyle() => const PaintStyle.stroke();

  @override
  TooltipItem? buildTooltipItem(MarkView view, Tooltip tooltip) => null;
}
