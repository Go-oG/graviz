import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final sunburstExample = ExampleItem(
  '基础旭日图',
  'assets/previews/relationships/sunburst/sunburst.png',
  sourceCode: exampleSources['relationships/sunburst/sunburst.dart']!,
  option: shared.sunburstChart(coffee: true),
);
