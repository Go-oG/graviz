import '../../../../model/base.dart';
import '../../../source_code.g.dart';
import 'd3_force_graph.dart';

// 迁移自 D3 的悲惨世界人物关系图
// https://observablehq.com/@d3/force-directed-graph/2
final forceDirectedGraphExample = ExampleItem.of(
  '力导向图 · 悲惨世界人物关系',
  'assets/previews/relationships/network/force/force_directed_graph.png',
  sourceCode: exampleSources['relationships/network/force/force_directed_graph.dart']!,
  builder: (_) => const D3ForceGraph(
    asset: 'assets/data/networks/miserables.json',
    variant: D3ForceVariant.connected,
  ),
);
