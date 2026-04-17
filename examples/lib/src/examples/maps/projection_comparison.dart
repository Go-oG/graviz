import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final projectionComparisonExample = ExampleItem(
  '投影比较',
  'assets/previews/maps/projection_comparison.jpg',
  sourceCode: exampleSources['maps/projection_comparison.dart']!,
  option: _buildProjectionComparison(),
);

ChartOption _buildProjectionComparison() {
  final equalEarth = CustomCoord(id: 'equal-earth');
  final equirectangular = CustomCoord(id: 'equirectangular');
  final land = GeoExampleDataProvider.geoJson('assets/data/antv/countries-50m.json', object: 'land');
  return ChartOption(
    coord: [equalEarth, equirectangular],
    title: const ChartTitle(show: true, text: 'Equal Earth（红） / Equirectangular（蓝）'),
    marks: [
      for (final (coord, type, color) in [
        (equalEarth, GeoProjectionType.equalEarth, const Color(0xffef4444)),
        (equirectangular, GeoProjectionType.equirectangular, const Color(0xff3b82f6)),
      ]) ...[
        GeoMark(
          coordId: coord.id,
          dataProvider: land,
          projection: GeoProjection(type: type),
          padding: const EdgeInsets.all(16),
          style: (_, _) => PaintStyle(fillColor: color.withValues(alpha: 0.5)),
        ),
        GeoMark(
          coordId: coord.id,
          features: GeoMark.graticule(),
          projection: GeoProjection(type: type),
          padding: const EdgeInsets.all(16),
          style: (_, _) => PaintStyle.stroke(strokeColor: color.withValues(alpha: 0.3), strokeWidth: 0.5),
        ),
        GeoMark(
          coordId: coord.id,
          features: [GeoSphere()],
          projection: GeoProjection(type: type),
          padding: const EdgeInsets.all(16),
          style: (_, _) => PaintStyle.stroke(strokeColor: color, strokeWidth: 1),
        ),
      ],
    ],
    legend: const Legend(show: false),
    interactions: const [],
  );
}
