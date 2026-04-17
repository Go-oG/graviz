import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

// https://g2.antv.antgroup.com/zh/examples/general/parallel/line-parallel-horizontal/
final horizontalExample = ExampleItem(
  '水平平行坐标系',
  'assets/previews/charts/parallel/horizontal.png',
  sourceCode: exampleSources['charts/parallel/horizontal.dart']!,
  option: parallelChart(verticalAxes: false),
);
