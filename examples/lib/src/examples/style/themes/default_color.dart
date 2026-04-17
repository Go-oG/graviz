import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final defaultColorExample = ExampleItem(
  'Default Color',
  'assets/previews/style/themes/default_color.png',
  sourceCode: exampleSources['style/themes/default_color.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.all(10),
    legend: const Legend(show: false),
    theme: ChartTheme.light.copyWith(palette: const [Color(0xff669afa)]),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: AxisLabel(style: _label)),
          AxisSpec.ofY(label: AxisLabel(style: _label)),
        ],
      ),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/movies.json'),
        encoders: [
          xField('IMDB Rating', scale: const ScaleSpec(domains: [0, 10], nice: false, interval: 2)),
          yField(
            'Rotten Tomatoes Rating',
            scale: const ScaleSpec(domains: [0, 120], nice: false, interval: 20),
          ),
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 5),
        ],
        transforms: [const BinTransform(thresholdsX: 20, thresholdsY: 12)],
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction()],
  ),
);

const _label = LabelStyle(
  textStyle: TextStyle(color: Color(0xff333333), fontSize: 10, fontFamily: 'NotoSansSC'),
);
