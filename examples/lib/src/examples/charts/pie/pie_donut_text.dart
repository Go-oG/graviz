import 'package:flutter/painting.dart';
import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final pieDonutTextExample = ExampleItem(
  '饼图, 中心文本',
  'assets/previews/charts/pie/pie_donut_text.png',
  sourceCode: exampleSources['charts/pie/pie_donut_text.dart']!,
  option: ChartOption(
    marks: [
      populationPieMark(showLabels: false),
      pieCenterText('Donut', size: 40, weight: FontWeight.bold),
      pieCenterText('chart', dy: 61, size: 21, weight: FontWeight.bold),
    ],
    coord: [
      Theta(innerRadius: const Num.percent(0.56), axisStyles: pieAxes),
    ],
  ),
);
