import 'dart:convert';

import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

final _jsonCache = <String, Future<Object?>>{};

/// 缓存原始数据，让多个地图图层共用一次读取
Future<Object?> _loadJson(String url) {
  return _jsonCache.putIfAbsent(url, () async {
    try {
      return jsonDecode(await AssetDataProvider(asset: url).fetchData());
    } catch (_) {
      _jsonCache.remove(url);
      rethrow;
    }
  });
}

class GeoExampleDataProvider extends AdapterDataProvider<List<Object?>, GeoFeature> {
  final List<String> urls;
  final List<GeoFeature> Function(List<Object?> sources) convert;

  GeoExampleDataProvider({required this.urls, required this.convert}) : super(idGetter: _featureIds());

  factory GeoExampleDataProvider.geoJson(String url, {String? object}) => GeoExampleDataProvider(
    urls: [url],
    convert: (sources) => geoFeatures(sources.single, object: object),
  );

  static String Function(GeoFeature) _featureIds() {
    final ids = Map<GeoFeature, int>.identity();
    // 一条地铁线路可由多个同名 Feature 组成，节点标识需区分每个片段
    return (feature) => '${feature.id}:${ids.putIfAbsent(feature, () => ids.length)}';
  }

  @override
  Future<List<Object?>> onFetchSource() => Future.wait(urls.map(_loadJson));

  @override
  List<GeoFeature> onConvertData(List<Object?> source) => convert(source);
}

List<Map<String, dynamic>> geoRows(Object? source) => (source as List).cast<Map<String, dynamic>>();

List<GeoFeature> geoFeatures(Object? source, {String? object}) {
  final json = Map<String, dynamic>.from(source as Map);
  if (json['type'] != 'Topology') return GeoFeatureParser.parseMap(json);
  if (object == null) throw const FormatException('TopoJSON 需要指定地图对象');
  return _Topology(json).features(object);
}

GeoFeature geoFeature({
  required Object id,
  required String type,
  required Object coordinates,
  Map<String, dynamic> properties = const {},
}) => GeoFeatureParser.parseMap({
  'type': 'Feature',
  'id': id,
  'properties': properties,
  'geometry': {'type': type, 'coordinates': coordinates},
}).single;

GeoFeature withGeoProperties(GeoFeature feature, Map<String, dynamic> properties) =>
    GeoFeature(id: feature.id, geometry: feature.geometry, properties: {...?feature.properties, ...properties});

Encoder<GeoFeature> geoField(String field, Dim dim, {ScaleSpec? scale}) =>
    Encoder.of(dim: dim, fieldName: field, accessor: (feature, _) => feature.properties?[field], scale: scale);

/// 颜色编码同时保留白色边界，避免覆盖地图图层的描边
ScaleSpec geoColorScale(List<Color> colors, {double strokeWidth = 0.4}) => ScaleSpec(
  start0: false,
  colorInterpolator: const RgbInterpolator(),
  ranges: [
    for (final color in colors)
      PaintStyle(fillColor: color, strokeColor: const Color(0xffffffff), strokeWidth: strokeWidth),
  ],
);

Tooltip geoTooltip({String name = 'name', String? value, String suffix = ''}) => Tooltip(
  transitionDuration: Duration.zero,
  item: TooltipItemSpec.mapper((context, view, element, tooltip) {
    final node = element as LeafElement;
    final feature = node.datum.origin as GeoFeature;
    final data = value == null ? null : feature.properties?[value];
    return TooltipItem(
      title: '${feature.properties?[name] ?? feature.id ?? ''}',
      desc: value == null
          ? ''
          : data == null
          ? '暂无数据'
          : '$data$suffix',
      value: data,
      element: node,
      markIndex: node.datum.markIndex,
      shape: node.generateShapeType(),
      style: node.style,
      titleStyle: tooltip.getTitleStyle(context),
      descStyle: tooltip.getItemDescStyle(context),
    );
  }),
);

/// 将示例数据中的拓扑弧段还原为 GeoJSON，保留区域属性和标识
class _Topology {
  final Map<String, dynamic> json;
  late final Map? transform = json['transform'] as Map?;
  late final List arcs = json['arcs'] as List;
  final _decodedArcs = <int, List<List<double>>>{};

  _Topology(this.json);

  List<GeoFeature> features(String object) {
    final geometry = (json['objects'] as Map)[object] as Map?;
    if (geometry == null) throw FormatException('TopoJSON 不包含 $object');
    final geometries = geometry['type'] == 'GeometryCollection' ? geometry['geometries'] as List : [geometry];
    return GeoFeatureParser.parseMap({
      'type': 'FeatureCollection',
      'features': [
        for (final raw in geometries)
          {
            'type': 'Feature',
            'id': (raw as Map)['id'],
            'properties': raw['properties'] ?? <String, dynamic>{},
            'geometry': _geometry(raw),
          },
      ],
    });
  }

  List<double> _point(List point) {
    if (transform == null) return [(point[0] as num).toDouble(), (point[1] as num).toDouble()];
    final scale = transform!['scale'] as List;
    final translate = transform!['translate'] as List;
    return [
      ((point[0] as num) * (scale[0] as num) + (translate[0] as num)).toDouble(),
      ((point[1] as num) * (scale[1] as num) + (translate[1] as num)).toDouble(),
    ];
  }

  List<List<double>> _arc(int index) {
    final key = index < 0 ? ~index : index;
    final points = _decodedArcs.putIfAbsent(key, () {
      var x = 0.0;
      var y = 0.0;
      return [
        for (final point in arcs[key] as List)
          if (transform == null) _point(point as List) else _point([x += point[0] as num, y += point[1] as num]),
      ];
    });
    return index < 0 ? points.reversed.toList() : points;
  }

  List<List<double>> _line(List indices, {bool ring = false}) {
    final points = <List<double>>[];
    for (final index in indices) {
      final arc = _arc(index as int);
      points.addAll(points.isEmpty ? arc : arc.skip(1));
    }
    if (points.isEmpty) return points;
    if (ring && (points.first[0] != points.last[0] || points.first[1] != points.last[1])) {
      points.add(List.of(points.first));
    }
    while (points.length < (ring ? 4 : 2)) {
      points.add(List.of(points.last));
    }
    return points;
  }

  Map<String, dynamic>? _geometry(Map raw) {
    final type = raw['type'];
    if (type == null) return null;
    if (type == 'GeometryCollection') {
      return {
        'type': type,
        'geometries': [for (final child in raw['geometries'] as List) ?_geometry(child as Map)],
      };
    }
    final coordinates = switch (type) {
      'Point' => _point(raw['coordinates'] as List),
      'MultiPoint' => [for (final point in raw['coordinates'] as List) _point(point as List)],
      'LineString' => _line(raw['arcs'] as List),
      'MultiLineString' => [for (final line in raw['arcs'] as List) _line(line as List)],
      'Polygon' => [for (final ring in raw['arcs'] as List) _line(ring as List, ring: true)],
      'MultiPolygon' => [
        for (final polygon in raw['arcs'] as List)
          [for (final ring in polygon as List) _line(ring as List, ring: true)],
      ],
      _ => throw FormatException('不支持的拓扑几何类型 $type'),
    };
    if (coordinates.isEmpty) return null;
    return {'type': type, 'coordinates': coordinates};
  }
}
