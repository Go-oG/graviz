import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final binXExample = ExampleItem(
  "直方图",
  'assets/previews/analysis/bin/bin_x.png',
  sourceCode: exampleSources['analysis/bin/bin_x.dart']!,
  option: _binX(),
);

ChartOption _binX() {
  return ChartOption(
    padding: binPadding,
    coord: [binAxes(xTitle: 'rate', yTitle: 'count', yTitleGap: 14)],
    interactions: [
      TooltipInteraction(toolTip: Tooltip()),
      ElementHighlight(),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('rate', scale: const ScaleSpec(domains: [1.5, 26.5], interval: 5, nice: false, start0: false)),
          countEncoder(Dim.y, scale: const ScaleSpec(interval: 100, nice: false)),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: binBlue),
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/unemployment2.json'),
        shapeBuilder: binColumn,
        transforms: [
          BinXTransform(thresholds: 50, groupBy: const [], reducers: {Dim.y: Reducers.count}),
        ],
      ),
    ],
  );
}
