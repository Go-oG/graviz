import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointShapeExample = ExampleItem(
  "多形状散点图",
  'assets/previews/charts/point/point_shape.png',
  sourceCode: exampleSources['charts/point/point_shape.dart']!,
  option: _buildMultiShapeScatter(),
);

ChartOption _buildMultiShapeScatter() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('x'),
          yField('y'),
          styleField('category'),
          Encoder.of(
            dim: Dim.shape,
            accessor: (e, _) => (e)['category'],
            scale: ScaleSpec(ranges: [ShapeSpec.circle, ShapeSpec.rect, ShapeSpec.triangle, ShapeSpec.prism]),
          ),
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 5),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/bd73a175-4417-4749-8b88-bc04d955e899.csv',
        ),
      ),
    ],
  );
}
