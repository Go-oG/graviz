import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointJitterExample = ExampleItem(
  "扰动散点图",
  'assets/previews/charts/point/point_jitter.png',
  sourceCode: exampleSources['charts/point/point_jitter.dart']!,
  option: _buildJitterScatter(),
);

ChartOption _buildJitterScatter() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          Encoder.of(dim: Dim.x, accessor: (e, _) => e['Cylinders']!.toString()),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['Cylinders']!.toString(),
            scale: ScaleSpec(type: ScaleType.ordinal),
          ),
          yField('Horsepower'),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/2c813e2d-2276-40b9-a9af-cf0a0fb7e942.csv',
        ),
        transforms: [SortXMarkTransform(), JitterXTransform(paddingX: 0.15)],
      ),
    ],
  );
}
