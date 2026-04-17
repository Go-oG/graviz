import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointLogExample = ExampleItem(
  "对数气泡图",
  'assets/previews/charts/point/point_log.png',
  sourceCode: exampleSources['charts/point/point_log.dart']!,
  option: _buildLogBubbleChart(),
);

ChartOption _buildLogBubbleChart() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('GDP'),
          yField('LifeExpectancy'),
          styleField('continent'),
          Encoder.of(
            dim: Dim.width,
            accessor: (e, _) => (e)['Population'],
            scale: ScaleSpec(type: ScaleType.log),
          ),
          Encoder.of(
            dim: Dim.height,
            accessor: (e, _) => (e)['Population'],
            scale: ScaleSpec(type: ScaleType.log),
          ),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/alipay/bubble.json'),
      ),
    ],
  );
}
