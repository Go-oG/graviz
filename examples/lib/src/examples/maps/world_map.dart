import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final worldMapExample = ExampleItem(
  '世界地图',
  'assets/previews/maps/world_map.jpg',
  sourceCode: exampleSources['maps/world_map.dart']!,
  option: _buildWorldMap(),
);

ChartOption _buildWorldMap() {
  final coord = CustomCoord(id: 'globe');
  final projection = GeoProjection(type: GeoProjectionType.orthographic, rotate: [-15, -20]);
  const padding = EdgeInsets.all(16);
  return ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        features: [GeoSphere()],
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle(fillColor: Color(0xfff5f8fc)),
      ),
      GeoMark(
        coordId: coord.id,
        features: GeoMark.graticule(),
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle.stroke(strokeColor: Color(0xffcccccc), strokeWidth: 0.6),
      ),
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider.geoJson('assets/data/antv/countries-50m.json', object: 'land'),
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle(fillColor: Color(0xff1f2937)),
      ),
      GeoMark(
        coordId: coord.id,
        features: [GeoSphere()],
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle.stroke(strokeColor: Color(0xff374151), strokeWidth: 1),
      ),
    ],
    legend: const Legend(show: false),
    interactions: const [],
  );
}
