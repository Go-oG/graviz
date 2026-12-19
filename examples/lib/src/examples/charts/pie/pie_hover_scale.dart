import 'dart:ui';

import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final pieHoverScaleExample = ExampleItem(
  '增加交互的饼图',
  'assets/previews/charts/pie/pie_hover_scale.gif',
  sourceCode: exampleSources['charts/pie/pie_hover_scale.dart']!,
  option: ChartOption(
    marks: [basicPieMark(colors: _hoverStyles, stateResolver: (_) => null, tileCache: false)],
    coord: [
      Theta(outerRadius: const Num.percent(0.89), padding: piePlotPadding, axisStyles: pieAxes),
    ],
    legend: pieLegend(bottom: 40),
    toolTip: piePercentageTooltip,
    interactions: [ElementHoverScale(hoverScaleRatio: 1.16), TooltipInteraction(shared: false)],
  ),
);

const _sliceBorder = Color(0xffffffff);
final _hoverStyles = [
  for (final color in const [
    Color(0xff2888fe),
    Color(0xff2acbca),
    Color(0xffef8e55),
    Color(0xffd687fe),
    Color(0xff7e6cfc),
  ])
    PaintStyle(fillColor: color, strokeColor: _sliceBorder, strokeWidth: 1.5),
];
