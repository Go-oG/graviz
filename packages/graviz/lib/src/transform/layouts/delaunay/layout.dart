import 'dart:async';
import 'dart:ui';

import 'package:graviz/graviz.dart';

class DelaunayLayout<V> extends AggregateLayout<V> {
  static const double findRange = 16;
  final bool triangle;
  final Fun2<V, double> xFun;
  final Fun2<V, double> yFun;

  /// Voronoi 单元在数据坐标中的裁切范围。设置后会将裁切结果缩放到 Mark 的绘图区。
  final Rect? voronoiBounds;

  DelaunayLayout({required this.xFun, required this.yFun, this.triangle = true, this.voronoiBounds})
    : assert(voronoiBounds == null || (voronoiBounds.isFinite && !voronoiBounds.isEmpty));

  @override
  Shape buildShape(CoreMarkView view, AggregateSets<V> datas) {
    if (datas.values.isEmpty) {
      return EmptyShape();
    }
    final bounds = triangle ? null : voronoiBounds;
    final points = [
      for (final value in datas.values)
        if (bounds == null)
          value.offset
        else
          Offset(
            (value.offset.dx - bounds.left) / bounds.width * view.width,
            (value.offset.dy - bounds.top) / bounds.height * view.height,
          ),
    ];
    points.add(points.first);
    return PolygonShape(points);
  }

  @override
  FutureOr<List<AggregateSets<V>>> layout(List<V> datas) {
    final delaunay = Delaunay(datas, xFun, yFun);
    final bounds = voronoiBounds;
    if (!triangle && bounds != null) {
      return _boundedCells(delaunay, bounds).toList();
    }

    final resultList = <AggregateSets<V>>[];
    delaunay.eachShape(triangle, (points, _) {
      final values = [
        for (final point in points) AggregateValue<V>(index: point.index, value: point.value, offset: point.offset),
      ];
      resultList.add(AggregateSets(id: _stableIdOf(values), values: values));
    });
    return resultList;
  }

  Iterable<AggregateSets<V>> _boundedCells(Delaunay<V> delaunay, Rect bounds) sync* {
    final sites = delaunay.points;
    final neighbors = List.generate(sites.length, (_) => <DelaunayPoint<V>>[]);
    for (var edge = 0; edge < delaunay.halfEdges.length; edge++) {
      if (edge < delaunay.halfEdges[edge]) continue;
      final a = delaunay.triangles[edge];
      final b = delaunay.triangles[delaunay.nextHalfEdge(edge)];
      neighbors[a].add(sites[b]);
      neighbors[b].add(sites[a]);
    }

    final corners = [bounds.topLeft, bounds.topRight, bounds.bottomRight, bounds.bottomLeft];
    final seen = <Offset>{};
    for (final site in sites) {
      if (!seen.add(site.offset)) continue;
      final adjacent = neighbors[site.index];
      // 共线等退化情况可能没有三角边，此时用所有站点裁切。
      var vertices = corners;
      for (final neighbor in adjacent.isEmpty ? sites : adjacent) {
        if (neighbor.offset == site.offset) continue;
        vertices = _clipCell(vertices, site.offset, neighbor.offset);
        if (vertices.length < 3) break;
      }
      if (vertices.length < 3) continue;
      yield AggregateSets(
        id: '${site.index}',
        values: [for (final offset in vertices) AggregateValue(index: site.index, value: site.value, offset: offset)],
      );
    }
  }

  List<Offset> _clipCell(List<Offset> vertices, Offset site, Offset neighbor) {
    final normal = neighbor - site;
    final midpoint = (neighbor + site) / 2;
    double distance(Offset point) {
      final delta = point - midpoint;
      return delta.dx * normal.dx + delta.dy * normal.dy;
    }

    final result = <Offset>[];
    var start = vertices.last;
    var startDistance = distance(start);
    for (final end in vertices) {
      final endDistance = distance(end);
      if (startDistance * endDistance < 0) {
        result.add(Offset.lerp(start, end, startDistance / (startDistance - endDistance))!);
      }
      if (endDistance <= 0) result.add(end);
      start = end;
      startDistance = endDistance;
    }
    return result;
  }

  String _stableIdOf(List<AggregateValue<V>> values) {
    if (values.isEmpty) {
      return '';
    }
    final indexes = [for (final value in values) value.index]..sort();
    return indexes.join(':');
  }
}
