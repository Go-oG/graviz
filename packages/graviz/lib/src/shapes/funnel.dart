import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class FunnelShapeSpec extends ShapeSpec {
  final bool collapseLast;

  const FunnelShapeSpec({this.collapseLast = false}) : super('funnel');

  @override
  FutureOr<Shape> build(MarkView<Mark<dynamic>> view, ShapeDesc desc) async {
    final v = await _funnelShape(view, desc, collapseLast: collapseLast);
    return v ?? EmptyShape();
  }
}

FutureOr<Shape?> funnelShape(MarkView view, ShapeSpec type, ShapeDesc desc) {
  return _funnelShape(view, desc);
}

ShapeBuilder funnelShapeBuilder({bool collapseLast = true}) {
  return (view, type, desc) {
    return _funnelShape(view, desc, collapseLast: collapseLast);
  };
}

FutureOr<Shape?> _funnelShape(MarkView view, ShapeDesc desc, {bool collapseLast = false}) {
  final currentRect = desc.boundary.asRect;
  final previousRect = _funnelNeighborRect(view, desc.element, -1);
  final nextRect = _funnelNeighborRect(view, desc.element, 1);
  return FunnelShape.fromRects(
    current: currentRect,
    previous: previousRect,
    next: nextRect,
    collapseLast: collapseLast,
    dash: desc.dash,
  );
}

class FunnelShape extends PolygonShape {
  FunnelShape({
    required List<Offset> points,
    List<Offset>? previousPoints,
    List<Offset>? nextPoints,
    bool collapseLast = true,
    super.dash,
  }) : super(_pointsOf(points, previousPoints: previousPoints, nextPoints: nextPoints, collapseLast: collapseLast));

  FunnelShape.fromRects({required Rect current, Rect? previous, Rect? next, bool collapseLast = true, super.dash})
    : super(
        _pointsOf(
          _rectPoints(current),
          previousPoints: previous == null ? null : _rectPoints(previous),
          nextPoints: next == null ? null : _rectPoints(next),
          collapseLast: collapseLast,
        ),
      );

  static List<Offset> _pointsOf(
    List<Offset> points, {
    List<Offset>? previousPoints,
    List<Offset>? nextPoints,
    bool collapseLast = true,
  }) {
    if (points.length != 4) {
      throw ArgumentError.value(points.length, 'points.length', 'must be 4');
    }
    if (previousPoints != null && previousPoints.length != 4) {
      throw ArgumentError.value(previousPoints.length, 'previousPoints.length', 'must be 4');
    }
    if (nextPoints != null && nextPoints.length != 4) {
      throw ArgumentError.value(nextPoints.length, 'nextPoints.length', 'must be 4');
    }

    final result = List<Offset>.from(points, growable: true);
    _FunnelEdge? previousEdge;
    _FunnelEdge? nextEdge;
    if (previousPoints != null) {
      previousEdge = _adjacentEdge(result, previousPoints);
      if (previousEdge != null && _currentEdgeIsLarger(result, previousPoints, previousEdge)) {
        _applyEdge(result, previousPoints, previousEdge);
      }
    }
    if (nextPoints != null) {
      nextEdge = _adjacentEdge(result, nextPoints);
      if (nextEdge != null && _currentEdgeIsLarger(result, nextPoints, nextEdge)) {
        _applyEdge(result, nextPoints, nextEdge);
      }
    }
    if (collapseLast &&
        previousEdge == null &&
        nextEdge != null &&
        nextPoints != null &&
        _openEdgeIsSmaller(result, nextPoints, nextEdge)) {
      _collapseOpenEdge(result, nextEdge);
    }
    if (collapseLast &&
        nextEdge == null &&
        previousEdge != null &&
        previousPoints != null &&
        _openEdgeIsSmaller(result, previousPoints, previousEdge)) {
      _collapseOpenEdge(result, previousEdge);
    }
    result.add(result.first);
    return result;
  }

  static bool _openEdgeIsSmaller(List<Offset> current, List<Offset> adjacent, _FunnelEdge adjacentEdge) {
    final openEdge = adjacentEdge.opposite;
    return _edgeLength(current, openEdge) < _edgeLength(adjacent, openEdge);
  }

  static bool _currentEdgeIsLarger(List<Offset> current, List<Offset> adjacent, _FunnelEdge adjacentEdge) {
    return _edgeLength(current, adjacentEdge) > _edgeLength(adjacent, adjacentEdge.opposite);
  }

  static _FunnelEdge? _adjacentEdge(List<Offset> current, List<Offset> adjacent) {
    final currentBounds = BoundsUtil.pointsBounds(current);
    final adjacentBounds = BoundsUtil.pointsBounds(adjacent);
    if (currentBounds == null || adjacentBounds == null) {
      return null;
    }

    final dx = adjacentBounds.center.dx - currentBounds.center.dx;
    final dy = adjacentBounds.center.dy - currentBounds.center.dy;
    if (dy.abs() >= dx.abs()) {
      return dy >= 0 ? _FunnelEdge.bottom : _FunnelEdge.top;
    }
    return dx >= 0 ? _FunnelEdge.right : _FunnelEdge.left;
  }

  static _FunnelEdge _applyEdge(List<Offset> current, List<Offset> adjacent, _FunnelEdge edge) {
    if (edge == _FunnelEdge.top || edge == _FunnelEdge.bottom) {
      return _applyVerticalAdjacentEdge(current, adjacent, adjacentBelow: edge == _FunnelEdge.bottom);
    }
    return _applyHorizontalAdjacentEdge(current, adjacent, adjacentRight: edge == _FunnelEdge.right);
  }

  static _FunnelEdge _applyVerticalAdjacentEdge(
    List<Offset> current,
    List<Offset> adjacent, {
    required bool adjacentBelow,
  }) {
    if (adjacentBelow) {
      final y = current[2].dy;
      current[2] = Offset(adjacent[1].dx, y);
      current[3] = Offset(adjacent[0].dx, y);
      return _FunnelEdge.bottom;
    }

    final y = current[0].dy;
    current[0] = Offset(adjacent[3].dx, y);
    current[1] = Offset(adjacent[2].dx, y);
    return _FunnelEdge.top;
  }

  static _FunnelEdge _applyHorizontalAdjacentEdge(
    List<Offset> current,
    List<Offset> adjacent, {
    required bool adjacentRight,
  }) {
    if (adjacentRight) {
      final x = current[1].dx;
      current[1] = Offset(x, adjacent[0].dy);
      current[2] = Offset(x, adjacent[3].dy);
      return _FunnelEdge.right;
    }

    final x = current[0].dx;
    current[0] = Offset(x, adjacent[1].dy);
    current[3] = Offset(x, adjacent[2].dy);
    return _FunnelEdge.left;
  }

  static void _collapseOpenEdge(List<Offset> current, _FunnelEdge adjacentEdge) {
    final openEdge = adjacentEdge.opposite;
    final center = _edgeCenter(current, openEdge);
    _setEdge(current, openEdge, center, center);
  }

  static double _edgeLength(List<Offset> points, _FunnelEdge edge) {
    final (a, b) = _edgeIndexes(edge);
    return (points[a] - points[b]).distance;
  }

  static Offset _edgeCenter(List<Offset> points, _FunnelEdge edge) {
    final (a, b) = _edgeIndexes(edge);
    return Offset.lerp(points[a], points[b], 0.5)!;
  }

  static void _setEdge(List<Offset> points, _FunnelEdge edge, Offset start, Offset end) {
    final (a, b) = _edgeIndexes(edge);
    points[a] = start;
    points[b] = end;
  }

  static (int, int) _edgeIndexes(_FunnelEdge edge) {
    return switch (edge) {
      _FunnelEdge.top => (0, 1),
      _FunnelEdge.right => (1, 2),
      _FunnelEdge.bottom => (2, 3),
      _FunnelEdge.left => (3, 0),
    };
  }

  static List<Offset> _rectPoints(Rect rect) {
    return [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft];
  }
}

enum _FunnelEdge {
  top,
  right,
  bottom,
  left;

  _FunnelEdge get opposite {
    return switch (this) {
      top => bottom,
      right => left,
      bottom => top,
      left => right,
    };
  }
}

Rect? _funnelNeighborRect(MarkView view, MarkElement? element, int offset) {
  if (element is! LeafElement) {
    return null;
  }

  final series = element.datum.rowDimData(Dim.series);
  final nodes = <_FunnelNodeRect>[];
  for (final node in view.context.dataManager.markNodes(view.mark)) {
    if (node.datum.rowDimData(Dim.series) != series) {
      continue;
    }
    final attr = node.attr;
    if (attr is! NormalizedRectAttr) {
      continue;
    }
    final rect = _intervalRect(view, attr);
    if (rect == null) {
      continue;
    }
    nodes.add(_FunnelNodeRect(node, rect));
  }
  if (nodes.length <= 1) {
    return null;
  }

  _sortByVisualOrder(nodes);
  final currentIndex = nodes.indexWhere(
    (item) => identical(item.node, element) || item.node.datum.id == element.datum.id,
  );
  final neighborIndex = currentIndex + offset;
  if (currentIndex < 0 || neighborIndex < 0 || neighborIndex >= nodes.length) {
    return null;
  }
  return nodes[neighborIndex].rect;
}

void _sortByVisualOrder(List<_FunnelNodeRect> nodes) {
  final bounds = BoundsUtil.pointsBounds(nodes.map((node) => node.rect.center).toList());
  if (bounds == null || bounds.height >= bounds.width) {
    nodes.sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
    return;
  }
  nodes.sort((a, b) => a.rect.center.dx.compareTo(b.rect.center.dx));
}

Rect? _intervalRect(MarkView view, NormalizedRectAttr attr) {
  final coord = view.coord;
  final xBinding = view.xBinding;
  final yBinding = view.yBinding;
  if (xBinding == null || yBinding == null) {
    return null;
  }

  final points = [
    coord.pixelPosOf(xBinding, attr.left, yBinding, attr.top),
    coord.pixelPosOf(xBinding, attr.right, yBinding, attr.top),
    coord.pixelPosOf(xBinding, attr.right, yBinding, attr.bottom),
    coord.pixelPosOf(xBinding, attr.left, yBinding, attr.bottom),
  ];
  return BoundsUtil.pointsBounds(points);
}

final class _FunnelNodeRect {
  final LeafElement node;
  final Rect rect;

  const _FunnelNodeRect(this.node, this.rect);
}
