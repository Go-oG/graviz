import '../../../../model/base.dart';
import '../../../source_code.g.dart';
import 'd3_force_graph.dart';

// 迁移自 D3 的移动通信行业专利诉讼图，记录约 2011 年的历史关系
// https://observablehq.com/@d3/mobile-patent-suits
final mobilePatentSuitsExample = ExampleItem.of(
  '移动专利诉讼图',
  'assets/previews/relationships/network/force/mobile_patent_suits.png',
  sourceCode: exampleSources['relationships/network/force/mobile_patent_suits.dart']!,
  builder: (_) => const D3ForceGraph(
    asset: 'assets/data/networks/mobile_patent_suits.csv',
    variant: D3ForceVariant.patents,
  ),
);
