import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/multi_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final multiLineSyncExample = ExampleItem(
  '多轴图同步刻度',
  'assets/previews/charts/dual/multi_line_sync.png',
  sourceCode: exampleSources['charts/dual/multi_line_sync.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = ConstDataProvider(MultiData.data1);
  final month = xField<Map<String, Object>>(
    'Month',
    scale: const ScaleSpec(innerPadding: 0.44, outerPadding: 0.42),
  );
  const temperature = Color(0xFFEE6666);
  const evaporation = Color(0xFF5470C6);
  const precipitation = Color(0xFF91CC75);
  const volumeScale = ScaleSpec(domains: [0, 250], splitCount: 5);
  const grid = PaintStyle.stroke(strokeColor: temperature);
  const axisLabel = AxisLabel(
    style: LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 18, color: Color(0xFF96999E)),
    ),
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(45, 48, 64, 76),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        syncAxisTicks: true,
        axisStyles: const [
          AxisSpec.ofX(
            label: axisLabel,
            tick: dualAxisTick,
            title: AxisTitle('Month', align: Align.center, labelStyle: dualAxisTitleStyle),
          ),
          AxisSpec.ofY(
            label: axisLabel,
            tick: dualAxisTick,
            scaleId: 'temperature',
            title: AxisTitle.ofY(
              'Temperature (°C)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(color: temperature, fontFamily: 'NotoSansSC', fontSize: 18),
              ),
            ),
            splitLine: SplitLine(dash: [4, 5], s1: grid, s2: grid),
          ),
          AxisSpec.ofY(
            label: axisLabel,
            tick: dualAxisTick,
            scaleId: 'evaporation',
            align: Align.end,
            title: AxisTitle.ofY(
              'Evaporation (ml)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(color: evaporation, fontFamily: 'NotoSansSC', fontSize: 18),
              ),
            ),
          ),
          AxisSpec.ofY(
            label: axisLabel,
            tick: dualAxisTick,
            scaleId: 'precipitation',
            align: Align.end,
            title: AxisTitle.ofY(
              'Precipitation (ml)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(color: precipitation, fontFamily: 'NotoSansSC', fontSize: 18),
              ),
            ),
          ),
        ],
      ),
    ],
    marks: [
      LineMark<Map<String, Object>>(
        lineStyle: MonotoneXCurve(smooth: 1),
        encoders: [
          month,
          yField(
            'Temperature',
            scaleId: 'temperature',
            scale: const ScaleSpec(domains: [0, 25], splitCount: 5),
          ),
          Encoder.valueOf(dim: Dim.style, value: temperature),
          Encoder.valueOf(dim: Dim.width, value: 1.5),
        ],
        dataProvider: data,
      ),
      IntervalMark<Map<String, Object>>(
        encoders: [
          month,
          yField('Evaporation', scaleId: 'evaporation', scale: volumeScale),
          Encoder.valueOf(dim: Dim.style, value: Color(0xCC5470C6)),
          Encoder.valueOf(dim: Dim.series, value: 'Evaporation'),
        ],
        transforms: const [DodgeTransform()],
        dataProvider: data,
      ),
      IntervalMark<Map<String, Object>>(
        encoders: [
          month,
          yField('Precipitation', scaleId: 'precipitation', scale: volumeScale),
          Encoder.valueOf(dim: Dim.style, value: precipitation),
          Encoder.valueOf(dim: Dim.series, value: 'Precipitation'),
        ],
        transforms: const [DodgeTransform()],
        dataProvider: data,
      ),
    ],
    interactions: [ElementHighlight(), TooltipInteraction(shared: true)],
  );
}
