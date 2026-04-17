import '../../../model/base.dart';
import '../../source_code.g.dart';
import 'shared.dart' as shared;

final funnelExample = ExampleItem(
  '漏斗图',
  'assets/previews/charts/funnel/funnel.png',
  sourceCode: exampleSources['charts/funnel/funnel.dart']!,
  option: shared.funnelChart(shared.funnelBands(shared.shoppingStages), stageCount: shared.shoppingStages.length),
);
