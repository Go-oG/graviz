import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;

import 'package:geotypes/geotypes.dart' as gt;

typedef GeoFeature = gt.Feature<gt.GeometryObject>;

/// 表示投影后的地球轮廓，与 d3-geo 的 Sphere 对应
final class GeoSphere extends gt.Feature<gt.GeometryObject> {
  GeoSphere({super.id, super.properties});

  @override
  Map<String, dynamic> toJson() => {
    ...super.toJson(),
    'geometry': {'type': 'Sphere'},
  };

  @override
  GeoSphere clone() => GeoSphere(
    id: id,
    properties: properties == null ? null : Map.of(properties!),
  );
}

/// 将 GeoJSON 或 TopoJSON 数据解析为 geotypes 的 Feature 列表
final class GeoFeatureParser {
  const GeoFeatureParser._();

  /// TopoJSON 必须通过 object 指定 objects 中的地图对象名称
  static List<GeoFeature> parseString(String geoJson, {String? object}) {
    final decoded = jsonDecode(geoJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('GeoJSON 或 TopoJSON 根节点必须是对象');
    }
    return parseMap(decoded, object: object);
  }

  /// 在原生平台后台解析字符串并直接返回要素对象
  static Future<List<GeoFeature>> parseStringAsync(
    String geoJson, {
    String? object,
  }) => compute(_parseString, (geoJson, object), debugLabel: 'GeoJSON');

  static List<GeoFeature> _parseString((String, String?) input) =>
      parseString(input.$1, object: input.$2);

  /// 在原生平台后台解析地图对象
  static Future<List<GeoFeature>> parseMapAsync(
    Map<String, dynamic> geoJson, {
    String? object,
  }) => compute(_parseMap, (geoJson, object), debugLabel: 'GeoJSON');

  static List<GeoFeature> _parseMap((Map<String, dynamic>, String?) input) =>
      parseMap(input.$1, object: input.$2);

  /// TopoJSON 必须通过 object 指定 objects 中的地图对象名称
  static List<GeoFeature> parseMap(
    Map<String, dynamic> geoJson, {
    String? object,
  }) {
    if (geoJson['type'] == 'Topology') {
      if (object == null) throw const FormatException('TopoJSON 需要指定地图对象');
      return _Topology(geoJson).features(object);
    }
    if (geoJson['type'] == 'Sphere') return [GeoSphere()];
    if (geoJson['type'] == 'FeatureCollection') {
      final features = geoJson['features'];
      if (features is! List) {
        throw const FormatException('FeatureCollection.features 必须是数组');
      }
      final result = <GeoFeature>[];
      for (final raw in features) {
        final map = raw is Map<String, dynamic>
            ? raw
            : Map<String, dynamic>.from(raw as Map);
        result.addAll(parseMap(map));
      }
      return result;
    }
    if (geoJson case {'type': 'Feature', 'geometry': {'type': 'Sphere'}}) {
      return [
        GeoSphere(
          id: geoJson['id'],
          properties: geoJson['properties'] as Map<String, dynamic>?,
        ),
      ];
    }
    return parseObject(gt.GeoJSONObject.fromJson(geoJson));
  }

  static List<GeoFeature> parseObject(gt.GeoJSONObject object) {
    if (object is GeoSphere) return [object];
    if (object is gt.FeatureCollection<gt.GeometryObject>) {
      return object.features.where(_hasGeometry).toList(growable: false);
    }
    if (object is gt.Feature<gt.GeometryObject>) {
      return _hasGeometry(object) ? [object] : const [];
    }
    if (object is gt.GeometryObject) {
      return [gt.Feature<gt.GeometryObject>(geometry: object)];
    }
    return const [];
  }

  static bool _hasGeometry(GeoFeature feature) =>
      feature is GeoSphere || feature.geometry != null;
}

/// 直接将拓扑弧段解码为 geotypes 几何对象，避免构造中间 GeoJSON Map 与二次解析
final class _Topology {
  final Map<String, dynamic> json;
  late final List arcs = json['arcs'] as List;
  final _decodedArcs = <int, List<gt.Position>>{};
  final bool _hasTransform;
  final double _sx;
  final double _sy;
  final double _tx;
  final double _ty;

  _Topology._(
    this.json,
    this._hasTransform,
    this._sx,
    this._sy,
    this._tx,
    this._ty,
  );

  factory _Topology(Map<String, dynamic> json) {
    final transform = json['transform'] as Map?;
    if (transform == null) {
      return _Topology._(json, false, 1, 1, 0, 0);
    }
    final scale = transform['scale'] as List;
    final translate = transform['translate'] as List;
    return _Topology._(
      json,
      true,
      (scale[0] as num).toDouble(),
      (scale[1] as num).toDouble(),
      (translate[0] as num).toDouble(),
      (translate[1] as num).toDouble(),
    );
  }

  List<GeoFeature> features(String object) {
    final objects = json['objects'];
    if (objects is! Map) {
      throw const FormatException('Topology.objects 必须是对象');
    }
    final geometry = objects[object];
    if (geometry is! Map) throw FormatException('TopoJSON 不包含 $object');
    final geometries = geometry['type'] == 'GeometryCollection'
        ? geometry['geometries'] as List
        : [geometry];
    final result = <GeoFeature>[];
    for (final raw in geometries) {
      final map = raw as Map;
      final geom = _geometry(map);
      if (geom == null) continue;
      final rawBbox = map['bbox'] as List?;
      final rawProps = map['properties'];
      final props = rawProps is Map<String, dynamic>
          ? Map<String, dynamic>.of(rawProps)
          : rawProps is Map
          ? Map<String, dynamic>.from(rawProps)
          : <String, dynamic>{};
      result.add(
        gt.Feature<gt.GeometryObject>(
          id: map['id'],
          bbox: rawBbox == null
              ? null
              : gt.BBox.of([for (final v in rawBbox) v as num]),
          properties: props,
          geometry: geom,
          fields: rawBbox == null ? const {} : {'bbox': List.of(rawBbox)},
        ),
      );
    }
    return result;
  }

  gt.Position _point(List point) {
    var x = (point[0] as num).toDouble();
    var y = (point[1] as num).toDouble();
    if (_hasTransform) {
      x = x * _sx + _tx;
      y = y * _sy + _ty;
    }
    return point.length >= 3
        ? gt.Position(x, y, (point[2] as num).toDouble())
        : gt.Position(x, y);
  }

  List<gt.Position> _arc(int index) {
    final key = index < 0 ? ~index : index;
    final points = _decodedArcs.putIfAbsent(key, () {
      final rawArc = arcs[key] as List;
      if (!_hasTransform) {
        return List<gt.Position>.generate(
          rawArc.length,
          (i) => _point(rawArc[i] as List),
          growable: false,
        );
      }
      // 仅量化弧段的前两维使用差分编码，每条弧段独立累计
      var x = 0.0;
      var y = 0.0;
      return List<gt.Position>.generate(rawArc.length, (i) {
        final p = rawArc[i] as List;
        x += (p[0] as num).toDouble();
        y += (p[1] as num).toDouble();
        final lng = x * _sx + _tx;
        final lat = y * _sy + _ty;
        return p.length >= 3
            ? gt.Position(lng, lat, (p[2] as num).toDouble())
            : gt.Position(lng, lat);
      }, growable: false);
    });
    return index < 0 ? points.reversed.toList(growable: false) : points;
  }

  List<gt.Position> _line(List indices, {bool ring = false}) {
    final points = <gt.Position>[];
    for (final index in indices) {
      final arc = _arc(index as int);
      if (arc.isEmpty) continue;
      // 相邻弧段共用端点，拼接时只保留一次
      if (points.isEmpty) {
        points.addAll(arc);
      } else {
        for (var i = 1; i < arc.length; i++) {
          points.add(arc[i]);
        }
      }
    }
    if (points.isEmpty) return points;
    if (ring &&
        (points.first.lng != points.last.lng ||
            points.first.lat != points.last.lat)) {
      points.add(points.first.clone());
    }
    while (points.length < (ring ? 4 : 2)) {
      points.add(points.last.clone());
    }
    return points;
  }

  gt.GeometryObject? _geometry(Map raw) {
    final type = raw['type'];
    if (type == null) return null;
    switch (type) {
      case 'GeometryCollection':
        final children = <gt.GeometryType>[];
        for (final child in raw['geometries'] as List) {
          final parsed = _geometry(child as Map);
          if (parsed is gt.GeometryType) children.add(parsed);
        }
        return gt.GeometryCollection(geometries: children);
      case 'Point':
        final coords = raw['coordinates'] as List;
        if (coords.isEmpty) return null;
        return gt.Point(coordinates: _point(coords));
      case 'MultiPoint':
        final rawCoords = raw['coordinates'] as List;
        if (rawCoords.isEmpty) return null;
        return gt.MultiPoint(
          coordinates: [for (final p in rawCoords) _point(p as List)],
        );
      case 'LineString':
        final coords = _line(raw['arcs'] as List);
        if (coords.isEmpty) return null;
        return gt.LineString(coordinates: coords);
      case 'MultiLineString':
        final rawArcs = raw['arcs'] as List;
        if (rawArcs.isEmpty) return null;
        return gt.MultiLineString(
          coordinates: [for (final line in rawArcs) _line(line as List)],
        );
      case 'Polygon':
        final rawArcs = raw['arcs'] as List;
        if (rawArcs.isEmpty) return null;
        return gt.Polygon(
          coordinates: [
            for (final ring in rawArcs) _line(ring as List, ring: true),
          ],
        );
      case 'MultiPolygon':
        final rawArcs = raw['arcs'] as List;
        if (rawArcs.isEmpty) return null;
        return gt.MultiPolygon(
          coordinates: [
            for (final polygon in rawArcs)
              [
                for (final ring in polygon as List)
                  _line(ring as List, ring: true),
              ],
          ],
        );
      default:
        throw FormatException('不支持的拓扑几何类型 $type');
    }
  }
}
