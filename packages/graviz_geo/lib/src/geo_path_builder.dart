import 'dart:math' as math;

import 'package:d4_geo/d4_geo.dart' as d4;
import 'package:flutter/painting.dart';
import 'package:geotypes/geotypes.dart' as gt;

import 'geo_coord.dart';
import 'geo_parser.dart';
import 'geo_projection.dart';

/// 地理数据的经纬度边界
final class GeoBounds {
  final double minLng;
  final double minLat;
  final double maxLng;
  final double maxLat;

  const GeoBounds({
    required this.minLng,
    required this.minLat,
    required this.maxLng,
    required this.maxLat,
  });

  double get width => maxLng - minLng;

  double get height => maxLat - minLat;
}

/// 通过球面投影流生成路径，统一处理重采样、日期变更线和裁剪
final class GeoPathBuilder {
  final Rect bounds;
  final EdgeInsets padding;
  final GeoProjection projection;

  /// 将普通区域的外环和孔洞统一为 d3-geo 绕序，绘制大于半球的区域时关闭
  final bool normalizeWinding;

  final bool packCoordinates;
  late final List<GeoFeature> _outline;
  late final GeoBounds dataBounds = _resolveBounds(_outline);
  late final d4.GeoTransform _projection;
  Offset? _visiblePoint;
  late final d4.GeoStream _visiblePointSink = d4.GeoStream(
    point: (x, y, [z]) {
      if (x.isFinite && y.isFinite) {
        _visiblePoint = Offset(x.toDouble(), y.toDouble());
      }
    },
  );
  late final d4.GeoStream _visiblePointStream = _projection.stream(
    _visiblePointSink,
  );

  GeoPathBuilder({
    required this.bounds,
    required Iterable<GeoFeature> features,
    Iterable<GeoFeature>? fitFeatures,
    this.padding = EdgeInsets.zero,
    this.projection = const GeoProjection(),
    this.normalizeWinding = true,
    this.packCoordinates = false,
    Map<gt.GeometryObject?, double> fitMargins = const {},
  }) {
    final outline = (fitFeatures ?? features).toList(growable: false);
    _outline = outline;
    _projection = projection.create();
    final plot = padding.deflateRect(bounds);
    final explicitTransform =
        projection.scale != null && projection.translate != null;
    if (!explicitTransform &&
        projection.fit != GeoFit.none &&
        plot.width > 0 &&
        plot.height > 0 &&
        outline.isNotEmpty) {
      _fit(plot, outline, fitMargins);
    }
    if (projection.scale case final scale?) _setScale(scale);
    if (projection.translate case final offset?) _setTranslate(offset);
    if (projection.clipExtent case final extent?) {
      final clip = [
        [extent.left, extent.top],
        [extent.right, extent.bottom],
      ];
      if (_projection case final d4.GeoIdentity identity) {
        identity.clipExtent = clip;
      } else {
        (_projection as d4.GeoProjection).clipExtent = clip;
      }
    }
  }

  /// 适配完成后生效的投影缩放比例
  double get fittedScale => switch (_projection) {
    d4.GeoIdentity identity => identity.scale.toDouble(),
    d4.GeoProjection proj => proj.scale.toDouble(),
    _ => 1.0,
  };

  /// 适配完成后生效的投影平移偏移
  Offset get fittedTranslate => switch (_projection) {
    d4.GeoIdentity identity => Offset(
      identity.translate[0].toDouble(),
      identity.translate[1].toDouble(),
    ),
    d4.GeoProjection proj => Offset(
      proj.translate[0].toDouble(),
      proj.translate[1].toDouble(),
    ),
    _ => Offset.zero,
  };

  /// 已固化的投影配置（含拟合后的 scale 与 translate，供叠加图层与 GeoController 复用）
  GeoProjection get resolvedProjection => projection.copyWith(
    fit: GeoFit.none,
    scale: fittedScale,
    translate: fittedTranslate,
  );

  /// 直接投影坐标，不应用流裁剪，适合需要保留画布外坐标的布局
  Offset project(gt.Position point) {
    final coordinates = [point.lng, point.lat];
    final projected = switch (_projection) {
      d4.GeoIdentity identity => identity(coordinates),
      d4.GeoProjection projection => projection(coordinates),
      _ => null,
    };
    return projected == null
        ? const Offset(double.nan, double.nan)
        : Offset(projected[0].toDouble(), projected[1].toDouble());
  }

  /// 使用与路径相同的裁剪规则投影点，不可见时返回空值
  Offset? projectVisible(gt.Position point) {
    _visiblePoint = null;
    _visiblePointStream.point(point.lng, point.lat);
    return _visiblePoint;
  }

  gt.Position? unproject(Offset point) {
    final coordinates = [point.dx, point.dy];
    final result = switch (_projection) {
      d4.GeoIdentity identity => identity.invert(coordinates),
      d4.GeoProjection projection => projection.invert(coordinates),
      _ => null,
    };
    if (result == null || !result.every((value) => value.isFinite)) return null;
    return gt.Position(result[0], result[1]);
  }

  Path buildPolygon(gt.Polygon polygon) => buildGeometry(polygon);

  Path buildLine(gt.LineString line) => buildGeometry(line);

  bool get _shouldRewind =>
      normalizeWinding && projection.type != GeoProjectionType.identity;

  /// 向投影流输出单一几何 空值代表球面轮廓
  void streamGeometry(gt.GeometryObject? geometry, d4.GeoStream sink) {
    _streamGeometryTo(geometry, _projection.stream(sink));
  }

  void _streamGeometryTo(gt.GeometryObject? geometry, d4.GeoStream stream) {
    if (geometry == null) {
      stream.sphere();
      return;
    }
    if (geometry is gt.Point) {
      final point = geometry.coordinates;
      stream.point(point.lng, point.lat, point.alt);
      return;
    }
    GeoCoord.ofGeometry(
      geometry,
      normalizeWinding: _shouldRewind,
    ).stream(stream);
  }

  Path buildGeometry(gt.GeometryObject geometry, {double pointRadius = 3}) =>
      _buildGeometry(geometry, pointRadius);

  Path buildFeature(GeoFeature feature, {double pointRadius = 3}) =>
      feature is GeoSphere
      ? buildSphere()
      : (feature.geometry == null
            ? Path()
            : _buildGeometry(feature.geometry!, pointRadius));

  Path buildSphere() => _buildGeometry(null, 0);

  /// 投影后的面积加权中心，可用于地图标签
  Offset? centroid(GeoFeature feature) {
    final accumulator = GeoCentroidAccumulator();
    final stream = _projection.stream(accumulator.asStream());
    void visit(gt.GeometryObject? geometry) {
      if (geometry is gt.GeometryCollection) {
        for (final child in geometry.geometries) {
          visit(child);
        }
        return;
      }
      _streamGeometryTo(geometry, stream);
    }

    if (feature is GeoSphere) {
      visit(null);
    } else if (feature.geometry != null) {
      visit(feature.geometry);
    }
    return accumulator.centroid;
  }

  Path _buildGeometry(gt.GeometryObject? geometry, double pointRadius) {
    final path = Path();
    var inPolygon = false;
    var inLine = false;
    var first = true;
    final sink = d4.GeoStream(
      polygonStart: () => inPolygon = true,
      polygonEnd: () => inPolygon = false,
      lineStart: () {
        inLine = true;
        first = true;
      },
      lineEnd: () {
        if (inPolygon && !first) path.close();
        inLine = false;
      },
      point: (x, y, [z]) {
        if (!x.isFinite || !y.isFinite) return;
        final point = Offset(x.toDouble(), y.toDouble());
        if (!inLine) {
          if (pointRadius > 0) {
            path.addOval(Rect.fromCircle(center: point, radius: pointRadius));
          }
        } else if (first) {
          path.moveTo(point.dx, point.dy);
          first = false;
        } else {
          path.lineTo(point.dx, point.dy);
        }
      },
    );
    _streamGeometryTo(geometry, _projection.stream(sink));
    return path;
  }

  void _fit(
    Rect plot,
    List<GeoFeature> outline,
    Map<gt.GeometryObject?, double> margins,
  ) {
    _setScale(150);
    _setTranslate(Offset.zero);
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    final sink = d4.GeoStream(
      point: (x, y, [z]) {
        if (!(x.isFinite && y.isFinite)) return;
        final px = x.toDouble(), py = y.toDouble();
        if (px < left) left = px;
        if (px > right) right = px;
        if (py < top) top = py;
        if (py > bottom) bottom = py;
      },
    );
    final fitStream = _projection.stream(sink);
    final measured = <(Rect, double)>[];
    Rect? extent;
    void visit(gt.GeometryObject? geometry) {
      if (geometry is gt.GeometryCollection) {
        for (final child in geometry.geometries) {
          visit(child);
        }
        return;
      }
      left = top = double.infinity;
      right = bottom = double.negativeInfinity;
      _streamGeometryTo(geometry, fitStream);
      final rect = Rect.fromLTRB(left, top, right, bottom);
      if (!rect.isFinite) return;
      extent = extent?.expandToInclude(rect) ?? rect;
      final margin = margins[geometry] ?? 0;
      if (margin > 0) measured.add((rect, margin));
    }

    for (final feature in outline) {
      if (feature.geometry != null || feature is GeoSphere) {
        visit(feature.geometry);
      }
    }
    final frame = extent;
    if (frame == null) {
      _setTranslate(plot.center);
      return;
    }
    final width = frame.width, height = frame.height;
    var k = projection.fit == GeoFit.width && width > 0
        ? plot.width / width
        : width == 0 && height == 0
        ? 1.0
        : math.min(
            width == 0 ? double.infinity : plot.width / width,
            height == 0 ? double.infinity : plot.height / height,
          );
    final center = frame.center;
    // 图标与描边在画布中保持固定尺寸 仅在接触边缘时收缩适配比例
    for (final (rect, margin) in measured) {
      final dx = math.max(
        (rect.left - center.dx).abs(),
        (rect.right - center.dx).abs(),
      );
      final dy = math.max(
        (rect.top - center.dy).abs(),
        (rect.bottom - center.dy).abs(),
      );
      if (dx > 0) k = math.min(k, math.max(plot.width / 2 - margin, 1e-9) / dx);
      if (dy > 0 && projection.fit != GeoFit.width) {
        k = math.min(k, math.max(plot.height / 2 - margin, 1e-9) / dy);
      }
    }
    _setScale(150 * k);
    _setTranslate(plot.center - center * k);
  }

  void _setScale(double scale) {
    if (_projection case final d4.GeoIdentity identity) {
      identity.scale = scale;
    } else {
      (_projection as d4.GeoProjection).scale = scale;
    }
  }

  void _setTranslate(Offset offset) {
    if (_projection case final d4.GeoIdentity identity) {
      identity.translate = [offset.dx, offset.dy];
    } else {
      (_projection as d4.GeoProjection).translate = [offset.dx, offset.dy];
    }
  }

  static GeoBounds _resolveBounds(Iterable<GeoFeature> features) {
    var minLng = double.infinity;
    var minLat = double.infinity;
    var maxLng = -double.infinity;
    var maxLat = -double.infinity;
    void visit(gt.Position point) {
      if (!point.lng.isFinite || !point.lat.isFinite) return;
      minLng = math.min(minLng, point.lng.toDouble());
      minLat = math.min(minLat, point.lat.toDouble());
      maxLng = math.max(maxLng, point.lng.toDouble());
      maxLat = math.max(maxLat, point.lat.toDouble());
    }

    for (final feature in features) {
      _visitGeometry(feature.geometry, visit);
    }
    return minLng.isFinite
        ? GeoBounds(
            minLng: minLng,
            minLat: minLat,
            maxLng: maxLng,
            maxLat: maxLat,
          )
        : const GeoBounds(minLng: 0, minLat: 0, maxLng: 1, maxLat: 1);
  }

  static void _visitGeometry(
    gt.GeometryObject? geometry,
    void Function(gt.Position) visit,
  ) {
    switch (geometry) {
      case gt.Point point:
        visit(point.coordinates);
      case gt.MultiPoint points:
        points.coordinates.forEach(visit);
      case gt.LineString line:
        line.coordinates.forEach(visit);
      case gt.MultiLineString lines:
        for (final line in lines.coordinates) {
          line.forEach(visit);
        }
      case gt.Polygon polygon:
        for (final ring in polygon.coordinates) {
          ring.forEach(visit);
        }
      case gt.MultiPolygon polygons:
        for (final polygon in polygons.coordinates) {
          for (final ring in polygon) {
            ring.forEach(visit);
          }
        }
      case gt.GeometryCollection collection:
        for (final geometry in collection.geometries) {
          _visitGeometry(geometry, visit);
        }
    }
  }
}
