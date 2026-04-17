import '../../model/base.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';
import 'local_geo_example.dart';

// 迁移自 https://observablehq.com/@d3/choropleth/2
final choroplethUsaExample = ExampleItem.of(
  '美国县级失业率地图',
  'assets/previews/maps/choropleth_usa.png',
  sourceCode: exampleSources['maps/choropleth_usa.dart']!,
  builder: (_) => const LocalGeoExample(load: _loadUsaChoropleth),
);

Future<LocalGeoScene> _loadUsaChoropleth() async {
  final topologyFuture = loadLocalGeoJson('counties-albers-10m.json');
  final rows = await loadLocalGeoCsv('unemployment-x.csv');
  final topology = await topologyFuture;
  final values = {
    for (final row in rows) '${row['id']}'.padLeft(5, '0'): double.parse('${row['rate']}'),
  };
  final stateNames = {
    for (final state in GeoFeatureParser.parseMap(topology, object: 'states'))
      '${state.id}'.padLeft(2, '0'): state.properties?['name'],
  };
  final counties = [
    for (final county in GeoFeatureParser.parseMap(topology, object: 'counties'))
      withGeoProperties(county, {
        'rate': values['${county.id}'.padLeft(5, '0')],
        'name':
            '${county.properties?['name']}, ${stateNames['${county.id}'.padLeft(5, '0').substring(0, 2)]}',
      }),
  ];
  final colors = Palette.schemeBlues[9]!;
  final color = QuantizeScale<Color>(domain: [1, 10], range: colors);
  final coord = CustomCoord(id: 'us-county-unemployment');
  const projection = GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none);
  return LocalGeoScene(
    size: const Size(975, 610),
    option: ChartOption(
      coord: [coord],
      marks: [
        GeoMark(
          coordId: coord.id,
          features: counties,
          projection: projection,
          style: (feature, _) {
            final rate = feature.properties?['rate'] as double?;
            return PaintStyle.fill(
              fillColor: rate == null ? const Color(0xffcccccc) : color.map(rate),
            );
          },
          tooltip: geoTooltip(value: 'rate', suffix: '%'),
        ),
        GeoMark(
          coordId: coord.id,
          features: localGeoBorders(topology, 'states'),
          projection: projection,
          style: (_, _) => const PaintStyle.stroke(
            strokeColor: Color(0xffffffff),
            strokeWidth: 1,
            strokeJoin: StrokeJoin.round,
          ),
        ),
      ],
      legend: const Legend(show: false),
      interactions: [ElementHighlight(), TooltipInteraction()],
    ),
    overlays: [
      Positioned(
        left: 610,
        top: 20,
        child: GeoColorLegend(
          title: '失业率（%，2016 年 8 月）',
          colors: colors,
          min: 1,
          max: 10,
          ticks: List.generate(10, (index) => index + 1),
          discrete: true,
        ),
      ),
    ],
  );
}
