import 'dart:math' as math;

import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final hexjsonUsaExample = ExampleItem(
  '六边形美国地图',
  'assets/previews/maps/hexjson_usa.webp',
  sourceCode: exampleSources['maps/hexjson_usa.dart']!,
  option: ChartOption(
    marks: [
      GeoMark(
        dataProvider: GeoExampleDataProvider(
          urls: ['assets/data/alipay/us-states.hex.json'],
          convert: (sources) {
            final hexes = (sources.single as Map)['hexes'] as Map;
            return [
              for (final entry in hexes.entries)
                _stateHex(
                  entry.key as String,
                  Map<String, dynamic>.from(entry.value as Map),
                ),
            ];
          },
        ),
        projection: const GeoProjection(
          type: GeoProjectionType.identity,
          reflectY: true,
        ),
        padding: const EdgeInsets.all(16),
        style: (_, _) => const PaintStyle(
          fillColor: Color(0xff5b8ff9),
          strokeColor: Color(0xffffffff),
          strokeWidth: 2,
        ),
        encoders: [geoField('key', Dim.label)],
        label: DataLabel(
          text: (e) => LabelFormatters.ofDim(e, Dim.label),
          position: (_) => LabelPosition.center,
          style: (_) => const LabelStyle(
            textStyle: TextStyle(fontSize: 11, color: Color(0xffffffff)),
          ),
        ),
        tooltip: geoTooltip(value: 'capital'),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

GeoFeature _stateHex(String key, Map<String, dynamic> state) {
  final q = state['q'] as int;
  final r = state['r'] as int;
  final x = math.sqrt(3) * (q + (r.isOdd ? 0.5 : 0));
  final y = 1.5 * r;
  final ring = [
    for (var i = 0; i < 6; i++)
      [
        x + math.cos(math.pi / 6 + i * math.pi / 3),
        y + math.sin(math.pi / 6 + i * math.pi / 3),
      ],
  ];
  return geoFeature(
    id: key,
    type: 'Polygon',
    coordinates: [
      [...ring, ring.first],
    ],
    properties: {...state, 'key': key, 'name': state['n']},
  );
}
