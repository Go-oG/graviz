import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final flightsAirportsExample = ExampleItem(
  '航班机场图',
  'assets/previews/maps/flights_airports.jpg',
  sourceCode: exampleSources['maps/flights_airports.dart']!,
  option: _buildFlightsAirports(),
);

ChartOption _buildFlightsAirports() {
  final coord = CustomCoord(id: 'us-flights');
  const projection = GeoProjection(type: GeoProjectionType.albersUsa);
  const padding = EdgeInsets.all(16);
  return ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider.geoJson('assets/data/antv/us-10m.json', object: 'states'),
        projection: projection,
        padding: padding,
        style: (_, _) =>
            const PaintStyle(fillColor: Color(0xffe5e7eb), strokeColor: Color(0xffffffff), strokeWidth: 0.6),
      ),
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider(
          urls: ['assets/data/antv/airports.json', 'assets/data/antv/flights-airport.json'],
          convert: (sources) {
            final airports = {for (final row in geoRows(sources[0])) row['iata']: row};
            return [
              for (final flight in geoRows(sources[1]))
                if (flight['origin'] == 'SEA' && airports.containsKey(flight['destination']))
                  geoFeature(
                    id: '${flight['origin']}-${flight['destination']}',
                    type: 'LineString',
                    coordinates: [
                      [airports['SEA']!['longitude'], airports['SEA']!['latitude']],
                      [airports[flight['destination']]!['longitude'], airports[flight['destination']]!['latitude']],
                    ],
                    properties: {...flight, 'name': 'SEA → ${flight['destination']}'},
                  ),
            ];
          },
        ),
        projection: projection,
        padding: padding,
        style: (_, _) => const PaintStyle.stroke(strokeColor: Color(0x80374151), strokeWidth: 0.8),
        tooltip: geoTooltip(value: 'count', suffix: ' 班'),
      ),
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider(
          urls: ['assets/data/antv/airports.json'],
          convert: (sources) => [
            for (final airport in geoRows(sources.single))
              geoFeature(
                id: '${airport['iata']}',
                type: 'Point',
                coordinates: [airport['longitude'], airport['latitude']],
                properties: airport,
              ),
          ],
        ),
        projection: projection,
        padding: padding,
        pointRadius: 1.5,
        style: (_, _) => const PaintStyle(fillColor: Color(0xff64748b)),
        tooltip: geoTooltip(value: 'iata'),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}
