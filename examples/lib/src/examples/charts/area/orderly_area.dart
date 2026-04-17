import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final orderlyAreaExample = ExampleItem(
  "彩条图",
  'assets/previews/charts/area/orderly_area.png',
  sourceCode: exampleSources['charts/area/orderly_area.dart']!,
  option: _buildOrderlyArea(),
);

ChartOption _buildOrderlyArea() {
  return ChartOption(
    padding: areaPadding,
    coord: [industryAxes(xTitle: 'Date')],
    legend: const Legend(maxWidth: double.infinity, icon: ShapeSpec.rect),
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          industryDate(),
          yField('unemployed', scale: const ScaleSpec(nice: false, interval: 2000)),
          styleField<Map<String, Object?>>('industry'),
        ],
        dataProvider: AssetDataProvider(
          asset: 'assets/data/antv/unemployment-by-industry.json',
        ),
        transforms: [
          StackMarkTransform(sorter: FieldDataRowSorter([Dim.y])),
        ],
        lineStyle: MonotoneXCurve(smooth: 0.4),
      ),
    ],
  );
}
