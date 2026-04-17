import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/multi_data.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final multiLineExample = ExampleItem(
  '多轴图',
  'assets/previews/charts/dual/multi_line.webp',
  sourceCode: exampleSources['charts/dual/multi_line.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = ConstDataProvider(MultiData.data1);
  final month = xField<Map<String, Object>>(
    'Month',
    scale: const ScaleSpec(innerPadding: 0.5, outerPadding: 0.72),
  );
  const temperatureColor = Color(0xFFAE717A);
  const evaporationColor = Color(0xFF5470C6);
  const precipitationColor = Color(0xFF8EB478);
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(12, 40, 12, 8),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(
            label: dualAxisLabel,
            tick: dualAxisTick,
            title: AxisTitle('Month', align: Align.center, labelStyle: dualAxisTitleStyle),
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'Temperature',
            title: AxisTitle.ofY(
              'Temperature (°C)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  color: temperatureColor,
                  fontFamily: 'NotoSansSC',
                  fontSize: 14,
                ),
              ),
            ),
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'Evaporation',
            align: Align.end,
            title: AxisTitle.ofY(
              'Evaporation (ml)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  color: evaporationColor,
                  fontFamily: 'NotoSansSC',
                  fontSize: 14,
                ),
              ),
            ),
            splitLine: SplitLine(),
          ),
          AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            scaleId: 'Precipitation',
            align: Align.end,
            title: AxisTitle.ofY(
              'Precipitation (ml)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  color: precipitationColor,
                  fontFamily: 'NotoSansSC',
                  fontSize: 14,
                ),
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
            scaleId: 'Temperature',
            scale: const ScaleSpec(domains: [2, 30], splitCount: 14, nice: false),
          ),
          Encoder.valueOf(dim: Dim.style, value: temperatureColor),
        ],
        dataProvider: data,
      ),
      IntervalMark<Map<String, Object>>(
        encoders: [
          month,
          yField(
            'Evaporation',
            scaleId: 'Evaporation',
            scale: const ScaleSpec(domains: [0, 200], splitCount: 10),
          ),
          Encoder.valueOf(dim: Dim.style, value: Color(0xCC5470C6)),
        ],
        dataProvider: data,
      ),
      LineMark<Map<String, Object>>(
        dash: const [2, 2],
        encoders: [
          month,
          yField(
            'Precipitation',
            scaleId: 'Precipitation',
            scale: const ScaleSpec(start0: false, nice: false, splitCount: 9),
          ),
          Encoder.valueOf(dim: Dim.style, value: precipitationColor),
          Encoder.valueOf(dim: Dim.width, value: 1.5),
        ],
        dataProvider: data,
      ),
    ],
  );
}
