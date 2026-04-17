import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final violinPolarExample = ExampleItem(
  '极坐标小提琴图',
  'assets/previews/charts/violin/violin_polar.png',
  sourceCode: exampleSources['charts/violin/violin_polar.dart']!,
  option: irisViolinChart(grouped: true, polar: true),
);
