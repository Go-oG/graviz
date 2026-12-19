import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:d4_geo/d4_geo.dart' as d4;
import 'package:geotypes/geotypes.dart' as gt;

/// 将地理坐标连续存放 每段记录它之前和之后的球面流事件
final class GeoCoord {
  static const _points = 0,
      _lineStart = 1,
      _lineEnd = 2,
      _areaStart = 3,
      _areaEnd = 4,
      _sphere = 5;
  static final _normalizedCache = Expando<GeoCoord>('geoCoordNormalized');
  static final _rawCache = Expando<GeoCoord>('geoCoordRaw');

  final Float64List coord;
  final Int32List _commands;

  GeoCoord._(this.coord, this._commands);

  /// 直接从 geotypes 几何对象构建紧凑坐标流并按弱引用缓存，彻底跳过 geometry.toJson() 中间态
  static GeoCoord ofGeometry(
    gt.GeometryObject geometry, {
    required bool normalizeWinding,
  }) {
    final cache = normalizeWinding ? _normalizedCache : _rawCache;
    final cached = cache[geometry];
    if (cached != null) return cached;
    final built = GeoCoord.fromGeometryObject(
      geometry,
      normalizeWinding: normalizeWinding,
    );
    cache[geometry] = built;
    return built;
  }

  factory GeoCoord.fromGeometryObject(
    gt.GeometryObject geometry, {
    bool normalizeWinding = true,
  }) {
    final coordinates = <double>[];
    final commands = <int>[];
    var last = 0;

    void endPoints() {
      if (last == coordinates.length) return;
      last = coordinates.length;
      commands
        ..add(_points)
        ..add(last);
    }

    void event(int command) {
      endPoints();
      commands.add(command);
    }

    void addRing(List<gt.Position> ring, bool exterior) {
      if (ring.isEmpty) return;
      final reverse = normalizeWinding && _shouldReverseRing(ring, exterior);
      final closedDuplicate =
          ring.length > 1 &&
          ring.first.lng == ring.last.lng &&
          ring.first.lat == ring.last.lat;
      final count = closedDuplicate ? ring.length - 1 : ring.length;
      if (count <= 0) return;
      event(_lineStart);
      if (reverse) {
        final start = closedDuplicate ? ring.length - 1 : ring.length - 1;
        final end = closedDuplicate ? 1 : 0;
        for (var i = start; i >= end; i--) {
          final p = ring[i];
          coordinates
            ..add(p.lng.toDouble())
            ..add(p.lat.toDouble());
        }
      } else {
        for (var i = 0; i < count; i++) {
          final p = ring[i];
          coordinates
            ..add(p.lng.toDouble())
            ..add(p.lat.toDouble());
        }
      }
      event(_lineEnd);
    }

    void addPolygon(List<List<gt.Position>> rings) {
      if (rings.isEmpty) return;
      event(_areaStart);
      for (var i = 0; i < rings.length; i++) {
        addRing(rings[i], i == 0);
      }
      event(_areaEnd);
    }

    void addLine(List<gt.Position> line) {
      if (line.isEmpty) return;
      event(_lineStart);
      for (var i = 0; i < line.length; i++) {
        final p = line[i];
        coordinates
          ..add(p.lng.toDouble())
          ..add(p.lat.toDouble());
      }
      event(_lineEnd);
    }

    void visit(gt.GeometryObject obj) {
      switch (obj) {
        case gt.Point point:
          coordinates
            ..add(point.coordinates.lng.toDouble())
            ..add(point.coordinates.lat.toDouble());
        case gt.MultiPoint points:
          for (final p in points.coordinates) {
            coordinates
              ..add(p.lng.toDouble())
              ..add(p.lat.toDouble());
          }
        case gt.LineString line:
          addLine(line.coordinates);
        case gt.MultiLineString lines:
          for (final line in lines.coordinates) {
            addLine(line);
          }
        case gt.Polygon polygon:
          addPolygon(polygon.coordinates);
        case gt.MultiPolygon polygons:
          for (final polygon in polygons.coordinates) {
            addPolygon(polygon);
          }
        case gt.GeometryCollection collection:
          for (final child in collection.geometries) {
            visit(child);
          }
      }
    }

    visit(geometry);
    endPoints();
    return GeoCoord._(
      Float64List.fromList(coordinates),
      Int32List.fromList(commands),
    );
  }

  static bool _shouldReverseRing(List<gt.Position> ring, bool exterior) {
    if (ring.length < 3) return false;
    // 环绕极点的边界包含球面补集语义，保留其原始绕序
    var longitudeWinding = 0.0;
    for (var i = 1; i < ring.length; i++) {
      var delta = ring[i].lng.toDouble() - ring[i - 1].lng.toDouble();
      if (delta > 180) delta -= 360;
      if (delta < -180) delta += 360;
      longitudeWinding += delta;
    }
    if (longitudeWinding.abs() > 180) return false;

    const rad = math.pi / 180.0;
    const quarterPi = math.pi / 4.0;
    final first = ring.first;
    final lambda00 = first.lng.toDouble() * rad;
    final phi00 = first.lat.toDouble() * rad / 2.0 + quarterPi;
    var lambda0 = lambda00;
    var sinPhi0 = math.sin(phi00);
    var cosPhi0 = math.cos(phi00);
    var sum = 0.0;

    final closedDuplicate =
        ring.length > 1 &&
        ring.first.lng == ring.last.lng &&
        ring.first.lat == ring.last.lat;
    final n = closedDuplicate ? ring.length - 1 : ring.length;
    for (var i = 1; i <= n; i++) {
      final p = i == n ? first : ring[i];
      final lambda = p.lng.toDouble() * rad;
      final phi = p.lat.toDouble() * rad / 2.0 + quarterPi;
      final sinPhi = math.sin(phi);
      final cosPhi = math.cos(phi);
      final dLambda = lambda - lambda0;
      final k = sinPhi0 * sinPhi;
      sum += math.atan2(
        k * math.sin(dLambda),
        cosPhi0 * cosPhi + k * math.cos(dLambda),
      );
      lambda0 = lambda;
      sinPhi0 = sinPhi;
      cosPhi0 = cosPhi;
    }
    var area = 2.0 * sum;
    if (area < 0) area += 4.0 * math.pi;
    return exterior ? area > 2.0 * math.pi : area < 2.0 * math.pi;
  }

  factory GeoCoord.fromGeometry(Map<String, dynamic> geometry) {
    final coordinates = <double>[];
    final commands = <int>[];
    var last = 0;
    void endPoints() {
      if (last == coordinates.length) return;
      last = coordinates.length;
      commands
        ..add(_points)
        ..add(last);
    }

    void event(int command) {
      endPoints();
      commands.add(command);
    }

    d4.GeoStream(
      point: (x, y, [z]) {
        coordinates
          ..add(x.toDouble())
          ..add(y.toDouble());
      },
      lineStart: () => event(_lineStart),
      lineEnd: () => event(_lineEnd),
      polygonStart: () => event(_areaStart),
      polygonEnd: () => event(_areaEnd),
      sphere: () => event(_sphere),
    )(geometry);
    endPoints();
    return GeoCoord._(
      Float64List.fromList(coordinates),
      Int32List.fromList(commands),
    );
  }

  void stream(d4.GeoStream sink) {
    var cursor = 0;
    for (var i = 0; i < _commands.length; i++) {
      switch (_commands[i]) {
        case _points:
          final end = _commands[++i];
          while (cursor < end) {
            sink.point(coord[cursor], coord[cursor + 1]);
            cursor += 2;
          }
        case _lineStart:
          sink.lineStart();
        case _lineEnd:
          sink.lineEnd();
        case _areaStart:
          sink.polygonStart();
        case _areaEnd:
          sink.polygonEnd();
        case _sphere:
          sink.sphere();
      }
    }
  }
}

/// 单趟投影中累积的二维质心统计量（面积 > 线长 > 点均值，与 d3-geo 语义一致）
final class GeoCentroidStats {
  final double area2;
  final double areaX;
  final double areaY;
  final double lineLen;
  final double lineX;
  final double lineY;
  final int pointCount;
  final double pointX;
  final double pointY;

  const GeoCentroidStats({
    this.area2 = 0,
    this.areaX = 0,
    this.areaY = 0,
    this.lineLen = 0,
    this.lineX = 0,
    this.lineY = 0,
    this.pointCount = 0,
    this.pointX = 0,
    this.pointY = 0,
  });

  GeoCentroidStats merge(GeoCentroidStats other) => GeoCentroidStats(
    area2: area2 + other.area2,
    areaX: areaX + other.areaX,
    areaY: areaY + other.areaY,
    lineLen: lineLen + other.lineLen,
    lineX: lineX + other.lineX,
    lineY: lineY + other.lineY,
    pointCount: pointCount + other.pointCount,
    pointX: pointX + other.pointX,
    pointY: pointY + other.pointY,
  );

  Offset? get centroid {
    if (area2 != 0 && area2.isFinite && areaX.isFinite && areaY.isFinite) {
      return Offset(areaX / (3 * area2), areaY / (3 * area2));
    }
    if (lineLen > 0 && lineLen.isFinite && lineX.isFinite && lineY.isFinite) {
      return Offset(lineX / (2 * lineLen), lineY / (2 * lineLen));
    }
    if (pointCount > 0 && pointX.isFinite && pointY.isFinite) {
      return Offset(pointX / pointCount, pointY / pointCount);
    }
    return null;
  }
}

/// 接收投影后平面点流并在单趟遍历内完成面积/线长/点质心累加
final class GeoCentroidAccumulator {
  bool _inPolygon = false;
  bool _inLine = false;
  int _ringCount = 0;
  double _firstX = 0;
  double _firstY = 0;
  double _prevX = 0;
  double _prevY = 0;
  double _localArea2 = 0;
  double _localAreaX = 0;
  double _localAreaY = 0;
  double _localLen = 0;
  double _localLenX = 0;
  double _localLenY = 0;

  double _area2 = 0;
  double _areaX = 0;
  double _areaY = 0;
  double _lineLen = 0;
  double _lineX = 0;
  double _lineY = 0;
  int _pointCount = 0;
  double _pointX = 0;
  double _pointY = 0;

  void polygonStart() => _inPolygon = true;

  void polygonEnd() => _inPolygon = false;

  void lineStart() {
    _inLine = true;
    _ringCount = 0;
    _localArea2 = 0;
    _localAreaX = 0;
    _localAreaY = 0;
    _localLen = 0;
    _localLenX = 0;
    _localLenY = 0;
  }

  void lineEnd() {
    if (_ringCount > 0) {
      if (_inPolygon &&
          _ringCount > 1 &&
          (_prevX != _firstX || _prevY != _firstY)) {
        final dx = _firstX - _prevX;
        final dy = _firstY - _prevY;
        final len = math.sqrt(dx * dx + dy * dy);
        _localLen += len;
        _localLenX += len * (_prevX + _firstX);
        _localLenY += len * (_prevY + _firstY);
      }
      if (_inPolygon) {
        _area2 += _localArea2;
        _areaX += _localAreaX + 3 * _firstX * _localArea2;
        _areaY += _localAreaY + 3 * _firstY * _localArea2;
      }
      _lineLen += _localLen;
      _lineX += _localLenX;
      _lineY += _localLenY;
      if (_ringCount == 1) {
        _pointCount++;
        _pointX += _firstX;
        _pointY += _firstY;
      }
    }
    _ringCount = 0;
    _inLine = false;
  }

  void point(num x, num y, [num? z]) {
    if (!x.isFinite || !y.isFinite) return;
    final px = x.toDouble();
    final py = y.toDouble();
    if (!_inLine) {
      _pointCount++;
      _pointX += px;
      _pointY += py;
      return;
    }
    if (_ringCount == 0) {
      _firstX = _prevX = px;
      _firstY = _prevY = py;
      _ringCount = 1;
      return;
    }
    final dx = px - _prevX;
    final dy = py - _prevY;
    final len = math.sqrt(dx * dx + dy * dy);
    _localLen += len;
    _localLenX += len * (_prevX + px);
    _localLenY += len * (_prevY + py);
    if (_inPolygon) {
      final u0 = _prevX - _firstX;
      final v0 = _prevY - _firstY;
      final u1 = px - _firstX;
      final v1 = py - _firstY;
      final c = u0 * v1 - u1 * v0;
      _localArea2 += c;
      _localAreaX += c * (u0 + u1);
      _localAreaY += c * (v0 + v1);
    }
    _prevX = px;
    _prevY = py;
    _ringCount++;
  }

  d4.GeoStream asStream() => d4.GeoStream(
    polygonStart: polygonStart,
    polygonEnd: polygonEnd,
    lineStart: lineStart,
    lineEnd: lineEnd,
    point: point,
  );

  GeoCentroidStats build() => GeoCentroidStats(
    area2: _area2,
    areaX: _areaX,
    areaY: _areaY,
    lineLen: _lineLen,
    lineX: _lineX,
    lineY: _lineY,
    pointCount: _pointCount,
    pointX: _pointX,
    pointY: _pointY,
  );

  Offset? get centroid => build().centroid;
}
