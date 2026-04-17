import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaStackedBasicExample = ExampleItem(
  "简单堆叠面积图",
  'assets/previews/charts/area/area_stacked_basic.png',
  sourceCode: exampleSources['charts/area/area_stacked_basic.dart']!,
  option: _buildSimpleStackedArea(),
);

/// 简单堆叠面积图
ChartOption _buildSimpleStackedArea() {
  final data = ConstDataProvider(CommonDatas.data9);
  const scale = ScaleSpec(nice: false, interval: 1000);
  return ChartOption(
    padding: areaPadding,
    legend: const Legend(icon: ShapeSpec.rect),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: areaAxisLabel),
          AxisSpec.ofY(label: areaAxisLabel, splitLine: areaGrid),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          xField('year'),
          Encoder.of(
            dim: Dim.y,
            fieldName: 'value',
            accessor: (row, _) => [0, row['value']],
            scale: scale,
          ),
          styleField('country'),
          Encoder.valueOf(dim: Dim.opacity, value: 0.3),
        ],
      ),
      LineMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          ...xyFields('year', 'value', yScale: scale),
          styleField('country'),
        ],
      ),
    ],
  );
}
