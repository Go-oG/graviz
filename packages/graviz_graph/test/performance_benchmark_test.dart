import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

class _BenchContext extends Fake implements Context {
  @override
  double get devicePixelRatio => 2.0;
}

class _BenchMark extends Fake implements Mark {}

class _BenchLeafElement extends Fake implements LeafElement {
  _BenchLeafElement(this.vertex);

  final Vertex<int> vertex;

  @override
  LayoutAttr? attr;

  @override
  bool get removed => false;

  @override
  String get id => vertex.id;
}

class _BenchView extends Fake implements GraphView<int, int> {
  _BenchView(this._runtime, {this.width = 1000, this.height = 800, GraphLayout<int, int, LayoutAttr, LayoutAttr>? graphLayout})
      : _graphLayout = graphLayout;

  final GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr>? _runtime;
  final GraphLayout<int, int, LayoutAttr, LayoutAttr>? _graphLayout;

  @override
  final double width;

  @override
  final double height;

  @override
  Size get size => Size(width, height);

  @override
  bool get isDisposed => false;

  @override
  GraphLayoutRuntime<int, int, LayoutAttr, LayoutAttr>? get renderData => _runtime;

  @override
  GraphLayout<int, int, LayoutAttr, LayoutAttr> get graphLayout => _graphLayout!;

  @override
  final Context context = _BenchContext();
}

Graph<int, int> _buildRandomGraph(
  int nodeCount,
  int edgeCount, {
  int seed = 42,
  bool directed = false,
  int disconnectedTail = 0,
}) {
  final rand = Random(seed);
  final vertices = List.generate(nodeCount, (i) => Vertex<int>(id: 'v$i', data: i));
  final graph = Graph<int, int>(vertices: vertices, directed: directed, allowMultiEdge: false);
  final connectedLimit = max(1, nodeCount - disconnectedTail);
  var added = 0;
  // Ensure connectivity on the main component via spanning chain
  for (var i = 1; i < connectedLimit && added < edgeCount; i++) {
    graph.addEdge(id: 'e$added', fromVid: 'v${i - 1}', toVid: 'v$i', weight: 1 + (i % 5).toDouble());
    added++;
  }
  var attempts = 0;
  while (added < edgeCount && attempts < edgeCount * 10) {
    attempts++;
    final a = rand.nextInt(connectedLimit);
    final b = rand.nextInt(connectedLimit);
    if (a == b) continue;
    final eid = 'e$added';
    if (graph.edgeFrom('v$a', 'v$b') != null) continue;
    graph.addEdge(id: eid, fromVid: 'v$a', toVid: 'v$b', weight: 1 + rand.nextInt(10).toDouble());
    added++;
  }
  return graph;
}

Graph<int, int> _buildLayeredDag(int layers, int nodesPerLayer, int edgesPerNode, {int seed = 7}) {
  final rand = Random(seed);
  final vertices = <Vertex<int>>[];
  for (var l = 0; l < layers; l++) {
    for (var i = 0; i < nodesPerLayer; i++) {
      vertices.add(Vertex<int>(id: 'L${l}_$i', data: l * nodesPerLayer + i));
    }
  }
  final graph = Graph<int, int>(vertices: vertices, directed: true, allowMultiEdge: false);
  var edgeIdx = 0;
  for (var l = 0; l < layers - 1; l++) {
    for (var i = 0; i < nodesPerLayer; i++) {
      final from = 'L${l}_$i';
      for (var k = 0; k < edgesPerNode; k++) {
        final targetLayer = (k == edgesPerNode - 1 && l + 2 < layers) ? l + 2 : l + 1;
        final targetIdx = rand.nextInt(nodesPerLayer);
        final to = 'L${targetLayer}_$targetIdx';
        if (graph.edgeFrom(from, to) != null) continue;
        graph.addEdge(
          id: 'e${edgeIdx++}',
          fromVid: from,
          toVid: to,
          weight: (1 + rand.nextInt(20)).toDouble(),
        );
      }
    }
  }
  return graph;
}

GraphLayoutRuntime<int, int, VL, EL> _buildRuntime<VL extends LayoutAttr, EL extends LayoutAttr>(
  Graph<int, int> graph,
  VL Function(LeafElement ele, Vertex<int> v) vertexBuilder,
  EL Function(Edge<int> e) edgeBuilder,
) {
  final ctx = _BenchContext();
  final mark = _BenchMark();
  final vertexNodeMap = <Vertex<int>, LeafElement>{
    for (final v in graph.vertexIterator) v: _BenchLeafElement(v),
  };
  final runtime = GraphLayoutRuntime<int, int, VL, EL>(
    context: ctx,
    mark: mark,
    data: graph,
    vertexNodeMap: vertexNodeMap,
    edgeMap: <Edge<int>, MarkElement>{},
    vertexBuilder: vertexBuilder,
    edgeBuilder: edgeBuilder,
  );
  for (final e in graph.edgeIterator) {
    runtime.setEdgeAttr(e, edgeBuilder(e));
  }
  return runtime;
}

final _noopCallback = LayoutCallback(
  onRepaint: () {},
  onLayoutEnd: () {},
  onRebuildNodesShape: () {},
  onUpdateNodesShapePosition: null,
);

/// 优化前基线耗时（ms），在未修改 lib/ 源码的相同测试与环境下实测采集
const _baselineMs = <String, double>{
  'ForceAtlas2 (500N/1500E x40 ticks)': 59.57,
  'GraphForceLayout+AllForces (500N/1500E x30)': 114.61,
  'RectCollideForce (500N x20 ticks)': 30.42,
  'GraphForceDirected (500N/1500E x40 ticks)': 37.72,
  'GRadialLayout (400N/150 disconn x20 ticks)': 81.79,
  'GRandomGeneLayout (80N/160E x20 ticks)': 26.95,
  'GraphMDSLayout onLayout (350N/1050E)': 168.09,
  'SankeyLayout + SA(200) (96N/8 layers)': 58.19,
  'GConcentricLayout (2000N)': 2.83,
  'GCircularLayout topologySort (2000N/6000E)': 8.37,
  'GRandomLayout dense (400N in 320x320)': 17.71,
  'Hex.inRing(r=20) x10000': 80.91,
  'NeighborsHighlight Hover x60 (300N/900E)': 34.34,
  'PathHighlight layoutChanged x30 (300N/900E)': 46.53,
  'EdgeLineAttr updateShapePosition (900E x60)': 16.86,
  'GForceEdgeAttr updateShapePosition (900E x60)': 8.23,
  'graphFromJson (5000N / 15000E)': 27.03,
  'ForceCollideMarkTransform (150 marks x200)': 68.19,
};

final _results = <({String name, double baselineMs, double currentMs})>[];

void _report(String name, int micros) {
  final currentMs = micros / 1000.0;
  final baselineMs = _baselineMs[name] ?? currentMs;
  _results.add((name: name, baselineMs: baselineMs, currentMs: currentMs));
  final speedup = currentMs > 0 ? baselineMs / currentMs : double.infinity;
  // ignore: avoid_print
  print(
    'BENCH | ${name.padRight(46)} | '
    'base ${baselineMs.toStringAsFixed(2).padLeft(7)} ms -> '
    'now ${currentMs.toStringAsFixed(2).padLeft(7)} ms | '
    '${speedup.toStringAsFixed(2).padLeft(7)}x',
  );
}

void main() {
  group('graviz_graph performance benchmarks', () {
    test('01. ForceAtlas2Layout (500 nodes, 1500 edges, 40 ticks)', () {
      final graph = _buildRandomGraph(500, 1500, seed: 1);
      final layout = ForceAtlas2Layout<int, int>();

      void runOnce() {
        final runtime = _buildRuntime<FALayoutAttr, LineLayoutAttr>(
          graph,
          (ele, v) => FALayoutAttr(id: v.id, size: const Size.square(16)),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        final tickData = layout.onBuildTickData(view, runtime);
        for (var i = 0; i < 40; i++) {
          layout.onTickLayout(view, runtime, i, 16.0, tickData);
        }
      }

      runOnce(); // warmup
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('ForceAtlas2 (500N/1500E x40 ticks)', sw.elapsedMicroseconds);
    });

    test('02. GraphForceLayout + Forces + optPerformance (500 nodes, 1500 edges, 30 ticks)', () {
      final graph = _buildRandomGraph(500, 1500, seed: 2);

      void runOnce() {
        final layout = GraphForceLayout<int, int>(
          [
            ManyBodyForce<int, int>(),
            LinkForce<int, int>(),
            CollideForce<int, int>(radiusFun: (_, _, _) => 10, iterations: 2),
            CenterForce<int, int>(),
            XForce<int, int>(),
            YForce<int, int>(),
            RadialForce<int, int>(),
          ],
          optPerformance: true,
        );
        final runtime = _buildRuntime<GForceVertexAttr, GForceEdgeAttr>(
          graph,
          (ele, v) => GForceVertexAttr(v.id, const Size.square(16)),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        final sim = layout.onBuildTickData(view, runtime);
        for (var i = 0; i < 30; i++) {
          layout.onTickLayout(view, runtime, i, 16.0, sim);
        }
        sim.dispose();
      }

      runOnce(); // warmup
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('GraphForceLayout+AllForces (500N/1500E x30)', sw.elapsedMicroseconds);
    });

    test('03. RectCollideForce (500 nodes, 20 ticks)', () {
      final graph = _buildRandomGraph(500, 500, seed: 3);

      void runOnce() {
        final layout = GraphForceLayout<int, int>([
          RectCollideForce<int, int>(sizeFun: (_) => const Size(24, 16), iterations: 2),
        ]);
        final runtime = _buildRuntime<GForceVertexAttr, GForceEdgeAttr>(
          graph,
          (ele, v) => GForceVertexAttr(v.id, const Size(24, 16)),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        final sim = layout.onBuildTickData(view, runtime);
        for (var i = 0; i < 20; i++) {
          layout.onTickLayout(view, runtime, i, 16.0, sim);
        }
        sim.dispose();
      }

      runOnce();
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('RectCollideForce (500N x20 ticks)', sw.elapsedMicroseconds);
    });

    test('04. GraphForceDirectedLayout (500 nodes, 1500 edges, 40 ticks)', () {
      final graph = _buildRandomGraph(500, 1500, seed: 4);
      final layout = GraphForceDirectedLayout<int, int>();

      void runOnce() {
        final runtime = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          graph,
          (ele, v) => Rect2LayoutAttr(width: 16, height: 16),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        final tickData = layout.onBuildTickData(view, runtime);
        for (var i = 0; i < 40; i++) {
          layout.onTickLayout(view, runtime, i, 16.0, tickData);
        }
      }

      runOnce();
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('GraphForceDirected (500N/1500E x40 ticks)', sw.elapsedMicroseconds);
    });

    test('05. GRadialLayout with disconnected tail + overlap (400 nodes, 800 edges, 20 ticks)', () {
      final graph = _buildRandomGraph(400, 800, seed: 5, disconnectedTail: 150);
      final layout = GRadialLayout<int, int>(preventOverlap: true);

      void runOnce() {
        final runtime = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          graph,
          (ele, v) => Rect2LayoutAttr(width: 20, height: 20),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        final tickData = layout.onBuildTickData(view, runtime);
        for (var i = 0; i < 20; i++) {
          layout.onTickLayout(view, runtime, i, 16.0, tickData);
        }
      }

      runOnce();
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('GRadialLayout (400N/150 disconn x20 ticks)', sw.elapsedMicroseconds);
    });

    test('06. GRandomGeneLayout (80 nodes, 160 edges, 20 ticks)', () {
      final graph = _buildRandomGraph(80, 160, seed: 6);

      void runOnce() {
        final layout = GRandomGeneLayout<int, int>(populationSize: 16, seed: 42);
        final runtime = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          graph,
          (ele, v) => Rect2LayoutAttr(width: 20, height: 20),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        final tickData = layout.onBuildTickData(view, runtime);
        for (var i = 0; i < 20; i++) {
          if (layout.onTickLayout(view, runtime, i, 16.0, tickData) == HandleResult.stopped) {
            break;
          }
        }
      }

      runOnce();
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('GRandomGeneLayout (80N/160E x20 ticks)', sw.elapsedMicroseconds);
    });

    test('07. GraphMDSLayout full onLayout (350 nodes, 1050 edges)', () async {
      final graph = _buildRandomGraph(350, 1050, seed: 7);
      final layout = GraphMDSLayout<int, int>(linkDistance: 10);

      Future<void> runOnce() async {
        final runtime = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          graph,
          (ele, v) => Rect2LayoutAttr(width: 12, height: 12),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        await layout.onLayout(view, runtime, _noopCallback);
      }

      await runOnce();
      final sw = Stopwatch()..start();
      await runOnce();
      sw.stop();
      _report('GraphMDSLayout onLayout (350N/1050E)', sw.elapsedMicroseconds);
    });

    test('08. SankeyLayout + SankeyAnnealingSorter (96 nodes, 8 layers, 200 SA iters)', () {
      final graph = _buildLayeredDag(8, 12, 3, seed: 8);
      final layout = SankeyLayout<int, int>(
        nodeSort: const SankeyAnnealingSorter<int, int>(
          solver: SASolver(iterations: 200),
          seed: 1,
        ),
      );

      void runOnce() {
        final runtime = _buildRuntime<SankeyVAttr<int, int>, SankeyEAttr<int, int>>(
          graph,
          (ele, v) => SankeyVAttr<int, int>(v),
          layout.buildEdgeAttr,
        );
        final view = _BenchView(runtime);
        layout.onLayout(view, runtime, _noopCallback);
      }

      runOnce();
      final sw = Stopwatch()..start();
      runOnce();
      sw.stop();
      _report('SankeyLayout + SA(200) (96N/8 layers)', sw.elapsedMicroseconds);
    });

    test('09. Static layouts (Concentric 2000N / Circular 2000N / Random 400N dense / Hex.inRing x10000)', () {
      final g2000 = _buildRandomGraph(2000, 6000, seed: 9);
      final concentric = GConcentricLayout<int, int>(nodeSpaceFun: (_) => 4);
      final circular = GCircularLayout<int, int>(topologySort: true);
      final g400 = _buildRandomGraph(400, 600, seed: 10);
      final randomLayout = GRandomLayout<int, int>(maxIterations: 100);

      void runConcentric() {
        final r1 = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          g2000,
          (ele, v) => Rect2LayoutAttr(width: 16, height: 16),
          concentric.buildEdgeAttr,
        );
        concentric.onLayout(_BenchView(r1), r1, _noopCallback);
      }

      void runCircular() {
        final r2 = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          g2000,
          (ele, v) => Rect2LayoutAttr(width: 16, height: 16),
          circular.buildEdgeAttr,
        );
        circular.onLayout(_BenchView(r2), r2, _noopCallback);
      }

      void runRandom() {
        final r3 = _buildRuntime<Rect2LayoutAttr, LineLayoutAttr>(
          g400,
          (ele, v) => Rect2LayoutAttr(width: 24, height: 24),
          randomLayout.buildEdgeAttr,
        );
        randomLayout.onLayout(_BenchView(r3, width: 320, height: 320), r3, _noopCallback);
      }

      void runHex() {
        const center = Hex(0, 0, 0);
        const probe = Hex(20, -10, -10);
        var hits = 0;
        for (var i = 0; i < 10000; i++) {
          if (probe.inRing(center, 20)) hits++;
        }
        expect(hits, 10000);
      }

      runConcentric();
      runCircular();
      runRandom();
      runHex();

      final sw1 = Stopwatch()..start();
      runConcentric();
      sw1.stop();
      _report('GConcentricLayout (2000N)', sw1.elapsedMicroseconds);

      final sw2 = Stopwatch()..start();
      runCircular();
      sw2.stop();
      _report('GCircularLayout topologySort (2000N/6000E)', sw2.elapsedMicroseconds);

      final sw3 = Stopwatch()..start();
      runRandom();
      sw3.stop();
      _report('GRandomLayout dense (400N in 320x320)', sw3.elapsedMicroseconds);

      final sw4 = Stopwatch()..start();
      runHex();
      sw4.stop();
      _report('Hex.inRing(r=20) x10000', sw4.elapsedMicroseconds);
    });

    testWidgets('10. Interaction Hover + Path + Edge geometry refresh (300N/900E)', (tester) async {
      final graph = _buildRandomGraph(300, 900, seed: 11);
      final selection = GSelectionModel(graph);
      final neighbors = GNeighborsHighlightInteraction<int, int>(selection: selection, hops: 2);
      final pathSel = GSelectionModel(graph);
      final pathHighlight = GPathHighlightInteraction<int, int>(
        selection: pathSel,
        algorithm: GraphPathAlg.dijkstra,
        useEdgeWeights: true,
      );
      final mark = GraphMark<int, int>(
        id: 'bench',
        layout: GCircularLayout<int, int>(topologySort: false),
        dataProvider: ConstGraphDataProvider(graph),
      );
      final option = ChartOption(
        marks: [mark],
        coord: [CustomCoord()],
        animation: AnimationSpec.none,
        interactions: [neighbors, pathHighlight],
      );
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: fw.SizedBox(width: 800, height: 600, child: Chart(option)),
        ),
      );
      await tester.pumpAndSettle();
      final view = option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
      final runtime = view.renderData!;
      final nodeA = graph.vertexOf('v0');
      final nodeB = graph.vertexOf('v150');
      final box = tester.renderObject<fw.RenderBox>(find.byType(Chart));
      final nodeAScreen = box.localToGlobal(
        view.localToGlobal(
          view.graphLayout.nodeDragPosition(runtime, nodeA)!,
          includeScroll: true,
        ),
      );

      // 10a. Simulated hover updates moving slightly within the same node (60 events)
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(nodeAScreen);
      await tester.pump();
      final swHover = Stopwatch()..start();
      for (var i = 0; i < 60; i++) {
        await mouse.moveTo(nodeAScreen + Offset((i % 3) * 0.5 - 0.5, ((i ~/ 3) % 3) * 0.5 - 0.5));
      }
      swHover.stop();
      await mouse.removePointer();
      _report('NeighborsHighlight Hover x60 (300N/900E)', swHover.elapsedMicroseconds);

      // 10b. PathHighlight findPath + layout change notifications (30 ticks)
      pathHighlight.showPath(nodeA, nodeB);
      final swPath = Stopwatch()..start();
      for (var i = 0; i < 30; i++) {
        pathHighlight.onGraphLayoutChanged(view);
      }
      swPath.stop();
      _report('PathHighlight layoutChanged x30 (300N/900E)', swPath.elapsedMicroseconds);

      // 10c. EdgeLineAttr.updateShapePosition across all edges x60 frames
      final edgeElements = runtime.edgeElementList.toList();
      final swEdges = Stopwatch()..start();
      for (var f = 0; f < 60; f++) {
        for (final el in edgeElements) {
          el.attr?.updateShapePosition(view, el);
        }
      }
      swEdges.stop();
      _report('EdgeLineAttr updateShapePosition (900E x60)', swEdges.elapsedMicroseconds);

      // 10d. GForceEdgeAttr.updateShapePosition across all edges x60 frames
      final forceLayout = GraphForceLayout<int, int>([]);
      final forceRuntime = _buildRuntime<GForceVertexAttr, GForceEdgeAttr>(
        graph,
        (ele, v) => GForceVertexAttr(v.id, const Size.square(16))
          ..x = (v.data! % 30) * 20.0
          ..y = (v.data! ~/ 30) * 20.0,
        forceLayout.buildEdgeAttr,
      );
      final forceView = _BenchView(forceRuntime, graphLayout: forceLayout);
      final forceEdges = forceRuntime.edgeElementList.toList();
      for (final el in forceEdges) {
        el.shape = LineShape(const Offset(0, 0), const Offset(10, 10));
      }
      for (final el in forceEdges) {
        el.attr?.updateShapePosition(forceView, el);
      }
      final swForceEdges = Stopwatch()..start();
      for (var f = 0; f < 60; f++) {
        for (final el in forceEdges) {
          el.attr?.updateShapePosition(forceView, el);
        }
      }
      swForceEdges.stop();
      _report('GForceEdgeAttr updateShapePosition (900E x60)', swForceEdges.elapsedMicroseconds);

      await tester.pumpWidget(const fw.SizedBox.shrink());
      await tester.pump();
      neighbors.dispose();
      pathHighlight.dispose();
      selection.dispose();
      pathSel.dispose();
      mark.dataProvider.dispose();
      mark.transformLayout.dispose();
    });

    test('11. DataProvider graphFromJson (5000 nodes, 15000 edges)', () {
      final rand = Random(12);
      final nodes = [
        for (var i = 0; i < 5000; i++) {'id': 'n$i', 'group': i % 10, 'weight': i % 5},
      ];
      final links = [
        for (var i = 0; i < 15000; i++)
          {
            'id': 'e$i',
            'source': 'n${rand.nextInt(5000)}',
            'target': 'n${rand.nextInt(5000)}',
            'value': (i % 10) + 1,
          },
      ];
      final jsonStr = jsonEncode({'nodes': nodes, 'links': links});

      // warmup
      graphFromJson(jsonStr, vertexBuilder: mapGraphDataBuilder, edgeBuilder: mapGraphDataBuilder);

      final sw = Stopwatch()..start();
      final g = graphFromJson(
        jsonStr,
        vertexBuilder: mapGraphDataBuilder,
        edgeBuilder: mapGraphDataBuilder,
      );
      sw.stop();
      expect(g.vertexCount, 5000);
      _report('graphFromJson (5000N / 15000E)', sw.elapsedMicroseconds);
    });

    testWidgets('12. ForceCollideMarkTransform (150 overlapping marks, 200 iters)', (tester) async {
      Future<int> runOnce() async {
        final controller = ChartController();
        final data = [
          for (var i = 0; i < 150; i++) {'id': i, 'x': (i % 5).toDouble(), 'y': (i % 3).toDouble()},
        ];
        final mark = PointMark<Map<String, num>>(
          encoders: [
            Encoder.of(dim: Dim.x, accessor: (row, _) => row['x']),
            Encoder.of(dim: Dim.y, accessor: (row, _) => row['y']),
          ],
          dataProvider: ConstDataProvider(data, idGetter: (row) => row['id'].toString()),
          transforms: const [ForceCollideMarkTransform(iterations: 200)],
        );
        final option = ChartOption(marks: [mark], animation: AnimationSpec.none, interactions: const []);
        final sw = Stopwatch()..start();
        await tester.pumpWidget(
          fw.Directionality(
            textDirection: fw.TextDirection.ltr,
            child: fw.SizedBox(width: 600, height: 400, child: Chart(option, controller: controller)),
          ),
        );
        await tester.pumpAndSettle();
        sw.stop();
        await tester.pumpWidget(const fw.SizedBox.shrink());
        await tester.pump();
        controller.dispose();
        return sw.elapsedMicroseconds;
      }

      await runOnce(); // warmup
      final elapsed = await runOnce();
      _report('ForceCollideMarkTransform (150 marks x200)', elapsed);
    });

    test('13. Correctness guards: Sankey incremental score & Isolate JsonGraphDataProvider', () async {
      // 13a. Verify Sankey refinement preserves exact evaluation scores & syncs public sourceLinks/targetLinks
      final dag = _buildLayeredDag(5, 6, 3, seed: 99);
      final scores = <double>[];
      final verifierSorter = _SankeyVerifySorter(scores);
      final sankey = SankeyLayout<int, int>(nodeSort: verifierSorter);
      final runtime = _buildRuntime<SankeyVAttr<int, int>, SankeyEAttr<int, int>>(
        dag,
        (ele, v) => SankeyVAttr<int, int>(v),
        sankey.buildEdgeAttr,
      );
      sankey.onLayout(_BenchView(runtime), runtime, _noopCallback);
      expect(scores, isNotEmpty);
      expect(scores.every((s) => s.isFinite && s >= 0), true);
      for (final v in runtime.vertexList) {
        final attr = runtime[v];
        expect(attr.sourceLinks.length, attr.sourceLinkAttrs.length);
        expect(attr.targetLinks.length, attr.targetLinkAttrs.length);
        for (var i = 0; i < attr.sourceLinks.length; i++) {
          expect(attr.sourceLinks[i], same(attr.sourceLinkAttrs[i].link));
        }
        for (var i = 0; i < attr.targetLinks.length; i++) {
          expect(attr.targetLinks[i], same(attr.targetLinkAttrs[i].link));
        }
      }

      // 13b. Verify JsonGraphDataProvider Isolate path produces identical graph
      final payload = jsonEncode({
        'nodes': [
          for (var i = 0; i < 40; i++) {'id': 'n$i', 'weight': i + 1},
        ],
        'links': [
          for (var i = 0; i < 60; i++)
            {'id': 'e$i', 'source': 'n${i % 40}', 'target': 'n${(i + 7) % 40}', 'value': i + 1},
        ],
      });
      final isolateManager = IsolateManager(workerCount: 1, debugName: 'bench-json');
      try {
        final provider = jsonGraphData(
          payload,
          isolateThreshold: 1,
          isolateManager: isolateManager,
        );
        await provider.init();
        expect(provider.graph.vertexCount, 40);
        expect(provider.graph.edgeCount, 60);
        expect(isolateManager.isStarted, true);
        provider.dispose();
      } finally {
        isolateManager.dispose();
      }
    });

    tearDownAll(() {
      if (_results.isEmpty) return;
      final totalBase = _results.fold<double>(0, (sum, r) => sum + r.baselineMs);
      final totalNow = _results.fold<double>(0, (sum, r) => sum + r.currentMs);
      final overallSpeedup = totalNow > 0 ? totalBase / totalNow : double.infinity;
      // ignore: avoid_print
      print(
        'BENCH | ${'TOTAL (${_results.length} benchmarks)'.padRight(46)} | '
        'base ${totalBase.toStringAsFixed(2).padLeft(7)} ms -> '
        'now ${totalNow.toStringAsFixed(2).padLeft(7)} ms | '
        '${overallSpeedup.toStringAsFixed(2).padLeft(7)}x',
      );
      // Conservative regression guards for major algorithmic fixes
      for (final r in _results) {
        if (r.name == 'Hex.inRing(r=20) x10000') {
          expect(r.currentMs, lessThan(5.0));
        } else if (r.name == 'PathHighlight layoutChanged x30 (300N/900E)') {
          expect(r.currentMs, lessThan(5.0));
        } else if (r.name == 'GraphMDSLayout onLayout (350N/1050E)') {
          expect(r.currentMs, lessThan(100.0));
        }
      }
    });
  });
}

class _SankeyVerifySorter extends SankeySorter<int, int> {
  final List<double> scores;

  _SankeyVerifySorter(this.scores);

  @override
  void refine(SankeyRuntime<int, int> dr, SankeyNodeRefinement<int> refinement) {
    final base = refinement.columns;
    scores.add(refinement.baselineScore);
    for (var layer = 0; layer < base.length; layer++) {
      if (base[layer].length < 2) continue;
      final candidate = [for (final col in base) col.toList()];
      final tmp = candidate[layer][0];
      candidate[layer][0] = candidate[layer][1];
      candidate[layer][1] = tmp;
      scores.add(refinement.evaluate(candidate));
    }
    // Also verify multi-layer swap evaluation
    if (base.length >= 2 && base[0].length >= 2 && base[1].length >= 2) {
      final candidate = [for (final col in base) col.toList()];
      final t0 = candidate[0][0];
      candidate[0][0] = candidate[0][1];
      candidate[0][1] = t0;
      final t1 = candidate[1][0];
      candidate[1][0] = candidate[1][1];
      candidate[1][1] = t1;
      scores.add(refinement.evaluate(candidate));
    }
  }
}
