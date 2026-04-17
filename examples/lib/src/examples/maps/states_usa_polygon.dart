import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final statesUsaPolygonExample = ExampleItem(
  '美国州界地图',
  'assets/previews/maps/states_usa_polygon.png',
  sourceCode: exampleSources['maps/states_usa_polygon.dart']!,
  option: ChartOption(
    marks: [
      GeoMark(
        dataProvider: GeoExampleDataProvider.geoJson(
          'assets/data/alipay/d36ad90e-3902-4742-b8a2-d93f7e5dafa2.json',
        ),
        projection: const GeoProjection(type: GeoProjectionType.albersUsa),
        padding: const EdgeInsets.all(16),
        style: (_, _) =>
            const PaintStyle(fillColor: Color(0xff93bed4), strokeColor: Color(0xffffffff), strokeWidth: 0.8),
        tooltip: geoTooltip(value: 'density', suffix: ' 人/平方英里'),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);
