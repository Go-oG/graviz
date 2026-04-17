import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Animation;
import 'package:graviz/graviz.dart' hide Align, Stack;

import '../shared/algorithm_chart.dart';
import '../shared/algorithm_scene.dart';

/// 演示用无向带权图：节点使用 0..1 的归一化坐标，便于随画布缩放
class GraphNodeData {
  final String label;
  final double x;
  final double y;

  const GraphNodeData(this.label, this.x, this.y);
}

class GraphEdge {
  final int from;
  final int to;
  final double weight;

  const GraphEdge(this.from, this.to, this.weight);
}

class GraphData {
  final List<GraphNodeData> nodes;
  final List<GraphEdge> edges;
  final List<List<({int to, double weight})>> _adjacency;

  /// 启发函数的系数：取所有边上 weight / 欧氏距离 的最小值，保证 A* 的 h 不会高估
  final double heuristicScale;

  GraphData(this.nodes, this.edges)
    : _adjacency = List.generate(nodes.length, (_) => []),
      heuristicScale = edges
          .map((edge) => edge.weight / _distance(nodes[edge.from], nodes[edge.to]))
          .reduce(math.min) {
    for (final edge in edges) {
      _adjacency[edge.from].add((to: edge.to, weight: edge.weight));
      _adjacency[edge.to].add((to: edge.from, weight: edge.weight));
    }
  }

  String labelOf(int node) => nodes[node].label;

  List<({int to, double weight})> neighborsOf(int node) => _adjacency[node];

  double heuristic(int node, int goal) => _distance(nodes[node], nodes[goal]) * heuristicScale;

  static double _distance(GraphNodeData a, GraphNodeData b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }
}

/// 图搜索的一帧：已访问集合、待探索集合、当前节点、高亮边、结果路径与节点角标
class GraphSearchStep {
  final Set<int> visited;
  final List<int> frontier;
  final String frontierName;
  final int? current;
  final int? activeFrom;
  final int? activeTo;
  final List<int> path;
  final Map<int, String> badges;
  final String note;

  GraphSearchStep({
    Iterable<int> visited = const [],
    Iterable<int> frontier = const [],
    this.frontierName = '队列',
    this.current,
    this.activeFrom,
    this.activeTo,
    Iterable<int> path = const [],
    Map<int, String> badges = const {},
    required this.note,
  }) : visited = Set.unmodifiable(visited),
       frontier = List.unmodifiable(frontier),
       path = List.unmodifiable(path),
       badges = Map.unmodifiable(badges);
}

/// 逐步揭示结果路径，让最终路径有一段生长动画
List<GraphSearchStep> revealPath(GraphData graph, List<int> path, GraphSearchStep last) {
  return [
    for (var end = 1; end <= path.length; end++)
      GraphSearchStep(
        visited: last.visited,
        frontier: last.frontier,
        frontierName: last.frontierName,
        badges: last.badges,
        path: path.take(end),
        note: end == 1
            ? '从起点 ${graph.labelOf(path.first)} 开始回溯路径'
            : '回溯路径：${path.take(end).map(graph.labelOf).join(' → ')}',
      ),
  ];
}

/// 从 parent 映射回溯出 start → goal 的路径
List<int> buildPath(Map<int, int> parent, int start, int goal) {
  if (goal != start && !parent.containsKey(goal)) {
    return const [];
  }
  final path = <int>[goal];
  var node = goal;
  while (node != start) {
    node = parent[node]!;
    path.add(node);
  }
  return path.reversed.toList();
}

/// 四个图搜索示例共用的演示图
final demoGraph = GraphData(
  const [
    GraphNodeData('A', 0.05, 0.55),
    GraphNodeData('B', 0.18, 0.20),
    GraphNodeData('C', 0.20, 0.84),
    GraphNodeData('D', 0.36, 0.50),
    GraphNodeData('E', 0.40, 0.14),
    GraphNodeData('F', 0.50, 0.82),
    GraphNodeData('G', 0.54, 0.34),
    GraphNodeData('H', 0.70, 0.55),
    GraphNodeData('I', 0.68, 0.86),
    GraphNodeData('J', 0.86, 0.20),
    GraphNodeData('K', 0.92, 0.64),
  ],
  const [
    GraphEdge(0, 1, 4),
    GraphEdge(0, 2, 3),
    GraphEdge(1, 4, 2),
    GraphEdge(1, 3, 3.5),
    GraphEdge(2, 3, 4),
    GraphEdge(2, 5, 3),
    GraphEdge(3, 4, 3.5),
    GraphEdge(3, 6, 2.5),
    GraphEdge(3, 5, 3.5),
    GraphEdge(4, 6, 2.5),
    GraphEdge(5, 6, 5),
    GraphEdge(5, 8, 2),
    GraphEdge(5, 7, 3.5),
    GraphEdge(6, 7, 2.5),
    GraphEdge(6, 9, 3.5),
    GraphEdge(7, 8, 3),
    GraphEdge(7, 9, 4),
    GraphEdge(7, 10, 2.5),
    GraphEdge(8, 10, 3),
    GraphEdge(9, 10, 4.5),
  ],
);

const demoStart = 0;
const demoGoal = 10;

List<Widget> graphLegend({bool path = true}) => [
  AlgoLegendChip(AlgoColors.amber, '待探索'),
  AlgoLegendChip(AlgoColors.blue, '已访问'),
  AlgoLegendChip(AlgoColors.red, '当前'),
  if (path) AlgoLegendChip(AlgoColors.green, '结果路径'),
];

/// 图搜索的边、节点和标签都由 Graviz 图元随步骤更新
class GraphSearchView extends StatelessWidget {
  final GraphData graph;
  final GraphSearchStep step;
  final int start;
  final int goal;
  final bool showWeights;

  const GraphSearchView({
    super.key,
    required this.graph,
    required this.step,
    required this.start,
    required this.goal,
    this.showWeights = true,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: AlgoCanvasFrame(
          padding: EdgeInsets.zero,
          child: LayoutBuilder(builder: _buildChart),
        ),
      ),
      const SizedBox(height: 8),
      _FrontierBar(graph: graph, step: step),
    ],
  );

  Widget _buildChart(BuildContext context, BoxConstraints constraints) {
    final nodes = <AlgoRow>[];
    final labels = <AlgoRow>[];
    final edges = <AlgoRow>[];
    for (var index = 0; index < graph.nodes.length; index++) {
      final node = graph.nodes[index];
      final (fill, border, text) = _visualOf(index);
      final role = index == start ? '起点' : (index == goal ? '终点' : null);
      final badge = step.badges[index];
      nodes.add({
        'id': 'node-$index',
        'x': node.x,
        'y': 1 - node.y,
        'size': step.current == index ? 42.5 : 38.0,
        'style': PaintStyle(fillColor: fill, strokeColor: border, strokeWidth: 2),
      });
      labels.add(_label('label-$index', node.x, 1 - node.y, node.label, text, 14));
      if (badge != null) {
        labels.add(
          _label(
            'badge-$index',
            node.x,
            1 - node.y,
            badge,
            AlgoColors.green,
            9,
            offset: const Offset(0, 27),
            badge: true,
          ),
        );
      }
      if (role != null) {
        labels.add(
          _label(
            'role-$index',
            node.x,
            1 - node.y,
            role,
            AlgoColors.faint,
            9.5,
            offset: Offset(0, badge == null ? 28 : 42),
          ),
        );
      }
    }
    for (var index = 0; index < graph.edges.length; index++) {
      final edge = graph.edges[index];
      final from = graph.nodes[edge.from];
      final to = graph.nodes[edge.to];
      final active =
          (edge.from == step.activeFrom && edge.to == step.activeTo) ||
          (edge.to == step.activeFrom && edge.from == step.activeTo);
      final onPath = _isOnPath(edge);
      final color = active
          ? AlgoColors.amber
          : onPath
          ? AlgoColors.green
          : const Color(0xffd3dbe6);
      edges.add({
        'id': 'edge-$index',
        'x': [from.x, to.x],
        'y': [1 - from.y, 1 - to.y],
        'style': PaintStyle.stroke(
          strokeColor: color,
          strokeWidth: active
              ? 4
              : onPath
              ? 4.4
              : 2.2,
          strokeCap: StrokeCap.round,
        ),
      });
      if (showWeights) {
        final text = edge.weight == edge.weight.roundToDouble()
            ? edge.weight.toStringAsFixed(0)
            : edge.weight.toStringAsFixed(1);
        labels.add(
          _label(
            'weight-$index',
            (from.x + to.x) / 2,
            1 - (from.y + to.y) / 2,
            text,
            active || onPath ? color : AlgoColors.muted,
            9.5,
            badge: true,
          ),
        );
      }
    }
    return AlgoChart(
      data: {
        'grid': algoDotGrid(constraints.biggest),
        'edges': edges,
        'nodes': nodes,
        'labels': labels,
      },
      optionBuilder: (providers) => algoChartOption([
        algoGridMark(providers['grid']!),
        LinkMark<AlgoRow>(
          id: 'edges',
          dataProvider: providers['edges']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
          ],
        ),
        PointMark<AlgoRow>(
          id: 'nodes',
          dataProvider: providers['nodes']!,
          expectedStyleType: StyleType.both,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.width, accessor: (row, _) => row['size'], scale: algoPixelScale),
            Encoder.of(dim: Dim.height, accessor: (row, _) => row['size'], scale: algoPixelScale),
            Encoder.of(dim: Dim.style, accessor: (row, _) => row['style']),
          ],
        ),
        TextMark<AlgoRow>(
          id: 'labels',
          dataProvider: providers['labels']!,
          animation: algoUpdateAnimation,
          encoders: [
            ...algoXY(),
            Encoder.of(dim: Dim.label, accessor: (row, _) => row['text']),
          ],
          align: (_, _) => Alignment.center,
          offset: (row, _) => row['offset'] as Offset,
          style: (row, _) => row['style'] as LabelStyle,
        ),
      ], padding: const EdgeInsets.all(32)),
    );
  }

  AlgoRow _label(
    String id,
    double x,
    double y,
    String text,
    Color color,
    double size, {
    Offset offset = Offset.zero,
    bool badge = false,
  }) => {
    'id': id,
    'x': x,
    'y': y,
    'text': text,
    'offset': offset,
    'style': LabelStyle(
      textStyle: TextStyle(
        fontFamily: 'NotoSansSC',
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w700,
      ),
      decoration: badge
          ? BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AlgoColors.line),
            )
          : null,
    ),
  };

  bool _isOnPath(GraphEdge edge) {
    for (var i = 0; i + 1 < step.path.length; i++) {
      if ((step.path[i] == edge.from && step.path[i + 1] == edge.to) ||
          (step.path[i] == edge.to && step.path[i + 1] == edge.from)) {
        return true;
      }
    }
    return false;
  }

  (Color, Color, Color) _visualOf(int index) {
    if (step.path.contains(index)) {
      return (AlgoColors.green, const Color(0xff1f9d55), Colors.white);
    }
    if (step.current == index) {
      return (AlgoColors.redSoft, AlgoColors.red, const Color(0xffb91c1c));
    }
    if (step.frontier.contains(index)) {
      return (AlgoColors.amberSoft, const Color(0xfff59e0b), const Color(0xffb45309));
    }
    if (step.visited.contains(index)) {
      return (AlgoColors.blueSoft, const Color(0xff60a5fa), const Color(0xff1d4ed8));
    }
    return (Colors.white, const Color(0xffcbd5e1), const Color(0xff475569));
  }
}

class _FrontierBar extends StatelessWidget {
  final GraphData graph;
  final GraphSearchStep step;

  const _FrontierBar({required this.graph, required this.step});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '${step.frontierName}：',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AlgoColors.muted,
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 22,
            child: step.frontier.isEmpty
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('空', style: TextStyle(fontSize: 12, color: AlgoColors.faint)),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: step.frontier.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 5),
                    itemBuilder: (context, index) =>
                        _FrontierChip(text: graph.labelOf(step.frontier[index])),
                  ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '已访问 ${step.visited.length} · 待探索 ${step.frontier.length}',
          style: const TextStyle(fontSize: 12, color: AlgoColors.muted),
        ),
      ],
    );
  }
}

class _FrontierChip extends StatelessWidget {
  final String text;

  const _FrontierChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AlgoColors.amberSoft,
        border: Border.all(color: const Color(0xfffcd9b6)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xffb45309)),
      ),
    );
  }
}
