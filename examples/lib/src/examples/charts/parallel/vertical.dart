import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

// https://g2.antv.antgroup.com/zh/examples/general/parallel/line-parallel-vertical/
final verticalExample = ExampleItem(
  '垂直平行坐标系',
  'assets/previews/charts/parallel/vertical.png',
  sourceCode: exampleSources['charts/parallel/vertical.dart']!,
  option: parallelChart(verticalAxes: true),
);
