import '../../../../model/base.dart';
import 'package:graviz/graviz.dart';
import 'package:graviz_graph/graviz_graph.dart';

import '../../../source_code.g.dart';
import '../common.dart';

final forceDirectedExample = ExampleItem(
  "力导向布局",
  'assets/previews/relationships/network/force/force_directed.png',
  sourceCode: exampleSources['relationships/network/force/force_directed.dart']!,
  option: ChartOption(
    marks: [
      GraphMark<String, double>(
        edgeStyle: randomEdgeStyle,
        layout: GraphForceDirectedLayout(),
        dataProvider: ConstGraphDataProvider(buildMiserablesGraph()),
        encoders: networkEncoders(),
      ),
    ],
    coord: [CustomCoord()],
  ),
);
