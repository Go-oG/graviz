import 'dart:math' as math;

import 'package:graviz/graviz.dart' show Vertex;
import 'package:graviz_graph/graviz_graph.dart';

/// 用预估的节点中心对同一图的候选顺序评分
final class SankeyOrderScore<V, E> {
  SankeyOrderScore(this._runtime, List<List<Vertex<V>>> columns) {
    _links = [];
    for (final edge in _runtime.edgeList) {
      final link = _runtime.edgeAttr(edge);
      if (!link.value.isFinite || link.value <= 0) continue;
      _links.add(
        _Link(
          link.source.index,
          link.target.index,
          link.source.x1,
          link.target.x0,
          link.value,
        ),
      );
    }
    _links.sort((a, b) => a.left.compareTo(b.left));
    maxLinkValue = _links.fold(
      0.0,
      (maxValue, link) => math.max(maxValue, link.value),
    );
    if (_links.isNotEmpty) {
      _totalWeight = _links.fold(
        0.0,
        (sum, link) => sum + link.value / maxLinkValue,
      );
      _width = math.max(
        1.0,
        _links.map((link) => link.right).reduce(math.max) - _links.first.left,
      );
    }

    final vertices = _runtime.vertexList;
    _vertexIndex = {
      for (var i = 0; i < vertices.length; i++)
        vertices[i]: _runtime[vertices[i]].index,
    };
    final values = [
      for (final vertex in vertices) _positiveValue(_runtime[vertex].value),
    ];
    final maxValue = values.fold(0.0, math.max);
    final heights = [
      for (final value in values) maxValue > 0 ? value / maxValue : 0.0,
    ];
    final totals = [
      for (final column in columns)
        column.fold(0.0, (sum, node) => sum + heights[_vertexIndex[node]!]),
    ];
    // 在单位高度内按同一比例估算节点高度，剩余空间均分给列的两端和节点间距。
    final scale = 1 / (totals.fold(0.0, math.max) + 1);
    _heights = [for (final height in heights) height * scale];
    _gaps = [
      for (var i = 0; i < columns.length; i++)
        (1 - totals[i] * scale) / (columns[i].length + 1),
    ];
  }

  final SankeyRuntime<V, E> _runtime;

  late final Map<Vertex<V>, int> _vertexIndex;
  late final List<_Link> _links;
  late final List<double> _heights;
  late final List<double> _gaps;
  late final double _width;
  late final double _totalWeight;
  late final double maxLinkValue;

  bool get hasLinks => _links.isNotEmpty;

  List<double> centersFor(List<List<Vertex<V>>> order) {
    final centers = List<double>.filled(_heights.length, 0);
    for (var layer = 0; layer < order.length; layer++) {
      updateCenters(layer, order[layer], centers);
    }
    return centers;
  }

  void updateCenters(int layer, List<Vertex<V>> column, List<double> centers) {
    final gap = _gaps[layer];
    var top = gap;
    final indices = _vertexIndex;
    for (final vertex in column) {
      final node = indices[vertex]!;
      final height = _heights[node];
      centers[node] = top + height / 2;
      top += height + gap;
    }
  }

  double score(List<List<Vertex<V>>> order) {
    if (!hasLinks) return 0;
    final centers = centersFor(order);
    var crossings = 0;
    var deviation = 0.0;
    for (var i = 0; i < _links.length; i++) {
      final link = _links[i];
      final vertical = (centers[link.from] - centers[link.to]).abs();
      if (vertical > 0) {
        deviation +=
            (link.value / maxLinkValue) *
            vertical /
            (vertical + (link.right - link.left) / _width);
      }

      // 横向范围不重叠的边不会交叉。交叉按连接两端节点中心的线段估算。
      for (var j = i + 1; j < _links.length; j++) {
        final other = _links[j];
        if (other.left >= link.right) break;
        if (_straddles(link, other, centers) &&
            _straddles(other, link, centers)) {
          crossings++;
        }
      }
    }
    // 倾斜代价最多为 0.5，确保少一次交叉的顺序总是更优。
    return crossings + 0.5 * deviation / _totalWeight;
  }
}

double _positiveValue(double value) => value.isFinite && value > 0 ? value : 0;

bool _straddles(_Link a, _Link b, List<double> centers) {
  final y = centers[a.from];
  final dx = a.x1 - a.x0;
  final dy = centers[a.to] - y;
  final first = dx * (centers[b.from] - y) - dy * (b.x0 - a.x0);
  final second = dx * (centers[b.to] - y) - dy * (b.x1 - a.x0);
  return (first < 0 && second > 0) || (first > 0 && second < 0);
}

final class _Link {
  _Link(this.from, this.to, this.x0, this.x1, this.value)
    : left = math.min(x0, x1),
      right = math.max(x0, x1);

  final int from, to;
  final double x0, x1, left, right, value;
}
