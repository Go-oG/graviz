import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';

final londonTubeLinesExample = ExampleItem(
  '伦敦地铁图',
  'assets/previews/maps/london_tube_lines.jpg',
  sourceCode: exampleSources['maps/london_tube_lines.dart']!,
  option: _buildLondonTubeLines(),
);

ChartOption _buildLondonTubeLines() {
  final coord = CustomCoord(id: 'london');
  const projection = GeoProjection(type: GeoProjectionType.mercator);
  const padding = EdgeInsets.all(16);
  const lineColors = {
    'Bakerloo': Color(0xff894e24),
    'Central': Color(0xffdc241e),
    'Circle': Color(0xffffce00),
    'District': Color(0xff017229),
    'DLR': Color(0xff00afad),
    'Hammersmith & City': Color(0xffd799af),
    'Jubilee': Color(0xff6a7278),
    'Metropolitan': Color(0xff721154),
    'Northern': Color(0xff000000),
    'Piccadilly': Color(0xff0018a8),
    'Victoria': Color(0xff00a0e2),
    'Waterloo & City': Color(0xff6abbaa),
  };
  return ChartOption(
    coord: [coord],
    marks: [
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider.geoJson('assets/data/antv/londonBoroughs.json', object: 'boroughs'),
        projection: projection,
        padding: padding,
        encoders: [
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle(fillColor: Color(0xffe5e7eb), strokeColor: Color(0xffffffff), strokeWidth: 1),
          ),
        ],
      ),
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider.geoJson('assets/data/antv/londonTubeLines.json', object: 'line'),
        projection: projection,
        padding: padding,
        encoders: [
          Encoder.of(
            dim: Dim.style,
            accessor: (feature, _) =>
                PaintStyle.stroke(strokeColor: lineColors[feature.id] ?? const Color(0xff64748b), strokeWidth: 2),
          ),
        ],
        tooltip: geoTooltip(),
      ),
      GeoMark(
        coordId: coord.id,
        dataProvider: GeoExampleDataProvider(
          urls: ['assets/data/antv/londonCentroids.json'],
          convert: (sources) => [
            for (final borough in geoRows(sources.single))
              geoFeature(
                id: borough['name'] as String,
                type: 'Point',
                coordinates: [borough['cx'], borough['cy']],
                properties: borough,
              ),
          ],
        ),
        projection: projection,
        padding: padding,
        pointRadius: 0.1,
        style: (_, _) => const PaintStyle(fillColor: Color(0x0164748b)),
        encoders: [geoField('name', Dim.label)],
        label: DataLabel(
          text: (e)=>LabelFormatters.ofDim(e, Dim.label),
          position: (_) => LabelPosition.center,
          style: (_) => const LabelStyle(textStyle: TextStyle(fontSize: 8, color: Color(0x9964748b))),
        ),
      ),
    ],
    legend: const Legend(show: false),
    interactions: [ElementHighlight(), TooltipInteraction()],
  );
}
