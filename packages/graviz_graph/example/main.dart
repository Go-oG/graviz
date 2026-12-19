import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

void main() {
  // 将相邻编号的顶点连成一条链，在每行末尾折返
  final graph = Graph<int, int>(
    vertices: [for (var i = 1; i <= 16; i++) Vertex(id: '$i', data: i)],
  );
  for (var i = 2; i <= 16; i++) {
    graph.addEdge(id: 'e$i', fromVid: '${i - 1}', toVid: '$i');
  }

  final option = ChartOption.custom(
    legend: Legend.none,
    marks: [
      GraphMark<int, int>(
        dataProvider: ConstGraphDataProvider(graph),
        layout: GSnakeLayout<int, int>(
          nodesPerRow: 5,
          fitMode: SnakeFitMode.auto,
          padding: const EdgeInsets.all(32),
          nodeSizeFun: (_) => const Size.square(36),
        ),
        encoders: [
          keyOf((node) => node.id),
          styleValue(const PaintStyle.fill(fillColor: Color(0xFF1677FF))),
        ],
        edgeStyle: (_) => const PaintStyle.stroke(
          strokeColor: Color(0xFFABC9F6),
          strokeWidth: 1.5,
        ),
        label: DataLabel.fixed<Vertex<int>>(
          formatter: (node) => node.id,
          position: LabelPosition.center,
          style: LabelStyle.text(color: const Color(0xFFFFFFFF), fontSize: 14),
        ),
      ),
    ],
  );

  runApp(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      debugShowCheckedModeBanner: false,
      builder: (_, _) => ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          child: Center(
            child: SizedBox(width: 720, height: 400, child: Chart(option)),
          ),
        ),
      ),
    ),
  );
}
