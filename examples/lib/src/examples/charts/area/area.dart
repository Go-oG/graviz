import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaExample = ExampleItem(
  "面积图",
  'assets/previews/charts/area/area.png',
  sourceCode: exampleSources['charts/area/area.dart']!,
  option: _buildArea(),
);

/// 面积图
ChartOption _buildArea() {
  return ChartOption(
    padding: areaPadding,
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(tick: null, label: areaAxisLabel, splitLine: areaGrid),
          AxisSpec.ofY(
            title: AxisTitle.ofY('close', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel,
            splitLine: areaGrid,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          ...xyFields('date', 'close', yScale: const ScaleSpec(nice: false, interval: 100)),
        ],
        dataProvider: AssetDataProvider(asset: 'assets/data/antv/aapl.json'),
      ),
    ],
  );
}
