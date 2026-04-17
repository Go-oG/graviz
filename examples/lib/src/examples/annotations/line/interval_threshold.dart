import 'package:material_ui/material_ui.dart' hide Animation, Tooltip;
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final intervalThresholdExample = _intervalThreshold();

ExampleItem _intervalThreshold() {
  const threshold = 300;
  return ExampleItem(
    '突出超过阈值的柱状图',
    'assets/previews/annotations/line/interval_threshold.png',
    sourceCode: exampleSources['annotations/line/interval_threshold.dart']!,
    option: ChartOption(
      marks: [
        IntervalMark<Map<String, Object?>>(
          id: 'daily-values',
          encoders: [
            xField(
              'day',
              scale: const ScaleSpec(
                type: ScaleType.band,
                domains: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
              ),
            ),
            yField('value'),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: Color(0xff5b8ff9)),
            ),
          ],
          dataProvider: ConstDataProvider(_thresholdData),
        ),
        RangeMark<Map<String, Object?>>(
          id: 'over-threshold',
          encoders: [
            xField('x'),
            yField('y'),
            Encoder.valueOf(
              dim: Dim.style,
              value: const PaintStyle.fill(fillColor: shared.annotationColor),
            ),
          ],
          dataProvider: ConstDataProvider([
            for (final row in _thresholdData)
              if ((row['value'] as num) >= threshold)
                {
                  'x': [row['day'], row['day']],
                  'y': [threshold, row['value']],
                },
          ]),
        ),
        LineYMark<num>(
          id: 'hazard-threshold',
          encoders: [
            Encoder.of(dim: Dim.y, accessor: (e, _) => e),
            Encoder.valueOf(dim: Dim.style, value: shared.annotationStyle),
          ],
          dataProvider: ConstDataProvider([threshold]),
          dash: const [3, 3],
          shapeBuilder: shared.referenceLineShape,
        ),
        shared.lineText('hazardous', threshold, vertical: false, color: shared.annotationColor),
      ],
    ),
  );
}

const List<Map<String, Object?>> _thresholdData = [
  {'day': 1, 'value': 54.8},
  {'day': 2, 'value': 112.1},
  {'day': 3, 'value': 63.6},
  {'day': 4, 'value': 37.6},
  {'day': 5, 'value': 79.7},
  {'day': 6, 'value': 137.9},
  {'day': 7, 'value': 120.1},
  {'day': 8, 'value': 103.3},
  {'day': 9, 'value': 394.8},
  {'day': 10, 'value': 199.5},
  {'day': 11, 'value': 72.3},
  {'day': 12, 'value': 51.1},
  {'day': 13, 'value': 112.0},
  {'day': 14, 'value': 174.5},
  {'day': 15, 'value': 130.5},
];
