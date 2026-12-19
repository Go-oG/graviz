import 'package:graviz/graviz.dart' show SASolver, Vertex;

import '../sankey.dart';
import 'sankey_sorter.dart';

/// 对完成布局的图运行模拟退火，每步交换同层的两个节点
final class SankeyAnnealingSorter<V, E> extends SankeySorter<V, E> {
  const SankeyAnnealingSorter({
    this.solver = const SASolver(iterations: 200),
    this.seed = 0,
    this.initialSorter,
  });

  /// 求解器的迭代预算由整张图共享
  final SASolver solver;
  final int seed;

  /// 可选的前置排序策略，仅调用它的 [SankeySorter.sort] 方法
  final SankeyNormalSorter<V, E>? initialSorter;

  @override
  bool sort(SankeyRuntime<V, E> dr, List<List<Vertex<V>>> columns) =>
      initialSorter?.sort(dr, columns) ?? false;

  @override
  void refine(SankeyRuntime<V, E> dr, SankeyNodeRefinement<V> refinement) {
    if (solver.iterations == 0) return;
    final order = refinement.columns;
    final movable = [
      for (var i = 0; i < order.length; i++)
        if (order[i].length > 1) i,
    ];
    if (movable.isEmpty) return;
    solver.solve(
      initial: order,
      objective: refinement.evaluate,
      neighbor: (current, random, _) {
        final layer = movable[random.nextInt(movable.length)];
        final next = current.toList();
        final column = next[layer] = current[layer].toList();
        final first = random.nextInt(column.length);
        final second =
            (first + 1 + random.nextInt(column.length - 1)) % column.length;
        column[first] = current[layer][second];
        column[second] = current[layer][first];
        return next;
      },
      seed: seed,
      targetScore: 0,
    );
  }
}
