import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart';

import '../../source_code.g.dart';
import '../shared/algorithm_scene.dart';
import 'shared.dart';

final _steps = _buildDfsSteps();

final dfsSearchExample = ExampleItem.of(
  'DFS 深度优先搜索',
  'assets/previews/algorithms/graph/dfs_search.png',
  sourceCode: exampleSources['algorithms/graph/dfs_search.dart']!,
  builder: (_) => AlgorithmScene(
    stepCount: _steps.length,
    stepDuration: const Duration(milliseconds: 620),
    stepBuilder: (context, step) => _DfsView(step: _steps[step]),
  ),
);

class _DfsView extends StatelessWidget {
  final GraphSearchStep step;

  const _DfsView({required this.step});

  @override
  Widget build(BuildContext context) {
    return AlgoStage(
      header: AlgoHeader(
        note: step.note,
        detail: 'DFS · 借助栈一路深入，走不通再回退',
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

List<GraphSearchStep> _buildDfsSteps() {
  final graph = demoGraph;
  final steps = <GraphSearchStep>[];
  final visited = <int>{};
  final inStack = <int>{demoStart};
  final parent = <int, int>{};
  final stack = <int>[demoStart];
  String label(int node) => graph.labelOf(node);

  steps.add(
    GraphSearchStep(
      frontier: stack,
      frontierName: '栈（栈顶在右）',
      note: '起点 ${label(demoStart)} 入栈',
    ),
  );

  while (stack.isNotEmpty) {
    final current = stack.removeLast();
    inStack.remove(current);
    if (visited.contains(current)) {
      continue;
    }
    visited.add(current);
    steps.add(
      GraphSearchStep(
        visited: visited,
        frontier: stack,
        frontierName: '栈（栈顶在右）',
        current: current,
        note: '弹出并访问 ${label(current)}',
      ),
    );

    if (current == demoGoal) {
      final path = buildPath(parent, demoStart, demoGoal);
      steps.addAll(revealPath(graph, path, steps.last));
      return steps;
    }

    // 逆序压栈，让排序靠前的邻居位于栈顶、优先被探索
    for (final edge in graph.neighborsOf(current).reversed) {
      final next = edge.to;
      if (visited.contains(next) || inStack.contains(next)) {
        continue;
      }
      parent[next] = current;
      stack.add(next);
      inStack.add(next);
      steps.add(
        GraphSearchStep(
          visited: visited,
          frontier: stack,
          frontierName: '栈（栈顶在右）',
          current: current,
          activeFrom: current,
          activeTo: next,
          note: '${label(current)} 将 ${label(next)} 压栈，优先深入',
        ),
      );
    }
  }

  steps.add(
    GraphSearchStep(
      visited: visited,
      note: '栈为空，未找到通往 ${label(demoGoal)} 的路径',
    ),
  );
  return steps;
}
