import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final pieBaseExample = ExampleItem(
  '简单饼图',
  'assets/previews/charts/pie/pie_base.png',
  sourceCode: exampleSources['charts/pie/pie_base.dart']!,
  option: ChartOption(
    marks: [
      basicPieMark(
        animation: const AnimationSpec(enter: AnimData(animation: WaveInAnimation())),
      ),
    ],
    coord: [Theta(outerRadius: const Num.percent(0.8), padding: piePlotPadding, axisStyles: pieAxes)],
    legend: pieLegend(),
  ),
);
