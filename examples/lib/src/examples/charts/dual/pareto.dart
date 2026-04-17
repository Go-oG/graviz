import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final paretoExample = ExampleItem(
  "帕累托图",
  'assets/previews/charts/dual/pareto.png',
  sourceCode: exampleSources['charts/dual/pareto.dart']!,
  option: _build(),
);

ChartOption _build() {
  final dp = ConstDataProvider<Map<String, Object?>>(
    [
      {"x": "Parking Difficult", "value": 95},
      {"x": "Sales Rep was Rude", "value": 60},
      {"x": "Poor Lighting", "value": 45},
      {"x": "Layout Confusing", "value": 37},
      {"x": "Sizes Limited", "value": 30},
      {"x": "Clothing Faded", "value": 27},
      {"x": "Clothing Shrank", "value": 18},
    ],
    transform: [
      CustomTransform((items) async {
        final sum = items.fold<double>(0, (total, item) {
          final value = item['value'] as num;
          return total + value.toDouble();
        });

        var accumulate = 0.0;
        return items.map<Map<String, Object?>>((item) {
          final value = (item['value'] as num).toDouble();
          final percentage = value / sum;
          accumulate += percentage;

          return <String, Object?>{...item, 'percentage': percentage, 'accumulate': accumulate};
        }).toList();
      }),
    ],
  );

  const barColor = Color(0xFF7FB7EF);
  const lowPercentageColor = Color(0xFFE74D30);
  const cumulativeScale = ScaleSpec(domains: [0, 1.01], nice: false, splitCount: 5);
  final category = xField<Map<String, Object?>>(
    'x',
    scale: const ScaleSpec(innerPadding: 0.5, outerPadding: 0.55),
  );
  final cumulative = [
    category,
    yField<Map<String, Object?>>('accumulate', scaleId: 'accumulate', scale: cumulativeScale),
    Encoder<Map<String, Object?>>.valueOf(dim: Dim.style, value: queueBlue),
  ];
  return ChartOption(
    padding: const EdgeInsets.fromLTRB(24, 32, 28, 24),
    legend: const Legend(show: false),
    title: const ChartTitle(
      show: true,
      align: Align.start,
      margin: EdgeInsets.only(bottom: 16),
      text: 'Pareto Chart of Customer Complaints',
      textStyle: LabelStyle(
        textStyle: TextStyle(fontFamily: 'NotoSansSC', fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            label: AxisLabel(style: dualAxisLabelStyle, rotate: Angle.degrees(90), interval: 0),
            tick: dualAxisTick,
          ),
          const AxisSpec.ofY(
            label: dualAxisLabel,
            tick: dualAxisTick,
            title: AxisTitle.ofY('Defect frequency', labelStyle: dualAxisTitleStyle),
            splitLine: queueGrid,
          ),
          AxisSpec.ofY(
            scaleId: 'accumulate',
            align: Align.end,
            tick: dualAxisTick,
            label: AxisLabel(
              style: dualAxisLabelStyle,
              formatter: (value) => value is num ? '${(value * 100).toStringAsFixed(0)}%' : '',
            ),
            title: const AxisTitle.ofY('Cumulative Percentage', labelStyle: dualAxisTitleStyle),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        label: DataLabel(
          text: (element) => LabelFormatters.ofDim(
            element,
            Dim.label,
            formatter: (value) => '${((value as num) * 100).toStringAsFixed(1)}%',
          ),
          style: (_) => const LabelStyle(
            textStyle: TextStyle(color: Color(0xFF656B75), fontSize: 12, fontFamily: 'NotoSansSC'),
          ),
        ),
        encoders: [
          category,
          yField('value', scale: const ScaleSpec(domains: [0, 312], nice: false, splitCount: 6)),
          fieldEncoder(dim: Dim.label, field: 'percentage'),
          Encoder.of(
            dim: Dim.style,
            accessor: (row, _) => (row['percentage'] as num) < 0.1 ? lowPercentageColor : barColor,
          ),
        ],
        dataProvider: dp,
      ),
      LineMark<Map<String, Object?>>(encoders: cumulative, dataProvider: dp),
      PointMark<Map<String, Object?>>(
        defaultShape: ShapeSpec.prism,
        encoders: [
          ...cumulative,
          Encoder.valueOf(dim: Dim.width, value: 5),
          Encoder.valueOf(dim: Dim.height, value: 7),
        ],
        dataProvider: dp,
      ),
    ],
  );
}
