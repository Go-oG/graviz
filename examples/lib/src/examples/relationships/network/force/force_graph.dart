import '../../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../../source_code.g.dart';
import '../common.dart';

final forceGraphExample = ExampleItem(
  "力导向图",
  'assets/previews/relationships/network/force/force_graph.png',
  sourceCode: exampleSources['relationships/network/force/force_graph.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GraphForceLayout([
          CenterForce(),
          LinkForce(),
          CollideForce(iterations: 3, radiusFun: (a, b, c) => 10),
          ManyBodyForce(strengthFun: (a, b, c) => b != 0 ? 0 : -c.width * 2 / 3),
        ]),
        dataProvider: ConstGraphDataProvider(buildEnergyGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
