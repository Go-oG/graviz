import 'package:examples/src/data/asset_data_provider.dart';
import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final dualAggregatedLineAreaExample = ExampleItem(
  '聚合线面双轴图',
  'assets/previews/charts/dual/dual_aggregated_line_area.jpg',
  sourceCode: exampleSources['charts/dual/dual_aggregated_line_area.dart']!,
  option: _build(),
);

ChartOption _build() {
  final data = AssetDataProvider(
    asset: 'assets/data/antv/weather.json',
    transform: [
      FilterTransform((row) => row['location'] == 'Seattle'),
      MapTransform((row) => {...row, 'month': DateTime.parse(row['date'] as String).month - 1}),
      const AggregateTransform(
        groupBy: ['month'],
        fields: ['temp_min', 'temp_max', 'precipitation'],
        operations: [AggregateOp.mean, AggregateOp.mean, AggregateOp.mean],
        asFields: ['temp_min', 'temp_max', 'precipitation'],
      ),
    ],
  );
  final month = xField<Map<String, Object?>>(
    'month',
    scale: const ScaleSpec(domains: [0, 11], splitCount: 11),
  );
  const temperatureColor = Color(0xFF85C5A6);
  const precipitationColor = Color(0xFF48738A);
  const axisLabel = AxisLabel(
    style: LabelStyle(
      textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 18, color: Color(0xFF666666)),
    ),
  );
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(24, 60, 24, 56),
    legend: const Legend(show: false),
    coord: [
      Cartesian(
        axisStyles: const [
          AxisSpec.ofX(label: axisLabel, tick: dualAxisTick, splitLine: SplitLine()),
          AxisSpec.ofY(
            label: axisLabel,
            tick: dualAxisTick,
            title: AxisTitle.ofY(
              'Avg. Temperature (°C)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  color: temperatureColor,
                  fontFamily: 'NotoSansSC',
                  fontSize: 18,
                ),
              ),
            ),
            splitLine: SplitLine(),
          ),
          AxisSpec.ofY(
            label: axisLabel,
            tick: dualAxisTick,
            scaleId: 'precipitation',
            align: Align.end,
            title: AxisTitle.ofY(
              'Precipitation (inches)',
              labelStyle: LabelStyle(
                textStyle: TextStyle(
                  color: precipitationColor,
                  fontFamily: 'NotoSansSC',
                  fontSize: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    ],
    marks: [
      AreaMark<Map<String, Object?>>(
        encoders: [
          month,
          yFields(
            ['temp_min', 'temp_max'],
            fieldName: 'Avg. Temperature (°C)',
            scale: const ScaleSpec(domains: [2, 28], start0: false, nice: false, splitCount: 13),
          ),
          Encoder.valueOf(
            dim: Dim.style,
            value: const PaintStyle.fill(fillColor: Color(0x5585C5A6)),
          ),
        ],
        dataProvider: data,
      ),
      LineMark<Map<String, Object?>>(
        lineStyle: MonotoneXCurve(smooth: 1),
        encoders: [
          month,
          yField(
            'precipitation',
            scaleId: 'precipitation',
            scale: const ScaleSpec(start0: false, nice: false, splitCount: 10),
          ),
          Encoder.valueOf(dim: Dim.style, value: precipitationColor),
          Encoder.valueOf(dim: Dim.width, value: 1.5),
        ],
        dataProvider: data,
      ),
    ],
  );
}
