import 'package:graviz/graviz.dart' show Vertex;
import 'package:graviz_graph/graviz_graph.dart';

/// 交替从左右两侧开始扫描，按相邻节点的流量加权重心排序
final class SankeyBarycenterSorter<V, E> extends SankeySorter<V, E> {
  const SankeyBarycenterSorter({this.sweeps = 4, this.refinementPasses = 0});

  /// 单向扫描的次数。偶数次扫描会在两个方向各运行相同次数
  final int sweeps;

  /// 布局后检查同层相邻节点交换的轮数。为零时只做前置排序
  final int refinementPasses;

  @override
  bool sort(SankeyRuntime<V, E> dr, List<List<Vertex<V>>> columns) {
    if (sweeps <= 0 || !columns.any((column) => column.length > 1)) {
      return false;
    }

    final scorer = SankeyOrderScore(dr, columns);
    if (!scorer.hasLinks) return false;
    final order = [for (final column in columns) column.toList()];
    final centers = scorer.centersFor(order);
    final barycenters = List<double>.filled(centers.length, 0);
    var best = columns;
    var bestScore = scorer.score(columns);
    for (var sweep = 0; sweep < sweeps && bestScore > 0; sweep++) {
      final forward = sweep.isEven;
      for (var i = 0; i < order.length; i++) {
        final layer = forward ? i : order.length - 1 - i;
        final column = order[layer];
        if (column.length < 2) continue;

        for (final vertex in column) {
          final node = dr[vertex];
          var weightedCenter = 0.0;
          var totalWeight = 0.0;
          final links = forward ? node.targetLinkAttrs : node.sourceLinkAttrs;
          for (var j = 0; j < links.length; j++) {
            final link = links[j];
            final neighbor = forward ? link.source : link.target;
            if (link.value <= 0 ||
                (forward ? neighbor.layer >= layer : neighbor.layer <= layer)) {
              continue;
            }
            final weight = link.value / scorer.maxLinkValue;
            weightedCenter += centers[neighbor.index] * weight;
            totalWeight += weight;
          }
          barycenters[node.index] = totalWeight > 0
              ? weightedCenter / totalWeight
              : centers[node.index];
        }

        column.sort((a, b) {
          final first = dr[a].index;
          final second = dr[b].index;
          final comparison = barycenters[first].compareTo(barycenters[second]);
          return comparison == 0
              ? centers[first].compareTo(centers[second])
              : comparison;
        });
        scorer.updateCenters(layer, column, centers);
      }

      final score = scorer.score(order);
      if (score < bestScore) {
        bestScore = score;
        best = [for (final column in order) column.toList()];
      }
    }

    if (!identical(best, columns)) {
      for (var i = 0; i < columns.length; i++) {
        columns[i].setAll(0, best[i]);
      }
    }
    return true;
  }

  @override
  void refine(SankeyRuntime<V, E> dr, SankeyNodeRefinement<V> refinement) {
    if (refinementPasses <= 0 ||
        !refinement.columns.any((column) => column.length > 1)) {
      return;
    }
    var order = refinement.columns;
    var bestScore = refinement.baselineScore;
    for (var pass = 0; pass < refinementPasses && bestScore > 0; pass++) {
      var improved = false;
      for (var layer = 0; layer < order.length; layer++) {
        for (var i = 1; i < order[layer].length; i++) {
          final previous = order[layer];
          final candidate = order.toList();
          candidate[layer] = previous.toList()
            ..[i - 1] = previous[i]
            ..[i] = previous[i - 1];
          final score = refinement.evaluate(candidate);
          if (score < bestScore) {
            order = candidate;
            bestScore = score;
            improved = true;
          }
        }
      }
      if (!improved) break;
    }
  }
}
