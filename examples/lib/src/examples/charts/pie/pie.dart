import 'package:graviz/graviz.dart';

import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final pieExample = ExampleItem(
  '饼图',
  'assets/previews/charts/pie/pie.png',
  sourceCode: exampleSources['charts/pie/pie.dart']!,
  option: ChartOption(
    marks: [populationPieMark(strokeWidth: 1.2)],
    coord: [Theta(outerRadius: const Num.percent(0.94), axisStyles: pieAxes)],
  ),
);
