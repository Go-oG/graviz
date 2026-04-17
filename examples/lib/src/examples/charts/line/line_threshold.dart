import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../data/common.dart';
import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final lineThresholdExample = ExampleItem(
  '阈值折线图',
  'assets/previews/charts/line/line_threshold.png',
  sourceCode: exampleSources['charts/line/line_threshold.dart']!,
  option: _buildThresholdLine(),
);

const _threshold = 53.55;
const _low = Color(0xFF000000);
const _high = Color(0xFFFF0000);

ChartOption _buildThresholdLine() {
  final data = CommonDatas.data10;
  final segments = <StepSegment>[];
  for (var i = 1; i < data.length; i++) {
    final before = data[i - 1];
    final after = data[i];
    final x0 = calendarPosition(DateTime.parse(before['date'] as String));
    final x1 = calendarPosition(DateTime.parse(after['date'] as String));
    final y0 = before['value'] as num;
    final y1 = after['value'] as num;
    final color0 = y0 < _threshold ? _low : _high;
    final color1 = y1 < _threshold ? _low : _high;
    segments.add((x: [x0, x1], y: [y0, y0], style: color0));
    if (y0 == y1) continue;
    if (color0 == color1) {
      segments.add((x: [x1, x1], y: [y0, y1], style: color0));
    } else {
      if (y0 != _threshold) segments.add((x: [x1, x1], y: [y0, _threshold], style: color0));
      if (y1 != _threshold) segments.add((x: [x1, x1], y: [_threshold, y1], style: color1));
    }
  }
  return ChartOption(
    padding: linePadding,
    theme: lineTheme,
    legend: lineColorLegend(
      'value',
      range: const LegendRange(
        min: 40,
        max: 67.1,
        gradient: LinearGradient(colors: [_low, _low, _high, _high], stops: [0, 0.5, 0.5, 1]),
      ),
    ),
    coord: [lineAxes('date', 'value', xFormat: calendarQuarter, xGrid: true)],
    marks: [
      stepSegments(
        segments,
        xScale: const ScaleSpec(nice: false, tickMethod: LineIntervalTicks(3)),
        yScale: const ScaleSpec(domains: [40, 70], interval: 5),
      ),
    ],
  );
}
