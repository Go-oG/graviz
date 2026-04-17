import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:graviz/graviz.dart' hide Align, Stack;
import 'package:graviz_geo/graviz_geo.dart';

import '../../../model/base.dart';
import '../../maps/geo_data.dart';
import '../../source_code.g.dart';
import 'heatmap_layer.dart';

const _coordId = 'heatmap-map';
const _mapSize = Size(960, 640);
final _mapOption = _buildMap();

final heatmapExample = ExampleItem(
  '密度热力图',
  'assets/previews/charts/heatmap/heatmap.jpg',
  sourceCode: exampleSources['charts/heatmap/heatmap.dart']!,
  option: _mapOption,
  builder: (_) => Center(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox.fromSize(
        size: _mapSize,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Chart(_mapOption),
            const Positioned(
              right: 6,
              bottom: 5,
              child: ColoredBox(
                color: Color(0xEFFFFFFF),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  child: Text(
                    '示意底图 · 模拟点位',
                    style: TextStyle(color: Color(0xFF384352), fontSize: 11),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

ChartOption _buildMap() {
  final source = AssetDataProvider(asset: 'assets/data/antv/heatmap.json');
  final samples = TransformDataProvider(
    source: source,
    converter: (rows) => [
      for (final row in rows) {...row, 'y': 500 - (row['l'] as num)},
    ],
  );
  final bounds = [
    geoFeature(
      id: 'heatmap-bounds',
      type: 'MultiPoint',
      coordinates: const [
        [0, 0],
        [960, 640],
      ],
    ),
  ];
  return ChartOption(
    coord: [CustomCoord(id: _coordId)],
    marks: [
      GeoMark(
        coordId: _coordId,
        dataProvider: GeoExampleDataProvider.geoJson('assets/data/geo/heatmap/basemap.geojson'),
        projection: const GeoProjection(type: GeoProjectionType.identity),
        fitFeatures: bounds,
        backgroundColor: const Color(0xFFF1F2ED),
        style: _mapStyle,
      ),
      heatmapLayer(
        coordId: _coordId,
        source: samples,
        density: const KdeDensityTransform(
          fields: ['g', 'y'],
          weightField: 'tmp',
          extent: [
            [0, 1000],
            [0, 500],
          ],
          steps: heatmapResolution,
          bandwidth: 17,
        ),
        opacity: 0.77,
        peakFraction: 0.65,
      ),
    ],
    legend: const Legend(show: false),
    toolTip: null,
    interactions: const [],
  );
}

PaintStyle _mapStyle(GeoFeature feature, int _) => switch (feature.properties?['kind']) {
  'water' => const PaintStyle.fill(fillColor: Color(0xFFB4C9E7)),
  'green' => const PaintStyle.fill(fillColor: Color(0xFFD6E2CD)),
  'main' => const PaintStyle.stroke(strokeColor: Color(0xFFE5BA82), strokeWidth: 2.6),
  'secondary' => const PaintStyle.stroke(strokeColor: Color(0xFFF0E8D9), strokeWidth: 2),
  _ => const PaintStyle.stroke(strokeColor: Color(0xFFFDFDFC), strokeWidth: 1.25),
};
