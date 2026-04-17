import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/radials_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final radialStackedExample = ExampleItem(
  "径向堆叠条形图",
  'assets/previews/charts/radial/radial_stacked.png',
  sourceCode: exampleSources['charts/radial/radial_stacked.dart']!,
  option: _build(),
);

ChartOption _build() {
  final dp = ConstDataProvider<Map<String, Object?>>(
    RadialsData.populationByAge,
    transform: [
      FoldTransform(RadialsData.populationAgeFields, key: '年龄段', value: '人口数量', retains: ['State']),
    ],
  );

  return ChartOption(
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: const AnimationSpec(update: AnimData(animation: WaveInAnimation())),
        encoders: [
          xField('State', scale: const ScaleSpec(outerPadding: 0.1)),
          yField('人口数量', scale: const ScaleSpec(domains: [0, 200000], nice: false, splitCount: 10)),
          Encoder.of(
            dim: Dim.style,
            accessor: (e, _) => e['年龄段'],
            scale: const ScaleSpec(
              domains: RadialsData.populationAgeDomains,
              ranges: [Color(0xFF6B9BFA), Color(0xFF6ADCAF), Color(0xFF6D7E9D)],
            ),
          ),
        ],
        dataProvider: dp,
        transforms: const [StackMarkTransform()],
      ),
    ],
    coord: [
      Polar(
        transposed: true,
        centerY: const Num.percent(0.518),
        outerRadius: const Num.percent(0.915),
        padding: const EdgeInsets.symmetric(horizontal: 29, vertical: 16),
        axisStyles: [
          AxisSpec.ofX(tick: null, label: radialBandLabels(fontSize: 15)),
          AxisSpec.ofY(
            line: const AxisLine(width: 0.6, style: radialAxisStroke),
            tick: radialTick,
            splitLine: const SplitLine(dash: [4, 4]),
            label: AxisLabel(
              inside: false,
              showMaxLabel: false,
              padding: 4,
              formatter: (e) => (e as num).toStringAsFixed(0),
              style: const LabelStyle(
                textStyle: TextStyle(fontSize: 15, color: radialAxisColor, fontFamily: 'NotoSansSC'),
              ),
            ),
          ),
        ],
      ),
    ],
    legend: const Legend(
      position: Position.bottom,
      align: Align.center,
      icon: ShapeSpec.rect,
      hGap: 14,
      margin: EdgeInsets.fromLTRB(8, 10, 8, 18),
    ),
    theme: ChartTheme.light.copyWith(
      legendTextStyle: const LabelStyle(
        textStyle: TextStyle(fontSize: 15, color: radialTextColor, fontFamily: 'NotoSansSC'),
      ),
      legendIconSize: const Size.square(10),
    ),
    toolTip: const Tooltip(
      item: FieldTooltipItemSpec(titleDim: Dim.y, valueDim: Dim.x),
    ),
    interactions: [ElementHighlightByX(), TooltipInteraction(shared: true)],
  );
}
