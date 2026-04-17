import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../../data/alphabet.dart';
import '../../../data/debt.dart';
import '../../../data/energy.dart';
import '../../../data/flare2.dart';
import '../../../data/miserables.dart';

Graph<String, double> buildDebtGraph() => buildGraphOfEdgeList(debtData);

Graph<String, double> buildEnergyGraph() => buildGraphOfEdgeList(energyData);

Graph<String, double> buildMiserablesGraph() => graphFromMap<String, double>(
  {
    ...miserablesData,
    'links': [
      for (final edge in miserablesData['links'] as List)
        if (edge['source'] != edge['target']) edge,
    ],
  },
  vertexBuilder: (row) => row['id'] as String,
  edgeBuilder: (_) => null,
  vertexWeightKey: 'group',
  directed: false,
  allowMultiEdge: false,
  allowSelfLoop: true,
);

Graph<String, double> buildFlareGraph({int maxNodes = 40}) {
  final graph = Graph<String, double>(directed: true, allowMultiEdge: false, allowSelfLoop: true);
  int count = 0;

  void addNode(Map<String, dynamic> node, [String? parentId]) {
    if (count >= maxNodes) {
      return;
    }
    final name = node['name'] as String;
    final id = parentId == null ? name : '$parentId/$name';
    graph.addVertex(id, value: name);
    count++;
    if (parentId != null) {
      graph.addEdge(id: '$parentId->$id', fromVid: parentId, toVid: id, weight: 1);
    }
    final children = node['children'] as List<dynamic>?;
    if (children == null) {
      return;
    }
    for (final child in children) {
      addNode(child as Map<String, dynamic>, id);
      if (count >= maxNodes) {
        return;
      }
    }
  }

  addNode(flare2Data);
  return graph;
}

Graph<String, String> buildAlphabetGraph() => graphFromRows<String, String>(
  const [],
  vertexRows: [
    for (final item in alphabetData) {'id': item['letter']},
  ],
  vertexBuilder: (row) => row['id'] as String,
  edgeBuilder: (_) => null,
);

Graph<String, double> buildGraphOfEdgeList(List<Map<String, dynamic>> data) => graphFromRows<String, double>(
  [
    for (final edge in data)
      if (edge['source'] != edge['target']) {...edge, 'id': '${edge['source']}-${edge['target']}'},
  ],
  vertexRows: [
    for (final id in {
      for (final edge in data) ...[edge['source'], edge['target']],
    })
      {'id': id},
  ],
  vertexBuilder: (_) => null,
  edgeBuilder: (_) => null,
  directed: true,
  allowMultiEdge: true,
  allowSelfLoop: true,
);

PaintStyle randomEdgeStyle(Edge edge) => PaintStyle.stroke(strokeColor: RandomUtil.randomColor());

List<Encoder<Vertex<String>>> networkEncoders() {
  return [
    Encoder.valueOf(value: ShapeSpec.circle, dim: Dim.shape),
    Encoder.of(
      dim: Dim.style,
      accessor: (vertex, _) => PaintStyle.fill(fillColor: RandomUtil.randomColor()),
    ),
  ];
}

List<Encoder<Vertex<String>>> rectNetworkEncoders() {
  return [
    Encoder.valueOf(fieldName: '', value: ShapeSpec.rect, dim: Dim.shape),
    Encoder.of(
      dim: Dim.style,
      fieldName: '',
      accessor: (vertex, _) => PaintStyle.fill(fillColor: RandomUtil.randomColor()),
    ),
  ];
}
