import 'dart:convert';
import 'dart:math' as math;

import '../../model/base.dart';
import 'package:material_ui/material_ui.dart' hide Tooltip;
import 'package:flutter/services.dart';
import 'package:graviz/graviz.dart' hide Stack;
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';
import 'local_geo_example.dart';

// 迁移自 https://observablehq.com/@d3/bubble-map/2
final bubbleMapExample = ExampleItem.of(
  '美国县级人口气泡地图',
  'assets/previews/maps/bubble_map.png',
  sourceCode: exampleSources['maps/bubble_map.dart']!,
  builder: (_) => const LocalGeoExample(load: _loadBubbleMap),
);

Future<LocalGeoScene> _loadBubbleMap() async {
  final topologyFuture = loadLocalGeoJson('counties-albers-10m.json');
  final population =
      jsonDecode(await rootBundle.loadString('$d3GeoAssets/population.json')) as List;
  final topology = await topologyFuture;
  final counties = {
    for (final county in GeoFeatureParser.parseMap(topology, object: 'counties'))
      '${county.id}'.padLeft(5, '0'): county,
  };
  final states = {
    for (final state in GeoFeatureParser.parseMap(topology, object: 'states'))
      '${state.id}'.padLeft(2, '0'): state,
  };
  final nation = GeoFeatureParser.parseMap(topology, object: 'nation');
  const projection = GeoProjection(type: GeoProjectionType.identity, fit: GeoFit.none);
  final projector = GeoPathBuilder(
    bounds: const Rect.fromLTWH(0, 0, 975, 610),
    features: nation,
    projection: projection,
  );
  final points = <GeoFeature>[];
  final sourceOrder = <Object?, int>{};
  for (final row in population.skip(1).cast<List>()) {
    final state = '${row[1]}'.padLeft(2, '0');
    final id = '$state${'${row[2]}'.padLeft(3, '0')}';
    final county = counties[id];
    if (county == null) continue;
    final center = projector.centroid(county);
    if (center == null) continue;
    final count = int.parse('${row[0]}');
    sourceOrder[id] = points.length;
    points.add(
      geoFeature(
        id: id,
        type: 'Point',
        coordinates: [center.dx, center.dy],
        properties: {
          'name': '${county.properties?['name']}, ${states[state]?.properties?['name']}',
          'population': count,
          'populationText': '$count'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ','),
        },
      ),
    );
  }
  points.sort((a, b) {
    final byPopulation = (b.properties!['population'] as int).compareTo(
      a.properties!['population'] as int,
    );
    return byPopulation != 0 ? byPopulation : sourceOrder[a.id]!.compareTo(sourceOrder[b.id]!);
  });
  final maxPopulation = points.first.properties!['population'] as int;
  double radius(num value) => 40 * math.sqrt(value / maxPopulation);
  final borders = localGeoBorders(topology, 'states');
  final coord = CustomCoord(id: 'us-population-bubbles');
  return LocalGeoScene(
    size: const Size(975, 610),
    option: ChartOption(
      coord: [coord],
      marks: [
        GeoMark(
          coordId: coord.id,
          features: [...nation, ...borders, ...points],
          projection: projection,
          layerStyle: GeoLayerStyle(
            polygon: (_, _) => const PaintStyle.fill(fillColor: Color(0xffdddddd)),
            line: (_, _) => const PaintStyle.stroke(
              strokeColor: Color(0xffffffff),
              strokeWidth: 1,
              strokeJoin: StrokeJoin.round,
            ),
            point: (_, _) => const PaintStyle(
              fillColor: Color(0x80a52a2a),
              strokeColor: Color(0xffffffff),
              strokeWidth: 0.5,
            ),
          ),
          pointRadiusMapper: (feature, _) => radius(feature.properties!['population'] as int),
          tooltip: geoTooltip(value: 'populationText', suffix: ' 人'),
        ),
      ],
      legend: Legend.none,
      interactions: Interactions.none,
    ),
    overlays: [
      Positioned(
        right: 10,
        bottom: 2,
        width: 100,
        height: 90,
        child: Stack(
          children: [
            for (final count in TickMethods.d3Ticks.ticks(0, maxPopulation, 4).skip(1)) ...[
              Positioned(
                left: 50 - radius(count),
                top: 88 - 2 * radius(count),
                width: 2 * radius(count),
                height: 2 * radius(count),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xffcccccc)),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 90 - 2 * radius(count),
                child: Text(
                  '${(count / 1000000).round()}M',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xff777777), fontSize: 10),
                ),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
