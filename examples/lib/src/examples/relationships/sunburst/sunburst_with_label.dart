import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final sunburstWithLabelExample = ExampleItem(
  '旭日图带标签',
  'assets/previews/relationships/sunburst/sunburst_with_label.png',
  sourceCode: exampleSources['relationships/sunburst/sunburst_with_label.dart']!,
  option: shared.sunburstChart(labels: true),
);
