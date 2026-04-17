import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointDotExample = ExampleItem(
  "点图",
  'assets/previews/charts/point/point_dot.png',
  sourceCode: exampleSources['charts/point/point_dot.dart']!,
  option: _buildDotPlot(),
);

/// 点图
ChartOption _buildDotPlot() {
  final dp = AssetDataProvider(asset: 'assets/data/alipay/b6f2ff26-b232-447d-a613-0df5e30104a0.csv');
  return ChartOption(
    marks: [
      LinkMark<Map<String, Object?>>(
        encoders: [
          xField('population'),
          yField('state'),
          Encoder.valueOf(value: PaintStyle.stroke(), dim: Dim.style),
        ],
        dataProvider: dp,
        transforms: [
          GroupYTransform(
            reducers: [
              ReducerItem(resultDim: Dim.x, valueDim: Dim.x, reducer: Reducers.min),
              ReducerItem(resultDim: Dim.x1, valueDim: Dim.x, reducer: Reducers.max),
            ],
          ),
        ],
      ),
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('population'),
          yField('state'),
          Encoder.of(dim: Dim.style, accessor: (e, _) => (e)['age']),
        ],
        dataProvider: dp,
      ),
    ],
  );
}
