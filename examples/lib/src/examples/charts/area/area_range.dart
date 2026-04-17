import '../../../data/common.dart';
import '../../../model/base.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaRangeExample = ExampleItem(
  "区间面积图",
  'assets/previews/charts/area/area_range.png',
  sourceCode: exampleSources['charts/area/area_range.dart']!,
  option: _buildRangeArea(),
);

///区间面积图
ChartOption _buildRangeArea() {
  final dp = ConstDataProvider(
    CommonDatas.data13,
    transform: [
      MapTransform((e) {
        return {
          'time': e['time'],
          'low': (e['temperature'] as List).first,
          'high': (e['temperature'] as List)[1],
        };
      }),
    ],
  );

  const yScale = ScaleSpec(start0: false, nice: false, interval: 5);
  final center = xyFields<Map<String, Object?>>('time', 'temperature', yScale: yScale);
  return ChartOption(
    padding: areaPadding,
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: AxisLabel(rotate: Angle.degrees(90))),
          AxisSpec.ofY(splitLine: SplitLine(dash: [3, 3])),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          xField<Map<String, Object?>>('time'),
          yFields(['low', 'high'], scale: yScale),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x4464A9E8)),
          ),
        ],
        dataProvider: dp,
      ),

      LineMark<Map<String, Object?>>(
        encoders: [...center],
        dataProvider: ConstDataProvider(CommonDatas.data14),
      ),
      PointMark<Map<String, Object?>>(
        encoders: [
          ...center,
          Encoder.valueOf(value: 4, dim: Dim.width),
          Encoder.valueOf(value: 4, dim: Dim.height),
        ],
        dataProvider: ConstDataProvider(CommonDatas.data14),
      ),
    ],
  );
}
