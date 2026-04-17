import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointStackedExample = ExampleItem(
  "堆叠散点图",
  'assets/previews/charts/point/point_stacked.png',
  sourceCode: exampleSources['charts/point/point_stacked.dart']!,
  option: _buildStackScatter(),
);

ChartOption _buildStackScatter() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => 2021 - ((e['birth'] as num?) ?? 0)),
          Encoder.of(dim: Dim.y, accessor: (e, _) => (e)['gender'] == 'M' ? 1 : -1),
          Encoder.of(dim: Dim.style, accessor: (e, _) => (e)['gender']),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/88c601cd-c1ff-4c9b-90d5-740d0b710b7e.json',
        ),
        transforms: [StackMarkTransform()],
      ),
      LineYMark(
        encoders: [Encoder.of(dim: Dim.y, accessor: (e, _) => 0)],
        dataProvider: ConstDataProvider([0]),
      ),
    ],
  );
}
