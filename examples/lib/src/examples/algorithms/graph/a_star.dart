import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart';

import '../../source_code.g.dart';
import '../shared/algorithm_scene.dart';
import 'shared.dart';

final _steps = _buildAStarSteps();

final aStarExample = ExampleItem.of(
  'A* 启发式寻路',
  'assets/previews/algorithms/graph/a_star.png',
  sourceCode: exampleSources['algorithms/graph/a_star.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 680),
    stepBuilder: (context, step) => _AStarView(step: _steps[step]),
  ),
);

class _AStarView extends StatelessWidget {
  final GraphSearchStep step;

  const _AStarView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: 'A* · 按 f = g + h 优先扩展，h 为到终点的直线距离估计',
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

List<GraphSearchStep> _buildAStarSteps() {
  final graph = demoGraph;
  final steps = <GraphSearchStep>[];
  final visited = <int>{};
  final parent = <int, int>{};
  final gScore = <int, double>{demoStart: 0};
  final fScore = <int, double>{
    demoStart: graph.heuristic(demoStart, demoGoal),
  };
  final open = <int>[demoStart];
  String label(int node) => graph.labelOf(node);
  Map<int, String> badges() => {
    for (final entry in fScore.entries) entry.key: _format(entry.value),
  };

  steps.add(
    GraphSearchStep(
      frontier: open,
      frontierName: '开放集',
      badges: badges(),
      note: '起点 ${label(demoStart)} 加入开放集，角标为估值 f',
    ),
  );

  while (open.isNotEmpty) {
    open.sort((a, b) => fScore[a]!.compareTo(fScore[b]!));
    final current = open.removeAt(0);
    if (visited.contains(current)) {
      continue;
    }
    visited.add(current);
    final h = graph.heuristic(current, demoGoal);
    steps.add(
      GraphSearchStep(
        visited: visited,
        frontier: open,
        frontierName: '开放集',
        current: current,
        badges: badges(),
        note:
            '选中 ${label(current)}：g=${_format(gScore[current]!)}，'
            'h=${_format(h)}，f=${_format(fScore[current]!)}',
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
      final candidate = gScore[current]! + edge.weight;
      final old = gScore[next];
      if (old != null && old <= candidate) {
        continue;
      }
      gScore[next] = candidate;
      parent[next] = current;
      final hNext = graph.heuristic(next, demoGoal);
      fScore[next] = candidate + hNext;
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
              '更新 ${label(next)}：'
              'g=${_format(candidate)} + h=${_format(hNext)} = ${_format(candidate + hNext)}',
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
