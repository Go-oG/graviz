import 'dart:ui';

import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';

final pointBasicExample = ExampleItem(
  "散点图",
  'assets/previews/charts/point/point_basic.png',
  sourceCode: exampleSources['charts/point/point_basic.dart']!,
  option: _buildBasicScatter(),
);

/// 简单散点图
ChartOption _buildBasicScatter() {
  return ChartOption(
    marks: [
      PointMark<Map<String, Object?>>(
        encoders: [
          xField('height'),
          yField('weight'),
          Encoder.of(
            dim: Dim.style,
            fieldName: '',
            accessor: (e, _) => PaintStyle.fill(fillColor: const Color(0xff1677ff).withAlpha(180)),
          ),
          Encoder.valueOf(dim: Dim.shape, value: ShapeSpec.circle),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/alipay/6b4aa721-b039-49b9-99d8-540b3f87d339.json',
        ),
      ),
    ],
  );
}
