import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaBasicExample = ExampleItem(
  "简单面积图",
  'assets/previews/charts/area/area_basic.png',
  sourceCode: exampleSources['charts/area/area_basic.dart']!,
  option: _buildBasicArea(),
);

ChartOption _buildBasicArea() {
  final dp = ConstDataProvider(CommonDatas.data12);
  return ChartOption(
    padding: areaPadding,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: areaAxisLabel),
          AxisSpec.ofY(label: areaAxisLabel, splitLine: areaGrid),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object>>(
        encoders: [
          ...xyFields<Map<String, Object>>(
            'year',
            'value',
            yScale: const ScaleSpec(nice: false, interval: 5000),
          ),
          Encoder.valueOf(dim: Dim.opacity, value: 0.2),
        ],
        dataProvider: dp,
      ),
      LineMark(
        encoders: [
          ...xyFields<Map<String, Object>>(
            'year',
            'value',
            yScale: const ScaleSpec(nice: false, interval: 5000),
          ),
        ],
        dataProvider: dp,
      ),
    ],
  );
}
