import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointBubbleExample = ExampleItem(
  "气泡图",
  'assets/previews/charts/point/point_bubble.png',
  sourceCode: exampleSources['charts/point/point_bubble.dart']!,
  option: _buildBubbleChart(),
);

ChartOption _buildBubbleChart() {
  return ChartOption(
    coord: [
      Cartesian(axisStyles: [AxisSpec.ofY(line: null)]),
    ],
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['Year'].toString()),
          yField('Entity', scale: ScaleSpec(sortDomain: true, reverseDomain: true)),
          Encoder.of(
            dim: Dim.width,
            accessor: (e, _) => (e)['Deaths'],
            scale: ScaleSpec(ranges: [2, 60], start0: false),
          ),
          Encoder.of(
            dim: Dim.height,
            accessor: (e, _) => (e)['Deaths'],
            scale: ScaleSpec(ranges: [2, 60]),
          ),
          styleField('Entity'),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/2b48887c-56fb-437e-a91c-6f48e80e5a91.csv',
        ),
        transforms: [FilterMarkTransform((e) => e[Dim.y] != 'All natural disasters')],
      ),
    ],
  );
}
