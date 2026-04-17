import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart';

import '../../source_code.g.dart';
import '../shared/algorithm_scene.dart';
import 'shared.dart';

final _steps = _buildDijkstraSteps();

final dijkstraExample = ExampleItem.of(
  'Dijkstra 最短路径',
  'assets/previews/algorithms/graph/dijkstra.png',
  sourceCode: exampleSources['algorithms/graph/dijkstra.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 680),
    stepBuilder: (context, step) => _DijkstraView(step: _steps[step]),
  ),
);

class _DijkstraView extends StatelessWidget {
  final GraphSearchStep step;

  const _DijkstraView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: 'Dijkstra · 每轮取出距离最小的节点，角标为当前最短距离',
        legend: graphLegend(),
      ),
      child: GraphSearchView(
        graph: demoGraph,
        step: step,
        start: demoStart,
        goal: demoGoal,
      ),
    );
  }
}

List<GraphSearchStep> _buildDijkstraSteps() {
  final graph = demoGraph;
  final steps = <GraphSearchStep>[];
  final visited = <int>{};
  final parent = <int, int>{};
  final distance = <int, double>{demoStart: 0};
  final open = <int>[demoStart];
  String label(int node) => graph.labelOf(node);
  Map<int, String> badges() => {
    for (final entry in distance.entries) entry.key: _format(entry.value),
  };

  steps.add(
    GraphSearchStep(
      frontier: open,
      frontierName: '开放集',
      badges: badges(),
      note: '起点 ${label(demoStart)} 的距离为 0，加入开放集',
    ),
  );

  while (open.isNotEmpty) {
    open.sort((a, b) => distance[a]!.compareTo(distance[b]!));
    final current = open.removeAt(0);
    visited.add(current);
    steps.add(
      GraphSearchStep(
        visited: visited,
        frontier: open,
        frontierName: '开放集',
        current: current,
        badges: badges(),
        note: '取出 ${label(current)}，锁定最短距离 ${_format(distance[current]!)}',
      ),
    );

    if (current == demoGoal) {
      final path = buildPath(parent, demoStart, demoGoal);
      steps.addAll(revealPath(graph, path, steps.last));
      return steps;
    }

    for (final edge in graph.neighborsOf(current)) {
      final next = edge.to;
      if (visited.contains(next)) {
        continue;
      }
      final candidate = distance[current]! + edge.weight;
      final old = distance[next];
      if (old != null && old <= candidate) {
        continue;
      }
      distance[next] = candidate;
      parent[next] = current;
      if (!open.contains(next)) {
        open.add(next);
      }
      steps.add(
        GraphSearchStep(
          visited: visited,
          frontier: open,
          frontierName: '开放集',
          current: current,
          activeFrom: current,
          activeTo: next,
          badges: badges(),
          note:
              '松弛 ${label(current)} → ${label(next)}：'
              '${_format(distance[current]!)} + ${_format(edge.weight)} = ${_format(candidate)}',
        ),
      );
    }
  }

  steps.add(
    GraphSearchStep(
      visited: visited,
      badges: badges(),
      note: '开放集为空，未找到通往 ${label(demoGoal)} 的路径',
    ),
  );
  return steps;
}

String _format(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);
}
