import 'dart:convert';
import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';
import 'package:graviz_graph/src/layout/sankey/sankey_refinement.dart';

void main() {
  group('Review Fix #1: Sankey refinement overlap cache budget fallback', () {
    test('falls back to fullScore when overlapping edge pairs exceed budget', () {
      // 26 x 25 = 650 edges across the same column pair -> 210,925 pairs > defaultMaxOverlapPairBudget (200,000)
      final vertices = <Vertex<int>>[
        for (var i = 0; i < 26; i++) Vertex<int>(id: 'l$i', data: i),
        for (var j = 0; j < 25; j++) Vertex<int>(id: 'r$j', data: j),
      ];
      final graph = Graph<int, int>(vertices: vertices, directed: true, allowMultiEdge: false);
      var eid = 0;
      for (var i = 0; i < 26; i++) {
        for (var j = 0; j < 25; j++) {
          graph.addEdge(id: 'e${eid++}', fromVid: 'l$i', toVid: 'r$j', weight: (1 + (eid % 5)).toDouble());
        }
      }

      for (final sorter in <SankeySorter<int, int>>[
        const SankeyBarycenterSorter<int, int>(refinementPasses: 1),
        const SankeyAnnealingSorter<int, int>(solver: SASolver(iterations: 3), seed: 1),
      ]) {
        final layout = SankeyLayout<int, int>(nodeSort: sorter);
        final runtime = _buildSankeyRuntime(graph, layout);
        layout.onLayout(_TestGraphView(runtime), runtime, _noopCallback);
        for (final v in runtime.vertexList) {
          final attr = runtime[v];
          expect(attr.x0.isFinite && attr.y0.isFinite, true);
          expect(attr.x1.isFinite && attr.y1.isFinite, true);
        }
      }
    });

    test('fallback fullScore produces identical refinement result to incremental cache', () {
      final vertices = <Vertex<int>>[
        for (var i = 0; i < 6; i++) ...[
          Vertex<int>(id: 'a$i', data: i),
          Vertex<int>(id: 'b$i', data: i),
          Vertex<int>(id: 'c$i', data: i),
        ],
      ];
      final graph = Graph<int, int>(vertices: vertices, directed: true, allowMultiEdge: false);
      var eid = 0;
      for (var i = 0; i < 6; i++) {
        for (var k = 0; k < 3; k++) {
          final j = (i * 2 + k) % 6;
          graph.addEdge(id: 'ab${eid++}', fromVid: 'a$i', toVid: 'b$j', weight: (1 + k).toDouble());
          graph.addEdge(id: 'bc${eid++}', fromVid: 'b$i', toVid: 'c$j', weight: (1 + k).toDouble());
        }
      }

      final layout = SankeyLayout<int, int>(nodeSort: const SankeyBarycenterSorter<int, int>(refinementPasses: 0));
      final runtime = _buildSankeyRuntime(graph, layout);
      layout.onLayout(_TestGraphView(runtime), runtime, _noopCallback);

      final columns = <List<Vertex<int>>>[
        [for (var i = 0; i < 6; i++) graph.vertexOf('a$i')],
        [for (var i = 0; i < 6; i++) graph.vertexOf('b$i')],
        [for (var i = 0; i < 6; i++) graph.vertexOf('c$i')],
      ];
      final cached = SankeyRefinement<int, int>(layout, runtime, columns, maxOverlapPairBudget: 100000);
      final fallback = SankeyRefinement<int, int>(layout, runtime, columns, maxOverlapPairBudget: 1);
      expect(fallback.baselineScore, closeTo(cached.baselineScore, 1e-9));

      final swapped = <List<Vertex<int>>>[
        [columns[0][1], columns[0][0], ...columns[0].sublist(2)],
        [...columns[1].reversed],
        [columns[2][0], columns[2][5], ...columns[2].sublist(2, 5), columns[2][1]],
      ];
      expect(fallback.evaluate(swapped), closeTo(cached.evaluate(swapped), 1e-9));
    });
  });

  group('Review Fix #2: Custom nodeDragPosition respected by edge fast paths', () {
    testWidgets('EdgeLineAttr calls overridden nodeDragPosition for offset and null endpoints', (tester) async {
      final graph = Graph<int, int>(
        vertices: [Vertex(id: 'a'), Vertex(id: 'b'), Vertex(id: 'c')],
      );
      graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
      graph.addEdge(id: 'bc', fromVid: 'b', toVid: 'c');

      final layout = _CustomOffsetRectLayout();
      final provider = ConstGraphDataProvider(graph);
      final mark = GraphMark<int, int>(id: 'custom_rect', layout: layout, dataProvider: provider);
      final option = ChartOption(marks: [mark], coord: [CustomCoord()], animation: AnimationSpec.none);

      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.SizedBox(width: 400, height: 300, child: Chart(option)),
        ),
      );
      await tester.pumpAndSettle();

      final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
      final runtime = view.renderData!;
      final edgeAB = runtime.edgeMap[graph.edgeOf('ab')]!;
      final edgeBC = runtime.edgeMap[graph.edgeOf('bc')]!;

      // Initial toShape respects custom offset (+12, -8) and null-hiding for 'c'
      expect(edgeAB.shape, isA<LineShape>());
      final lineAB = edgeAB.shape as LineShape;
      expect(lineAB.start, const Offset(72, 92));
      expect(lineAB.end, const Offset(192, 92));
      expect(edgeBC.shape, isA<EmptyShape>());

      // Subsequent updateShapePosition also respects custom offset
      final nodeA = graph.vertexOf('a');
      view.graphLayout.dragNode(view, runtime, nodeA, const Offset(90, 140));
      final future = view.refreshNodePositions(node: nodeA);
      await tester.pump();
      await future;
      final expectedStart = view.graphLayout.nodeDragPosition(runtime, nodeA)!;
      expect((edgeAB.shape as LineShape).start, expectedStart);

      await tester.pumpWidget(const fw.SizedBox.shrink());
      await tester.pump();
      provider.dispose();
      layout.dispose();
    });

    testWidgets('GForceEdgeAttr calls overridden nodeDragPosition on custom GraphForceLayout subclass', (tester) async {
      final graph = Graph<int, int>(
        vertices: [Vertex(id: 'a'), Vertex(id: 'b'), Vertex(id: 'c')],
      );
      graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
      graph.addEdge(id: 'bc', fromVid: 'b', toVid: 'c');

      final layout = _CustomOffsetForceLayout();
      final provider = ConstGraphDataProvider(graph);
      final mark = GraphMark<int, int>(id: 'custom_force', layout: layout, dataProvider: provider);
      final option = ChartOption(marks: [mark], coord: [CustomCoord()], animation: AnimationSpec.none);

      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.SizedBox(width: 400, height: 300, child: Chart(option)),
        ),
      );
      await tester.pumpAndSettle();

      final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
      final runtime = view.renderData!;
      final nodeA = graph.vertexOf('a');
      final nodeB = graph.vertexOf('b');
      final edgeAB = runtime.edgeMap[graph.edgeOf('ab')]!;
      final edgeBC = runtime.edgeMap[graph.edgeOf('bc')]!;

      expect(edgeAB.shape, isA<LineShape>());
      final lineAB = edgeAB.shape as LineShape;
      expect(lineAB.start, view.graphLayout.nodeDragPosition(runtime, nodeA));
      expect(lineAB.end, view.graphLayout.nodeDragPosition(runtime, nodeB));
      expect(edgeBC.shape, isA<EmptyShape>());

      // Update position and confirm GForceEdgeAttr.updateShapePosition keeps custom offset
      view.graphLayout.dragNode(view, runtime, nodeA, const Offset(110, 120));
      final future = view.refreshNodePositions(node: nodeA);
      await tester.pump();
      await future;
      expect((edgeAB.shape as LineShape).start, view.graphLayout.nodeDragPosition(runtime, nodeA));

      await tester.pumpWidget(const fw.SizedBox.shrink());
      await tester.pump();
      provider.dispose();
      layout.dispose();
    });
  });

  group('Review Fix #3: Equal-count edge replacement invalidates highlight cache', () {
    testWidgets('GNeighborsHighlightInteraction recomputes neighbors after equal-count edge swap', (tester) async {
      final graph = Graph<int, int>(
        vertices: [Vertex(id: 'a'), Vertex(id: 'b'), Vertex(id: 'c'), Vertex(id: 'd')],
      );
      graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
      graph.addEdge(id: 'cd', fromVid: 'c', toVid: 'd');

      final selection = GSelectionModel(graph);
      final neighbors = GNeighborsHighlightInteraction<int, int>(selection: selection, hops: 1);
      final provider = ConstGraphDataProvider(graph);
      final layout = GCircularLayout<int, int>(radius: const Num.percent(0.25), topologySort: false);
      final mark = GraphMark<int, int>(id: 'g', layout: layout, dataProvider: provider);
      final option = ChartOption(
        marks: [mark],
        coord: [CustomCoord()],
        animation: AnimationSpec.none,
        interactions: [neighbors],
      );

      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.Center(child: fw.SizedBox(width: 400, height: 300, child: Chart(option))),
        ),
      );
      await tester.pumpAndSettle();

      final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
      final nodeA = graph.vertexOf('a');
      neighbors.highlightNode(nodeA);
      expect(selection.selectedNodes.map((v) => v.id).toSet(), {'a', 'b'});
      expect(selection.selectedEdges.map((e) => e.id).toSet(), {'ab'});

      // Equal-count edge replacement: remove a->b, add a->c (4 vertices, 2 edges unchanged)
      graph.removeEdge('ab');
      graph.addEdge(id: 'ac', fromVid: 'a', toVid: 'c');
      view.requestLayout(LayoutReason.other);
      await tester.pumpAndSettle();

      expect(selection.selectedNodes.map((v) => v.id).toSet(), {'a', 'c'});
      expect(selection.selectedEdges.map((e) => e.id).toSet(), {'ac'});
      final runtime = view.renderData!;
      expect(runtime.element(graph.vertexOf('c'))!.containsState(NodeState.active), true);
      expect(runtime.element(graph.vertexOf('b'))!.containsState(NodeState.inactive), true);

      // Equal-count edge replacement WITHOUT runtime rebuild, followed by hover on 'a'
      graph.removeEdge('ac');
      graph.addEdge(id: 'ad', fromVid: 'a', toVid: 'd');
      final box = tester.renderObject<fw.RenderBox>(find.byType(Chart));
      final screenA = box.localToGlobal(
        view.localToGlobal(view.graphLayout.nodeDragPosition(runtime, nodeA)!, includeScroll: true),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(screenA);
      await tester.pump();

      expect(selection.selectedNodes.map((v) => v.id).toSet(), {'a', 'd'});
      expect(selection.selectedEdges.map((e) => e.id).toSet(), {'ad'});
      await mouse.removePointer();

      await tester.pumpWidget(const fw.SizedBox.shrink());
      await tester.pump();
      neighbors.dispose();
      provider.dispose();
      layout.dispose();
    });

    testWidgets('GPathHighlightInteraction recomputes path after equal-count edge swap', (tester) async {
      final graph = Graph<int, int>(
        vertices: [Vertex(id: 'a'), Vertex(id: 'b'), Vertex(id: 'c'), Vertex(id: 'd')],
      );
      graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
      graph.addEdge(id: 'bd', fromVid: 'b', toVid: 'd');
      graph.addEdge(id: 'ac', fromVid: 'a', toVid: 'c');

      final selection = GSelectionModel(graph);
      final pathHighlight = GPathHighlightInteraction<int, int>(selection: selection);
      final provider = ConstGraphDataProvider(graph);
      final layout = GCircularLayout<int, int>(topologySort: false);
      final mark = GraphMark<int, int>(id: 'gpath', layout: layout, dataProvider: provider);
      final option = ChartOption(
        marks: [mark],
        coord: [CustomCoord()],
        animation: AnimationSpec.none,
        interactions: [pathHighlight],
      );

      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.SizedBox(width: 400, height: 300, child: Chart(option)),
        ),
      );
      await tester.pumpAndSettle();

      final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
      pathHighlight.showPath(graph.vertexOf('a'), graph.vertexOf('d'));
      expect(selection.selectedEdges.map((e) => e.id).toSet(), {'ab', 'bd'});

      // Equal-count edge replacement: replace b->d with c->d (4 vertices, 3 edges)
      graph.removeEdge('bd');
      graph.addEdge(id: 'cd', fromVid: 'c', toVid: 'd');
      view.requestLayout(LayoutReason.other);
      await tester.pumpAndSettle();

      expect(selection.selectedNodes.map((v) => v.id).toSet(), {'a', 'c', 'd'});
      expect(selection.selectedEdges.map((e) => e.id).toSet(), {'ac', 'cd'});

      await tester.pumpWidget(const fw.SizedBox.shrink());
      await tester.pump();
      pathHighlight.dispose();
      provider.dispose();
      layout.dispose();
    });
  });

  group('Review Fix #4: JsonGraphDataProvider honors IsolateManager', () {
    final sampleJson = jsonEncode({
      'nodes': [
        for (var i = 0; i < 12; i++) {'id': 'n$i', 'v': i},
      ],
      'links': [
        for (var i = 0; i < 15; i++) {'id': 'e$i', 'source': 'n${i % 12}', 'target': 'n${(i + 1) % 12}'},
      ],
    });

    test('uses caller-provided IsolateManager when payload reaches isolateThreshold', () async {
      final manager = IsolateManager(workerCount: 1, debugName: 'test-graph-json');
      addTearDown(manager.dispose);

      expect(manager.isStarted, false);
      final provider = jsonGraphData(sampleJson, isolateThreshold: 1, isolateManager: manager);
      addTearDown(provider.dispose);

      await provider.init();
      expect(manager.isStarted, true);
      expect(manager.activeWorkerCount, 1);
      expect(provider.graph.vertexCount, 12);
      expect(provider.graph.edgeCount, 15);
    });

    test('parses synchronously without starting IsolateManager when isolateThreshold < 0', () async {
      final manager = IsolateManager(workerCount: 1, debugName: 'test-graph-sync');
      addTearDown(manager.dispose);

      final provider = jsonGraphData(sampleJson, isolateThreshold: -1, isolateManager: manager);
      addTearDown(provider.dispose);

      await provider.init();
      expect(manager.isStarted, false);
      expect(provider.graph.vertexCount, 12);
      expect(provider.graph.edgeCount, 15);
    });

    test('propagates disposed IsolateManager StateError instead of bypassing via compute', () async {
      final manager = IsolateManager(workerCount: 1, debugName: 'test-graph-disposed');
      manager.dispose();

      final provider = jsonGraphData(sampleJson, isolateThreshold: 1, isolateManager: manager);
      addTearDown(provider.dispose);

      await expectLater(provider.init(), throwsA(isA<StateError>()));
    });
  });
}

class _CustomOffsetRectLayout extends RectStaticGraphLayout<int, int> {
  static const Offset _delta = Offset(12, -8);

  @override
  void onLayout(
    CoreMarkView view,
    GraphLayoutRuntime<int, int, Rect2LayoutAttr, LineLayoutAttr> runtime,
    LayoutCallback callback,
  ) {
    final positions = {
      'a': const Offset(60, 100),
      'b': const Offset(180, 100),
      'c': const Offset(300, 100),
    };
    for (final v in runtime.vertexList) {
      final pos = positions[v.id]!;
      runtime[v]
        ..x = pos.dx
        ..y = pos.dy;
    }
  }

  @override
  Offset? nodeDragPosition(
    GraphLayoutRuntime<int, int, Rect2LayoutAttr, LineLayoutAttr> runtime,
    Vertex<int> node,
  ) {
    if (node.id == 'c') return null;
    final base = super.nodeDragPosition(runtime, node);
    return base == null ? null : base + _delta;
  }
}

class _CustomOffsetForceLayout extends GraphForceLayout<int, int> {
  static const Offset _delta = Offset(15, 5);

  _CustomOffsetForceLayout() : super([LinkForce<int, int>()], maxIterations: 1, fpsRatio: 0, alphaDecay: 0.5);

  @override
  Offset? nodeDragPosition(
    GraphLayoutRuntime<int, int, GForceVertexAttr, GForceEdgeAttr> runtime,
    Vertex<int> node,
  ) {
    if (node.id == 'c') return null;
    final base = super.nodeDragPosition(runtime, node);
    return base == null ? null : base + _delta;
  }
}

final _noopCallback = LayoutCallback(
  onRepaint: () {},
  onLayoutEnd: () {},
  onRebuildNodesShape: () {},
  onUpdateNodesShapePosition: null,
);

class _TestContext extends Fake implements Context {
  @override
  double get devicePixelRatio => 2.0;
}

class _TestMark extends Fake implements Mark {}

class _TestLeafElement extends Fake implements LeafElement {
  _TestLeafElement(this.vertex);

  final Vertex<int> vertex;

  @override
  LayoutAttr? attr;

  @override
  bool get removed => false;

  @override
  String get id => vertex.id;
}

class _TestGraphView extends Fake implements GraphView<int, int> {
  _TestGraphView(this._runtime);

  final GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr> _runtime;

  @override
  double get width => 800;

  @override
  double get height => 600;

  @override
  Size get size => const Size(800, 600);

  @override
  bool get isDisposed => false;

  @override
  GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr>? get renderData => _runtime;

  @override
  final Context context = _TestContext();
}

SankeyRuntime<int, int> _buildSankeyRuntime(Graph<int, int> graph, SankeyLayout<int, int> layout) {
  final ctx = _TestContext();
  final mark = _TestMark();
  final vertexNodeMap = <Vertex<int>, LeafElement>{
    for (final v in graph.vertexIterator) v: _TestLeafElement(v),
  };
  final runtime = GraphLayoutRuntime<int, int, SankeyVAttr<int, int>, SankeyEAttr<int, int>>(
    context: ctx,
    mark: mark,
    data: graph,
    vertexNodeMap: vertexNodeMap,
    edgeMap: <Edge<int>, MarkElement>{},
    vertexBuilder: (ele, v) => SankeyVAttr<int, int>(v),
    edgeBuilder: layout.buildEdgeAttr,
  );
  for (final e in graph.edgeIterator) {
    runtime.setEdgeAttr(e, layout.buildEdgeAttr(e));
  }
  return runtime;
}
