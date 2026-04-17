import 'package:graviz/graviz.dart';
import 'package:flutter/painting.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';

final legendExample = ExampleItem(
  '图例',
  'assets/previews/interaction/component/legend.gif',
  sourceCode: exampleSources['interaction/component/legend.dart']!,
  option: ChartOption(
    padding: const EdgeInsets.fromLTRB(22, 18, 24, 12),
    legend: const Legend(icon: ShapeSpec.rect, margin: EdgeInsets.only(bottom: 12)),
    coord: [
      Cartesian(
        axisStyles: [
          const AxisSpec.ofX(
            label: AxisLabel(style: _axisText, padding: 4),
            title: AxisTitle('month', align: Align.center, labelStyle: _axisTitle),
          ),
          AxisSpec.ofY(
            title: const AxisTitle.ofY('end, start', labelStyle: _axisTitle),
            label: AxisLabel(style: _axisText, formatter: _compact),
            splitLine: const SplitLine(dash: [3, 4]),
          ),
        ],
      ),
    ],
    marks: [
      IntervalMark<Map<String, Object?>>(
        animation: AnimationSpec.none,
        dataProvider: ConstDataProvider(_waterfall()),
        encoders: [
          xField('month'),
          yField(
            'range',
            fieldName: 'end, start',
            scale: const ScaleSpec(nice: false, splitCount: 7),
          ),
          styleField(
            'change',
            scale: const ScaleSpec(
              domains: ['Increase', 'Decrease', 'Total'],
              ranges: [Color(0xFF368AFF), Color(0xFF44CCCD), Color(0xFFF39159)],
            ),
          ),
        ],
      ),
    ],
    interactions: [LegendFilter(allowEmptySelection: false), TooltipInteraction()],
  ),
);

const _axisText = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF969696), fontFamily: 'NotoSansSC'),
);
const _axisTitle = LabelStyle(
  textStyle: TextStyle(fontSize: 12, color: Color(0xFF282828), fontFamily: 'NotoSansSC'),
);

List<Map<String, Object?>> _waterfall() {
  const months = [
    'Jan.',
    'Feb.',
    'Mar.',
    'Apr.',
    'May',
    'Jun',
    'Jul.',
    'Aug.',
    'Sep.',
    'Oct.',
    'Nov.',
    'Dec.',
  ];
  const changes = [
    387264,
    769712,
    635995,
    -206995,
    -135948,
    -265982,
    428920,
    361118,
    -228494,
    -299583,
    607760,
    1103188,
  ];
  var total = 0;
  final rows = <Map<String, Object?>>[];
  for (final (i, change) in changes.indexed) {
    final start = total;
    total += change;
    rows.add({
      'month': months[i],
      'range': [start, total],
      'change': change > 0 ? 'Increase' : 'Decrease',
    });
  }
  return [
    ...rows,
    {
      'month': 'Total',
      'range': [0, total],
      'change': 'Total',
    },
  ];
}

String? _compact(Object? value) {
  if (value is! num) return null;
  if (value == 0) return '0';
  if (value < 1000000) return '${(value / 1000).round()}k';
  return '${(value / 1000000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}M';
}
