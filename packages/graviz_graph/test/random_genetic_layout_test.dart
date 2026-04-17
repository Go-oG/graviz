import 'dart:ui';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  testWidgets('随机布局逐代消除顶点重叠和边交叉，保留固定顶点并同步连线', (tester) async {
    final graph = Graph<int, int>(vertices: [for (final id in _initial.keys) Vertex(id: id)]);
    graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
    graph.addEdge(id: 'cd', fromVid: 'c', toVid: 'd');
    final layout = _PresetLayout();
    final provider = ConstGraphDataProvider(graph);
    final view = await _showGraph(tester, provider, layout);
    final runtime = view.renderData!;
    final positions = layout.ticks.last;
    expect(_overlaps(_initial), true);
    expect(_crosses(_initial), true);
    expect(layout.ticks.length, greaterThan(1));
    expect(layout.ticks.length, lessThan(layout.maxIterations));
    expect(layout.isLayoutRunning, isFalse);
    expect(_overlaps(positions), isFalse);
    expect(_crosses(positions), isFalse);
    expect(positions['a'], _initial['a']);
    expect(positions['b'], _initial['b']);
    expect(positions['c'], _initial['c']);
    for (final position in positions.values) {
      expect(position.dx, inInclusiveRange(72, 168));
      expect(position.dy, inInclusiveRange(62, 138));
    }
    for (final entry in runtime.edgeMap.entries) {
      final line = entry.value.shape as LineShape;
      expect(line.start, positions[entry.key.from]);
      expect(line.end, positions[entry.key.to]);
    }

    final moving = graph.vertexOf('d');
    const next = Offset(140, 100);
    view.graphLayout.dragNode(view, runtime, moving, next);
    final update = view.refreshNodePositions(node: moving);
    await tester.pump();
    await update;
    expect((runtime.edgeMap[graph.edgeOf('cd')]!.shape as LineShape).end, next);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    provider.dispose();
    layout.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('无边图的顶点仍参与重叠优化', (tester) async {
    final graph = Graph<int, int>(vertices: [for (final id in _initial.keys) Vertex(id: id)]);
    final layout = _PresetLayout();
    final provider = ConstGraphDataProvider(graph);
    final view = await _showGraph(tester, provider, layout);

    final runtime = view.renderData!;
    expect(runtime.edgeElementList, isEmpty);
    expect(layout.ticks.last.keys, unorderedEquals(_initial.keys));
    expect(_overlaps(layout.ticks.last), isFalse);
    expect(runtime.vertexElementList.every((node) => node.boundary.boxCenter.isFinite), true);

    await tester.pumpWidget(const fw.SizedBox.shrink());
    provider.dispose();
    layout.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('过滤顶点后只绘制两端仍可见的实际边，并保留孤立顶点', (tester) async {
    final graph = Graph<int, int>(
      vertices: [
        for (final id in ['a', 'b', 'c', 'd']) Vertex(id: id),
      ],
    );
    graph.addEdge(id: 'ab', fromVid: 'a', toVid: 'b');
    graph.addEdge(id: 'bc', fromVid: 'b', toVid: 'c');
    final layout = GRandomGeneLayout<int, int>(seed: 91);
    final provider = ConstGraphDataProvider(graph);
    final view = await _showGraph(
      tester,
      provider,
      layout,
      transforms: [FilterMarkTransform((row) => (row.firstRawDataOf as Vertex<int>).id != 'c')],
    );

    final runtime = view.renderData!;
    expect(runtime.vertexNodeMap.keys.map((node) => node.id), unorderedEquals(['a', 'b', 'd']));
    expect(runtime.element(graph.vertexOf('d'))!.boundary.boxCenter.isFinite, true);
    expect(runtime.edgeMap[graph.edgeOf('ab')]!.shape, isA<LineShape>());
    expect(runtime.edgeMap[graph.edgeOf('bc')]!.shape, isA<EmptyShape>());

    await tester.pumpWidget(const fw.SizedBox.shrink());
    provider.dispose();
    layout.dispose();
    expect(tester.takeException(), isNull);
  });
}

Future<GraphView<int, int>> _showGraph(
  WidgetTester tester,
  ConstGraphDataProvider<int, int> provider,
  GRandomGeneLayout<int, int> layout, {
  List<MarkTransform> transforms = const [],
}) async {
  final mark = GraphMark<int, int>(layout: layout, dataProvider: provider, transforms: transforms);
  final option = ChartOption.custom(marks: [mark], animation: AnimationSpec.none, interactions: const []);
  await tester.pumpWidget(
    fw.Directionality(
      textDirection: fw.TextDirection.ltr,
      child: fw.Center(child: fw.SizedBox(width: 240, height: 200, child: Chart(option))),
    ),
  );
  await tester.pumpAndSettle();
  return option.context!.viewManager.markViewMap[mark]! as GraphView<int, int>;
}

const _initial = <String, Offset>{
  'a': Offset(75, 65),
  'b': Offset(165, 135),
  'c': Offset(165, 65),
  'd': Offset(75, 135),
  'e': Offset(78, 68),
};

class _PresetLayout extends GRandomGeneLayout<int, int> {
  _PresetLayout()
    : super(seed: 91, populationSize: 2, useFullCanvas: false, maxFrameBudget: Duration.zero, nodeSpaceFun: (_) => 3);

  final ticks = <Map<String, Offset>>[];

  @override
  GRandomGeneData onBuildTickData(CoreMarkView view, GRectRuntime<int, int> layout) {
    for (final vertex in layout.vertexList) {
      final point = _initial[vertex.id]!;
      layout[vertex]
        ..x = point.dx
        ..y = point.dy;
    }
    for (final id in ['a', 'b', 'c']) {
      layout.pinnedPositions[id] = _initial[id]!;
    }
    return super.onBuildTickData(view, layout);
  }

  @override
  HandleResult onTickLayout(
    CoreMarkView view,
    GRectRuntime<int, int> layout,
    int tickIndex,
    double deltaTime,
    GRandomGeneData tickData,
  ) {
    final result = super.onTickLayout(view, layout, tickIndex, deltaTime, tickData);
    ticks.add({for (final vertex in layout.vertexList) vertex.id: layout[vertex].center});
    return result;
  }
}

bool _overlaps(Map<String, Offset> positions) {
  final boxes = [for (final point in positions.values) Rect.fromCenter(center: point, width: 27, height: 27)];
  for (var i = 0; i < boxes.length; i++) {
    for (var j = i + 1; j < boxes.length; j++) {
      if (boxes[i].overlaps(boxes[j])) return true;
    }
  }
  return false;
}

bool _crosses(Map<String, Offset> positions) {
  final a = positions['a']!;
  final b = positions['b']!;
  final c = positions['c']!;
  final d = positions['d']!;
  double side(Offset start, Offset end, Offset point) =>
      (end.dx - start.dx) * (point.dy - start.dy) - (end.dy - start.dy) * (point.dx - start.dx);
  return side(a, b, c) * side(a, b, d) < 0 && side(c, d, a) * side(c, d, b) < 0;
}
