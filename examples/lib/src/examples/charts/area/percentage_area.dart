import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final percentageAreaExample = ExampleItem(
  "归一化堆叠面积图",
  'assets/previews/charts/area/percentage_area.png',
  sourceCode: exampleSources['charts/area/percentage_area.dart']!,
  option: _buildNormalizedStackArea(),
);

/// 归一化堆叠面积图
ChartOption _buildNormalizedStackArea() {
  return ChartOption(
    padding: areaPadding,
    coord: [industryAxes()],
    legend: const Legend(maxWidth: double.infinity, icon: ShapeSpec.rect),
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          industryDate(),
          yField('unemployed', scale: const ScaleSpec(nice: false, interval: 0.2)),
          styleField<Map<String, Object?>>('industry'),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/unemployment-by-industry.json'),
        transforms: [StackMarkTransform(), NormalizeMarkTransform()],
      ),
    ],
  );
}
