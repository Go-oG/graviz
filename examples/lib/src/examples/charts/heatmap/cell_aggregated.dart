import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final cellAggregatedExample = ExampleItem(
  "聚合热力图",
  'assets/previews/charts/heatmap/cell_aggregated.jpg',
  sourceCode: exampleSources['charts/heatmap/cell_aggregated.dart']!,
  option: _aggregatedHeatmap(),
);

ChartOption _aggregatedHeatmap() {
  return ChartOption(
    marks: [
      CellMark<Map<String, Object?>>(
        animation: AnimationSpec(enter: AnimData(animation: FadeInAnimation())),
        encoders: [
          xOf((e) =>
                (DateTime.parse(e['date'] as String).day).toString()),
          yOf((e) =>
                ((DateTime.parse(e['date'] as String)).month - 1).toString()),
          styleOf((e) => e['temp_max'], scale: ScaleSpec(colorInterpolator: Palette.gnBu())),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/seattle-weather.json',
        ),
        transforms: [
          GroupTransform.max(Dim.style),
        ],
        shapeBuilder: (v, t, desc) async =>
            RectShape.fromRect(desc.boundary.asRect.deflate(0.5)),
      ),
    ],
  );
}
