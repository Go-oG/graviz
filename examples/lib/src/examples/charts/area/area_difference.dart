import '../../../model/base.dart';
import 'package:examples/src/data/asset_data_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:graviz/graviz.dart';

import '../../source_code.g.dart';
import 'shared.dart';

final areaDifferenceExample = ExampleItem(
  "差分面积图",
  'assets/previews/charts/area/area_difference.png',
  sourceCode: exampleSources['charts/area/area_difference.dart']!,
  option: _buildDiffArea(),
);

ChartOption _buildDiffArea() {
  final areaDp = AssetDataProvider(
    asset: 'assets/data/antv/temperature-compare.json',
    transform: [
      FoldTransform(<String>{"New York", "San Francisco"}, key: "city", value: "temperature"),
    ],
  );

  final dp2 = AssetDataProvider(asset: 'assets/data/antv/temperature-compare.json');

  final xEncoder = Encoder<Map<String, Object?>>.of(
    dim: Dim.x,
    accessor: (e, _) => areaDatePosition(DateTime.parse(e['date'] as String)),
    fieldName: 'date',
    scale: const ScaleSpec(start0: false, nice: false, tickMethod: AreaCalendarTicks(3)),
  );
  const yScale = ScaleSpec(start0: false, nice: false, interval: 10);
  return ChartOption(
    padding: areaPadding,
    legend: const Legend(icon: ShapeSpec.rect),
    coord: [
      Cartesian(
        axisStyles: [
          AxisSpec.ofX(
            label: areaAxisLabel.copyWith(formatter: areaCalendarLabel),
            splitLine: areaGrid,
          ),
          const AxisSpec.ofY(
            title: AxisTitle.ofY('temperature', labelStyle: areaAxisTitleStyle),
            label: areaAxisLabel,
            splitLine: areaGrid,
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        lineStyle: const StepLineStyle.after(),
        encoders: [
          xEncoder,
          yField('temperature', scale: yScale),
          styleField('city'),
        ],
        dataProvider: areaDp,
        transforms: [DiffYTransform()],
      ),
      LineMark<Map<String, Object?>>(
        lineStyle: const StepLineStyle.after(),
        encoders: [
          xEncoder,
          yField('San Francisco', scale: yScale),
          Encoder.valueOf(
            value: PaintStyle.stroke(strokeColor: Colors.black87),
            dim: Dim.style,
          ),
        ],
        dataProvider: dp2,
      ),
    ],
  );
}
