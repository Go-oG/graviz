import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:d4_geo/d4_geo.dart' as d4;
import 'package:flutter/painting.dart' show EdgeInsets;
import 'package:geotypes/geotypes.dart' as gt;
import 'package:graviz/graviz.dart' show RTree;

import 'geo_coord.dart';
import 'geo_parser.dart';
import 'geo_path_builder.dart';
import 'geo_polylabel.dart';
import 'geo_projection.dart';

part 'geo_polygon_index.dart';

enum GeoPartKind { points, line, polygon }

/// 地图居中标签的锚点计算策略
enum GeoLabelAnchor {
  /// 投影后的面积/长度加权几何质心（与 d3-geo 默认一致）
  centroid,

  /// 基于 Polylabel 算法的主陆地最大内切圆视觉中心（确保凹多边形与多面体标签落在区域内部）
  visualCenter,
}

/// 此消息只携带几何和投影参数 避免把图表或用户样式闭包传入后台
final class GeoProjectionJob {
  final GeoProjection projection;
  final Rect bounds;
  final EdgeInsets padding;
  final bool rewind;
  final List<GeoFeature> outline;
  final List<gt.GeometryObject?> layers;
  final Map<gt.GeometryObject?, double> margins;
  final List<GeoFeature> labels;
  final bool simplify;
  final bool buildHitIndex;
  final GeoLabelAnchor labelAnchor;

  GeoProjectionJob(
    this.projection,
    this.bounds,
    this.padding,
    this.rewind,
    this.outline,
    this.layers,
    this.margins,
    this.labels,
    this.simplify, {
    this.buildHitIndex = true,
    this.labelAnchor = GeoLabelAnchor.centroid,
  });

  static (List<GeoTileLayer>, List<Offset?>) run(GeoProjectionJob job) {
    final result = runWithTransform(job);
    return (result.$1, result.$2);
  }

  /// 执行投影并返回 `(投影图层列表, 标签锚点列表, 拟合后缩放比例, 拟合后平移偏移)`
  static (List<GeoTileLayer>, List<Offset?>, double, Offset) runWithTransform(
    GeoProjectionJob job,
  ) {
    final builder = GeoPathBuilder(
      bounds: job.bounds,
      features: job.outline,
      fitMargins: job.margins,
      packCoordinates: true,
      padding: job.padding,
      projection: job.projection,
      normalizeWinding: job.rewind,
    );
    final needLabels = job.labels.isNotEmpty;
    final projected = <GeoTileLayer>[
      for (final geometry in job.layers)
        GeoTileLayer.project(
          builder,
          geometry,
          simplify: job.simplify,
          buildHitIndex: job.buildHitIndex,
          computeCentroid: needLabels,
          computeVisualCenter:
              needLabels && job.labelAnchor == GeoLabelAnchor.visualCenter,
        ),
    ];
    if (!needLabels) {
      return (
        projected,
        const [],
        builder.fittedScale,
        builder.fittedTranslate,
      );
    }
    final layerMap = Map<gt.GeometryObject?, GeoTileLayer>.identity();
    for (var i = 0; i < job.layers.length; i++) {
      layerMap[job.layers[i]] = projected[i];
    }
    final anchors = <Offset?>[];
    for (final feature in job.labels) {
      anchors.add(
        _resolveLabelAnchor(feature, layerMap, builder, job.labelAnchor),
      );
    }
    return (projected, anchors, builder.fittedScale, builder.fittedTranslate);
  }

  static Offset? _resolveLabelAnchor(
    GeoFeature feature,
    Map<gt.GeometryObject?, GeoTileLayer> layerMap,
    GeoPathBuilder builder,
    GeoLabelAnchor mode,
  ) {
    if (feature is GeoSphere) {
      final layer = layerMap[null];
      if (layer != null) {
        return mode == GeoLabelAnchor.visualCenter
            ? (layer.visualCenter ?? layer.centroidStats?.centroid)
            : layer.centroidStats?.centroid;
      }
      return builder.centroid(feature);
    }
    final geometry = feature.geometry;
    if (geometry == null) return null;
    if (geometry is! gt.GeometryCollection) {
      final layer = layerMap[geometry];
      if (layer != null) {
        return mode == GeoLabelAnchor.visualCenter
            ? (layer.visualCenter ?? layer.centroidStats?.centroid)
            : layer.centroidStats?.centroid;
      }
      return builder.centroid(feature);
    }
    GeoCentroidStats? merged;
    Offset? bestVisualCenter;
    var bestVisualArea = 0.0;
    var allCached = true;
    void collect(gt.GeometryObject g) {
      if (!allCached) return;
      if (g is gt.GeometryCollection) {
        for (final child in g.geometries) {
          collect(child);
        }
        return;
      }
      final layer = layerMap[g];
      final stats = layer?.centroidStats;
      if (layer == null || stats == null) {
        allCached = false;
        return;
      }
      merged = merged == null ? stats : merged!.merge(stats);
      if (mode == GeoLabelAnchor.visualCenter && layer.visualCenter != null) {
        final area = stats.area2.abs();
        if (area >= bestVisualArea) {
          bestVisualArea = area;
          bestVisualCenter = layer.visualCenter;
        }
      }
    }

    collect(geometry);
    if (allCached) {
      if (mode == GeoLabelAnchor.visualCenter && bestVisualCenter != null) {
        return bestVisualCenter;
      }
      return merged?.centroid;
    }
    return builder.centroid(feature);
  }
}

/// 每个投影图层复用坐标缓冲完成绘制与命中查询
final class GeoTileLayer {
  final GeoPartKind kind;
  final List<_Block> _blocks;
  final _Index? _index;
  final _RingIndex? _ringIndex;
  final _PolygonIndex? _polygonIndex;
  final GeoCentroidStats? centroidStats;
  final Offset? visualCenter;
  Path? _coincidentBoundaryPath;
  Rect? get bounds => _index?.bounds;

  GeoTileLayer._(
    this.kind,
    this._blocks, {
    required bool buildHitIndex,
    this.centroidStats,
    this.visualCenter,
    _RingIndex? ringIndex,
  }) : _polygonIndex =
           buildHitIndex && kind == GeoPartKind.polygon && _blocks.isNotEmpty
           ? _PolygonIndex(_blocks)
           : null,
       _ringIndex = ringIndex,
       _index = _blocks.isEmpty
           ? null
           : _Index.build(_blocks, 0, _blocks.length);

  static GeoTileLayer project(
    GeoPathBuilder builder,
    gt.GeometryObject? geometry, {
    required bool simplify,
    bool buildHitIndex = true,
    bool computeCentroid = false,
    bool computeVisualCenter = false,
  }) {
    final kind = switch (geometry) {
      gt.Point() || gt.MultiPoint() => GeoPartKind.points,
      gt.LineString() || gt.MultiLineString() => GeoPartKind.line,
      _ => GeoPartKind.polygon,
    };
    final blocks = <_Block>[];

    var contour = 0;
    final buffer = Float64List(geometry is gt.Point ? 2 : 256);
    var used = 0;
    double? ringX, ringY;
    final centroid = computeCentroid ? GeoCentroidAccumulator() : null;

    void flush({bool continuing = false}) {
      if (used >= (kind == GeoPartKind.points ? 2 : 4)) {
        blocks.add(
          _Block(
            Float64List.sublistView(buffer, 0, used),
            contour,
            kind,
            simplify,
          ),
        );
      }
      if (continuing && kind != GeoPartKind.points) {
        buffer[0] = buffer[used - 2];
        buffer[1] = buffer[used - 1];
        used = 2;
      } else {
        used = 0;
      }
    }

    void append(double x, double y) {
      buffer[used++] = x;
      buffer[used++] = y;
      if (used == buffer.length) flush(continuing: true);
    }

    void onLineEnd() {
      centroid?.lineEnd();
      if (kind == GeoPartKind.polygon && ringX != null) {
        append(ringX!, ringY!);
      }
      flush();
      ringX = ringY = null;
      contour++;
    }

    void onPoint(num x, num y, [num? z]) {
      if (!x.isFinite || !y.isFinite) return;
      final px = x.toDouble();
      final py = y.toDouble();
      centroid?.point(px, py);
      if (kind == GeoPartKind.polygon && ringX == null) {
        ringX = px;
        ringY = py;
      }
      append(px, py);
    }

    builder.streamGeometry(
      geometry,
      centroid == null
          ? d4.GeoStream(lineEnd: onLineEnd, point: onPoint)
          : d4.GeoStream(
              polygonStart: centroid.polygonStart,
              polygonEnd: centroid.polygonEnd,
              lineStart: centroid.lineStart,
              lineEnd: onLineEnd,
              point: onPoint,
            ),
    );
    flush();
    _RingIndex? ringIndex;
    Offset? visualCenter;
    if (kind == GeoPartKind.polygon) {
      final ringStarts = <int>[];
      for (var start = 0; start < blocks.length;) {
        var end = start + 1;
        var ringBounds = blocks[start].bounds;
        while (end < blocks.length &&
            blocks[end].contour == blocks[start].contour) {
          ringBounds = ringBounds.expandToInclude(blocks[end++].bounds);
        }
        blocks[start]
          ..ringBounds = ringBounds
          ..ringEnd = end;
        ringStarts.add(start);
        start = end;
      }
      if (ringStarts.length > 16) {
        ringIndex = _RingIndex.build(blocks, ringStarts, 0, ringStarts.length);
      }
      if (computeVisualCenter && blocks.isNotEmpty) {
        visualCenter = _computeVisualCenter(blocks, ringStarts);
      }
    }
    return GeoTileLayer._(
      kind,
      blocks,
      buildHitIndex: buildHitIndex,
      centroidStats: centroid?.build(),
      visualCenter: visualCenter,
      ringIndex: ringIndex,
    );
  }

  static Offset? _computeVisualCenter(
    List<_Block> blocks,
    List<int> ringStarts,
  ) {
    final rings = <Float64List>[];
    for (final start in ringStarts) {
      final end = blocks[start].ringEnd;
      var totalPairs = 0;
      for (var b = start; b < end; b++) {
        final len = blocks[b].coordinates.length;
        totalPairs += b == start ? len ~/ 2 : (len ~/ 2) - 1;
      }
      if (totalPairs < 3) continue;
      final ring = Float64List(totalPairs * 2);
      var cursor = 0;
      for (var b = start; b < end; b++) {
        final block = blocks[b];
        final coords = block.coordinates;
        final ox = block.origin.dx;
        final oy = block.origin.dy;
        final lastIdx = coords.length - 2;
        final firstIdx = b == start ? 0 : 2;
        for (var i = firstIdx; i < coords.length; i += 2) {
          final polyEnd = i == lastIdx ? block.polygonEnd : null;
          ring[cursor++] = polyEnd == null ? ox + coords[i] : polyEnd.dx;
          ring[cursor++] = polyEnd == null ? oy + coords[i + 1] : polyEnd.dy;
        }
      }
      rings.add(ring);
    }
    return GeoPolylabel.compute(rings);
  }

  /// 按需计算视觉中心（允许延迟调用或复用缓存结果）
  Offset? resolveVisualCenter() {
    if (visualCenter != null) return visualCenter;
    if (kind != GeoPartKind.polygon || _blocks.isEmpty) {
      return centroidStats?.centroid;
    }
    final ringStarts = <int>[];
    for (var start = 0; start < _blocks.length;) {
      ringStarts.add(start);
      start = _blocks[start].ringEnd;
    }
    return _computeVisualCenter(_blocks, ringStarts) ?? centroidStats?.centroid;
  }

  void _visitVisible(Rect? region, bool Function(_Block block) visit) {
    if (region == null) {
      for (var i = 0; i < _blocks.length; i++) {
        if (!visit(_blocks[i])) return;
      }
    } else if (_index != null) {
      _index.visit(_blocks, region, visit);
    }
  }

  void _visitRingBlocks(Rect? region, void Function(_Block block) visit) {
    if (region != null && _ringIndex != null) {
      _ringIndex.visit(_blocks, region, visit);
      return;
    }
    for (var i = 0; i < _blocks.length;) {
      final first = _blocks[i];
      final end = first.ringEnd;
      if (region == null || _Index._touches(first.ringBounds, region)) {
        for (var j = i; j < end; j++) {
          visit(_blocks[j]);
        }
      }
      i = end;
    }
  }

  Path path({
    required double radius,
    Rect? region,
    Offset origin = Offset.zero,
    double tolerance = 0,
    Path? into,
  }) {
    final path = into ?? Path();
    var previous = -2;
    var previousContour = -1;
    final isRing = kind == GeoPartKind.polygon;
    final tol2 = tolerance * tolerance;

    void emitBlock(_Block block) {
      final skipInterior =
          isRing && region != null && !_Index._touches(block.bounds, region);
      if (isRing && previousContour != -1 && previousContour != block.contour) {
        path.close();
      }
      final coords = block.coordinates;
      final importance = block.importance;
      final stride = skipInterior ? coords.length - 2 : 2;
      final baseX = block.origin.dx - origin.dx;
      final baseY = block.origin.dy - origin.dy;
      final lastIndex = coords.length - 2;
      for (var i = 0; i < coords.length; i += stride) {
        if (importance != null && tolerance > 0 && importance[i >> 1] <= tol2) {
          continue;
        }
        final end = i == lastIndex ? block.polygonEnd : null;
        final x = end == null ? baseX + coords[i] : end.dx - origin.dx;
        final y = end == null ? baseY + coords[i + 1] : end.dy - origin.dy;
        if (kind == GeoPartKind.points) {
          path.addOval(
            Rect.fromLTRB(x - radius, y - radius, x + radius, y + radius),
          );
        } else if (i == 0) {
          if (previous + 1 != block.order || previousContour != block.contour) {
            path.moveTo(x, y);
          }
        } else {
          path.lineTo(x, y);
        }
      }

      previous = block.order;
      previousContour = block.contour;
    }

    // 同一侧完全在瓦片外的轮廓片段用两端连线保留绕数及孔洞
    if (isRing) {
      _visitRingBlocks(region, emitBlock);
    } else {
      _visitVisible(region, (block) {
        emitBlock(block);
        return true;
      });
    }
    if (isRing && previousContour != -1) path.close();
    return path;
  }

  void drawPoints(void Function(Offset, Float32List) draw, Rect? region) {
    _visitVisible(region, (block) {
      draw(block.origin, block.coordinates);
      return true;
    });
  }

  bool containsArea(Offset point) {
    final index = _polygonIndex;
    if (index == null) return false;
    final result = index.contains(point);
    if (result != null) return result;
    // 只在重合边完全抵消或环退化时使用引擎自身的边界判定
    final origin = bounds!.topLeft;
    return (_coincidentBoundaryPath ??= path(
      radius: 0,
      origin: origin,
    )).contains(point - origin);
  }

  bool hitsStroke(Offset point, double tolerance, double radius, bool fill) {
    final box = Rect.fromCircle(center: point, radius: tolerance + radius);
    final tol2 = tolerance * tolerance;
    final outer = radius + tolerance;
    final outer2 = outer * outer;
    final inner = radius - tolerance;
    final inner2 = inner > 0 ? inner * inner : 0.0;
    var hit = false;
    _visitVisible(box, (block) {
      final ox = block.origin.dx;
      final oy = block.origin.dy;
      final x = point.dx - ox;
      final y = point.dy - oy;
      final pts = block.coordinates;
      if (kind == GeoPartKind.points) {
        for (var i = 0; i < pts.length; i += 2) {
          final dx = x - pts[i];
          final dy = y - pts[i + 1];
          final d2 = dx * dx + dy * dy;
          if (d2 <= outer2 && (fill || d2 >= inner2)) {
            hit = true;
            return false;
          }
        }
      } else {
        final last = pts.length - 2;
        final polyEnd = block.polygonEnd;
        for (var i = 0; i < last; i += 2) {
          final isLastEdge = i + 2 == last && polyEnd != null;
          final bx = isLastEdge ? polyEnd.dx - ox : pts[i + 2];
          final by = isLastEdge ? polyEnd.dy - oy : pts[i + 3];
          if (_distance2(x, y, pts[i], pts[i + 1], bx, by) <= tol2) {
            hit = true;
            return false;
          }
        }
      }
      return true;
    });
    return hit;
  }
}

/// 每块保留双精度原点 局部顶点供画布直接读取
final class _Block {
  final int contour;
  late final Offset origin;
  late final Offset? polygonEnd;
  late final Float32List coordinates;
  late final Rect bounds;
  late final Float32List? importance;
  late final int order;
  late final Rect ringBounds;
  late final int ringEnd;

  _Block(List<double> source, this.contour, GeoPartKind kind, bool simplify) {
    origin = Offset(source[0], source[1]);
    // 相邻多边形块共用精确的投影端点，避免扫描线穿过浮点舍入留下的间隙
    polygonEnd = kind == GeoPartKind.polygon
        ? Offset(source[source.length - 2], source.last)
        : null;
    var left = source[0], right = left, top = source[1], bottom = top;
    coordinates = Float32List(source.length);
    for (var i = 0; i < source.length; i += 2) {
      coordinates[i] = source[i] - origin.dx;
      coordinates[i + 1] = source[i + 1] - origin.dy;
      final interior = polygonEnd != null && i < source.length - 2;
      final x = interior ? origin.dx + coordinates[i] : source[i];
      final y = interior ? origin.dy + coordinates[i + 1] : source[i + 1];
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
    }
    bounds = Rect.fromLTRB(left, top, right, bottom);
    importance = simplify && kind != GeoPartKind.points && source.length >= 6
        ? _rank(coordinates)
        : null;
  }

  // 父段误差限制子段阈值 各层级共享同一棵 Douglas-Peucker 细分树
  static Float32List _rank(Float32List coords) {
    final n = coords.length ~/ 2;
    final result = Float32List(n);
    result[0] = result[n - 1] = double.infinity;
    final stack = <(int, int, double)>[(0, n - 1, double.infinity)];
    while (stack.isNotEmpty) {
      final (a, b, limit) = stack.removeLast();
      var best = 0.0, split = a;
      for (var i = a + 1; i < b; i++) {
        final d = _distance2(
          coords[2 * i],
          coords[2 * i + 1],
          coords[2 * a],
          coords[2 * a + 1],
          coords[2 * b],
          coords[2 * b + 1],
        );
        if (d > best) {
          best = d;
          split = i;
        }
      }
      if (split != a) {
        final error = math.min(best, limit);
        result[split] = error;
        stack
          ..add((a, split, error))
          ..add((split, b, error));
      }
    }
    return result;
  }
}

double _distance2(
  double x,
  double y,
  double ax,
  double ay,
  double bx,
  double by,
) {
  final dx = bx - ax, dy = by - ay;
  final len = dx * dx + dy * dy;
  final t = len == 0
      ? 0.0
      : (((x - ax) * dx + (y - ay) * dy) / len).clamp(0.0, 1.0);
  final ex = x - ax - t * dx, ey = y - ay - t * dy;
  return ex * ex + ey * ey;
}

/// 叶节点按轮廓顺序排列 查询结果保留原始绘制顺序
final class _Index {
  final Rect bounds;
  final int start, end;
  final _Index? left, right;
  _Index(this.bounds, this.start, this.end, [this.left, this.right]);

  static _Index build(List<_Block> blocks, int start, int end) {
    if (end - start <= 8) {
      var rect = blocks[start].bounds;
      for (var i = start; i < end; i++) {
        blocks[i].order = i;
        rect = rect.expandToInclude(blocks[i].bounds);
      }
      return _Index(rect, start, end);
    }
    final mid = (start + end) ~/ 2;
    final left = build(blocks, start, mid), right = build(blocks, mid, end);
    return _Index(
      left.bounds.expandToInclude(right.bounds),
      start,
      end,
      left,
      right,
    );
  }

  bool visit(
    List<_Block> blocks,
    Rect rect,
    bool Function(_Block block) visitor,
  ) {
    if (!_touches(bounds, rect)) return true;
    if (left != null) {
      return left!.visit(blocks, rect, visitor) &&
          right!.visit(blocks, rect, visitor);
    }
    for (var i = start; i < end; i++) {
      final block = blocks[i];
      if (_touches(block.bounds, rect) && !visitor(block)) return false;
    }
    return true;
  }

  static bool _touches(Rect a, Rect b) =>
      a.left <= b.right &&
      a.right >= b.left &&
      a.top <= b.bottom &&
      a.bottom >= b.top;
}

/// 多环多边形（如千岛/群岛）的环级空间索引，避免每个瓦片线性扫描所有环
final class _RingIndex {
  final Rect bounds;
  final List<int>? starts;
  final _RingIndex? left;
  final _RingIndex? right;

  const _RingIndex(this.bounds, {this.starts, this.left, this.right});

  static _RingIndex build(
    List<_Block> blocks,
    List<int> ringStarts,
    int lo,
    int hi,
  ) {
    if (hi - lo <= 8) {
      var rect = blocks[ringStarts[lo]].ringBounds;
      for (var i = lo + 1; i < hi; i++) {
        rect = rect.expandToInclude(blocks[ringStarts[i]].ringBounds);
      }
      return _RingIndex(rect, starts: ringStarts.sublist(lo, hi));
    }
    final mid = (lo + hi) >> 1;
    final left = build(blocks, ringStarts, lo, mid);
    final right = build(blocks, ringStarts, mid, hi);
    return _RingIndex(
      left.bounds.expandToInclude(right.bounds),
      left: left,
      right: right,
    );
  }

  void visit(
    List<_Block> blocks,
    Rect region,
    void Function(_Block block) visitor,
  ) {
    if (!_Index._touches(bounds, region)) return;
    if (left != null) {
      left!.visit(blocks, region, visitor);
      right!.visit(blocks, region, visitor);
      return;
    }
    for (final start in starts!) {
      final first = blocks[start];
      if (_Index._touches(first.ringBounds, region)) {
        final end = first.ringEnd;
        for (var j = start; j < end; j++) {
          visitor(blocks[j]);
        }
      }
    }
  }
}
