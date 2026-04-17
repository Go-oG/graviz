import '../../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../../source_code.g.dart';
import '../common.dart';

final forceGraphDisjointExample = ExampleItem(
  "离散力导向图",
  'assets/previews/relationships/network/force/force_graph_disjoint.png',
  sourceCode: exampleSources['relationships/network/force/force_graph_disjoint.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, String>(
        edgeStyle: randomEdgeStyle,
        layout: GraphForceLayout([
          CenterForce(),
          ManyBodyForce(),
          CollideForce(iterations: 4, radiusFun: (a, b, c) => 12),
        ]),
        dataProvider: ConstGraphDataProvider(buildAlphabetGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
