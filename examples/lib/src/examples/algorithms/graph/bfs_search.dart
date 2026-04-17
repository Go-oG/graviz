import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart';

import '../../source_code.g.dart';
import '../shared/algorithm_scene.dart';
import 'shared.dart';

final _steps = _buildBfsSteps();

final bfsSearchExample = ExampleItem.of(
  'BFS 广度优先搜索',
  'assets/previews/algorithms/graph/bfs_search.png',
  sourceCode: exampleSources['algorithms/graph/bfs_search.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 620),
    stepBuilder: (context, step) => _BfsView(step: _steps[step]),
  ),
);

class _BfsView extends StatelessWidget {
  final GraphSearchStep step;

  const _BfsView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: 'BFS · 借助队列逐层扩展，先发现的节点先访问',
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

List<GraphSearchStep> _buildBfsSteps() {
  final graph = demoGraph;
  final steps = <GraphSearchStep>[];
  final visited = <int>{};
  final discovered = <int>{demoStart};
  final parent = <int, int>{};
  final queue = <int>[demoStart];
  String label(int node) => graph.labelOf(node);

  steps.add(
    GraphSearchStep(
      frontier: queue,
      frontierName: '队列',
      note: '起点 ${label(demoStart)} 入队',
    ),
  );

  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    visited.add(current);
    steps.add(
      GraphSearchStep(
        visited: visited,
        frontier: queue,
        frontierName: '队列',
        current: current,
        note: '出队 ${label(current)}，标记为已访问',
      ),
    );

    if (current == demoGoal) {
      final path = buildPath(parent, demoStart, demoGoal);
      steps.addAll(
        revealPath(
          graph,
          path,
          steps.last,
        ),
      );
      return steps;
    }

    for (final edge in graph.neighborsOf(current)) {
      final next = edge.to;
      if (!discovered.add(next)) {
        continue;
      }
      parent[next] = current;
      queue.add(next);
      steps.add(
        GraphSearchStep(
          visited: visited,
          frontier: queue,
          frontierName: '队列',
          current: current,
          activeFrom: current,
          activeTo: next,
          note: '${label(current)} 发现邻居 ${label(next)}，${label(next)} 入队',
        ),
      );
    }
  }

  steps.add(
    GraphSearchStep(
      visited: visited,
      note: '队列为空，未找到通往 ${label(demoGoal)} 的路径',
    ),
  );
  return steps;
}
