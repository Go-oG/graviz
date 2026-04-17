import 'dart:math' as math;
import 'dart:typed_data' show Uint16List;
import 'dart:ui';

import 'package:dts/dts.dart' show Polygon;
import 'package:flutter/foundation.dart';
import 'package:graviz/graviz.dart' hide Polygon;

///基础顶点图形绘制，用于绘制多边形(封闭或非封闭)
/// 封闭图形时[_vertexList] 第一个和最后一个必须相等
/// 不支持smooth
abstract class VertexShape extends Shape with ShapeMixin {
  List<Offset>? _cachedVertexList;
  List<_VertexSegment>? _cachedVertexSegments;
  Pair<PointMode, Float32List>? _cachedDrawData;
  Float32List? _animationPoints;
  Float32List? _animationDashPoints;
  final List<double> _animationDashCoords = <double>[];
  List<double>? _validatedDash;

  List<Offset> get _vertexList => _cachedVertexList ??= _buildVertexList();

  List<_VertexSegment> get _vertexSegments => _cachedVertexSegments ??= _initSegments();

  Pair<PointMode, Float32List> get _drawData => _cachedDrawData ??= _initDrawData();

  double get totalLength => _computeTotalLength();

  VertexShape({super.dash});

  Iterable<Offset> get vertexList => _vertexList;

  /// 自定义子类可能重写插值或绘制语义，仅为内置顶点图形启用几何复用
  bool get _usesVertexGeometry =>
      runtimeType == PolygonShape ||
      runtimeType == TriangleShape ||
      runtimeType == PrismShape ||
      runtimeType == PositiveShape ||
      runtimeType == StarShape ||
      runtimeType == FunnelShape;

  /// 内置顶点图形在纯填充时无自重叠，可安全内联透明度以省去离屏 saveLayer
  @override
  bool canInlineAlphaStyle(PaintStyle style) =>
      _usesVertexGeometry &&
      fillStyleFilter == null &&
      strokeStyleFilter == null &&
      style.canInlineAlpha &&
      !style.canDrawStroke;

  List<Offset> _buildVertexList() {
    return List<Offset>.unmodifiable(onBuildVertex());
  }

  @override
  Path? Function(double) prepareLerp(covariant VertexShape end) {
    if (_vertexList.length == end._vertexList.length) {
      if (!_usesVertexGeometry) {
        return super.prepareLerp(end);
      }
      final path = Path();
      return (t) => _lerpVertices(end, t, path);
    }
    final morph = preparePathMorph(end);
    return (t) => morph?.lerp(t, _isClosed && end._isClosed);
  }

  @override
  Path? lerp(covariant VertexShape end, double t) {
    if (identical(this, end)) {
      return null;
    }
    final beginList = _vertexList;
    final endList = end._vertexList;
    if (beginList.length != endList.length) {
      return PathMorph.fromSegments(segments, end.segments).lerp(t, _isClosed && end._isClosed);
    }
    if (beginList.isEmpty) {
      return null;
    }
    return _lerpVertices(end, t, Path());
  }

  /// 同一段动画复用路径，并直接插值坐标以避免逐顶点创建临时点
  Path? _lerpVertices(VertexShape end, double t, Path path) {
    final beginList = _vertexList;
    final endList = end._vertexList;
    if (identical(this, end) || beginList.isEmpty) {
      return null;
    }
    path.reset();
    final b0 = beginList[0];
    final e0 = endList[0];
    path.moveTo(b0.dx + (e0.dx - b0.dx) * t, b0.dy + (e0.dy - b0.dy) * t);
    for (var i = 1; i < beginList.length; i++) {
      final b = beginList[i];
      final e = endList[i];
      path.lineTo(b.dx + (e.dx - b.dx) * t, b.dy + (e.dy - b.dy) * t);
    }
    if (endList.first == endList.last) {
      path.close();
    }
    return path;
  }

  @override
  bool hasSameMorphGeometry(Shape end) =>
      end is VertexShape &&
      _usesVertexGeometry &&
      runtimeType == end.runtimeType &&
      listEquals(_vertexList, end._vertexList) &&
      listEquals(dash, end.dash);

  @override
  Rect? morphBoundsTo(Shape end) => _usesVertexGeometry && end is VertexShape && runtimeType == end.runtimeType
      ? boundary.asRect.expandToInclude(end.boundary.asRect)
      : null;

  bool get _isClosed => _vertexList.length > 1 && _vertexList.first == _vertexList.last;

  List<_VertexSegment> _initSegments() {
    final list = _vertexList;
    final count = list.length - 1;
    if (count <= 0) {
      return const [];
    }
    double startLen = 0;
    return List<_VertexSegment>.generate(count, (i) {
      final start = list[i];
      final end = list[i + 1];
      final dx = end.dx - start.dx;
      final dy = end.dy - start.dy;
      final length = math.sqrt(dx * dx + dy * dy);
      final endLen = startLen + length;
      final seg = _VertexSegment(start, end, startLen, endLen, length);
      startLen = endLen;
      return seg;
    }, growable: false);
  }

  double _computeTotalLength() {
    final segs = _vertexSegments;
    if (segs.isEmpty) {
      return 0;
    }
    return segs.last.endLen;
  }

  Pair<PointMode, Float32List> _initDrawData() {
    if (dash.isEmpty) {
      return Pair(PointMode.polygon, ShapeHelper.encodePoints(_vertexList));
    }
    return Pair(PointMode.lines, PathHelper.buildDashPolygon(_vertexList, dash));
  }

  @override
  bool contains(Offset point, {double accuracy = 1e-9}) {
    final list = _vertexList;
    if (list.isEmpty) {
      return false;
    }
    // 先做 O(1) 包围盒快速拒绝，避免未命中图形构建边列表或填充路径
    if (!boundary.contains(point, accuracy: accuracy)) {
      return false;
    }
    // 直接按顶点做标量线段命中，避免触发 _initSegments 与 SegmentLine 分配
    for (var i = 0; i < list.length - 1; i++) {
      if (ContainsUtil.pointOnSegment(point, list[i], list[i + 1], epsilon: accuracy)) {
        return true;
      }
    }
    return _closedFillPath?.contains(point) ?? false;
  }

  @override
  Path? getPath() {
    if (isClosed) {
      return _closedFillPath;
    }
    if (!pathVar.hasValue) {
      final list = _vertexList;
      pathVar.value = list.isEmpty ? null : (Path()..addPolygon(list, false));
    }
    return pathVar.value;
  }

  @override
  Boundary onBoundary() {
    final list = _vertexList;
    if (list.isEmpty) {
      return Boundary.zero;
    }
    var minX = list[0].dx;
    var maxX = minX;
    var minY = list[0].dy;
    var maxY = minY;
    for (var i = 1; i < list.length; i++) {
      final p = list[i];
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    return RectBoundary.fromRect(Rect.fromLTRB(minX, minY, maxX, maxY));
  }

  @override
  List<Curve> onBuildSegments() {
    final list = _vertexList;
    if (list.length < 2) {
      return const [];
    }
    return List<Curve>.generate(
      list.length - 1,
      (i) => CurveUtil.ofLine(list[i], list[i + 1]),
      growable: false,
    );
  }

  List<Offset>? _polygonVertices;

  List<Offset> get _normalizedVertices {
    if (_polygonVertices != null) {
      return _polygonVertices!;
    }
    final list = _vertexList;
    final result = <Offset>[];
    for (var i = 0; i < list.length; i++) {
      final point = list[i];
      if (!point.dx.isFinite || !point.dy.isFinite) {
        return _polygonVertices = const [];
      }
      if (result.isEmpty || result.last != point) {
        result.add(point);
      }
    }
    while (result.length > 1 && result.last == result.first) {
      result.removeLast();
    }
    if (result.length < 3 || !_hasAtLeastThreeDistinctPoints(result)) {
      return _polygonVertices = const [];
    }
    return _polygonVertices = result;
  }

  static bool _hasAtLeastThreeDistinctPoints(List<Offset> points) {
    final first = points[0];
    Offset? second;
    for (var i = 1; i < points.length; i++) {
      final p = points[i];
      if (p == first) {
        continue;
      }
      if (second == null) {
        second = p;
      } else if (p != second) {
        return true;
      }
    }
    return false;
  }

  Polygon? _geometry;

  Polygon get geometry {
    if (_geometry != null) {
      return _geometry!;
    }
    final points = _normalizedVertices;
    return _geometry = points.isEmpty ? geomFactory.createPolygon() : geomFactory.createPolygon5(points);
  }

  bool _fillPathResolved = false;
  Path? _fillPath;

  Path? get _closedFillPath {
    if (_fillPathResolved) {
      return _fillPath;
    }
    _fillPathResolved = true;
    if (!isClosed) {
      return null;
    }
    final points = _normalizedVertices;
    if (points.isEmpty) {
      return null;
    }
    return _fillPath = Path()..addPolygon(points, true);
  }

  @nonVirtual
  @override
  void onDraw(Canvas2 canvas, Boundary? viewport, PaintStyle style, double animateT) {
    final pathGrowActive = _isPathGrowActive;
    final growStrokeActive = pathGrowActive && style.canDrawStroke && _canDrawStroke;
    if (style.canDrawArea && isClosed && !growStrokeActive) {
      onDrawArea(canvas, getFillPaint(style));
    }
    if (style.canDrawStroke && _canDrawStroke) {
      final paint = getStrokePaint(style);
      if (pathGrowActive) {
        _drawAnimationStroke(canvas, paint, animateT);
      } else {
        onDrawStroke(canvas, paint);
      }
    }
  }

  bool get _isPathGrowActive {
    final t = animationT;
    return t != null && t < 1;
  }

  bool get _canDrawStroke {
    final width = pathWidth;
    return width == null || width > 0;
  }

  void _drawAnimationStroke(Canvas2 canvas, Paint paint, double t) {
    if (t <= 0 || totalLength <= 0) {
      return;
    }
    if (dash.isEmpty) {
      _drawAnimationLine(canvas, paint, t);
    } else {
      _drawAnimationDashLine(canvas, paint, t);
    }
  }

  void _drawAnimationLine(Canvas2 canvas, Paint paint, double t) {
    final segs = _vertexSegments;
    if (segs.isEmpty) {
      return;
    }
    final len = totalLength * t;
    if (len <= 0) {
      return;
    }
    // 二分查找满足 seg.startLen < len 的可见边数（单次定位替代双遍扫描）
    var low = 0;
    var high = segs.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (segs[mid].startLen < len) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    final visibleSegs = low;
    if (visibleSegs == 0) {
      return;
    }

    final floatCount = visibleSegs * 4;
    var points = _animationPoints;
    if (points == null || points.length != floatCount) {
      points = _animationPoints = Float32List(floatCount);
    }
    int offset = 0;
    final lastIdx = visibleSegs - 1;
    for (var i = 0; i < lastIdx; i++) {
      final seg = segs[i];
      points[offset] = seg.start.dx;
      points[offset + 1] = seg.start.dy;
      points[offset + 2] = seg.end.dx;
      points[offset + 3] = seg.end.dy;
      offset += 4;
    }
    final lastSeg = segs[lastIdx];
    points[offset] = lastSeg.start.dx;
    points[offset + 1] = lastSeg.start.dy;
    if (len >= lastSeg.endLen || lastSeg.length <= 0) {
      points[offset + 2] = lastSeg.end.dx;
      points[offset + 3] = lastSeg.end.dy;
    } else {
      final ratio = (len - lastSeg.startLen) / lastSeg.length;
      points[offset + 2] = lastSeg.start.dx + (lastSeg.end.dx - lastSeg.start.dx) * ratio;
      points[offset + 3] = lastSeg.start.dy + (lastSeg.end.dy - lastSeg.start.dy) * ratio;
    }
    canvas.drawRawPoints(PointMode.lines, points, paint);
  }

  void _ensureDashValid() {
    if (identical(_validatedDash, dash)) {
      return;
    }
    for (var i = 0; i < dash.length; i++) {
      final d = dash[i];
      if (d <= 0 || !d.isFinite) {
        throw ArgumentError.value(dash, 'dash', 'must contain positive finite values');
      }
    }
    _validatedDash = dash;
  }

  void _drawAnimationDashLine(Canvas2 canvas, Paint paint, double t) {
    final segs = _vertexSegments;
    if (segs.isEmpty || dash.isEmpty) {
      return;
    }
    _ensureDashValid();
    final len = totalLength * t;
    if (len <= 0) {
      return;
    }
    const precision = 1e-8;
    final coords = _animationDashCoords..clear();
    var dashIdx = 0;
    var remaining = dash[0];
    final dashCount = dash.length;

    for (var i = 0; i < segs.length; i++) {
      final seg = segs[i];
      if (len <= seg.startLen) {
        break;
      }
      final segLen = seg.length;
      if (segLen <= 0) {
        continue;
      }
      final maxCursor = len >= seg.endLen ? segLen : (len - seg.startLen);
      final sx = seg.start.dx;
      final sy = seg.start.dy;
      final dx = seg.end.dx - sx;
      final dy = seg.end.dy - sy;
      final invLen = 1.0 / segLen;
      double cursor = 0;
      while (cursor < maxCursor) {
        final drawLen = math.min(remaining, maxCursor - cursor);
        if (drawLen <= precision) {
          break;
        }
        if (dashIdx.isEven) {
          final t0 = cursor * invLen;
          final t1 = (cursor + drawLen) * invLen;
          coords
            ..add(sx + dx * t0)
            ..add(sy + dy * t0)
            ..add(sx + dx * t1)
            ..add(sy + dy * t1);
        }
        cursor += drawLen;
        if (remaining - drawLen > precision) {
          remaining -= drawLen;
        } else {
          dashIdx = (dashIdx + 1) % dashCount;
          remaining = dash[dashIdx];
        }
      }
      if (len < seg.endLen) {
        break;
      }
    }

    final count = coords.length;
    if (count == 0) {
      return;
    }
    var points = _animationDashPoints;
    if (points == null || points.length != count) {
      points = _animationDashPoints = Float32List(count);
    }
    for (var i = 0; i < count; i++) {
      points[i] = coords[i];
    }
    canvas.drawRawPoints(PointMode.lines, points, paint);
  }

  @protected
  void onDrawArea(Canvas2 canvas, Paint paint) {
    final cv = closeVertices;
    if (cv != null) {
      canvas.drawVertices(cv, BlendMode.src, paint);
      return;
    }
    final fillPath = _closedFillPath;
    if (fillPath != null) {
      canvas.drawPath(fillPath, paint);
    }
  }

  @protected
  void onDrawStroke(Canvas2 canvas, Paint paint) {
    final dd = _drawData;
    canvas.drawRawPoints(dd.first, dd.second, paint);
  }

  bool get isClosed => _vertexList.length > 3 && _vertexList.first == _vertexList.last;

  @override
  bool get supportsMorphFill => isClosed;

  Vertices? _closeVertices;
  bool _closeVerticesResolved = false;

  Vertices? get closeVertices {
    if (_closeVerticesResolved) {
      return _closeVertices;
    }
    _closeVerticesResolved = true;
    if (!isClosed) {
      return null;
    }
    final points = _normalizedVertices;
    if (points.isEmpty) {
      return null;
    }
    if (points.length == 3 || ShapeHelper.isSimpleConvex(points)) {
      // 凸多边形必为简单有效多边形，直接以 triangleFan 上传 N 顶点，跳过 JTS isValid 与 Earcut
      return _closeVertices = Vertices.raw(VertexMode.triangleFan, ShapeHelper.encodePoints(points));
    }
    if (this is StarShape && runtimeType == StarShape) {
      final star = this as StarShape;
      if (star.N >= 3 &&
          star.or > 0 &&
          star.ir > 0 &&
          star.or.isFinite &&
          star.ir.isFinite &&
          star.center.isFinite &&
          points.length == 2 * star.N) {
        final count = points.length;
        final positions = Float32List((count + 2) * 2);
        positions[0] = star.center.dx;
        positions[1] = star.center.dy;
        var out = 2;
        for (var i = 0; i < count; i++) {
          positions[out++] = points[i].dx;
          positions[out++] = points[i].dy;
        }
        positions[out++] = points[0].dx;
        positions[out] = points[0].dy;
        return _closeVertices = Vertices.raw(VertexMode.triangleFan, positions);
      }
    }
    try {
      final polygon = geometry;
      if (polygon.isEmpty() || !polygon.isValid()) {
        return null;
      }
      final n = points.length;
      final data = Float64List(n * 2);
      for (var i = 0; i < n; i++) {
        data[i * 2] = points[i].dx;
        data[i * 2 + 1] = points[i].dy;
      }
      final indices = Earcut().earcutOf(data);
      if (indices.isEmpty) {
        return null;
      }
      if (n <= 65535) {
        final positions = Float32List(n * 2);
        for (var i = 0; i < n; i++) {
          positions[i * 2] = points[i].dx;
          positions[i * 2 + 1] = points[i].dy;
        }
        return _closeVertices = Vertices.raw(
          VertexMode.triangles,
          positions,
          indices: Uint16List.fromList(indices),
        );
      }
      final expanded = Float32List(indices.length * 2);
      for (var i = 0; i < indices.length; i++) {
        final p = points[indices[i]];
        expanded[i * 2] = p.dx;
        expanded[i * 2 + 1] = p.dy;
      }
      return _closeVertices = Vertices.raw(VertexMode.triangles, expanded);
    } catch (_) {
      return null;
    }
  }

  @override
  void rebuild() {
    _cachedVertexList = null;
    _cachedVertexSegments = null;
    _cachedDrawData = null;
    _animationPoints = null;
    _animationDashPoints = null;
    _animationDashCoords.clear();
    _validatedDash = null;
    _polygonVertices = null;
    _geometry = null;
    _closeVertices?.dispose();
    _closeVertices = null;
    _closeVerticesResolved = false;
    _fillPath = null;
    _fillPathResolved = false;
    super.rebuild();
  }

  @override
  void dispose() {
    _closeVertices?.dispose();
    _closeVertices = null;
    _closeVerticesResolved = false;
    _cachedVertexList = null;
    _cachedVertexSegments = null;
    _cachedDrawData = null;
    _animationPoints = null;
    _animationDashPoints = null;
    _animationDashCoords.clear();
    _validatedDash = null;
    _polygonVertices = null;
    _geometry = null;
    _fillPath = null;
    _fillPathResolved = false;
    super.dispose();
  }

  @override
  void onDashChanged() {
    // 虚线变化不影响填充三角化，仅清理描边数据并更新动画版本
    _cachedDrawData = null;
    _animationDashPoints = null;
    _animationDashCoords.clear();
    _validatedDash = null;
    super.rebuild();
  }

  ///返回所有顶点
  ///如果是封闭的则第一个应该等于最后一个
  @protected
  List<Offset> onBuildVertex();
}

final class _VertexSegment {
  final Offset start;
  final Offset end;
  final double startLen;
  final double endLen;
  final double length;

  _VertexSegment(this.start, this.end, this.startLen, this.endLen, this.length);
}

class PolygonShape extends VertexShape {
  final List<Offset> points;

  PolygonShape(this.points, {super.dash});

  @override
  List<Offset> onBuildVertex() => points;
}
