import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final binColorExample = ExampleItem(
  "颜色分箱",
  'assets/previews/analysis/bin/bin_color.jpg',
  sourceCode: exampleSources['analysis/bin/bin_color.dart']!,
  option: _binColor(),
);

ChartOption _binColor() {
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(28, 49, 42, 16),
    coord: [binAxes(xTitle: imdbRating, yTitle: rottenTomatoesRating, solidGrid: true)],
    marks: [
      PolygonMark<Map<String, Object?>>(
        encoders: [
          xField(imdbRating, scale: const ScaleSpec(domains: [1.6, 9.4], splitCount: 8, nice: false, start0: false)),
          yField(rottenTomatoesRating, scale: const ScaleSpec(domains: [0, 105], splitCount: 10, nice: false)),
          countEncoder(Dim.style, scale: ScaleSpec(colorInterpolator: Palette.ylGnBu())),
        ],
        dataProvider: AssetDataProvider(asset: moviesAsset),
        transforms: [
          BinTransform(thresholdsX: 40, thresholdsY: 20, groupBy: const [], reducers: {Dim.style: Reducers.count}),
        ],
      ),
    ],
    interactions: [
      ElementHighlight(),
      TooltipInteraction(shared: false, toolTip: Tooltip()),
    ],
  );
}
