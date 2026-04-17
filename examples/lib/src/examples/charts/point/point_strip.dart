import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointStripExample = ExampleItem(
  "带子散点图",
  'assets/previews/charts/point/point_strip.png',
  sourceCode: exampleSources['charts/point/point_strip.dart']!,
  option: _buildLinePoint(),
);

/// 带子散点图
ChartOption _buildLinePoint() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('Horsepower'),
          yField('Cylinders'),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.rect),
          Encoder.valueOf(dim: Dim.height, value: 20),
          Encoder.valueOf(dim: Dim.width, value: 1),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/2c813e2d-2276-40b9-a9af-cf0a0fb7e942.csv',
        ),
      ),
    ],
  );
}
