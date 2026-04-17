import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final donutExample = ExampleItem(
  '甜甜圈图',
  'assets/previews/charts/pie/donut.png',
  sourceCode: exampleSources['charts/pie/donut.dart']!,
  option: ChartOption(
    marks: [populationPieMark(corner: const Corner.all(10), strokeWidth: 5)],
    coord: [
      Theta(
        innerRadius: const Num.percent(0.56),
        outerRadius: const Num.percent(0.94),
        axisStyles: pieAxes,
      ),
    ],
  ),
);
