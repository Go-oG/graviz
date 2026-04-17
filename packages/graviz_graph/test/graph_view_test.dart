import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import 'support/linked_layout.dart';

void main() {
  test('GraphMark.copyWith 保留 drawEdge 配置', () {
    final graph = _twoNodeGraph();
    final provider = ConstGraphDataProvider(graph);
    final layout = LinkedCircularLayout();
    addTearDown(provider.dispose);
    addTearDown(layout.dispose);

    final mark = GraphMark<int, int>(
      id: 'g1',
      layout: layout,
      dataProvider: provider,
      drawEdge: false,
    );
    final copied =
        mark.copyWith(
              id: 'g2',
              coordId: 'c1',
              encoders: const [],
              dataProvider: provider,
            )
            as GraphMark<int, int>;

    expect(copied.drawEdge, false);
  });

  testWidgets('drawEdge 为 false 时位置刷新跳过边几何更新（单节点与全量）', (tester) async {
    final graph = _twoNodeGraph();
    final provider = ConstGraphDataProvider(graph);
    final layout = LinkedCircularLayout();
    final mark = _InstrumentedGraphMark(
      id: 'no_edges',
      layout: layout,
      dataProvider: provider,
      drawEdge: false,
    );

    final view = await _mountGraph(tester, mark);
    final runtime = view.renderData!;
    final nodeA = graph.vertexOf('a');
    final edgeShape = runtime.edgeElementList.single.shape;
    final edgeVersionBefore = edgeShape.geometryVersion;

    view.recordedRefreshes.clear();
    view.graphLayout.dragNode(view, runtime, nodeA, const Offset(110, 120));
    final singleFuture = view.refreshNodePositions(node: nodeA);
    await tester.pump();
    await singleFuture;

    expect(view.recordedRefreshes, hasLength(1));
    expect(view.recordedRefreshes.single.nodes, hasLength(1));
    expect(view.recordedRefreshes.single.edges, isEmpty);
    expect(edgeShape.geometryVersion, edgeVersionBefore);

    view.recordedRefreshes.clear();
    view.graphLayout.dragNode(view, runtime, nodeA, const Offset(130, 140));
    final allFuture = view.refreshNodePositions();
    await tester.pump();
    await allFuture;

    expect(view.recordedRefreshes, hasLength(1));
    expect(view.recordedRefreshes.single.nodes, hasLength(2));
    expect(view.recordedRefreshes.single.edges, isEmpty);
    expect(edgeShape.geometryVersion, edgeVersionBefore);

    await _unmountGraph(tester, provider, layout);
  });

  testWidgets('idle 拖拽与同帧 transientCallbacks 动画刷新合并为单次几何提交', (tester) async {
    final graph = _twoNodeGraph();
    final provider = ConstGraphDataProvider(graph);
    final layout = LinkedCircularLayout();
    final mark = _InstrumentedGraphMark(
      id: 'coalesce',
      layout: layout,
      dataProvider: provider,
    );

    final view = await _mountGraph(tester, mark);
    final runtime = view.renderData!;
    final nodeA = graph.vertexOf('a');
    view.recordedRefreshes.clear();

    // 模拟在 idle 阶段触发单节点拖拽刷新
    view.graphLayout.dragNode(view, runtime, nodeA, const Offset(95, 105));
    view.scheduleRefreshNodePositions(node: nodeA);

    // 模拟同一帧内排在之后的动画 Ticker 触发全量刷新
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      view.scheduleRefreshNodePositions();
    });

    await tester.pump();

    expect(view.recordedRefreshes, hasLength(1));
    expect(view.recordedRefreshes.single.nodes, isNull);
    expect(view.recordedRefreshes.single.edges, isNull);

    await _unmountGraph(tester, provider, layout);
  });

  testWidgets('无固定节点时跳过 applyNodePin，固定后正常应用', (tester) async {
    final graph = _twoNodeGraph();
    final provider = ConstGraphDataProvider(graph);
    final layout = _CountingPinLayout();
    final mark = _InstrumentedGraphMark(
      id: 'pin_fast_path',
      layout: layout,
      dataProvider: provider,
    );

    final view = await _mountGraph(tester, mark);
    final runtime = view.renderData!;
    final nodeA = graph.vertexOf('a');
    expect(layout.applyPinCalls, 0);

    view.graphLayout.dragNode(view, runtime, nodeA, const Offset(120, 130));
    final noPinRefresh = view.refreshNodePositions(node: nodeA);
    await tester.pump();
    await noPinRefresh;
    expect(layout.applyPinCalls, 0);

    expect(view.graphLayout.pinNode(view, runtime, nodeA), true);
    layout.applyPinCalls = 0;

    final pinnedRefresh = view.refreshNodePositions(node: nodeA);
    await tester.pump();
    await pinnedRefresh;
    expect(layout.applyPinCalls, 1);

    await _unmountGraph(tester, provider, layout);
  });

  testWidgets('多节点增量刷新去重关联边，过滤节点不触发刷新与重绘', (tester) async {
    final graph = Graph<int, int>(
      vertices: [Vertex(id: 'a'), Vertex(id: 'b'), Vertex(id: 'c')],
    )
      ..addEdge(id: 'ab', fromVid: 'a', toVid: 'b')
      ..addEdge(id: 'bc', fromVid: 'b', toVid: 'c');
    final provider = ConstGraphDataProvider(graph);
    final layout = GRandomLayout<int, int>();
    final mark = _InstrumentedGraphMark(
      id: 'multi_and_filtered',
      layout: layout,
      dataProvider: provider,
      transforms: [FilterMarkTransform((row) => (row.firstRawDataOf as Vertex<int>).id != 'c')],
    );

    final view = await _mountGraph(tester, mark);
    final runtime = view.renderData!;
    final nodeA = graph.vertexOf('a');
    final nodeB = graph.vertexOf('b');
    final filteredC = graph.vertexOf('c');

    // 过滤节点不在 runtime 中，应直接跳过更新与重绘
    view.recordedRefreshes.clear();
    view.repaintCount = 0;
    final skipped = view.refreshNodePositions(node: filteredC);
    await tester.pump();
    await skipped;
    expect(view.recordedRefreshes, isEmpty);
    expect(view.repaintCount, 0);

    // 同帧移动多个节点（含重复提交），关联边去重
    view.graphLayout.dragNode(view, runtime, nodeA, const Offset(80, 90));
    view.graphLayout.dragNode(view, runtime, nodeB, const Offset(160, 140));
    final first = view.refreshNodePositions(node: nodeA);
    final dup = view.refreshNodePositions(node: nodeA);
    final second = view.refreshNodePositions(node: nodeB);
    expect(identical(first, dup), true);
    expect(identical(first, second), true);
    await tester.pump();
    await first;

    expect(view.recordedRefreshes, hasLength(1));
    expect(view.recordedRefreshes.single.nodes, hasLength(2));
    expect(view.recordedRefreshes.single.edges, hasLength(2));
    expect(view.repaintCount, greaterThan(0));

    await _unmountGraph(tester, provider, layout);
  });

  testWidgets('布局重建在当帧完成高亮同步并取消旧 runtime 的过期刷新', (tester) async {
    final graph = _twoNodeGraph();
    final provider = ConstGraphDataProvider(graph);
    final layout = LinkedCircularLayout();
    final selection = GSelectionModel(graph);
    final neighbors = GNeighborsHighlightInteraction<int, int>(selection: selection, hops: 1);
    final mark = _InstrumentedGraphMark(
      id: 'layout_sync',
      layout: layout,
      dataProvider: provider,
    );

    final view = await _mountGraph(tester, mark, interactions: [neighbors]);
    final nodeA = graph.vertexOf('a');
    neighbors.highlightNode(nodeA);
    expect(view.renderData!.element(nodeA)!.containsState(NodeState.active), true);

    // 单次 pump 内布局重建后即完成高亮同步（不再延迟到 postFrame 导致首帧闪烁）
    final oldRuntime = view.renderData!;
    view.requestLayout(LayoutReason.other);
    await tester.pump();
    expect(view.renderData, isNot(same(oldRuntime)));
    expect(view.renderData!.element(nodeA)!.containsState(NodeState.active), true);

    // 在待刷新尚未执行前收到新 runtime 的 onLayoutData，应取消旧增量刷新并正常完成 Future
    view.recordedRefreshes.clear();
    final staleFuture = view.refreshNodePositions(node: nodeA);
    final replacementRuntime = GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr>(
      context: view.context,
      mark: mark,
      data: graph,
      vertexNodeMap: Map.of(view.renderData!.vertexNodeMap),
      edgeMap: Map.of(view.renderData!.edgeMap),
      vertexBuilder: layout.buildVertexAttr,
      edgeBuilder: layout.buildEdgeAttr,
    );
    view.onLayoutData(replacementRuntime, LayoutReason.other);
    await staleFuture;
    await tester.pump();

    expect(view.recordedRefreshes, isEmpty);

    await _unmountGraph(tester, provider, layout);
    neighbors.dispose();
    selection.dispose();
  });

  testWidgets('dispose 取消待执行刷新并正常完成挂起的 Future', (tester) async {
    final graph = _twoNodeGraph();
    final provider = ConstGraphDataProvider(graph);
    final layout = LinkedCircularLayout();
    final mark = _InstrumentedGraphMark(
      id: 'dispose_pending',
      layout: layout,
      dataProvider: provider,
    );

    final view = await _mountGraph(tester, mark);
    final pending = view.refreshNodePositions(node: graph.vertexOf('a'));

    await tester.pumpWidget(const fw.SizedBox.shrink());
    await pending;
    await tester.pump();

    expect(view.isDisposed, true);
    expect(tester.takeException(), isNull);
    expect(tester.binding.transientCallbackCount, 0);

    provider.dispose();
    layout.dispose();
  });
}

Graph<int, int> _twoNodeGraph() => Graph<int, int>(
      vertices: [Vertex(id: 'a'), Vertex(id: 'b')],
    )..addEdge(id: 'ab', fromVid: 'a', toVid: 'b');

Future<_InstrumentedGraphView> _mountGraph(
  WidgetTester tester,
  _InstrumentedGraphMark mark, {
  List<Interaction> interactions = const [],
}) async {
  final option = ChartOption.custom(
    marks: [mark],
    animation: AnimationSpec.none,
    interactions: interactions,
  );
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(
        child: fw.SizedBox(width: 400, height: 300, child: Chart(option)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return option.context!.viewManager.markViewMap[mark]! as _InstrumentedGraphView;
}

Future<void> _unmountGraph(
  WidgetTester tester,
  ConstGraphDataProvider<int, int> provider,
  GraphLayout<int, int, LayoutAttr, LayoutAttr> layout,
) async {
  await tester.pumpWidget(const fw.SizedBox.shrink());
  await tester.pump();
  provider.dispose();
  layout.dispose();
  expect(tester.takeException(), isNull);
  expect(tester.binding.transientCallbackCount, 0);
}

class _InstrumentedGraphMark extends GraphMark<int, int> {
  _InstrumentedGraphMark({
    required super.layout,
    required super.dataProvider,
    super.id,
    super.drawEdge,
    super.transforms,
  });

  @override
  MarkView asView(Context context) => _InstrumentedGraphView(context, this);
}

class _InstrumentedGraphView extends GraphView<int, int> {
  _InstrumentedGraphView(super.context, super.series);

  final List<({List<MarkElement>? nodes, List<MarkElement>? edges})> recordedRefreshes = [];
  int repaintCount = 0;

  @override
  Future<void> onUpdateShapePosition({List<MarkElement>? nodes, List<MarkElement>? edges}) {
    recordedRefreshes.add((nodes: nodes, edges: edges));
    return super.onUpdateShapePosition(nodes: nodes, edges: edges);
  }

  @override
  void repaint({List<Rect>? dirty}) {
    repaintCount++;
    super.repaint(dirty: dirty);
  }
}

class _CountingPinLayout extends LinkedCircularLayout {
  int applyPinCalls = 0;

  @override
  void applyNodePin(
    GraphView<int, int> view,
    GraphLayoutRuntime<int, int, Rect2LayoutAttr, LineLayoutAttr> runtime,
    Vertex<int> node,
  ) {
    applyPinCalls++;
    super.applyNodePin(view, runtime, node);
  }
}
