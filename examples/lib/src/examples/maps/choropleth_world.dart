import 'dart:math' as math;

import '../../model/base.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';
import 'local_geo_example.dart';

// 迁移自 https://observablehq.com/@d3/world-choropleth/2
final choroplethWorldExample = ExampleItem.of(
  '世界健康预期寿命地图',
  'assets/previews/maps/choropleth_world.png',
  sourceCode: exampleSources['maps/choropleth_world.dart']!,
  builder: (_) => const LocalGeoExample(load: _loadWorldChoropleth),
);

const _countryNames = {
  'Antigua and Barbuda': 'Antigua and Barb.',
  'Bolivia (Plurinational State of)': 'Bolivia',
  'Bosnia and Herzegovina': 'Bosnia and Herz.',
  'Brunei Darussalam': 'Brunei',
  'Central African Republic': 'Central African Rep.',
  'Cook Islands': 'Cook Is.',
  "Democratic People's Republic of Korea": 'North Korea',
  'Democratic Republic of the Congo': 'Dem. Rep. Congo',
  'Dominican Republic': 'Dominican Rep.',
  'Equatorial Guinea': 'Eq. Guinea',
  'Iran (Islamic Republic of)': 'Iran',
  "Lao People's Democratic Republic": 'Laos',
  'Marshall Islands': 'Marshall Is.',
  'Micronesia (Federated States of)': 'Micronesia',
  'Republic of Korea': 'South Korea',
  'Republic of Moldova': 'Moldova',
  'Russian Federation': 'Russia',
  'Saint Kitts and Nevis': 'St. Kitts and Nevis',
  'Saint Vincent and the Grenadines': 'St. Vin. and Gren.',
  'Sao Tome and Principe': 'São Tomé and Principe',
  'Solomon Islands': 'Solomon Is.',
  'South Sudan': 'S. Sudan',
  'Swaziland': 'eSwatini',
  'Syrian Arab Republic': 'Syria',
  'The former Yugoslav Republic of Macedonia': 'Macedonia',
  'United Republic of Tanzania': 'Tanzania',
  'Venezuela (Bolivarian Republic of)': 'Venezuela',
  'Viet Nam': 'Vietnam',
};

Future<LocalGeoScene> _loadWorldChoropleth() async {
  final topologyFuture = loadLocalGeoJson('countries-50m.json');
  final rows = await loadLocalGeoCsv('hale.csv');
  final topology = await topologyFuture;
  final values = <String, double>{};
  for (final row in rows) {
    final value = double.tryParse('${row['hale']}');
    final name = row['country'] as String;
    if (value != null && value.isFinite) values[_countryNames[name] ?? name] = value;
  }
  final min = values.values.reduce(math.min);
  final max = values.values.reduce(math.max);
  final countries = [
    for (final country in GeoFeatureParser.parseMap(topology, object: 'countries'))
      GeoFeature(
        id: '${country.id}:${country.properties?['name']}',
        geometry: country.geometry,
        properties: {...?country.properties, 'hale': values[country.properties?['name']]},
      ),
  ];
  final sphere = [GeoSphere()];
  final coord = CustomCoord(id: 'world-health');
  const projection = GeoProjection(type: GeoProjectionType.equalEarth);
  const padding = EdgeInsets.fromLTRB(2, 48, 2, 0);
  return LocalGeoScene(
    size: const Size(928, 510),
    option: ChartOption(
      coord: [coord],
      marks: [
        GeoMark(
          coordId: coord.id,
          features: sphere,
          fitFeatures: sphere,
          projection: projection,
          padding: padding,
          style: (_, _) =>
              const PaintStyle(fillColor: Color(0xffffffff), strokeColor: Color(0xff000000)),
        ),
        GeoMark(
          coordId: coord.id,
          features: countries,
          fitFeatures: sphere,
          projection: projection,
          padding: padding,
          style: (feature, _) {
            final value = feature.properties?['hale'] as double?;
            return PaintStyle.fill(
              fillColor: value == null
                  ? const Color(0xffcccccc)
                  : Palette.interpolateYlGnBu((value - min) / (max - min)),
            );
          },
          tooltip: geoTooltip(value: 'hale', suffix: ' 年'),
        ),
        GeoMark(
          coordId: coord.id,
          features: localGeoBorders(topology, 'countries'),
          fitFeatures: sphere,
          projection: projection,
          padding: padding,
          style: (_, _) => const PaintStyle.stroke(strokeColor: Color(0xffffffff), strokeWidth: 1),
        ),
      ],
      legend: const Legend(show: false),
      interactions: [ElementHighlight(), TooltipInteraction()],
    ),
    overlays: [
      Positioned(
        left: 20,
        top: 0,
        child: GeoColorLegend(
          title: '健康预期寿命（年，2016）',
          colors: List.generate(65, (index) => Palette.interpolateYlGnBu(index / 64)),
          min: min,
          max: max,
          ticks: TickMethods.d3Ticks.ticks(min, max, 5),
        ),
      ),
    ],
  );
}
