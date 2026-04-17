import '../../../../model/base.dart';
import '../../../source_code.g.dart';
import 'd3_force_graph.dart';

// 迁移自 D3 的非连通力导向图，使用位置约束聚拢多个独立子图
// https://observablehq.com/@d3/disjoint-force-directed-graph/2
final disjointForceDirectedGraphExample = ExampleItem.of(
  '非连通力导向图',
  'assets/previews/relationships/network/force/disjoint_force_directed_graph.png',
  sourceCode: exampleSources['relationships/network/force/disjoint_force_directed_graph.dart']!,
  builder: (_) => const D3ForceGraph(
    asset: 'assets/data/networks/disjoint_graph.json',
    variant: D3ForceVariant.disjoint,
  ),
);
