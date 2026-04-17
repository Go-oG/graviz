import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointOneDimensionExample = ExampleItem(
  "一维散点图",
  'assets/previews/charts/point/point_one_dimension.png',
  sourceCode: exampleSources['charts/point/point_one_dimension.dart']!,
  option: _buildOneDimPoint(),
);

///一维散点图
ChartOption _buildOneDimPoint() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('height'),
          Encoder.of(dim: Dim.y, accessor: (e, _) => '0'),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/6b4aa721-b039-49b9-99d8-540b3f87d339.json',
        ),
      ),
    ],
  );
}
