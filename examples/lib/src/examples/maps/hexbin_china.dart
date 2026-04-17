import 'dart:math' as math;

import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final hexbinChinaExample = ExampleItem(
  '六边形中国地图',
  'assets/previews/maps/hexbin_china.webp',
  sourceCode: exampleSources['maps/hexbin_china.dart']!,
  option: ChartOption(
    marks: [
      GeoMark(
        dataProvider: GeoExampleDataProvider(
          urls: ['assets/data/antv/hexbin-china.json'],
          convert: (sources) => _hexBins(geoRows(sources.single)),
        ),
        projection: const GeoProjection(type: GeoProjectionType.mercator),
        padding: const EdgeInsets.all(16),
        style: (_, _) =>
            const PaintStyle(fillColor: Color(0xff1890ff), strokeColor: Color(0xffffffff), strokeWidth: 0.6),
        encoders: [
          geoField(
            'count',
            Dim.style,
            scale: geoColorScale(const [Color(0xffbae7ff), Color(0xff1890ff), Color(0xff0050b3)], strokeWidth: 0.6),
          ),
        ],
        tooltip: geoTooltip(value: 'count', suffix: ' 个采样点'),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

List<GeoFeature> _hexBins(List<Map<String, dynamic>> rows) {
  const radius = 1.2;
  final bins = <(int, int), int>{};
  // 在墨卡托平面分箱，再还原经纬度，保证投影后的六边形保持规则形状
  for (final row in rows) {
    final x = (row['longitude'] as num).toDouble();
    final latitude = (row['latitude'] as num).toDouble();
    final y = math.log(math.tan(math.pi / 4 + latitude * math.pi / 360)) * 180 / math.pi;
    final q = (math.sqrt(3) * x / 3 - y / 3) / radius;
    final r = 2 * y / (3 * radius);
    final s = -q - r;
    var rq = q.round();
    var rr = r.round();
    final rs = s.round();
    final dq = (rq - q).abs();
    final dr = (rr - r).abs();
    final ds = (rs - s).abs();
    if (dq > dr && dq > ds) {
      rq = -rr - rs;
    } else if (dr > ds) {
      rr = -rq - rs;
    }
    bins.update((rq, rr), (count) => count + 1, ifAbsent: () => 1);
  }
  return [for (final entry in bins.entries) _hexBin(entry.key, entry.value, radius)];
}

GeoFeature _hexBin((int, int) bin, int count, double radius) {
  final x = radius * math.sqrt(3) * (bin.$1 + bin.$2 / 2);
  final y = radius * 1.5 * bin.$2;
  final ring = [
    for (var i = 0; i < 6; i++)
      [
        x + radius * math.cos(math.pi / 6 + i * math.pi / 3),
        _latitude(y + radius * math.sin(math.pi / 6 + i * math.pi / 3)),
      ],
  ];
  return geoFeature(
    id: '${bin.$1}:${bin.$2}',
    type: 'Polygon',
    coordinates: [
      [...ring, ring.first],
    ],
    properties: {'name': '中国采样网格', 'count': count},
  );
}

double _latitude(double y) => (2 * math.atan(math.exp(y * math.pi / 180)) - math.pi / 2) * 180 / math.pi;
