import '../../model/base.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_geo/graviz_geo.dart';

import '../source_code.g.dart';
import 'geo_data.dart';
import 'local_geo_example.dart';

// 迁移自 https://observablehq.com/@d3/geotiff-contours-ii
final geotiffContoursExample = ExampleItem.of(
  'GeoTIFF 全球温度等值线',
  'assets/previews/maps/geotiff_contours.png',
  sourceCode: exampleSources['maps/geotiff_contours.dart']!,
  builder: (_) => const LocalGeoExample(load: _loadGeotiffContours),
);

Future<LocalGeoScene> _loadGeotiffContours() async {
  // 等值线由 tool/generate_geotiff_contours.mjs 按原始 TIFF 和 D3 算法生成
  final data = await loadLocalGeoJson('sfctmp-contours.geojson');
  final metadata = data['metadata'] as Map;
  final min = (metadata['min'] as num).toDouble();
  final max = (metadata['max'] as num).toDouble();
  return LocalGeoScene(
    size: const Size(960, 500),
    option: ChartOption(
      marks: [
        GeoMark(
          features: GeoFeatureParser.parseMap(data),
          projection: const GeoProjection(
            type: GeoProjectionType.naturalEarth1,
            fit: GeoFit.none,
            precision: 0.1,
          ),
          normalizeWinding: false,
          style: (feature, _) => PaintStyle(
            fillColor: Palette.interpolateMagma(
              (((feature.properties!['value'] as num) - min) / (max - min))
                  .clamp(0.0, 1.0)
                  .toDouble(),
            ),
            strokeColor: const Color(0xff000000),
            strokeWidth: 0.5,
            strokeJoin: StrokeJoin.round,
            strokeCap: StrokeCap.round,
          ),
          tooltip: geoTooltip(value: 'value'),
        ),
      ],
      legend: const Legend(show: false),
      interactions: [TooltipInteraction()],
    ),
  );
}
