import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaWithNegativeExample = ExampleItem(
  "负数面积图",
  'assets/previews/charts/area/area_with_negative.png',
  sourceCode: exampleSources['charts/area/area_with_negative.dart']!,
  option: _buildNegativeArea(),
);

ChartOption _buildNegativeArea() {
  final data = ConstDataProvider(
    CommonDatas.data8,
    transform: [
      FoldTransform({'north', 'south'}, key: 'type', value: 'value'),
    ],
  );
  const scale = ScaleSpec(nice: false, interval: 100);
  return ChartOption(
    padding: areaPadding,
    legend: const Legend(icon: ShapeSpec.rect),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: areaAxisLabel),
          AxisSpec.ofY(
            label: areaAxisLabel,
            splitLine: areaGrid,
            title: AxisTitle.ofY('value', labelStyle: areaAxisTitleStyle),
          ),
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
          styleField('type'),
          Encoder.valueOf(dim: Dim.opacity, value: 0.3),
        ],
      ),
      LineMark<Map<String, Object?>>(
        dataProvider: data,
        encoders: [
          ...xyFields('year', 'value', yScale: scale),
          styleField('type'),
        ],
      ),
    ],
  );
}
