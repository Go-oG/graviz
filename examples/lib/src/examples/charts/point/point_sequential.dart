import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointSequentialExample = ExampleItem(
  "渐变色散点图",
  'assets/previews/charts/point/point_sequential.png',
  sourceCode: exampleSources['charts/point/point_sequential.dart']!,
  option: _buildGradientScatter(),
);

ChartOption _buildGradientScatter() {
  return ChartOption(
    coord: [
      Cartesian(axisStyles: [AxisSpec.ofX(label: null, tick: null)]),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('date'),
          yField('value'),
          styleField('value', scale: ScaleSpec(colorInterpolator: Palette.rdBu())),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/56b6b137-e04e-4757-8af5-d75bafaef886.csv',
        ),
      ),
      LineYMark(
        encoders: [
          Encoder.valueOf(value: 0, dim: Dim.y),
          Encoder.valueOf(value: Colors.black, dim: Dim.style),
          Encoder.valueOf(value: 0.2, dim: Dim.opacity),
        ],
        dataProvider: ConstDataProvider(['0']),
      ),
    ],
  );
}
