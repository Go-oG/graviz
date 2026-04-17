import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineBarExample = ExampleItem(
  '柱线混合',
  'assets/previews/charts/dual/line_bar.png',
  sourceCode: exampleSources['charts/dual/line_bar.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = ConstDataProvider(queueData);
  const peopleColor = Color(0xFFFFA047);
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(28, 34, 28, 29),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          queueTimeAxis,
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            title: AxisTitle.ofY(
              'Waiting',
              labelStyle: LabelStyle(
                textStyle: TextStyle(color: queueBlue, fontFamily: 'NotoSansSC', fontSize: 14),
              ),
            ),
            splitLine: queueGrid,
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'people',
            align: Align.end,
            title: AxisTitle.ofY(
              'People',
              labelStyle: LabelStyle(
                textStyle: TextStyle(color: peopleColor, fontFamily: 'NotoSansSC', fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        encoders: [
          xField('time', scale: const ScaleSpec(innerPadding: 0.1, outerPadding: 0.1)),
          yField('waiting', scale: const ScaleSpec(domains: [0, 9], nice: false, splitCount: 5)),
          Encoder.valueOf(dim: Dim.style, value: queueBlue),
        ],
        dataProvider: data,
      ),
      LineMark<Map<String, Object?>>(
        lineStyle: MonotoneXCurve(smooth: 1),
        encoders: [
          xField('time', scale: const ScaleSpec(innerPadding: 0.1, outerPadding: 0.1)),
          yField(
            'people',
            scaleId: 'people',
            scale: const ScaleSpec(domains: [1, 5], splitCount: 4),
          ),
          Encoder.valueOf(dim: Dim.style, value: peopleColor),
          Encoder.valueOf(dim: Dim.width, value: 1.5),
        ],
        dataProvider: data,
      ),
    ],
  );
}
