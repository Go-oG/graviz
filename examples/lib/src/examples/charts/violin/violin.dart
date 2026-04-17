import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart';

final violinExample = ExampleItem(
  '小提琴图',
  'assets/previews/charts/violin/violin.png',
  sourceCode: exampleSources['charts/violin/violin.dart']!,
  option: irisViolinChart(grouped: true),
);
